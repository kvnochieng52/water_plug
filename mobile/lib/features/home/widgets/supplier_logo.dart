import 'dart:io';

import 'package:flutter/material.dart';

import '../../../core/mock/models.dart';
import '../../../core/mock/mock_store.dart';

/// Branded circular logo. Shows the supplier-uploaded image when they have
/// one, otherwise falls back to initials on a deterministic colour.
class SupplierLogo extends StatelessWidget {
  const SupplierLogo({
    super.key,
    required this.store,
    required this.supplier,
    this.size = 48,
  });

  final MockStore store;
  final MockSupplier supplier;
  final double size;

  @override
  Widget build(BuildContext context) {
    final path = supplier.logoPath;
    if (path != null && path.isNotEmpty && File(path).existsSync()) {
      return ClipOval(
        child: Image.file(
          File(path),
          width: size,
          height: size,
          fit: BoxFit.cover,
          errorBuilder: (_, _, _) => _initials(),
        ),
      );
    }
    return _initials();
  }

  Widget _initials() {
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: store.supplierColor(supplier),
        shape: BoxShape.circle,
      ),
      child: Text(
        store.supplierInitials(supplier),
        style: TextStyle(
          color: Colors.white,
          fontSize: size * 0.4,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }
}
