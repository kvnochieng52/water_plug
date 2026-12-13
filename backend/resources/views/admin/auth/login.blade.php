<!DOCTYPE html>
<html lang="en">
<head>
    <meta charset="utf-8">
    <meta name="viewport" content="width=device-width, initial-scale=1">
    <title>Admin sign in · WaterPlug</title>
    <script src="https://cdn.tailwindcss.com"></script>
</head>
<body class="min-h-screen flex items-center justify-center bg-gradient-to-br from-slate-900 via-blue-900 to-sky-700 p-4">
    <div class="w-full max-w-md">
        <div class="text-center mb-6">
            <div class="inline-flex h-14 w-14 rounded-2xl bg-white/20 text-white items-center justify-center text-2xl font-bold shadow-lg">W</div>
            <h1 class="mt-4 text-white text-2xl font-bold">WaterPlug admin</h1>
            <p class="text-white/70 text-sm">Sign in to manage the platform.</p>
        </div>

        <div class="bg-white rounded-2xl shadow-2xl p-7">
            @if ($errors->any())
                <div class="mb-4 rounded-lg bg-rose-50 border border-rose-200 text-rose-800 px-3 py-2 text-sm">
                    {{ $errors->first() }}
                </div>
            @endif
            <form method="POST" action="{{ route('admin.login.submit') }}" class="space-y-4">
                @csrf
                <div>
                    <label class="block text-sm font-medium text-slate-700 mb-1" for="email">Email</label>
                    <input id="email" name="email" type="email" required autofocus
                           value="{{ old('email', 'admin@waterplug.local') }}"
                           class="w-full rounded-lg border border-slate-300 px-3 py-2 focus:outline-none focus:ring-2 focus:ring-blue-500">
                </div>
                <div>
                    <label class="block text-sm font-medium text-slate-700 mb-1" for="password">Password</label>
                    <input id="password" name="password" type="password" required
                           class="w-full rounded-lg border border-slate-300 px-3 py-2 focus:outline-none focus:ring-2 focus:ring-blue-500">
                </div>
                <label class="flex items-center gap-2 text-sm text-slate-600">
                    <input type="checkbox" name="remember" class="rounded border-slate-300">
                    Keep me signed in
                </label>
                <button type="submit"
                        class="w-full py-2.5 rounded-lg bg-blue-600 hover:bg-blue-700 text-white font-semibold">
                    Sign in
                </button>
            </form>
            <p class="mt-5 text-center text-xs text-slate-500">
                Default seeded credentials: <code>admin@waterplug.local</code> / <code>password</code>
            </p>
        </div>
    </div>
</body>
</html>
