import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/api/auth_api.dart';
import '../../core/api/directory_api.dart' show formatLitres;
import '../../core/api/supplier_api.dart';
import '../../core/mock/mock_store.dart';

/// Shown right after supplier registration. The supplier adds the tank sizes
/// they offer — each entry has: capacity (dropdown or custom), photo, amount,
/// optional description. A single "Save" call persists everything to the DB.
class ProductsSetupScreen extends ConsumerStatefulWidget {
  const ProductsSetupScreen({super.key});

  @override
  ConsumerState<ProductsSetupScreen> createState() => _ProductsSetupScreenState();
}

/// Local, draft representation of one capacity entry the user is composing.
class _Draft {
  int? capacityId;        // null when the user picked "custom"
  double? customLitres;
  String? customLabel;
  double? priceKes;
  String? description;

  /// Local file path chosen with image_picker. Null if the user hasn't
  /// picked a new photo in this session.
  String? photoPath;

  /// Opaque server path returned by GET /api/supplier/capacities — passed
  /// back as `existing_photo` on save so the backend keeps the previous
  /// upload when the user didn't pick a new one.
  String? existingPhotoPath;

  /// Full URL for rendering an already-uploaded photo. Null when there
  /// isn't one.
  String? remotePhotoUrl;

  /// Capacity label captured from the server (used when the row refers to
  /// a capacity the local master list doesn't yet have, e.g. a custom one
  /// the supplier created on a previous session).
  String? serverLabel;
  int? serverLitres;

  String display(List<Map<String, dynamic>> master) {
    if (capacityId != null) {
      final match = master.firstWhere(
        (c) => (c['id'] as num).toInt() == capacityId,
        orElse: () => const {},
      );
      final label = match['label'] as String? ?? serverLabel;
      if (label != null && label.isNotEmpty) return label;
      if (serverLitres != null) return formatLitres(serverLitres!.toDouble());
      return '—';
    }
    if (customLitres != null) {
      final label = (customLabel ?? '').trim();
      return label.isEmpty
          ? '${formatLitres(customLitres!)} (custom)'
          : '$label (custom)';
    }
    return '—';
  }
}

class _ProductsSetupScreenState extends ConsumerState<ProductsSetupScreen> {
  final _api = SupplierApi();

  List<Map<String, dynamic>> _masterCapacities = const [];
  bool _loading = true;
  String? _loadError;
  bool _submitting = false;

  final List<_Draft> _entries = [];

  @override
  void initState() {
    super.initState();
    _loadMaster();
  }

