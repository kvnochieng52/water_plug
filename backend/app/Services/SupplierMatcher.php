<?php

namespace App\Services;

use App\Models\Supplier;
use Illuminate\Support\Collection;

class SupplierMatcher
{
    public function nearby(int $areaId, int $capacityId, ?float $lat, ?float $lng, int $limit = 5): Collection
    {
        $suppliers = Supplier::query()
            ->with(['user:id,name,phone', 'capacities' => fn ($q) => $q->where('capacity_id', $capacityId)])
            ->where('status', 'approved')
            ->where('available', true)
            ->whereHas('areas', fn ($q) => $q->where('areas.id', $areaId))
            ->whereHas('capacities', fn ($q) => $q->where('capacities.id', $capacityId))
            ->orderByDesc('rating_avg')
            ->limit($limit * 3)
            ->get();

        if ($lat !== null && $lng !== null) {
            $suppliers = $suppliers->map(function (Supplier $s) use ($lat, $lng) {
                $s->distance_km = ($s->base_lat && $s->base_lng)
                    ? $this->haversine($lat, $lng, $s->base_lat, $s->base_lng)
                    : null;
                return $s;
            })->sortBy(fn ($s) => $s->distance_km ?? PHP_FLOAT_MAX)->values();
        }

        return $suppliers->take($limit);
    }

    protected function haversine(float $lat1, float $lng1, float $lat2, float $lng2): float
    {
        $r = 6371.0;
        $dLat = deg2rad($lat2 - $lat1);
        $dLng = deg2rad($lng2 - $lng1);
        $a = sin($dLat / 2) ** 2 + cos(deg2rad($lat1)) * cos(deg2rad($lat2)) * sin($dLng / 2) ** 2;
        return 2 * $r * asin(sqrt($a));
    }
}
