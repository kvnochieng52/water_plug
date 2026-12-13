@extends('admin.layouts.app')

@section('title', 'Suppliers')
@section('page_title', 'Suppliers')
@section('page_subtitle', 'Approve, reject and manage supplier accounts')

@section('content')
    <div class="bg-white rounded-xl shadow-sm border border-slate-200">
        <form method="GET" class="px-5 py-4 border-b border-slate-200 flex flex-wrap items-center gap-3">
            <input type="text" name="q" value="{{ $q }}" placeholder="Search business name, owner, phone"
                   class="flex-1 min-w-[220px] rounded-lg border border-slate-300 px-3 py-2 text-sm focus:outline-none focus:ring-2 focus:ring-blue-500">
            <select name="status"
                    class="rounded-lg border border-slate-300 px-3 py-2 text-sm focus:outline-none focus:ring-2 focus:ring-blue-500">
                <option value="">All statuses</option>
                @foreach (['pending_approval', 'approved', 'rejected', 'suspended'] as $s)
                    <option value="{{ $s }}" @selected($status === $s)>
                        {{ ucfirst(str_replace('_', ' ', $s)) }}
                    </option>
                @endforeach
            </select>
            <button class="px-4 py-2 bg-blue-600 text-white rounded-lg text-sm font-semibold hover:bg-blue-700">
                Filter
            </button>
            @if ($q || $status)
                <a href="{{ route('admin.suppliers.index') }}" class="text-sm text-slate-500 hover:text-slate-800">Clear</a>
            @endif
        </form>

        <div class="overflow-x-auto">
            <table class="w-full text-sm">
                <thead class="bg-slate-50 text-slate-500 uppercase text-xs tracking-wider">
                    <tr>
                        <th class="px-5 py-3 text-left">#</th>
                        <th class="px-5 py-3 text-left">Business</th>
                        <th class="px-5 py-3 text-left">Owner / phone</th>
                        <th class="px-5 py-3 text-left">Status</th>
                        <th class="px-5 py-3 text-center">Available</th>
                        <th class="px-5 py-3 text-center">Products</th>
                        <th class="px-5 py-3 text-center">Branches</th>
                        <th class="px-5 py-3 text-center">Orders</th>
                        <th class="px-5 py-3 text-right">Joined</th>
                    </tr>
                </thead>
                <tbody class="divide-y divide-slate-100">
                    @forelse ($suppliers as $s)
                        <tr class="hover:bg-slate-50 cursor-pointer" onclick="window.location='{{ route('admin.suppliers.show', $s) }}'">
                            <td class="px-5 py-3 text-slate-500">{{ $s->id }}</td>
                            <td class="px-5 py-3 font-semibold">
                                {{ $s->business_name ?? $s->user?->name ?? '—' }}
                                @if ($s->tagline)
                                    <div class="text-xs text-slate-500 font-normal">{{ $s->tagline }}</div>
                                @endif
                            </td>
                            <td class="px-5 py-3">
                                <div>{{ $s->user?->name }}</div>
                                <div class="text-xs text-slate-500 font-mono">{{ $s->user?->phone }}</div>
                            </td>
                            <td class="px-5 py-3">
                                @include('admin.partials.status_pill', ['status' => $s->status])
                            </td>
                            <td class="px-5 py-3 text-center">
                                {!! $s->available
                                    ? '<span class="inline-block w-2.5 h-2.5 rounded-full bg-emerald-500"></span>'
                                    : '<span class="inline-block w-2.5 h-2.5 rounded-full bg-slate-300"></span>' !!}
                            </td>
                            <td class="px-5 py-3 text-center font-semibold">{{ $s->capacities_count }}</td>
                            <td class="px-5 py-3 text-center">{{ $s->branches_count }}</td>
                            <td class="px-5 py-3 text-center">{{ $s->orders_count }}</td>
                            <td class="px-5 py-3 text-xs text-slate-500 text-right">
                                {{ $s->created_at?->format('d M Y') }}
                            </td>
                        </tr>
                    @empty
                        <tr>
                            <td colspan="9" class="px-5 py-10 text-center text-slate-500">No suppliers match that filter.</td>
                        </tr>
                    @endforelse
                </tbody>
            </table>
        </div>

        <div class="px-5 py-4 border-t border-slate-200">
            {{ $suppliers->links() }}
        </div>
    </div>
@endsection
