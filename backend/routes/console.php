<?php

use Illuminate\Foundation\Inspiring;
use Illuminate\Support\Facades\Artisan;
use Illuminate\Support\Facades\Schedule;

Artisan::command('inspire', function () {
    $this->comment(Inspiring::quote());
})->purpose('Display an inspiring quote');

// Fire due scheduled_orders every 5 minutes. Requires the host to also
// run `php artisan schedule:run` every minute via cron (or similar).
Schedule::command('orders:run-scheduled')->everyFiveMinutes();
