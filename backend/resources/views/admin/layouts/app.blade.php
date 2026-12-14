<!DOCTYPE html>
<html lang="en">
<head>
    <meta charset="utf-8">
    <meta name="viewport" content="width=device-width, initial-scale=1">
    <title>@yield('title', 'Admin') · WaterPlug</title>
    <script src="https://cdn.tailwindcss.com"></script>
    <style>
        [x-cloak] { display: none !important; }
        body { font-family: ui-sans-serif, system-ui, -apple-system, "Segoe UI", Roboto, sans-serif; }
    </style>
</head>
<body class="bg-slate-100 text-slate-800">
<div class="min-h-screen flex">
    <!-- Sidebar -->
    <aside class="w-60 bg-slate-900 text-slate-200 flex flex-col">
        <div class="px-5 py-5 border-b border-slate-800 flex items-center gap-2">
            <div class="h-9 w-9 rounded-xl bg-blue-600 flex items-center justify-center text-white font-bold">W</div>
            <div>
                <div class="font-bold text-white leading-tight">WaterPlug</div>
                <div class="text-xs text-slate-400">Admin console</div>
            </div>
        </div>
        <nav class="flex-1 px-3 py-4 space-y-1 text-sm">
            @php($active = fn($name) => request()->routeIs($name) ? 'bg-slate-800 text-white' : 'text-slate-300 hover:bg-slate-800 hover:text-white')
            <a href="{{ route('admin.dashboard') }}" class="block px-3 py-2 rounded-lg {{ $active('admin.dashboard') }}">
                <span class="inline-block w-5 mr-1">📊</span> Dashboard
            </a>
            <a href="{{ route('admin.users.index') }}" class="block px-3 py-2 rounded-lg {{ $active('admin.users.*') }}">
                <span class="inline-block w-5 mr-1">👥</span> Users
            </a>
            <a href="{{ route('admin.suppliers.index') }}" class="block px-3 py-2 rounded-lg {{ $active('admin.suppliers.*') }}">
                <span class="inline-block w-5 mr-1">🚚</span> Suppliers
            </a>
            <a href="{{ route('admin.consumers.index') }}" class="block px-3 py-2 rounded-lg {{ $active('admin.consumers.*') }}">
                <span class="inline-block w-5 mr-1">💧</span> Consumers
            </a>
            <a href="{{ route('admin.orders.index') }}" class="block px-3 py-2 rounded-lg {{ $active('admin.orders.*') }}">
                <span class="inline-block w-5 mr-1">🧾</span> Orders
            </a>
            <a href="{{ route('admin.disputes.index') }}" class="block px-3 py-2 rounded-lg {{ $active('admin.disputes.*') }}">
                <span class="inline-block w-5 mr-1">⚖️</span> Disputes
            </a>
        </nav>
        <div class="p-4 border-t border-slate-800">
            <form method="POST" action="{{ route('admin.logout') }}">
                @csrf
                <button class="w-full text-left px-3 py-2 rounded-lg hover:bg-slate-800 text-sm text-slate-300 hover:text-white">
                    <span class="inline-block w-5 mr-1">↩️</span> Sign out
                </button>
            </form>
        </div>
    </aside>

    <!-- Main -->
    <div class="flex-1 flex flex-col min-w-0">
        <header class="bg-white border-b border-slate-200 px-6 py-4 flex items-center justify-between">
            <div>
                <h1 class="text-xl font-semibold text-slate-800">@yield('page_title', 'Admin')</h1>
                @hasSection('page_subtitle')
                    <p class="text-sm text-slate-500">@yield('page_subtitle')</p>
                @endif
            </div>
            <div class="flex items-center gap-3">
                <div class="text-right">
                    <div class="text-sm font-semibold">{{ auth()->user()?->name ?? '—' }}</div>
                    <div class="text-xs text-slate-500">{{ auth()->user()?->email ?? '' }}</div>
                </div>
                <div class="h-10 w-10 rounded-full bg-blue-600 text-white flex items-center justify-center font-bold">
                    {{ strtoupper(substr(auth()->user()?->name ?? '?', 0, 1)) }}
                </div>
            </div>
        </header>

        <main class="flex-1 p-6 overflow-y-auto">
            @if (session('status'))
                <div class="mb-4 rounded-lg bg-emerald-50 border border-emerald-200 text-emerald-800 px-4 py-3 text-sm">
                    {{ session('status') }}
                </div>
            @endif
            @if ($errors->any())
                <div class="mb-4 rounded-lg bg-rose-50 border border-rose-200 text-rose-800 px-4 py-3 text-sm">
                    <ul class="list-disc list-inside">
                        @foreach ($errors->all() as $e)
                            <li>{{ $e }}</li>
                        @endforeach
                    </ul>
                </div>
            @endif

            @yield('content')
        </main>
    </div>
</div>
</body>
</html>
