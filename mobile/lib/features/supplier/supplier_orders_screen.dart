import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/mock/models.dart';
import '../../core/mock/mock_store.dart';

class SupplierOrdersScreen extends ConsumerStatefulWidget {
  const SupplierOrdersScreen({super.key});

  @override
  ConsumerState<SupplierOrdersScreen> createState() =>
      _SupplierOrdersScreenState();
}

class _SupplierOrdersScreenState extends ConsumerState<SupplierOrdersScreen> {
  OrderStatus? _filter;

  @override
  Widget build(BuildContext context) {
    final store = ref.watch(mockStoreProvider);
    final supplier = store.supplierForUser(store.currentUser!.id);
    final all = supplier == null
        ? <MockOrder>[]
        : store
            .ordersForSupplier(supplier.id)
            .where((o) => o.status != OrderStatus.paid)
            .toList();
    final orders = _filter == null
        ? all
        : all.where((o) => o.status == _filter).toList();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Orders'),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(50),
          child: SizedBox(
            height: 50,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 8),
              children: [
                _FilterChip(
                  label: 'All (${all.length})',
                  selected: _filter == null,
                  onTap: () => setState(() => _filter = null),
                ),
                _FilterChip(
                  label:
                      'Pending (${all.where((o) => o.status == OrderStatus.pending).length})',
                  selected: _filter == OrderStatus.pending,
                  onTap: () => setState(() => _filter = OrderStatus.pending),
                ),
                _FilterChip(
                  label:
                      'In progress (${all.where((o) => o.status == OrderStatus.accepted || o.status == OrderStatus.enRoute).length})',
                  selected: _filter == OrderStatus.accepted,
                  onTap: () => setState(() => _filter = OrderStatus.accepted),
                ),
                _FilterChip(
                  label:
                      'Delivered (${all.where((o) => o.status == OrderStatus.delivered).length})',
                  selected: _filter == OrderStatus.delivered,
                  onTap: () => setState(() => _filter = OrderStatus.delivered),
                ),
                _FilterChip(
                  label:
                      'Cancelled (${all.where((o) => o.status == OrderStatus.cancelled || o.status == OrderStatus.declined).length})',
                  selected: _filter == OrderStatus.cancelled,
                  onTap: () => setState(() => _filter = OrderStatus.cancelled),
                ),
              ],
            ),
          ),
        ),
      ),
      body: orders.isEmpty
          ? const Center(child: Text('No orders in this view'))
          : ListView.separated(
              itemCount: orders.length,
              separatorBuilder: (_, _) => const Divider(height: 1),
              itemBuilder: (_, i) {
                final o = orders[i];
                final cap = store.capacityById(o.capacityId);
                return ListTile(
                  leading: Container(
                    width: 10,
                    height: double.infinity,
                    color: _colorFor(o.status),
                  ),
                  title: Row(
                    children: [
                      Expanded(
                        child: Text('${o.reference} • ${_label(o.status)}'),
                      ),
                      if (o.deliveredAt != null)
                        const Icon(Icons.check_circle,
                            size: 16, color: Color(0xFF00A651)),
                    ],
                  ),
                  subtitle: Text(
                    '${cap.label} • ${o.deliveryAddress}\nKES ${o.priceKes.toStringAsFixed(0)}',
                  ),
                  isThreeLine: true,
                  trailing: _actionFor(ref, o),
                );
              },
            ),
    );
  }

  Color _colorFor(OrderStatus s) => switch (s) {
        OrderStatus.pending => Colors.orange,
        OrderStatus.accepted => const Color(0xFF00A651),
        OrderStatus.enRoute => Colors.orange,
        OrderStatus.delivered => Colors.blue,
        OrderStatus.declined => Colors.red,
        OrderStatus.cancelled => Colors.grey,
        _ => Colors.grey,
      };

  String _label(OrderStatus s) =>
      s == OrderStatus.accepted ? 'Confirmed' : s.label;

  Widget? _actionFor(WidgetRef ref, MockOrder o) {
    final store = ref.read(mockStoreProvider);
    return switch (o.status) {
      OrderStatus.pending => Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton(
              icon: const Icon(Icons.close, color: Colors.red),
              tooltip: 'Decline',
              onPressed: () => store.declineOrder(o.id),
            ),
            FilledButton.icon(
              icon: const Icon(Icons.check, size: 16),
              label: const Text('Accept'),
              onPressed: () => store.acceptOrder(o.id),
            ),
          ],
        ),
      OrderStatus.accepted => FilledButton.icon(
          icon: const Icon(Icons.local_shipping, size: 16),
          label: const Text('Start'),
          onPressed: () => store.markEnRoute(o.id),
        ),
      OrderStatus.enRoute => FilledButton.icon(
          icon: const Icon(Icons.check, size: 16),
          label: const Text('Delivered'),
          onPressed: () => store.markDelivered(o.id),
        ),
      _ => null,
    };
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
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
      child: ChoiceChip(
        label: Text(label),
        selected: selected,
        onSelected: (_) => onTap(),
      ),
    );
  }
}
