import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/mock/mock_store.dart';
import '../consumer/widgets/favourite_heart.dart';
import 'widgets/supplier_logo.dart';

class SupplierDetailsScreen extends ConsumerWidget {
  const SupplierDetailsScreen({super.key, required this.supplierId});
  final int supplierId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final store = ref.watch(mockStoreProvider);
    final supplier = store.supplierById(supplierId);

    if (supplier == null) {
      return const Scaffold(body: Center(child: Text('Supplier not found')));
    }

    final user = store.userById(supplier.userId);
    final color = store.supplierColor(supplier);
    final name = store.supplierName(supplier);
    final areas = supplier.areaIds.map((id) => store.areaById(id)).toList();
    final capacities = supplier.capacityPrices.entries
        .map((e) => MapEntry(store.capacityById(e.key), e.value))
        .toList()
      ..sort((a, b) => a.key.litres.compareTo(b.key.litres));

    return Scaffold(
      body: CustomScrollView(
        slivers: [
          SliverAppBar(
            pinned: true,
            expandedHeight: 220,
            backgroundColor: color,
            foregroundColor: Colors.white,
            actions: [
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: FavouriteHeart(supplierId: supplier.id, size: 24),
              ),
            ],
            flexibleSpace: FlexibleSpaceBar(
              background: Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [color, color.withValues(alpha: 0.7)],
                  ),
                ),
                child: Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const SizedBox(height: 32),
                      SupplierLogo(store: store, supplier: supplier, size: 96),
                      const SizedBox(height: 12),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 24),
                        child: Text(
                          name,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 22,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.star, color: Colors.amber),
                      const SizedBox(width: 4),
                      Text(
                        '${supplier.ratingAvg.toStringAsFixed(1)}  ',
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                      Text('(${supplier.ratingCount} reviews)',
                          style: TextStyle(color: Colors.grey.shade700)),
                      const Spacer(),
                      if (supplier.available)
                        const Chip(
                          avatar: Icon(Icons.circle, size: 10, color: Colors.green),
                          label: Text('Available'),
                        )
                      else
                        const Chip(
                          avatar: Icon(Icons.circle, size: 10, color: Colors.grey),
                          label: Text('Offline'),
                        ),
                    ],
                  ),
                  if (supplier.tagline != null) ...[
                    const SizedBox(height: 12),
                    Text(
                      supplier.tagline!,
                      style: TextStyle(color: Colors.grey.shade800, fontSize: 15),
                    ),
                  ],
                  const SizedBox(height: 20),
                  const _SectionTitle('Capacities & prices'),
                  const SizedBox(height: 6),
                  Card(
                    child: Column(
                      children: [
                        for (var i = 0; i < capacities.length; i++) ...[
                          if (i > 0) const Divider(height: 1),
                          ListTile(
                            leading: const Icon(Icons.local_drink, color: Colors.blue),
                            title: Text(capacities[i].key.label),
                            trailing: Text(
                              'KES ${capacities[i].value.toStringAsFixed(0)}',
                              style: const TextStyle(fontWeight: FontWeight.bold),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),
                  const _SectionTitle('Areas served'),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    children: areas
                        .map(
                          (a) => Chip(
                            avatar: const Icon(Icons.place, size: 16),
                            label: Text('${a.name} • ${a.region}'),
                          ),
                        )
                        .toList(),
                  ),
                  const SizedBox(height: 20),
                  const _SectionTitle('Contact'),
                  Card(
                    child: ListTile(
                      leading: const Icon(Icons.phone),
                      title: Text(user.phone),
                      subtitle: const Text('Call directly'),
                      trailing: const Icon(Icons.call, color: Colors.green),
                    ),
                  ),
                  const SizedBox(height: 24),
                  FilledButton.icon(
                    style: FilledButton.styleFrom(
                      minimumSize: const Size.fromHeight(52),
                      backgroundColor: color,
                    ),
                    icon: const Icon(Icons.local_shipping),
                    label: const Text('Request water from this supplier'),
                    onPressed: supplier.available
                        ? () => context.push('/request?supplier=${supplier.id}')
                        : null,
                  ),
                  if (!supplier.available) ...[
                    const SizedBox(height: 8),
                    Text(
                      'This supplier is currently offline. Try another supplier or come back later.',
                      style: TextStyle(color: Colors.grey.shade700, fontSize: 12),
                    ),
                  ],
                  const SizedBox(height: 32),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
    );
  }
}
