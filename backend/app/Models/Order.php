<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Database\Eloquent\Relations\HasOne;
use Illuminate\Database\Eloquent\Relations\MorphMany;
use Illuminate\Support\Str;

class Order extends Model
{
    public const STATUS_PENDING   = 'pending';
    public const STATUS_ACCEPTED  = 'accepted';
    public const STATUS_EN_ROUTE  = 'en_route';
    public const STATUS_DELIVERED = 'delivered';   // supplier marked delivered, awaiting ack
    public const STATUS_COMPLETED = 'completed';   // consumer acknowledged — terminal success
    public const STATUS_DECLINED  = 'declined';
    public const STATUS_CANCELLED = 'cancelled';
    public const STATUS_EXPIRED   = 'expired';

    public const ACTIVE_STATUSES = [
        self::STATUS_PENDING, self::STATUS_ACCEPTED,
        self::STATUS_EN_ROUTE, self::STATUS_DELIVERED,
    ];

    public const TERMINAL_STATUSES = [
        self::STATUS_COMPLETED, self::STATUS_DECLINED,
        self::STATUS_CANCELLED, self::STATUS_EXPIRED,
    ];

    public function disputes()
    {
        return $this->hasMany(\App\Models\Dispute::class);
    }

    protected $fillable = [
        'reference',
        'consumer_id', 'supplier_id', 'area_id', 'capacity_id',
        'litres', 'quantity', 'price_kes', 'commission_kes',
        'promo_code_id', 'discount_kes',
        'delivery_address', 'delivery_contact_name', 'delivery_contact_phone',
        'delivery_lat', 'delivery_lng',
        'status',
        'accepted_at', 'en_route_at', 'delivered_at',
        'acknowledged_at', 'completed_at', 'cancelled_at', 'expires_at',
        'eta_minutes', 'notes',
        'decline_reason', 'cancel_reason', 'acknowledgement_note',
    ];

    protected $casts = [
        'litres' => 'float',
        'quantity' => 'integer',
        'price_kes' => 'decimal:2',
        'commission_kes' => 'decimal:2',
        'discount_kes' => 'decimal:2',
        'delivery_lat' => 'float',
        'delivery_lng' => 'float',
        'accepted_at' => 'datetime',
        'en_route_at' => 'datetime',
        'delivered_at' => 'datetime',
        'acknowledged_at' => 'datetime',
        'completed_at' => 'datetime',
        'cancelled_at' => 'datetime',
        'expires_at' => 'datetime',
    ];

    protected static function booted(): void
    {
        static::creating(function (self $order) {
            $order->reference ??= 'WP-'.strtoupper(Str::random(7));
        });
    }

    public function consumer(): BelongsTo
    {
        return $this->belongsTo(Consumer::class);
    }

    public function supplier(): BelongsTo
    {
        return $this->belongsTo(Supplier::class);
    }

    public function area(): BelongsTo
    {
        return $this->belongsTo(Area::class);
    }

    public function capacity(): BelongsTo
    {
        return $this->belongsTo(Capacity::class);
    }

    public function review(): HasOne
    {
        return $this->hasOne(Review::class);
    }

    public function payments(): MorphMany
    {
        return $this->morphMany(Payment::class, 'payable');
    }

    public function isTerminal(): bool
    {
        return in_array($this->status, self::TERMINAL_STATUSES, true);
    }

    public function isActive(): bool
    {
        return in_array($this->status, self::ACTIVE_STATUSES, true);
    }

    public function timeline(): array
    {
        return array_filter([
            'placed_at'      => $this->created_at?->toIso8601String(),
            'accepted_at'    => $this->accepted_at?->toIso8601String(),
            'en_route_at'    => $this->en_route_at?->toIso8601String(),
            'delivered_at'   => $this->delivered_at?->toIso8601String(),
            'acknowledged_at'=> $this->acknowledged_at?->toIso8601String(),
            'completed_at'   => $this->completed_at?->toIso8601String(),
            'cancelled_at'   => $this->cancelled_at?->toIso8601String(),
        ]);
    }
}
