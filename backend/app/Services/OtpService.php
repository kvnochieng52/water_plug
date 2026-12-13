<?php

namespace App\Services;

use App\Models\OtpCode;
use Illuminate\Support\Facades\Hash;
use Illuminate\Support\Facades\Log;

class OtpService
{
    public const CODE_TTL_MINUTES = 5;
    public const MAX_ATTEMPTS = 5;

    public function issue(string $phone, string $intent, string $role): string
    {
        $code = str_pad((string) random_int(0, 999999), 6, '0', STR_PAD_LEFT);

        OtpCode::where('phone', $phone)
            ->whereNull('consumed_at')
            ->update(['consumed_at' => now()]);

        OtpCode::create([
            'phone' => $phone,
            'code_hash' => Hash::make($code),
            'intent' => $intent,
            'role' => $role,
            'expires_at' => now()->addMinutes(self::CODE_TTL_MINUTES),
        ]);

        $this->dispatchSms($phone, $code);

        return $code;
    }

    public function verify(string $phone, string $code): ?OtpCode
    {
        $otp = OtpCode::where('phone', $phone)
            ->whereNull('consumed_at')
            ->latest('id')
            ->first();

        if (!$otp || $otp->isExpired() || $otp->attempts >= self::MAX_ATTEMPTS) {
            return null;
        }

        $otp->increment('attempts');

        if (!Hash::check($code, $otp->code_hash)) {
            return null;
        }

        $otp->update(['consumed_at' => now()]);

        return $otp;
    }

    protected function dispatchSms(string $phone, string $code): void
    {
        Log::info("OTP for {$phone}: {$code}");
    }
}
