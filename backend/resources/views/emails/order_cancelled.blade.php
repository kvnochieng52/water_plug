<!doctype html>
<html>
<head>
    <meta charset="utf-8">
    <title>Order {{ $order->reference }} cancelled</title>
</head>
<body style="font-family: -apple-system, Segoe UI, Arial, sans-serif; background: #f4f7fb; margin:0; padding:20px;">
<div style="max-width:560px; margin:0 auto; background:#fff; border-radius:12px; overflow:hidden; box-shadow:0 1px 4px rgba(0,0,0,.08);">
    <div style="background:#B71C1C; padding:20px 24px; color:#fff;">
        <h1 style="margin:0; font-size:20px;">
            @if($cancelledByRole === 'supplier')
                Supplier declined your order
            @else
                Order cancelled
            @endif
        </h1>
        <p style="margin:4px 0 0; opacity:.9; font-size:13px;">Reference: {{ $order->reference }}</p>
    </div>
    <div style="padding:24px;">
        @if($cancelledByRole === 'supplier')
            <p>Hi {{ $order->consumer?->user?->name ?? 'there' }},</p>
            <p>
                <strong>{{ $order->supplier?->business_name ?? 'The supplier' }}</strong>
                couldn't take this order. You can try placing a new order with a different supplier
                from the WaterPlug app.
            </p>
        @else
            <p>Hi {{ $order->supplier?->user?->name ?? 'there' }},</p>
            <p>
                <strong>{{ $order->consumer?->user?->name ?? 'The customer' }}</strong>
                cancelled this order before it was accepted. No action needed.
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
                <td style="padding:6px 0; color:#555; font-size:13px;">Deliver to</td>
                <td style="padding:6px 0;">{{ $order->delivery_address }}</td>
            </tr>
            @if($reason)
            <tr>
                <td style="padding:6px 0; color:#555; font-size:13px;">Reason</td>
                <td style="padding:6px 0;">{{ $reason }}</td>
            </tr>
            @endif
        </table>
    </div>
</div>
</body>
</html>
