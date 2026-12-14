import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/api/directory_api.dart';
import '../../core/api/favourites_api.dart';
import '../../core/api/promotions_api.dart';
import '../../core/mock/models.dart';
import '../../core/mock/mock_store.dart';
import '../auth/location_picker_screen.dart';
import '../consumer/quantity_picker_sheet.dart';
import '../consumer/search_results_screen.dart';
import '../consumer/widgets/consumer_bottom_nav.dart';
import '../consumer/widgets/favourite_heart.dart';

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  final _directoryApi = DirectoryApi();

  List<RemoteSupplier> _recent = const [];
  bool _loadingRecent = true;
  String? _recentError;

  List<RemoteProduct> _products = const [];
  bool _loadingProducts = true;
  String? _productsError;

  List<RemoteSupplier> _favourites = const [];
  bool _loadingFavourites = true;
  final _favouritesApi = FavouritesApi();

  List<Promotion> _promotions = const [];
  final _promotionsApi = PromotionsApi();

  // User's chosen delivery location (set via the map picker). Shown as a
  // pill on the hero and later carried into the request flow.
  double? _myLat;
  double? _myLng;
  String? _myAddress;

  // Preset litres the user can one-tap pick from, plus a Custom option.
  // 0.5 L (500 mL) through 20,000 L tanker — covers retail + bowser.
  static const List<double> _litresPresets = [
    0.5, 1, 5, 10, 20, 3000, 5000, 8000, 10000, 20000,
  ];
  double? _searchLitres;

  // Star-filter for the "New suppliers near you" rail.
  double? _minRating;

  Future<void> _showLitresSheet() async {
    final controller = TextEditingController();
    final chosen = await showModalBottomSheet<double?>(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => Padding(
        padding: EdgeInsets.only(
          left: 16,
          right: 16,
          top: 16,
          bottom: 16 + MediaQuery.of(ctx).viewInsets.bottom,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Center(
              child: Icon(Icons.drag_handle, color: Colors.grey),
            ),
            const SizedBox(height: 4),
            const Text(
              'How much water do you need?',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final l in _litresPresets)
                  ChoiceChip(
                    label: Text(formatLitres(l)),
                    selected: false,
                    onSelected: (_) => Navigator.of(ctx).pop(l),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            TextField(
              controller: controller,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'Custom litres',
                prefixIcon: Icon(Icons.local_drink),
                suffixText: 'L',
                border: OutlineInputBorder(),
              ),
              onSubmitted: (_) {
                final v = double.tryParse(controller.text.trim());
                if (v != null && v >= 0.01) Navigator.of(ctx).pop(v);
              },
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => Navigator.of(ctx).pop(null),
                    child: const Text('Clear'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: FilledButton(
                    onPressed: () {
                      final v = double.tryParse(controller.text.trim());
                      if (v != null && v >= 0.01) Navigator.of(ctx).pop(v);
                    },
                    child: const Text('Use custom'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
    controller.dispose();
    if (!mounted) return;
    setState(() => _searchLitres = chosen);
  }

  Future<void> _startSearch() async {
    if (_searchLitres == null && (_myLat == null || _myLng == null)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Pick an amount or a delivery location to search.'),
        ),
      );
      return;
    }
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => SearchResultsScreen(
          litres: _searchLitres,
          lat: _myLat,
          lng: _myLng,
          address: _myAddress,
        ),
      ),
    );
  }


  @override
  void initState() {
    super.initState();
    _loadRecent();
    _loadProducts();
    _loadFavourites();
    _loadPromotions();
  }

  Future<void> _loadPromotions() async {
    try {
      final list = await _promotionsApi.fetchActive(limit: 10);
      if (!mounted) return;
      setState(() => _promotions = list);
    } catch (_) {/* silent fail — rail hides when empty */}
  }

  Future<void> _loadFavourites() async {
    final store = ref.read(mockStoreProvider);
    final token = store.authToken;
    if (token == null || store.currentUser?.role != 'consumer') {
      if (mounted) {
        setState(() {
          _favourites = const [];
          _loadingFavourites = false;
        });
      }
      return;
    }
    try {
      final list = await _favouritesApi.fetch(token: token);
      if (!mounted) return;
      setState(() {
        _favourites = list;
        _loadingFavourites = false;
      });
      // Also warm the id set so hearts elsewhere render correctly.
      store.setFavouriteSupplierIds(list.map((s) => s.id));
    } catch (_) {
      if (!mounted) return;
      setState(() => _loadingFavourites = false);
    }
  }

  Future<void> _loadProducts() async {
    try {
      final list = await _directoryApi.fetchRandomProducts(limit: 20);
      if (!mounted) return;
      setState(() {
        _products = list;
        _loadingProducts = false;
        _productsError = null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loadingProducts = false;
        _productsError = 'Could not load products from the server.';
      });
    }
  }

  @override
  void dispose() {
    super.dispose();
  }

  Future<void> _loadRecent() async {
    try {
      final list = await _directoryApi.fetchRecentSuppliers(
        limit: 20,
        minRating: _minRating,
      );
      if (!mounted) return;
      setState(() {
        _recent = list;
        _loadingRecent = false;
        _recentError = null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loadingRecent = false;
        _recentError = 'Could not load suppliers from the server.';
      });
    }
  }

  Future<void> _pickMyLocation() async {
    final result = await Navigator.of(context).push<dynamic>(
      MaterialPageRoute(builder: (_) => const LocationPickerScreen()),
    );
    if (!mounted || result == null) return;
    // LocationPickerScreen returns a SupplierBranch — we use just the coords
    // + address. (Branch type is reused so we don't duplicate a picker.)
    setState(() {
      _myLat = (result as dynamic).lat as double?;
      _myLng = (result as dynamic).lng as double?;
      _myAddress = (result as dynamic).address as String?;
    });
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Delivery location set to: ${_myAddress ?? '—'}')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final store = ref.watch(mockStoreProvider);
    final user = store.currentUser;

    return Scaffold(
      backgroundColor: const Color(0xFFF7F9FC),
      bottomNavigationBar: const ConsumerBottomNav(current: ConsumerTab.home),
      body: RefreshIndicator(
        color: const Color(0xFF1976D2),
        onRefresh: () async {
          setState(() {
            _loadingRecent = true;
            _loadingProducts = true;
          });
          await Future.wait([_loadRecent(), _loadProducts(), _loadFavourites()]);
        },
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
          SliverToBoxAdapter(
            child: _HeroWithSearch(
              user: user,
              onSignIn: () => context.push('/signin'),
            ),
          ),

          // --- Primary search entry: "Find water" (amount + location) ---
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
              child: _FindWaterCard(
                litres: _searchLitres,
                locationLabel: _myAddress,
                hasLocation: _myLat != null && _myLng != null,
                onPickLitres: _showLitresSheet,
                onPickLocation: _pickMyLocation,
                onSearch: _startSearch,
              ),
            ),
          ),

          // --- Platform stats strip ---
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
              child: _StatsStrip(
                suppliersCount: _recent.length,
                productsCount: _products.length,
              ),
            ),
          ),

          // --- Live promotions (show first when there are any) ---
          if (_promotions.isNotEmpty) ...[
            const SliverToBoxAdapter(
              child: _SectionTitle('Promotions'),
            ),
            SliverToBoxAdapter(child: _PromotionsRail(items: _promotions)),
          ],

          // --- Fresh products (lead rail: visual, shoppable) ---
          SliverToBoxAdapter(
            child: _SectionTitle(
              'Fresh products',
              actionLabel: 'View all',
              onAction: () => context.push('/products'),
            ),
          ),
          SliverToBoxAdapter(
            child: _RecentProductsRail(
              loading: _loadingProducts,
              error: _productsError,
              items: _products,
              onRetry: () {
                setState(() {
                  _loadingProducts = true;
                  _productsError = null;
                });
                _loadProducts();
              },
            ),
          ),

          // --- Favourites rail (consumers only, when they have any) ---
          if (!_loadingFavourites && _favourites.isNotEmpty) ...[
            const SliverToBoxAdapter(
              child: _SectionTitle('Your favourites'),
            ),
            SliverToBoxAdapter(
              child: _RecentSuppliersRail(
                loading: false,
                error: null,
                items: _favourites,
                onRetry: _loadFavourites,
              ),
            ),
          ],

          // --- Recently registered suppliers (secondary rail) ---
          const SliverToBoxAdapter(
            child: _SectionTitle('New suppliers near you'),
          ),
          SliverToBoxAdapter(
            child: SizedBox(
              height: 44,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                children: [
                  for (final r in const [null, 3.0, 4.0, 4.5])
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
                      child: ChoiceChip(
                        avatar: r == null
                            ? null
                            : const Icon(Icons.star,
                                size: 14, color: Colors.amber),
                        label: Text(r == null ? 'All' : '${r.toStringAsFixed(r == r.truncateToDouble() ? 0 : 1)}+'),
                        selected: _minRating == r,
                        onSelected: (_) {
                          setState(() {
                            _minRating = r;
                            _loadingRecent = true;
                          });
                          _loadRecent();
                        },
                      ),
                    ),
                ],
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: _RecentSuppliersRail(
              loading: _loadingRecent,
              error: _recentError,
              items: _recent,
              onRetry: () {
                setState(() {
                  _loadingRecent = true;
                  _recentError = null;
                });
                _loadRecent();
              },
            ),
          ),

          const SliverToBoxAdapter(child: SizedBox(height: 24)),
        ],
        ),
      ),
    );
  }
}

