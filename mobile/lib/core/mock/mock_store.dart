import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/legacy.dart';

import '../session/session_store.dart';
import 'models.dart';

/// Single source of truth for the offline prototype. Holds all demo data and
/// exposes mutation methods that mirror what the real API would do.
class MockStore extends ChangeNotifier {
  MockStore() {
    _seed();
  }

  final _rand = Random();
  final _session = SessionStore();

  /// Restore a signed-in session from disk, if any. Call once at app startup
  /// before the router mounts so users who closed the app stay logged in.
  Future<void> bootstrapSession() async {
    final saved = await _session.load();
    if (saved == null) return;
    // Reuse the existing registration logic so all the local book-keeping
    // (supplier/consumer records, user list) stays consistent with what the
    // user already had at sign-in time.
    if (saved.role == 'supplier') {
      registerSupplier(
        name: saved.name,
        phone: saved.phone,
        password: saved.password,
      );
      // Existing supplier on the backend — skip the first-run products gate
      // that the router enforces for brand-new accounts.
      if (saved.remoteSupplierId != null) {
        payRegistration();
      }
    } else {
      registerConsumer(
        name: saved.name,
        phone: saved.phone,
        password: saved.password,
      );
    }
    _authToken = saved.token;
    _remoteSupplierId = saved.remoteSupplierId;
    notifyListeners();
  }

  Future<void> _persistSession() async {
    final user = _currentUser;
    final token = _authToken;
    if (user == null || token == null || user.password == null) {
      await _session.clear();
      return;
    }
    await _session.save(
      SavedSession(
        name: user.name,
        phone: user.phone,
        role: user.role,
        password: user.password!,
        token: token,
        remoteSupplierId: _remoteSupplierId,
      ),
    );
  }

  // ---------- state ----------
  final List<MockArea> _areas = [];
  final List<MockCapacity> _capacities = [];
  final List<MockUser> _users = [];
  final List<MockSupplier> _suppliers = [];
  final List<MockConsumer> _consumers = [];
  final List<MockOrder> _orders = [];

  int _nextUserId = 1;
  int _nextSupplierId = 1;
  int _nextConsumerId = 1;
  int _nextOrderId = 1;

  MockUser? _currentUser;
  int? _guestConsumerId;

  double commissionPct = 5;
  double registrationFeeKes = 200;

  /// Sanctum token returned by the backend on register / login. Needed so
  /// authenticated endpoints (profile edit, orders, etc.) can authorise.
  String? _authToken;
  String? get authToken => _authToken;
  void setAuthToken(String? token) {
    _authToken = token;
    _persistSession();
    notifyListeners();
  }

  /// Remote supplier id (from the backend DB). Different from the mock-store
  /// id. Set when the supplier registers or logs in so edits target the
  /// correct DB row.
  int? _remoteSupplierId;
  int? get remoteSupplierId => _remoteSupplierId;
  void setRemoteSupplierId(int? id) {
    _remoteSupplierId = id;
    _persistSession();
    notifyListeners();
  }

   /// Favourite supplier ids for the current signed-in consumer. The mobile
  /// UI reads this to decide whether a heart icon is filled. Loaded from
  /// the server on sign-in (see FavouritesApi.ids) and toggled optimistically.
  final Set<int> _favouriteSupplierIds = {};
  Set<int> get favouriteSupplierIds => Set.unmodifiable(_favouriteSupplierIds);
  bool isFavourite(int supplierId) => _favouriteSupplierIds.contains(supplierId);
  void setFavouriteSupplierIds(Iterable<int> ids) {
    _favouriteSupplierIds
      ..clear()
      ..addAll(ids);
    notifyListeners();
  }
  void setFavouriteLocal(int supplierId, bool favourite) {
    if (favourite) {
      _favouriteSupplierIds.add(supplierId);
    } else {
      _favouriteSupplierIds.remove(supplierId);
    }
    notifyListeners();
  }

  /// Last error from a registration/sign-in attempt. UI can surface it.
  String? _lastAuthError;
  String? get lastAuthError => _lastAuthError;

