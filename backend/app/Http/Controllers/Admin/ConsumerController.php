<?php

namespace App\Http\Controllers\Admin;

use App\Http\Controllers\Controller;
use App\Models\Consumer;
use Illuminate\Http\Request;
use Illuminate\View\View;

class ConsumerController extends Controller
{
    public function index(Request $request): View
    {
        $q = $request->query('q');

        $consumers = Consumer::query()
            ->with('user:id,name,phone,created_at')
            ->when($q, fn ($b) => $b->whereHas('user', fn ($u) => $u
                ->where('name', 'like', "%$q%")
                ->orWhere('phone', 'like', "%$q%")))
            ->withCount('orders')
            ->orderByDesc('id')
            ->paginate(20)
            ->withQueryString();

        return view('admin.consumers.index', [
            'consumers' => $consumers,
            'q' => $q,
        ]);
    }
}
