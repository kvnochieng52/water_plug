<?php

use App\Http\Controllers\Api\AreaController;
use App\Http\Controllers\Api\AuthController;
use App\Http\Controllers\Api\Consumer\OrderController as ConsumerOrderController;
use App\Http\Controllers\Api\Consumer\ScheduledOrderController;
use App\Http\Controllers\Api\FavouriteSupplierController;
use App\Http\Controllers\Api\MeController;
use App\Http\Controllers\Api\OrderMessageController;
use App\Http\Controllers\Api\ProductController;
use App\Http\Controllers\Api\PromotionController;
use App\Http\Controllers\Api\RegistrationController;
use App\Http\Controllers\Api\SupplierController;
use App\Http\Controllers\Api\SupplierReviewsController;
use App\Http\Controllers\Api\Supplier\AvailabilityController;
use App\Http\Controllers\Api\Supplier\CapacityController;
use App\Http\Controllers\Api\Supplier\EarningsController;
use App\Http\Controllers\Api\Supplier\OnboardingController;
use App\Http\Controllers\Api\Supplier\OrderController as SupplierOrderController;
use App\Http\Controllers\Api\SupplierNearbyController;
use App\Http\Controllers\Api\Webhook\MpesaController;
use Illuminate\Support\Facades\Route;

Route::post('auth/request-otp', [AuthController::class, 'requestOtp']);
Route::post('auth/verify-otp',  [AuthController::class, 'verifyOtp']);

// Phone + password flow
Route::post('auth/register-consumer', [RegistrationController::class, 'registerConsumer']);
Route::post('auth/register-supplier', [RegistrationController::class, 'registerSupplier']);
Route::post('auth/login',             [RegistrationController::class, 'login']);

Route::get('areas',      [AreaController::class, 'areas']);
Route::get('capacities', [AreaController::class, 'capacities']);
Route::get('suppliers',  [SupplierController::class, 'index']);
Route::get('suppliers/{supplier}/reviews', [SupplierReviewsController::class, 'index']);
Route::get('products',   [ProductController::class, 'index']);
Route::get('promotions', [PromotionController::class, 'index']);
Route::post('promotions/validate', [PromotionController::class, 'validateCode']);

Route::post('webhooks/mpesa/stk-callback', [MpesaController::class, 'stkCallback']);

Route::middleware('auth:sanctum')->group(function () {
    Route::post('auth/logout', [AuthController::class, 'logout']);

    Route::get('me',   [MeController::class, 'show']);
    Route::patch('me', [MeController::class, 'update']);

    Route::get('suppliers/nearby', SupplierNearbyController::class);

    // Consumer favourite suppliers (heart toggle + list).
    Route::get('favourites',                     [FavouriteSupplierController::class, 'index']);
    Route::get('favourites/ids',                 [FavouriteSupplierController::class, 'ids']);
    Route::post('favourites/{supplier}/toggle',  [FavouriteSupplierController::class, 'toggle']);

    // Disputes — either side can open, list, view their own.
    Route::get('disputes',                 [App\Http\Controllers\Api\DisputeController::class, 'index']);
    Route::post('orders/{order}/disputes', [App\Http\Controllers\Api\DisputeController::class, 'store']);

    // Order messages — both consumer and supplier can read/write their own
    // order's thread. Controller enforces side-of-order authorisation.
    Route::get('orders/{order}/messages',        [OrderMessageController::class, 'index']);
    Route::post('orders/{order}/messages',       [OrderMessageController::class, 'store']);
    Route::get('orders/{order}/messages/unread', [OrderMessageController::class, 'unreadCount']);

    // Scheduled (one-off future orders + weekly subscription).
    Route::get('scheduled-orders',               [ScheduledOrderController::class, 'index']);
    Route::post('scheduled-orders',              [ScheduledOrderController::class, 'store']);
    Route::delete('scheduled-orders/{schedule}', [ScheduledOrderController::class, 'destroy']);

    // Consumer order flow
    Route::prefix('orders')->group(function () {
        Route::get('/',                     [ConsumerOrderController::class, 'index']);
        Route::post('/',                    [ConsumerOrderController::class, 'store']);
        Route::get('{order}',               [ConsumerOrderController::class, 'show']);
        Route::post('{order}/acknowledge',  [ConsumerOrderController::class, 'acknowledge']);
        Route::post('{order}/cancel',       [ConsumerOrderController::class, 'cancel']);
        Route::post('{order}/review',       [ConsumerOrderController::class, 'review']);
    });

    // Supplier portal
    Route::prefix('supplier')->group(function () {
        Route::get('onboarding',           [OnboardingController::class, 'show']);
        Route::post('onboarding',          [OnboardingController::class, 'store']);
        Route::post('pay-registration',    [OnboardingController::class, 'payRegistration']);
        Route::get('capacities',           [CapacityController::class, 'index']);
        Route::post('capacities',          [CapacityController::class, 'store']);
        Route::patch('availability',       [AvailabilityController::class, 'update']);

        Route::get('earnings',             [EarningsController::class, 'summary']);
        Route::get('earnings/export.csv',  [EarningsController::class, 'exportCsv']);

        Route::get('orders',               [SupplierOrderController::class, 'index']);
        Route::get('orders/stats',         [SupplierOrderController::class, 'stats']);
        Route::get('orders/{order}',       [SupplierOrderController::class, 'show']);
        Route::post('orders/{order}/accept',    [SupplierOrderController::class, 'accept']);
        Route::post('orders/{order}/decline',   [SupplierOrderController::class, 'decline']);
        Route::post('orders/{order}/en-route',  [SupplierOrderController::class, 'enRoute']);
        Route::post('orders/{order}/delivered', [SupplierOrderController::class, 'delivered']);
    });
});
