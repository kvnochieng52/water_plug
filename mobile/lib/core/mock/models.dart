class MockArea {
  const MockArea({required this.id, required this.name, required this.region});
  final int id;
  final String name;
  final String region;
}

class MockCapacity {
  const MockCapacity({required this.id, required this.litres, required this.label});
  final int id;
  final int litres;
  final String label;
}

class MockUser {
  MockUser({
    required this.id,
    required this.phone,
    required this.name,
    required this.role,
    this.email,
    this.password,
  });
  final int id;
  final String phone;
  String name;
  String role;
  String? email;
  String? password;
}

class SupplierBranch {
  SupplierBranch({
    required this.label,
    required this.address,
    required this.lat,
    required this.lng,
  });

  /// "Main", "Westlands branch", etc. Free-form label shown to consumers.
  String label;
  String address;
  double lat;
  double lng;
}

class MockSupplier {
  MockSupplier({
    required this.id,
    required this.userId,
    required this.createdAt,
    this.businessName,
    this.tagline,
    this.idNumber,
    this.logoPath,
    this.status = 'pending_approval',
    this.available = false,
    this.ratingAvg = 0,
    this.ratingCount = 0,
    this.registrationPaidAt,
    required this.areaIds,
    required this.capacityPrices,
    List<SupplierBranch>? branches,
  }) : branches = branches ?? <SupplierBranch>[];

  final int id;
  final int userId;
  final DateTime createdAt;
  String? businessName;
  String? tagline;
  String? idNumber;
  // Local file path to a supplier-uploaded logo. Null = fall back to initials.
  String? logoPath;
  String status;
  bool available;
  double ratingAvg;
  int ratingCount;
  DateTime? registrationPaidAt;
  Set<int> areaIds;
  Map<int, double> capacityPrices;
  // Branches / service locations picked on the map. The first one is treated
  // as the headquarters when listings need a single coordinate.
  List<SupplierBranch> branches;
}

class MockConsumer {
  MockConsumer({required this.id, required this.userId});
  final int id;
  final int userId;
}

enum OrderStatus { pending, accepted, declined, enRoute, delivered, paid, cancelled }

extension OrderStatusX on OrderStatus {
  String get wire => switch (this) {
        OrderStatus.pending => 'pending',
        OrderStatus.accepted => 'accepted',
        OrderStatus.declined => 'declined',
        OrderStatus.enRoute => 'en_route',
        OrderStatus.delivered => 'delivered',
        OrderStatus.paid => 'paid',
        OrderStatus.cancelled => 'cancelled',
      };

  String get label => switch (this) {
        OrderStatus.pending => 'Pending',
        OrderStatus.accepted => 'Accepted',
        OrderStatus.declined => 'Declined',
        OrderStatus.enRoute => 'On the way',
        OrderStatus.delivered => 'Delivered',
        OrderStatus.paid => 'Paid',
        OrderStatus.cancelled => 'Cancelled',
      };
}

class MockOrder {
  MockOrder({
    required this.id,
    required this.reference,
    required this.consumerId,
    required this.supplierId,
    required this.areaId,
    required this.capacityId,
    required this.priceKes,
    required this.commissionKes,
    required this.deliveryAddress,
    required this.createdAt,
    this.status = OrderStatus.pending,
    this.notes,
  });

  final int id;
  final String reference;
  final int consumerId;
  int? supplierId;
  final int areaId;
  final int capacityId;
  final double priceKes;
  final double commissionKes;
  final String deliveryAddress;
  final DateTime createdAt;
  OrderStatus status;
  DateTime? acceptedAt;
  DateTime? enRouteAt;
  DateTime? deliveredAt;
  DateTime? paidAt;
  int? reviewStars;
  String? reviewComment;
  String? notes;
}

class NearbySupplier {
  NearbySupplier({
    required this.supplierId,
    required this.name,
    required this.phone,
    required this.ratingAvg,
    required this.ratingCount,
    required this.priceKes,
  });
  final int supplierId;
  final String name;
  final String phone;
  final double ratingAvg;
  final int ratingCount;
  final double priceKes;
}
