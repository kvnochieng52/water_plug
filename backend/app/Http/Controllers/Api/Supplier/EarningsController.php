<?php

namespace App\Http\Controllers\Api\Supplier;

use App\Http\Controllers\Controller;
use App\Models\Order;
use App\Models\Payout;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Symfony\Component\HttpFoundation\StreamedResponse;

class EarningsController extends Controller
{
    /**
     * Earnings summary + weekly & monthly series for the dashboard chart.
     * All amounts net of commission (price_kes - commission_kes - discount_kes).
     */
    public function summary(Request $request): JsonResponse
    {
        $supplier = $this->supplierOrFail($request);

        $base = Order::where('supplier_id', $supplier->id)
            ->where('status', Order::STATUS_COMPLETED);

        $totalGross = (float) (clone $base)->sum('price_kes');
        $totalCommission = (float) (clone $base)->sum('commission_kes');
        $totalDiscount = (float) (clone $base)->sum('discount_kes');
        $totalNet = $totalGross - $totalCommission;

        // Already-paid payouts and still-pending.
        $totalPaidOut = (float) Payout::where('supplier_id', $supplier->id)
            ->where('status', Payout::STATUS_PAID)->sum('amount_kes');
        $pendingPayout = max(0, $totalNet - $totalPaidOut);

        $weekly = (clone $base)
            ->selectRaw('DATE(completed_at) as day, SUM(price_kes - commission_kes) as net')
            ->where('completed_at', '>=', now()->subDays(27)->startOfDay())
            ->groupBy('day')
            ->orderBy('day')
            ->get();

        $monthly = (clone $base)
            ->selectRaw("DATE_FORMAT(completed_at, '%Y-%m') as month, SUM(price_kes - commission_kes) as net")
            ->where('completed_at', '>=', now()->subMonths(11)->startOfMonth())
            ->groupBy('month')
            ->orderBy('month')
            ->get();

        return response()->json([
            'total_gross_kes'    => round($totalGross, 2),
            'total_commission_kes' => round($totalCommission, 2),
            'total_discount_kes' => round($totalDiscount, 2),
            'total_net_kes'      => round($totalNet, 2),
            'total_paid_out_kes' => round($totalPaidOut, 2),
            'pending_payout_kes' => round($pendingPayout, 2),
            'daily_last_28'      => $weekly,
            'monthly_last_12'    => $monthly,
            'payouts' => Payout::where('supplier_id', $supplier->id)
                ->latest('created_at')
                ->limit(10)
                ->get(),
        ]);
    }

    /** Stream all COMPLETED orders as a CSV. */
    public function exportCsv(Request $request): StreamedResponse
    {
        $supplier = $this->supplierOrFail($request);

        $filename = 'orders-'.now()->format('Y-m-d').'.csv';

        return response()->streamDownload(function () use ($supplier) {
            $out = fopen('php://output', 'w');
            fputcsv($out, [
                'Reference', 'Date', 'Capacity', 'Quantity', 'Litres',
                'Gross KES', 'Commission KES', 'Discount KES', 'Net KES',
                'Consumer', 'Phone', 'Address', 'Status',
            ]);
            Order::where('supplier_id', $supplier->id)
                ->with(['consumer.user:id,name,phone', 'capacity:id,label'])
                ->orderByDesc('created_at')
                ->chunk(200, function ($orders) use ($out) {
                    foreach ($orders as $o) {
                        fputcsv($out, [
                            $o->reference,
                            optional($o->created_at)->toDateTimeString(),
                            $o->capacity?->label,
                            $o->quantity,
                            $o->litres,
                            number_format((float) $o->price_kes, 2, '.', ''),
                            number_format((float) $o->commission_kes, 2, '.', ''),
                            number_format((float) $o->discount_kes, 2, '.', ''),
                            number_format((float) $o->price_kes - (float) $o->commission_kes, 2, '.', ''),
                            $o->consumer?->user?->name,
                            $o->consumer?->user?->phone,
                            $o->delivery_address,
                            $o->status,
                        ]);
                    }
                });
            fclose($out);
        }, $filename, [
            'Content-Type' => 'text/csv',
        ]);
    }

    protected function supplierOrFail(Request $request)
    {
        $user = $request->user();
        abort_unless($user?->role === 'supplier', 403, 'Not a supplier account');
        $supplier = $user->supplier;
        abort_unless($supplier, 403, 'Not a supplier account');
        return $supplier;
    }
}
