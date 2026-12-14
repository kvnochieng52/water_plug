import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/api/auth_api.dart';
import '../../core/api/directory_api.dart';
import '../../core/api/orders_api.dart';
import '../../core/api/promotions_api.dart';
import '../../core/api/scheduled_orders_api.dart';
import '../../core/mock/mock_store.dart';
import '../../core/mock/models.dart';
import '../auth/location_picker_screen.dart';


/// Places an order against the backend. Called from search results after the
/// user taps "Order" on a product card. Requires a signed-in consumer with a
/// Sanctum token stored in the mock store.
class PlaceOrderScreen extends ConsumerStatefulWidget {
  const PlaceOrderScreen({
    super.key,
    required this.supplierId,
    required this.supplierName,
    this.supplierLogoUrl,
    required this.capacityId,
    required this.capacityLabel,
    required this.litres,
    required this.priceKes,
    this.quantity = 1,
    this.photoUrl,
    this.description,
    this.initialAddress,
    this.initialLat,
    this.initialLng,
  });

  final int supplierId;
  final String supplierName;
  final String? supplierLogoUrl;
  final int capacityId;
  final String capacityLabel;
  final double litres;
  final double priceKes;
  final int quantity;
  final String? photoUrl;
  final String? description;
  final String? initialAddress;
  final double? initialLat;
  final double? initialLng;

  @override
  ConsumerState<PlaceOrderScreen> createState() => _PlaceOrderScreenState();
}

class _PlaceOrderScreenState extends ConsumerState<PlaceOrderScreen> {
  final _api = OrdersApi();
  final _authApi = AuthApi();

  late final TextEditingController _address;
  late final TextEditingController _contactName;
  late final TextEditingController _contactPhone;
  final _notes = TextEditingController();
  final _promoCode = TextEditingController();
  final _promoApi = PromotionsApi();

  // Delivery pin — kept mutable so the map picker can update them after
  // the screen loads. Seeded from the query-string / initial args.
  double? _lat;
  double? _lng;

  // Promo-code state: discount % and whether code was validated.
  int? _promoDiscountPct;
  bool _promoChecking = false;
  String? _promoError;

  // Schedule-for-later state.
  bool _schedule = false;
  bool _weekly = false;
  DateTime? _scheduledAt;
  final _schedulesApi = ScheduledOrdersApi();

  bool _submitting = false;
  String? _error;

  Future<void> _applyPromo() async {
    final code = _promoCode.text.trim();
    if (code.isEmpty) return;
    setState(() {
      _promoChecking = true;
      _promoError = null;
      _promoDiscountPct = null;
    });
    final res = await _promoApi.validateCode(code);
    if (!mounted) return;
    setState(() {
      _promoChecking = false;
      if (res.valid) {
        _promoDiscountPct = res.discountPct;
      } else {
        _promoError = res.message ?? 'Invalid promo code.';
      }
    });
  }

