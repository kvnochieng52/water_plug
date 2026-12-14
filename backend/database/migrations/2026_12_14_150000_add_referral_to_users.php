<?php

use App\Models\User;
use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;
use Illuminate\Support\Str;

return new class extends Migration
{
    public function up(): void
    {
        Schema::table('users', function (Blueprint $table) {
            $table->string('referral_code', 10)->nullable()->unique()->after('email');
            $table->foreignId('referred_by_user_id')
                ->nullable()
                ->after('referral_code')
                ->constrained('users')
                ->nullOnDelete();
            $table->boolean('referral_reward_issued')
                ->default(false)
                ->after('referred_by_user_id');
        });

        // Backfill codes for existing users.
        User::whereNull('referral_code')->chunkById(500, function ($chunk) {
            foreach ($chunk as $user) {
                do {
                    $code = strtoupper(Str::random(6));
                } while (User::where('referral_code', $code)->exists());
                $user->referral_code = $code;
                $user->save();
            }
        });
    }

    public function down(): void
    {
        Schema::table('users', function (Blueprint $table) {
            $table->dropForeign(['referred_by_user_id']);
            $table->dropColumn(['referral_code', 'referred_by_user_id', 'referral_reward_issued']);
        });
    }
};
