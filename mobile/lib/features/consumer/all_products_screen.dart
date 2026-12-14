import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/directory_api.dart';
import '../auth/location_picker_screen.dart';
import 'quantity_picker_sheet.dart';
import 'widgets/consumer_bottom_nav.dart';

/// Vertical browse of every available product with filter support
/// (litres, price range, location, supplier).
class AllProductsScreen extends ConsumerStatefulWidget {
  const AllProductsScreen({super.key});

  @override
  ConsumerState<AllProductsScreen> createState() => _AllProductsScreenState();
}

class _AllProductsScreenState extends ConsumerState<AllProductsScreen> {
  final _api = DirectoryApi();
  bool _loading = true;
  String? _error;
  List<RemoteProduct> _items = const [];

  // Suppliers cached for the filter picker.
  List<RemoteSupplier> _suppliers = const [];

  // Active filters.
  double? _litres;
  double? _priceMin;
  double? _priceMax;
  int? _supplierId;
  String? _supplierName;
  double? _lat;
  double? _lng;
  String? _locationLabel;

  @override
  void initState() {
    super.initState();
    _loadSuppliersCache();
    _load();
  }

  Future<void> _loadSuppliersCache() async {
    try {
      final list = await _api.fetchRecentSuppliers(limit: 100);
      if (!mounted) return;
      setState(() => _suppliers = list);
    } catch (_) {
      // Non-fatal — the supplier filter just won't populate.
    }
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final list = await _api.searchProducts(
        litres: _litres,
        priceMin: _priceMin,
        priceMax: _priceMax,
        supplierId: _supplierId,
        lat: _lat,
        lng: _lng,
        limit: 100,
      );
      if (!mounted) return;
      setState(() {
        _items = list;
        _loading = false;
        _error = null;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = 'Could not load products. Pull to retry.';
      });
    }
  }

  int get _activeFilterCount {
    var n = 0;
    if (_litres != null) n++;
    if (_priceMin != null || _priceMax != null) n++;
    if (_supplierId != null) n++;
    if (_lat != null && _lng != null) n++;
    return n;
  }

  Future<void> _openFilterSheet() async {
    final result = await showModalBottomSheet<_FilterResult>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => _FilterSheet(
        initialLitres: _litres,
        initialPriceMin: _priceMin,
        initialPriceMax: _priceMax,
        initialSupplierId: _supplierId,
        initialLat: _lat,
        initialLng: _lng,
        initialLocationLabel: _locationLabel,
        suppliers: _suppliers,
      ),
    );
    if (result == null) return;
    setState(() {
      _litres = result.litres;
      _priceMin = result.priceMin;
      _priceMax = result.priceMax;
      _supplierId = result.supplierId;
      _supplierName = result.supplierName;
      _lat = result.lat;
      _lng = result.lng;
      _locationLabel = result.locationLabel;
    });
    _load();
  }

  void _clearAllFilters() {
    setState(() {
      _litres = null;
      _priceMin = null;
      _priceMax = null;
      _supplierId = null;
      _supplierName = null;
      _lat = null;
      _lng = null;
      _locationLabel = null;
    });
    _load();
  }

  @override
  Widget build(BuildContext context) {
    final count = _activeFilterCount;
    return Scaffold(
      backgroundColor: const Color(0xFFF7F9FC),
      bottomNavigationBar: const ConsumerBottomNav(current: ConsumerTab.home),
      appBar: AppBar(
        title: const Text('All products'),
        backgroundColor: const Color(0xFF1976D2),
        foregroundColor: Colors.white,
        actions: [
          Stack(
            clipBehavior: Clip.none,
            children: [
              IconButton(
                icon: const Icon(Icons.tune),
                tooltip: 'Filters',
                onPressed: _openFilterSheet,
              ),
              if (count > 0)
                Positioned(
                  right: 4,
                  top: 6,
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                    decoration: const BoxDecoration(
                      color: Color(0xFFE53935),
                      shape: BoxShape.circle,
                    ),
                    constraints:
                        const BoxConstraints(minWidth: 16, minHeight: 16),
                    alignment: Alignment.center,
                    child: Text(
                      '$count',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
            ],
          ),
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _loading ? null : _load,
          ),
        ],
      ),
      body: Column(
        children: [
          if (count > 0) _ActiveFiltersBar(
            chips: _activeChips(),
            onClearAll: _clearAllFilters,
          ),
          Expanded(
            child: RefreshIndicator(
              onRefresh: _load,
              child: _loading
                  ? const Center(child: CircularProgressIndicator())
                  : _error != null
                      ? _ErrorBlock(message: _error!, onRetry: _load)
                      : _items.isEmpty
                          ? _EmptyBlock(hasFilters: count > 0, onClear: _clearAllFilters)
                          : GridView.builder(
                              padding: const EdgeInsets.all(12),
                              physics: const AlwaysScrollableScrollPhysics(),
                              gridDelegate:
                                  const SliverGridDelegateWithFixedCrossAxisCount(
                                crossAxisCount: 2,
                                mainAxisSpacing: 10,
                                crossAxisSpacing: 10,
                                childAspectRatio: 0.72,
                              ),
                              itemCount: _items.length,
                              itemBuilder: (_, i) => _ProductGridCard(product: _items[i]),
                            ),
            ),
          ),
        ],
      ),
    );
  }

  List<_ChipData> _activeChips() {
    final chips = <_ChipData>[];
    if (_litres != null) {
      chips.add(_ChipData(
        icon: Icons.local_drink,
        label: '${formatLitres(_litres!)}',
        onRemove: () {
          setState(() => _litres = null);
          _load();
        },
      ));
    }
    if (_priceMin != null || _priceMax != null) {
      String label;
      if (_priceMin != null && _priceMax != null) {
        label = 'KES ${_priceMin!.toStringAsFixed(0)}–${_priceMax!.toStringAsFixed(0)}';
      } else if (_priceMin != null) {
        label = '≥ KES ${_priceMin!.toStringAsFixed(0)}';
      } else {
        label = '≤ KES ${_priceMax!.toStringAsFixed(0)}';
      }
      chips.add(_ChipData(
        icon: Icons.payments,
        label: label,
        onRemove: () {
          setState(() {
            _priceMin = null;
            _priceMax = null;
          });
          _load();
        },
      ));
    }
    if (_supplierId != null) {
      chips.add(_ChipData(
        icon: Icons.storefront,
        label: _supplierName ?? 'Supplier',
        onRemove: () {
          setState(() {
            _supplierId = null;
            _supplierName = null;
          });
          _load();
        },
      ));
    }
    if (_lat != null && _lng != null) {
      chips.add(_ChipData(
        icon: Icons.place,
        label: _locationLabel ?? 'Near me',
        onRemove: () {
          setState(() {
            _lat = null;
            _lng = null;
            _locationLabel = null;
          });
          _load();
        },
      ));
    }
    return chips;
  }

}

