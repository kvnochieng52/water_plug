<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Database\Eloquent\Relations\BelongsToMany;
use Illuminate\Database\Eloquent\Relations\HasMany;
use Illuminate\Database\Eloquent\Relations\MorphMany;
use Illuminate\Support\Str;

class Supplier extends Model
{
    public const STATUS_PENDING  = 'pending_approval';
    public const STATUS_APPROVED = 'approved';
    public const STATUS_REJECTED = 'rejected';
    public const STATUS_SUSPENDED = 'suspended';

    protected $fillable = [
        'user_id',
        'business_name', 'slug', 'tagline', 'bio',
        'id_number', 'kra_pin', 'business_reg_no',
        'license_number', 'license_expires_on',
        'years_in_business',
        'profile_photo', 'vehicle_photo', 'license_photo', 'id_photo',
        'base_lat', 'base_lng', 'base_address', 'service_radius_km',
        'water_source', 'water_treated', 'treatment_methods', 'potable',
        'last_quality_test_on', 'quality_test_certificate',
        'vehicle_type', 'vehicle_registration', 'tank_material',
        'operating_hours_start', 'operating_hours_end',
        'operates_sundays', 'operates_public_holidays',
        'offers_emergency_delivery', 'average_delivery_minutes',
        'min_order_litres', 'max_order_litres',
        'payment_methods_accepted',
        'mpesa_till_number', 'mpesa_paybill_number',
        'bank_name', 'bank_account_number',
        'emergency_contact_name', 'emergency_contact_phone',
        'languages_spoken',
        'status', 'available',
        'on_vacation', 'vacation_until', 'vacation_message',
        'rating_avg', 'rating_count', 'completed_orders',
        'verified_at', 'verified_by',
        'registration_paid_at', 'registration_payment_ref',
        'rejection_reason',
    ];

    protected $casts = [
        'available' => 'boolean',
        'water_treated' => 'boolean',
        'potable' => 'boolean',
        'operates_sundays' => 'boolean',
        'operates_public_holidays' => 'boolean',
        'offers_emergency_delivery' => 'boolean',
        'base_lat' => 'float',
        'base_lng' => 'float',
        'rating_avg' => 'float',
        'rating_count' => 'integer',
        'completed_orders' => 'integer',
        'service_radius_km' => 'integer',
        'average_delivery_minutes' => 'integer',
        'min_order_litres' => 'integer',
        'max_order_litres' => 'integer',
        'years_in_business' => 'integer',
        'treatment_methods' => 'array',
        'payment_methods_accepted' => 'array',
        'languages_spoken' => 'array',
        'license_expires_on' => 'date',
        'last_quality_test_on' => 'date',
        'registration_paid_at' => 'datetime',
        'verified_at' => 'datetime',
        'on_vacation' => 'boolean',
        'vacation_until' => 'date',
    ];

    protected static function booted(): void
    {
        static::saving(function (self $supplier) {
            if ($supplier->business_name && empty($supplier->slug)) {
                $base = Str::slug($supplier->business_name);
                $candidate = $base;
                $i = 1;
                while (static::where('slug', $candidate)
                    ->where('id', '!=', $supplier->id ?? 0)
                    ->exists()) {
                    $candidate = $base.'-'.(++$i);
                }
                $supplier->slug = $candidate;
            }
        });
    }

    public function user(): BelongsTo
    {
        return $this->belongsTo(User::class);
    }

    public function verifier(): BelongsTo
    {
        return $this->belongsTo(User::class, 'verified_by');
    }

    public function areas(): BelongsToMany
    {
        return $this->belongsToMany(Area::class, 'supplier_area');
    }

    public function capacities(): BelongsToMany
    {
        return $this->belongsToMany(Capacity::class, 'supplier_capacity')
            ->withPivot('price_kes', 'photo', 'description')
            ->withTimestamps();
    }

    public function orders(): HasMany
    {
        return $this->hasMany(Order::class);
    }

    public function branches(): HasMany
    {
        return $this->hasMany(SupplierBranch::class);
    }

    public function reviews(): HasMany
    {
        return $this->hasMany(Review::class);
    }

    public function payments(): MorphMany
    {
        return $this->morphMany(Payment::class, 'payable');
    }

    public function isApproved(): bool
    {
        return $this->status === self::STATUS_APPROVED;
    }

    public function hasPaidRegistration(): bool
    {
        return $this->registration_paid_at !== null;
    }

    public function isVerified(): bool
    {
        return $this->verified_at !== null;
    }

    /**
     * Returns true when the supplier is currently on vacation. Vacation ends
     * automatically if `vacation_until` is in the past.
     */
    public function isOnVacation(): bool
    {
        if (!$this->on_vacation) return false;
        if ($this->vacation_until && $this->vacation_until->isPast()) return false;
        return true;
    }

    /**
     * Returns true when today/now falls inside the configured opening hours
     * and the day of the week is being served. Public-holiday respect is a
     * TODO that depends on a holiday calendar.
     */
    public function isOpenNow(): bool
    {
        if ($this->isOnVacation()) return false;

        $now = now();
        if ($now->dayOfWeek === 0 && !$this->operates_sundays) return false;

        $start = $this->operating_hours_start;
        $end = $this->operating_hours_end;
        if (!$start || !$end) return true;  // no hours configured → always-on

        $nowHM = $now->format('H:i');
        if (strcmp($end, $start) < 0) {
            // Window wraps past midnight.
            return strcmp($nowHM, $start) >= 0 || strcmp($nowHM, $end) < 0;
        }
        return strcmp($nowHM, $start) >= 0 && strcmp($nowHM, $end) < 0;
    }

    public function completenessPct(): int
    {
        $fields = [
            'business_name', 'id_number', 'license_number',
            'base_lat', 'base_lng', 'water_source',
            'vehicle_type', 'vehicle_registration',
            'operating_hours_start', 'operating_hours_end',
            'profile_photo', 'bio',
        ];
        $filled = 0;
        foreach ($fields as $f) {
            if (!empty($this->$f)) {
                $filled++;
            }
        }
        $pct = (int) round(($filled / count($fields)) * 100);
        if ($this->areas()->exists()) {
            $pct = min(100, $pct + 5);
        }
        if ($this->capacities()->exists()) {
            $pct = min(100, $pct + 5);
        }
        return $pct;
    }
}
