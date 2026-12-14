import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/api/auth_api.dart';
import '../../core/api/directory_api.dart';
import '../../core/api/orders_api.dart';
import '../../core/mock/mock_store.dart';
import 'widgets/consumer_bottom_nav.dart';

/// Backend-driven list of the signed-in consumer's orders.
class MyOrdersScreen extends ConsumerStatefulWidget {
  const MyOrdersScreen({super.key});

  @override
  ConsumerState<MyOrdersScreen> createState() => _MyOrdersScreenState();
}

const _activeStatuses = {'pending', 'accepted', 'en_route', 'delivered'};

class _MyOrdersScreenState extends ConsumerState<MyOrdersScreen> {
  final _api = OrdersApi();
  bool _loading = true;
  String? _error;
  List<RemoteOrder> _items = const [];
  String _tab = 'all'; // all | active | completed | cancelled

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final token = ref.read(mockStoreProvider).authToken;
    if (token == null) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = 'Sign in to see your orders.';
      });
      return;
    }
    try {
      final list = await _api.fetchMyOrders(token: token);
      if (!mounted) return;
      setState(() {
        _items = list;
        _loading = false;
        _error = null;
      });
    } on AuthApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = e.message;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = 'Could not reach the server. Pull to retry.';
      });
    }
  }

  List<RemoteOrder> get _filtered {
    switch (_tab) {
      case 'active':
        return _items.where((o) => _activeStatuses.contains(o.status)).toList();
      case 'completed':
        return _items.where((o) => o.status == 'completed').toList();
      case 'cancelled':
        return _items
            .where((o) =>
                o.status == 'cancelled' ||
                o.status == 'declined' ||
                o.status == 'expired')
            .toList();
      default:
        return _items;
    }
  }

  @override
  Widget build(BuildContext context) {
    final filtered = _filtered;
    return Scaffold(
      backgroundColor: const Color(0xFFF7F9FC),
      bottomNavigationBar: const ConsumerBottomNav(current: ConsumerTab.orders),
      appBar: AppBar(
        title: const Text('My water orders'),
        backgroundColor: const Color(0xFF1976D2),
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _loading ? null : _load,
          ),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(50),
          child: SizedBox(
            height: 50,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 8),
              children: [
                _tabChip('all', 'All (${_items.length})'),
                _tabChip(
                    'active',
                    'Active (${_items.where((o) => _activeStatuses.contains(o.status)).length})'),
                _tabChip('completed',
                    'Completed (${_items.where((o) => o.status == 'completed').length})'),
                _tabChip(
                    'cancelled',
                    'Cancelled (${_items.where((o) => o.status == 'cancelled' || o.status == 'declined' || o.status == 'expired').length})'),
              ],
            ),
          ),
        ),
      ),
      body: RefreshIndicator(
        onRefresh: _load,
        child: _loading
            ? const Center(child: CircularProgressIndicator())
            : _error != null
                ? _ErrorBlock(message: _error!, onRetry: _load)
                : filtered.isEmpty
                    ? const _EmptyBlock()
                    : ListView.separated(
                        padding: const EdgeInsets.all(12),
                        itemCount: filtered.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 8),
                        itemBuilder: (_, i) => _OrderTile(order: filtered[i]),
                      ),
      ),
    );
  }

  Widget _tabChip(String key, String label) {
    final selected = _tab == key;
    final bg = selected ? Colors.white : Colors.white.withValues(alpha: 0.18);
    final fg = selected ? const Color(0xFF1976D2) : Colors.white;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 9),
      child: Material(
        color: bg,
        borderRadius: BorderRadius.circular(20),
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: () => setState(() => _tab = key),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
            child: Text(
              label,
              style: TextStyle(
                color: fg,
                fontWeight: FontWeight.w600,
                fontSize: 13,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ----------------------------- order tile -----------------------------

class _OrderTile extends StatelessWidget {
  const _OrderTile({required this.order});
  final RemoteOrder order;

  @override
  Widget build(BuildContext context) {
    final meta = _statusMeta(order.status);
    return Material(
      color: Colors.white,
      elevation: 1,
      borderRadius: BorderRadius.circular(14),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => context.push('/order/${order.id}'),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: meta.color.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(10),
                ),
                alignment: Alignment.center,
                child: Icon(meta.icon, color: meta.color),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            order.capacityLabel ??
                                '${formatLitres(order.litres)} delivery',
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 14,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 2),
                          decoration: BoxDecoration(
                            color: meta.color.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text(
                            meta.label,
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                              color: meta.color,
                              letterSpacing: 0.4,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      order.supplierName,
                      style:
                          TextStyle(fontSize: 12, color: Colors.grey.shade700),
                    ),
                    const SizedBox(height: 2),
                    Row(
                      children: [
                        const Icon(Icons.place, size: 12, color: Colors.grey),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(
                            order.deliveryAddress,
                            style: const TextStyle(fontSize: 11),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        Text(
                          order.reference,
                          style:
                              const TextStyle(fontSize: 11, color: Colors.grey),
                        ),
                        if (order.createdAt != null) ...[
                          const SizedBox(width: 6),
                          const Text('·',
                              style: TextStyle(color: Colors.grey)),
                          const SizedBox(width: 6),
                          Text(
                            _fmt(order.createdAt!),
                            style: const TextStyle(
                                fontSize: 11, color: Colors.grey),
                          ),
                        ],
                      ],
                    ),
                    if (_terminalStatuses.contains(order.status)) ...[
                      const SizedBox(height: 8),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            foregroundColor: const Color(0xFF00A651),
                            side: const BorderSide(color: Color(0xFF00A651)),
                            padding: const EdgeInsets.symmetric(
                                horizontal: 10, vertical: 2),
                            minimumSize: const Size(0, 34),
                          ),
                          icon: const Icon(Icons.replay, size: 16),
                          label: const Text('Reorder'),
                          onPressed: () {
                            final route = reorderRouteFor(order);
                            if (route != null) {
                              context.push(route);
                            } else {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text(
                                      'This order is missing details needed to reorder.'),
                                ),
                              );
                            }
                          },
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  static const _terminalStatuses = {
    'completed',
    'delivered',
    'declined',
    'cancelled',
    'expired',
  };

  static String _fmt(DateTime d) {
    final local = d.toLocal();
    final hh = local.hour.toString().padLeft(2, '0');
    final mm = local.minute.toString().padLeft(2, '0');
    return '${local.day.toString().padLeft(2, '0')}/${local.month.toString().padLeft(2, '0')} $hh:$mm';
  }
}

class _StatusMeta {
  const _StatusMeta(
      {required this.label, required this.icon, required this.color});
  final String label;
  final IconData icon;
  final Color color;
}

_StatusMeta _statusMeta(String s) {
  switch (s) {
    case 'pending':
      return const _StatusMeta(
          label: 'PENDING', icon: Icons.hourglass_top, color: Colors.orange);
    case 'accepted':
      return const _StatusMeta(
          label: 'ACCEPTED',
          icon: Icons.check_circle_outline,
          color: Color(0xFF1976D2));
    case 'en_route':
      return const _StatusMeta(
          label: 'ON THE WAY',
          icon: Icons.local_shipping,
          color: Color(0xFF283593));
    case 'delivered':
      return const _StatusMeta(
          label: 'DELIVERED',
          icon: Icons.task_alt,
          color: Color(0xFF00A651));
    case 'completed':
      return const _StatusMeta(
          label: 'COMPLETED',
          icon: Icons.verified,
          color: Color(0xFF004D40));
    case 'declined':
      return const _StatusMeta(
          label: 'DECLINED', icon: Icons.block, color: Colors.red);
    case 'cancelled':
      return const _StatusMeta(
          label: 'CANCELLED', icon: Icons.cancel, color: Colors.grey);
    case 'expired':
      return const _StatusMeta(
          label: 'EXPIRED', icon: Icons.schedule, color: Colors.grey);
    default:
      return const _StatusMeta(
          label: '—', icon: Icons.info_outline, color: Colors.grey);
  }
}

// ----------------------------- empty / error -----------------------------

class _EmptyBlock extends StatelessWidget {
  const _EmptyBlock();

  @override
  Widget build(BuildContext context) {
    return ListView(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(32, 80, 32, 32),
          child: Column(
            children: [
              Icon(Icons.water_drop, size: 72, color: Colors.grey.shade300),
              const SizedBox(height: 8),
              const Text(
                'No orders in this view',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 4),
              Text(
                'Head back to the home screen and tap “Find suppliers” to place your first order.',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.grey.shade600),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _ErrorBlock extends StatelessWidget {
  const _ErrorBlock({required this.message, required this.onRetry});
  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return ListView(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 60, 24, 24),
          child: Column(
            children: [
              const Icon(Icons.cloud_off, size: 48, color: Colors.red),
              const SizedBox(height: 8),
              Text(message, textAlign: TextAlign.center),
              const SizedBox(height: 12),
              FilledButton.icon(
                onPressed: onRetry,
                icon: const Icon(Icons.refresh),
                label: const Text('Retry'),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
