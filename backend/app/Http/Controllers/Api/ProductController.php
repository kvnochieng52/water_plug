<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Models\Supplier;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Storage;

class ProductController extends Controller
{
    /**
     * Product listing with optional search parameters:
     *   litres : int — only return capacities that exactly match
     *   lat,lng: float — enable distance ranking from the consumer's pin
     *   limit  : int (default 20, max 100)
     *
     * With no params, returns a shuffled sample for the "Fresh products" rail.
     * With litres + location, returns matches ordered by distance (closest
     * first; suppliers without coordinates land at the end).
     */
    public function index(Request $request): JsonResponse
    {
        $limit = max(1, min((int) $request->query('limit', 20), 100));
        $litres = $request->query('litres');
        $lat = $request->query('lat');
        $lng = $request->query('lng');
        $supplierId = $request->query('supplier_id');
        $priceMin = $request->query('price_min');
        $priceMax = $request->query('price_max');
        $litres = $litres === null ? null : (float) $litres;
        $lat = $lat === null ? null : (float) $lat;
        $lng = $lng === null ? null : (float) $lng;
        $supplierId = $supplierId === null ? null : (int) $supplierId;
        $priceMin = $priceMin === null ? null : (float) $priceMin;
        $priceMax = $priceMax === null ? null : (float) $priceMax;

        $suppliers = Supplier::query()
            ->with(['user:id,name,phone', 'capacities' => function ($q) use ($litres, $priceMin, $priceMax) {
                if ($litres !== null) {
                    $q->where('capacities.litres', $litres);
                }
                if ($priceMin !== null) {
                    $q->where('supplier_capacity.price_kes', '>=', $priceMin);
                }
                if ($priceMax !== null) {
                    $q->where('supplier_capacity.price_kes', '<=', $priceMax);
                }
            }])
            ->where('status', Supplier::STATUS_APPROVED)
            ->when($supplierId !== null, fn ($q) => $q->where('id', $supplierId))
            ->get();

        $rows = [];
        foreach ($suppliers as $s) {
            $distanceKm = ($lat !== null && $lng !== null && $s->base_lat !== null && $s->base_lng !== null)
                ? $this->haversine($lat, $lng, (float) $s->base_lat, (float) $s->base_lng)
                : null;

            foreach ($s->capacities as $c) {
                $photo = $c->pivot->photo ?? null;
                $rows[] = [
                    'id'              => $c->pivot->id ?? null,
                    'capacity_id'     => $c->id,
                    'capacity_label'  => $c->label,
                    'litres'          => (float) $c->litres,
                    'price_kes'       => (float) $c->pivot->price_kes,
                    'description'     => $c->pivot->description ?? null,
                    'photo_url'       => $photo ? url(Storage::url($photo)) : null,
                    'distance_km'     => $distanceKm,
                    'created_at'      => $c->pivot->created_at?->toIso8601String(),
                    // Internal sort key — stripped before returning.
                    '_created_ts'     => $c->pivot->created_at?->getTimestamp() ?? 0,
                    'supplier'        => [
                        'id'            => $s->id,
                        'business_name' => $s->business_name ?? $s->user?->name,
                        'phone'         => $s->user?->phone,
                        'rating_avg'    => (float) $s->rating_avg,
                        'rating_count'  => (int) $s->rating_count,
                        'logo_url'      => $s->profile_photo
                            ? url(Storage::url($s->profile_photo))
                            : null,
                        'available'     => (bool) $s->available,
                        'base_address'  => $s->base_address,
                    ],
                ];
            }
        }

        if ($lat !== null && $lng !== null) {
            // Nearest first; rows without a known distance sink to the bottom.
            usort($rows, function ($a, $b) {
                $da = $a['distance_km'] ?? PHP_FLOAT_MAX;
                $db = $b['distance_km'] ?? PHP_FLOAT_MAX;
                return $da <=> $db;
            });
        } else {
            // Default — newest first (home "Fresh products" rail).
            usort($rows, fn ($a, $b) => $b['_created_ts'] <=> $a['_created_ts']);
        }
        $rows = array_slice($rows, 0, $limit);
        // Hide the internal sort key before serialising.
        foreach ($rows as &$r) {
            unset($r['_created_ts']);
        }
        unset($r);

        return response()->json(['data' => $rows]);
    }

    protected function haversine(float $lat1, float $lng1, float $lat2, float $lng2): float
    {
        $r = 6371.0;
        $dLat = deg2rad($lat2 - $lat1);
        $dLng = deg2rad($lng2 - $lng1);
        $a = sin($dLat / 2) ** 2
            + cos(deg2rad($lat1)) * cos(deg2rad($lat2)) * sin($dLng / 2) ** 2;
        return 2 * $r * asin(sqrt($a));
    }
}
