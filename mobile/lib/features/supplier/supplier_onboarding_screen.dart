import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/api/auth_api.dart';
import '../../core/api/supplier_api.dart';
import '../../core/mock/mock_store.dart';

class SupplierOnboardingScreen extends ConsumerStatefulWidget {
  const SupplierOnboardingScreen({super.key});

  @override
  ConsumerState<SupplierOnboardingScreen> createState() =>
      _SupplierOnboardingScreenState();
}

class _SupplierOnboardingScreenState
    extends ConsumerState<SupplierOnboardingScreen> {
  final _api = SupplierApi();

  late final TextEditingController _business;
  late final TextEditingController _idNumber;
  late final TextEditingController _tagline;
  late final TextEditingController _bio;

  // Backend reference data — loaded on init.
  List<Map<String, dynamic>> _remoteAreas = const [];
  List<Map<String, dynamic>> _remoteCapacities = const [];
  bool _loadingRefs = true;
  String? _refsError;

  final Set<int> _selectedAreas = {}; // DB ids
  final Map<int, TextEditingController> _prices = {}; // DB capacity id → KES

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
    _loadRefs();
  }

  Future<void> _loadRefs() async {
    try {
      final areas = await _api.fetchAreas();
      final capacities = await _api.fetchCapacities();
      if (!mounted) return;
      setState(() {
        _remoteAreas = areas;
        _remoteCapacities = capacities;
        for (final c in capacities) {
          final id = (c['id'] as num).toInt();
          _prices[id] = TextEditingController();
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
      // 1) Persist to backend DB.
      await _api.updateProfile(
        token: token,
        businessName: _business.text.trim(),
        idNumber: _idNumber.text.trim(),
        tagline: _tagline.text.trim().isEmpty ? null : _tagline.text.trim(),
        bio: _bio.text.trim().isEmpty ? null : _bio.text.trim(),
        areaIds: _selectedAreas.toList(),
        capacityPrices: _collectedPrices(),
      );

      // 2) Keep the local store in sync so the dashboard reflects the edit
      //    without needing a full refetch.
      store.updateSupplierProfile(
        businessName: _business.text.trim(),
        idNumber: _idNumber.text.trim(),
        areaIds: _selectedAreas,
        capacityPrices: _collectedPrices(),
      );
      if (firstTime) {
        store.payRegistration();
      }

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(firstTime
              ? 'You are live! Customers can now book you.'
              : 'Profile saved to the database.'),
          backgroundColor: const Color(0xFF00A651),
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
    final supplier = store.supplierForUser(store.currentUser!.id);
    final firstTime = supplier == null || supplier.registrationPaidAt == null;

    return Scaffold(
      backgroundColor: const Color(0xFFF7F9FC),
      appBar: AppBar(
        title: Text(firstTime ? 'Supplier registration' : 'Edit profile'),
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
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.cloud_off, size: 48, color: Colors.red),
                        const SizedBox(height: 8),
                        Text(_refsError!, textAlign: TextAlign.center),
                        const SizedBox(height: 12),
                        FilledButton.icon(
                          icon: const Icon(Icons.refresh),
                          label: const Text('Retry'),
                          onPressed: () {
                            setState(() {
                              _loadingRefs = true;
                              _refsError = null;
                            });
                            _loadRefs();
                          },
                        ),
                      ],
                    ),
                  ),
                )
              : AbsorbPointer(
                  absorbing: _busy,
                  child: ListView(
                    padding: const EdgeInsets.all(16),
                    children: [
                      if (firstTime) const _WelcomeCard(),
                      const SizedBox(height: 12),
                      _section(
                        'Business info',
                        child: Column(
                          children: [
                            TextField(
                              controller: _business,
                              textCapitalization: TextCapitalization.words,
                              decoration: const InputDecoration(
                                labelText: 'Business name',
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
                            const SizedBox(height: 12),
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
                          ],
                        ),
                      ),
                      _section(
                        'Areas you serve',
                        subtitle:
                            'Consumers in these areas will see your business when they search.',
                        child: Wrap(
                          spacing: 8,
                          runSpacing: 4,
                          children: _remoteAreas.map((a) {
                            final id = (a['id'] as num).toInt();
                            final name = a['name'] as String? ?? '—';
                            final region = a['region'] as String? ?? '';
                            return FilterChip(
                              avatar: const Icon(Icons.place, size: 16),
                              label: Text(region.isEmpty ? name : '$name · $region'),
                              selected: _selectedAreas.contains(id),
                              onSelected: (v) => setState(() {
                                if (v) {
                                  _selectedAreas.add(id);
                                } else {
                                  _selectedAreas.remove(id);
                                }
                              }),
                            );
                          }).toList(),
                        ),
                      ),
                      _section(
                        'Capacities & prices',
                        subtitle:
                            'Set a price in KES for each tank size you can deliver. Leave blank for any you do not offer.',
                        child: Column(
                          children: _remoteCapacities.map((c) {
                            final id = (c['id'] as num).toInt();
                            final label = c['label'] as String? ??
                                '${c['litres']} L';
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
                                    child: const Icon(Icons.local_drink,
                                        color: Colors.blue),
                                  ),
                                  const SizedBox(width: 10),
                                  SizedBox(width: 110, child: Text(label)),
                                  Expanded(
                                    child: TextField(
                                      controller: _prices[id],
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
                        ),
                      ),
                      const SizedBox(height: 16),
                      FilledButton.icon(
                        style: FilledButton.styleFrom(
                          backgroundColor: firstTime
                              ? const Color(0xFF00A651)
                              : null,
                          minimumSize: const Size.fromHeight(54),
                        ),
                        icon: _busy
                            ? const SizedBox(
                                height: 18,
                                width: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : Icon(firstTime ? Icons.rocket_launch : Icons.save),
                        label: Text(firstTime
                            ? (_busy ? 'Activating…' : 'Activate my account')
                            : (_busy ? 'Saving…' : 'Save profile')),
                        onPressed: _busy ? null : () => _submit(firstTime: firstTime),
                      ),
                      const SizedBox(height: 8),
                      if (firstTime)
                        Text(
                          'Registration is free. Your account goes live as soon as you save your profile.',
                          style: TextStyle(
                              color: Colors.grey.shade700, fontSize: 12),
                          textAlign: TextAlign.center,
                        ),
                      const SizedBox(height: 24),
                    ],
                  ),
                ),
    );
  }

  Widget _section(String title, {String? subtitle, required Widget child}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Material(
        color: Colors.white,
        elevation: 1,
        borderRadius: BorderRadius.circular(14),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title,
                  style: const TextStyle(
                      fontSize: 16, fontWeight: FontWeight.bold)),
              if (subtitle != null) ...[
                const SizedBox(height: 4),
                Text(subtitle,
                    style: TextStyle(color: Colors.grey.shade700, fontSize: 12)),
              ],
              const SizedBox(height: 12),
              child,
            ],
          ),
        ),
      ),
    );
  }
}

class _WelcomeCard extends StatelessWidget {
  const _WelcomeCard();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF1976D2), Color(0xFF42A5F5)],
        ),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Icon(Icons.local_shipping, color: Colors.white),
              ),
              const SizedBox(width: 10),
              const Text(
                'Welcome to WaterPlug!',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          const Text(
            'Fill in your details to register as a supplier. '
            'You go live and start receiving orders as soon as you save '
            'your profile.',
            style: TextStyle(color: Colors.white, fontSize: 13, height: 1.4),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              _pill('Free to join'),
              const SizedBox(width: 8),
              _pill('Instant activation'),
              const SizedBox(width: 8),
              _pill('No upfront cost'),
            ],
          ),
        ],
      ),
    );
  }

  Widget _pill(String text) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.2),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(text,
          style: const TextStyle(color: Colors.white, fontSize: 11)),
    );
  }
}
