<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Models\Consumer;
use App\Models\Supplier;
use App\Models\User;
use App\Services\OtpService;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Illuminate\Validation\Rule;

class AuthController extends Controller
{
    public function __construct(private OtpService $otp)
    {
    }

    public function requestOtp(Request $request): JsonResponse
    {
        $data = $request->validate([
            'phone' => ['required', 'regex:/^\+?\d{9,15}$/'],
            'role' => ['required', Rule::in(['consumer', 'supplier'])],
            'intent' => ['nullable', Rule::in(['signup', 'login'])],
        ]);

        $phone = $this->normalisePhone($data['phone']);
        $code = $this->otp->issue($phone, $data['intent'] ?? 'login', $data['role']);

        return response()->json([
            'message' => 'OTP sent',
            'debug_code' => app()->environment('local') ? $code : null,
        ]);
    }

    public function verifyOtp(Request $request): JsonResponse
    {
        $data = $request->validate([
            'phone' => ['required', 'regex:/^\+?\d{9,15}$/'],
            'code' => ['required', 'digits:6'],
            'name' => ['nullable', 'string', 'max:120'],
        ]);

        $phone = $this->normalisePhone($data['phone']);
        $otp = $this->otp->verify($phone, $data['code']);

        if (!$otp) {
            return response()->json(['message' => 'Invalid or expired code'], 422);
        }

        $user = DB::transaction(function () use ($phone, $otp, $data) {
            $user = User::firstOrCreate(
                ['phone' => $phone],
                [
                    'name' => $data['name'] ?? 'User '.substr($phone, -4),
                    'role' => $otp->role,
                    'phone_verified_at' => now(),
                ],
            );

            if (!$user->phone_verified_at) {
                $user->update(['phone_verified_at' => now()]);
            }

            if ($otp->role === 'supplier') {
                Supplier::firstOrCreate(['user_id' => $user->id]);
            } else {
                Consumer::firstOrCreate(['user_id' => $user->id]);
            }

            return $user->fresh(['supplier', 'consumer']);
        });

        $token = $user->createToken('mobile')->plainTextToken;

        return response()->json([
            'token' => $token,
            'user' => $user,
        ]);
    }

    public function logout(Request $request): JsonResponse
    {
        $request->user()->currentAccessToken()->delete();
        return response()->json(['message' => 'ok']);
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
