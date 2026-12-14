<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::table('suppliers', function (Blueprint $table) {
            $table->boolean('on_vacation')
                ->default(false)
                ->after('available');
            $table->date('vacation_until')
                ->nullable()
                ->after('on_vacation');
            $table->string('vacation_message', 160)
                ->nullable()
                ->after('vacation_until');
        });
    }

    public function down(): void
    {
        Schema::table('suppliers', function (Blueprint $table) {
            $table->dropColumn(['on_vacation', 'vacation_until', 'vacation_message']);
        });
    }
};
