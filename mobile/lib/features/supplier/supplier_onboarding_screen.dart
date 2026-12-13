import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/api/auth_api.dart';
import '../../core/api/supplier_api.dart';
import '../../core/mock/mock_store.dart';
import '../../core/mock/models.dart';
import '../auth/location_picker_screen.dart';

const _brandGreen = Color(0xFF00A651);

class SupplierOnboardingScreen extends ConsumerStatefulWidget {
  const SupplierOnboardingScreen({super.key});

  @override
  ConsumerState<SupplierOnboardingScreen> createState() =>
      _SupplierOnboardingScreenState();
}

class _SupplierOnboardingScreenState
    extends ConsumerState<SupplierOnboardingScreen> {
  final _api = SupplierApi();
  final _picker = ImagePicker();

  late final TextEditingController _business;
  late final TextEditingController _idNumber;
  late final TextEditingController _tagline;
  late final TextEditingController _bio;

  // Backend reference data — loaded on init.
  List<Map<String, dynamic>> _remoteAreas = const [];
  List<Map<String, dynamic>> _remoteCapacities = const [];
  bool _loadingRefs = true;
  String? _refsError;

  final Set<int> _selectedAreas = {};
  final Map<int, TextEditingController> _prices = {};
  final List<SupplierBranch> _branches = [];
  String? _logoPath;

  bool _busy = false;

  @override
  void initState() {
    super.initState();
    final store = ref.read(mockStoreProvider);
    final s = store.supplierForUser(store.currentUser!.id);
    _business = TextEditingController(text: s?.businessName ?? '');
    _idNumber = TextEditingController(text: s?.idNumber ?? '');
    _tagline = TextEditingController(text: s?.tagline ?? '');
    _bio = TextEditingController();
    if (s != null) {
      _selectedAreas.addAll(s.areaIds);
      _logoPath = s.logoPath;
      _branches.addAll(s.branches.map((b) => SupplierBranch(
            label: b.label,
            address: b.address,
            lat: b.lat,
            lng: b.lng,
          )));
    }
    _loadRefs(s);
  }

  Future<void> _loadRefs(MockSupplier? existing) async {
    try {
      final areas = await _api.fetchAreas();
      final capacities = await _api.fetchCapacities();
      if (!mounted) return;
      setState(() {
        _remoteAreas = areas;
        _remoteCapacities = capacities;
        for (final c in capacities) {
          final id = (c['id'] as num).toInt();
          final existingPrice = existing?.capacityPrices[id];
          _prices[id] = TextEditingController(
            text: existingPrice == null ? '' : existingPrice.toStringAsFixed(0),
          );
        }
        _loadingRefs = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loadingRefs = false;
        _refsError = 'Could not load areas/capacities: $e';
      });
    }
  }

  @override
  void dispose() {
    _business.dispose();
    _idNumber.dispose();
    _tagline.dispose();
    _bio.dispose();
    for (final c in _prices.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _addBranch() async {
    final result = await Navigator.of(context).push<SupplierBranch>(
      MaterialPageRoute(builder: (_) => const LocationPickerScreen()),
    );
    if (result != null) setState(() => _branches.add(result));
  }

  Future<void> _editBranch(int index) async {
    final result = await Navigator.of(context).push<SupplierBranch>(
      MaterialPageRoute(
        builder: (_) => LocationPickerScreen(initial: _branches[index]),
      ),
    );
    if (result != null) setState(() => _branches[index] = result);
  }

  void _removeBranch(int index) {
    setState(() => _branches.removeAt(index));
  }

  Future<void> _pickLogo(ImageSource source) async {
    try {
      final picked = await _picker.pickImage(
        source: source,
        maxWidth: 800,
        maxHeight: 800,
        imageQuality: 85,
      );
      if (picked == null) return;
      setState(() => _logoPath = picked.path);
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not open image picker: $e')),
      );
    }
  }

  void _showLogoSheet() {
    showModalBottomSheet<void>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.photo_library),
              title: const Text('Choose from gallery'),
              onTap: () {
                Navigator.pop(ctx);
                _pickLogo(ImageSource.gallery);
              },
            ),
            ListTile(
              leading: const Icon(Icons.photo_camera),
              title: const Text('Take a photo'),
              onTap: () {
                Navigator.pop(ctx);
                _pickLogo(ImageSource.camera);
              },
            ),
            if (_logoPath != null)
              ListTile(
                leading: const Icon(Icons.delete, color: Colors.red),
                title: const Text('Remove logo',
                    style: TextStyle(color: Colors.red)),
                onTap: () {
                  Navigator.pop(ctx);
                  setState(() => _logoPath = null);
                },
              ),
          ],
        ),
      ),
    );
  }

  Map<int, double> _collectedPrices() {
    final out = <int, double>{};
    for (final e in _prices.entries) {
      final v = double.tryParse(e.value.text.trim());
      if (v != null && v > 0) out[e.key] = v;
    }
    return out;
  }

  String? _validate() {
    if (_business.text.trim().isEmpty) return 'Business name is required';
    if (_idNumber.text.trim().isEmpty) return 'ID / business reg no is required';
    if (_branches.isEmpty) return 'Pin at least one branch on the map';
    if (_selectedAreas.isEmpty) return 'Pick at least one area you serve';
    if (_collectedPrices().isEmpty) return 'Set a price for at least one capacity';
    return null;
  }

  Future<void> _submit({required bool firstTime}) async {
    final error = _validate();
    if (error != null) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(error)));
      return;
    }

    final store = ref.read(mockStoreProvider);
    final token = store.authToken;
    if (token == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('You are not signed in on the server. Please sign in again.'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    setState(() => _busy = true);
    try {
      final branchesPayload = _branches
          .map((b) => {
                'label': b.label,
                'address': b.address,
                'lat': b.lat,
                'lng': b.lng,
              })
          .toList();

      await _api.updateProfile(
        token: token,
        businessName: _business.text.trim(),
        idNumber: _idNumber.text.trim(),
        tagline: _tagline.text.trim().isEmpty ? null : _tagline.text.trim(),
        bio: _bio.text.trim().isEmpty ? null : _bio.text.trim(),
        areaIds: _selectedAreas.toList(),
        capacityPrices: _collectedPrices(),
        branches: branchesPayload,
        logoPath: _isRemoteLogo(_logoPath) ? null : _logoPath,
      );

      store.updateSupplierProfile(
        businessName: _business.text.trim(),
        idNumber: _idNumber.text.trim(),
        areaIds: _selectedAreas,
        capacityPrices: _collectedPrices(),
      );
      if (firstTime) store.payRegistration();

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(firstTime
              ? 'You are live! Customers can now book you.'
              : 'Profile saved.'),
          backgroundColor: _brandGreen,
        ),
      );
      if (firstTime) {
        context.go('/supplier');
      } else if (Navigator.of(context).canPop()) {
        Navigator.of(context).pop();
      }
    } on AuthApiException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message), backgroundColor: Colors.red),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not save: $e'), backgroundColor: Colors.red),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  bool _isRemoteLogo(String? p) =>
      p != null && (p.startsWith('http://') || p.startsWith('https://'));

  @override
  Widget build(BuildContext context) {
    final store = ref.watch(mockStoreProvider);
    final supplier = store.supplierForUser(store.currentUser!.id);
    final firstTime = supplier == null || supplier.registrationPaidAt == null;

    return Scaffold(
      appBar: AppBar(
        title: Text(firstTime ? 'Complete your profile' : 'Edit profile'),
        backgroundColor: _brandGreen,
        foregroundColor: Colors.white,
        automaticallyImplyLeading: !firstTime,
        actions: [
          if (firstTime)
            IconButton(
              tooltip: 'Sign out',
              icon: const Icon(Icons.logout),
              onPressed: () {
                ref.read(mockStoreProvider).signOut();
                context.go('/');
              },
            ),
        ],
      ),
      body: _loadingRefs
          ? const Center(child: CircularProgressIndicator())
          : _refsError != null
              ? _ErrorBlock(
                  message: _refsError!,
                  onRetry: () {
                    setState(() {
                      _loadingRefs = true;
                      _refsError = null;
                    });
                    _loadRefs(supplier);
                  },
                )
              : AbsorbPointer(
                  absorbing: _busy,
                  child: SafeArea(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const Icon(Icons.local_shipping,
                              size: 56, color: _brandGreen),
                          const SizedBox(height: 12),
                          Text(
                            firstTime
                                ? 'Finish setting up your business'
                                : 'Edit your business details',
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                                fontSize: 22, fontWeight: FontWeight.bold),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            firstTime
                                ? 'Add your logo, branches, and prices so customers can find and book you.'
                                : 'Update your logo, branches, areas, or prices. Changes go live immediately.',
                            textAlign: TextAlign.center,
                            style: const TextStyle(color: Colors.grey),
                          ),
                          const SizedBox(height: 24),
                          _label('Business'),
                          _LogoPicker(
                            logoPath: _logoPath,
                            onTap: _showLogoSheet,
                          ),
                          const SizedBox(height: 12),
                          TextField(
                            controller: _business,
                            textCapitalization: TextCapitalization.words,
                            decoration: const InputDecoration(
                              labelText: 'Business / company name',
                              hintText: 'e.g. Juma Water Bowsers',
                              prefixIcon: Icon(Icons.business),
                              border: OutlineInputBorder(),
                            ),
                          ),
                          const SizedBox(height: 12),
                          TextField(
                            controller: _idNumber,
                            decoration: const InputDecoration(
                              labelText: 'ID / Business reg no',
                              prefixIcon: Icon(Icons.badge),
                              border: OutlineInputBorder(),
                            ),
                          ),
                          const SizedBox(height: 12),
                          TextField(
                            controller: _tagline,
                            maxLength: 160,
                            decoration: const InputDecoration(
                              labelText: 'Tagline (optional)',
                              hintText: 'One-line pitch shown on your card',
                              prefixIcon: Icon(Icons.campaign),
                              border: OutlineInputBorder(),
                            ),
                          ),
                          const SizedBox(height: 4),
                          TextField(
                            controller: _bio,
                            maxLines: 3,
                            maxLength: 2000,
                            decoration: const InputDecoration(
                              labelText: 'About your business (optional)',
                              alignLabelWithHint: true,
                              prefixIcon: Icon(Icons.info_outline),
                              border: OutlineInputBorder(),
                            ),
                          ),
                          const SizedBox(height: 20),
                          _label('Branches / service locations'),
                          _BranchesList(
                            branches: _branches,
                            onAdd: _addBranch,
                            onEdit: _editBranch,
                            onRemove: _removeBranch,
                          ),
                          const SizedBox(height: 20),
                          _label('Areas you serve'),
                          _AreasPicker(
                            areas: _remoteAreas,
                            selected: _selectedAreas,
                            onToggle: (id, v) => setState(() {
                              if (v) {
                                _selectedAreas.add(id);
                              } else {
                                _selectedAreas.remove(id);
                              }
                            }),
                          ),
                          const SizedBox(height: 20),
                          _label('Capacities & prices'),
                          _CapacitiesEditor(
                            capacities: _remoteCapacities,
                            controllers: _prices,
                          ),
                          const SizedBox(height: 20),
                          FilledButton.icon(
                            style: FilledButton.styleFrom(
                              minimumSize: const Size.fromHeight(54),
                              backgroundColor: _brandGreen,
                            ),
                            icon: _busy
                                ? const SizedBox(
                                    width: 18,
                                    height: 18,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: Colors.white,
                                    ),
                                  )
                                : Icon(firstTime
                                    ? Icons.rocket_launch
                                    : Icons.save),
                            label: Text(firstTime
                                ? (_busy ? 'Activating…' : 'Activate my account')
                                : (_busy ? 'Saving…' : 'Save profile')),
                            onPressed:
                                _busy ? null : () => _submit(firstTime: firstTime),
                          ),
                          const SizedBox(height: 8),
                          if (firstTime)
                            Text(
                              'Registration is free. Your account goes live as soon as you save.',
                              style: TextStyle(
                                  color: Colors.grey.shade700, fontSize: 12),
                              textAlign: TextAlign.center,
                            ),
                          const SizedBox(height: 24),
                        ],
                      ),
                    ),
                  ),
                ),
    );
  }

  Widget _label(String title) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Text(
          title,
          style: const TextStyle(
            fontWeight: FontWeight.bold,
            color: Colors.grey,
            letterSpacing: 0.4,
          ),
        ),
      );
}

