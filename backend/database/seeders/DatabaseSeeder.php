<?php

namespace Database\Seeders;

use App\Models\Area;
use App\Models\Capacity;
use App\Models\Consumer;
use App\Models\Order;
use App\Models\Setting;
use App\Models\Supplier;
use App\Models\User;
use Illuminate\Database\Seeder;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Hash;

class DatabaseSeeder extends Seeder
{
    public function run(): void
    {
        DB::transaction(function () {
            $this->settings();
            $this->capacities();
            $areas = $this->areas();
            $this->admin();
            $suppliers = $this->suppliers($areas);
            $consumers = $this->consumers($areas);
            $this->sampleOrders($suppliers, $consumers, $areas);
        });
    }

    protected function settings(): void
    {
        Setting::put('commission_pct', 5);
        Setting::put('registration_fee_kes', 200);
        Setting::put('order_ttl_minutes', 30);
        Setting::put('platform_name', 'WaterPlug');
        Setting::put('support_phone', '+254700000000');
    }

    protected function capacities(): array
    {
        $rows = [
            ['litres' => 0.5,   'label' => '500 mL — bottle'],
            ['litres' => 1,     'label' => '1 L — bottle'],
            ['litres' => 5,     'label' => '5 L — jerrycan'],
            ['litres' => 10,    'label' => '10 L — jerrycan'],
            ['litres' => 20,    'label' => '20 L — jerrycan'],
            ['litres' => 3000,  'label' => '3,000 L — small bowser'],
            ['litres' => 5000,  'label' => '5,000 L — standard'],
            ['litres' => 8000,  'label' => '8,000 L — mid bowser'],
            ['litres' => 10000, 'label' => '10,000 L — large bowser'],
            ['litres' => 20000, 'label' => '20,000 L — tanker'],
        ];

        $capacities = [];
        foreach ($rows as $row) {
            $capacities[$row['litres']] = Capacity::updateOrCreate(
                ['litres' => $row['litres']],
                ['label' => $row['label'], 'active' => true],
            );
        }
        return $capacities;
    }

    /** @return array<string, Area> */
    protected function areas(): array
    {
        $rows = [
            ['Westlands', 'Nairobi',  -1.2676,  36.8108],
            ['Kilimani',  'Nairobi',  -1.2920,  36.7820],
            ['Karen',     'Nairobi',  -1.3194,  36.7073],
            ['Lavington', 'Nairobi',  -1.2743,  36.7719],
            ['South B',   'Nairobi',  -1.3098,  36.8370],
            ['Ruaka',     'Kiambu',   -1.2088,  36.7826],
            ['Ruiru',     'Kiambu',   -1.1484,  36.9637],
            ['Thika',     'Kiambu',   -1.0333,  37.0833],
            ['Kitengela', 'Kajiado',  -1.4789,  36.9608],
            ['Ngong',     'Kajiado',  -1.3524,  36.6540],
        ];

        $areas = [];
        foreach ($rows as [$name, $region, $lat, $lng]) {
            $areas[$name] = Area::updateOrCreate(
                ['name' => $name, 'region' => $region],
                ['center_lat' => $lat, 'center_lng' => $lng],
            );
        }
        return $areas;
    }

    protected function admin(): void
    {
        User::updateOrCreate(
            ['phone' => '+254700000001'],
            [
                'name'  => 'Platform Admin',
                'email' => 'admin@waterplug.local',
                'role'  => 'admin',
                'password' => Hash::make('password'),
                'phone_verified_at' => now(),
            ],
        );
        User::updateOrCreate(
            ['phone' => '+254700000002'],
            [
                'name'  => 'Test Admin',
                'email' => 'admin@waterplug.com',
                'role'  => 'admin',
                'password' => Hash::make('password'),
                'phone_verified_at' => now(),
            ],
        );
    }

