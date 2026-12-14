<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Models\Dispute;
use App\Models\Order;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

class DisputeController extends Controller
{
    /** The signed-in user raises a dispute on an order they own. */
    public function store(Request $request, Order $order): JsonResponse
    {
        $user = $request->user();

        $role = null;
        if ($user->role === 'consumer' && $user->consumer
            && $order->consumer_id === $user->consumer->id) {
            $role = 'consumer';
        } elseif ($user->role === 'supplier' && $user->supplier
            && $order->supplier_id === $user->supplier->id) {
            $role = 'supplier';
        }
        abort_unless($role, 403, 'You are not a party to this order.');

        if ($order->disputes()->where('status', Dispute::STATUS_OPEN)->exists()) {
            return response()->json([
                'message' => 'A dispute is already open on this order.',
            ], 409);
        }

        $data = $request->validate([
            'description' => ['required', 'string', 'min:10', 'max:2000'],
        ]);

        $dispute = Dispute::create([
            'order_id' => $order->id,
            'raised_by_user_id' => $user->id,
            'raised_by_role' => $role,
            'description' => $data['description'],
            'status' => Dispute::STATUS_OPEN,
        ]);

        return response()->json(['dispute' => $dispute], 201);
    }

    /** List disputes raised on orders the user owns. */
    public function index(Request $request): JsonResponse
    {
        $user = $request->user();
        $query = Dispute::query()->with(['order:id,reference,status']);
        if ($user->role === 'consumer' && $user->consumer) {
            $query->whereHas('order', fn ($q) => $q->where('consumer_id', $user->consumer->id));
        } elseif ($user->role === 'supplier' && $user->supplier) {
            $query->whereHas('order', fn ($q) => $q->where('supplier_id', $user->supplier->id));
        } else {
            return response()->json(['data' => []]);
        }
        return response()->json(['data' => $query->latest()->get()]);
    }
}
