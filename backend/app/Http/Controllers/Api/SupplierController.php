<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Models\Supplier;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Storage;

class SupplierController extends Controller
{
    /**
     * Public directory of approved suppliers, newest first. Returns just
     * enough for the consumer home rail / "Recently registered" list.
     */
    public function index(Request $request): JsonResponse
    {
        $limit = (int) $request->query('limit', 20);
        $limit = max(1, min($limit, 100));
        $minRating = $request->query('min_rating');

        $suppliers = Supplier::query()
            ->with(['user:id,name,phone', 'branches', 'capacities', 'areas'])
            ->where('status', Supplier::STATUS_APPROVED)
            ->when($minRating !== null,
                fn ($q) => $q->where('rating_avg', '>=', (float) $minRating))
            ->latest('created_at')
            ->limit($limit)
            ->get();

        return response()->json([
            'data' => $suppliers->map(function (Supplier $s) {
                $minPrice = $s->capacities->pluck('pivot.price_kes')->min();
                return [
                    'id'              => $s->id,
                    'business_name'   => $s->business_name ?? $s->user?->name,
                    'tagline'         => $s->tagline,
                    'phone'           => $s->user?->phone,
                    // Absolute URL so the Android emulator (10.0.2.2) and
                    // real devices can load the image, not just localhost.
                    'logo_url'        => $s->profile_photo
                        ? url(Storage::url($s->profile_photo))
                        : null,
                    'rating_avg'      => (float) $s->rating_avg,
                    'rating_count'    => (int) $s->rating_count,
                    'completed_orders'=> (int) $s->completed_orders,
                    'available'       => (bool) $s->available,
                    'is_verified'     => $s->isVerified(),
                    'is_on_vacation'  => $s->isOnVacation(),
                    'is_open_now'     => $s->isOpenNow(),
                    'vacation_message'=> $s->vacation_message,
                    'vacation_until'  => $s->vacation_until?->toDateString(),
                    'operating_hours_start' => $s->operating_hours_start,
                    'operating_hours_end'   => $s->operating_hours_end,
                    'water_source'    => $s->water_source,
                    'vehicle_type'    => $s->vehicle_type,
                    'min_price_kes'   => $minPrice !== null ? (float) $minPrice : null,
                    'base_address'    => $s->base_address,
                    'base_lat'        => $s->base_lat,
                    'base_lng'        => $s->base_lng,
                    'areas'           => $s->areas->map(fn ($a) => [
                        'id'     => $a->id,
                        'name'   => $a->name,
                        'region' => $a->region,
                    ])->values(),
                    'branches'        => $s->branches->map(fn ($b) => [
                        'id'      => $b->id,
                        'label'   => $b->label,
                        'address' => $b->address,
                        'lat'     => $b->lat,
                        'lng'     => $b->lng,
                    ])->values(),
                    'created_at'      => $s->created_at?->toIso8601String(),
                ];
            }),
        ]);
    }
}