  // ---------- accessors ----------
  List<MockArea> get areas => List.unmodifiable(_areas);
  List<MockCapacity> get capacities => List.unmodifiable(_capacities);
  List<MockSupplier> get suppliers => List.unmodifiable(_suppliers);
  MockUser? get currentUser => _currentUser;

  MockSupplier? supplierForUser(int userId) =>
      _suppliers.where((s) => s.userId == userId).cast<MockSupplier?>().firstWhere((_) => true, orElse: () => null);

  MockConsumer? consumerForUser(int userId) =>
      _consumers.where((c) => c.userId == userId).cast<MockConsumer?>().firstWhere((_) => true, orElse: () => null);

  MockSupplier? supplierById(int id) =>
      _suppliers.where((s) => s.id == id).cast<MockSupplier?>().firstWhere((_) => true, orElse: () => null);

  MockArea areaById(int id) => _areas.firstWhere((a) => a.id == id);
  MockCapacity capacityById(int id) => _capacities.firstWhere((c) => c.id == id);
  MockUser userById(int id) => _users.firstWhere((u) => u.id == id);

  /// Suppliers newest first — for the home screen "recently added" rail.
  List<MockSupplier> recentSuppliers({int limit = 10}) {
    final list = _suppliers
        .where((s) => s.status == 'approved' && s.registrationPaidAt != null)
        .toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return list.take(limit).toList();
  }

  /// Text search across business name and the names of areas each supplier serves.
  List<MockSupplier> searchSuppliers(String query) {
    final q = query.trim().toLowerCase();
    if (q.isEmpty) return recentSuppliers(limit: 100);
    return _suppliers.where((s) {
      if (s.status != 'approved') return false;
      final name = (s.businessName ?? userById(s.userId).name).toLowerCase();
      final tagline = s.tagline?.toLowerCase() ?? '';
      if (name.contains(q) || tagline.contains(q)) return true;
      return s.areaIds.any((id) => areaById(id).name.toLowerCase().contains(q));
    }).toList();
  }

  List<MockSupplier> suppliersInArea(int areaId) =>
      _suppliers.where((s) => s.status == 'approved' && s.areaIds.contains(areaId)).toList();

  String supplierName(MockSupplier s) => s.businessName ?? userById(s.userId).name;

  /// Deterministic branded colour for a supplier based on their name.
  Color supplierColor(MockSupplier s) {
    const palette = [
      Color(0xFF1976D2),
      Color(0xFF00897B),
      Color(0xFF6A1B9A),
      Color(0xFFEF6C00),
      Color(0xFFC62828),
      Color(0xFF2E7D32),
      Color(0xFF455A64),
      Color(0xFFAD1457),
    ];
    final name = supplierName(s);
    final sum = name.codeUnits.fold<int>(0, (a, b) => a + b);
    return palette[sum % palette.length];
  }

  String supplierInitials(MockSupplier s) {
    final parts = supplierName(s).trim().split(RegExp(r'\s+'));
    if (parts.isEmpty) return '?';
    if (parts.length == 1) return parts.first.substring(0, 1).toUpperCase();
    return (parts.first.substring(0, 1) + parts.last.substring(0, 1)).toUpperCase();
  }

