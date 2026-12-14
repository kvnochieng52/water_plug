import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/auth_api.dart';
import '../../core/mock/mock_store.dart';

const _brandGreen = Color(0xFF00A651);

/// Minimal edit-profile for consumers — currently name + email. Phone is
/// locked because it's the login identifier.
class ConsumerProfileEditScreen extends ConsumerStatefulWidget {
  const ConsumerProfileEditScreen({super.key});

  @override
  ConsumerState<ConsumerProfileEditScreen> createState() =>
      _ConsumerProfileEditScreenState();
}

class _ConsumerProfileEditScreenState
    extends ConsumerState<ConsumerProfileEditScreen> {
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _phone = TextEditingController();
  final _authApi = AuthApi();
  static final _emailRegex = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

  bool _busy = false;

  @override
  void initState() {
    super.initState();
    final user = ref.read(mockStoreProvider).currentUser;
    _name.text = user?.name ?? '';
    _email.text = user?.email ?? '';
    _phone.text = user?.phone ?? '';
  }

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _phone.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_busy) return;
    final name = _name.text.trim();
    final email = _email.text.trim();
    if (name.isEmpty) {
      _snack('Your name is required');
      return;
    }
    if (email.isEmpty) {
      _snack('Email address is required');
      return;
    }
    if (!_emailRegex.hasMatch(email)) {
      _snack('Enter a valid email address');
      return;
    }
    final token = ref.read(mockStoreProvider).authToken;
    if (token == null) {
      _snack('Please sign in again to update your profile.');
      return;
    }
    setState(() => _busy = true);
    try {
      await _authApi.updateMe(token: token, name: name, email: email);
      final user = ref.read(mockStoreProvider).currentUser;
      if (user != null) {
        user.name = name;
        user.email = email;
      }
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Profile saved.'),
          backgroundColor: _brandGreen,
        ),
      );
      Navigator.of(context).pop();
    } on AuthApiException catch (e) {
      if (!mounted) return;
      _snack(e.message);
    } catch (e) {
      if (!mounted) return;
      _snack('Could not save: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _snack(String s) => ScaffoldMessenger.of(context)
      .showSnackBar(SnackBar(content: Text(s)));

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF7F9FC),
      appBar: AppBar(
        title: const Text('Edit profile'),
        backgroundColor: _brandGreen,
        foregroundColor: Colors.white,
      ),
      body: AbsorbPointer(
        absorbing: _busy,
        child: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Icon(Icons.person, size: 56, color: _brandGreen),
                const SizedBox(height: 12),
                const Text(
                  'Your account',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 4),
                const Text(
                  'Keep your details up to date so suppliers can reach you.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Colors.grey),
                ),
                const SizedBox(height: 24),
                TextField(
                  controller: _name,
                  textCapitalization: TextCapitalization.words,
                  decoration: const InputDecoration(
                    labelText: 'Full name',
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
                    hintText: 'you@example.com',
                    prefixIcon: Icon(Icons.email),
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
                    helperText: 'Phone is locked — it identifies your account.',
                  ),
                ),
                const SizedBox(height: 20),
                FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: _brandGreen,
                    minimumSize: const Size.fromHeight(50),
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
                      : const Icon(Icons.save),
                  label: Text(_busy ? 'Saving…' : 'Save'),
                  onPressed: _busy ? null : _save,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
