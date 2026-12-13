<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

/**
 * Allow fractional capacity volumes (e.g. 0.5 L for 500 mL retail sachets)
 * alongside the existing big-bowser sizes (3,000 L, 20,000 L, etc.).
 */
return new class extends Migration
{
    public function up(): void
    {
        Schema::table('capacities', function (Blueprint $table) {
            // decimal(10, 3) lets us store volumes from 0.001 L up to
            // 9,999,999.999 L — fine for mL retail up to industrial bowsers.
            // The unique constraint stays on the column — we don't redeclare it.
            $table->decimal('litres', 10, 3)->change();
        });

        Schema::table('orders', function (Blueprint $table) {
            $table->decimal('litres', 10, 3)->change();
        });
    }

    public function down(): void
    {
        Schema::table('capacities', function (Blueprint $table) {
            $table->unsignedInteger('litres')->change();
        });
        Schema::table('orders', function (Blueprint $table) {
            $table->unsignedInteger('litres')->change();
        });
    }
};
