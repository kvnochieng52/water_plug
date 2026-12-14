<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::create('scheduled_orders', function (Blueprint $table) {
            $table->id();
            $table->foreignId('consumer_id')->constrained('consumers')->cascadeOnDelete();
            $table->foreignId('supplier_id')->constrained('suppliers')->cascadeOnDelete();
            $table->foreignId('capacity_id')->constrained('capacities')->cascadeOnDelete();
            $table->unsignedSmallInteger('quantity')->default(1);
            $table->string('delivery_address', 255);
            $table->decimal('delivery_lat', 10, 7)->nullable();
            $table->decimal('delivery_lng', 10, 7)->nullable();
            $table->string('delivery_contact_name', 120)->nullable();
            $table->string('delivery_contact_phone', 30)->nullable();
            $table->string('notes', 500)->nullable();
            // 'once' = run next_run_at then deactivate; 'weekly' = respin for +7 days.
            $table->string('recurrence', 16)->default('once');
            $table->timestamp('next_run_at');
            $table->timestamp('last_run_at')->nullable();
            $table->boolean('active')->default(true);
            $table->timestamps();

            $table->index(['active', 'next_run_at']);
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('scheduled_orders');
    }
};
