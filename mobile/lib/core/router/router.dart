import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/auth/register_consumer_screen.dart';
import '../../features/auth/register_supplier_screen.dart';
import '../../features/auth/sign_in_screen.dart';
import '../../features/consumer/all_products_screen.dart';
import '../../features/consumer/backend_order_detail_screen.dart';
import '../../features/consumer/consumer_dashboard_screen.dart';
import '../../features/consumer/consumer_profile_edit_screen.dart';
import '../../features/consumer/scheduled_orders_screen.dart';
import '../../features/consumer/my_orders_screen.dart';
import '../../features/consumer/nearby_suppliers_screen.dart';
import '../../features/consumer/order_detail_screen.dart';
import '../../features/consumer/place_order_screen.dart';
import '../../features/consumer/request_water_screen.dart';
import '../../features/home/home_screen.dart';
import '../../features/home/supplier_details_screen.dart';
import '../../features/supplier/products_setup_screen.dart';
import '../../features/supplier/supplier_earnings_screen.dart';
import '../../features/supplier/supplier_home_screen.dart';
import '../../features/supplier/supplier_onboarding_screen.dart';
import '../../features/supplier/supplier_orders_screen.dart';
import '../mock/mock_store.dart';

/// Routes that stay public — accessible without signing in.
const _publicPrefixes = <String>[
  '/',
  '/signin',
  '/register',
  '/register-supplier',
  '/request',
  '/products',
  '/supplier-details',
  '/consumer/nearby',
  '/consumer/orders',
];

bool _isPublic(String loc) =>
    _publicPrefixes.any((p) => p == '/' ? loc == '/' : loc.startsWith(p));

final routerProvider = Provider<GoRouter>((ref) {
  return GoRouter(
    initialLocation: '/',
    refreshListenable: _StoreListenable(ref),
    redirect: (context, state) {
      final store = ref.read(mockStoreProvider);
      final user = store.currentUser;
      final loc = state.matchedLocation;

      // Supplier dashboard still requires a supplier login.
      if (loc.startsWith('/supplier') && !loc.startsWith('/supplier-details')) {
        if (user == null) return '/signin';
        if (user.role != 'supplier') return '/';

        // First-run supplier → add products screen.
        final supplier = store.supplierForUser(user.id);
        final needsProducts =
            supplier == null || supplier.registrationPaidAt == null;
        if (needsProducts && loc != '/supplier/products') {
          return '/supplier/products';
        }
      }

      // Consumer "Account" dashboard requires a signed-in consumer.
      if (loc == '/consumer') {
        if (user == null) return '/signin';
        if (user.role != 'consumer') return '/';
      }

      // Already signed in → auth pages bounce home.
      if (user != null &&
          (loc == '/signin' ||
              loc == '/register' ||
              loc == '/register-supplier')) {
        return user.role == 'supplier' ? '/supplier' : '/';
      }

      // Everything else public is allowed.
      if (_isPublic(loc)) return null;
      return user == null ? '/signin' : null;
    },
    routes: [
      GoRoute(path: '/', builder: (_, _) => const HomeScreen()),
      GoRoute(path: '/products', builder: (_, _) => const AllProductsScreen()),
      GoRoute(path: '/signin', builder: (_, _) => const SignInScreen()),
      GoRoute(
        path: '/register',
        builder: (_, _) => const RegisterConsumerScreen(),
      ),
      GoRoute(
        path: '/register-supplier',
        builder: (_, _) => const RegisterSupplierScreen(),
      ),
      GoRoute(
        path: '/supplier-details/:id',
        builder: (_, state) => SupplierDetailsScreen(
          supplierId: int.parse(state.pathParameters['id']!),
        ),
      ),
      GoRoute(
        path: '/request',
        builder: (_, state) {
          final sid = state.uri.queryParameters['supplier'];
          return RequestWaterScreen(supplierId: sid == null ? null : int.parse(sid));
        },
      ),
      GoRoute(
        path: '/consumer/nearby',
        builder: (_, state) {
          final q = state.uri.queryParameters;
          return NearbySuppliersScreen(
            areaId: int.parse(q['area']!),
            capacityId: int.parse(q['cap']!),
            address: q['addr'] ?? '',
            guestName: q['gname'],
            guestPhone: q['gphone'],
          );
        },
      ),
      // Consumer "Account" dashboard — auth-gated (not in _publicPrefixes).
      GoRoute(
        path: '/consumer',
        builder: (_, _) => const ConsumerDashboardScreen(),
      ),
      GoRoute(
        path: '/consumer/profile',
        builder: (_, _) => const ConsumerProfileEditScreen(),
      ),
      GoRoute(
        path: '/consumer/schedules',
        builder: (_, _) => const ScheduledOrdersScreen(),
      ),
      GoRoute(path: '/consumer/orders', builder: (_, _) => const MyOrdersScreen()),
      GoRoute(
        path: '/consumer/orders/:id',
        builder: (_, state) => OrderDetailScreen(
          orderId: int.parse(state.pathParameters['id']!),
        ),
      ),

      // Backend-driven order flow (place + detail w/ acknowledge/cancel/review)
      GoRoute(
        path: '/order',
        builder: (_, state) {
          final q = state.uri.queryParameters;
          return PlaceOrderScreen(
            supplierId: int.parse(q['supplier']!),
            supplierName: q['sname'] ?? 'Supplier',
            supplierLogoUrl: q['slogo'],
            capacityId: int.parse(q['cap']!),
            capacityLabel: q['clabel'] ?? 'Delivery',
            litres: double.tryParse(q['litres'] ?? '') ?? 0,
            priceKes: double.tryParse(q['price'] ?? '') ?? 0,
            quantity: int.tryParse(q['qty'] ?? '') ?? 1,
            photoUrl: q['photo'],
            description: q['desc'],
            initialAddress: q['addr'],
            initialLat: double.tryParse(q['lat'] ?? ''),
            initialLng: double.tryParse(q['lng'] ?? ''),
          );
        },
      ),
      GoRoute(
        path: '/order/:id',
        builder: (_, state) => BackendOrderDetailScreen(
          orderId: int.parse(state.pathParameters['id']!),
        ),
      ),

      GoRoute(path: '/supplier', builder: (_, _) => const SupplierHomeScreen()),
      GoRoute(path: '/supplier/products', builder: (_, _) => const ProductsSetupScreen()),
      GoRoute(path: '/supplier/earnings', builder: (_, _) => const SupplierEarningsScreen()),
      GoRoute(path: '/supplier/onboarding', builder: (_, _) => const SupplierOnboardingScreen()),
      GoRoute(path: '/supplier/orders', builder: (_, _) => const SupplierOrdersScreen()),
    ],
  );
});

class _StoreListenable extends ChangeNotifier {
  _StoreListenable(Ref ref) {
    ref.listen(mockStoreProvider, (_, _) => notifyListeners());
  }
}
