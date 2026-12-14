import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/api/auth_api.dart';
import '../../core/api/favourites_api.dart';
import '../../core/mock/mock_store.dart';

class SignInScreen extends ConsumerStatefulWidget {
  const SignInScreen({super.key});

  @override
  ConsumerState<SignInScreen> createState() => _SignInScreenState();
}

class _SignInScreenState extends ConsumerState<SignInScreen> {
  final _phone = TextEditingController();
  final _password = TextEditingController();
  final _authApi = AuthApi();
  bool _obscure = true;
  bool _submitting = false;
  String? _error;

  @override
  void dispose() {
    _phone.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_submitting) return;
    setState(() => _error = null);
    final phone = _phone.text.trim();
    final pwd = _password.text;
    if (phone.isEmpty || pwd.isEmpty) {
      setState(() => _error = 'Enter your phone and password.');
      return;
    }

    setState(() => _submitting = true);
    final store = ref.read(mockStoreProvider);

    // Try the backend first so we authenticate against real DB data.
    try {
      final result = await _authApi.login(phone: phone, password: pwd);
      store.setAuthToken(result.token);
      store.setRemoteSupplierId(result.remoteSupplierId);

      // Keep the mock store's "current user" in sync so routing still works.
      // If the local store doesn't know this phone yet we register a stub
      // using the role returned by the server.
      final signedIn = store.signIn(phone: phone, password: pwd);
      if (!signedIn) {
        if (result.role == 'supplier') {
          store.registerSupplier(
            name: result.name ?? 'Supplier',
            phone: phone,
            password: pwd,
          );
        } else {
          store.registerConsumer(
            name: result.name ?? 'Customer',
            phone: phone,
            password: pwd,
          );
        }
      }
      // Returning suppliers already have a backend profile — mark the local
      // mock-store supplier as "set up" so the router doesn't push them to
      // the first-run products screen.
      if (result.role == 'supplier' && result.remoteSupplierId != null) {
        store.payRegistration();
      }
      // Warm the favourites set for consumers so hearts render correctly on
      // first paint of the home screen. Non-fatal if it fails.
      if (result.role == 'consumer') {
        try {
          final ids = await FavouritesApi().ids(token: result.token);
          store.setFavouriteSupplierIds(ids);
        } catch (_) {/* ignore */}
      }
      if (!mounted) return;
      final user = store.currentUser!;
      context.go(user.role == 'supplier' ? '/supplier' : '/');
    } on AuthApiException catch (e) {
      // Backend rejected the credentials. Fall back to the local demo
      // accounts so offline / dev login still works.
      final ok = store.signIn(phone: phone, password: pwd);
      if (ok) {
        final user = store.currentUser!;
        if (!mounted) return;
        context.go(user.role == 'supplier' ? '/supplier' : '/');
      } else {
        setState(() => _error = e.message);
      }
    } catch (e) {
      // Network / server down — fall back to local sign-in.
      final ok = store.signIn(phone: phone, password: pwd);
      if (ok) {
        final user = store.currentUser!;
        if (!mounted) return;
        context.go(user.role == 'supplier' ? '/supplier' : '/');
      } else {
        setState(() => _error = 'Could not reach the server.');
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: 40),
              Image.asset('assets/icon.png', width: 168, height: 168),
              const SizedBox(height: 16),
              const Text(
                'Water Plug',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 28, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              const Text(
                'Water, delivered.',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.grey),
              ),
              const SizedBox(height: 32),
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
                controller: _password,
                obscureText: _obscure,
                decoration: InputDecoration(
                  labelText: 'Password',
                  prefixIcon: const Icon(Icons.lock),
                  suffixIcon: IconButton(
                    icon: Icon(_obscure ? Icons.visibility : Icons.visibility_off),
                    onPressed: () => setState(() => _obscure = !_obscure),
                  ),
                  border: const OutlineInputBorder(),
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
                      const Icon(Icons.error_outline, color: Colors.red, size: 20),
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
                    : const Icon(Icons.login),
                label: Text(_submitting ? 'Signing in…' : 'Sign in'),
                onPressed: _submitting ? null : _submit,
              ),
              const SizedBox(height: 20),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Text("Don't have an account?"),
                  TextButton(
                    onPressed: () => context.push('/register'),
                    child: const Text('Register'),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              // --- supplier CTA banner / link ---
              Material(
                color: const Color(0xFF00A651).withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(14),
                child: InkWell(
                  borderRadius: BorderRadius.circular(14),
                  onTap: () => context.push('/register-supplier'),
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: const BoxDecoration(
                            color: Color(0xFF00A651),
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(Icons.local_shipping,
                              color: Colors.white, size: 20),
                        ),
                        const SizedBox(width: 12),
                        const Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Own a water bowser?',
                                style: TextStyle(
                                    fontWeight: FontWeight.bold, fontSize: 14),
                              ),
                              Text(
                                'Register as a supplier and start receiving orders.',
                                style: TextStyle(fontSize: 12),
                              ),
                            ],
                          ),
                        ),
                        const Icon(Icons.chevron_right, color: Color(0xFF00A651)),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
