import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/api/auth_api.dart';
import '../../core/api/supplier_orders_api.dart';
import '../../core/mock/mock_store.dart';

const _brandGreen = Color(0xFF00A651);

class SupplierHomeScreen extends ConsumerStatefulWidget {
  const SupplierHomeScreen({super.key});

  @override
  ConsumerState<SupplierHomeScreen> createState() => _SupplierHomeScreenState();
}

class _SupplierHomeScreenState extends ConsumerState<SupplierHomeScreen> {
  final _api = SupplierOrdersApi();
  SupplierOrderStats? _stats;
  bool _loadingStats = true;
  String? _statsError;

  @override
  void initState() {
    super.initState();
    _loadStats();
  }

  Future<void> _loadStats() async {
    final token = ref.read(mockStoreProvider).authToken;
    if (token == null) {
      setState(() {
        _loadingStats = false;
        _statsError = 'Not signed in.';
      });
      return;
    }
    try {
      final s = await _api.fetchStats(token: token);
      if (!mounted) return;
      setState(() {
        _stats = s;
        _loadingStats = false;
        _statsError = null;
      });
    } on AuthApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _loadingStats = false;
        _statsError = e.message;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loadingStats = false;
        _statsError = 'Could not load stats: $e';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final store = ref.watch(mockStoreProvider);
    final user = store.currentUser;
    if (user == null) {
      return const Scaffold(body: Center(child: Text('Not signed in')));
    }
    if (user.role != 'supplier') {
      return const Scaffold(
        body: Center(child: Text('This screen is only for supplier accounts.')),
      );
    }
    final supplier = store.supplierForUser(user.id);
    if (supplier == null) {
      return const Scaffold(body: Center(child: Text('No supplier profile')));
    }

    final pending = _stats?.pending ?? 0;
    final active = _stats?.active ?? 0;
    final completed = _stats?.completed ?? 0;
    final declined = _stats?.declined ?? 0;
    final revenue = _stats?.revenueKes ?? 0;
    final ratingAvg = _stats?.ratingAvg ?? 0;
    final ratingCount = _stats?.ratingCount ?? 0;

    return Scaffold(
      backgroundColor: const Color(0xFFF7F9FC),
      appBar: AppBar(
        title: Text(supplier.businessName ?? user.name),
        backgroundColor: _brandGreen,
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: 'Refresh',
            onPressed: _loadingStats ? null : _loadStats,
          ),
          IconButton(
            icon: const Icon(Icons.logout),
            onPressed: () {
              ref.read(mockStoreProvider).signOut();
              context.go('/');
            },
          ),
        ],
      ),
      body: RefreshIndicator(
        color: _brandGreen,
        onRefresh: _loadStats,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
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
                            color: _brandGreen.withValues(alpha: 0.1),
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(Icons.verified_user,
                              color: _brandGreen),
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
                                style:
                                    const TextStyle(fontWeight: FontWeight.bold),
                              ),
                              Text(
                                supplier.status == 'approved'
                                    ? 'You can receive orders when available.'
                                    : 'We’ll notify you once your account is approved.',
                                style: const TextStyle(
                                    fontSize: 12, color: Colors.grey),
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

            if (_statsError != null)
              _StatsError(message: _statsError!, onRetry: _loadStats),

            // --- order stats card ---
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
                        children: [
                          const Icon(Icons.analytics,
                              color: _brandGreen, size: 20),
                          const SizedBox(width: 8),
                          const Expanded(
                            child: Text(
                              'Orders overview',
                              style: TextStyle(fontWeight: FontWeight.bold),
                            ),
                          ),
                          if (_loadingStats)
                            const SizedBox(
                              width: 14,
                              height: 14,
                              child:
                                  CircularProgressIndicator(strokeWidth: 2),
                            )
                          else
                            const Icon(Icons.arrow_forward,
                                size: 18, color: Colors.grey),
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
                              value: active,
                              label: 'Active',
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: _StatusCell(
                              icon: Icons.task_alt,
                              color: _brandGreen,
                              value: completed,
                              label: 'Completed',
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: _StatusCell(
                              icon: Icons.cancel,
                              color: Colors.redAccent,
                              value: declined,
                              label: 'Declined',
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
                    value: ratingAvg.toStringAsFixed(1),
                    label: '$ratingCount reviews',
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _Metric(
                    icon: Icons.account_balance_wallet,
                    color: _brandGreen,
                    value: 'KES ${revenue.toStringAsFixed(0)}',
                    label: 'Earned',
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _Metric(
                    icon: Icons.place,
                    color: Colors.deepPurple,
                    value: '${supplier.branches.length}',
                    label: 'Branches',
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(54),
                backgroundColor: _brandGreen,
              ),
              icon: const Icon(Icons.list_alt),
              label: Text(pending > 0
                  ? 'View orders ($pending pending)'
                  : 'View orders'),
              onPressed: () async {
                await context.push('/supplier/orders');
                _loadStats();
              },
            ),
            const SizedBox(height: 10),
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                minimumSize: const Size.fromHeight(50),
                foregroundColor: _brandGreen,
                side: const BorderSide(color: _brandGreen),
              ),
              icon: const Icon(Icons.inventory_2),
              label: const Text('Manage products'),
              onPressed: () => context.push('/supplier/products'),
            ),
            const SizedBox(height: 10),
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                minimumSize: const Size.fromHeight(50),
                foregroundColor: _brandGreen,
                side: const BorderSide(color: _brandGreen),
              ),
              icon: const Icon(Icons.bar_chart),
              label: const Text('Earnings'),
              onPressed: () => context.push('/supplier/earnings'),
            ),
            const SizedBox(height: 10),
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                minimumSize: const Size.fromHeight(50),
              ),
              icon: const Icon(Icons.edit),
              label: const Text('Edit profile'),
              onPressed: () => context.push('/supplier/onboarding'),
            ),
          ],
        ),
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

class _StatsError extends StatelessWidget {
  const _StatsError({required this.message, required this.onRetry});
  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.red.shade50,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: Colors.red.shade200),
      ),
      child: Row(
        children: [
          const Icon(Icons.cloud_off, color: Colors.red),
          const SizedBox(width: 8),
          Expanded(child: Text(message, style: const TextStyle(fontSize: 12))),
          TextButton(onPressed: onRetry, child: const Text('Retry')),
        ],
      ),
    );
  }
}
