<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;

class Dispute extends Model
{
    public const STATUS_OPEN = 'open';
    public const STATUS_RESOLVED_CONSUMER = 'resolved_consumer';
    public const STATUS_RESOLVED_SUPPLIER = 'resolved_supplier';
    public const STATUS_CANCELLED = 'cancelled';

    protected $fillable = [
        'order_id', 'raised_by_user_id', 'raised_by_role',
        'description', 'status', 'resolution_note',
        'resolved_by_user_id', 'resolved_at',
    ];

    protected $casts = [
        'resolved_at' => 'datetime',
    ];

    public function order(): BelongsTo
    {
        return $this->belongsTo(Order::class);
    }

    public function raisedBy(): BelongsTo
    {
        return $this->belongsTo(User::class, 'raised_by_user_id');
    }

    public function resolvedBy(): BelongsTo
    {
        return $this->belongsTo(User::class, 'resolved_by_user_id');
    }

    public function isOpen(): bool
    {
        return $this->status === self::STATUS_OPEN;
    }
}