  // ---------- seeding ----------
  void _seed() {
    _areas.addAll(const [
      MockArea(id: 1, name: 'Westlands', region: 'Nairobi'),
      MockArea(id: 2, name: 'Kilimani', region: 'Nairobi'),
      MockArea(id: 3, name: 'Karen', region: 'Nairobi'),
      MockArea(id: 4, name: 'Ruaka', region: 'Kiambu'),
      MockArea(id: 5, name: 'Ruiru', region: 'Kiambu'),
      MockArea(id: 6, name: 'Thika', region: 'Kiambu'),
    ]);

    _capacities.addAll(const [
      MockCapacity(id: 1, litres: 5000, label: '5 000 L'),
      MockCapacity(id: 2, litres: 10000, label: '10 000 L'),
      MockCapacity(id: 3, litres: 20000, label: '20 000 L'),
    ]);

    final now = DateTime.now();
    _seedSupplier(
      name: 'Juma Mwangi',
      phone: '+254700111001',
      business: 'Juma Water Bowsers',
      tagline: 'Fast, friendly deliveries since 2018',
      status: 'approved',
      available: true,
      rating: 4.6,
      ratingCount: 38,
      areaIds: {1, 2, 4},
      prices: {1: 3200, 2: 6000, 3: 11000},
      createdAt: now.subtract(const Duration(days: 60)),
    );
    _seedSupplier(
      name: 'Aisha Wanjiru',
      phone: '+254700111002',
      business: 'Maji Express',
      tagline: '24/7 bowser service across Nairobi',
      status: 'approved',
      available: true,
      rating: 4.8,
      ratingCount: 52,
      areaIds: {1, 2, 3},
      prices: {1: 3500, 2: 6500, 3: 12500},
      createdAt: now.subtract(const Duration(days: 30)),
    );
    _seedSupplier(
      name: 'Peter Otieno',
      phone: '+254700111003',
      business: 'Otieno Haulage',
      tagline: 'Family-owned. Big tanks, fair prices.',
      status: 'approved',
      available: true,
      rating: 4.2,
      ratingCount: 19,
      areaIds: {4, 5, 6},
      prices: {1: 3000, 2: 5500, 3: 10500},
      createdAt: now.subtract(const Duration(days: 14)),
    );
    _seedSupplier(
      name: 'Grace Nyambura',
      phone: '+254700111004',
      business: 'BlueDrop Water',
      tagline: 'Clean drinking water, certified lab reports',
      status: 'approved',
      available: true,
      rating: 4.9,
      ratingCount: 11,
      areaIds: {2, 3},
      prices: {1: 3800, 2: 7200},
      createdAt: now.subtract(const Duration(days: 4)),
    );
    _seedSupplier(
      name: 'Samuel Kamau',
      phone: '+254700111005',
      business: 'Kamau Bulk Water',
      tagline: 'Specialist in 20 000 L construction deliveries',
      status: 'approved',
      available: true,
      rating: 4.5,
      ratingCount: 6,
      areaIds: {5, 6},
      prices: {2: 5800, 3: 10800},
      createdAt: now.subtract(const Duration(days: 1)),
    );

    final consumerUser = _createUser(
      'Demo Consumer',
      '+254722000001',
      'consumer',
      password: 'password',
    );
    _consumers.add(MockConsumer(id: _nextConsumerId++, userId: consumerUser.id));
    _seedDemoOrders(consumerUser);
  }

  void _seedSupplier({
    required String name,
    required String phone,
    required String business,
    required String tagline,
    required String status,
    required bool available,
    required double rating,
    required int ratingCount,
    required Set<int> areaIds,
    required Map<int, double> prices,
    required DateTime createdAt,
  }) {
    final user = _createUser(name, phone, 'supplier', password: 'password');
    _suppliers.add(
      MockSupplier(
        id: _nextSupplierId++,
        userId: user.id,
        createdAt: createdAt,
        businessName: business,
        tagline: tagline,
        status: status,
        available: available,
        ratingAvg: rating,
        ratingCount: ratingCount,
        registrationPaidAt: createdAt,
        areaIds: areaIds,
        capacityPrices: prices,
      ),
    );
  }

  void _seedDemoOrders(MockUser consumerUser) {
    final consumer = _consumers.firstWhere((c) => c.userId == consumerUser.id);
    final paid = _createOrder(
      consumerId: consumer.id,
      supplierId: _suppliers.first.id,
      areaId: 1,
      capacityId: 2,
      price: 6000,
      address: 'Rhapta Road, Westlands',
    );
    paid.status = OrderStatus.paid;
    paid.acceptedAt = paid.createdAt.add(const Duration(minutes: 3));
    paid.enRouteAt = paid.createdAt.add(const Duration(minutes: 8));
    paid.deliveredAt = paid.createdAt.add(const Duration(minutes: 42));
    paid.paidAt = paid.createdAt.add(const Duration(minutes: 45));
    paid.reviewStars = 5;
    paid.reviewComment = 'On time, friendly driver.';
  }

