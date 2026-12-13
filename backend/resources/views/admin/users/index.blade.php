@extends('admin.layouts.app')

@section('title', 'Users')
@section('page_title', 'Users')
@section('page_subtitle', 'All registered accounts')

@section('content')
    <div class="bg-white rounded-xl shadow-sm border border-slate-200">
        <form method="GET" class="px-5 py-4 border-b border-slate-200 flex flex-wrap items-center gap-3">
            <input type="text" name="q" value="{{ $q }}" placeholder="Search name, phone, email"
                   class="flex-1 min-w-[220px] rounded-lg border border-slate-300 px-3 py-2 text-sm focus:outline-none focus:ring-2 focus:ring-blue-500">
            <select name="role"
                    class="rounded-lg border border-slate-300 px-3 py-2 text-sm focus:outline-none focus:ring-2 focus:ring-blue-500">
                <option value="">All roles</option>
                @foreach (['consumer', 'supplier', 'admin'] as $r)
                    <option value="{{ $r }}" @selected($role === $r)>{{ ucfirst($r) }}</option>
                @endforeach
            </select>
            <button class="px-4 py-2 bg-blue-600 text-white rounded-lg text-sm font-semibold hover:bg-blue-700">
                Filter
            </button>
            @if ($q || $role)
                <a href="{{ route('admin.users.index') }}" class="text-sm text-slate-500 hover:text-slate-800">Clear</a>
            @endif
        </form>

        <div class="overflow-x-auto">
            <table class="w-full text-sm">
                <thead class="bg-slate-50 text-slate-500 uppercase text-xs tracking-wider">
                    <tr>
                        <th class="px-5 py-3 text-left">#</th>
                        <th class="px-5 py-3 text-left">Name</th>
                        <th class="px-5 py-3 text-left">Phone</th>
                        <th class="px-5 py-3 text-left">Email</th>
                        <th class="px-5 py-3 text-left">Role</th>
                        <th class="px-5 py-3 text-left">Joined</th>
                    </tr>
                </thead>
                <tbody class="divide-y divide-slate-100">
                    @forelse ($users as $u)
                        <tr class="hover:bg-slate-50">
                            <td class="px-5 py-3 text-slate-500">{{ $u->id }}</td>
                            <td class="px-5 py-3 font-semibold">{{ $u->name }}</td>
                            <td class="px-5 py-3 font-mono text-xs">{{ $u->phone }}</td>
                            <td class="px-5 py-3 text-slate-600">{{ $u->email ?: '—' }}</td>
                            <td class="px-5 py-3">
                                @php
                                    $cls = match ($u->role) {
                                        'admin'    => 'bg-slate-800 text-white',
                                        'supplier' => 'bg-emerald-100 text-emerald-800',
                                        'consumer' => 'bg-blue-100 text-blue-800',
                                        default    => 'bg-slate-100 text-slate-700',
                                    };
                                @endphp
                                <span class="inline-flex px-2 py-0.5 rounded-full text-xs font-semibold {{ $cls }}">
                                    {{ ucfirst($u->role) }}
                                </span>
                            </td>
                            <td class="px-5 py-3 text-slate-500 text-xs">
                                {{ $u->created_at?->format('d M Y H:i') }}
                            </td>
                        </tr>
                    @empty
                        <tr>
                            <td colspan="6" class="px-5 py-10 text-center text-slate-500">No users match that filter.</td>
                        </tr>
                    @endforelse
                </tbody>
            </table>
        </div>

        <div class="px-5 py-4 border-t border-slate-200">
            {{ $users->links() }}
        </div>
    </div>
@endsection