// ---------- hero (gradient, user menu) ----------
class _HeroWithSearch extends StatelessWidget {
  const _HeroWithSearch({
    required this.user,
    required this.onSignIn,
  });

  final MockUser? user;
  final VoidCallback onSignIn;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        // --- hero gradient block ---
        Container(
          width: double.infinity,
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xFF0D47A1), Color(0xFF1976D2), Color(0xFF42A5F5)],
            ),
            borderRadius: BorderRadius.vertical(bottom: Radius.circular(28)),
          ),
          child: Stack(
            children: [
              Positioned(
                right: -40, top: -20,
                child: Icon(Icons.water_drop,
                    size: 200, color: Colors.white.withValues(alpha: 0.08)),
              ),
              Positioned(
                left: -30, bottom: 20,
                child: Icon(Icons.water_drop,
                    size: 120, color: Colors.white.withValues(alpha: 0.10)),
              ),
              Positioned(
                right: 80, bottom: 70,
                child: Icon(Icons.water_drop,
                    size: 40, color: Colors.white.withValues(alpha: 0.15)),
              ),
              SafeArea(
                bottom: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 14, 16, 22),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Image.asset('assets/icon.png',
                              width: 56, height: 56),
                          const SizedBox(width: 8),
                          const Text(
                            'Water Plug',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 20,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const Spacer(),
                          if (user == null)
                            FilledButton.tonal(
                              style: FilledButton.styleFrom(
                                backgroundColor:
                                    Colors.white.withValues(alpha: 0.2),
                                foregroundColor: Colors.white,
                              ),
                              onPressed: onSignIn,
                              child: const Text('Sign in'),
                            )
                          else
                            _UserMenu(user: user!),
                        ],
                      ),
                      const SizedBox(height: 18),
                      const Text(
                        'Clean water,',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 23,
                          fontWeight: FontWeight.w300,
                          height: 1.15,
                        ),
                      ),
                      const Text(
                        'delivered to your door.',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 23,
                          fontWeight: FontWeight.bold,
                          height: 1.15,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _UserMenu extends ConsumerWidget {
  const _UserMenu({required this.user});
  final MockUser user;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return PopupMenuButton<String>(
      icon: CircleAvatar(
        backgroundColor: Colors.white.withValues(alpha: 0.2),
        child: Text(
          user.name.isEmpty ? '?' : user.name[0].toUpperCase(),
          style: const TextStyle(color: Colors.white),
        ),
      ),
      onSelected: (v) {
        if (v == 'orders') context.push('/consumer/orders');
        if (v == 'supplier' && user.role == 'supplier') context.push('/supplier');
        if (v == 'signout') {
          ref.read(mockStoreProvider).signOut();
        }
      },
      itemBuilder: (_) => [
        PopupMenuItem(
          enabled: false,
          child: Text(user.name,
              style: const TextStyle(fontWeight: FontWeight.bold)),
        ),
        const PopupMenuItem(value: 'orders', child: Text('My orders')),
        if (user.role == 'supplier')
          const PopupMenuItem(value: 'supplier', child: Text('Supplier dashboard')),
        const PopupMenuItem(value: 'signout', child: Text('Sign out')),
      ],
    );
  }
}

