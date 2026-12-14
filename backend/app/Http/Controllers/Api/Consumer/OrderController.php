<?php

namespace App\Http\Controllers\Api\Consumer;

use App\Http\Controllers\Controller;
use App\Mail\OrderCancelledMail;
use App\Mail\OrderCompletedMail;
use App\Mail\OrderReceivedMail;
use App\Models\Order;
use App\Models\Payment;
use App\Models\PromoCode;
use App\Models\Review;
use App\Models\Setting;
use App\Models\Supplier;
use App\Services\SupplierMatcher;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Log;
use Illuminate\Support\Facades\Mail;

class OrderController extends Controller
{
    public const ORDER_TTL_MINUTES = 30;

    public function store(Request $request, SupplierMatcher $matcher): JsonResponse
    {
        $data = $request->validate([
            // area_id is optional now — when the consumer orders directly from
            // a product in search results we fall back to the supplier's first
            // served area.
            'area_id'          => ['nullable', 'integer', 'exists:areas,id'],
            'capacity_id'      => ['required', 'integer', 'exists:capacities,id'],
            'quantity'         => ['nullable', 'integer', 'min:1', 'max:999'],
            'delivery_address' => ['required', 'string', 'max:255'],
            'delivery_contact_name'  => ['nullable', 'string', 'max:120'],
            'delivery_contact_phone' => ['nullable', 'regex:/^\+?\d{9,15}$/'],
            'delivery_lat' => ['nullable', 'numeric', 'between:-90,90'],
            'delivery_lng' => ['nullable', 'numeric', 'between:-180,180'],
            'supplier_id'  => ['nullable', 'integer', 'exists:suppliers,id'],
            'notes'        => ['nullable', 'string', 'max:500'],
            'promo_code'   => ['nullable', 'string', 'max:40'],
        ]);

        $consumer = $request->user()->consumer;
        if (!$consumer) {
            return response()->json(['message' => 'Not a consumer account'], 403);
        }

        // Find a supplier — either the one the consumer chose or the nearest match.
        // When ordering directly from a product card, availability isn't strictly
        // required (the UI already filtered to approved suppliers), so only
        // enforce approval + capacity match here.
        $supplier = !empty($data['supplier_id'])
            ? Supplier::query()
                ->where('id', $data['supplier_id'])
                ->where('status', Supplier::STATUS_APPROVED)
                ->whereHas('capacities', fn ($q) => $q->where('capacities.id', $data['capacity_id']))
                ->first()
            : ($data['area_id'] !== null
                ? $matcher->nearby(
                    (int) $data['area_id'],
                    (int) $data['capacity_id'],
                    $data['delivery_lat'] ?? null,
                    $data['delivery_lng'] ?? null,
                    1,
                )->first()
                : null);

        if (!$supplier) {
            return response()->json([
                'message' => 'No suppliers available for this area and capacity right now.',
            ], 422);
        }

        $pivotRow = $supplier->capacities()
            ->where('capacities.id', $data['capacity_id'])
            ->first();

        $unitPrice  = (float) ($pivotRow?->pivot?->price_kes ?? 0);
        $unitLitres = (float) ($pivotRow?->litres ?? 0);
        $quantity   = (int) ($data['quantity'] ?? 1);

        if ($unitPrice <= 0 || $unitLitres <= 0) {
            return response()->json([
                'message' => 'Supplier does not offer this capacity any more.',
            ], 422);
        }

        $totalLitres = $unitLitres * $quantity;
        $totalPrice  = $unitPrice * $quantity;

        if ($supplier->min_order_litres && $totalLitres < $supplier->min_order_litres) {
            return response()->json([
                'message' => "Supplier minimum order is {$supplier->min_order_litres} L.",
            ], 422);
        }
        if ($supplier->max_order_litres && $totalLitres > $supplier->max_order_litres) {
            return response()->json([
                'message' => "Supplier maximum order is {$supplier->max_order_litres} L.",
            ], 422);
        }

        // Apply promo code if provided. Invalid codes = 422 so the user
        // can correct their typo instead of silently ignoring the discount.
        $promoCode = null;
        $discount = 0.0;
        if (!empty($data['promo_code'])) {
            $promoCode = PromoCode::whereRaw('UPPER(code) = ?', [strtoupper($data['promo_code'])])->first();
            if (!$promoCode || !$promoCode->isValid()) {
                return response()->json([
                    'message' => 'Promo code is invalid or has expired.',
                ], 422);
            }
            $discount = $promoCode->discountFor($totalPrice);
            $totalPrice = max(0, $totalPrice - $discount);
        }

        $commissionPct = (float) Setting::get('commission_pct', 5);
        $commission = round($totalPrice * $commissionPct / 100, 2);

        // area_id is nullable from the client; fall back to one of the
        // supplier's served areas so the DB row still has the context.
        $areaId = $data['area_id'] ?? $supplier->areas()->value('areas.id');
        if (!$areaId) {
            // Last-ditch fallback so we never explode on NOT NULL.
            $areaId = \App\Models\Area::query()->value('id');
        }
        if (!$areaId) {
            return response()->json([
                'message' => 'No area available for this order.',
            ], 422);
        }

        // Order is created in PENDING. Supplier must accept before anything moves.
        $order = Order::create([
            'consumer_id'   => $consumer->id,
            'supplier_id'   => $supplier->id,
            'area_id'       => $areaId,
            'capacity_id'   => $data['capacity_id'],
            'litres'        => $totalLitres,
            'quantity'      => $quantity,
            'price_kes'     => $totalPrice,
            'commission_kes'=> $commission,
            'promo_code_id' => $promoCode?->id,
            'discount_kes'  => $discount,
            'delivery_address' => $data['delivery_address'],
            'delivery_contact_name'  => $data['delivery_contact_name'] ?? $request->user()->name,
            'delivery_contact_phone' => $data['delivery_contact_phone'] ?? $request->user()->phone,
            'delivery_lat'  => $data['delivery_lat'] ?? $consumer->default_lat,
            'delivery_lng'  => $data['delivery_lng'] ?? $consumer->default_lng,
            'eta_minutes'   => $supplier->average_delivery_minutes,
            'notes'         => $data['notes'] ?? null,
            'status'        => Order::STATUS_PENDING,
            'expires_at'    => now()->addMinutes(self::ORDER_TTL_MINUTES),
        ]);

        if ($promoCode) {
            $promoCode->increment('used_count');
        }

        $order->load('supplier.user:id,name,phone,email', 'capacity', 'area');

        $supplierEmail = $order->supplier?->user?->email;
        if ($supplierEmail) {
            try {
                Mail::to($supplierEmail)->send(new OrderReceivedMail($order));
            } catch (\Throwable $e) {
                Log::warning('OrderReceivedMail failed: '.$e->getMessage(), [
                    'order_id' => $order->id,
                ]);
            }
        }

        return response()->json([
            'order' => $order,
            'message' => 'Order placed — waiting for supplier to accept. No payment required now; you will acknowledge delivery when the water arrives.',
        ], 201);
    }

