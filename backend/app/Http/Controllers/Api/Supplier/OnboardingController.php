<?php

namespace App\Http\Controllers\Api\Supplier;

use App\Http\Controllers\Controller;
use App\Models\Payment;
use App\Models\Setting;
use App\Models\Supplier;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Illuminate\Validation\Rule;

class OnboardingController extends Controller
{
    public const WATER_SOURCES = ['borehole', 'municipal', 'spring', 'rainwater', 'river', 'mixed'];
    public const TREATMENTS    = ['chlorination', 'uv', 'reverse_osmosis', 'filtration', 'boiling', 'ozone'];
    public const VEHICLE_TYPES = ['bowser', 'tanker', 'pickup', 'lorry', 'handcart', 'motorcycle'];
    public const TANK_MATERIALS = ['stainless_steel', 'plastic', 'aluminium', 'fibreglass'];
    public const PAYMENT_METHODS = ['cash', 'mpesa', 'bank_transfer'];
    public const LANGUAGES = ['en', 'sw', 'ki', 'lu', 'ka', 'me'];

    public function show(Request $request): JsonResponse
    {
        $supplier = $request->user()->supplier()
            ->with(['areas', 'capacities'])
            ->firstOrCreate(['user_id' => $request->user()->id]);

        return response()->json([
            'supplier' => $supplier,
            'completeness_pct' => $supplier->completenessPct(),
            'can_go_live' => $supplier->isApproved() && $supplier->hasPaidRegistration(),
            'next' => $this->nextStep($supplier),
            'enums' => $this->enums(),
        ]);
    }

    public function store(Request $request): JsonResponse
    {
        // Every field here uses `sometimes` so the same endpoint handles both
        // first-time onboarding and later partial edits from the dashboard.
        // The controller only writes what the client actually sent.
        $data = $request->validate([
            // Identity
            'business_name'    => ['sometimes', 'string', 'max:120'],
            'tagline'          => ['sometimes', 'nullable', 'string', 'max:160'],
            'bio'              => ['sometimes', 'nullable', 'string', 'max:2000'],
            'id_number'        => ['sometimes', 'string', 'max:40'],
            'kra_pin'          => ['sometimes', 'nullable', 'string', 'max:40'],
            'business_reg_no'  => ['sometimes', 'nullable', 'string', 'max:60'],
            'license_number'   => ['sometimes', 'nullable', 'string', 'max:60'],
            'license_expires_on' => ['sometimes', 'nullable', 'date', 'after:today'],
            'years_in_business' => ['sometimes', 'nullable', 'integer', 'min:0', 'max:80'],

            // Location
            'base_lat'          => ['sometimes', 'numeric', 'between:-90,90'],
            'base_lng'          => ['sometimes', 'numeric', 'between:-180,180'],
            'base_address'      => ['sometimes', 'string', 'max:200'],
            'service_radius_km' => ['sometimes', 'nullable', 'integer', 'min:1', 'max:200'],

            // Water
            'water_source'       => ['sometimes', 'nullable', Rule::in(self::WATER_SOURCES)],
            'water_treated'      => ['sometimes', 'boolean'],
            'treatment_methods'  => ['sometimes', 'nullable', 'array'],
            'treatment_methods.*' => [Rule::in(self::TREATMENTS)],
            'potable'            => ['sometimes', 'boolean'],
            'last_quality_test_on' => ['sometimes', 'nullable', 'date', 'before_or_equal:today'],

            // Vehicle
            'vehicle_type'         => ['sometimes', 'nullable', Rule::in(self::VEHICLE_TYPES)],
            'vehicle_registration' => ['sometimes', 'nullable', 'string', 'max:20'],
            'tank_material'        => ['sometimes', 'nullable', Rule::in(self::TANK_MATERIALS)],

            // Operations
            'operating_hours_start' => ['sometimes', 'nullable', 'date_format:H:i'],
            'operating_hours_end'   => ['sometimes', 'nullable', 'date_format:H:i'],
            'operates_sundays'      => ['sometimes', 'boolean'],
            'operates_public_holidays' => ['sometimes', 'boolean'],
            'offers_emergency_delivery' => ['sometimes', 'boolean'],
            'average_delivery_minutes' => ['sometimes', 'nullable', 'integer', 'min:5', 'max:720'],
            'min_order_litres' => ['sometimes', 'nullable', 'integer', 'min:100'],
            'max_order_litres' => ['sometimes', 'nullable', 'integer', 'min:100', 'gte:min_order_litres'],

            // Payment
            'payment_methods_accepted'   => ['sometimes', 'nullable', 'array'],
            'payment_methods_accepted.*' => [Rule::in(self::PAYMENT_METHODS)],
            'mpesa_till_number'    => ['sometimes', 'nullable', 'string', 'max:20'],
            'mpesa_paybill_number' => ['sometimes', 'nullable', 'string', 'max:20'],
            'bank_name'            => ['sometimes', 'nullable', 'string', 'max:80'],
            'bank_account_number'  => ['sometimes', 'nullable', 'string', 'max:40'],

            // Emergency
            'emergency_contact_name'  => ['sometimes', 'nullable', 'string', 'max:120'],
            'emergency_contact_phone' => ['sometimes', 'nullable', 'regex:/^\+?\d{9,15}$/'],

            // Languages
            'languages_spoken'   => ['sometimes', 'nullable', 'array'],
            'languages_spoken.*' => [Rule::in(self::LANGUAGES)],

            // Coverage & price list
            'area_ids'            => ['sometimes', 'array', 'min:1'],
            'area_ids.*'          => ['integer', 'exists:areas,id'],
            'capacities'          => ['sometimes', 'array', 'min:1'],
            'capacities.*.capacity_id' => ['required_with:capacities', 'integer', 'exists:capacities,id'],
            'capacities.*.price_kes'   => ['required_with:capacities', 'numeric', 'min:1', 'max:1000000'],
        ]);

        $supplier = Supplier::firstOrCreate(['user_id' => $request->user()->id]);

        DB::transaction(function () use ($supplier, $data) {
            $scalars = collect($data)->except(['area_ids', 'capacities'])->all();
            if (!empty($scalars)) {
                $supplier->fill($scalars);
                $supplier->save();
            }

            if (array_key_exists('area_ids', $data)) {
                $supplier->areas()->sync($data['area_ids']);
            }

            if (array_key_exists('capacities', $data)) {
                $pivot = collect($data['capacities'])->mapWithKeys(fn ($c) => [
                    $c['capacity_id'] => ['price_kes' => $c['price_kes']],
                ])->all();
                $supplier->capacities()->sync($pivot);
            }
        });

        $supplier->refresh()->load(['areas', 'capacities', 'branches']);

        return response()->json([
            'supplier' => $supplier,
            'completeness_pct' => $supplier->completenessPct(),
            'next' => $this->nextStep($supplier),
        ]);
    }

