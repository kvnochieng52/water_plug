@extends('admin.layouts.app')
@section('title', 'Disputes')
@section('content')
<div class="max-w-7xl mx-auto px-4 py-6">
    <div class="flex items-center justify-between mb-4">
        <h1 class="text-2xl font-bold text-slate-800">Disputes</h1>
        <div class="flex gap-1">
            <a href="{{ route('admin.disputes.index') }}"
               class="px-3 py-1.5 rounded-lg text-sm {{ request('status') ? 'bg-slate-200 text-slate-700' : 'bg-blue-600 text-white' }}">All</a>
            <a href="{{ route('admin.disputes.index', ['status' => 'open']) }}"
               class="px-3 py-1.5 rounded-lg text-sm {{ request('status') === 'open' ? 'bg-rose-600 text-white' : 'bg-slate-200 text-slate-700' }}">Open</a>
            <a href="{{ route('admin.disputes.index', ['status' => 'resolved_consumer']) }}"
               class="px-3 py-1.5 rounded-lg text-sm {{ request('status') === 'resolved_consumer' ? 'bg-emerald-600 text-white' : 'bg-slate-200 text-slate-700' }}">For consumer</a>
            <a href="{{ route('admin.disputes.index', ['status' => 'resolved_supplier']) }}"
               class="px-3 py-1.5 rounded-lg text-sm {{ request('status') === 'resolved_supplier' ? 'bg-emerald-600 text-white' : 'bg-slate-200 text-slate-700' }}">For supplier</a>
            <a href="{{ route('admin.disputes.index', ['status' => 'cancelled']) }}"
               class="px-3 py-1.5 rounded-lg text-sm {{ request('status') === 'cancelled' ? 'bg-slate-600 text-white' : 'bg-slate-200 text-slate-700' }}">Cancelled</a>
        </div>
    </div>

    @if (session('status'))
        <div class="mb-4 p-3 rounded-lg bg-emerald-50 text-emerald-800 border border-emerald-200 text-sm">
            {{ session('status') }}
        </div>
    @endif

    <div class="space-y-3">
        @forelse ($disputes as $d)
            <div class="p-4 bg-white rounded-xl shadow-sm border border-slate-200">
                <div class="flex items-start gap-3">
                    <span class="px-2 py-0.5 text-xs font-bold rounded-full
                        @if($d->status === 'open') bg-rose-100 text-rose-700
                        @elseif(str_starts_with($d->status, 'resolved')) bg-emerald-100 text-emerald-700
                        @else bg-slate-200 text-slate-700
                        @endif">
                        {{ strtoupper(str_replace('_', ' ', $d->status)) }}
                    </span>
                    <div class="flex-1">
                        <div class="text-sm font-bold">
                            Order {{ $d->order?->reference ?? '#' . $d->order_id }}
                            <span class="text-slate-500 font-normal">· KES {{ number_format((float) ($d->order?->price_kes ?? 0), 0) }}</span>
                        </div>
                        <div class="text-xs text-slate-600 mt-1">
                            Raised by {{ $d->raised_by_role }} ({{ $d->raisedBy?->name }})
                            · {{ $d->created_at->diffForHumans() }}
                        </div>
                        <p class="mt-2 text-sm text-slate-700 whitespace-pre-line">{{ $d->description }}</p>
                        @if ($d->resolution_note)
                            <div class="mt-2 p-2 bg-slate-50 rounded border border-slate-200 text-xs text-slate-600">
                                <strong>Resolution:</strong> {{ $d->resolution_note }}
                            </div>
                        @endif
                    </div>
                </div>
                @if ($d->status === 'open')
                    <form method="POST" action="{{ route('admin.disputes.resolve', $d) }}" class="mt-3 border-t pt-3 space-y-2">
                        @csrf
                        <textarea name="note" rows="2" placeholder="Resolution note (optional)"
                                  class="w-full rounded-lg border border-slate-300 px-3 py-2 text-sm focus:outline-none focus:ring-2 focus:ring-blue-500"></textarea>
                        <div class="flex gap-2">
                            <button name="outcome" value="resolved_consumer"
                                    class="flex-1 py-2 rounded-lg bg-emerald-600 hover:bg-emerald-700 text-white font-semibold text-sm">
                                Resolve for consumer
                            </button>
                            <button name="outcome" value="resolved_supplier"
                                    class="flex-1 py-2 rounded-lg bg-blue-600 hover:bg-blue-700 text-white font-semibold text-sm">
                                Resolve for supplier
                            </button>
                            <button name="outcome" value="cancelled"
                                    class="flex-1 py-2 rounded-lg bg-slate-500 hover:bg-slate-600 text-white font-semibold text-sm"
                                    onclick="return confirm('Cancel this dispute?')">
                                Cancel
                            </button>
                        </div>
                    </form>
                @endif
            </div>
        @empty
            <div class="p-8 text-center text-slate-500 bg-white rounded-xl border border-slate-200">
                No disputes in this view.
            </div>
        @endforelse
    </div>

    <div class="mt-4">{{ $disputes->links() }}</div>
</div>
@endsection