// ---------- how it works ----------
// ---------- stats strip ----------
class _StatsStrip extends StatelessWidget {
  const _StatsStrip({
    required this.suppliersCount,
    required this.productsCount,
  });

  final int suppliersCount;
  final int productsCount;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: _Stat(
            icon: Icons.local_shipping,
            value: '$suppliersCount+',
            label: 'Verified suppliers',
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _Stat(
            icon: Icons.local_drink,
            value: '$productsCount+',
            label: 'Water products',
          ),
        ),
        const SizedBox(width: 10),
        const Expanded(
          child: _Stat(
            icon: Icons.schedule,
            value: '24/7',
            label: 'Service',
          ),
        ),
      ],
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.icon, required this.value, required this.label});
  final IconData icon;
  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 10),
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
          Icon(icon, color: const Color(0xFF1976D2), size: 22),
          const SizedBox(height: 4),
          Text(
            value,
            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
          ),
          Text(
            label,
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.grey.shade700, fontSize: 11),
          ),
        ],
      ),
    );
  }
}

class _PromotionsRail extends StatelessWidget {
  const _PromotionsRail({required this.items});
  final List<Promotion> items;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 120,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        itemCount: items.length,
        separatorBuilder: (_, _) => const SizedBox(width: 10),
        itemBuilder: (_, i) {
          final p = items[i];
          return GestureDetector(
            onTap: () => context.push('/supplier-details/${p.supplierId}'),
            child: Container(
              width: 280,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [Color(0xFF00A651), Color(0xFF42A5F5)],
                ),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Row(
                children: [
                  if (p.discountPct != null)
                    Container(
                      width: 56,
                      height: 56,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.2),
                        shape: BoxShape.circle,
                      ),
                      child: Text('-${p.discountPct}%',
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                            fontSize: 14,
                          )),
                    )
                  else
                    const Icon(Icons.local_offer, color: Colors.white, size: 28),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          p.title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                              fontSize: 14),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          p.supplierName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                              color: Colors.white70, fontSize: 11),
                        ),
                        if ((p.description ?? '').isNotEmpty) ...[
                          const SizedBox(height: 4),
                          Text(
                            p.description!,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                                color: Colors.white, fontSize: 11),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text, {this.actionLabel, this.onAction});
  final String text;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
      child: Row(
        children: [
          Container(
            width: 3,
            height: 16,
            margin: const EdgeInsets.only(right: 8),
            decoration: BoxDecoration(
              color: const Color(0xFF1976D2),
              borderRadius: BorderRadius.circular(4),
            ),
          ),
          Expanded(
            child: Text(
              text,
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
            ),
          ),
          if (onAction != null && actionLabel != null)
            InkWell(
              borderRadius: BorderRadius.circular(20),
              onTap: onAction,
              child: Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      actionLabel!,
                      style: const TextStyle(
                        color: Color(0xFF1976D2),
                        fontWeight: FontWeight.w600,
                        fontSize: 12,
                      ),
                    ),
                    const SizedBox(width: 2),
                    const Icon(Icons.arrow_forward_ios,
                        size: 11, color: Color(0xFF1976D2)),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

// --------------------- primary search: "Find water" card ---------------------

class _FindWaterCard extends StatelessWidget {
  const _FindWaterCard({
    required this.litres,
    required this.locationLabel,
    required this.hasLocation,
    required this.onPickLitres,
    required this.onPickLocation,
    required this.onSearch,
  });

  final double? litres;
  final String? locationLabel;
  final bool hasLocation;
  final VoidCallback onPickLitres;
  final VoidCallback onPickLocation;
  final VoidCallback onSearch;

  @override
  Widget build(BuildContext context) {
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.12),
            blurRadius: 18,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Stack(
        children: [
          // decorative gradient + droplets layer
          Positioned.fill(
            child: DecoratedBox(
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [Color(0xFF0D47A1), Color(0xFF1976D2)],
                ),
              ),
            ),
          ),
          Positioned(
            right: -20,
            top: -10,
            child: Icon(
              Icons.water_drop,
              size: 130,
              color: Colors.white.withValues(alpha: 0.07),
            ),
          ),
          Positioned(
            left: -20,
            bottom: -20,
            child: Icon(
              Icons.water_drop,
              size: 110,
              color: Colors.white.withValues(alpha: 0.08),
            ),
          ),
          // content
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'Find water',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 17,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 12),
                _SearchField(
                  icon: Icons.local_drink,
                  label: 'Amount',
                  value: litres == null
                      ? 'Tap to pick litres'
                      : '${formatLitres(litres!)}',
                  filled: litres != null,
                  onTap: onPickLitres,
                ),
                const SizedBox(height: 10),
                _SearchField(
                  icon: Icons.place,
                  label: 'Delivery location',
                  value: hasLocation
                      ? (locationLabel ?? 'Pinned on map')
                      : 'Pin on map',
                  filled: hasLocation,
                  onTap: onPickLocation,
                ),
                const SizedBox(height: 14),
                FilledButton.icon(
                  style: FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(48),
                    backgroundColor: const Color(0xFF00A651),
                    textStyle: const TextStyle(
                        fontWeight: FontWeight.bold, fontSize: 15),
                  ),
                  icon: const Icon(Icons.search),
                  label: const Text('Find suppliers'),
                  onPressed: onSearch,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

}

class _SearchField extends StatelessWidget {
  const _SearchField({
    required this.icon,
    required this.label,
    required this.value,
    required this.filled,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final String value;
  final bool filled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
          child: Row(
            children: [
              Container(
                width: 36,
                height: 36,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: const Color(0xFF1976D2).withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, color: const Color(0xFF1976D2)),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      label,
                      style: TextStyle(
                        fontSize: 11,
                        color: Colors.grey.shade600,
                        letterSpacing: 0.3,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      value,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight:
                            filled ? FontWeight.w600 : FontWeight.normal,
                        color: filled ? Colors.black87 : Colors.grey.shade600,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(Icons.keyboard_arrow_right, color: Colors.grey.shade400),
            ],
          ),
        ),
      ),
    );
  }
}


