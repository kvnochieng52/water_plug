import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/mock/models.dart';
import '../../core/mock/mock_store.dart';

class SupplierHomeScreen extends ConsumerWidget {
  const SupplierHomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final store = ref.watch(mockStoreProvider);
    final user = store.currentUser;
    if (user == null) {
      return const Scaffold(body: Center(child: Text('Not signed in')));
    }
    final supplier = store.supplierForUser(user.id);
    if (supplier == null) {
      return const Scaffold(body: Center(child: Text('No supplier profile')));
    }

    final pending = store.supplierOrdersCount(supplier.id, {OrderStatus.pending});
    final inProgress = store.supplierOrdersCount(
      supplier.id,
      {OrderStatus.accepted, OrderStatus.enRoute},
    );
    final delivered =
        store.supplierOrdersCount(supplier.id, {OrderStatus.delivered});
    final cancelled = store.supplierOrdersCount(
      supplier.id,
      {OrderStatus.cancelled, OrderStatus.declined},
    );

    // Revenue earned from completed deliveries — excludes the legacy "paid"
    // status since the new flow terminates at "delivered".
    final revenue = store
        .ordersForSupplier(supplier.id)
        .where((o) => o.status == OrderStatus.delivered)
        .fold<double>(0, (s, o) => s + o.priceKes);

    const brandGreen = Color(0xFF00A651);

    return Scaffold(
      backgroundColor: const Color(0xFFF7F9FC),
      appBar: AppBar(
        title: Text(supplier.businessName ?? user.name),
        actions: [
          IconButton(
            icon: const Icon(Icons.logout),
            onPressed: () {
              ref.read(mockStoreProvider).signOut();
              context.go('/');
            },
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // --- availability / status card ---
          Material(
            color: Colors.white,
            elevation: 1,
            borderRadius: BorderRadius.circular(14),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: brandGreen.withValues(alpha: 0.1),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(Icons.verified_user, color: brandGreen),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              supplier.status == 'approved'
                                  ? 'Account approved'
                                  : 'Approval pending',
                              style: const TextStyle(fontWeight: FontWeight.bold),
                            ),
                            Text(
                              supplier.status == 'approved'
                                  ? 'You can receive orders when available.'
                                  : 'We’ll notify you once your account is approved.',
                              style: const TextStyle(fontSize: 12, color: Colors.grey),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Available for orders'),
                    subtitle: Text(
                      supplier.available
                          ? 'You are visible to consumers'
                          : 'You are hidden — toggle on to go live',
                      style: const TextStyle(fontSize: 12),
                    ),
                    value: supplier.available,
                    onChanged: (v) =>
                        ref.read(mockStoreProvider).setAvailability(v),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),

          // --- order stats card (Pending / In progress / Delivered / Cancelled) ---
          Material(
            color: Colors.white,
            elevation: 1,
            borderRadius: BorderRadius.circular(14),
            child: InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: () => context.push('/supplier/orders'),
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: const [
                        Icon(Icons.analytics, color: brandGreen, size: 20),
                        SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Orders overview',
                            style: TextStyle(fontWeight: FontWeight.bold),
                          ),
                        ),
                        Icon(Icons.arrow_forward, size: 18, color: Colors.grey),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: _StatusCell(
                            icon: Icons.hourglass_top,
                            color: Colors.orange,
                            value: pending,
                            label: 'Pending',
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _StatusCell(
                            icon: Icons.local_shipping,
                            color: Colors.blue,
                            value: inProgress,
                            label: 'In progress',
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _StatusCell(
                            icon: Icons.task_alt,
                            color: brandGreen,
                            value: delivered,
                            label: 'Delivered',
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _StatusCell(
                            icon: Icons.cancel,
                            color: Colors.redAccent,
                            value: cancelled,
                            label: 'Cancelled',
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),

          // --- rating / revenue / areas ---
          Row(
            children: [
              Expanded(
                child: _Metric(
                  icon: Icons.star,
                  color: Colors.amber,
                  value: supplier.ratingAvg.toStringAsFixed(1),
                  label: '${supplier.ratingCount} reviews',
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _Metric(
                  icon: Icons.account_balance_wallet,
                  color: brandGreen,
                  value: 'KES ${revenue.toStringAsFixed(0)}',
                  label: 'Delivered revenue',
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _Metric(
                  icon: Icons.place,
                  color: Colors.deepPurple,
                  value: '${supplier.areaIds.length}',
                  label: 'Areas served',
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          FilledButton.icon(
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(54),
              backgroundColor: brandGreen,
            ),
            icon: const Icon(Icons.list_alt),
            label: Text(pending > 0
                ? 'View orders ($pending pending)'
                : 'View orders'),
            onPressed: () => context.push('/supplier/orders'),
          ),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              minimumSize: const Size.fromHeight(50),
              foregroundColor: brandGreen,
              side: const BorderSide(color: brandGreen),
            ),
            icon: const Icon(Icons.inventory_2),
            label: const Text('Manage products'),
            onPressed: () => context.push('/supplier/products'),
          ),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              minimumSize: const Size.fromHeight(50),
            ),
            icon: const Icon(Icons.edit),
            label: const Text('Edit profile & areas'),
            onPressed: () => context.push('/supplier/onboarding'),
          ),
        ],
      ),
    );
  }
}

class _StatusCell extends StatelessWidget {
  const _StatusCell({
    required this.icon,
    required this.color,
    required this.value,
    required this.label,
  });
  final IconData icon;
  final Color color;
  final int value;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        children: [
          Icon(icon, color: color, size: 18),
          const SizedBox(height: 2),
          Text('$value',
              style: TextStyle(
                  fontWeight: FontWeight.bold, color: color, fontSize: 16)),
          Text(label,
              style: TextStyle(fontSize: 10, color: Colors.grey.shade700)),
        ],
      ),
    );
  }
}

class _Metric extends StatelessWidget {
  const _Metric({
    required this.icon,
    required this.color,
    required this.value,
    required this.label,
  });
  final IconData icon;
  final Color color;
  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        children: [
          Icon(icon, color: color, size: 22),
          const SizedBox(height: 4),
          Text(value,
              textAlign: TextAlign.center,
              style:
                  const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
          Text(label,
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.grey.shade700, fontSize: 11)),
        ],
      ),
    );
  }
}
