@extends('admin.layouts.app')

@section('title', 'Order '.$order->reference)
@section('page_title', 'Order '.$order->reference)
@section('page_subtitle', 'Order detail + manual override')

@section('content')
    <div class="mb-4">
        <a href="{{ route('admin.orders.index') }}" class="text-sm text-blue-600 hover:underline">← Back to orders</a>
    </div>

    <div class="grid grid-cols-1 lg:grid-cols-3 gap-6">
        <div class="lg:col-span-2 space-y-6">
            <div class="bg-white rounded-xl shadow-sm border border-slate-200 p-5">
                <div class="flex items-center justify-between gap-4">
                    <div>
                        <div class="text-lg font-bold font-mono">{{ $order->reference }}</div>
                        <div class="text-sm text-slate-500 mt-1">
                            Placed {{ $order->created_at?->format('d M Y H:i') }}
                        </div>
                    </div>
                    @include('admin.partials.status_pill', ['status' => $order->status])
                </div>

                <dl class="mt-5 grid grid-cols-1 md:grid-cols-2 gap-x-6 gap-y-3 text-sm">
                    <div><dt class="text-slate-500 text-xs uppercase">Consumer</dt>
                        <dd>
                            <div class="font-semibold">{{ $order->consumer?->user?->name ?? '—' }}</div>
                            <div class="text-xs text-slate-500 font-mono">{{ $order->consumer?->user?->phone }}</div>
                        </dd>
                    </div>
                    <div><dt class="text-slate-500 text-xs uppercase">Supplier</dt>
                        <dd>
                            @if ($order->supplier)
                                <a href="{{ route('admin.suppliers.show', $order->supplier) }}" class="text-blue-600 hover:underline font-semibold">
                                    {{ $order->supplier->business_name ?? $order->supplier?->user?->name }}
                                </a>
                                <div class="text-xs text-slate-500">{{ $order->supplier?->user?->phone }}</div>
                            @else
                                <span class="text-slate-500">—</span>
                            @endif
                        </dd>
                    </div>
                    <div><dt class="text-slate-500 text-xs uppercase">Product</dt><dd>{{ $order->capacity?->label ?? $order->litres.' L' }}</dd></div>
                    <div><dt class="text-slate-500 text-xs uppercase">Area</dt><dd>{{ $order->area?->name ?? '—' }}</dd></div>
                    <div><dt class="text-slate-500 text-xs uppercase">Price</dt><dd class="font-semibold">KES {{ number_format((float) $order->price_kes, 0) }}</dd></div>
                    <div><dt class="text-slate-500 text-xs uppercase">Commission</dt><dd>KES {{ number_format((float) $order->commission_kes, 0) }}</dd></div>
                    <div class="md:col-span-2"><dt class="text-slate-500 text-xs uppercase">Delivery address</dt>
                        <dd>
                            {{ $order->delivery_address }}
                            @if ($order->delivery_lat && $order->delivery_lng)
                                <div class="text-xs text-slate-400 font-mono mt-1">
                                    {{ number_format((float) $order->delivery_lat, 5) }},
                                    {{ number_format((float) $order->delivery_lng, 5) }}
                                </div>
                            @endif
                        </dd>
                    </div>
                    @if ($order->notes)
                        <div class="md:col-span-2"><dt class="text-slate-500 text-xs uppercase">Notes</dt><dd>{{ $order->notes }}</dd></div>
                    @endif
                    @if ($order->decline_reason)
                        <div class="md:col-span-2"><dt class="text-slate-500 text-xs uppercase text-rose-700">Decline reason</dt><dd>{{ $order->decline_reason }}</dd></div>
                    @endif
                    @if ($order->cancel_reason)
                        <div class="md:col-span-2"><dt class="text-slate-500 text-xs uppercase text-slate-700">Cancel reason</dt><dd>{{ $order->cancel_reason }}</dd></div>
                    @endif
                </dl>
            </div>

            {{-- Timeline --}}
            <div class="bg-white rounded-xl shadow-sm border border-slate-200 p-5">
                <h3 class="font-semibold mb-4">Timeline</h3>
                @php
                    $events = array_filter([
                        'Placed'               => $order->created_at,
                        'Accepted'             => $order->accepted_at,
                        'On the way'           => $order->en_route_at,
                        'Delivered'            => $order->delivered_at,
                        'Consumer acknowledged'=> $order->acknowledged_at,
                        'Completed'            => $order->completed_at,
                        'Cancelled'            => $order->cancelled_at,
                    ]);
                @endphp
                <ol class="relative border-l-2 border-slate-200 ml-2 space-y-4">
                    @foreach ($events as $label => $at)
                        <li class="pl-4">
                            <span class="absolute -left-2.5 h-5 w-5 rounded-full bg-emerald-500 flex items-center justify-center text-white text-xs">✓</span>
                            <div class="font-semibold text-sm">{{ $label }}</div>
                            <div class="text-xs text-slate-500">{{ $at?->format('d M Y · H:i') }}</div>
                        </li>
                    @endforeach
                </ol>
            </div>

            {{-- Review --}}
            @if ($order->review)
                <div class="bg-amber-50 border border-amber-200 rounded-xl p-5">
                    <h3 class="font-semibold mb-2">Review</h3>
                    <div class="text-amber-500 text-lg">
                        @for ($i = 0; $i < 5; $i++)
                            {{ $i < $order->review->stars ? '★' : '☆' }}
                        @endfor
                    </div>
                    @if ($order->review->comment)
                        <p class="mt-2 text-sm text-slate-700">{{ $order->review->comment }}</p>
                    @endif
                </div>
            @endif
        </div>

        {{-- Right: admin override --}}
        <div class="space-y-4">
            <div class="bg-white rounded-xl shadow-sm border border-slate-200 p-5">
                <h3 class="font-semibold mb-3">Manual override</h3>
                <p class="text-xs text-slate-500 mb-3">
                    Use this to fix a stuck order. The timestamp for the new status is stamped automatically.
                </p>
                <form method="POST" action="{{ route('admin.orders.updateStatus', $order) }}" class="space-y-2">
                    @csrf
                    @method('PATCH')
                    <select name="status" required
                            class="w-full rounded-lg border border-slate-300 px-3 py-2 text-sm">
                        @foreach (['pending', 'accepted', 'en_route', 'delivered', 'completed', 'cancelled', 'declined', 'expired'] as $s)
                            <option value="{{ $s }}" @selected($order->status === $s)>
                                {{ ucfirst(str_replace('_', ' ', $s)) }}
                            </option>
                        @endforeach
                    </select>
                    <input type="text" name="note" placeholder="Decline / cancel reason (optional)"
                           class="w-full rounded-lg border border-slate-300 px-3 py-2 text-sm">
                    <button class="w-full py-2.5 rounded-lg bg-blue-600 hover:bg-blue-700 text-white font-semibold text-sm"
                            onclick="return confirm('Override this order\\'s status?')">
                        Set status
                    </button>
                </form>
            </div>

            {{-- Payments (commission tracking) --}}
            <div class="bg-white rounded-xl shadow-sm border border-slate-200 p-5">
                <h3 class="font-semibold mb-3">Payment records</h3>
                @if ($order->payments->isEmpty())
                    <p class="text-sm text-slate-500">No payment rows for this order.</p>
                @else
                    <ul class="space-y-2 text-sm">
                        @foreach ($order->payments as $p)
                            <li class="flex items-center justify-between border border-slate-200 rounded-lg px-3 py-2">
                                <div>
                                    <div class="font-semibold">{{ str_replace('_', ' ', $p->kind) }}</div>
                                    <div class="text-xs text-slate-500">{{ $p->provider }} · {{ $p->status }}</div>
                                </div>
                                <div class="font-bold">KES {{ number_format((float) $p->amount_kes, 0) }}</div>
                            </li>
                        @endforeach
                    </ul>
                @endif
            </div>
        </div>
    </div>
@endsection
