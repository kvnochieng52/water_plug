import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/mock/mock_store.dart';
import '../payments/mpesa_payment_sheet.dart';

class NearbySuppliersScreen extends ConsumerWidget {
  const NearbySuppliersScreen({
    super.key,
    required this.areaId,
    required this.capacityId,
    required this.address,
    this.guestName,
    this.guestPhone,
  });

  final int areaId;
  final int capacityId;
  final String address;
  final String? guestName;
  final String? guestPhone;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final store = ref.watch(mockStoreProvider);
    final results = store.nearby(areaId: areaId, capacityId: capacityId);

    return Scaffold(
      appBar: AppBar(title: const Text('Nearby suppliers')),
      body: results.isEmpty
          ? const Center(
              child: Padding(
                padding: EdgeInsets.all(32),
                child: Text(
                  'No suppliers available in this area and capacity right now.',
                  textAlign: TextAlign.center,
                ),
              ),
            )
          : ListView.separated(
              padding: const EdgeInsets.all(16),
              itemCount: results.length,
              separatorBuilder: (_, _) => const SizedBox(height: 8),
              itemBuilder: (_, i) {
                final s = results[i];
                return Card(
                  child: ListTile(
                    leading: const CircleAvatar(child: Icon(Icons.local_shipping)),
                    title: Text(s.name),
                    subtitle: Row(
                      children: [
                        const Icon(Icons.star, size: 14, color: Colors.amber),
                        const SizedBox(width: 2),
                        Text('${s.ratingAvg.toStringAsFixed(1)} (${s.ratingCount})'),
                        const SizedBox(width: 12),
                        Text('KES ${s.priceKes.toStringAsFixed(0)}'),
                      ],
                    ),
                    trailing: FilledButton.icon(
                      icon: const Icon(Icons.payments, size: 16),
                      label: const Text('Pay & book'),
                      style: FilledButton.styleFrom(
                        backgroundColor: const Color(0xFF00A651),
                      ),
                      onPressed: () async {
                        final result = await showMpesaPayment(
                          context: context,
                          amountKes: s.priceKes,
                          purpose: 'Water delivery • ${s.name}',
                          defaultPhone: store.currentUser?.phone ??
                              (guestPhone?.isNotEmpty == true ? guestPhone : null),
                        );
                        if (!context.mounted) return;
                        if (result == null || !result.isSuccess) return;

                        final order = ref.read(mockStoreProvider).createPaidOrder(
                              areaId: areaId,
                              capacityId: capacityId,
                              supplierId: s.supplierId,
                              address: address,
                              mpesaRef: result.transactionCode ?? '',
                              guestName: guestName,
                              guestPhone: guestPhone,
                            );
                        if (!context.mounted) return;
                        context.go('/consumer/orders/${order.id}');
                      },
                    ),
                  ),
                );
              },
            ),
    );
  }
}
