<?php

namespace App\Http\Controllers\Api\Webhook;

use App\Http\Controllers\Controller;
use App\Models\Payment;
use App\Models\Supplier;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;

class MpesaController extends Controller
{
    public function stkCallback(Request $request): JsonResponse
    {
        $providerRef = $request->input('Body.stkCallback.CheckoutRequestID')
            ?? $request->input('provider_ref');
        $resultCode = $request->input('Body.stkCallback.ResultCode', 0);

        if (!$providerRef) {
            return response()->json(['message' => 'missing ref'], 422);
        }

        $payment = Payment::where('provider_ref', $providerRef)->first();
        if (!$payment) {
            return response()->json(['message' => 'unknown ref'], 200);
        }

        DB::transaction(function () use ($payment, $resultCode, $request) {
            $payment->update([
                'status' => $resultCode === 0 ? 'successful' : 'failed',
                'raw' => $request->all(),
            ]);

            if ($resultCode === 0 && $payment->kind === Payment::KIND_REGISTRATION) {
                Supplier::where('id', $payment->payable_id)->update([
                    'registration_paid_at' => now(),
                    'registration_payment_ref' => $payment->provider_ref,
                ]);
            }
        });

        return response()->json(['message' => 'ok']);
    }
}
