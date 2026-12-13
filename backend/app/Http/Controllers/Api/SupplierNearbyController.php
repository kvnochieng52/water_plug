<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Services\SupplierMatcher;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

class SupplierNearbyController extends Controller
{
    public function __invoke(Request $request, SupplierMatcher $matcher): JsonResponse
    {
        $data = $request->validate([
            'area_id'     => ['required', 'integer', 'exists:areas,id'],
            'capacity_id' => ['required', 'integer', 'exists:capacities,id'],
            'lat'         => ['nullable', 'numeric', 'between:-90,90'],
            'lng'         => ['nullable', 'numeric', 'between:-180,180'],
            'limit'       => ['nullable', 'integer', 'min:1', 'max:20'],
        ]);

        $suppliers = $matcher->nearby(
            (int) $data['area_id'],
            (int) $data['capacity_id'],
            $data['lat'] ?? null,
            $data['lng'] ?? null,
            (int) ($data['limit'] ?? 5),
        );

        return response()->json([
            'data' => $suppliers->map(fn ($s) => [
                'id'            => $s->id,
                'business_name' => $s->business_name ?? $s->user->name,
                'tagline'       => $s->tagline,
                'phone'         => $s->user->phone,
                'rating_avg'    => (float) $s->rating_avg,
                'rating_count'  => $s->rating_count,
                'completed_orders' => (int) $s->completed_orders,
                'price_kes'     => (float) ($s->capacities->first()?->pivot?->price_kes ?? 0),
                'distance_km'   => $s->distance_km ?? null,
                'water_source'  => $s->water_source,
                'water_treated' => (bool) $s->water_treated,
                'potable'       => (bool) $s->potable,
                'vehicle_type'  => $s->vehicle_type,
                'tank_material' => $s->tank_material,
                'average_delivery_minutes' => $s->average_delivery_minutes,
                'offers_emergency_delivery' => (bool) $s->offers_emergency_delivery,
                'languages'     => $s->languages_spoken,
            ]),
        ]);
    }
}
