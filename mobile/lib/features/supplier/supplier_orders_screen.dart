import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/api/auth_api.dart';
import '../../core/api/orders_api.dart';
import '../../core/api/supplier_orders_api.dart';
import '../../core/mock/mock_store.dart';
import '../common/order_chat_sheet.dart';

Future<void> _dialPhone(BuildContext context, String phone) async {
  final uri = Uri(scheme: 'tel', path: phone.replaceAll(' ', ''));
  if (!await launchUrl(uri)) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not open dialer for $phone')),
      );
    }
  }
}

const _brandGreen = Color(0xFF00A651);

/// Supplier-facing list of orders. Fetches from `/api/supplier/orders`
/// (not the local mock store) so an order a consumer placed against this
/// supplier actually shows up after they sign out and sign in again.
class SupplierOrdersScreen extends ConsumerStatefulWidget {
  const SupplierOrdersScreen({super.key});

  @override
  ConsumerState<SupplierOrdersScreen> createState() =>
      _SupplierOrdersScreenState();
}

class _SupplierOrdersScreenState extends ConsumerState<SupplierOrdersScreen> {
  final _api = SupplierOrdersApi();
  List<RemoteOrder> _orders = const [];
  bool _loading = true;
  String? _error;
  String? _filter;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final store = ref.read(mockStoreProvider);
    if (store.currentUser?.role != 'supplier') {
      setState(() {
        _loading = false;
        _error = 'This screen is only for supplier accounts.';
      });
      return;
    }
    final token = store.authToken;
    if (token == null) {
      setState(() {
        _loading = false;
        _error = 'Please sign in to see your orders.';
      });
      return;
    }
    try {
      final list = await _api.fetchOrders(token: token);
      if (!mounted) return;
      setState(() {
        _orders = list;
        _loading = false;
        _error = null;
      });
    } on AuthApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = e.message;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = 'Could not load orders: $e';
      });
    }
  }

  List<RemoteOrder> get _filtered {
    if (_filter == null) return _orders;
    if (_filter == 'in_progress') {
      return _orders
          .where((o) => o.status == 'accepted' || o.status == 'en_route')
          .toList();
    }
    if (_filter == 'cancelled_declined') {
      return _orders
          .where((o) =>
              o.status == 'cancelled' ||
              o.status == 'declined' ||
              o.status == 'expired')
          .toList();
    }
    return _orders.where((o) => o.status == _filter).toList();
  }

  int _countWhere(bool Function(RemoteOrder) pred) =>
      _orders.where(pred).length;

  Future<void> _doAction(Future<RemoteOrder> Function() call) async {
    try {
      await call();
      await _load();
    } on AuthApiException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message), backgroundColor: Colors.red),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Action failed: $e'), backgroundColor: Colors.red),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final all = _orders;
    final filtered = _filtered;
    return Scaffold(
      backgroundColor: const Color(0xFFF7F9FC),
      appBar: AppBar(
        title: const Text('Orders'),
        backgroundColor: _brandGreen,
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _loading ? null : _load,
          ),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(54),
          child: Container(
            color: Colors.white,
            height: 54,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
              children: [
                _FilterChip(
                  label: 'All (${all.length})',
                  selected: _filter == null,
                  onTap: () => setState(() => _filter = null),
                ),
                _FilterChip(
                  label:
                      'Pending (${_countWhere((o) => o.status == 'pending')})',
                  selected: _filter == 'pending',
                  onTap: () => setState(() => _filter = 'pending'),
                ),
                _FilterChip(
                  label:
                      'In progress (${_countWhere((o) => o.status == 'accepted' || o.status == 'en_route')})',
                  selected: _filter == 'in_progress',
                  onTap: () => setState(() => _filter = 'in_progress'),
                ),
                _FilterChip(
                  label:
                      'Delivered (${_countWhere((o) => o.status == 'delivered')})',
                  selected: _filter == 'delivered',
                  onTap: () => setState(() => _filter = 'delivered'),
                ),
                _FilterChip(
                  label:
                      'Completed (${_countWhere((o) => o.status == 'completed')})',
                  selected: _filter == 'completed',
                  onTap: () => setState(() => _filter = 'completed'),
                ),
                _FilterChip(
                  label:
                      'Cancelled (${_countWhere((o) => o.status == 'cancelled' || o.status == 'declined' || o.status == 'expired')})',
                  selected: _filter == 'cancelled_declined',
                  onTap: () => setState(() => _filter = 'cancelled_declined'),
                ),
              ],
            ),
          ),
        ),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? _ErrorBlock(message: _error!, onRetry: _load)
              : RefreshIndicator(
                  color: _brandGreen,
                  onRefresh: _load,
                  child: filtered.isEmpty
                      ? ListView(
                          physics: const AlwaysScrollableScrollPhysics(),
                          children: [
                            const SizedBox(height: 80),
                            Icon(Icons.inbox_outlined,
                                size: 72, color: Colors.grey.shade400),
                            const SizedBox(height: 8),
                            Center(
                              child: Text(
                                _filter == null
                                    ? 'No orders yet. Pull down to refresh.'
                                    : 'No orders in this view.',
                                style: TextStyle(color: Colors.grey.shade700),
                              ),
                            ),
                          ],
                        )
                      : ListView.separated(
                          physics: const AlwaysScrollableScrollPhysics(),
                          padding: const EdgeInsets.all(12),
                          itemCount: filtered.length,
                          separatorBuilder: (_, _) =>
                              const SizedBox(height: 10),
                          itemBuilder: (_, i) => _OrderCard(
                            order: filtered[i],
                            onAccept: () => _doAction(() => _api.accept(
                                  token: ref.read(mockStoreProvider).authToken!,
                                  orderId: filtered[i].id,
                                )),
                            onDecline: (reason) => _doAction(() => _api.decline(
                                  token: ref.read(mockStoreProvider).authToken!,
                                  orderId: filtered[i].id,
                                  reason: reason,
                                )),
                            onEnRoute: () => _doAction(() => _api.enRoute(
                                  token: ref.read(mockStoreProvider).authToken!,
                                  orderId: filtered[i].id,
                                )),
                            onDelivered: () => _doAction(() => _api.delivered(
                                  token: ref.read(mockStoreProvider).authToken!,
                                  orderId: filtered[i].id,
                                )),
                          ),
                        ),
                ),
    );
  }
}