class _AreasPicker extends StatelessWidget {
  const _AreasPicker({
    required this.areas,
    required this.selected,
    required this.onToggle,
  });
  final List<Map<String, dynamic>> areas;
  final Set<int> selected;
  final void Function(int id, bool v) onToggle;

  @override
  Widget build(BuildContext context) {
    if (areas.isEmpty) {
      return const Text('No areas defined yet.',
          style: TextStyle(color: Colors.grey));
    }
    return Wrap(
      spacing: 8,
      runSpacing: 4,
      children: areas.map((a) {
        final id = (a['id'] as num).toInt();
        final name = a['name'] as String? ?? '—';
        final region = a['region'] as String? ?? '';
        return FilterChip(
          avatar: const Icon(Icons.place, size: 16),
          label: Text(region.isEmpty ? name : '$name · $region'),
          selected: selected.contains(id),
          onSelected: (v) => onToggle(id, v),
        );
      }).toList(),
    );
  }
}

class _CapacitiesEditor extends StatelessWidget {
  const _CapacitiesEditor({
    required this.capacities,
    required this.controllers,
  });
  final List<Map<String, dynamic>> capacities;
  final Map<int, TextEditingController> controllers;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: capacities.map((c) {
        final id = (c['id'] as num).toInt();
        final label = c['label'] as String? ?? '${c['litres']} L';
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: Colors.blue.shade50,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Icon(Icons.local_drink, color: Colors.blue),
              ),
              const SizedBox(width: 10),
              SizedBox(width: 110, child: Text(label)),
              Expanded(
                child: TextField(
                  controller: controllers[id],
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    prefixText: 'KES ',
                    hintText: 'Price per tank',
                    border: OutlineInputBorder(),
                  ),
                ),
              ),
            ],
          ),
        );
      }).toList(),
    );
  }
}

