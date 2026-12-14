<?php

namespace App\Http\Controllers\Api\Supplier;

use App\Http\Controllers\Controller;
use App\Mail\OrderAcceptedMail;
use App\Mail\OrderCancelledMail;
use App\Mail\OrderDeliveredMail;
use App\Models\Order;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Log;
use Illuminate\Support\Facades\Mail;

class OrderController extends Controller
{
    public function index(Request $request): JsonResponse
    {
        $supplier = $this->supplierOrFail($request);

        $query = Order::where('supplier_id', $supplier->id)
            ->with(['consumer.user:id,name,phone', 'capacity', 'area'])
            ->latest();

        if ($request->boolean('active')) {
            $query->whereIn('status', Order::ACTIVE_STATUSES);
        }
        if ($status = $request->query('status')) {
            $query->where('status', $status);
        }

        return response()->json($query->paginate(20));
    }

    public function show(Request $request, Order $order): JsonResponse
    {
        $this->authorizeOrder($request, $order);
        $order->load(['consumer.user:id,name,phone', 'capacity', 'area']);

        return response()->json([
            'order' => $order,
            'timeline' => $order->timeline(),
        ]);
    }

    public function accept(Request $request, Order $order): JsonResponse
    {
        $this->authorizeOrder($request, $order);
        abort_unless($order->status === Order::STATUS_PENDING, 409, 'Order is no longer pending.');

        $data = $request->validate([
            'eta_minutes' => ['nullable', 'integer', 'min:5', 'max:720'],
        ]);

        $order->update([
            'status'      => Order::STATUS_ACCEPTED,
            'accepted_at' => now(),
            'eta_minutes' => $data['eta_minutes'] ?? $order->eta_minutes,
        ]);

        $fresh = $order->fresh([
            'consumer.user:id,name,phone,email',
            'supplier.user:id,name,phone',
            'capacity',
        ]);

        $consumerEmail = $fresh?->consumer?->user?->email;
        if ($consumerEmail && $fresh) {
            try {
                Mail::to($consumerEmail)->send(new OrderAcceptedMail($fresh));
            } catch (\Throwable $e) {
                Log::warning('OrderAcceptedMail failed: '.$e->getMessage(), [
                    'order_id' => $order->id,
                ]);
            }
        }

        return response()->json(['order' => $fresh]);
    }

    public function decline(Request $request, Order $order): JsonResponse
    {
        $this->authorizeOrder($request, $order);
        abort_unless($order->status === Order::STATUS_PENDING, 409, 'Order is no longer pending.');

        $data = $request->validate([
            'reason' => ['nullable', 'string', 'max:255'],
        ]);

        // Capture consumer/supplier for the email before nulling supplier_id.
        $notify = $order->fresh([
            'consumer.user:id,name,phone,email',
            'supplier.user:id,name,phone,email',
            'capacity',
        ]);

        $order->update([
            'status'         => Order::STATUS_DECLINED,
            'decline_reason' => $data['reason'] ?? null,
            // free up the slot so the consumer could re-request to another supplier
            'supplier_id'    => null,
        ]);

        $consumerEmail = $notify?->consumer?->user?->email;
        if ($consumerEmail && $notify) {
            try {
                Mail::to($consumerEmail)->send(new OrderCancelledMail(
                    $notify,
                    'supplier',
                    $data['reason'] ?? null,
                ));
            } catch (\Throwable $e) {
                Log::warning('OrderCancelledMail (to consumer) failed: '.$e->getMessage(), [
                    'order_id' => $order->id,
                ]);
            }
        }

        return response()->json(['order' => $order->fresh()]);
    }

    public function enRoute(Request $request, Order $order): JsonResponse
    {
        $this->authorizeOrder($request, $order);
        abort_unless($order->status === Order::STATUS_ACCEPTED, 409, 'Order must be accepted first.');

        $order->update([
            'status'      => Order::STATUS_EN_ROUTE,
            'en_route_at' => now(),
        ]);

        return response()->json(['order' => $order->fresh()]);
    }

    public function delivered(Request $request, Order $order): JsonResponse
    {
        $this->authorizeOrder($request, $order);
        abort_unless(
            in_array($order->status, [Order::STATUS_ACCEPTED, Order::STATUS_EN_ROUTE], true),
            409,
            'Order must be accepted/en-route before marking delivered.',
        );

        $order->update([
            'status'       => Order::STATUS_DELIVERED,
            'delivered_at' => now(),
        ]);

        $fresh = $order->fresh([
            'consumer.user:id,name,phone,email',
            'supplier.user:id,name,phone,email',
            'capacity',
        ]);

        $consumerEmail = $fresh?->consumer?->user?->email;
        if ($consumerEmail && $fresh) {
            try {
                Mail::to($consumerEmail)->send(new OrderDeliveredMail($fresh));
            } catch (\Throwable $e) {
                Log::warning('OrderDeliveredMail failed: '.$e->getMessage(), [
                    'order_id' => $order->id,
                ]);
            }
        }

        return response()->json([
            'order' => $fresh,
            'message' => 'Marked as delivered — waiting for the consumer to acknowledge.',
        ]);
    }

    public function stats(Request $request): JsonResponse
    {
        $supplier = $this->supplierOrFail($request);

        $base = Order::where('supplier_id', $supplier->id);

        return response()->json([
            'pending'   => (clone $base)->where('status', Order::STATUS_PENDING)->count(),
            'active'    => (clone $base)->whereIn('status', Order::ACTIVE_STATUSES)->count(),
            'completed' => (clone $base)->where('status', Order::STATUS_COMPLETED)->count(),
            'declined'  => (clone $base)->where('status', Order::STATUS_DECLINED)->count(),
            'revenue_kes' => (float) (clone $base)
                ->where('status', Order::STATUS_COMPLETED)
                ->sum('price_kes'),
            'commission_kes' => (float) (clone $base)
                ->where('status', Order::STATUS_COMPLETED)
                ->sum('commission_kes'),
            'rating_avg' => (float) $supplier->rating_avg,
            'rating_count' => (int) $supplier->rating_count,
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

    protected function authorizeOrder(Request $request, Order $order): void
    {
        $supplier = $this->supplierOrFail($request);
        abort_unless($order->supplier_id === $supplier->id, 403);
    }
}
