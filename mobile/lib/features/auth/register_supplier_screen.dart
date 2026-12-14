import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/api/auth_api.dart';
import '../../core/mock/mock_store.dart';
import '../../core/mock/models.dart';
import 'location_picker_screen.dart';

class RegisterSupplierScreen extends ConsumerStatefulWidget {
  const RegisterSupplierScreen({super.key});

  @override
  ConsumerState<RegisterSupplierScreen> createState() =>
      _RegisterSupplierScreenState();
}

class _RegisterSupplierScreenState
    extends ConsumerState<RegisterSupplierScreen> {
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _phone = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  final _businessName = TextEditingController();
  final _idNumber = TextEditingController();
  static final _emailRegex = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');
  final _picker = ImagePicker();
  final _authApi = AuthApi();
  bool _obscure = true;
  bool _submitting = false;
  String? _error;
  String? _logoPath;
  final List<SupplierBranch> _branches = [];

  Future<void> _addBranch() async {
    final result = await Navigator.of(context).push<SupplierBranch>(
      MaterialPageRoute(builder: (_) => const LocationPickerScreen()),
    );
    if (result != null) {
      setState(() => _branches.add(result));
    }
  }

  Future<void> _editBranch(int index) async {
    final result = await Navigator.of(context).push<SupplierBranch>(
      MaterialPageRoute(
        builder: (_) => LocationPickerScreen(initial: _branches[index]),
      ),
    );
    if (result != null) {
      setState(() => _branches[index] = result);
    }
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
      setState(() => _error = 'Could not open image picker: $e');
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

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _phone.dispose();
    _password.dispose();
    _confirm.dispose();
    _businessName.dispose();
    _idNumber.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_submitting) return;
    setState(() => _error = null);
    final name = _name.text.trim();
    final email = _email.text.trim();
    final phone = _phone.text.trim();
    final pwd = _password.text;
    final confirm = _confirm.text;
    final business = _businessName.text.trim();
    final idNo = _idNumber.text.trim();

    if (name.isEmpty || email.isEmpty || phone.isEmpty || pwd.isEmpty || business.isEmpty || idNo.isEmpty) {
      setState(() => _error = 'Fill all required fields.');
      return;
    }
    if (!_emailRegex.hasMatch(email)) {
      setState(() => _error = 'Enter a valid email address.');
      return;
    }
    if (pwd.length < 6) {
      setState(() => _error = 'Password must be at least 6 characters.');
      return;
    }
    if (pwd != confirm) {
      setState(() => _error = 'Passwords do not match.');
      return;
    }

    if (_branches.isEmpty) {
      setState(() => _error = 'Add at least one branch / service location on the map.');
      return;
    }

    setState(() => _submitting = true);
    try {
      // 1) Persist everything to the backend (user, supplier, branches, logo).
      final result = await _authApi.registerSupplier(
        name: name,
        email: email,
        phone: phone,
        password: pwd,
        businessName: business,
        idNumber: idNo,
        branches: _branches,
        logoPath: _logoPath,
      );

      // 2) Mirror into the local store so navigation + the dashboard work
      //    the same as before. Store the token + remote supplier id so the
      //    profile editor can PATCH back to the DB.
      final store = ref.read(mockStoreProvider);
      final ok = store.registerSupplier(
        name: name,
        phone: phone,
        password: pwd,
        businessName: business,
        idNumber: idNo,
        logoPath: _logoPath,
        branches: _branches,
      );
      if (!ok) {
        setState(() => _error = store.lastAuthError ?? 'Registration failed.');
        return;
      }
      store.setAuthToken(result.token);
      store.setRemoteSupplierId(result.remoteSupplierId);
      if (!mounted) return;
      context.go('/supplier/products');
    } on AuthApiException catch (e) {
      if (!mounted) return;
      setState(() => _error = e.message);
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = 'Could not reach the server: $e');
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    const brandGreen = Color(0xFF00A651);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Register as supplier'),
        backgroundColor: brandGreen,
        foregroundColor: Colors.white,
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Icon(Icons.local_shipping, size: 56, color: brandGreen),
              const SizedBox(height: 12),
              const Text(
                'Join as a water supplier',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 4),
              const Text(
                'Register your bowser or tanker and start receiving orders. '
                'One-time KES 200 registration fee after approval.',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.grey),
              ),
              const SizedBox(height: 24),
              _section('Your details'),
              TextField(
                controller: _name,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(
                  labelText: 'Your full name',
                  prefixIcon: Icon(Icons.person),
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _email,
                keyboardType: TextInputType.emailAddress,
                autofillHints: const [AutofillHints.email],
                decoration: const InputDecoration(
                  labelText: 'Email address',
                  hintText: 'you@business.com',
                  prefixIcon: Icon(Icons.email),
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _phone,
                keyboardType: TextInputType.phone,
                decoration: const InputDecoration(
                  labelText: 'Phone number',
                  hintText: '+254 7xx xxx xxx',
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
              _section('Business'),
              _LogoPicker(
                logoPath: _logoPath,
                onTap: _showLogoSheet,
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _businessName,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(
                  labelText: 'Business / company name',
                  prefixIcon: Icon(Icons.business),
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 20),
              _section('Branches / service locations'),
              _BranchesList(
                branches: _branches,
                onAdd: _addBranch,
                onEdit: _editBranch,
                onRemove: _removeBranch,
              ),
              const SizedBox(height: 20),
              _section('Account security'),
              TextField(
                controller: _password,
                obscureText: _obscure,
                decoration: InputDecoration(
                  labelText: 'Password (min 6 chars)',
                  prefixIcon: const Icon(Icons.lock),
                  suffixIcon: IconButton(
                    icon: Icon(_obscure ? Icons.visibility : Icons.visibility_off),
                    onPressed: () => setState(() => _obscure = !_obscure),
                  ),
                  border: const OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _confirm,
                obscureText: _obscure,
                decoration: const InputDecoration(
                  labelText: 'Confirm password',
                  prefixIcon: Icon(Icons.lock_outline),
                  border: OutlineInputBorder(),
                ),
                onSubmitted: (_) => _submit(),
              ),
              if (_error != null) ...[
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.red.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.error_outline,
                          color: Colors.red, size: 20),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(_error!,
                            style: const TextStyle(color: Colors.red)),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 20),
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(50),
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
                    : const Icon(Icons.check),
                label: Text(
                    _submitting ? 'Creating account…' : 'Create supplier account'),
                onPressed: _submitting ? null : _submit,
              ),
              const SizedBox(height: 8),
              TextButton(
                onPressed: () => context.go('/signin'),
                child: const Text('Already have an account? Sign in'),
              ),
            ],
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
    const brandGreen = Color(0xFF00A651);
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
                    color: brandGreen.withValues(alpha: 0.1),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.map, color: brandGreen),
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
                            color: brandGreen.withValues(alpha: 0.1),
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(Icons.location_on,
                              color: brandGreen, size: 20),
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
                                    fontSize: 12, color: Colors.grey.shade700),
                              ),
                              Text(
                                '${branches[i].lat.toStringAsFixed(5)}, ${branches[i].lng.toStringAsFixed(5)}',
                                style: TextStyle(
                                    fontSize: 10, color: Colors.grey.shade500),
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
            foregroundColor: brandGreen,
            side: const BorderSide(color: brandGreen),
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
    const brandGreen = Color(0xFF00A651);
    final hasLogo = logoPath != null && logoPath!.isNotEmpty;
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
                color: brandGreen.withValues(alpha: 0.08),
                shape: BoxShape.circle,
                border: Border.all(color: brandGreen, width: 1.5),
              ),
              clipBehavior: Clip.antiAlias,
              child: hasLogo
                  ? Image.file(File(logoPath!), fit: BoxFit.cover)
                  : const Icon(Icons.add_a_photo, color: brandGreen, size: 28),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    hasLogo ? 'Business logo added' : 'Upload a business logo',
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    hasLogo
                        ? 'Tap to change or remove'
                        : 'Shown on your profile and listings. Optional but recommended.',
                    style: TextStyle(
                        fontSize: 12, color: Colors.grey.shade700),
                  ),
                ],
              ),
            ),
            Icon(
              hasLogo ? Icons.edit : Icons.chevron_right,
              color: brandGreen,
            ),
          ],
        ),
      ),
    );
  }
}