// --------------------- new: backend-backed recent rail ---------------------

class _RecentSuppliersRail extends StatelessWidget {
  const _RecentSuppliersRail({
    required this.loading,
    required this.error,
    required this.items,
    required this.onRetry,
  });

  final bool loading;
  final String? error;
  final List<RemoteSupplier> items;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    if (loading) {
      return const SizedBox(
        height: 210,
        child: Center(child: CircularProgressIndicator()),
      );
    }
    if (error != null) {
      return SizedBox(
        height: 210,
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.cloud_off, color: Colors.grey),
              const SizedBox(height: 4),
              Text(error!, style: const TextStyle(fontSize: 12)),
              TextButton.icon(
                onPressed: onRetry,
                icon: const Icon(Icons.refresh),
                label: const Text('Retry'),
              ),
            ],
          ),
        ),
      );
    }
    if (items.isEmpty) {
      return const SizedBox(
        height: 160,
        child: Center(
          child: Text(
            'No suppliers yet — be the first to register!',
            style: TextStyle(color: Colors.grey),
          ),
        ),
      );
    }
    return SizedBox(
      height: 96,
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        itemCount: items.length,
        itemBuilder: (_, i) => _RemoteSupplierCard(supplier: items[i]),
      ),
    );
  }
}

class _RemoteSupplierCard extends StatelessWidget {
  const _RemoteSupplierCard({required this.supplier});
  final RemoteSupplier supplier;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 220,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 5),
        child: Material(
          elevation: 1,
          shadowColor: Colors.black.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(12),
          color: Colors.white,
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () => _showDetails(context, supplier),
            child: Padding(
              padding: const EdgeInsets.all(10),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  _LogoCircle(supplier: supplier, size: 44),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Row(
                                children: [
                                  Flexible(
                                    child: Text(
                                      supplier.businessName,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 13,
                                      ),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                  if (supplier.isVerified) ...[
                                    const SizedBox(width: 4),
                                    const Tooltip(
                                      message: 'Verified supplier',
                                      child: Icon(Icons.verified,
                                          size: 14, color: Color(0xFF1976D2)),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                            _AvailabilityDot(supplier: supplier),
                            FavouriteHeart(supplierId: supplier.id, size: 18),
                          ],
                        ),
                        const SizedBox(height: 2),
                        Row(
                          children: [
                            if (supplier.ratingCount > 0) ...[
                              const Icon(Icons.star,
                                  size: 11, color: Colors.amber),
                              const SizedBox(width: 2),
                              Text(
                                supplier.ratingAvg.toStringAsFixed(1),
                                style: const TextStyle(
                                    fontSize: 11, fontWeight: FontWeight.w600),
                              ),
                              Text(
                                ' · ${supplier.ratingCount}',
                                style: TextStyle(
                                    fontSize: 11, color: Colors.grey.shade600),
                              ),
                            ] else
                              Text(
                                'New',
                                style: TextStyle(
                                    fontSize: 11, color: Colors.grey.shade600),
                              ),
                            const Spacer(),
                            if (supplier.minPriceKes != null)
                              Text(
                                'From KES ${supplier.minPriceKes!.toStringAsFixed(0)}',
                                style: const TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.bold,
                                  color: Color(0xFF00A651),
                                ),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  void _showDetails(BuildContext context, RemoteSupplier s) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => _RemoteSupplierSheet(supplier: s),
    );
  }
}

/// A tiny status pill — green dot "Available", orange "Closed", or a
/// vacation indicator depending on which of the three flags is set.
class _AvailabilityDot extends StatelessWidget {
  const _AvailabilityDot({required this.supplier});
  final RemoteSupplier supplier;

  @override
  Widget build(BuildContext context) {
    late final Color color;
    late final String label;
    late final IconData icon;
    if (supplier.isOnVacation) {
      color = Colors.amber.shade700;
      label = 'On vacation';
      icon = Icons.beach_access;
    } else if (!supplier.isOpenNow) {
      color = Colors.grey.shade600;
      label = 'Closed';
      icon = Icons.schedule;
    } else if (supplier.available) {
      color = const Color(0xFF00A651);
      label = 'Open';
      icon = Icons.circle;
    } else {
      color = Colors.grey.shade400;
      label = 'Offline';
      icon = Icons.pause_circle;
    }
    return Tooltip(
      message: label,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 10, color: color),
            const SizedBox(width: 3),
            Text(
              label,
              style: TextStyle(
                fontSize: 9,
                fontWeight: FontWeight.bold,
                color: color,
              ),
            ),
          ],
        ),
      ),
    );
  }
}


