<?php

namespace App\Http\Controllers\Api\Supplier;

use App\Http\Controllers\Controller;
use App\Models\Capacity;
use App\Models\Supplier;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Storage;

class CapacityController extends Controller
{
    /**
     * Returns the signed-in supplier's current product catalog so the mobile
     * "Manage products" screen can prefill itself.
     */
    public function index(Request $request): JsonResponse
    {
        $user = $request->user();
        if ($user?->role !== 'supplier' || !$user->supplier) {
            return response()->json(['message' => 'Not a supplier account'], 403);
        }
        $supplier = $user->supplier;
        $supplier->load('capacities');
        return response()->json([
            'data' => $supplier->capacities->map(function ($c) {
                $photoPath = $c->pivot->photo;
                return [
                    'capacity_id'    => $c->id,
                    'capacity_label' => $c->label,
                    'litres'         => (float) $c->litres,
                    'price_kes'      => (float) $c->pivot->price_kes,
                    'description'    => $c->pivot->description,
                    'photo'          => $photoPath, // raw storage path (opaque)
                    'photo_url'      => $photoPath
                        ? url(Storage::url($photoPath))
                        : null,
                ];
            })->values(),
        ]);
    }

    /**
     * Save the supplier's offered capacities in one shot. Each entry can
     * either reference an existing capacity (`capacity_id`) or create a
     * custom one on the fly (`custom_litres` + optional `custom_label`).
     *
     * Accepts multipart form so each entry can include a `photo` file.
     * Clients post nested arrays using the usual indexed field names,
     * e.g. `entries[0][capacity_id]`, `entries[0][photo]`.
     */
    public function store(Request $request): JsonResponse
    {
        $user = $request->user();
        if ($user?->role !== 'supplier' || !$user->supplier) {
            return response()->json(['message' => 'Not a supplier account'], 403);
        }
        $supplier = $user->supplier;

        $entries = $request->input('entries');
        if (!is_array($entries) || empty($entries)) {
            return response()->json([
                'message' => 'Add at least one capacity.',
            ], 422);
        }

        // Validate each entry; pull photos off the request keyed by entries.N.photo.
        $validated = [];
        foreach ($entries as $i => $raw) {
            $rules = [
                "entries.$i.capacity_id"    => ['nullable', 'integer', 'exists:capacities,id'],
                "entries.$i.custom_litres"  => ['nullable', 'numeric', 'min:0.01', 'max:1000000'],
                "entries.$i.custom_label"   => ['nullable', 'string', 'max:120'],
                "entries.$i.price_kes"      => ['required', 'numeric', 'min:1', 'max:1000000'],
                "entries.$i.description"    => ['nullable', 'string', 'max:500'],
                "entries.$i.photo"          => ['nullable', 'image', 'mimes:jpg,jpeg,png,webp', 'max:5120'],
                // Opaque server path returned by GET /api/supplier/capacities;
                // allows the client to preserve the previously-uploaded photo
                // when it didn't pick a new one.
                "entries.$i.existing_photo" => ['nullable', 'string', 'max:255'],
            ];
            $data = $request->validate($rules);
            $entry = $data['entries'][$i];

            if (empty($entry['capacity_id']) && empty($entry['custom_litres'])) {
                return response()->json([
                    'message' => "Entry ".($i + 1).": pick a capacity or enter a custom size.",
                ], 422);
            }

            $validated[$i] = $entry;
            $validated[$i]['_photo_file'] = $request->file("entries.$i.photo");
        }

        $result = DB::transaction(function () use ($supplier, $validated) {
            $pivot = [];
            foreach ($validated as $entry) {
                // Resolve or create the capacity row.
                if (!empty($entry['capacity_id'])) {
                    $capacity = Capacity::findOrFail($entry['capacity_id']);
                } else {
                    $litres = (float) $entry['custom_litres'];
                    $capacity = Capacity::firstOrCreate(
                        ['litres' => $litres],
                        [
                            'label'  => $entry['custom_label']
                                ?? ($litres < 1
                                    ? (($litres * 1000).' mL')
                                    : (rtrim(rtrim(number_format($litres, 3), '0'), '.').' L')),
                            'active' => true,
                        ],
                    );
                }

                $photoPath = null;
                if (!empty($entry['_photo_file'])) {
                    // User picked a new photo — save it.
                    $photoPath = $entry['_photo_file']->store('capacity_photos', 'public');
                } elseif (!empty($entry['existing_photo'])) {
                    // No new upload — keep the previous photo path as-is.
                    $photoPath = $entry['existing_photo'];
                }

                $pivot[$capacity->id] = [
                    'price_kes'   => $entry['price_kes'],
                    'photo'       => $photoPath,
                    'description' => $entry['description'] ?? null,
                ];
            }

            // Fully replace the supplier's capacity list with what the user
            // just submitted — simplest + matches the "save all" UI.
            $supplier->capacities()->sync($pivot);
            return $supplier->fresh(['capacities']);
        });

        return response()->json([
            'supplier' => $result,
            'message'  => 'Capacities saved.',
        ], 201);
    }
}