  // ---------- auth ----------

  /// Phone + password sign-in. One form for both consumers and suppliers —
  /// the account's role drives where the router sends them next.
  bool signIn({required String phone, required String password}) {
    _lastAuthError = null;
    final normalised = _normalisePhone(phone);
    final match = _users.where((u) => u.phone == normalised).toList();
    if (match.isEmpty) {
      _lastAuthError = 'No account for that phone number.';
      notifyListeners();
      return false;
    }
    final user = match.first;
    if (user.password != null && user.password != password) {
      _lastAuthError = 'Wrong password.';
      notifyListeners();
      return false;
    }
    _currentUser = user;
    notifyListeners();
    return true;
  }

  /// Register a consumer (water buyer) and sign them in.
  bool registerConsumer({
    required String name,
    required String phone,
    required String password,
  }) {
    _lastAuthError = null;
    final normalised = _normalisePhone(phone);
    if (_users.any((u) => u.phone == normalised)) {
      _lastAuthError = 'An account with that phone already exists.';
      notifyListeners();
      return false;
    }
    final user = _createUser(name, normalised, 'consumer', password: password);
    _consumers.add(MockConsumer(id: _nextConsumerId++, userId: user.id));
    _currentUser = user;
    notifyListeners();
    return true;
  }

  /// Register a supplier and sign them in. A supplier shell record is created
  /// so the router can push them to onboarding where they fill in the rest.
  bool registerSupplier({
    required String name,
    required String phone,
    required String password,
    String? businessName,
    String? idNumber,
    String? logoPath,
    List<SupplierBranch>? branches,
  }) {
    _lastAuthError = null;
    final normalised = _normalisePhone(phone);
    if (_users.any((u) => u.phone == normalised)) {
      _lastAuthError = 'An account with that phone already exists.';
      notifyListeners();
      return false;
    }
    final user = _createUser(name, normalised, 'supplier', password: password);
    _suppliers.add(
      MockSupplier(
        id: _nextSupplierId++,
        userId: user.id,
        createdAt: DateTime.now(),
        businessName: businessName,
        idNumber: idNumber,
        logoPath: logoPath,
        areaIds: <int>{},
        capacityPrices: <int, double>{},
        branches: branches,
      ),
    );
    _currentUser = user;
    notifyListeners();
    return true;
  }

  void signOut() {
    _currentUser = null;
    _authToken = null;
    _remoteSupplierId = null;
    _session.clear();
    notifyListeners();
  }

  /// Switch to one of the demo accounts without going through OTP.
  void signInAs(int userId) {
    _currentUser = userById(userId);
    notifyListeners();
  }

  List<MockUser> demoAccounts() => _users
      .where((u) => u.phone.startsWith('+254700111') || u.phone == '+254722000001')
      .toList();

  // ---------- supplier onboarding ----------
  void updateSupplierProfile({
    String? businessName,
    String? idNumber,
    Set<int>? areaIds,
    Map<int, double>? capacityPrices,
  }) {
    final s = supplierForUser(_currentUser!.id)!;
    if (businessName != null && businessName.isNotEmpty) s.businessName = businessName;
    if (idNumber != null && idNumber.isNotEmpty) s.idNumber = idNumber;
    if (areaIds != null) s.areaIds = {...areaIds};
    if (capacityPrices != null) s.capacityPrices = {...capacityPrices};
    notifyListeners();
  }

  /// Fakes the M-Pesa STK push + callback round-trip.
  void payRegistration() {
    final s = supplierForUser(_currentUser!.id)!;
    s.registrationPaidAt = DateTime.now();
    s.status = 'approved'; // skip admin step for prototype
    s.available = true;
    notifyListeners();
  }