class _LogoCircle extends StatelessWidget {
  const _LogoCircle({required this.supplier, this.size = 48});
  final RemoteSupplier supplier;
  final double size;

  @override
  Widget build(BuildContext context) {
    final url = supplier.logoUrl;
    if (url != null && url.isNotEmpty) {
      return ClipOval(
        child: Image.network(
          url,
          width: size,
          height: size,
          fit: BoxFit.cover,
          errorBuilder: (_, _, _) => _initials(),
        ),
      );
    }
    return _initials();
  }

  Widget _initials() {
    final name = supplier.businessName.trim();
    final parts = name.split(RegExp(r'\s+'));
    final initials = parts.isEmpty
        ? '?'
        : (parts.length == 1
            ? parts.first.substring(0, 1).toUpperCase()
            : (parts.first.substring(0, 1) + parts.last.substring(0, 1)).toUpperCase());
    final color = _deterministicColor(name);
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(color: color, shape: BoxShape.circle),
      child: Text(
        initials,
        style: TextStyle(
          color: Colors.white,
          fontSize: size * 0.4,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }

  Color _deterministicColor(String s) {
    const palette = [
      Color(0xFF1976D2),
      Color(0xFF00897B),
      Color(0xFF6A1B9A),
      Color(0xFFEF6C00),
      Color(0xFFC62828),
      Color(0xFF2E7D32),
      Color(0xFF455A64),
      Color(0xFFAD1457),
    ];
    final sum = s.codeUnits.fold<int>(0, (a, b) => a + b);
    return palette[sum % palette.length];
  }
}

class _RemoteSupplierSheet extends StatelessWidget {
  const _RemoteSupplierSheet({required this.supplier});
  final RemoteSupplier supplier;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.grey.shade300,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                _LogoCircle(supplier: supplier, size: 56),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        supplier.businessName,
                        style: const TextStyle(
                            fontWeight: FontWeight.bold, fontSize: 18),
                      ),
                      if ((supplier.tagline ?? '').isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: 2),
                          child: Text(
                            supplier.tagline!,
                            style: TextStyle(
                                fontSize: 12, color: Colors.grey.shade700),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            if (supplier.areaNames.isNotEmpty)
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: supplier.areaNames
                    .map((a) => Chip(
                          avatar: const Icon(Icons.place, size: 14),
                          label: Text(a, style: const TextStyle(fontSize: 12)),
                          materialTapTargetSize:
                              MaterialTapTargetSize.shrinkWrap,
                          visualDensity: VisualDensity.compact,
                        ))
                    .toList(),
              ),
            const SizedBox(height: 8),
            if (supplier.branches.isNotEmpty) ...[
              const Text('Branches',
                  style: TextStyle(fontWeight: FontWeight.bold)),
              const SizedBox(height: 6),
              ...supplier.branches.map(
                (b) => Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(Icons.location_on, size: 16, color: Color(0xFF00A651)),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(b.label, style: const TextStyle(fontWeight: FontWeight.w600)),
                            Text(b.address, style: const TextStyle(fontSize: 12)),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
            const SizedBox(height: 12),
            Row(
              children: [
                const Icon(Icons.water_drop,
                    size: 16, color: Color(0xFF00A651)),
                const SizedBox(width: 4),
                const Text(
                  'Free deliveries',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                const Spacer(),
                if (supplier.available)
                  const Chip(
                    avatar: Icon(Icons.circle, size: 8, color: Colors.green),
                    label: Text('Available'),
                    visualDensity: VisualDensity.compact,
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

// --------------------- new: fresh products rail ---------------------

class _RecentProductsRail extends StatelessWidget {
  const _RecentProductsRail({
    required this.loading,
    required this.error,
    required this.items,
    required this.onRetry,
  });

  final bool loading;
  final String? error;
  final List<RemoteProduct> items;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    if (loading) {
      return const SizedBox(
        height: 220,
        child: Center(child: CircularProgressIndicator()),
      );
    }
    if (error != null) {
      return SizedBox(
        height: 220,
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.cloud_off, color: Colors.grey),
              const SizedBox(height: 4),
              Text(error!, style: const TextStyle(fontSize: 12)),
              TextButton.icon(
                onPressed: onRetry,
                icon: const Icon(Icons.refresh),
                label: const Text('Retry'),
              ),
            ],
          ),
        ),
      );
    }
    if (items.isEmpty) {
      return const SizedBox(
        height: 140,
        child: Center(
          child: Text(
            'No products yet. Suppliers, add yours!',
            style: TextStyle(color: Colors.grey),
          ),
        ),
      );
    }
    return SizedBox(
      height: 240,
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 10),
        itemCount: items.length,
        itemBuilder: (_, i) => _ProductCard(product: items[i]),
      ),
    );
  }
}

class _StatusChip extends StatelessWidget {
  const _StatusChip({
    required this.color,
    required this.icon,
    required this.label,
  });
  final Color color;
  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.15),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: Colors.white),
          const SizedBox(width: 3),
          Text(
            label,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 10,
              fontWeight: FontWeight.bold,
              letterSpacing: 0.4,
            ),
          ),
        ],
      ),
    );
  }
}