class _BranchesList extends StatelessWidget {
  const _BranchesList({
    required this.branches,
    required this.onAdd,
    required this.onEdit,
    required this.onRemove,
  });

  final List<SupplierBranch> branches;
  final VoidCallback onAdd;
  final void Function(int index) onEdit;
  final void Function(int index) onRemove;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (branches.isEmpty)
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              border: Border.all(color: Colors.grey.shade300),
              borderRadius: BorderRadius.circular(12),
              color: Colors.grey.shade50,
            ),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: _brandGreen.withValues(alpha: 0.1),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.map, color: _brandGreen),
                ),
                const SizedBox(width: 12),
                const Expanded(
                  child: Text(
                    'Pin at least one branch on the map. Add more for each location you operate from.',
                    style: TextStyle(fontSize: 12),
                  ),
                ),
              ],
            ),
          )
        else ...[
          for (var i = 0; i < branches.length; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Material(
                color: Colors.white,
                elevation: 1,
                borderRadius: BorderRadius.circular(12),
                child: InkWell(
                  borderRadius: BorderRadius.circular(12),
                  onTap: () => onEdit(i),
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: _brandGreen.withValues(alpha: 0.1),
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(Icons.location_on,
                              color: _brandGreen, size: 20),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                branches[i].label,
                                style: const TextStyle(
                                    fontWeight: FontWeight.bold),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                branches[i].address,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                    fontSize: 12,
                                    color: Colors.grey.shade700),
                              ),
                              Text(
                                '${branches[i].lat.toStringAsFixed(5)}, ${branches[i].lng.toStringAsFixed(5)}',
                                style: TextStyle(
                                    fontSize: 10,
                                    color: Colors.grey.shade500),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.delete_outline,
                              color: Colors.red),
                          tooltip: 'Remove',
                          onPressed: () => onRemove(i),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
        ],
        const SizedBox(height: 4),
        OutlinedButton.icon(
          style: OutlinedButton.styleFrom(
            minimumSize: const Size.fromHeight(46),
            foregroundColor: _brandGreen,
            side: const BorderSide(color: _brandGreen),
          ),
          icon: const Icon(Icons.add_location_alt),
          label: Text(branches.isEmpty
              ? 'Pick location on map'
              : 'Add another branch'),
          onPressed: onAdd,
        ),
      ],
    );
  }
}