  void setAvailability(bool available) {
    final s = supplierForUser(_currentUser!.id)!;
    s.available = available;
    notifyListeners();
  }

  // ---------- consumer flow ----------
  List<NearbySupplier> nearby({required int areaId, required int capacityId}) {
    return _suppliers
        .where((s) =>
            s.status == 'approved' &&
            s.available &&
            s.areaIds.contains(areaId) &&
            s.capacityPrices.containsKey(capacityId))
        .map((s) => NearbySupplier(
              supplierId: s.id,
              name: supplierName(s),
              phone: userById(s.userId).phone,
              ratingAvg: s.ratingAvg,
              ratingCount: s.ratingCount,
              priceKes: s.capacityPrices[capacityId]!,
            ))
        .toList()
      ..sort((a, b) => b.ratingAvg.compareTo(a.ratingAvg));
  }

  /// Resolve the consumer to use for a new order. If nobody is signed in, we
  /// create (once) a lightweight guest account so the order has a valid owner.
  MockConsumer _resolveConsumer({String? guestName, String? guestPhone}) {
    final user = _currentUser;
    if (user != null) {
      return consumerForUser(user.id)!;
    }
    if (_guestConsumerId != null) {
      return _consumers.firstWhere((c) => c.id == _guestConsumerId);
    }
    final u = _createUser(
      guestName?.isNotEmpty == true ? guestName! : 'Guest',
      guestPhone?.isNotEmpty == true ? _normalisePhone(guestPhone!) : '+254000000000',
      'consumer',
    );
    final c = MockConsumer(id: _nextConsumerId++, userId: u.id);
    _consumers.add(c);
    _guestConsumerId = c.id;
    return c;
  }

  MockOrder createOrder({
    required int areaId,
    required int capacityId,
    required int supplierId,
    required String address,
    String? notes,
    String? guestName,
    String? guestPhone,
  }) {
    final consumer = _resolveConsumer(guestName: guestName, guestPhone: guestPhone);
    final supplier = supplierById(supplierId)!;
    final price = supplier.capacityPrices[capacityId]!;
    final order = _createOrder(
      consumerId: consumer.id,
      supplierId: supplierId,
      areaId: areaId,
      capacityId: capacityId,
      price: price,
      address: address,
      notes: notes,
    );
    notifyListeners();
    return order;
  }

  /// Creates an order that has already been paid for via M-Pesa upfront.
  /// The supplier auto-accepts (payment IS the confirmation); they only need
  /// to start the delivery.
  MockOrder createPaidOrder({
    required int areaId,
    required int capacityId,
    required int supplierId,
    required String address,
    required String mpesaRef,
    String? notes,
    String? guestName,
    String? guestPhone,
  }) {
    final order = createOrder(
      areaId: areaId,
      capacityId: capacityId,
      supplierId: supplierId,
      address: address,
      notes: notes,
      guestName: guestName,
      guestPhone: guestPhone,
    );
    final now = DateTime.now();
    order.status = OrderStatus.accepted;
    order.acceptedAt = now;
    order.paidAt = now;
    order.notes = [if (order.notes != null) order.notes!, 'M-Pesa: $mpesaRef']
        .join(' • ');
    notifyListeners();
    return order;
  }

  MockOrder _createOrder({
    required int consumerId,
    required int supplierId,
    required int areaId,
    required int capacityId,
    required double price,
    required String address,
    String? notes,
  }) {
    final commission = (price * commissionPct / 100).roundToDouble();
    final order = MockOrder(
      id: _nextOrderId++,
      reference: _ref(),
      consumerId: consumerId,
      supplierId: supplierId,
      areaId: areaId,
      capacityId: capacityId,
      priceKes: price,
      commissionKes: commission,
      deliveryAddress: address,
      createdAt: DateTime.now(),
      notes: notes,
    );
    _orders.add(order);
    return order;
  }

