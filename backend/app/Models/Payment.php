<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\MorphTo;

class Payment extends Model
{
    public const KIND_REGISTRATION = 'registration';
    public const KIND_ORDER_COMMISSION = 'order_commission';
    public const KIND_ORDER_PAYMENT = 'order_payment';

    protected $fillable = [
        'payable_type', 'payable_id',
        'kind', 'amount_kes', 'provider', 'provider_ref',
        'status', 'raw',
    ];

    protected $casts = [
        'amount_kes' => 'decimal:2',
        'raw' => 'array',
    ];

    public function payable(): MorphTo
    {
        return $this->morphTo();
    }
}
