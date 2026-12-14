@extends('admin.layouts.app')

@section('title', $supplier->business_name ?? 'Supplier')
@section('page_title', $supplier->business_name ?? $supplier->user?->name ?? 'Supplier')
@section('page_subtitle', 'Supplier profile')

@section('content')
    <div class="mb-4">
        <a href="{{ route('admin.suppliers.index') }}" class="text-sm text-blue-600 hover:underline">← Back to suppliers</a>
    </div>

    <div class="grid grid-cols-1 lg:grid-cols-3 gap-6">
        {{-- Left: core profile + actions --}}
        <div class="lg:col-span-2 space-y-6">
            <div class="bg-white rounded-xl shadow-sm border border-slate-200 p-5">
                <div class="flex items-start justify-between gap-4">
                    <div class="flex items-center gap-3">
                        @if ($supplier->profile_photo)
                            <img src="{{ asset('storage/'.$supplier->profile_photo) }}"
                                 class="h-16 w-16 rounded-xl object-cover border border-slate-200">
                        @else
                            <div class="h-16 w-16 rounded-xl bg-blue-600 text-white flex items-center justify-center text-2xl font-bold">
                                {{ strtoupper(substr($supplier->business_name ?? $supplier->user?->name ?? '?', 0, 1)) }}
                            </div>
                        @endif
                        <div>
                            <div class="text-lg font-bold">{{ $supplier->business_name ?? $supplier->user?->name }}</div>
                            <div class="text-sm text-slate-500">{{ $supplier->tagline ?? '' }}</div>
                            <div class="mt-1">@include('admin.partials.status_pill', ['status' => $supplier->status])</div>
                        </div>
                    </div>
                    <div class="text-right text-xs text-slate-500">
                        <div>#{{ $supplier->id }}</div>
                        <div>joined {{ $supplier->created_at?->format('d M Y') }}</div>
                    </div>
                </div>

                @if ($supplier->bio)
                    <p class="mt-4 text-sm text-slate-700 leading-relaxed">{{ $supplier->bio }}</p>
                @endif

                <dl class="mt-5 grid grid-cols-1 md:grid-cols-2 gap-x-6 gap-y-3 text-sm">
                    <div><dt class="text-slate-500 text-xs uppercase">Owner</dt><dd class="font-medium">{{ $supplier->user?->name }}</dd></div>
                    <div><dt class="text-slate-500 text-xs uppercase">Phone</dt><dd class="font-mono">{{ $supplier->user?->phone }}</dd></div>
                    <div><dt class="text-slate-500 text-xs uppercase">ID number</dt><dd>{{ $supplier->id_number ?? '—' }}</dd></div>
                    <div><dt class="text-slate-500 text-xs uppercase">KRA PIN</dt><dd>{{ $supplier->kra_pin ?? '—' }}</dd></div>
                    <div><dt class="text-slate-500 text-xs uppercase">License</dt><dd>{{ $supplier->license_number ?? '—' }}</dd></div>
                    <div><dt class="text-slate-500 text-xs uppercase">Base address</dt><dd>{{ $supplier->base_address ?? '—' }}</dd></div>
                    <div><dt class="text-slate-500 text-xs uppercase">Water source</dt><dd>{{ $supplier->water_source ?? '—' }}</dd></div>
                    <div><dt class="text-slate-500 text-xs uppercase">Vehicle</dt><dd>{{ $supplier->vehicle_type ?? '—' }} · {{ $supplier->vehicle_registration ?? '—' }}</dd></div>
                    <div><dt class="text-slate-500 text-xs uppercase">Rating</dt><dd>⭐ {{ number_format((float) $supplier->rating_avg, 1) }} ({{ $supplier->rating_count }})</dd></div>
                    <div><dt class="text-slate-500 text-xs uppercase">Completed orders</dt><dd>{{ $supplier->completed_orders }}</dd></div>
                </dl>

                @if ($supplier->rejection_reason)
                    <div class="mt-4 rounded-lg bg-rose-50 border border-rose-200 text-rose-800 text-sm px-4 py-3">
                        <strong>Rejection reason:</strong> {{ $supplier->rejection_reason }}
                    </div>
                @endif
            </div>

            {{-- Products --}}
            <div class="bg-white rounded-xl shadow-sm border border-slate-200">
                <div class="px-5 py-4 border-b border-slate-200 flex items-center justify-between">
                    <h3 class="font-semibold">Products ({{ $supplier->capacities->count() }})</h3>
                </div>
                @if ($supplier->capacities->isEmpty())
                    <div class="px-5 py-8 text-center text-sm text-slate-500">No products yet.</div>
                @else
                    <div class="divide-y divide-slate-100">
                        @foreach ($supplier->capacities as $c)
                            <div class="px-5 py-3 flex items-center gap-3">
                                @if ($c->pivot->photo)
                                    <img src="{{ asset('storage/'.$c->pivot->photo) }}"
                                         class="h-12 w-12 rounded-lg object-cover border border-slate-200">
                                @else
                                    <div class="h-12 w-12 rounded-lg bg-blue-50 text-blue-700 flex items-center justify-center text-xs font-bold">
                                        {{ $c->litres }}L
                                    </div>
                                @endif
                                <div class="flex-1">
                                    <div class="font-semibold">{{ $c->label }}</div>
                                    @if ($c->pivot->description)
                                        <div class="text-xs text-slate-500">{{ $c->pivot->description }}</div>
                                    @endif
                                </div>
                                <div class="text-right">
                                    <div class="font-bold text-slate-800">KES {{ number_format((float) $c->pivot->price_kes, 0) }}</div>
                                    <div class="text-xs text-slate-400">per delivery</div>
                                </div>
                            </div>
                        @endforeach
                    </div>
                @endif
            </div>

            {{-- Branches --}}
            <div class="bg-white rounded-xl shadow-sm border border-slate-200">
                <div class="px-5 py-4 border-b border-slate-200">
                    <h3 class="font-semibold">Branches ({{ $supplier->branches->count() }})</h3>
                </div>
                @if ($supplier->branches->isEmpty())
                    <div class="px-5 py-8 text-center text-sm text-slate-500">No branches on file.</div>
                @else
                    <div class="divide-y divide-slate-100">
                        @foreach ($supplier->branches as $b)
                            <div class="px-5 py-3">
                                <div class="font-semibold">{{ $b->label }}</div>
                                <div class="text-sm text-slate-600">{{ $b->address }}</div>
                                <div class="text-xs text-slate-400 font-mono">
                                    {{ number_format($b->lat, 5) }}, {{ number_format($b->lng, 5) }}
                                </div>
                            </div>
                        @endforeach
                    </div>
                @endif
            </div>

            {{-- Recent orders --}}
            <div class="bg-white rounded-xl shadow-sm border border-slate-200">
                <div class="px-5 py-4 border-b border-slate-200">
                    <h3 class="font-semibold">Recent orders</h3>
                </div>
                @if ($orders->isEmpty())
                    <div class="px-5 py-8 text-center text-sm text-slate-500">No orders yet.</div>
                @else
                    <div class="divide-y divide-slate-100 text-sm">
                        @foreach ($orders as $o)
                            <a href="{{ route('admin.orders.show', $o) }}" class="block px-5 py-3 hover:bg-slate-50">
                                <div class="flex items-center justify-between">
                                    <span class="font-semibold">{{ $o->reference }}</span>
                                    @include('admin.partials.status_pill', ['status' => $o->status])
                                </div>
                                <div class="text-xs text-slate-500 mt-1">
                                    {{ $o->litres }} L · {{ $o->created_at?->diffForHumans() }}
                                </div>
                            </a>
                        @endforeach
                    </div>
                @endif
            </div>
        </div>

        {{-- Right: admin actions --}}
        <div class="space-y-4">
            <div class="bg-white rounded-xl shadow-sm border border-slate-200 p-5">
                <h3 class="font-semibold mb-3">Admin actions</h3>

                @if ($supplier->status !== 'approved')
                    <form method="POST" action="{{ route('admin.suppliers.approve', $supplier) }}" class="mb-3">
                        @csrf
                        <button class="w-full py-2.5 rounded-lg bg-emerald-600 hover:bg-emerald-700 text-white font-semibold text-sm">
                            ✓ Approve supplier
                        </button>
                    </form>
                @endif

                @if ($supplier->status !== 'rejected')
                    <form method="POST" action="{{ route('admin.suppliers.reject', $supplier) }}" class="mb-3 space-y-2">
                        @csrf
                        <input type="text" name="reason" placeholder="Rejection reason (optional)"
                               class="w-full rounded-lg border border-slate-300 px-3 py-2 text-sm focus:outline-none focus:ring-2 focus:ring-rose-500">
                        <button class="w-full py-2.5 rounded-lg bg-rose-600 hover:bg-rose-700 text-white font-semibold text-sm"
                                onclick="return confirm('Reject this supplier?')">
                            ✗ Reject
                        </button>
                    </form>
                @endif

                @if ($supplier->status === 'approved')
                    <form method="POST" action="{{ route('admin.suppliers.suspend', $supplier) }}" class="mb-3">
                        @csrf
                        <button class="w-full py-2.5 rounded-lg bg-amber-500 hover:bg-amber-600 text-white font-semibold text-sm"
                                onclick="return confirm('Suspend this supplier?')">
                            ⏸ Suspend
                        </button>
                    </form>
                @endif

                @if ($supplier->status === 'suspended')
                    <form method="POST" action="{{ route('admin.suppliers.reactivate', $supplier) }}">
                        @csrf
                        <button class="w-full py-2.5 rounded-lg bg-emerald-600 hover:bg-emerald-700 text-white font-semibold text-sm">
                            ▶ Reactivate
                        </button>
                    </form>
                @endif

                @if ($supplier->status === 'approved')
                    @if ($supplier->verified_at === null)
                        <form method="POST" action="{{ route('admin.suppliers.verify', $supplier) }}" class="mt-3">
                            @csrf
                            <button class="w-full py-2.5 rounded-lg bg-blue-600 hover:bg-blue-700 text-white font-semibold text-sm">
                                ✓ Mark as verified
                            </button>
                        </form>
                    @else
                        <div class="mt-3 flex items-center gap-2 text-sm text-blue-700 bg-blue-50 border border-blue-200 rounded-lg px-3 py-2">
                            <span>✓ Verified on {{ $supplier->verified_at->format('Y-m-d') }}</span>
                        </div>
                        <form method="POST" action="{{ route('admin.suppliers.revoke-verification', $supplier) }}" class="mt-2">
                            @csrf
                            <button class="w-full py-2 rounded-lg border border-slate-300 hover:bg-slate-50 text-slate-700 text-sm"
                                    onclick="return confirm('Revoke verification?')">
                                Revoke verification
                            </button>
                        </form>
                    @endif
                @endif
            </div>

            {{-- Areas served --}}
            <div class="bg-white rounded-xl shadow-sm border border-slate-200 p-5">
                <h3 class="font-semibold mb-3">Areas served</h3>
                @if ($supplier->areas->isEmpty())
                    <p class="text-sm text-slate-500">None set.</p>
                @else
                    <div class="flex flex-wrap gap-1.5">
                        @foreach ($supplier->areas as $a)
                            <span class="inline-flex items-center px-2.5 py-1 rounded-full bg-slate-100 text-slate-700 text-xs">
                                📍 {{ $a->name }}{{ $a->region ? ' · '.$a->region : '' }}
                            </span>
                        @endforeach
                    </div>
                @endif
            </div>
        </div>
    </div>
@endsection
