<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::create('suppliers', function (Blueprint $table) {
            $table->id();
            $table->foreignId('user_id')->unique()->constrained()->cascadeOnDelete();

            // Identity / business
            $table->string('business_name')->nullable();
            $table->string('slug')->nullable()->unique();
            $table->string('id_number')->nullable();          // national ID
            $table->string('kra_pin')->nullable();            // tax PIN
            $table->string('business_reg_no')->nullable();    // company registration
            $table->string('license_number')->nullable();     // water permit / health license
            $table->date('license_expires_on')->nullable();
            $table->unsignedTinyInteger('years_in_business')->nullable();
            $table->text('bio')->nullable();                  // supplier-written story shown to consumers
            $table->string('tagline', 160)->nullable();

            // Media
            $table->string('profile_photo')->nullable();
            $table->string('vehicle_photo')->nullable();
            $table->string('license_photo')->nullable();
            $table->string('id_photo')->nullable();

            // Location / coverage
            $table->decimal('base_lat', 10, 7)->nullable();
            $table->decimal('base_lng', 10, 7)->nullable();
            $table->string('base_address')->nullable();
            $table->unsignedSmallInteger('service_radius_km')->default(15);

            // Water source & quality (the "creative" part)
            $table->enum('water_source', [
                'borehole', 'municipal', 'spring', 'rainwater', 'river', 'mixed',
            ])->nullable();
            $table->boolean('water_treated')->default(false);
            $table->json('treatment_methods')->nullable();    // ["chlorination","uv","reverse_osmosis","filtration","boiling"]
            $table->boolean('potable')->default(false);       // safe to drink
            $table->date('last_quality_test_on')->nullable();
            $table->string('quality_test_certificate')->nullable(); // uploaded file path

            // Vehicle / fleet
            $table->enum('vehicle_type', [
                'bowser', 'tanker', 'pickup', 'lorry', 'handcart', 'motorcycle',
            ])->nullable();
            $table->string('vehicle_registration', 20)->nullable();
            $table->enum('tank_material', [
                'stainless_steel', 'plastic', 'aluminium', 'fibreglass',
            ])->nullable();

            // Operations
            $table->time('operating_hours_start')->nullable();
            $table->time('operating_hours_end')->nullable();
            $table->boolean('operates_sundays')->default(true);
            $table->boolean('operates_public_holidays')->default(true);
            $table->boolean('offers_emergency_delivery')->default(false); // 24/7 after-hours
            $table->unsignedSmallInteger('average_delivery_minutes')->nullable();
            $table->unsignedInteger('min_order_litres')->nullable();
            $table->unsignedInteger('max_order_litres')->nullable();

            // Payment preferences (post-MVP wallet / payouts hints)
            $table->json('payment_methods_accepted')->nullable(); // ["cash","mpesa","bank_transfer"]
            $table->string('mpesa_till_number', 20)->nullable();
            $table->string('mpesa_paybill_number', 20)->nullable();
            $table->string('bank_name')->nullable();
            $table->string('bank_account_number')->nullable();

            // Emergency contact
            $table->string('emergency_contact_name')->nullable();
            $table->string('emergency_contact_phone', 20)->nullable();

            // Languages & misc
            $table->json('languages_spoken')->nullable();      // ["en","sw","ki"]

            // Trust / status
            $table->enum('status', ['pending_approval', 'approved', 'rejected', 'suspended'])
                ->default('pending_approval');
            $table->boolean('available')->default(false);
            $table->decimal('rating_avg', 3, 2)->default(0);
            $table->unsignedInteger('rating_count')->default(0);
            $table->unsignedInteger('completed_orders')->default(0);

            // Verification / payment
            $table->timestamp('verified_at')->nullable();
            $table->foreignId('verified_by')->nullable()->constrained('users')->nullOnDelete();
            $table->timestamp('registration_paid_at')->nullable();
            $table->string('registration_payment_ref')->nullable();
            $table->text('rejection_reason')->nullable();

            $table->timestamps();

            $table->index(['status', 'available']);
            $table->index('water_source');
            $table->index('vehicle_type');
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('suppliers');
    }
};