  Future<void> _loadMaster() async {
    try {
      final list = await _api.fetchCapacities();
      if (!mounted) return;
      setState(() {
        _masterCapacities = list;
      });

      // Prefill from the backend if we have a token — so revisits show the
      // supplier's existing products instead of a blank slate.
      final token = ref.read(mockStoreProvider).authToken;
      if (token != null) {
        try {
          final existing = await _api.fetchMyCapacities(token: token);
          if (!mounted) return;
          setState(() {
            _entries
              ..clear()
              ..addAll(existing.map(_draftFromServer));
            _loading = false;
          });
          return;
        } catch (_) {
          // Fall through — show the screen empty rather than blocking the UI.
        }
      }

      setState(() => _loading = false);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _loadError = 'Could not load capacity options: $e';
      });
    }
  }

  _Draft _draftFromServer(Map<String, dynamic> m) {
    return _Draft()
      ..capacityId = (m['capacity_id'] as num?)?.toInt()
      ..priceKes = (m['price_kes'] as num?)?.toDouble()
      ..description = m['description'] as String?
      ..existingPhotoPath = m['photo'] as String?
      ..remotePhotoUrl = m['photo_url'] as String?
      ..serverLabel = m['capacity_label'] as String?
      ..serverLitres = (m['litres'] as num?)?.toInt();
  }

  Future<void> _openEditor({_Draft? existing}) async {
    final draft = existing ?? _Draft();
    final saved = await showModalBottomSheet<_Draft>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.of(context).viewInsets.bottom,
        ),
        child: _ProductEditor(
          draft: draft,
          master: _masterCapacities,
        ),
      ),
    );
    if (saved == null) return;
    setState(() {
      if (existing != null) {
        final idx = _entries.indexOf(existing);
        if (idx >= 0) _entries[idx] = saved;
      } else {
        _entries.add(saved);
      }
    });
  }

  Future<void> _submit() async {
    if (_entries.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Add at least one product first.')),
      );
      return;
    }
    final store = ref.read(mockStoreProvider);
    final token = store.authToken;
    if (token == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Not signed in. Please sign in again.'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    setState(() => _submitting = true);
    try {
      await _api.saveCapacities(
        token: token,
        entries: _entries
            .map((d) => {
                  'capacity_id': d.capacityId,
                  'custom_litres': d.customLitres,
                  'custom_label': d.customLabel,
                  'price_kes': d.priceKes,
                  'description': d.description,
                  'photo_path': d.photoPath,
                  // Preserve the previously-uploaded photo when the user
                  // didn't pick a new one in this session.
                  'existing_photo':
                      d.photoPath == null ? d.existingPhotoPath : null,
                })
            .toList(),
      );

      // Mirror into local store so the dashboard treats the supplier as live.
      store.updateSupplierProfile(
        areaIds: const <int>{},
        capacityPrices: {
          for (final d in _entries)
            if (d.priceKes != null)
              (d.capacityId ?? d.customLitres?.toInt() ?? 0): d.priceKes!,
        },
      );
      store.payRegistration();

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Products saved. Welcome aboard!'),
          backgroundColor: Color(0xFF00A651),
        ),
      );
      context.go('/supplier');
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
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    const brandGreen = Color(0xFF00A651);
    return Scaffold(
      backgroundColor: const Color(0xFFF7F9FC),
      appBar: AppBar(
        title: const Text('Products'),
        automaticallyImplyLeading: false,
        actions: [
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
                    _loadMaster();
                  },
                )
              : ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    Container(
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
                        children: const [
                          Text(
                            'Set up your products',
                            style: TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                              fontSize: 18,
                            ),
                          ),
                          SizedBox(height: 6),
                          Text(
                            'Add each water product you sell — pick a tank size, set the price, '
                            'and upload a photo. Not seeing your size? Add a custom one.',
                            style: TextStyle(color: Colors.white, fontSize: 13, height: 1.4),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    if (_entries.isEmpty)
                      _EmptyHint(onAdd: () => _openEditor())
                    else
                      ..._entries.map((d) => Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: _EntryCard(
                              draft: d,
                              label: d.display(_masterCapacities),
                              onTap: () => _openEditor(existing: d),
                              onDelete: () =>
                                  setState(() => _entries.remove(d)),
                            ),
                          )),
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size.fromHeight(50),
                        foregroundColor: brandGreen,
                        side: const BorderSide(color: brandGreen),
                      ),
                      icon: const Icon(Icons.add),
                      label: Text(_entries.isEmpty
                          ? 'Add your first product'
                          : 'Add another product'),
                      onPressed: () => _openEditor(),
                    ),
                    const SizedBox(height: 16),
                    FilledButton.icon(
                      style: FilledButton.styleFrom(
                        minimumSize: const Size.fromHeight(54),
                        backgroundColor: brandGreen,
                      ),
                      icon: _submitting
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Icon(Icons.rocket_launch),
                      label: Text(
                          _submitting ? 'Saving…' : 'Finish & go live'),
                      onPressed: _submitting ? null : _submit,
                    ),
                    const SizedBox(height: 24),
                  ],
                ),
    );
  }
}

class _EmptyHint extends StatelessWidget {
  const _EmptyHint({required this.onAdd});
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey.shade300),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: const BoxDecoration(
              color: Color(0x1A1976D2),
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.local_drink, color: Color(0xFF1976D2)),
          ),
          const SizedBox(width: 12),
          const Expanded(
            child: Text(
              'No products yet. Tap “Add your first product” below to start.',
              style: TextStyle(fontSize: 13),
            ),
          ),
        ],
      ),
    );
  }
}

class _EntryCard extends StatelessWidget {
  const _EntryCard({
    required this.draft,
    required this.label,
    required this.onTap,
    required this.onDelete,
  });

  final _Draft draft;
  final String label;
  final VoidCallback onTap;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      elevation: 1,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 56,
                height: 56,
                clipBehavior: Clip.antiAlias,
                decoration: BoxDecoration(
                  color: Colors.blue.shade50,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: _ThumbPhoto(draft: draft),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      label,
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'KES ${(draft.priceKes ?? 0).toStringAsFixed(0)} per delivery',
                      style: TextStyle(color: Colors.grey.shade700, fontSize: 12),
                    ),
                    if ((draft.description ?? '').isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        draft.description!,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 12, color: Colors.grey.shade700),
                      ),
                    ],
                  ],
                ),
              ),
              IconButton(
                icon: const Icon(Icons.delete_outline, color: Colors.red),
                tooltip: 'Remove',
                onPressed: onDelete,
              ),
            ],
          ),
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

// ----------------------------- editor sheet -----------------------------

class _ProductEditor extends StatefulWidget {
  const _ProductEditor({required this.draft, required this.master});