  /// All orders visible from the "current user or guest" context.
  List<MockOrder> ordersForCurrentConsumer() {
    final userId = _currentUser?.id;
    if (userId != null) {
      final c = consumerForUser(userId);
      if (c != null) return ordersForConsumer(c.id);
    }
    if (_guestConsumerId != null) {
      return ordersForConsumer(_guestConsumerId!);
    }
    return const [];
  }

  List<MockOrder> ordersForConsumer(int consumerId) =>
      _orders.where((o) => o.consumerId == consumerId).toList().reversed.toList();

  List<MockOrder> ordersForSupplier(int supplierId) =>
      _orders.where((o) => o.supplierId == supplierId).toList().reversed.toList();

  /// Count the current consumer's orders in the given statuses. Returns 0 if
  /// nobody is signed in, so dashboards can still render cleanly.
  int consumerOrdersCount(Set<OrderStatus> statuses) {
    final list = ordersForCurrentConsumer();
    return list.where((o) => statuses.contains(o.status)).length;
  }

  /// Same for a supplier — counts their orders in the given statuses.
  int supplierOrdersCount(int supplierId, Set<OrderStatus> statuses) =>
      _orders
          .where((o) => o.supplierId == supplierId && statuses.contains(o.status))
          .length;

  void acceptOrder(int orderId) => _transition(orderId, OrderStatus.accepted,
      guard: (o) => o.status == OrderStatus.pending, stamp: (o) => o.acceptedAt = DateTime.now());

  void declineOrder(int orderId) {
    final o = _orders.firstWhere((o) => o.id == orderId);
    if (o.status != OrderStatus.pending) return;
    o.status = OrderStatus.declined;
    o.supplierId = null;
    notifyListeners();
  }

  void markEnRoute(int orderId) => _transition(orderId, OrderStatus.enRoute,
      guard: (o) => o.status == OrderStatus.accepted, stamp: (o) => o.enRouteAt = DateTime.now());

  void markDelivered(int orderId) => _transition(orderId, OrderStatus.delivered,
      guard: (o) => o.status == OrderStatus.accepted || o.status == OrderStatus.enRoute,
      stamp: (o) => o.deliveredAt = DateTime.now());

  void confirmPaid(int orderId) => _transition(orderId, OrderStatus.paid,
      guard: (o) => o.status == OrderStatus.delivered, stamp: (o) => o.paidAt = DateTime.now());

  void addReview({required int orderId, required int stars, String? comment}) {
    final o = _orders.firstWhere((o) => o.id == orderId);
    final canReview = o.reviewStars == null &&
        o.paidAt != null &&
        (o.status == OrderStatus.delivered || o.status == OrderStatus.paid);
    if (!canReview) return;
    o.reviewStars = stars;
    o.reviewComment = comment;
    final s = supplierById(o.supplierId!)!;
    final newCount = s.ratingCount + 1;
    s.ratingAvg = ((s.ratingAvg * s.ratingCount) + stars) / newCount;
    s.ratingCount = newCount;
    notifyListeners();
  }

  void _transition(int orderId, OrderStatus next,
      {required bool Function(MockOrder) guard, required void Function(MockOrder) stamp}) {
    final o = _orders.firstWhere((o) => o.id == orderId);
    if (!guard(o)) return;
    o.status = next;
    stamp(o);
    notifyListeners();
  }

  // ---------- helpers ----------
  MockUser _createUser(String name, String phone, String role, {String? password}) {
    final user = MockUser(
      id: _nextUserId++,
      phone: phone,
      name: name,
      role: role,
      password: password,
    );
    _users.add(user);
    return user;
  }

  String _ref() {
    const chars = 'ABCDEFGHJKMNPQRSTUVWXYZ23456789';
    return List.generate(8, (_) => chars[_rand.nextInt(chars.length)]).join();
  }

  String _normalisePhone(String raw) {
    final digits = raw.replaceAll(RegExp(r'\D'), '');
    final rest = digits.startsWith('0') ? '254${digits.substring(1)}' : digits;
    return '+$rest';
  }
}

final mockStoreProvider = ChangeNotifierProvider<MockStore>((_) => MockStore());
