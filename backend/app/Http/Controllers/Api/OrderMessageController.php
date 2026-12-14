<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Models\Order;
use App\Models\OrderMessage;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Validation\Rule;

class OrderMessageController extends Controller
{
    /**
     * Thread of messages for an order. Both the consumer and the supplier
     * can read it; other users 403.
     */
    public function index(Request $request, Order $order): JsonResponse
    {
        $role = $this->roleFor($request, $order);

        // Mark incoming (other side's) messages as read.
        OrderMessage::where('order_id', $order->id)
            ->where('sender_role', $role === 'consumer' ? 'supplier' : 'consumer')
            ->whereNull('read_at')
            ->update(['read_at' => now()]);

        $messages = OrderMessage::where('order_id', $order->id)
            ->orderBy('created_at')
            ->get();

        return response()->json([
            'data' => $messages,
            'my_role' => $role,
            'canned' => $role === 'consumer'
                ? OrderMessage::CANNED_CONSUMER
                : OrderMessage::CANNED_SUPPLIER,
        ]);
    }

    /**
     * Send a message. Canned messages must come from the right side's
     * approved list; custom messages are free-text (500 chars max).
     */
    public function store(Request $request, Order $order): JsonResponse
    {
        $role = $this->roleFor($request, $order);

        $data = $request->validate([
            'body' => ['required', 'string', 'max:500'],
            'kind' => ['sometimes', Rule::in(['canned', 'custom'])],
        ]);

        $message = OrderMessage::create([
            'order_id'    => $order->id,
            'sender_id'   => $request->user()->id,
            'sender_role' => $role,
            'body'        => $data['body'],
            'kind'        => $data['kind'] ?? 'custom',
        ]);

        return response()->json(['message' => $message], 201);
    }

    /**
     * Unread count for the current user on this order. Used by the UI to
     * badge the "Messages" button.
     */
    public function unreadCount(Request $request, Order $order): JsonResponse
    {
        $role = $this->roleFor($request, $order);
        $count = OrderMessage::where('order_id', $order->id)
            ->where('sender_role', $role === 'consumer' ? 'supplier' : 'consumer')
            ->whereNull('read_at')
            ->count();
        return response()->json(['count' => $count]);
    }

    /**
     * Resolve which side of the order the signed-in user sits on, or 403.
     */
    protected function roleFor(Request $request, Order $order): string
    {
        $user = $request->user();
        if ($user->role === 'consumer' && $user->consumer
            && $order->consumer_id === $user->consumer->id) {
            return 'consumer';
        }
        if ($user->role === 'supplier' && $user->supplier
            && $order->supplier_id === $user->supplier->id) {
            return 'supplier';
        }
        abort(403, 'You are not a party to this order.');
    }
}