class _ProductCard extends StatelessWidget {
  const _ProductCard({required this.product});
  final RemoteProduct product;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 180,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 5),
        child: Material(
          elevation: 2,
          shadowColor: Colors.black.withValues(alpha: 0.10),
          borderRadius: BorderRadius.circular(14),
          color: Colors.white,
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () => openQuantitySheet(context, product),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Stack(
                  children: [
                    SizedBox(
                      height: 110,
                      width: double.infinity,
                      child: _ProductPhoto(product: product),
                    ),
                    if (product.supplierAvailable)
                      Positioned(
                        top: 6,
                        left: 6,
                        child: _StatusChip(
                          color: const Color(0xFF00A651),
                          icon: Icons.bolt,
                          label: 'Live',
                        ),
                      ),
                    Positioned(
                      bottom: 6,
                      right: 6,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(20),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.15),
                              blurRadius: 5,
                              offset: const Offset(0, 2),
                            ),
                          ],
                        ),
                        child: Text(
                          'KES ${product.priceKes.toStringAsFixed(0)}',
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 11,
                            color: Color(0xFF00A651),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(10, 8, 10, 10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        product.capacityLabel,
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 14,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      if ((product.description ?? '').isNotEmpty) ...[
                        const SizedBox(height: 2),
                        Text(
                          product.description!,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                              fontSize: 11, color: Colors.grey.shade600),
                        ),
                      ],
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          _MiniLogo(
                            url: product.supplierLogoUrl,
                            fallback: product.supplierName,
                            size: 22,
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              product.supplierName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                  fontSize: 11, fontWeight: FontWeight.w500),
                            ),
                          ),
                          if (product.supplierRating > 0) ...[
                            const Icon(Icons.star,
                                size: 12, color: Colors.amber),
                            const SizedBox(width: 2),
                            Text(
                              product.supplierRating.toStringAsFixed(1),
                              style: const TextStyle(fontSize: 11),
                            ),
                          ],
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

}

