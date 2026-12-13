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

/// First-time supplier profile setup AND later edit-profile.
/// Visually mirrors [RegisterSupplierScreen] so the two flows feel identical.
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

  final _name = TextEditingController();
  final _phone = TextEditingController();
  final _business = TextEditingController();
  final _idNumber = TextEditingController();
  final _tagline = TextEditingController();
  final _bio = TextEditingController();

  List<Map<String, dynamic>> _remoteAreas = const [];
  List<Map<String, dynamic>> _remoteCapacities = const [];
  bool _loading = true;
  String? _loadError;

  final Set<int> _selectedAreas = {};
  final Map<int, TextEditingController> _prices = {};
  final List<SupplierBranch> _branches = [];
  String? _logoPath;        // local path when user picks a new file
  String? _remoteLogoUrl;   // remote URL rendered until replaced

  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _loadEverything();
  }

  Future<void> _loadEverything() async {
    final store = ref.read(mockStoreProvider);
    final user = store.currentUser;
    final token = store.authToken;

    _name.text = user?.name ?? '';
    _phone.text = user?.phone ?? '';

    try {
      final areas = await _api.fetchAreas();
      final capacities = await _api.fetchCapacities();

      Map<String, dynamic>? profile;
      if (token != null) {
        try {
          final res = await _api.fetchProfile(token: token);
          profile = res['supplier'] as Map<String, dynamic>?;
        } catch (_) {
          // Fall back to mock-store cache if the server call fails.
        }
      }

      if (!mounted) return;

      final cached = store.supplierForUser(user?.id ?? -1);
      setState(() {
        _remoteAreas = areas;
        _remoteCapacities = capacities;

        _business.text = (profile?['business_name'] as String?) ??
            cached?.businessName ?? '';
        _idNumber.text = (profile?['id_number'] as String?) ??
            cached?.idNumber ?? '';
        _tagline.text = (profile?['tagline'] as String?) ??
            cached?.tagline ?? '';
        _bio.text = (profile?['bio'] as String?) ?? '';

        _remoteLogoUrl = profile?['profile_photo_url'] as String? ??
            profile?['logo_url'] as String?;
        if (_remoteLogoUrl == null) {
          final rawPath = profile?['profile_photo'] as String?;
          if (rawPath != null && rawPath.isNotEmpty) {
            _remoteLogoUrl = _storageUrlFor(rawPath);
          }
        }
        _logoPath = cached?.logoPath; // may be a local picked path

        _selectedAreas
          ..clear()
          ..addAll(((profile?['areas'] as List?) ?? const [])
              .map((a) => (a as Map)['id'] as int));
        if (_selectedAreas.isEmpty && cached != null) {
          _selectedAreas.addAll(cached.areaIds);
        }

        final serverPrices = <int, double>{};
        for (final c in (profile?['capacities'] as List? ?? const [])) {
          final m = c as Map;
          final id = (m['id'] as num).toInt();
          final pivot = m['pivot'] as Map?;
          final price = pivot == null
              ? null
              : double.tryParse('${pivot['price_kes']}');
          if (price != null) serverPrices[id] = price;
        }

        for (final c in capacities) {
          final id = (c['id'] as num).toInt();
          final p = serverPrices[id] ?? cached?.capacityPrices[id];
          _prices[id] = TextEditingController(
            text: p == null ? '' : p.toStringAsFixed(0),
          );
        }

        _branches
          ..clear()
          ..addAll(((profile?['branches'] as List?) ?? const [])
              .map((b) => SupplierBranch(
                    label: (b as Map)['label'] as String? ?? 'Branch',
                    address: b['address'] as String? ?? '',
                    lat: ((b['lat'] as num?) ?? 0).toDouble(),
                    lng: ((b['lng'] as num?) ?? 0).toDouble(),
                  )));
        if (_branches.isEmpty && cached != null) {
          _branches.addAll(cached.branches.map((b) => SupplierBranch(
                label: b.label,
                address: b.address,
                lat: b.lat,
                lng: b.lng,
              )));
        }

        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _loadError = 'Could not load profile: $e';
      });
    }
  }

  String _storageUrlFor(String path) {
    // /storage/<path> relative to the API base URL.
    final base = _api.storageBaseUrl;
    return '$base/storage/$path';
  }

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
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
      setState(() {
        _logoPath = picked.path;
        _remoteLogoUrl = null;
      });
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
            if (_logoPath != null || _remoteLogoUrl != null)
              ListTile(
                leading: const Icon(Icons.delete, color: Colors.red),
                title: const Text('Remove logo',
                    style: TextStyle(color: Colors.red)),
                onTap: () {
                  Navigator.pop(ctx);
                  setState(() {
                    _logoPath = null;
                    _remoteLogoUrl = null;
                  });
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

      final newLogo = (_logoPath != null &&
              !_logoPath!.startsWith('http://') &&
              !_logoPath!.startsWith('https://'))
          ? _logoPath
          : null;

      await _api.updateProfile(
        token: token,
        businessName: _business.text.trim(),
        idNumber: _idNumber.text.trim(),
        tagline: _tagline.text.trim().isEmpty ? null : _tagline.text.trim(),
        bio: _bio.text.trim().isEmpty ? null : _bio.text.trim(),
        areaIds: _selectedAreas.toList(),
        capacityPrices: _collectedPrices(),
        branches: branchesPayload,
        logoPath: newLogo,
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

  @override
  Widget build(BuildContext context) {
    final store = ref.watch(mockStoreProvider);
    final supplier = store.supplierForUser(store.currentUser?.id ?? -1);
    final firstTime = supplier == null || supplier.registrationPaidAt == null;

    return Scaffold(
      appBar: AppBar(
        title: Text(firstTime ? 'Register as supplier' : 'Edit profile'),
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
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _loadError != null
              ? _ErrorBlock(
                  message: _loadError!,
                  onRetry: () {
                    setState(() {
                      _loading = true;
                      _loadError = null;
                    });
                    _loadEverything();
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
                                ? 'Join as a water supplier'
                                : 'Edit your business',
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                                fontSize: 22, fontWeight: FontWeight.bold),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            firstTime
                                ? 'Register your bowser or tanker and start receiving orders.'
                                : 'Update your details, logo, branches, areas and prices.',
                            textAlign: TextAlign.center,
                            style: const TextStyle(color: Colors.grey),
                          ),
                          const SizedBox(height: 24),

                          // --- Your details ---
                          _section('Your details'),
                          TextField(
                            controller: _name,
                            readOnly: true,
                            textCapitalization: TextCapitalization.words,
                            decoration: const InputDecoration(
                              labelText: 'Your full name',
                              prefixIcon: Icon(Icons.person),
                              border: OutlineInputBorder(),
                            ),
                          ),
                          const SizedBox(height: 12),
                          TextField(
                            controller: _phone,
                            readOnly: true,
                            keyboardType: TextInputType.phone,
                            decoration: const InputDecoration(
                              labelText: 'Phone number',
                              prefixIcon: Icon(Icons.phone),
                              border: OutlineInputBorder(),
                            ),
                          ),
                          const SizedBox(height: 12),
                          TextField(
                            controller: _idNumber,
                            keyboardType: TextInputType.number,
                            decoration: const InputDecoration(
                              labelText: 'National ID / Passport number',
                              prefixIcon: Icon(Icons.badge),
                              border: OutlineInputBorder(),
                            ),
                          ),
                          const SizedBox(height: 20),

                          // --- Business ---
                          _section('Business'),
                          _LogoPicker(
                            localPath: _logoPath,
                            remoteUrl: _remoteLogoUrl,
                            onTap: _showLogoSheet,
                          ),
                          const SizedBox(height: 12),
                          TextField(
                            controller: _business,
                            textCapitalization: TextCapitalization.words,
                            decoration: const InputDecoration(
                              labelText: 'Business / company name',
                              prefixIcon: Icon(Icons.business),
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

                          // --- Branches ---
                          _section('Branches / service locations'),
                          _BranchesList(
                            branches: _branches,
                            onAdd: _addBranch,
                            onEdit: _editBranch,
                            onRemove: _removeBranch,
                          ),
                          const SizedBox(height: 20),

                          // --- Areas ---
                          _section('Areas you serve'),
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

                          // --- Capacities & prices ---
                          _section('Capacities & prices'),
                          _CapacitiesEditor(
                            capacities: _remoteCapacities,
                            controllers: _prices,
                          ),
                          const SizedBox(height: 24),

                          FilledButton.icon(
                            style: FilledButton.styleFrom(
                              minimumSize: const Size.fromHeight(50),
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
                                    ? Icons.check
                                    : Icons.save),
                            label: Text(firstTime
                                ? (_busy ? 'Activating…' : 'Create supplier account')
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

  Widget _section(String title) => Padding(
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
  const _LogoPicker({
    required this.localPath,
    required this.remoteUrl,
    required this.onTap,
  });

  final String? localPath;
  final String? remoteUrl;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final hasLogo =
        (localPath != null && localPath!.isNotEmpty) ||
            (remoteUrl != null && remoteUrl!.isNotEmpty);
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
              child: localPath != null && localPath!.isNotEmpty
                  ? Image.file(File(localPath!), fit: BoxFit.cover)
                  : (remoteUrl != null && remoteUrl!.isNotEmpty)
                      ? Image.network(
                          remoteUrl!,
                          fit: BoxFit.cover,
                          errorBuilder: (_, _, _) => const Icon(
                              Icons.add_a_photo,
                              color: _brandGreen,
                              size: 28),
                        )
                      : const Icon(Icons.add_a_photo,
                          color: _brandGreen, size: 28),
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