    public function payRegistration(Request $request): JsonResponse
    {
        $supplier = $request->user()->supplier;
        if (!$supplier) {
            return response()->json(['message' => 'Not a supplier account'], 403);
        }

        if ($supplier->hasPaidRegistration()) {
            return response()->json(['message' => 'Already paid'], 409);
        }

        $amount = (float) Setting::get('registration_fee_kes', 200);
        $ref = 'REG-'.strtoupper(bin2hex(random_bytes(4)));

        $payment = Payment::create([
            'payable_type' => Supplier::class,
            'payable_id'   => $supplier->id,
            'kind'         => Payment::KIND_REGISTRATION,
            'amount_kes'   => $amount,
            'provider'     => 'mpesa',
            'provider_ref' => $ref,
            'status'       => 'pending',
        ]);

        // In local/dev we auto-complete so the full flow works without M-Pesa.
        if (app()->environment('local', 'testing')) {
            $payment->update(['status' => 'successful']);
            $supplier->update([
                'registration_paid_at' => now(),
                'registration_payment_ref' => $ref,
            ]);
        }

        return response()->json([
            'message'    => app()->environment('local', 'testing')
                ? 'Registration auto-completed (dev mode)'
                : 'STK push initiated — complete the payment on your phone',
            'payment'    => $payment->fresh(),
            'amount_kes' => $amount,
            'supplier'   => $supplier->fresh(),
        ]);
    }

    protected function nextStep(Supplier $supplier): ?string
    {
        if (!$supplier->business_name || !$supplier->areas()->exists() || !$supplier->capacities()->exists()) {
            return 'complete_profile';
        }
        if (!$supplier->hasPaidRegistration()) {
            return 'pay_registration';
        }
        if ($supplier->status === Supplier::STATUS_PENDING) {
            return 'await_approval';
        }
        if ($supplier->status === Supplier::STATUS_REJECTED) {
            return 'rejected';
        }
        return null;
    }

    protected function enums(): array
    {
        return [
            'water_sources'    => self::WATER_SOURCES,
            'treatments'       => self::TREATMENTS,
            'vehicle_types'    => self::VEHICLE_TYPES,
            'tank_materials'   => self::TANK_MATERIALS,
            'payment_methods'  => self::PAYMENT_METHODS,
            'languages'        => self::LANGUAGES,
        ];
    }
}
