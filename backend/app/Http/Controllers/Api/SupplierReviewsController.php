<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Models\Review;
use App\Models\Supplier;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Storage;

class SupplierReviewsController extends Controller
{
    public function index(Request $request, Supplier $supplier): JsonResponse
    {
        $limit = max(1, min((int) $request->query('limit', 30), 100));

        $reviews = Review::query()
            ->where('supplier_id', $supplier->id)
            ->with(['photos', 'consumer.user:id,name'])
            ->latest()
            ->limit($limit)
            ->get()
            ->map(fn (Review $r) => [
                'id'      => $r->id,
                'stars'   => $r->stars,
                'comment' => $r->comment,
                'consumer_name' => $r->consumer?->user?->name,
                'created_at'    => $r->created_at?->toIso8601String(),
                'photos' => $r->photos->map(fn ($p) => [
                    'id'  => $p->id,
                    'url' => url(Storage::url($p->path)),
                ])->values(),
            ]);

        return response()->json([
            'rating_avg'   => (float) $supplier->rating_avg,
            'rating_count' => (int) $supplier->rating_count,
            'data'         => $reviews,
        ]);
    }
}
