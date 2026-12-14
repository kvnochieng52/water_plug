<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Models\Consumer;
use App\Models\Supplier;
use App\Models\SupplierBranch;
use App\Models\User;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Hash;
use Illuminate\Validation\Rule;

class RegistrationController extends Controller
{
    /**
     * Phone + password registration for a water-buying consumer.
     */
    public function registerConsumer(Request $request): JsonResponse
    {
        $data = $request->validate([
            'name'     => ['required', 'string', 'max:120'],
            'email'    => ['required', 'email', 'max:160', Rule::unique('users', 'email')],
            'phone'    => ['required', 'regex:/^\+?\d{9,15}$/'],
            'password' => ['required', 'string', 'min:6', 'max:120'],
            'referral_code' => ['nullable', 'string', 'max:10'],
        ]);
        $phone = $this->normalisePhone($data['phone']);

        $referrer = null;
        if (!empty($data['referral_code'])) {
            $referrer = User::where('referral_code', strtoupper($data['referral_code']))->first();
        }

        if (User::where('phone', $phone)->exists()) {
            return response()->json([
                'message' => 'An account with that phone already exists.',
            ], 422);
        }

        [$user, $token] = DB::transaction(function () use ($data, $phone, $referrer) {
            $user = User::create([
                'name'              => $data['name'],
                'email'             => $data['email'],
                'phone'             => $phone,
                'role'              => 'consumer',
                'password'          => Hash::make($data['password']),
                'phone_verified_at' => now(),
                'referred_by_user_id' => $referrer?->id,
            ]);
            Consumer::create(['user_id' => $user->id]);

            return [$user, $user->createToken('mobile')->plainTextToken];
        });

        return response()->json([
            'token' => $token,
            'user'  => $user->fresh(['consumer']),
        ], 201);
    }

    /**
     * Phone + password registration for a supplier (bowser / tanker operator).
     * Accepts the logo as a multipart upload and branches as a JSON string so
     * one request creates User + Supplier + SupplierBranch[] atomically.
     */
    public function registerSupplier(Request $request): JsonResponse
    {
        $data = $request->validate([
            'name'          => ['required', 'string', 'max:120'],
            'email'         => ['required', 'email', 'max:160', Rule::unique('users', 'email')],
            'phone'         => ['required', 'regex:/^\+?\d{9,15}$/'],
            'password'      => ['required', 'string', 'min:6', 'max:120'],
            'business_name' => ['required', 'string', 'max:120'],
            'id_number'     => ['required', 'string', 'max:40'],
            'logo'          => ['nullable', 'image', 'mimes:jpg,jpeg,png,webp', 'max:5120'],
            // Branches arrive as a JSON string in multipart bodies.
            'branches'      => ['required', 'string'],
        ]);
        $phone = $this->normalisePhone($data['phone']);

        if (User::where('phone', $phone)->exists()) {
            return response()->json([
                'message' => 'An account with that phone already exists.',
            ], 422);
        }

        $branches = json_decode($data['branches'], true);
        if (!is_array($branches) || empty($branches)) {
            return response()->json([
                'message' => 'Add at least one branch / service location.',
            ], 422);
        }
        foreach ($branches as $i => $b) {
            validator($b, [
                'label'   => ['required', 'string', 'max:120'],
                'address' => ['required', 'string', 'max:255'],
                'lat'     => ['required', 'numeric', 'between:-90,90'],
                'lng'     => ['required', 'numeric', 'between:-180,180'],
            ])->validate();
        }

        $logoPath = null;
        if ($request->hasFile('logo')) {
            $logoPath = $request->file('logo')->store('supplier_logos', 'public');
        }

        [$user, $supplier, $token] = DB::transaction(function () use ($data, $phone, $branches, $logoPath) {
            $user = User::create([
                'name'              => $data['name'],
                'email'             => $data['email'],
                'phone'             => $phone,
                'role'              => 'supplier',
                'password'          => Hash::make($data['password']),
                'phone_verified_at' => now(),
            ]);

            // Use the first branch as the supplier's headquarters coordinates
            // so matching queries that read base_lat/base_lng keep working.
            $first = $branches[0];

            $supplier = Supplier::create([
                'user_id'       => $user->id,
                'business_name' => $data['business_name'],
                'id_number'     => $data['id_number'],
                'profile_photo' => $logoPath,
                'base_address'  => $first['address'],
                'base_lat'      => $first['lat'],
                'base_lng'      => $first['lng'],
                // MVP has no admin approval queue yet, so new suppliers go
                // live immediately and appear in the public directory.
                'status'        => Supplier::STATUS_APPROVED,
                'available'     => true,
                'verified_at'   => now(),
            ]);

            foreach ($branches as $b) {
                SupplierBranch::create([
                    'supplier_id' => $supplier->id,
                    'label'       => $b['label'],
                    'address'     => $b['address'],
                    'lat'         => $b['lat'],
                    'lng'         => $b['lng'],
                ]);
            }

            return [$user, $supplier, $user->createToken('mobile')->plainTextToken];
        });

        return response()->json([
            'token'    => $token,
            'user'     => $user->fresh(),
            'supplier' => $supplier->fresh(['branches']),
        ], 201);
    }

    /**
     * Phone + password sign-in. Returns a Sanctum token.
     */
    public function login(Request $request): JsonResponse
    {
        $data = $request->validate([
            'phone'    => ['required', 'regex:/^\+?\d{9,15}$/'],
            'password' => ['required', 'string'],
        ]);
        $phone = $this->normalisePhone($data['phone']);

        $user = User::where('phone', $phone)->first();
        if (!$user || !$user->password || !Hash::check($data['password'], $user->password)) {
            return response()->json(['message' => 'Invalid phone or password.'], 401);
        }

        return response()->json([
            'token' => $user->createToken('mobile')->plainTextToken,
            'user'  => $user->load(['supplier.branches', 'consumer']),
        ]);
    }

    protected function normalisePhone(string $phone): string
    {
        $digits = preg_replace('/\D/', '', $phone);
        if (str_starts_with($digits, '0')) {
            $digits = '254'.substr($digits, 1);
        }
        return '+'.$digits;
    }
}