    /** @return Supplier[] */
    protected function suppliers(array $areas): array
    {
        $capacities = Capacity::pluck('id', 'litres');

        $definitions = [
            [
                'name'  => 'Joseph Mwangi',
                'phone' => '+254711111111',
                'business_name' => 'Crystal Springs Bowsers',
                'tagline' => 'Clean borehole water, delivered in under an hour.',
                'bio' => 'Family-run since 2015. Our boreholes in Kiambu are tested quarterly by NEMA-licensed labs. We only move treated water.',
                'id_number' => '23456789',
                'kra_pin' => 'A001234567X',
                'license_number' => 'WRA/BH/NRB/2024/0912',
                'license_expires_on' => now()->addMonths(10)->toDateString(),
                'years_in_business' => 9,
                'base_lat' => -1.2088, 'base_lng' => 36.7826,
                'base_address' => 'Ruaka Junction, off Limuru Rd',
                'service_radius_km' => 25,
                'water_source' => 'borehole',
                'water_treated' => true,
                'treatment_methods' => ['chlorination', 'uv', 'filtration'],
                'potable' => true,
                'last_quality_test_on' => now()->subWeeks(3)->toDateString(),
                'vehicle_type' => 'bowser',
                'vehicle_registration' => 'KCB 234A',
                'tank_material' => 'stainless_steel',
                'operating_hours_start' => '06:00',
                'operating_hours_end'   => '20:00',
                'operates_sundays' => true,
                'offers_emergency_delivery' => true,
                'average_delivery_minutes' => 45,
                'min_order_litres' => 3000,
                'max_order_litres' => 20000,
                'payment_methods_accepted' => ['cash', 'mpesa'],
                'mpesa_till_number' => '5543210',
                'languages_spoken' => ['en', 'sw', 'ki'],
                'emergency_contact_name' => 'Mary Mwangi',
                'emergency_contact_phone' => '+254722000111',
                'rating_avg' => 4.7, 'rating_count' => 32, 'completed_orders' => 48,
                'areas' => ['Westlands', 'Kilimani', 'Lavington', 'Ruaka'],
                'prices' => [3000 => 2200, 5000 => 3500, 10000 => 6500],
            ],
            [
                'name'  => 'Grace Achieng',
                'phone' => '+254722222222',
                'business_name' => 'AquaRide Tankers',
                'tagline' => '24/7 emergency water across Nairobi south.',
                'bio' => '24/7 emergency water. Chlorinated municipal source, RO polished. We move the 20,000 L trucks when nobody else will.',
                'id_number' => '31122334',
                'kra_pin' => 'A002233445Z',
                'license_number' => 'NCC/WD/2024/1120',
                'license_expires_on' => now()->addYear()->toDateString(),
                'years_in_business' => 5,
                'base_lat' => -1.3098, 'base_lng' => 36.8370,
                'base_address' => 'South B, Nairobi',
                'service_radius_km' => 40,
                'water_source' => 'mixed',
                'water_treated' => true,
                'treatment_methods' => ['chlorination', 'reverse_osmosis'],
                'potable' => true,
                'last_quality_test_on' => now()->subMonths(1)->toDateString(),
                'vehicle_type' => 'tanker',
                'vehicle_registration' => 'KDG 998B',
                'tank_material' => 'aluminium',
                'operating_hours_start' => '00:00',
                'operating_hours_end'   => '23:59',
                'operates_sundays' => true,
                'operates_public_holidays' => true,
                'offers_emergency_delivery' => true,
                'average_delivery_minutes' => 60,
                'min_order_litres' => 5000,
                'max_order_litres' => 20000,
                'payment_methods_accepted' => ['cash', 'mpesa', 'bank_transfer'],
                'mpesa_paybill_number' => '400200',
                'bank_name' => 'KCB',
                'bank_account_number' => '1122334455',
                'languages_spoken' => ['en', 'sw', 'lu'],
                'rating_avg' => 4.5, 'rating_count' => 21, 'completed_orders' => 27,
                'areas' => ['South B', 'Kilimani', 'Karen', 'Kitengela'],
                'prices' => [5000 => 3800, 10000 => 7000, 20000 => 13500],
            ],
            [
                'name'  => 'Peter Otieno',
                'phone' => '+254733333333',
                'business_name' => 'Green Hills Water',
                'tagline' => 'Spring water from the Ngong hills.',
                'bio' => 'Spring water from Ngong Hills. No chemical treatment — natural filtration only. Daytime only; we rest on Sundays.',
                'id_number' => '28889991',
                'license_number' => 'WRA/SPR/KAJ/2023/045',
                'license_expires_on' => now()->addMonths(6)->toDateString(),
                'years_in_business' => 3,
                'base_lat' => -1.3524, 'base_lng' => 36.6540,
                'base_address' => 'Ngong town, Kajiado',
                'service_radius_km' => 15,
                'water_source' => 'spring',
                'water_treated' => false,
                'treatment_methods' => ['filtration'],
                'potable' => true,
                'last_quality_test_on' => now()->subWeeks(5)->toDateString(),
                'vehicle_type' => 'pickup',
                'vehicle_registration' => 'KCT 442C',
                'tank_material' => 'plastic',
                'operating_hours_start' => '07:00',
                'operating_hours_end'   => '18:00',
                'operates_sundays' => false,
                'operates_public_holidays' => false,
                'offers_emergency_delivery' => false,
                'average_delivery_minutes' => 50,
                'min_order_litres' => 3000,
                'max_order_litres' => 8000,
                'payment_methods_accepted' => ['cash', 'mpesa'],
                'mpesa_till_number' => '667788',
                'languages_spoken' => ['en', 'sw'],
                'rating_avg' => 4.2, 'rating_count' => 11, 'completed_orders' => 14,
                'areas' => ['Karen', 'Ngong', 'Kitengela'],
                'prices' => [3000 => 2500, 5000 => 4000, 8000 => 6200],
            ],
        ];

        $suppliers = [];
        foreach ($definitions as $def) {
            $user = User::updateOrCreate(
                ['phone' => $def['phone']],
                [
                    'name' => $def['name'],
                    'role' => 'supplier',
                    'password' => Hash::make('password'),
                    'phone_verified_at' => now(),
                ],
            );

            $supplierFields = collect($def)->except(['name', 'phone', 'areas', 'prices'])->all();
            $supplierFields['status']   = Supplier::STATUS_APPROVED;
            $supplierFields['available']= true;
            $supplierFields['registration_paid_at'] = now()->subDays(30);
            $supplierFields['registration_payment_ref'] = 'SEED-'.strtoupper(substr(md5($def['phone']), 0, 8));
            $supplierFields['verified_at'] = now()->subDays(29);

            $supplier = Supplier::updateOrCreate(
                ['user_id' => $user->id],
                $supplierFields,
            );

            $supplier->areas()->sync(
                collect($def['areas'])->map(fn ($name) => $areas[$name]->id)->all(),
            );

            $pivot = [];
            foreach ($def['prices'] as $litres => $price) {
                if (isset($capacities[$litres])) {
                    $pivot[$capacities[$litres]] = ['price_kes' => $price];
                }
            }
            $supplier->capacities()->sync($pivot);

            $suppliers[] = $supplier->fresh(['areas', 'capacities']);
        }

        return $suppliers;
    }

