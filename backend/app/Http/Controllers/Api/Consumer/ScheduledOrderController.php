<?php

namespace App\Http\Controllers\Api\Consumer;

use App\Http\Controllers\Controller;
use App\Models\ScheduledOrder;
use App\Models\Supplier;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Validation\Rule;

class ScheduledOrderController extends Controller
{
    public function index(Request $request): JsonResponse
    {
        $consumer = $request->user()->consumer;
        if (!$consumer) {
            return response()->json(['message' => 'Not a consumer account'], 403);
        }
        $schedules = ScheduledOrder::query()
            ->with(['supplier:id,business_name', 'capacity:id,label,litres'])
            ->where('consumer_id', $consumer->id)
            ->latest()
            ->get();
        return response()->json(['data' => $schedules]);
    }

    public function store(Request $request): JsonResponse
    {
        $consumer = $request->user()->consumer;
        if (!$consumer) {
            return response()->json(['message' => 'Not a consumer account'], 403);
        }

        $data = $request->validate([
            'supplier_id'           => ['required', 'integer', 'exists:suppliers,id'],
            'capacity_id'           => ['required', 'integer', 'exists:capacities,id'],
            'quantity'              => ['nullable', 'integer', 'min:1', 'max:999'],
            'delivery_address'      => ['required', 'string', 'max:255'],
            'delivery_lat'          => ['nullable', 'numeric', 'between:-90,90'],
            'delivery_lng'          => ['nullable', 'numeric', 'between:-180,180'],
            'delivery_contact_name' => ['nullable', 'string', 'max:120'],
            'delivery_contact_phone'=> ['nullable', 'regex:/^\+?\d{9,15}$/'],
            'notes'                 => ['nullable', 'string', 'max:500'],
            'recurrence'            => ['required', Rule::in(['once', 'weekly'])],
            'next_run_at'           => ['required', 'date', 'after:now'],
        ]);

        $supplier = Supplier::where('id', $data['supplier_id'])
            ->where('status', Supplier::STATUS_APPROVED)
            ->whereHas('capacities', fn ($q) => $q->where('capacities.id', $data['capacity_id']))
            ->first();
        if (!$supplier) {
            return response()->json([
                'message' => 'Supplier no longer offers this capacity.',
            ], 422);
        }

        $schedule = ScheduledOrder::create([
            ...$data,
            'consumer_id' => $consumer->id,
            'quantity' => $data['quantity'] ?? 1,
            'active' => true,
        ]);

        return response()->json(['schedule' => $schedule->fresh()], 201);
    }

    public function destroy(Request $request, ScheduledOrder $schedule): JsonResponse
    {
        $consumer = $request->user()->consumer;
        if (!$consumer || $schedule->consumer_id !== $consumer->id) {
            return response()->json(['message' => 'Not yours.'], 403);
        }
        $schedule->delete();
        return response()->json(['message' => 'Schedule removed.']);
    }
}