class _LogoPicker extends StatelessWidget {
  const _LogoPicker({required this.logoPath, required this.onTap});

  final String? logoPath;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final hasLogo = logoPath != null && logoPath!.isNotEmpty;
    final isRemote = hasLogo &&
        (logoPath!.startsWith('http://') || logoPath!.startsWith('https://'));
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          border: Border.all(color: Colors.grey.shade400),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          children: [
            Container(
              width: 72,
              height: 72,
              decoration: BoxDecoration(
                color: _brandGreen.withValues(alpha: 0.08),
                shape: BoxShape.circle,
                border: Border.all(color: _brandGreen, width: 1.5),
              ),
              clipBehavior: Clip.antiAlias,
              child: !hasLogo
                  ? const Icon(Icons.add_a_photo,
                      color: _brandGreen, size: 28)
                  : isRemote
                      ? Image.network(logoPath!, fit: BoxFit.cover)
                      : Image.file(File(logoPath!), fit: BoxFit.cover),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    hasLogo ? 'Business logo' : 'Upload a business logo',
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    hasLogo
                        ? 'Tap to change or remove'
                        : 'Shown on your profile and listings. Optional but recommended.',
                    style:
                        TextStyle(fontSize: 12, color: Colors.grey.shade700),
                  ),
                ],
              ),
            ),
            Icon(hasLogo ? Icons.edit : Icons.chevron_right,
                color: _brandGreen),
          ],
        ),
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
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.cloud_off, size: 48, color: Colors.red),
            const SizedBox(height: 8),
            Text(message, textAlign: TextAlign.center),
            const SizedBox(height: 12),
            FilledButton.icon(
              icon: const Icon(Icons.refresh),
              label: const Text('Retry'),
              onPressed: onRetry,
            ),
          ],
        ),
      ),
    );
  }
}
