<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Models\Supplier;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Storage;

class FavouriteSupplierController extends Controller
{
    /**
     * List the signed-in user's favourite suppliers.
     * Returns the same shape as /api/suppliers so the mobile home rail
     * can reuse its RemoteSupplier parser.
     */
    public function index(Request $request): JsonResponse
    {
        $user = $request->user();

        $suppliers = Supplier::query()
            ->whereIn('id', function ($q) use ($user) {
                $q->select('supplier_id')
                    ->from('favourite_suppliers')
                    ->where('user_id', $user->id);
            })
            ->with(['user:id,name,phone', 'areas', 'branches'])
            ->where('status', Supplier::STATUS_APPROVED)
            ->get()
            ->map(fn ($s) => $this->shape($s));

        return response()->json(['data' => $suppliers]);
    }

    /**
     * Toggle the favourite state. Returns the new state.
     */
    public function toggle(Request $request, Supplier $supplier): JsonResponse
    {
        $user = $request->user();

        $existing = DB::table('favourite_suppliers')
            ->where('user_id', $user->id)
            ->where('supplier_id', $supplier->id)
            ->first();

        if ($existing) {
            DB::table('favourite_suppliers')->where('id', $existing->id)->delete();
            return response()->json(['favourited' => false]);
        }

        DB::table('favourite_suppliers')->insert([
            'user_id'     => $user->id,
            'supplier_id' => $supplier->id,
            'created_at'  => now(),
            'updated_at'  => now(),
        ]);
        return response()->json(['favourited' => true]);
    }

    /**
     * Returns just the ids the user has favourited. Used by the mobile app
     * on sign-in to warm up its local set so the heart icons render right.
     */
    public function ids(Request $request): JsonResponse
    {
        $user = $request->user();
        $ids = DB::table('favourite_suppliers')
            ->where('user_id', $user->id)
            ->pluck('supplier_id');
        return response()->json(['ids' => $ids]);
    }

    protected function shape(Supplier $s): array
    {
        return [
            'id'              => $s->id,
            'business_name'   => $s->business_name,
            'tagline'         => $s->tagline,
            'phone'           => $s->user?->phone,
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
            'operating_hours_start' => $s->operating_hours_start,
            'operating_hours_end'   => $s->operating_hours_end,
            'water_source'    => $s->water_source,
            'vehicle_type'    => $s->vehicle_type,
            'min_price_kes'   => $s->capacities()->min('price_kes'),
            'base_address'    => $s->base_address,
            'base_lat'        => $s->base_lat,
            'base_lng'        => $s->base_lng,
            'areas'           => $s->areas->map(fn ($a) => ['id' => $a->id, 'name' => $a->name])->values(),
            'branches'        => $s->branches->map(fn ($b) => [
                'id' => $b->id, 'label' => $b->label, 'address' => $b->address,
                'lat' => $b->lat, 'lng' => $b->lng,
            ])->values(),
            'created_at'      => $s->created_at,
        ];
    }
}