    /** @return Consumer[] */
    protected function consumers(array $areas): array
    {
        $rows = [
            ['Alice Wanjiku', '+254700111222', 'Lavington', 'Hatheru Road, House 14', -1.2743,  36.7719, 'residential', 4, 'en'],
            ['Brian Kimani',  '+254700333444', 'Westlands', 'Rhapta Road, Apt 7B',    -1.2676,  36.8108, 'residential', 2, 'en'],
            ['Jamii School',  '+254700555666', 'Ruiru',     'Membley Estate',         -1.1484,  36.9637, 'institution', 320, 'sw'],
        ];

        $consumers = [];
        foreach ($rows as [$name, $phone, $area, $address, $lat, $lng, $type, $size, $lang]) {
            $user = User::updateOrCreate(
                ['phone' => $phone],
                [
                    'name' => $name,
                    'role' => 'consumer',
                    'password' => Hash::make('password'),
                    'phone_verified_at' => now(),
                ],
            );
            $consumers[] = Consumer::updateOrCreate(
                ['user_id' => $user->id],
                [
                    'default_area_id'   => $areas[$area]->id,
                    'default_address'   => $address,
                    'default_lat'       => $lat,
                    'default_lng'       => $lng,
                    'household_type'    => $type,
                    'household_size'    => $size,
                    'preferred_language'=> $lang,
                ],
            );
        }
        return $consumers;
    }

    protected function sampleOrders(array $suppliers, array $consumers, array $areas): void
    {
        // One pending order (fresh request), one in-flight, one delivered-awaiting-ack,
        // and one completed — so the UI has all states.
        $commissionPct = (float) Setting::get('commission_pct', 5);

        $scenarios = [
            [$consumers[0], $suppliers[0], 'Lavington',  5000,  3500, Order::STATUS_PENDING],
            [$consumers[1], $suppliers[1], 'Westlands',  10000, 7000, Order::STATUS_EN_ROUTE],
            [$consumers[0], $suppliers[0], 'Lavington',  3000,  2200, Order::STATUS_DELIVERED],
            [$consumers[2], $suppliers[1], 'Ruiru',      20000, 13500, Order::STATUS_COMPLETED],
        ];

        foreach ($scenarios as [$consumer, $supplier, $areaName, $litres, $price, $status]) {
            $capacity = Capacity::where('litres', $litres)->firstOrFail();

            $attrs = [
                'consumer_id'   => $consumer->id,
                'supplier_id'   => $supplier->id,
                'area_id'       => $areas[$areaName]->id,
                'capacity_id'   => $capacity->id,
                'litres'        => $litres,
                'price_kes'     => $price,
                'commission_kes'=> round($price * $commissionPct / 100, 2),
                'delivery_address' => $consumer->default_address,
                'delivery_contact_name' => $consumer->user->name,
                'delivery_contact_phone' => $consumer->user->phone,
                'delivery_lat'  => $consumer->default_lat,
                'delivery_lng'  => $consumer->default_lng,
                'eta_minutes'   => $supplier->average_delivery_minutes,
                'status'        => $status,
                'expires_at'    => now()->addMinutes(30),
            ];

            if ($status === Order::STATUS_EN_ROUTE) {
                $attrs['accepted_at'] = now()->subMinutes(20);
                $attrs['en_route_at'] = now()->subMinutes(5);
            }
            if ($status === Order::STATUS_DELIVERED) {
                $attrs['accepted_at'] = now()->subHours(2);
                $attrs['en_route_at'] = now()->subHours(1);
                $attrs['delivered_at']= now()->subMinutes(20);
            }
            if ($status === Order::STATUS_COMPLETED) {
                $attrs['accepted_at']    = now()->subDays(1)->subHours(3);
                $attrs['en_route_at']    = now()->subDays(1)->subHours(2);
                $attrs['delivered_at']   = now()->subDays(1)->subHours(1);
                $attrs['acknowledged_at']= now()->subDays(1);
                $attrs['completed_at']   = now()->subDays(1);
            }

            Order::create($attrs);
        }
    }
}
