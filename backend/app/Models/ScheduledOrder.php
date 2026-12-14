<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;

class ScheduledOrder extends Model
{
    public const RECURRENCE_ONCE = 'once';
    public const RECURRENCE_WEEKLY = 'weekly';

    protected $fillable = [
        'consumer_id', 'supplier_id', 'capacity_id', 'quantity',
        'delivery_address', 'delivery_lat', 'delivery_lng',
        'delivery_contact_name', 'delivery_contact_phone', 'notes',
        'recurrence', 'next_run_at', 'last_run_at', 'active',
    ];

    protected $casts = [
        'next_run_at' => 'datetime',
        'last_run_at' => 'datetime',
        'active' => 'boolean',
        'delivery_lat' => 'float',
        'delivery_lng' => 'float',
        'quantity' => 'integer',
    ];

    public function consumer(): BelongsTo
    {
        return $this->belongsTo(Consumer::class);
    }

    public function supplier(): BelongsTo
    {
        return $this->belongsTo(Supplier::class);
    }

    public function capacity(): BelongsTo
    {
        return $this->belongsTo(Capacity::class);
    }
}
