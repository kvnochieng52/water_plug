<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Models\Promotion;
use App\Models\PromoCode;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Storage;

class PromotionController extends Controller
{
    /** Live supplier promotions for the home screen rail. */
    public function index(Request $request): JsonResponse
    {
        $limit = max(1, min((int) $request->query('limit', 20), 50));
        $now = now();

        $promos = Promotion::query()
            ->with('supplier:id,business_name,profile_photo,rating_avg,rating_count')
            ->where('active', true)
            ->where(function ($q) use ($now) {
                $q->whereNull('expires_at')->orWhere('expires_at', '>=', $now);
            })
            ->where(function ($q) use ($now) {
                $q->whereNull('starts_at')->orWhere('starts_at', '<=', $now);
            })
            ->latest('id')
            ->limit($limit)
            ->get()
            ->map(fn (Promotion $p) => [
                'id'            => $p->id,
                'supplier_id'   => $p->supplier_id,
                'supplier_name' => $p->supplier?->business_name,
                'supplier_logo' => $p->supplier?->profile_photo
                    ? url(Storage::url($p->supplier->profile_photo))
                    : null,
                'title'         => $p->title,
                'description'   => $p->description,
                'discount_pct'  => $p->discount_pct,
                'image_url'     => $p->image_path ? url(Storage::url($p->image_path)) : null,
                'expires_at'    => $p->expires_at?->toIso8601String(),
            ]);

        return response()->json(['data' => $promos]);
    }

    /** Validate a promo code without placing an order (optional UX hint). */
    public function validateCode(Request $request): JsonResponse
    {
        $data = $request->validate([
            'code' => ['required', 'string', 'max:40'],
        ]);
        $promo = PromoCode::whereRaw('UPPER(code) = ?', [strtoupper($data['code'])])->first();
        if (!$promo || !$promo->isValid()) {
            return response()->json([
                'valid' => false,
                'message' => 'Promo code is invalid or has expired.',
            ], 404);
        }
        return response()->json([
            'valid' => true,
            'discount_pct' => $promo->discount_pct,
            'description' => $promo->description,
        ]);
    }
}
