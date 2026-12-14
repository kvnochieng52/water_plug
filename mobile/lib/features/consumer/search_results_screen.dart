import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/directory_api.dart';
import 'quantity_picker_sheet.dart';

/// Search results for "find water": matches the chosen litres, ranked by
/// distance from the user's pinned delivery location.
class SearchResultsScreen extends ConsumerStatefulWidget {
  const SearchResultsScreen({
    super.key,
    this.litres,
    this.lat,
    this.lng,
    this.address,
  });

  final double? litres;
  final double? lat;
  final double? lng;
  final String? address;

  @override
  ConsumerState<SearchResultsScreen> createState() =>
      _SearchResultsScreenState();
}

class _SearchResultsScreenState extends ConsumerState<SearchResultsScreen> {
  final _api = DirectoryApi();
  bool _loading = true;
  String? _error;
  List<RemoteProduct> _items = const [];

  @override
  void initState() {
    super.initState();
    _run();
  }

  Future<void> _run() async {
    try {
      final list = await _api.searchProducts(
        litres: widget.litres,
        lat: widget.lat,
        lng: widget.lng,
        limit: 40,
      );
      if (!mounted) return;
      setState(() {
        _items = list;
        _loading = false;
        _error = null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = 'Search failed. Pull to retry.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    // Split into nearby (< 20 km) vs farther / unknown — gives the UI a
    // natural "Closest to you" section and a fallback below.
    final nearby = <RemoteProduct>[];
    final others = <RemoteProduct>[];
    for (final p in _items) {
      final d = p.distanceKm;
      if (d != null && d <= 20) {
        nearby.add(p);
      } else {
        others.add(p);
      }
    }

    return Scaffold(
      backgroundColor: const Color(0xFFF7F9FC),
      appBar: AppBar(
        backgroundColor: const Color(0xFF1976D2),
        foregroundColor: Colors.white,
        title: const Text('Search results'),
      ),
      body: RefreshIndicator(
        onRefresh: _run,
        child: ListView(
          padding: EdgeInsets.zero,
          children: [
            _SummaryHeader(
              litres: widget.litres,
              address: widget.address,
            ),
            if (_loading)
              const Padding(
                padding: EdgeInsets.all(40),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (_error != null)
              _ErrorBlock(message: _error!, onRetry: _run)
            else if (_items.isEmpty)
              const _EmptyBlock()
            else ...[
              if (nearby.isNotEmpty) ...[
                const _SubSection(
                  icon: Icons.near_me,
                  title: 'Closest to you',
                  tint: Color(0xFF00A651),
                ),
                for (var i = 0; i < nearby.length; i++)
                  _ResultCard(
                    product: nearby[i],
                    isTop: i == 0,
                    searchLitres: widget.litres,
                    searchAddress: widget.address,
                    searchLat: widget.lat,
                    searchLng: widget.lng,
                  ),
              ],
              if (others.isNotEmpty) ...[
                _SubSection(
                  icon: Icons.explore,
                  title: nearby.isEmpty
                      ? 'No suppliers nearby — other options'
                      : 'More options',
                  tint: const Color(0xFF1976D2),
                ),
                for (final p in others)
                  _ResultCard(
                    product: p,
                    isTop: false,
                    searchLitres: widget.litres,
                    searchAddress: widget.address,
                    searchLat: widget.lat,
                    searchLng: widget.lng,
                  ),
              ],
            ],
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }
}

// ----------------------------- summary header -----------------------------

class _SummaryHeader extends StatelessWidget {
  const _SummaryHeader({required this.litres, required this.address});
  final double? litres;
  final String? address;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF0D47A1), Color(0xFF1976D2), Color(0xFF42A5F5)],
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.search, color: Colors.white),
              SizedBox(width: 8),
              Text(
                'You searched for',
                style: TextStyle(
                  color: Colors.white70,
                  fontSize: 13,
                  letterSpacing: 0.3,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            litres == null
                ? 'Any water delivery'
                : '${formatLitres(litres!)} delivery',
            style: const TextStyle(
              color: Colors.white,
              fontSize: 24,
              fontWeight: FontWeight.bold,
            ),
          ),
          if ((address ?? '').isNotEmpty) ...[
            const SizedBox(height: 4),
            Row(
              children: [
                const Icon(Icons.place, color: Colors.white70, size: 16),
                const SizedBox(width: 4),
                Expanded(
                  child: Text(
                    address!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: Colors.white70, fontSize: 13),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

}

class _SubSection extends StatelessWidget {
  const _SubSection({required this.icon, required this.title, required this.tint});
  final IconData icon;
  final String title;
  final Color tint;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 8),
      child: Row(
        children: [
          Icon(icon, color: tint, size: 18),
          const SizedBox(width: 6),
          Text(
            title,
            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
          ),
        ],
      ),
    );
  }
}

// -------------------------------- result card --------------------------------

class _ResultCard extends StatelessWidget {
  const _ResultCard({
    required this.product,
    required this.isTop,
    required this.searchLitres,
    required this.searchAddress,
    required this.searchLat,
    required this.searchLng,
  });

  final RemoteProduct product;
  final bool isTop;
  final double? searchLitres;
  final String? searchAddress;
  final double? searchLat;
  final double? searchLng;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
      child: Material(
        color: Colors.white,
        elevation: isTop ? 4 : 2,
        shadowColor: Colors.black.withValues(alpha: isTop ? 0.15 : 0.08),
        borderRadius: BorderRadius.circular(18),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => _showSheet(context),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Stack(
                children: [
                  SizedBox(
                    height: 150,
                    width: double.infinity,
                    child: _Photo(url: product.photoUrl, litres: product.litres),
                  ),
                  // top-left: distance / live
                  Positioned(
                    top: 10,
                    left: 10,
                    child: Row(
                      children: [
                        if (product.distanceKm != null)
                          _OverlayChip(
                            color: const Color(0xFF00A651),
                            icon: Icons.near_me,
                            label: '${product.distanceKm!.toStringAsFixed(1)} km',
                          ),
                        if (isTop) ...[
                          const SizedBox(width: 6),
                          _OverlayChip(
                            color: Colors.white,
                            darkText: true,
                            icon: Icons.star,
                            label: 'Best match',
                          ),
                        ],
                      ],
                    ),
                  ),
                  // top-right: free pill
                  Positioned(
                    top: 10,
                    right: 10,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 6),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(20),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.15),
                            blurRadius: 8,
                            offset: const Offset(0, 3),
                          ),
                        ],
                      ),
                      child: Text(
                        'KES ${product.priceKes.toStringAsFixed(0)}',
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF00A651),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            product.capacityLabel,
                            style: const TextStyle(
                                fontWeight: FontWeight.bold, fontSize: 16),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        if (product.supplierAvailable)
                          const _AvailabilityDot(),
                      ],
                    ),
                    if ((product.description ?? '').isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        product.description!,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                            color: Colors.grey.shade700, fontSize: 12),
                      ),
                    ],
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        _MiniLogo(
                          url: product.supplierLogoUrl,
                          fallback: product.supplierName,
                          size: 28,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                product.supplierName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                    fontSize: 13, fontWeight: FontWeight.w600),
                              ),
                              if (product.supplierRating > 0)
                                Row(
                                  children: [
                                    const Icon(Icons.star,
                                        size: 12, color: Colors.amber),
                                    const SizedBox(width: 2),
                                    Text(
                                      product.supplierRating.toStringAsFixed(1),
                                      style: const TextStyle(fontSize: 11),
                                    ),
                                  ],
                                ),
                            ],
                          ),
                        ),
                        FilledButton.icon(
                          style: FilledButton.styleFrom(
                            backgroundColor: const Color(0xFF00A651),
                            visualDensity: VisualDensity.compact,
                          ),
                          icon: const Icon(Icons.local_shipping, size: 16),
                          label: const Text('Order'),
                          onPressed: () => _order(context),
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
    );
  }

  void _order(BuildContext context) {
    openQuantitySheet(
      context,
      product,
      address: searchAddress,
      lat: searchLat,
      lng: searchLng,
    );
  }

  void _showSheet(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => SafeArea(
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
              if (product.photoUrl != null && product.photoUrl!.isNotEmpty)
                ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: Image.network(
                    product.photoUrl!,
                    height: 180,
                    width: double.infinity,
                    fit: BoxFit.cover,
                    errorBuilder: (_, _, _) =>
                        Container(height: 180, color: Colors.grey.shade100),
                  ),
                ),
              const SizedBox(height: 12),
              Text(product.capacityLabel,
                  style:
                      const TextStyle(fontWeight: FontWeight.bold, fontSize: 20)),
              const SizedBox(height: 4),
              Text(
                '${formatLitres(product.litres)} delivery',
                style: TextStyle(color: Colors.grey.shade700),
              ),
              if ((product.description ?? '').isNotEmpty) ...[
                const SizedBox(height: 12),
                Text(product.description!,
                    style: const TextStyle(fontSize: 13, height: 1.4)),
              ],
              const SizedBox(height: 14),
              Row(
                children: [
                  _MiniLogo(
                    url: product.supplierLogoUrl,
                    fallback: product.supplierName,
                    size: 36,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(product.supplierName,
                            style: const TextStyle(fontWeight: FontWeight.bold)),
                        if ((product.supplierAddress ?? '').isNotEmpty)
                          Text(product.supplierAddress!,
                              style: TextStyle(
                                  fontSize: 12, color: Colors.grey.shade700)),
                        if (product.distanceKm != null)
                          Text(
                            '${product.distanceKm!.toStringAsFixed(1)} km away',
                            style: const TextStyle(
                              fontSize: 12,
                              color: Color(0xFF00A651),
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(50),
                  backgroundColor: const Color(0xFF00A651),
                ),
                icon: const Icon(Icons.local_shipping),
                label: Text('Order from ${product.supplierName}'),
                onPressed: () {
                  Navigator.of(context).pop();
                  _order(context);
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Photo extends StatelessWidget {
  const _Photo({required this.url, required this.litres});
  final String? url;
  final double litres;

  @override
  Widget build(BuildContext context) {
    if (url != null && url!.isNotEmpty) {
      return Container(
        color: Colors.blue.shade50,
        padding: const EdgeInsets.all(6),
        child: Image.network(
          url!,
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
          const Icon(Icons.local_drink, color: Color(0xFF1976D2), size: 44),
          const SizedBox(height: 4),
          Text(
            formatLitres(litres),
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

class _OverlayChip extends StatelessWidget {
  const _OverlayChip({
    required this.color,
    required this.icon,
    required this.label,
    this.darkText = false,
  });
  final Color color;
  final IconData icon;
  final String label;
  final bool darkText;

  @override
  Widget build(BuildContext context) {
    final fg = darkText ? const Color(0xFF1976D2) : Colors.white;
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
          Icon(icon, size: 12, color: fg),
          const SizedBox(width: 3),
          Text(
            label,
            style: TextStyle(
              color: fg,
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

class _AvailabilityDot extends StatelessWidget {
  const _AvailabilityDot();

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: const [
        Icon(Icons.circle, size: 8, color: Color(0xFF00A651)),
        SizedBox(width: 4),
        Text('Available',
            style: TextStyle(
              fontSize: 11,
              color: Color(0xFF00A651),
              fontWeight: FontWeight.w600,
            )),
      ],
    );
  }
}

class _MiniLogo extends StatelessWidget {
  const _MiniLogo({required this.url, required this.fallback, this.size = 24});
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

class _EmptyBlock extends StatelessWidget {
  const _EmptyBlock();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(32),
      child: Column(
        children: [
          Icon(Icons.search_off, size: 64, color: Colors.grey.shade400),
          const SizedBox(height: 8),
          const Text(
            'No matching products yet',
            style: TextStyle(fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 4),
          Text(
            'Try a different size or widen your delivery area.',
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.grey.shade700),
          ),
        ],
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