    public function index(Request $request): JsonResponse
    {
        $consumer = $request->user()->consumer;
        abort_unless($consumer, 403);

        $query = Order::where('consumer_id', $consumer->id)
            ->with(['supplier.user:id,name,phone', 'capacity', 'area'])
            ->latest();

        if ($status = $request->query('status')) {
            $query->where('status', $status);
        }
        if ($request->boolean('active')) {
            $query->whereIn('status', Order::ACTIVE_STATUSES);
        }

        return response()->json($query->paginate(20));
    }

    public function show(Request $request, Order $order): JsonResponse
    {
        abort_unless($order->consumer_id === $request->user()->consumer?->id, 403);

        $order->load('supplier.user:id,name,phone', 'supplier:id,user_id,business_name,vehicle_registration,vehicle_type,rating_avg,rating_count', 'capacity', 'area', 'review');

        return response()->json([
            'order' => $order,
            'timeline' => $order->timeline(),
            'can_acknowledge' => $order->status === Order::STATUS_DELIVERED,
            'can_cancel' => $order->status === Order::STATUS_PENDING,
            'can_review' => $order->status === Order::STATUS_COMPLETED && !$order->review,
        ]);
    }

    /**
     * Consumer acknowledges that water was received.
     * No payment is captured — the platform just records the acknowledgement
     * and the commission is tracked for post-MVP settlement with the supplier.
     */
    public function acknowledge(Request $request, Order $order): JsonResponse
    {
        abort_unless($order->consumer_id === $request->user()->consumer?->id, 403);
        abort_unless($order->status === Order::STATUS_DELIVERED, 409, 'Order not yet marked delivered by supplier.');

        $data = $request->validate([
            'note' => ['nullable', 'string', 'max:500'],
        ]);

        DB::transaction(function () use ($order, $data) {
            $order->update([
                'status'          => Order::STATUS_COMPLETED,
                'acknowledged_at' => now(),
                'completed_at'    => now(),
                'acknowledgement_note' => $data['note'] ?? null,
            ]);

            // Commission is tracked, not charged — settled offline per REQUIREMENTS §3.5.
            Payment::create([
                'payable_type' => Order::class,
                'payable_id'   => $order->id,
                'kind'         => Payment::KIND_ORDER_COMMISSION,
                'amount_kes'   => $order->commission_kes,
                'provider'     => 'internal',
                'status'       => 'tracked',
            ]);

            if ($order->supplier) {
                $order->supplier()->increment('completed_orders');
            }

            // Referral reward on the consumer's first completed order.
            // Mints a one-time 10%-off promo code for both the referrer
            // and the referred user, reusing the shared promo_codes table.
            $consumerUser = $order->consumer?->user;
            if ($consumerUser
                && $consumerUser->referred_by_user_id
                && !$consumerUser->referral_reward_issued) {
                $referrer = \App\Models\User::find($consumerUser->referred_by_user_id);
                if ($referrer) {
                    \App\Models\PromoCode::create([
                        'code' => 'REF-'.strtoupper(\Illuminate\Support\Str::random(6)),
                        'description' => "Referral reward for {$referrer->name}",
                        'discount_pct' => 10,
                        'max_uses' => 1,
                        'expires_at' => now()->addMonths(3),
                        'active' => true,
                    ]);
                    \App\Models\PromoCode::create([
                        'code' => 'WELCOME-'.strtoupper(\Illuminate\Support\Str::random(6)),
                        'description' => "Thanks for joining via a referral, {$consumerUser->name}",
                        'discount_pct' => 10,
                        'max_uses' => 1,
                        'expires_at' => now()->addMonths(3),
                        'active' => true,
                    ]);
                    $consumerUser->update(['referral_reward_issued' => true]);
                }
            }
        });

        $fresh = $order->fresh([
            'consumer.user:id,name,phone,email',
            'supplier.user:id,name,phone,email',
            'capacity',
            'area',
        ]);

        $supplierEmail = $fresh?->supplier?->user?->email;
        if ($supplierEmail && $fresh) {
            try {
                Mail::to($supplierEmail)->send(
                    new OrderCompletedMail($fresh, 'supplier')
                );
            } catch (\Throwable $e) {
                Log::warning('OrderCompletedMail (supplier) failed: '.$e->getMessage(), [
                    'order_id' => $order->id,
                ]);
            }
        }
        $consumerEmail = $fresh?->consumer?->user?->email;
        if ($consumerEmail && $fresh) {
            try {
                Mail::to($consumerEmail)->send(
                    new OrderCompletedMail($fresh, 'consumer')
                );
            } catch (\Throwable $e) {
                Log::warning('OrderCompletedMail (consumer) failed: '.$e->getMessage(), [
                    'order_id' => $order->id,
                ]);
            }
        }

        return response()->json([
            'order' => $fresh,
            'message' => 'Delivery acknowledged. Thanks for using WaterPlug!',
        ]);
    }

