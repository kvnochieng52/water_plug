<?php

namespace App\Http\Controllers\Api\Supplier;

use App\Http\Controllers\Controller;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

class AvailabilityController extends Controller
{
    public function update(Request $request): JsonResponse
    {
        $data = $request->validate(['available' => ['required', 'boolean']]);

        $user = $request->user();
        abort_unless($user?->role === 'supplier', 403, 'Not a supplier account');
        $supplier = $user->supplier;
        abort_unless($supplier, 403, 'Not a supplier account');
        abort_unless($supplier->isApproved(), 409, 'Account not approved yet');

        $supplier->update(['available' => $data['available']]);

        return response()->json(['supplier' => $supplier->fresh()]);
    }
}
