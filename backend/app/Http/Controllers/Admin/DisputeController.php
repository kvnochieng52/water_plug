<?php

namespace App\Http\Controllers\Admin;

use App\Http\Controllers\Controller;
use App\Models\Dispute;
use Illuminate\Http\RedirectResponse;
use Illuminate\Http\Request;
use Illuminate\View\View;

class DisputeController extends Controller
{
    public function index(Request $request): View
    {
        $status = $request->query('status');
        $disputes = Dispute::query()
            ->with([
                'order:id,reference,consumer_id,supplier_id,status,price_kes',
                'order.consumer.user:id,name',
                'order.supplier:id,business_name',
                'raisedBy:id,name,role',
            ])
            ->when($status, fn ($q) => $q->where('status', $status))
            ->latest()
            ->paginate(20)
            ->withQueryString();
        return view('admin.disputes.index', [
            'disputes' => $disputes,
            'status' => $status,
        ]);
    }

    public function resolve(Request $request, Dispute $dispute): RedirectResponse
    {
        $data = $request->validate([
            'outcome' => ['required', 'in:resolved_consumer,resolved_supplier,cancelled'],
            'note'    => ['nullable', 'string', 'max:2000'],
        ]);
        $dispute->update([
            'status' => $data['outcome'],
            'resolution_note' => $data['note'] ?? null,
            'resolved_by_user_id' => auth()->id(),
            'resolved_at' => now(),
        ]);
        return back()->with('status', "Dispute #{$dispute->id} marked {$data['outcome']}.");
    }
}
