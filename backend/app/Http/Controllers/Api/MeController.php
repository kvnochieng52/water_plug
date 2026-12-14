<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Validation\Rule;

class MeController extends Controller
{
    public function show(Request $request): JsonResponse
    {
        $user = $request->user()->load([
            'supplier.areas', 'supplier.capacities', 'supplier.branches',
            'consumer.defaultArea',
        ]);
        return response()->json(['user' => $user]);
    }

    public function update(Request $request): JsonResponse
    {
        $user = $request->user();
        $data = $request->validate([
            'name'  => ['sometimes', 'string', 'max:120'],
            'email' => [
                'sometimes',
                'email',
                'max:160',
                Rule::unique('users', 'email')->ignore($user->id),
            ],
        ]);
        if (!empty($data)) {
            $user->fill($data);
            $user->save();
        }
        return response()->json(['user' => $user->fresh()]);
    }
}
