import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/mock/models.dart';
import '../../core/mock/mock_store.dart';

class OrderDetailScreen extends ConsumerWidget {
  const OrderDetailScreen({super.key, required this.orderId});
  final int orderId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final store = ref.watch(mockStoreProvider);
    final order = store
        .ordersForCurrentConsumer()
        .where((o) => o.id == orderId)
        .cast<MockOrder?>()
        .firstWhere((_) => true, orElse: () => null);

    if (order == null) {
      return const Scaffold(body: Center(child: Text('Order not found')));
    }

    final cap = store.capacityById(order.capacityId);
    final area = store.areaById(order.areaId);
    final supplier = order.supplierId == null ? null : store.supplierById(order.supplierId!);
    final supplierUser = supplier == null ? null : store.userById(supplier.userId);
    final isPaid = order.paidAt != null;
    final canReview = isPaid &&
        order.reviewStars == null &&
        (order.status == OrderStatus.delivered || order.status == OrderStatus.paid);

    return Scaffold(
      appBar: AppBar(title: Text('Order ${order.reference}')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (isPaid) const _PaymentConfirmedBanner(),
          const SizedBox(height: 12),
          _StatusCard(status: order.status),
          const SizedBox(height: 16),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _row('Supplier', supplier?.businessName ?? supplierUser?.name ?? '—'),
                  if (supplierUser != null) _row('Phone', supplierUser.phone),
                  _row('Area', area.name),
                  _row('Capacity', cap.label),
                  _row('Delivery to', order.deliveryAddress),
                  const Divider(),
                  _row('Price', 'KES ${order.priceKes.toStringAsFixed(0)}'),
                  _row('Platform fee',
                      'KES ${order.commissionKes.toStringAsFixed(0)}'),
                  if (isPaid) ...[
                    const Divider(),
                    _row(
                      'Paid',
                      'KES ${order.priceKes.toStringAsFixed(0)} via M-Pesa',
                    ),
                    if (order.notes != null) _row('Reference', order.notes!),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          if (canReview) _ReviewForm(orderId: order.id),
          if (order.reviewStars != null) ...[
            const SizedBox(height: 8),
            Card(
              color: Colors.green.shade50,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: List.generate(
                        5,
                        (i) => Icon(
                          i < order.reviewStars! ? Icons.star : Icons.star_border,
                          color: Colors.amber,
                        ),
                      ),
                    ),
                    if (order.reviewComment?.isNotEmpty == true) ...[
                      const SizedBox(height: 8),
                      Text(order.reviewComment!),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _row(String k, String v) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          children: [
            SizedBox(width: 120, child: Text(k, style: const TextStyle(color: Colors.grey))),
            Expanded(child: Text(v)),
          ],
        ),
      );
}

class _PaymentConfirmedBanner extends StatelessWidget {
  const _PaymentConfirmedBanner();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFF00A651).withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFF00A651)),
      ),
      child: Row(
        children: [
          Container(
            width: 36, height: 36,
            alignment: Alignment.center,
            decoration: const BoxDecoration(
              color: Color(0xFF00A651),
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.check, color: Colors.white, size: 20),
          ),
          const SizedBox(width: 12),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Payment confirmed',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                Text(
                  'Supplier has been notified. Delivery is on the way.',
                  style: TextStyle(fontSize: 12),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _StatusCard extends StatelessWidget {
  const _StatusCard({required this.status});
  final OrderStatus status;

  @override
  Widget build(BuildContext context) {
    // Pre-paid flow — no pending step, delivery is the journey.
    final steps = const [
      (OrderStatus.accepted, 'Confirmed'),
      (OrderStatus.enRoute, 'On the way'),
      (OrderStatus.delivered, 'Delivered'),
    ];
    final currentIndex = steps.indexWhere((s) => s.$1 == status);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            Text(
              status == OrderStatus.accepted ? 'Confirmed' : status.label,
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 12),
            Row(
              children: List.generate(steps.length, (i) {
                final done = currentIndex >= i && currentIndex >= 0;
                return Expanded(
                  child: Container(
                    margin: const EdgeInsets.symmetric(horizontal: 2),
                    height: 6,
                    color: done ? Colors.blue : Colors.grey.shade300,
                  ),
                );
              }),
            ),
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: steps
                  .map((s) => Text(s.$2,
                      style: const TextStyle(fontSize: 11, color: Colors.grey)))
                  .toList(),
            ),
          ],
        ),
      ),
    );
  }
}

class _ReviewForm extends ConsumerStatefulWidget {
  const _ReviewForm({required this.orderId});
  final int orderId;

  @override
  ConsumerState<_ReviewForm> createState() => _ReviewFormState();
}

class _ReviewFormState extends ConsumerState<_ReviewForm> {
  int _stars = 5;
  final _comment = TextEditingController();

  @override
  void dispose() {
    _comment.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text('Rate this delivery',
                style: TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            Row(
              children: List.generate(5, (i) {
                return IconButton(
                  onPressed: () => setState(() => _stars = i + 1),
                  icon: Icon(
                    i < _stars ? Icons.star : Icons.star_border,
                    color: Colors.amber,
                  ),
                );
              }),
            ),
            TextField(
              controller: _comment,
              decoration: const InputDecoration(
                labelText: 'Comment (optional)',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 8),
            FilledButton(
              onPressed: () {
                ref.read(mockStoreProvider).addReview(
                      orderId: widget.orderId,
                      stars: _stars,
                      comment: _comment.text.trim(),
                    );
              },
              child: const Text('Submit review'),
            ),
          ],
        ),
      ),
    );
  }
}
