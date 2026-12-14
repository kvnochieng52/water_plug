<?php

namespace App\Http\Controllers\Admin;

use App\Http\Controllers\Controller;
use App\Models\Order;
use App\Models\Supplier;
use Illuminate\Http\RedirectResponse;
use Illuminate\Http\Request;
use Illuminate\View\View;

class SupplierController extends Controller
{
    public function index(Request $request): View
    {
        $q = $request->query('q');
        $status = $request->query('status');

        $suppliers = Supplier::query()
            ->with('user:id,name,phone')
            ->when($status, fn ($b) => $b->where('status', $status))
            ->when($q, fn ($b) => $b->where(function ($w) use ($q) {
                $w->where('business_name', 'like', "%$q%")
                    ->orWhereHas('user', fn ($u) => $u
                        ->where('name', 'like', "%$q%")
                        ->orWhere('phone', 'like', "%$q%"));
            }))
            ->withCount(['orders', 'capacities', 'branches'])
            ->orderByDesc('id')
            ->paginate(20)
            ->withQueryString();

        return view('admin.suppliers.index', [
            'suppliers' => $suppliers,
            'q' => $q,
            'status' => $status,
        ]);
    }

    public function show(Supplier $supplier): View
    {
        $supplier->load([
            'user:id,name,phone,email',
            'areas:id,name,region',
            'capacities',
            'branches',
        ]);
        $orders = Order::where('supplier_id', $supplier->id)
            ->latest()
            ->limit(20)
            ->get();
        return view('admin.suppliers.show', [
            'supplier' => $supplier,
            'orders' => $orders,
        ]);
    }

    public function approve(Supplier $supplier): RedirectResponse
    {
        $supplier->update([
            'status' => Supplier::STATUS_APPROVED,
            'available' => true,
            'verified_at' => now(),
            'verified_by' => auth()->id(),
            'rejection_reason' => null,
        ]);
        return back()->with('status', "Supplier #{$supplier->id} approved.");
    }

    public function reject(Supplier $supplier, Request $request): RedirectResponse
    {
        $data = $request->validate([
            'reason' => ['nullable', 'string', 'max:500'],
        ]);
        $supplier->update([
            'status' => Supplier::STATUS_REJECTED,
            'available' => false,
            'rejection_reason' => $data['reason'] ?? null,
        ]);
        return back()->with('status', "Supplier #{$supplier->id} rejected.");
    }

    public function suspend(Supplier $supplier): RedirectResponse
    {
        $supplier->update([
            'status' => Supplier::STATUS_SUSPENDED,
            'available' => false,
        ]);
        return back()->with('status', "Supplier #{$supplier->id} suspended.");
    }

    public function reactivate(Supplier $supplier): RedirectResponse
    {
        $supplier->update([
            'status' => Supplier::STATUS_APPROVED,
            'available' => true,
        ]);
        return back()->with('status', "Supplier #{$supplier->id} reactivated.");
    }

    /**
     * Set verified_at on an already-approved supplier. Separate from
     * approve() so verification can be revoked/re-granted independently.
     */
    public function verify(Supplier $supplier): RedirectResponse
    {
        $supplier->update([
            'verified_at' => now(),
            'verified_by' => auth()->id(),
        ]);
        return back()->with('status', "Supplier #{$supplier->id} marked as verified.");
    }

    public function revokeVerification(Supplier $supplier): RedirectResponse
    {
        $supplier->update([
            'verified_at' => null,
            'verified_by' => null,
        ]);
        return back()->with('status', "Supplier #{$supplier->id} verification revoked.");
    }
}
