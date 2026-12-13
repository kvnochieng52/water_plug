<?php

namespace App\Http\Controllers\Admin;

use App\Http\Controllers\Controller;
use App\Models\Consumer;
use App\Models\Order;
use App\Models\Payment;
use App\Models\Supplier;
use App\Models\User;
use Illuminate\View\View;

class DashboardController extends Controller
{
    public function index(): View
    {
        $byStatus = Order::query()
            ->selectRaw('status, COUNT(*) as c')
            ->groupBy('status')
            ->pluck('c', 'status')
            ->toArray();

        $recentOrders = Order::with(['consumer.user:id,name,phone', 'supplier.user:id,name', 'supplier:id,user_id,business_name'])
            ->latest()
            ->limit(8)
            ->get();

        $pendingSuppliers = Supplier::with('user:id,name,phone')
            ->where('status', Supplier::STATUS_PENDING)
            ->latest()
            ->limit(8)
            ->get();

        return view('admin.dashboard', [
            'stats' => [
                'users'           => User::count(),
                'suppliers'       => Supplier::count(),
                'consumers'       => Consumer::count(),
                'orders'          => Order::count(),
                'orders_active'   => Order::whereIn('status', Order::ACTIVE_STATUSES)->count(),
                'orders_completed'=> Order::where('status', Order::STATUS_COMPLETED)->count(),
                'pending_suppliers' => Supplier::where('status', Supplier::STATUS_PENDING)->count(),
                'commission_tracked' => (float) Payment::where('kind', Payment::KIND_ORDER_COMMISSION)->sum('amount_kes'),
            ],
            'byStatus'        => $byStatus,
            'recentOrders'    => $recentOrders,
            'pendingSuppliers'=> $pendingSuppliers,
        ]);
    }
}
