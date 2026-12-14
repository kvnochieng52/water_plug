<!doctype html>
<html>
<head>
    <meta charset="utf-8">
    <title>Order {{ $order->reference }} completed</title>
</head>
<body style="font-family: -apple-system, Segoe UI, Arial, sans-serif; background: #f4f7fb; margin:0; padding:20px;">
<div style="max-width:560px; margin:0 auto; background:#fff; border-radius:12px; overflow:hidden; box-shadow:0 1px 4px rgba(0,0,0,.08);">
    <div style="background:#00A651; padding:20px 24px; color:#fff;">
        <h1 style="margin:0; font-size:20px;">Order completed</h1>
        <p style="margin:4px 0 0; opacity:.9; font-size:13px;">Reference: {{ $order->reference }}</p>
    </div>
    <div style="padding:24px;">
        @if($recipientRole === 'supplier')
            <p>Hi {{ $order->supplier?->user?->name ?? 'there' }},</p>
            <p>
                <strong>{{ $order->consumer?->user?->name ?? 'The customer' }}</strong>
                has confirmed delivery. The order is now closed.
            </p>
        @else
            <p>Hi {{ $order->consumer?->user?->name ?? 'there' }},</p>
            <p>
                Thanks for confirming delivery from
                <strong>{{ $order->supplier?->business_name ?? 'your supplier' }}</strong>.
                The order is now closed.
            </p>
        @endif

        <table style="width:100%; border-collapse:collapse; margin:16px 0;">
            <tr>
                <td style="padding:6px 0; color:#555; font-size:13px;">Capacity</td>
                <td style="padding:6px 0; font-weight:bold;">
                    {{ $order->capacity?->label ?? ($order->litres.' L') }}
                    @if($order->quantity > 1) × {{ $order->quantity }} @endif
                </td>
            </tr>
            <tr>
                <td style="padding:6px 0; color:#555; font-size:13px;">Total</td>
                <td style="padding:6px 0; font-weight:bold; color:#00A651;">
                    KES {{ number_format($order->price_kes, 0) }}
                </td>
            </tr>
            <tr>
                <td style="padding:6px 0; color:#555; font-size:13px;">Delivered to</td>
                <td style="padding:6px 0;">{{ $order->delivery_address }}</td>
            </tr>
        </table>

        @if($recipientRole === 'consumer')
            <p style="color:#555; font-size:13px;">
                Please consider leaving a review for {{ $order->supplier?->business_name ?? 'the supplier' }} in the app.
            </p>
        @endif
    </div>
</div>
</body>
</html>