// -------------------------------- chip bar --------------------------------

class _ChipData {
  const _ChipData({
    required this.icon,
    required this.label,
    required this.onRemove,
  });
  final IconData icon;
  final String label;
  final VoidCallback onRemove;
}

class _ActiveFiltersBar extends StatelessWidget {
  const _ActiveFiltersBar({required this.chips, required this.onClearAll});
  final List<_ChipData> chips;
  final VoidCallback onClearAll;

  @override
  Widget build(BuildContext context) {
    return Container(
      color: Colors.white,
      padding: const EdgeInsets.fromLTRB(12, 10, 8, 10),
      child: Row(
        children: [
          Expanded(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (final c in chips)
                    Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: InputChip(
                        avatar: Icon(c.icon, size: 14, color: const Color(0xFF1976D2)),
                        label: Text(c.label, style: const TextStyle(fontSize: 12)),
                        deleteIcon: const Icon(Icons.close, size: 16),
                        onDeleted: c.onRemove,
                        backgroundColor: const Color(0xFFE3F2FD),
                        side: BorderSide.none,
                        visualDensity: VisualDensity.compact,
                        materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                    ),
                ],
              ),
            ),
          ),
          TextButton(
            onPressed: onClearAll,
            style: TextButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              minimumSize: const Size(0, 32),
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            child: const Text('Clear all',
                style: TextStyle(fontSize: 12, color: Colors.redAccent)),
          ),
        ],
      ),
    );
  }
}

// -------------------------------- filter sheet --------------------------------

class _FilterResult {
  const _FilterResult({
    this.litres,
    this.priceMin,
    this.priceMax,
    this.supplierId,
    this.supplierName,
    this.lat,
    this.lng,
    this.locationLabel,
  });
  final double? litres;
  final double? priceMin;
  final double? priceMax;
  final int? supplierId;
  final String? supplierName;
  final double? lat;
  final double? lng;
  final String? locationLabel;
}

