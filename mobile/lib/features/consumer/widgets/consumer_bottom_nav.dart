import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/mock/mock_store.dart';

/// Tab index conventions shared across Home / Orders / Dashboard.
enum ConsumerTab { home, orders, dashboard }

/// Bottom navigation bar for the consumer section. Rendered only when a
/// consumer is signed in — guests see the public home without the bar, and
/// supplier accounts have their own dashboard.
class ConsumerBottomNav extends ConsumerWidget {
  const ConsumerBottomNav({super.key, required this.current});

  final ConsumerTab current;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(mockStoreProvider).currentUser;
    if (user == null || user.role != 'consumer') {
      return const SizedBox.shrink();
    }
    return NavigationBar(
      selectedIndex: current.index,
      labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
      backgroundColor: Colors.white,
      indicatorColor: const Color(0xFF1976D2).withValues(alpha: 0.12),
      elevation: 8,
      height: 68,
      onDestinationSelected: (i) {
        if (i == current.index) return;
        switch (i) {
          case 0:
            context.go('/');
            break;
          case 1:
            context.go('/consumer/orders');
            break;
          case 2:
            context.go('/consumer');
            break;
        }
      },
      destinations: const [
        NavigationDestination(
          icon: Icon(Icons.storefront_outlined),
          selectedIcon: Icon(Icons.storefront, color: Color(0xFF1976D2)),
          label: 'Home',
        ),
        NavigationDestination(
          icon: Icon(Icons.local_shipping_outlined),
          selectedIcon: Icon(Icons.local_shipping, color: Color(0xFF1976D2)),
          label: 'Orders',
        ),
        NavigationDestination(
          icon: Icon(Icons.person_outline),
          selectedIcon: Icon(Icons.person, color: Color(0xFF1976D2)),
          label: 'Account',
        ),
      ],
    );
  }
}
