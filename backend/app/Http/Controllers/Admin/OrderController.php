<?php

namespace App\Http\Controllers\Admin;

use App\Http\Controllers\Controller;
use App\Models\Order;
use Illuminate\Http\RedirectResponse;
use Illuminate\Http\Request;
use Illuminate\Validation\Rule;
use Illuminate\View\View;

class OrderController extends Controller
{
    public function index(Request $request): View
    {
        $q = $request->query('q');
        $status = $request->query('status');

        $orders = Order::query()
            ->with([
                'consumer.user:id,name,phone',
                'supplier.user:id,name',
                'supplier:id,user_id,business_name',
                'capacity:id,label,litres',
                'area:id,name',
            ])
            ->when($status, fn ($b) => $b->where('status', $status))
            ->when($q, fn ($b) => $b->where(function ($w) use ($q) {
                $w->where('reference', 'like', "%$q%")
                    ->orWhereHas('consumer.user', fn ($u) => $u
                        ->where('name', 'like', "%$q%")
                        ->orWhere('phone', 'like', "%$q%"))
                    ->orWhereHas('supplier.user', fn ($u) => $u
                        ->where('name', 'like', "%$q%"))
                    ->orWhereHas('supplier', fn ($s) => $s
                        ->where('business_name', 'like', "%$q%"));
            }))
            ->orderByDesc('id')
            ->paginate(20)
            ->withQueryString();

        return view('admin.orders.index', [
            'orders' => $orders,
            'q' => $q,
            'status' => $status,
        ]);
    }

    public function show(Order $order): View
    {
        $order->load([
            'consumer.user:id,name,phone,email',
            'supplier.user:id,name,phone',
            'supplier:id,user_id,business_name',
            'capacity',
            'area',
            'review',
            'payments',
        ]);
        return view('admin.orders.show', ['order' => $order]);
    }

    public function updateStatus(Order $order, Request $request): RedirectResponse
    {
        $data = $request->validate([
            'status' => ['required', Rule::in([
                Order::STATUS_PENDING,
                Order::STATUS_ACCEPTED,
                Order::STATUS_EN_ROUTE,
                Order::STATUS_DELIVERED,
                Order::STATUS_COMPLETED,
                Order::STATUS_CANCELLED,
                Order::STATUS_DECLINED,
                Order::STATUS_EXPIRED,
            ])],
            'note'   => ['nullable', 'string', 'max:500'],
        ]);

        $attrs = ['status' => $data['status']];
        // Stamp the timestamp that matches the transition so the mobile
        // timeline renders correctly.
        $now = now();
        $attrs['accepted_at']     ??= $order->accepted_at;
        switch ($data['status']) {
            case Order::STATUS_ACCEPTED:  $attrs['accepted_at']     = $order->accepted_at  ?? $now; break;
            case Order::STATUS_EN_ROUTE:  $attrs['en_route_at']     = $order->en_route_at  ?? $now; break;
            case Order::STATUS_DELIVERED: $attrs['delivered_at']    = $order->delivered_at ?? $now; break;
            case Order::STATUS_COMPLETED: $attrs['acknowledged_at'] = $order->acknowledged_at ?? $now;
                                          $attrs['completed_at']    = $order->completed_at ?? $now; break;
            case Order::STATUS_CANCELLED: $attrs['cancelled_at']    = $order->cancelled_at ?? $now;
                                          if (!empty($data['note'])) $attrs['cancel_reason'] = $data['note']; break;
            case Order::STATUS_DECLINED:  if (!empty($data['note'])) $attrs['decline_reason'] = $data['note']; break;
        }
        $order->update($attrs);

        return back()->with('status', "Order {$order->reference} set to {$data['status']}.");
    }
}
