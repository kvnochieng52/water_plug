<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;

class OrderMessage extends Model
{
    public const SENDER_CONSUMER = 'consumer';
    public const SENDER_SUPPLIER = 'supplier';

    public const KIND_CANNED = 'canned';
    public const KIND_CUSTOM = 'custom';

    /** Preset chips offered to both sides. Keep short + action-oriented. */
    public const CANNED_SUPPLIER = [
        'On my way — 10 minutes out.',
        'Running late by ~15 minutes, apologies.',
        "I'm outside — please come to the gate.",
        'Please confirm the exact address.',
        'Please send a Google Maps pin.',
        'Could you call me when you get a chance?',
    ];

    public const CANNED_CONSUMER = [
        'Please deliver as soon as possible.',
        'I will meet you at the gate.',
        'Please call me when you arrive.',
        'Running 10 minutes late, sorry.',
        "I'm not home — leave with the guard.",
        'Can you share your ETA?',
    ];

    protected $fillable = [
        'order_id',
        'sender_id',
        'sender_role',
        'body',
        'kind',
        'read_at',
    ];

    protected $casts = [
        'read_at' => 'datetime',
    ];

    public function order(): BelongsTo
    {
        return $this->belongsTo(Order::class);
    }

    public function sender(): BelongsTo
    {
        return $this->belongsTo(User::class, 'sender_id');
    }
}
