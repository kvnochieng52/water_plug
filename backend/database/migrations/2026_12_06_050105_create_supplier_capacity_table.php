<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::create('supplier_capacity', function (Blueprint $table) {
            $table->id();
            $table->foreignId('supplier_id')->constrained()->cascadeOnDelete();
            $table->foreignId('capacity_id')->constrained()->cascadeOnDelete();
            $table->decimal('price_kes', 10, 2);
            $table->string('photo')->nullable();        // supplier-uploaded photo of this offering
            $table->text('description')->nullable();    // optional free-text blurb
            $table->timestamps();

            $table->unique(['supplier_id', 'capacity_id']);
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('supplier_capacity');
    }
};