class _OrderCard extends StatelessWidget {
  const _OrderCard({
    required this.order,
    required this.onAccept,
    required this.onDecline,
    required this.onEnRoute,
    required this.onDelivered,
  });

  final RemoteOrder order;
  final VoidCallback onAccept;
  final void Function(String? reason) onDecline;
  final VoidCallback onEnRoute;
  final VoidCallback onDelivered;

  Color get _statusColor => switch (order.status) {
        'pending' => Colors.orange,
        'accepted' => const Color(0xFF1976D2),
        'en_route' => Colors.deepPurple,
        'delivered' => _brandGreen,
        'completed' => _brandGreen,
        'declined' => Colors.red,
        'cancelled' => Colors.grey,
        'expired' => Colors.grey,
        _ => Colors.grey,
      };

  String get _statusLabel => switch (order.status) {
        'pending' => 'Pending',
        'accepted' => 'Accepted',
        'en_route' => 'On the way',
        'delivered' => 'Delivered',
        'completed' => 'Completed',
        'declined' => 'Declined',
        'cancelled' => 'Cancelled',
        'expired' => 'Expired',
        _ => order.status,
      };

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      elevation: 1,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                      horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: _statusColor.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    _statusLabel,
                    style: TextStyle(
                      color: _statusColor,
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                const Spacer(),
                Text(
                  order.reference,
                  style: TextStyle(
                      fontSize: 12, color: Colors.grey.shade700),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                const Icon(Icons.local_drink, size: 18, color: Colors.blue),
                const SizedBox(width: 6),
                Text(
                  '${order.capacityLabel ?? '${order.litres} L'}'
                  '${order.quantity > 1 ? ' × ${order.quantity}' : ''}',
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                const Spacer(),
                Text(
                  'KES ${order.priceKes.toStringAsFixed(0)}',
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    color: _brandGreen,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(Icons.place, size: 16, color: Colors.grey),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    order.deliveryAddress,
                    style: const TextStyle(fontSize: 13),
                  ),
                ),
              ],
            ),
            if (order.deliveryContactName != null ||
                order.deliveryContactPhone != null) ...[
              const SizedBox(height: 4),
              Row(
                children: [
                  const Icon(Icons.phone, size: 16, color: Colors.grey),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      [
                        order.deliveryContactName,
                        order.deliveryContactPhone,
                      ].whereType<String>().join(' · '),
                      style: const TextStyle(fontSize: 13),
                    ),
                  ),
                  if (order.deliveryContactPhone != null)
                    TextButton.icon(
                      style: TextButton.styleFrom(
                        foregroundColor: _brandGreen,
                        minimumSize: const Size(60, 32),
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                      ),
                      onPressed: () => _dialPhone(
                        context,
                        order.deliveryContactPhone!,
                      ),
                      icon: const Icon(Icons.call, size: 16),
                      label: const Text('Call'),
                    ),
                ],
              ),
            ],
            if ((order.notes ?? '').isNotEmpty) ...[
              const SizedBox(height: 4),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(Icons.chat_bubble_outline,
                      size: 16, color: Colors.grey),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(order.notes!,
                        style: const TextStyle(fontSize: 13)),
                  ),
                ],
              ),
            ],
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(child: _actions(context)),
                const SizedBox(width: 8),
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: const Color(0xFF1976D2),
                    side: const BorderSide(color: Color(0xFF1976D2)),
                    minimumSize: const Size(0, 40),
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                  ),
                  icon: const Icon(Icons.chat_bubble_outline, size: 18),
                  label: const Text('Chat'),
                  onPressed: () => openOrderChat(context, order.id),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _actions(BuildContext context) {
    switch (order.status) {
      case 'pending':
        return Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.red,
                  side: const BorderSide(color: Colors.red),
                  minimumSize: const Size.fromHeight(40),
                ),
                icon: const Icon(Icons.close, size: 18),
                label: const Text('Decline'),
                onPressed: () async {
                  final reason = await _promptReason(context);
                  if (reason != null) onDecline(reason.isEmpty ? null : reason);
                },
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: _brandGreen,
                  minimumSize: const Size.fromHeight(40),
                ),
                icon: const Icon(Icons.check, size: 18),
                label: const Text('Accept'),
                onPressed: onAccept,
              ),
            ),
          ],
        );
      case 'accepted':
        return FilledButton.icon(
          style: FilledButton.styleFrom(
            backgroundColor: Colors.deepPurple,
            minimumSize: const Size.fromHeight(40),
          ),
          icon: const Icon(Icons.local_shipping, size: 18),
          label: const Text('Start delivery'),
          onPressed: onEnRoute,
        );
      case 'en_route':
        return FilledButton.icon(
          style: FilledButton.styleFrom(
            backgroundColor: _brandGreen,
            minimumSize: const Size.fromHeight(40),
          ),
          icon: const Icon(Icons.task_alt, size: 18),
          label: const Text('Mark as delivered'),
          onPressed: onDelivered,
        );
      case 'delivered':
        return Text(
          'Waiting for the customer to confirm receipt.',
          style: TextStyle(color: Colors.grey.shade700, fontSize: 12),
        );
      default:
        return const SizedBox.shrink();
    }
  }

  Future<String?> _promptReason(BuildContext context) {
    final c = TextEditingController();
    return showDialog<String?>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Decline order?'),
        content: TextField(
          controller: c,
          decoration: const InputDecoration(
            labelText: 'Reason (optional)',
            border: OutlineInputBorder(),
          ),
          maxLines: 2,
          maxLength: 255,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.pop(ctx, c.text.trim()),
            child: const Text('Decline'),
          ),
        ],
      ),
    );
  }
}

class _FilterChip extends StatelessWidget {
  const _FilterChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: ChoiceChip(
        label: Text(label),
        selected: selected,
        selectedColor: _brandGreen.withValues(alpha: 0.15),
        labelStyle: TextStyle(
          color: selected ? _brandGreen : Colors.black87,
          fontWeight: selected ? FontWeight.bold : FontWeight.normal,
        ),
        onSelected: (_) => onTap(),
      ),
    );
  }
}

class _ErrorBlock extends StatelessWidget {
  const _ErrorBlock({required this.message, required this.onRetry});
  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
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
    );
  }
}
