<!doctype html>
<html>
<head>
    <meta charset="utf-8">
    <title>Order {{ $order->reference }} accepted</title>
</head>
<body style="font-family: -apple-system, Segoe UI, Arial, sans-serif; background: #f4f7fb; margin:0; padding:20px;">
<div style="max-width:560px; margin:0 auto; background:#fff; border-radius:12px; overflow:hidden; box-shadow:0 1px 4px rgba(0,0,0,.08);">
    <div style="background:#1976D2; padding:20px 24px; color:#fff;">
        <h1 style="margin:0; font-size:20px;">Your order was accepted</h1>
        <p style="margin:4px 0 0; opacity:.9; font-size:13px;">Reference: {{ $order->reference }}</p>
    </div>
    <div style="padding:24px;">
        <p>Hi {{ $order->consumer?->user?->name ?? 'there' }},</p>
        <p>
            Good news — <strong>{{ $order->supplier?->business_name ?? 'your supplier' }}</strong>
            accepted your water order and is preparing to deliver.
        </p>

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
                <td style="padding:6px 0; color:#555; font-size:13px;">Deliver to</td>
                <td style="padding:6px 0;">{{ $order->delivery_address }}</td>
            </tr>
            @if($order->eta_minutes)
            <tr>
                <td style="padding:6px 0; color:#555; font-size:13px;">ETA</td>
                <td style="padding:6px 0;">~ {{ $order->eta_minutes }} minutes</td>
            </tr>
            @endif
            @if($order->supplier?->user?->phone)
            <tr>
                <td style="padding:6px 0; color:#555; font-size:13px;">Supplier phone</td>
                <td style="padding:6px 0;">{{ $order->supplier->user->phone }}</td>
            </tr>
            @endif
        </table>

        <p style="color:#555; font-size:13px;">
            You will be notified again when the supplier is on the way and when delivery is complete.
            Please remember to confirm receipt in the app once the water arrives.
        </p>
    </div>
</div>
</body>
</html>