class _FilterSheet extends StatefulWidget {
  const _FilterSheet({
    required this.initialLitres,
    required this.initialPriceMin,
    required this.initialPriceMax,
    required this.initialSupplierId,
    required this.initialLat,
    required this.initialLng,
    required this.initialLocationLabel,
    required this.suppliers,
  });

  final double? initialLitres;
  final double? initialPriceMin;
  final double? initialPriceMax;
  final int? initialSupplierId;
  final double? initialLat;
  final double? initialLng;
  final String? initialLocationLabel;
  final List<RemoteSupplier> suppliers;

  @override
  State<_FilterSheet> createState() => _FilterSheetState();
}

class _FilterSheetState extends State<_FilterSheet> {
  static const List<double> _litresPresets = [
    0.5, 1, 5, 10, 20, 3000, 5000, 8000, 10000, 20000,
  ];

  double? _litres;
  late final TextEditingController _customLitres;
  late final TextEditingController _priceMin;
  late final TextEditingController _priceMax;
  int? _supplierId;
  double? _lat;
  double? _lng;
  String? _locationLabel;

  @override
  void initState() {
    super.initState();
    _litres = widget.initialLitres;
    _customLitres = TextEditingController(
      text: _litres != null && !_litresPresets.contains(_litres)
          ? '$_litres'
          : '',
    );
    _priceMin = TextEditingController(
      text: widget.initialPriceMin == null
          ? ''
          : widget.initialPriceMin!.toStringAsFixed(0),
    );
    _priceMax = TextEditingController(
      text: widget.initialPriceMax == null
          ? ''
          : widget.initialPriceMax!.toStringAsFixed(0),
    );
    _supplierId = widget.initialSupplierId;
    _lat = widget.initialLat;
    _lng = widget.initialLng;
    _locationLabel = widget.initialLocationLabel;
  }

  @override
  void dispose() {
    _customLitres.dispose();
    _priceMin.dispose();
    _priceMax.dispose();
    super.dispose();
  }

  Future<void> _pickLocation() async {
    final result = await Navigator.of(context).push<dynamic>(
      MaterialPageRoute(builder: (_) => const LocationPickerScreen()),
    );
    if (!mounted || result == null) return;
    setState(() {
      _lat = (result as dynamic).lat as double?;
      _lng = (result as dynamic).lng as double?;
      _locationLabel = (result as dynamic).address as String?;
    });
  }

  void _apply() {
    // Resolve litres — prefer the chip, otherwise custom input.
    var l = _litres;
    if (l == null && _customLitres.text.trim().isNotEmpty) {
      final v = double.tryParse(_customLitres.text.trim());
      if (v != null && v >= 0.01) l = v;
    }

    final pMin = double.tryParse(_priceMin.text.trim());
    final pMax = double.tryParse(_priceMax.text.trim());

    String? supplierName;
    if (_supplierId != null) {
      final match = widget.suppliers.firstWhere(
        (s) => s.id == _supplierId,
        orElse: () => const RemoteSupplier(
          id: 0,
          businessName: '',
          ratingAvg: 0,
          ratingCount: 0,
          completedOrders: 0,
          available: false,
          areaNames: [],
          branches: [],
        ),
      );
      if (match.id != 0) supplierName = match.businessName;
    }

    Navigator.of(context).pop(_FilterResult(
      litres: l,
      priceMin: pMin,
      priceMax: pMax,
      supplierId: _supplierId,
      supplierName: supplierName,
      lat: _lat,
      lng: _lng,
      locationLabel: _locationLabel,
    ));
  }

