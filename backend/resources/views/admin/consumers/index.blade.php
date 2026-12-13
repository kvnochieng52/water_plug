@extends('admin.layouts.app')

@section('title', 'Consumers')
@section('page_title', 'Consumers')
@section('page_subtitle', 'All water-buying accounts')

@section('content')
    <div class="bg-white rounded-xl shadow-sm border border-slate-200">
        <form method="GET" class="px-5 py-4 border-b border-slate-200 flex items-center gap-3">
            <input type="text" name="q" value="{{ $q }}" placeholder="Search name or phone"
                   class="flex-1 rounded-lg border border-slate-300 px-3 py-2 text-sm focus:outline-none focus:ring-2 focus:ring-blue-500">
            <button class="px-4 py-2 bg-blue-600 text-white rounded-lg text-sm font-semibold hover:bg-blue-700">
                Search
            </button>
            @if ($q)
                <a href="{{ route('admin.consumers.index') }}" class="text-sm text-slate-500 hover:text-slate-800">Clear</a>
            @endif
        </form>

        <div class="overflow-x-auto">
            <table class="w-full text-sm">
                <thead class="bg-slate-50 text-slate-500 uppercase text-xs tracking-wider">
                    <tr>
                        <th class="px-5 py-3 text-left">#</th>
                        <th class="px-5 py-3 text-left">Name</th>
                        <th class="px-5 py-3 text-left">Phone</th>
                        <th class="px-5 py-3 text-left">Household</th>
                        <th class="px-5 py-3 text-left">Default address</th>
                        <th class="px-5 py-3 text-center">Orders</th>
                        <th class="px-5 py-3 text-right">Joined</th>
                    </tr>
                </thead>
                <tbody class="divide-y divide-slate-100">
                    @forelse ($consumers as $c)
                        <tr class="hover:bg-slate-50">
                            <td class="px-5 py-3 text-slate-500">{{ $c->id }}</td>
                            <td class="px-5 py-3 font-semibold">{{ $c->user?->name }}</td>
                            <td class="px-5 py-3 font-mono text-xs">{{ $c->user?->phone }}</td>
                            <td class="px-5 py-3 text-xs text-slate-600">
                                {{ ucfirst($c->household_type ?? '—') }}
                                @if ($c->household_size)
                                    · {{ $c->household_size }} people
                                @endif
                            </td>
                            <td class="px-5 py-3 text-slate-600">{{ $c->default_address ?: '—' }}</td>
                            <td class="px-5 py-3 text-center font-semibold">{{ $c->orders_count }}</td>
                            <td class="px-5 py-3 text-xs text-slate-500 text-right">
                                {{ $c->user?->created_at?->format('d M Y') }}
                            </td>
                        </tr>
                    @empty
                        <tr>
                            <td colspan="7" class="px-5 py-10 text-center text-slate-500">No consumers yet.</td>
                        </tr>
                    @endforelse
                </tbody>
            </table>
        </div>

        <div class="px-5 py-4 border-t border-slate-200">
            {{ $consumers->links() }}
        </div>
    </div>
@endsection
