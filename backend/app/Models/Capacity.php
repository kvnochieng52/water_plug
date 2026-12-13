<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsToMany;

class Capacity extends Model
{
    protected $table = 'capacities';

    protected $fillable = ['litres', 'label', 'active'];

    protected $casts = [
        'litres' => 'float',
        'active' => 'boolean',
    ];

    public function suppliers(): BelongsToMany
    {
        return $this->belongsToMany(Supplier::class, 'supplier_capacity')
            ->withPivot('price_kes')
            ->withTimestamps();
    }
}
