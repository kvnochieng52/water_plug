<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Models\Area;
use App\Models\Capacity;
use Illuminate\Http\JsonResponse;

class AreaController extends Controller
{
    public function areas(): JsonResponse
    {
        return response()->json([
            'data' => Area::orderBy('region')->orderBy('name')->get(),
        ]);
    }

    public function capacities(): JsonResponse
    {
        return response()->json([
            'data' => Capacity::where('active', true)->orderBy('litres')->get(),
        ]);
    }
}
