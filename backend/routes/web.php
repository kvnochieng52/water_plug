<?php

use App\Http\Controllers\Admin\AuthController as AdminAuthController;
use App\Http\Controllers\Admin\ConsumerController as AdminConsumerController;
use App\Http\Controllers\Admin\DashboardController as AdminDashboardController;
use App\Http\Controllers\Admin\DisputeController as AdminDisputeController;
use App\Http\Controllers\Admin\OrderController as AdminOrderController;
use App\Http\Controllers\Admin\SupplierController as AdminSupplierController;
use App\Http\Controllers\Admin\UserController as AdminUserController;
use Illuminate\Support\Facades\Route;

Route::get('/', function () {
    return redirect()->route('admin.login');
});

Route::prefix('admin')->group(function () {
    // Public admin auth
    Route::get('login',  [AdminAuthController::class, 'showLogin'])->name('admin.login');
    Route::post('login', [AdminAuthController::class, 'login'])->name('admin.login.submit');
    Route::post('logout', [AdminAuthController::class, 'logout'])->name('admin.logout');

    // Authenticated admin area
    Route::middleware(['auth', 'admin'])->group(function () {
        Route::get('/', [AdminDashboardController::class, 'index'])->name('admin.dashboard');
        Route::get('dashboard', [AdminDashboardController::class, 'index']);

        Route::get('users', [AdminUserController::class, 'index'])->name('admin.users.index');

        Route::get('suppliers', [AdminSupplierController::class, 'index'])->name('admin.suppliers.index');
        Route::get('suppliers/{supplier}', [AdminSupplierController::class, 'show'])->name('admin.suppliers.show');
        Route::post('suppliers/{supplier}/approve',    [AdminSupplierController::class, 'approve'])->name('admin.suppliers.approve');
        Route::post('suppliers/{supplier}/reject',     [AdminSupplierController::class, 'reject'])->name('admin.suppliers.reject');
        Route::post('suppliers/{supplier}/suspend',    [AdminSupplierController::class, 'suspend'])->name('admin.suppliers.suspend');
        Route::post('suppliers/{supplier}/reactivate', [AdminSupplierController::class, 'reactivate'])->name('admin.suppliers.reactivate');
        Route::post('suppliers/{supplier}/verify',     [AdminSupplierController::class, 'verify'])->name('admin.suppliers.verify');
        Route::post('suppliers/{supplier}/revoke-verification', [AdminSupplierController::class, 'revokeVerification'])->name('admin.suppliers.revoke-verification');

        Route::get('consumers', [AdminConsumerController::class, 'index'])->name('admin.consumers.index');

        Route::get('orders', [AdminOrderController::class, 'index'])->name('admin.orders.index');
        Route::get('orders/{order}', [AdminOrderController::class, 'show'])->name('admin.orders.show');
        Route::patch('orders/{order}/status', [AdminOrderController::class, 'updateStatus'])->name('admin.orders.updateStatus');

        Route::get('disputes', [AdminDisputeController::class, 'index'])->name('admin.disputes.index');
        Route::post('disputes/{dispute}/resolve', [AdminDisputeController::class, 'resolve'])->name('admin.disputes.resolve');
    });
});
