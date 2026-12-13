<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::create('payments', function (Blueprint $table) {
            $table->id();
            $table->morphs('payable');
            $table->enum('kind', ['registration', 'order_commission', 'order_payment']);
            $table->decimal('amount_kes', 10, 2);
            $table->string('provider')->default('mpesa');
            $table->string('provider_ref')->nullable();
            $table->enum('status', ['pending', 'successful', 'failed', 'tracked'])->default('pending');
            $table->json('raw')->nullable();
            $table->timestamps();

            $table->index(['provider', 'provider_ref']);
            $table->index(['kind', 'status']);
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('payments');
    }
};
