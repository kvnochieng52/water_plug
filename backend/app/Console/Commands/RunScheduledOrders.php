<?php

namespace App\Console\Commands;

use App\Http\Controllers\Api\Consumer\OrderController;
use App\Mail\OrderReceivedMail;
use App\Models\Order;
use App\Models\ScheduledOrder;
use App\Models\Setting;
use App\Models\Supplier;
use Illuminate\Console\Command;
use Illuminate\Support\Facades\Log;
use Illuminate\Support\Facades\Mail;

class RunScheduledOrders extends Command
{
    protected $signature = 'orders:run-scheduled';

    protected $description = 'Create pending orders for scheduled_orders.next_run_at <= now, then advance weekly schedules by +7 days.';

    public function handle(): int
    {
        $due = ScheduledOrder::query()
            ->with(['consumer.user', 'supplier.capacities', 'supplier.user'])
            ->where('active', true)
            ->where('next_run_at', '<=', now())
            ->get();

        $created = 0;
        foreach ($due as $schedule) {
            try {
                $this->createOrderFrom($schedule);
                $created++;

                if ($schedule->recurrence === ScheduledOrder::RECURRENCE_WEEKLY) {
                    $schedule->next_run_at = $schedule->next_run_at->copy()->addWeek();
                    $schedule->last_run_at = now();
                    $schedule->save();
                } else {
                    $schedule->active = false;
                    $schedule->last_run_at = now();
                    $schedule->save();
                }
            } catch (\Throwable $e) {
                Log::warning('Scheduled order failed: '.$e->getMessage(), [
                    'schedule_id' => $schedule->id,
                ]);
            }
        }

        $this->info("Processed {$due->count()} due schedules, created {$created} orders.");
        return self::SUCCESS;
    }

    protected function createOrderFrom(ScheduledOrder $schedule): void
    {
        $supplier = $schedule->supplier;
        if (!$supplier) return;

        $pivotRow = $supplier->capacities()
            ->where('capacities.id', $schedule->capacity_id)
            ->first();
        if (!$pivotRow) return;

        $unitPrice  = (float) ($pivotRow->pivot->price_kes ?? 0);
        $unitLitres = (float) ($pivotRow->litres ?? 0);
        $quantity   = max(1, (int) $schedule->quantity);
        $totalPrice = $unitPrice * $quantity;
        $totalLitres = $unitLitres * $quantity;

        $commissionPct = (float) Setting::get('commission_pct', 5);
        $commission = round($totalPrice * $commissionPct / 100, 2);

        $areaId = $supplier->areas()->value('areas.id')
            ?? \App\Models\Area::query()->value('id');

        $order = Order::create([
            'consumer_id'   => $schedule->consumer_id,
            'supplier_id'   => $supplier->id,
            'area_id'       => $areaId,
            'capacity_id'   => $schedule->capacity_id,
            'litres'        => $totalLitres,
            'quantity'      => $quantity,
            'price_kes'     => $totalPrice,
            'commission_kes'=> $commission,
            'delivery_address' => $schedule->delivery_address,
            'delivery_contact_name'  => $schedule->delivery_contact_name
                ?? $schedule->consumer?->user?->name,
            'delivery_contact_phone' => $schedule->delivery_contact_phone
                ?? $schedule->consumer?->user?->phone,
            'delivery_lat'  => $schedule->delivery_lat,
            'delivery_lng'  => $schedule->delivery_lng,
            'notes'         => $schedule->notes,
            'status'        => Order::STATUS_PENDING,
            'expires_at'    => now()->addMinutes(OrderController::ORDER_TTL_MINUTES),
        ]);

        $supplierEmail = $supplier->user?->email;
        if ($supplierEmail) {
            try {
                Mail::to($supplierEmail)->send(
                    new OrderReceivedMail($order->load('supplier.user', 'capacity'))
                );
            } catch (\Throwable $e) {
                Log::warning('Scheduled OrderReceivedMail failed: '.$e->getMessage());
            }
        }
    }
}
