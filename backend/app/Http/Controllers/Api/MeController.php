<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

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
        $data = $request->validate([
            'name' => ['sometimes', 'string', 'max:120'],
            'email' => ['sometimes', 'nullable', 'email'],
        ]);
        $request->user()->update($data);
        return response()->json(['user' => $request->user()->fresh()]);
    }
}
