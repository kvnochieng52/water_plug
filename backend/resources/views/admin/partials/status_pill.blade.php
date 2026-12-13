@php
    $map = [
        'pending'   => ['Pending', 'bg-amber-100 text-amber-800'],
        'accepted'  => ['Accepted', 'bg-sky-100 text-sky-800'],
        'en_route'  => ['On the way', 'bg-indigo-100 text-indigo-800'],
        'delivered' => ['Delivered', 'bg-emerald-100 text-emerald-800'],
        'completed' => ['Completed', 'bg-teal-100 text-teal-900'],
        'cancelled' => ['Cancelled', 'bg-slate-200 text-slate-700'],
        'declined'  => ['Declined', 'bg-rose-100 text-rose-800'],
        'expired'   => ['Expired', 'bg-slate-200 text-slate-700'],
        // supplier statuses
        'pending_approval' => ['Pending approval', 'bg-amber-100 text-amber-800'],
        'approved'  => ['Approved', 'bg-emerald-100 text-emerald-800'],
        'rejected'  => ['Rejected', 'bg-rose-100 text-rose-800'],
        'suspended' => ['Suspended', 'bg-slate-300 text-slate-800'],
    ];
    [$label, $cls] = $map[$status] ?? [ucfirst($status), 'bg-slate-100 text-slate-700'];
@endphp
<span class="inline-flex items-center px-2 py-0.5 rounded-full text-xs font-semibold {{ $cls }}">
    {{ $label }}
</span>
