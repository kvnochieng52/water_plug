<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Database\Eloquent\Relations\HasMany;

class Consumer extends Model
{
    protected $fillable = [
        'user_id', 'default_area_id', 'default_address', 'landmark',
        'default_lat', 'default_lng',
        'household_type', 'household_size', 'preferred_language',
    ];

    protected $casts = [
        'default_lat' => 'float',
        'default_lng' => 'float',
        'household_size' => 'integer',
    ];

    public function user(): BelongsTo
    {
        return $this->belongsTo(User::class);
    }

    public function defaultArea(): BelongsTo
    {
        return $this->belongsTo(Area::class, 'default_area_id');
    }

    public function orders(): HasMany
    {
        return $this->hasMany(Order::class);
    }
}