  final _Draft draft;
  final List<Map<String, dynamic>> master;

  @override
  State<_ProductEditor> createState() => _ProductEditorState();
}

/// Sentinel value for the "Custom size…" dropdown option.
const int _customSentinel = -1;

class _ProductEditorState extends State<_ProductEditor> {
  final _picker = ImagePicker();

  int? _selection; // _customSentinel, null (unset) or a real capacity id
  late final TextEditingController _customLitres;
  late final TextEditingController _customLabel;
  late final TextEditingController _price;
  late final TextEditingController _description;
  String? _photoPath;
  // Remote URL of a previously-uploaded photo — shown as the current image
  // in the picker until the user replaces or removes it.
  String? _remotePhotoUrl;
  String? _existingPhotoPath; // opaque server path to preserve on save
  // Set when the user explicitly removes the existing photo so we don't
  // smuggle it back on save.
  bool _removedRemote = false;

  @override
  void initState() {
    super.initState();
    final d = widget.draft;
    _selection = d.capacityId ?? (d.customLitres != null ? _customSentinel : null);
    _customLitres = TextEditingController(
      text: d.customLitres == null ? '' : '${d.customLitres}',
    );
    _customLabel = TextEditingController(text: d.customLabel ?? '');
    _price = TextEditingController(
      text: d.priceKes == null ? '' : d.priceKes!.toStringAsFixed(0),
    );
    _description = TextEditingController(text: d.description ?? '');
    _photoPath = d.photoPath;
    _remotePhotoUrl = d.remotePhotoUrl;
    _existingPhotoPath = d.existingPhotoPath;
  }

  @override
  void dispose() {
    _customLitres.dispose();
    _customLabel.dispose();
    _price.dispose();
    _description.dispose();
    super.dispose();
  }

