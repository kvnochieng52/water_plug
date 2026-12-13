<?php

namespace App\Http\Middleware;

use Closure;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Auth;
use Symfony\Component\HttpFoundation\Response;

/**
 * Gate admin routes to users with `role = admin`. Anyone else gets bounced
 * to /admin/login (web-session auth; this is not the mobile Sanctum flow).
 */
class EnsureAdmin
{
    public function handle(Request $request, Closure $next): Response
    {
        $user = Auth::user();
        if (!$user) {
            return redirect()->route('admin.login');
        }
        if (($user->role ?? null) !== 'admin') {
            Auth::logout();
            return redirect()
                ->route('admin.login')
                ->withErrors(['email' => 'Admin access only.']);
        }
        return $next($request);
    }
}