    public function cancel(Request $request, Order $order): JsonResponse
    {
        abort_unless($order->consumer_id === $request->user()->consumer?->id, 403);
        abort_unless($order->status === Order::STATUS_PENDING, 409, 'Can only cancel while still pending.');

        $data = $request->validate([
            'reason' => ['nullable', 'string', 'max:255'],
        ]);

        $order->update([
            'status'       => Order::STATUS_CANCELLED,
            'cancelled_at' => now(),
            'cancel_reason'=> $data['reason'] ?? null,
        ]);

        $fresh = $order->fresh([
            'consumer.user:id,name,phone,email',
            'supplier.user:id,name,phone,email',
            'capacity',
        ]);
        $supplierEmail = $fresh?->supplier?->user?->email;
        if ($supplierEmail && $fresh) {
            try {
                Mail::to($supplierEmail)->send(new OrderCancelledMail(
                    $fresh,
                    'consumer',
                    $data['reason'] ?? null,
                ));
            } catch (\Throwable $e) {
                Log::warning('OrderCancelledMail (to supplier) failed: '.$e->getMessage(), [
                    'order_id' => $order->id,
                ]);
            }
        }

        return response()->json(['order' => $fresh]);
    }

    public function review(Request $request, Order $order): JsonResponse
    {
        $data = $request->validate([
            'stars'    => ['required', 'integer', 'between:1,5'],
            'comment'  => ['nullable', 'string', 'max:500'],
            'photos'   => ['sometimes', 'array', 'max:3'],
            'photos.*' => ['image', 'mimes:jpg,jpeg,png,webp', 'max:5120'],
        ]);

        $consumer = $request->user()->consumer;
        abort_unless($order->consumer_id === $consumer?->id, 403);
        abort_unless($order->status === Order::STATUS_COMPLETED, 409, 'Can only review completed orders');
        abort_if($order->review()->exists(), 409, 'Order already reviewed');

        $review = DB::transaction(function () use ($order, $consumer, $data, $request) {
            $review = Review::create([
                'order_id'    => $order->id,
                'consumer_id' => $consumer->id,
                'supplier_id' => $order->supplier_id,
                'stars'       => $data['stars'],
                'comment'     => $data['comment'] ?? null,
            ]);

            // Optional photos up to 3.
            foreach ((array) $request->file('photos') as $file) {
                $path = $file->store('review_photos', 'public');
                \App\Models\ReviewPhoto::create([
                    'review_id' => $review->id,
                    'path'      => $path,
                ]);
            }

            $agg = Review::where('supplier_id', $order->supplier_id)
                ->selectRaw('AVG(stars) as avg, COUNT(*) as count')
                ->first();

            $order->supplier?->update([
                'rating_avg'   => round((float) $agg->avg, 2),
                'rating_count' => (int) $agg->count,
            ]);

            return $review->load('photos');
        });

        return response()->json(['review' => $review], 201);
    }
}