  Future<void> _pickPhoto(ImageSource source) async {
    try {
      final picked = await _picker.pickImage(
        source: source,
        maxWidth: 1200,
        maxHeight: 1200,
        imageQuality: 85,
      );
      if (picked == null || !mounted) return;
      setState(() => _photoPath = picked.path);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not open picker: $e')),
      );
    }
  }

  void _showPhotoSheet() {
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
                _pickPhoto(ImageSource.gallery);
              },
            ),
            ListTile(
              leading: const Icon(Icons.photo_camera),
              title: const Text('Take a photo'),
              onTap: () {
                Navigator.pop(ctx);
                _pickPhoto(ImageSource.camera);
              },
            ),
            if (_photoPath != null ||
                (_remotePhotoUrl != null && !_removedRemote))
              ListTile(
                leading: const Icon(Icons.delete, color: Colors.red),
                title: const Text('Remove photo',
                    style: TextStyle(color: Colors.red)),
                onTap: () {
                  Navigator.pop(ctx);
                  setState(() {
                    _photoPath = null;
                    _removedRemote = true;
                  });
                },
              ),
          ],
        ),
      ),
    );
  }

  void _save() {
    final isCustom = _selection == _customSentinel;
    if (_selection == null) {
      _snack('Pick a capacity (or choose Custom).');
      return;
    }
    final price = double.tryParse(_price.text.trim());
    if (price == null || price <= 0) {
      _snack('Enter a valid amount.');
      return;
    }
    double? customLitres;
    String? customLabel;
    int? capacityId;
    if (isCustom) {
      customLitres = double.tryParse(_customLitres.text.trim());
      if (customLitres == null || customLitres < 0.01) {
        _snack('Enter a valid size (e.g. 0.5 for 500 mL, 5 for 5 L).');
        return;
      }
      customLabel = _customLabel.text.trim().isEmpty ? null : _customLabel.text.trim();
    } else {
      capacityId = _selection;
    }

    final out = _Draft()
      ..capacityId = capacityId
      ..customLitres = customLitres
      ..customLabel = customLabel
      ..priceKes = price
      ..description = _description.text.trim().isEmpty ? null : _description.text.trim()
      ..photoPath = _photoPath
      // Keep the server-side photo reference unless the user explicitly
      // removed it. If they picked a new local photo, the save pipeline
      // prefers that over the existing one anyway.
      ..existingPhotoPath = _removedRemote ? null : _existingPhotoPath
      ..remotePhotoUrl = _removedRemote ? null : _remotePhotoUrl
      ..serverLabel = widget.draft.serverLabel
      ..serverLitres = widget.draft.serverLitres;

    Navigator.of(context).pop(out);
  }

  void _snack(String s) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s)));

  Widget _editBadge() => Positioned(
        right: 6,
        top: 6,
        child: Material(
          color: Colors.black.withValues(alpha: 0.4),
          shape: const CircleBorder(),
          child: const Padding(
            padding: EdgeInsets.all(4),
            child: Icon(Icons.edit, color: Colors.white, size: 16),
          ),
        ),
      );

  Widget _photoEmpty(Color brand) => Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.add_a_photo, color: brand, size: 32),
          const SizedBox(height: 4),
          const Text('Tap to add a photo', style: TextStyle(fontSize: 12)),
        ],
      );

  Widget _editorPhoto(Color brand) {
    if (_photoPath != null) {
      return Stack(
        fit: StackFit.expand,
        children: [
          Image.file(File(_photoPath!), fit: BoxFit.cover),
          _editBadge(),
        ],
      );
    }
    if (_remotePhotoUrl != null && !_removedRemote) {
      return Stack(
        fit: StackFit.expand,
        children: [
          Image.network(
            _remotePhotoUrl!,
            fit: BoxFit.cover,
            errorBuilder: (_, _, _) => _photoEmpty(brand),
          ),
          _editBadge(),
        ],
      );
    }
    return _photoEmpty(brand);
  }

  @override
  Widget build(BuildContext context) {
    const brandBlue = Color(0xFF1976D2);
    final items = <DropdownMenuItem<int>>[
      for (final c in widget.master)
        DropdownMenuItem(
          value: (c['id'] as num).toInt(),
          child: Text(c['label'] as String? ?? '${c['litres']} L'),
        ),
      const DropdownMenuItem(
        value: _customSentinel,
        child: Text('Custom size…'),
      ),
    ];

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Center(
            child: Icon(Icons.drag_handle, color: Colors.grey),
          ),
          const SizedBox(height: 4),
          const Text(
            'Product details',
            textAlign: TextAlign.center,
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
          ),
          const SizedBox(height: 12),

          // --- photo picker ---
          InkWell(
            onTap: _showPhotoSheet,
            borderRadius: BorderRadius.circular(12),
            child: Container(
              height: 120,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.grey.shade400),
                color: Colors.grey.shade50,
              ),
              clipBehavior: Clip.antiAlias,
              child: _editorPhoto(brandBlue),
            ),
          ),
          const SizedBox(height: 12),

          // --- capacity dropdown ---
          DropdownButtonFormField<int>(
            initialValue: _selection,
            decoration: const InputDecoration(
              labelText: 'Capacity',
              prefixIcon: Icon(Icons.local_drink),
              border: OutlineInputBorder(),
            ),
            items: items,
            onChanged: (v) => setState(() => _selection = v),
          ),
          if (_selection == _customSentinel) ...[
            const SizedBox(height: 10),
            TextField(
              controller: _customLitres,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              inputFormatters: [
                FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d*')),
              ],
              decoration: const InputDecoration(
                labelText: 'Custom size (litres)',
                hintText: 'e.g. 0.5 for 500 mL, 7000 for 7,000 L',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _customLabel,
              decoration: const InputDecoration(
                labelText: 'Label (optional)',
                hintText: 'e.g. 7,000 L mid bowser',
                border: OutlineInputBorder(),
              ),
            ),
          ],
          const SizedBox(height: 10),

          // --- amount ---
          TextField(
            controller: _price,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(
              labelText: 'Amount (KES)',
              prefixIcon: Icon(Icons.payments),
              prefixText: 'KES ',
              hintText: 'Price per delivery',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 10),

          // --- description ---
          TextField(
            controller: _description,
            maxLines: 3,
            maxLength: 500,
            decoration: const InputDecoration(
              labelText: 'Description (optional)',
              alignLabelWithHint: true,
              prefixIcon: Icon(Icons.notes),
              border: OutlineInputBorder(),
            ),
          ),

          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text('Cancel'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: FilledButton.icon(
                  icon: const Icon(Icons.check),
                  label: const Text('Save'),
                  onPressed: _save,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Small thumbnail renderer used by the product list card. Prefers the
/// locally-picked file, falls back to the remote URL, and finally to a
/// branded water-drop placeholder.
class _ThumbPhoto extends StatelessWidget {
  const _ThumbPhoto({required this.draft});
  final _Draft draft;

  @override
  Widget build(BuildContext context) {
    final local = draft.photoPath;
    if (local != null && local.isNotEmpty) {
      return Image.file(File(local), fit: BoxFit.cover);
    }
    final url = draft.remotePhotoUrl;
    if (url != null && url.isNotEmpty) {
      return Image.network(
        url,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => _placeholder(),
      );
    }
    return _placeholder();
  }

  Widget _placeholder() => const Icon(
        Icons.local_drink,
        color: Color(0xFF1976D2),
        size: 32,
      );
}
