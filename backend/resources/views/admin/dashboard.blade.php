@extends('admin.layouts.app')

@section('title', 'Dashboard')
@section('page_title', 'Dashboard')
@section('page_subtitle', 'Marketplace snapshot')

@section('content')
    {{-- Stats cards --}}
    <div class="grid grid-cols-2 md:grid-cols-4 gap-4 mb-6">
        @foreach ([
            ['Users', $stats['users'], 'bg-blue-600', '👥'],
            ['Suppliers', $stats['suppliers'], 'bg-emerald-600', '🚚'],
            ['Consumers', $stats['consumers'], 'bg-indigo-600', '💧'],
            ['Orders', $stats['orders'], 'bg-slate-700', '🧾'],
        ] as [$label, $value, $bg, $icon])
            <div class="bg-white rounded-xl shadow-sm border border-slate-200 p-4 flex items-center gap-3">
                <div class="h-12 w-12 rounded-xl {{ $bg }} text-white flex items-center justify-center text-xl">{{ $icon }}</div>
                <div>
                    <div class="text-slate-500 text-xs uppercase tracking-wider">{{ $label }}</div>
                    <div class="text-2xl font-bold text-slate-800">{{ number_format($value) }}</div>
                </div>
            </div>
        @endforeach
    </div>

    {{-- Secondary strip --}}
    <div class="grid grid-cols-1 md:grid-cols-3 gap-4 mb-6">
        <div class="bg-white rounded-xl shadow-sm border border-slate-200 p-4">
            <div class="text-slate-500 text-xs uppercase tracking-wider">Active orders</div>
            <div class="text-2xl font-bold">{{ $stats['orders_active'] }}</div>
            <div class="text-xs text-slate-500 mt-1">pending / accepted / en-route / delivered</div>
        </div>
        <div class="bg-white rounded-xl shadow-sm border border-slate-200 p-4">
            <div class="text-slate-500 text-xs uppercase tracking-wider">Completed orders</div>
            <div class="text-2xl font-bold">{{ $stats['orders_completed'] }}</div>
            <div class="text-xs text-slate-500 mt-1">consumer-acknowledged deliveries</div>
        </div>
        <div class="bg-white rounded-xl shadow-sm border border-slate-200 p-4">
            <div class="text-slate-500 text-xs uppercase tracking-wider">Commission tracked</div>
            <div class="text-2xl font-bold">KES {{ number_format($stats['commission_tracked'], 0) }}</div>
            <div class="text-xs text-slate-500 mt-1">settled offline with suppliers</div>
        </div>
    </div>

    {{-- Status breakdown --}}
    @if(count($byStatus) > 0)
        <div class="bg-white rounded-xl shadow-sm border border-slate-200 p-5 mb-6">
            <h3 class="font-semibold text-slate-800 mb-3">Orders by status</h3>
            <div class="flex flex-wrap gap-2">
                @foreach($byStatus as $status => $count)
                    <div class="px-3 py-2 rounded-lg bg-slate-50 border border-slate-200 text-sm">
                        @include('admin.partials.status_pill', ['status' => $status])
                        <span class="ml-2 font-semibold">{{ $count }}</span>
                    </div>
                @endforeach
            </div>
        </div>
    @endif

    <div class="grid grid-cols-1 lg:grid-cols-2 gap-6">
        {{-- Recent orders --}}
        <div class="bg-white rounded-xl shadow-sm border border-slate-200">
            <div class="px-5 py-4 border-b border-slate-200 flex items-center justify-between">
                <h3 class="font-semibold text-slate-800">Recent orders</h3>
                <a href="{{ route('admin.orders.index') }}" class="text-sm text-blue-600 hover:underline">View all →</a>
            </div>
            <div class="divide-y divide-slate-100">
                @forelse ($recentOrders as $o)
                    <a href="{{ route('admin.orders.show', $o) }}" class="block px-5 py-3 hover:bg-slate-50">
                        <div class="flex items-center justify-between">
                            <div class="font-semibold text-sm">{{ $o->reference }}</div>
                            @include('admin.partials.status_pill', ['status' => $o->status])
                        </div>
                        <div class="text-xs text-slate-500 mt-1">
                            {{ $o->consumer?->user?->name ?? '—' }}
                            →
                            {{ $o->supplier?->business_name ?? $o->supplier?->user?->name ?? '—' }}
                            · {{ $o->litres }} L
                        </div>
                    </a>
                @empty
                    <div class="px-5 py-8 text-center text-sm text-slate-500">No orders yet.</div>
                @endforelse
            </div>
        </div>

        {{-- Pending supplier approvals --}}
        <div class="bg-white rounded-xl shadow-sm border border-slate-200">
            <div class="px-5 py-4 border-b border-slate-200 flex items-center justify-between">
                <h3 class="font-semibold text-slate-800">
                    Pending supplier approvals
                    @if ($stats['pending_suppliers'] > 0)
                        <span class="ml-1 text-xs font-bold text-white bg-rose-500 px-2 py-0.5 rounded-full">{{ $stats['pending_suppliers'] }}</span>
                    @endif
                </h3>
                <a href="{{ route('admin.suppliers.index', ['status' => 'pending_approval']) }}" class="text-sm text-blue-600 hover:underline">Review →</a>
            </div>
            <div class="divide-y divide-slate-100">
                @forelse ($pendingSuppliers as $s)
                    <a href="{{ route('admin.suppliers.show', $s) }}" class="block px-5 py-3 hover:bg-slate-50">
                        <div class="font-semibold text-sm">{{ $s->business_name ?? $s->user?->name }}</div>
                        <div class="text-xs text-slate-500">{{ $s->user?->phone }} · joined {{ $s->created_at?->diffForHumans() }}</div>
                    </a>
                @empty
                    <div class="px-5 py-8 text-center text-sm text-slate-500">Nothing in the queue. ✓</div>
                @endforelse
            </div>
        </div>
    </div>
@endsection