  void _resetAll() {
    setState(() {
      _litres = null;
      _customLitres.clear();
      _priceMin.clear();
      _priceMax.clear();
      _supplierId = null;
      _lat = null;
      _lng = null;
      _locationLabel = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final hasLocation = _lat != null && _lng != null;
    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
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
              const SizedBox(height: 10),
              Row(
                children: [
                  const Expanded(
                    child: Text('Filter products',
                        style: TextStyle(
                            fontWeight: FontWeight.bold, fontSize: 18)),
                  ),
                  TextButton(
                    onPressed: _resetAll,
                    child: const Text('Reset',
                        style: TextStyle(color: Colors.redAccent)),
                  ),
                ],
              ),
              const SizedBox(height: 4),

              // Litres
              _sectionTitle('Litres'),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  for (final l in _litresPresets)
                    ChoiceChip(
                      label: Text('${formatLitres(l)}'),
                      selected: _litres == l,
                      onSelected: (v) => setState(() {
                        _litres = v ? l : null;
                        if (v) _customLitres.clear();
                      }),
                    ),
                  SizedBox(
                    width: 120,
                    child: TextField(
                      controller: _customLitres,
                      keyboardType: TextInputType.number,
                      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                      decoration: const InputDecoration(
                        hintText: 'Custom',
                        isDense: true,
                        suffixText: 'L',
                        border: OutlineInputBorder(),
                      ),
                      onChanged: (_) => setState(() => _litres = null),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),

              // Price range
              _sectionTitle('Price (KES)'),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _priceMin,
                      keyboardType: TextInputType.number,
                      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                      decoration: const InputDecoration(
                        labelText: 'Min',
                        prefixText: 'KES ',
                        isDense: true,
                        border: OutlineInputBorder(),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  const Text('—'),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TextField(
                      controller: _priceMax,
                      keyboardType: TextInputType.number,
                      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                      decoration: const InputDecoration(
                        labelText: 'Max',
                        prefixText: 'KES ',
                        isDense: true,
                        border: OutlineInputBorder(),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),

              // Location
              _sectionTitle('Delivery location'),
              Material(
                color: Colors.grey.shade50,
                borderRadius: BorderRadius.circular(10),
                child: InkWell(
                  borderRadius: BorderRadius.circular(10),
                  onTap: _pickLocation,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 12, vertical: 12),
                    child: Row(
                      children: [
                        Icon(Icons.place,
                            color: hasLocation
                                ? const Color(0xFF00A651)
                                : Colors.grey.shade500),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                hasLocation
                                    ? (_locationLabel ?? 'Pinned on map')
                                    : 'Pin location (nearest-first)',
                                style: TextStyle(
                                    fontWeight: FontWeight.w600,
                                    fontSize: 13,
                                    color: hasLocation
                                        ? Colors.black87
                                        : Colors.grey.shade600),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              if (hasLocation)
                                Text(
                                  '${_lat!.toStringAsFixed(5)}, ${_lng!.toStringAsFixed(5)}',
                                  style: TextStyle(
                                      fontSize: 11,
                                      color: Colors.grey.shade500),
                                ),
                            ],
                          ),
                        ),
                        if (hasLocation)
                          IconButton(
                            icon: const Icon(Icons.close,
                                size: 18, color: Colors.redAccent),
                            onPressed: () => setState(() {
                              _lat = null;
                              _lng = null;
                              _locationLabel = null;
                            }),
                          )
                        else
                          const Icon(Icons.chevron_right,
                              color: Colors.grey),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 16),

              // Supplier
              _sectionTitle('Supplier'),
              DropdownButtonFormField<int?>(
                initialValue: _supplierId,
                isExpanded: true,
                decoration: const InputDecoration(
                  prefixIcon: Icon(Icons.storefront),
                  isDense: true,
                  border: OutlineInputBorder(),
                ),
                hint: const Text('Any supplier'),
                items: [
                  const DropdownMenuItem<int?>(
                    value: null,
                    child: Text('Any supplier'),
                  ),
                  for (final s in widget.suppliers)
                    DropdownMenuItem<int?>(
                      value: s.id,
                      child: Text(
                        s.businessName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                ],
                onChanged: (v) => setState(() => _supplierId = v),
              ),

              const SizedBox(height: 18),

              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => Navigator.of(context).pop(),
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size.fromHeight(46),
                      ),
                      child: const Text('Cancel'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: FilledButton(
                      onPressed: _apply,
                      style: FilledButton.styleFrom(
                        minimumSize: const Size.fromHeight(46),
                        backgroundColor: const Color(0xFF1976D2),
                      ),
                      child: const Text('Apply filters'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _sectionTitle(String t) => Padding(
        padding: const EdgeInsets.only(top: 6, bottom: 8),
        child: Text(
          t.toUpperCase(),
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.bold,
            color: Colors.grey.shade700,
            letterSpacing: 1.0,
          ),
        ),
      );

}

// -------------------------------- card --------------------------------

class _ProductGridCard extends StatelessWidget {
  const _ProductGridCard({required this.product});
  final RemoteProduct product;

  @override
  Widget build(BuildContext context) {
    return Material(
      elevation: 2,
      shadowColor: Colors.black.withValues(alpha: 0.10),
      borderRadius: BorderRadius.circular(16),
      color: Colors.white,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => openQuantitySheet(context, product),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AspectRatio(
              aspectRatio: 16 / 10,
              child: Stack(
                children: [
                  Positioned.fill(child: _Photo(product: product)),
                  if (product.supplierAvailable)
                    Positioned(
                      top: 8,
                      left: 8,
                      child: _Chip(
                        color: const Color(0xFF00A651),
                        icon: Icons.bolt,
                        label: 'Live',
                      ),
                    ),
                  if (product.distanceKm != null)
                    Positioned(
                      bottom: 8,
                      left: 8,
                      child: _Chip(
                        color: const Color(0xFF1976D2),
                        icon: Icons.near_me,
                        label: '${product.distanceKm!.toStringAsFixed(1)} km',
                      ),
                    ),
                  Positioned(
                    bottom: 8,
                    right: 8,
                    child: _Chip(
                      color: Colors.white,
                      darkText: true,
                      icon: Icons.local_drink,
                      label: 'KES ${product.priceKes.toStringAsFixed(0)}',
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 8, 10, 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    product.capacityLabel,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 13,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Row(
                    children: [
                      _MiniLogo(
                        url: product.supplierLogoUrl,
                        fallback: product.supplierName,
                      ),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text(
                          product.supplierName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                              fontSize: 11, fontWeight: FontWeight.w500),
                        ),
                      ),
                    ],
                  ),
                  if ((product.description ?? '').isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      product.description!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                          fontSize: 10, color: Colors.grey.shade600),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Photo extends StatelessWidget {
  const _Photo({required this.product});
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

  Widget _placeholder() => Container(
        color: Colors.blue.shade50,
        alignment: Alignment.center,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.local_drink, color: Color(0xFF1976D2), size: 36),
            const SizedBox(height: 2),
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

class _Chip extends StatelessWidget {
  const _Chip({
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
    final fg = darkText ? const Color(0xFF00A651) : Colors.white;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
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
          Icon(icon, size: 11, color: fg),
          const SizedBox(width: 2),
          Text(
            label,
            style: TextStyle(
              color: fg,
              fontSize: 10,
              fontWeight: FontWeight.bold,
              letterSpacing: 0.3,
            ),
          ),
        ],
      ),
    );
  }
}

class _MiniLogo extends StatelessWidget {
  const _MiniLogo({required this.url, required this.fallback});
  final String? url;
  final String fallback;

  @override
  Widget build(BuildContext context) {
    const size = 18.0;
    if (url != null && url!.isNotEmpty) {
      return ClipOval(
        child: Image.network(
          url!,
          width: size,
          height: size,
          fit: BoxFit.cover,
          errorBuilder: (_, _, _) => _initials(size),
        ),
      );
    }
    return _initials(size);
  }

  Widget _initials(double s) {
    final first =
        fallback.trim().isEmpty ? '?' : fallback.trim()[0].toUpperCase();
    return Container(
      width: s,
      height: s,
      alignment: Alignment.center,
      decoration: const BoxDecoration(
        color: Color(0xFF1976D2),
        shape: BoxShape.circle,
      ),
      child: Text(
        first,
        style: TextStyle(
          color: Colors.white,
          fontSize: s * 0.55,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }
}

class _EmptyBlock extends StatelessWidget {
  const _EmptyBlock({required this.hasFilters, required this.onClear});
  final bool hasFilters;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    return ListView(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(32, 80, 32, 32),
          child: Column(
            children: [
              Icon(
                hasFilters ? Icons.filter_alt_off : Icons.water_drop,
                size: 72,
                color: Colors.grey.shade300,
              ),
              const SizedBox(height: 8),
              Text(
                hasFilters ? 'No products match those filters' : 'No products yet',
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 4),
              Text(
                hasFilters
                    ? 'Try loosening a filter or clearing them all.'
                    : 'Suppliers haven’t published anything yet. Check back soon.',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.grey.shade600),
              ),
              if (hasFilters) ...[
                const SizedBox(height: 12),
                FilledButton.tonalIcon(
                  onPressed: onClear,
                  icon: const Icon(Icons.filter_alt_off),
                  label: const Text('Clear filters'),
                ),
              ],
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
