@extends('admin.layouts.app')

@section('title', 'Orders')
@section('page_title', 'Orders')
@section('page_subtitle', 'All platform orders')

@section('content')
    <div class="bg-white rounded-xl shadow-sm border border-slate-200">
        <form method="GET" class="px-5 py-4 border-b border-slate-200 flex flex-wrap items-center gap-3">
            <input type="text" name="q" value="{{ $q }}" placeholder="Reference, consumer, supplier, phone"
                   class="flex-1 min-w-[240px] rounded-lg border border-slate-300 px-3 py-2 text-sm focus:outline-none focus:ring-2 focus:ring-blue-500">
            <select name="status"
                    class="rounded-lg border border-slate-300 px-3 py-2 text-sm focus:outline-none focus:ring-2 focus:ring-blue-500">
                <option value="">All statuses</option>
                @foreach (['pending', 'accepted', 'en_route', 'delivered', 'completed', 'cancelled', 'declined', 'expired'] as $s)
                    <option value="{{ $s }}" @selected($status === $s)>{{ ucfirst(str_replace('_', ' ', $s)) }}</option>
                @endforeach
            </select>
            <button class="px-4 py-2 bg-blue-600 text-white rounded-lg text-sm font-semibold hover:bg-blue-700">
                Filter
            </button>
            @if ($q || $status)
                <a href="{{ route('admin.orders.index') }}" class="text-sm text-slate-500 hover:text-slate-800">Clear</a>
            @endif
        </form>

        <div class="overflow-x-auto">
            <table class="w-full text-sm">
                <thead class="bg-slate-50 text-slate-500 uppercase text-xs tracking-wider">
                    <tr>
                        <th class="px-5 py-3 text-left">Ref</th>
                        <th class="px-5 py-3 text-left">Consumer</th>
                        <th class="px-5 py-3 text-left">Supplier</th>
                        <th class="px-5 py-3 text-left">Capacity</th>
                        <th class="px-5 py-3 text-right">KES</th>
                        <th class="px-5 py-3 text-left">Status</th>
                        <th class="px-5 py-3 text-right">Placed</th>
                    </tr>
                </thead>
                <tbody class="divide-y divide-slate-100">
                    @forelse ($orders as $o)
                        <tr class="hover:bg-slate-50 cursor-pointer"
                            onclick="window.location='{{ route('admin.orders.show', $o) }}'">
                            <td class="px-5 py-3 font-mono text-xs">{{ $o->reference }}</td>
                            <td class="px-5 py-3">
                                <div>{{ $o->consumer?->user?->name ?? '—' }}</div>
                                <div class="text-xs text-slate-500">{{ $o->consumer?->user?->phone }}</div>
                            </td>
                            <td class="px-5 py-3">
                                {{ $o->supplier?->business_name ?? $o->supplier?->user?->name ?? '—' }}
                            </td>
                            <td class="px-5 py-3 text-xs">
                                {{ $o->capacity?->label ?? $o->litres.' L' }}
                            </td>
                            <td class="px-5 py-3 text-right font-semibold">{{ number_format((float) $o->price_kes, 0) }}</td>
                            <td class="px-5 py-3">@include('admin.partials.status_pill', ['status' => $o->status])</td>
                            <td class="px-5 py-3 text-right text-xs text-slate-500">
                                {{ $o->created_at?->format('d M · H:i') }}
                            </td>
                        </tr>
                    @empty
                        <tr>
                            <td colspan="7" class="px-5 py-10 text-center text-slate-500">No orders match that filter.</td>
                        </tr>
                    @endforelse
                </tbody>
            </table>
        </div>

        <div class="px-5 py-4 border-t border-slate-200">
            {{ $orders->links() }}
        </div>
    </div>
@endsection