class _ProductPhoto extends StatelessWidget {
  const _ProductPhoto({required this.product});
  final RemoteProduct product;

  @override
  Widget build(BuildContext context) {
    final url = product.photoUrl;
    if (url != null && url.isNotEmpty) {
      return Container(
        color: Colors.blue.shade50,
        padding: const EdgeInsets.all(6),
        child: Image.network(
          url,
          fit: BoxFit.contain,
          errorBuilder: (_, _, _) => _placeholder(),
        ),
      );
    }
    return _placeholder();
  }

  Widget _placeholder() {
    return Container(
      color: Colors.blue.shade50,
      alignment: Alignment.center,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(Icons.local_drink, color: Color(0xFF1976D2), size: 36),
          const SizedBox(height: 4),
          Text(
            '${formatLitres(product.litres)}',
            style: const TextStyle(
              color: Color(0xFF1976D2),
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }
}

class _MiniLogo extends StatelessWidget {
  const _MiniLogo({required this.url, required this.fallback, this.size = 20});
  final String? url;
  final String fallback;
  final double size;

  @override
  Widget build(BuildContext context) {
    if (url != null && url!.isNotEmpty) {
      return ClipOval(
        child: Image.network(
          url!,
          width: size,
          height: size,
          fit: BoxFit.cover,
          errorBuilder: (_, _, _) => _initials(),
        ),
      );
    }
    return _initials();
  }

  Widget _initials() {
    final first =
        fallback.trim().isEmpty ? '?' : fallback.trim()[0].toUpperCase();
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: const BoxDecoration(
        color: Color(0xFF1976D2),
        shape: BoxShape.circle,
      ),
      child: Text(
        first,
        style: TextStyle(
          color: Colors.white,
          fontSize: size * 0.55,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }
}
