<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

/**
 * A single order can now ask for multiple units of a capacity
 * (e.g. 6 × 20 L jerrycans). `price_kes` keeps meaning "total for this
 * order"; `quantity` tells us how many units of the capacity were asked for.
 */
return new class extends Migration
{
    public function up(): void
    {
        Schema::table('orders', function (Blueprint $table) {
            $table->unsignedSmallInteger('quantity')->default(1)->after('litres');
        });
    }

    public function down(): void
    {
        Schema::table('orders', function (Blueprint $table) {
            $table->dropColumn('quantity');
        });
    }
};