  /// Make sure we have a Sanctum token before hitting /api/orders.
  /// Used when the user signed in with a local-only mock account that
  /// never talked to the backend (e.g. old demo accounts).
  Future<String?> _ensureBackendToken() async {
    final store = ref.read(mockStoreProvider);
    final existing = store.authToken;
    if (existing != null) return existing;
    final user = store.currentUser;
    if (user == null || user.password == null) return null;
    try {
      final result = await _authApi.login(phone: user.phone, password: user.password!);
      store.setAuthToken(result.token);
      return result.token;
    } on AuthApiException catch (e) {
      // User doesn't exist on the backend yet (or wrong password hash) —
      // try a silent register. Only sensible if the local password is still
      // what the user wants to use.
      if (e.statusCode == 401 || e.statusCode == 422) {
        try {
          final reg = await _authApi.registerConsumer(
            name: user.name,
            email: user.email ?? '${user.phone}@example.com',
            phone: user.phone,
            password: user.password!,
          );
          store.setAuthToken(reg.token);
          return reg.token;
        } catch (_) {
          return null;
        }
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  @override
  void initState() {
    super.initState();
    final user = ref.read(mockStoreProvider).currentUser;
    _address = TextEditingController(text: widget.initialAddress ?? '');
    _contactName = TextEditingController(text: user?.name ?? '');
    _contactPhone = TextEditingController(text: user?.phone ?? '');
    _lat = widget.initialLat;
    _lng = widget.initialLng;
  }

  Future<void> _pickOnMap() async {
    // Reuse the branch picker (map + Google Places autocomplete) and keep
    // only the fields we care about — address, lat, lng.
    final result = await Navigator.of(context).push<SupplierBranch>(
      MaterialPageRoute(
        builder: (_) => LocationPickerScreen(
          initial: _lat != null && _lng != null
              ? SupplierBranch(
                  label: 'Delivery',
                  address: _address.text,
                  lat: _lat!,
                  lng: _lng!,
                )
              : null,
        ),
      ),
    );
    if (result != null) {
      setState(() {
        _address.text = result.address;
        _lat = result.lat;
        _lng = result.lng;
      });
    }
  }

  @override
  void dispose() {
    _address.dispose();
    _contactName.dispose();
    _contactPhone.dispose();
    _notes.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_submitting) return;
    setState(() => _error = null);

    final store = ref.read(mockStoreProvider);
    final user = store.currentUser;
    if (user == null || user.role != 'consumer') {
      setState(() => _error = 'Please sign in as a consumer to place an order.');
      return;
    }

    final address = _address.text.trim();
    if (address.isEmpty) {
      setState(() => _error = 'Enter a delivery address.');
      return;
    }

    setState(() => _submitting = true);
    try {
      // Acquire a backend token on-demand so local-only sign-ins can still
      // place orders without a second trip through /signin.
      final token = await _ensureBackendToken();
      if (token == null) {
        setState(() => _error =
            'Couldn’t connect your account to the server. Sign out and sign in again.');
        return;
      }

      if (_schedule) {
        if (_scheduledAt == null) {
          setState(() => _error = 'Pick when the delivery should run.');
          return;
        }
        await _schedulesApi.create(
          token: token,
          supplierId: widget.supplierId,
          capacityId: widget.capacityId,
          quantity: widget.quantity,
          deliveryAddress: address,
          deliveryLat: _lat,
          deliveryLng: _lng,
          deliveryContactName: _contactName.text.trim().isEmpty
              ? null
              : _contactName.text.trim(),
          deliveryContactPhone: _contactPhone.text.trim().isEmpty
              ? null
              : _contactPhone.text.trim(),
          notes: _notes.text.trim().isEmpty ? null : _notes.text.trim(),
          recurrence: _weekly ? 'weekly' : 'once',
          nextRunAt: _scheduledAt!,
        );
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Delivery scheduled.'),
            backgroundColor: Color(0xFF00A651),
          ),
        );
        context.pushReplacement('/consumer/schedules');
        return;
      }

      final order = await _api.placeOrder(
        token: token,
        supplierId: widget.supplierId,
        capacityId: widget.capacityId,
        quantity: widget.quantity,
        deliveryAddress: address,
        deliveryLat: _lat,
        deliveryLng: _lng,
        deliveryContactName: _contactName.text.trim().isEmpty ? null : _contactName.text.trim(),
        deliveryContactPhone: _contactPhone.text.trim().isEmpty ? null : _contactPhone.text.trim(),
        notes: _notes.text.trim().isEmpty ? null : _notes.text.trim(),
        promoCode: _promoCode.text.trim().isEmpty ? null : _promoCode.text.trim(),
      );
      if (!mounted) return;
      // Replace this screen with the backend order detail so Back goes home.
      context.pushReplacement('/order/${order.id}');
    } on AuthApiException catch (e) {
      if (!mounted) return;
      setState(() => _error = e.message);
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = 'Could not reach the server.');
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final store = ref.watch(mockStoreProvider);
    final signedIn = store.currentUser != null && store.authToken != null;

    return Scaffold(
      backgroundColor: const Color(0xFFF7F9FC),
      appBar: AppBar(
        title: const Text('Place order'),
        backgroundColor: const Color(0xFF1976D2),
        foregroundColor: Colors.white,
      ),
      body: ListView(
        padding: EdgeInsets.zero,
        children: [
          _ProductSummary(
            supplierName: widget.supplierName,
            supplierLogoUrl: widget.supplierLogoUrl,
            capacityLabel: widget.capacityLabel,
            litres: widget.litres,
            priceKes: widget.priceKes,
            quantity: widget.quantity,
            photoUrl: widget.photoUrl,
            description: widget.description,
          ),
          if (!signedIn)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
              child: Material(
                color: Colors.orange.shade50,
                borderRadius: BorderRadius.circular(12),
                child: InkWell(
                  borderRadius: BorderRadius.circular(12),
                  onTap: () => context.push('/signin'),
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Row(
                      children: const [
                        Icon(Icons.lock, color: Colors.orange),
                        SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'Sign in to place this order. Your delivery history stays with your account.',
                            style: TextStyle(fontSize: 12),
                          ),
                        ),
                        Icon(Icons.chevron_right, color: Colors.orange),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _section('Deliver to'),
                TextField(
                  controller: _address,
                  minLines: 1,
                  maxLines: 3,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: const InputDecoration(
                    labelText: 'Delivery address',
                    prefixIcon: Icon(Icons.place),
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size.fromHeight(44),
                    foregroundColor: const Color(0xFF00A651),
                    side: const BorderSide(color: Color(0xFF00A651)),
                  ),
                  icon: const Icon(Icons.map),
                  label: Text(_lat != null && _lng != null
                      ? 'Change pinned location on map'
                      : 'Pick delivery location on map'),
                  onPressed: _submitting ? null : _pickOnMap,
                ),
                if (_lat != null && _lng != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 6, left: 4),
                    child: Row(
                      children: [
                        const Icon(Icons.pin_drop,
                            size: 14, color: Colors.grey),
                        const SizedBox(width: 4),
                        Text(
                          'Pinned at ${_lat!.toStringAsFixed(5)}, ${_lng!.toStringAsFixed(5)}',
                          style: const TextStyle(fontSize: 11, color: Colors.grey),
                        ),
                      ],
                    ),
                  ),
                const SizedBox(height: 12),
                TextField(
                  controller: _contactName,
                  textCapitalization: TextCapitalization.words,
                  decoration: const InputDecoration(
                    labelText: 'Contact name',
                    prefixIcon: Icon(Icons.person),
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _contactPhone,
                  keyboardType: TextInputType.phone,
                  decoration: const InputDecoration(
                    labelText: 'Contact phone',
                    prefixIcon: Icon(Icons.phone),
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 18),
                _section('Schedule'),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Schedule for later'),
                  subtitle: const Text(
                    'Create a pending order at a future time instead of now.',
                    style: TextStyle(fontSize: 12),
                  ),
                  value: _schedule,
                  onChanged: (v) => setState(() => _schedule = v),
                ),
                if (_schedule) ...[
                  InkWell(
                    onTap: () async {
                      final now = DateTime.now();
                      final date = await showDatePicker(
                        context: context,
                        initialDate: _scheduledAt ?? now.add(const Duration(hours: 1)),
                        firstDate: now,
                        lastDate: now.add(const Duration(days: 365)),
                      );
                      if (date == null || !mounted) return;
                      final time = await showTimePicker(
                        context: context,
                        initialTime: TimeOfDay.fromDateTime(
                          _scheduledAt ?? now.add(const Duration(hours: 1)),
                        ),
                      );
                      if (time == null) return;
                      setState(() => _scheduledAt = DateTime(
                        date.year, date.month, date.day, time.hour, time.minute,
                      ));
                    },
                    borderRadius: BorderRadius.circular(8),
                    child: InputDecorator(
                      decoration: const InputDecoration(
                        labelText: 'When to deliver',
                        prefixIcon: Icon(Icons.event),
                        border: OutlineInputBorder(),
                      ),
                      child: Text(_scheduledAt == null
                          ? 'Pick a date and time'
                          : _scheduledAt!.toLocal().toIso8601String().substring(0, 16).replaceFirst('T', ' ')),
                    ),
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Repeat weekly'),
                    subtitle: const Text(
                      'A new pending order will be created every 7 days at this time.',
                      style: TextStyle(fontSize: 12),
                    ),
                    value: _weekly,
                    onChanged: (v) => setState(() => _weekly = v),
                  ),
                ],
                const SizedBox(height: 18),
                _section('Promo code'),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _promoCode,
                        textCapitalization: TextCapitalization.characters,
                        decoration: InputDecoration(
                          labelText: 'Promo code (optional)',
                          hintText: 'e.g. WATER10',
                          prefixIcon: const Icon(Icons.local_offer),
                          border: const OutlineInputBorder(),
                          helperText: _promoDiscountPct != null
                              ? '✓ Applied — ${_promoDiscountPct!}% off'
                              : _promoError,
                          helperStyle: TextStyle(
                            color: _promoDiscountPct != null
                                ? const Color(0xFF00A651)
                                : Colors.red,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    SizedBox(
                      height: 56,
                      child: OutlinedButton(
                        onPressed: _promoChecking ? null : _applyPromo,
                        child: _promoChecking
                            ? const SizedBox(
                                width: 14,
                                height: 14,
                                child: CircularProgressIndicator(strokeWidth: 2))
                            : const Text('Apply'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                _section('Anything else?'),
                TextField(
                  controller: _notes,
                  minLines: 2,
                  maxLines: 4,
                  decoration: const InputDecoration(
                    labelText: 'Notes for the supplier (optional)',
                    hintText: 'e.g. Call when you reach the gate',
                    prefixIcon: Icon(Icons.chat_bubble_outline),
                    alignLabelWithHint: true,
                    border: OutlineInputBorder(),
                  ),
                ),
                if (_error != null) ...[
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.red.shade50,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: Colors.red.shade200),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.error_outline, color: Colors.red),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(_error!,
                              style: const TextStyle(color: Colors.red)),
                        ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 16),
                FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFF00A651),
                    minimumSize: const Size.fromHeight(54),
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
                      : const Icon(Icons.check_circle),
                  label: Text(
                    _submitting ? 'Placing order…' : 'Place order',
                  ),
                  onPressed: _submitting ? null : _submit,
                ),
                const SizedBox(height: 10),
                const _InfoLine(
                  icon: Icons.info_outline,
                  text:
                      'No in-app payment yet. You pay the supplier on delivery and confirm receipt in the app.',
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _section(String title) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Text(
          title.toUpperCase(),
          style: TextStyle(
            fontWeight: FontWeight.bold,
            color: Colors.grey.shade700,
            fontSize: 11,
            letterSpacing: 1.0,
          ),
        ),
      );
}

// --------------- product summary header ---------------
class _ProductSummary extends StatelessWidget {
  const _ProductSummary({
    required this.supplierName,
    required this.supplierLogoUrl,
    required this.capacityLabel,
    required this.litres,
    required this.priceKes,
    required this.quantity,
    required this.photoUrl,
    required this.description,
  });

  final String supplierName;
  final String? supplierLogoUrl;
  final String capacityLabel;
  final double litres;
  final double priceKes;
  final int quantity;
  final String? photoUrl;
  final String? description;

  @override
  Widget build(BuildContext context) {
    final totalPrice = priceKes * quantity;
    final totalLitres = litres * quantity;
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 18),
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF0D47A1), Color(0xFF1976D2)],
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: SizedBox(
                  width: 92,
                  height: 92,
                  child: (photoUrl != null && photoUrl!.isNotEmpty)
                      ? Image.network(photoUrl!,
                          fit: BoxFit.cover,
                          errorBuilder: (_, _, _) => _placeholder())
                      : _placeholder(),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      capacityLabel,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 18,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        _LogoDot(url: supplierLogoUrl, fallback: supplierName),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            supplierName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                                color: Colors.white70, fontSize: 12),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                            color: Colors.white.withValues(alpha: 0.3)),
                      ),
                      child: Text(
                        '× $quantity · ${formatLitres(totalLitres)}',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.white.withValues(alpha: 0.25)),
            ),
            child: Row(
              children: [
                Text(
                  '${formatLitres(litres)} × $quantity',
                  style: const TextStyle(color: Colors.white70, fontSize: 12),
                ),
                const Spacer(),
                Text(
                  'KES ${totalPrice.toStringAsFixed(0)}',
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: 20,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _placeholder() => Container(
        color: Colors.white.withValues(alpha: 0.15),
        alignment: Alignment.center,
        child: const Icon(Icons.local_drink, color: Colors.white, size: 36),
      );
}

class _LogoDot extends StatelessWidget {
  const _LogoDot({required this.url, required this.fallback});
  final String? url;
  final String fallback;

  @override
  Widget build(BuildContext context) {
    const size = 18.0;
    if (url != null && url!.isNotEmpty) {
      return ClipOval(
        child: Image.network(url!,
            width: size, height: size, fit: BoxFit.cover,
            errorBuilder: (_, _, _) => _initials(size)),
      );
    }
    return _initials(size);
  }

  Widget _initials(double size) {
    final first = fallback.trim().isEmpty ? '?' : fallback.trim()[0].toUpperCase();
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.3),
        shape: BoxShape.circle,
      ),
      child: Text(
        first,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 10,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }
}

class _InfoLine extends StatelessWidget {
  const _InfoLine({required this.icon, required this.text});
  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 14, color: Colors.grey.shade600),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            text,
            style: TextStyle(fontSize: 11, color: Colors.grey.shade700, height: 1.4),
          ),
        ),
      ],
    );
  }
}
