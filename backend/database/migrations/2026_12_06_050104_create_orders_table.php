<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::create('orders', function (Blueprint $table) {
            $table->id();
            $table->string('reference', 12)->unique();

            $table->foreignId('consumer_id')->constrained()->cascadeOnDelete();
            $table->foreignId('supplier_id')->nullable()->constrained()->nullOnDelete();
            $table->foreignId('area_id')->constrained()->restrictOnDelete();
            $table->foreignId('capacity_id')->constrained()->restrictOnDelete();

            $table->unsignedInteger('litres');
            $table->decimal('price_kes', 10, 2);
            $table->decimal('commission_kes', 10, 2)->default(0);

            $table->string('delivery_address');
            $table->string('delivery_contact_name')->nullable();
            $table->string('delivery_contact_phone', 20)->nullable();
            $table->decimal('delivery_lat', 10, 7)->nullable();
            $table->decimal('delivery_lng', 10, 7)->nullable();

            // Lifecycle:
            //   pending     — created, waiting for supplier accept
            //   accepted    — supplier accepted
            //   en_route    — supplier marked on the way
            //   delivered   — supplier marked delivered, consumer not yet acknowledged
            //   completed   — consumer acknowledged delivery (terminal, success)
            //   declined    — supplier declined
            //   cancelled   — consumer cancelled before dispatch
            //   expired     — no supplier accepted within TTL
            $table->enum('status', [
                'pending', 'accepted', 'en_route',
                'delivered', 'completed',
                'declined', 'cancelled', 'expired',
            ])->default('pending');

            $table->timestamp('accepted_at')->nullable();
            $table->timestamp('en_route_at')->nullable();
            $table->timestamp('delivered_at')->nullable();
            $table->timestamp('acknowledged_at')->nullable();   // consumer confirmed receipt
            $table->timestamp('completed_at')->nullable();      // terminal state timestamp
            $table->timestamp('cancelled_at')->nullable();
            $table->timestamp('expires_at')->nullable();        // pending orders auto-expire

            $table->unsignedSmallInteger('eta_minutes')->nullable();
            $table->text('notes')->nullable();                  // consumer-provided
            $table->text('decline_reason')->nullable();
            $table->text('cancel_reason')->nullable();
            $table->text('acknowledgement_note')->nullable();   // optional note from consumer on acknowledge

            $table->timestamps();

            $table->index(['status', 'supplier_id']);
            $table->index(['consumer_id', 'status']);
            $table->index(['status', 'expires_at']);
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('orders');
    }
};
