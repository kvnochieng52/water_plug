import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/api/directory_api.dart';

/// Glovo-style quantity picker. Opens from any product tap, lets the user
/// pick how many units they want (with live total), and continues to the
/// full order form.
Future<void> openQuantitySheet(
  BuildContext context,
  RemoteProduct product, {
  String? address,
  double? lat,
  double? lng,
}) async {
  final qty = await showModalBottomSheet<int>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (_) => _QuantitySheet(product: product),
  );
  if (qty == null || !context.mounted) return;
  final url = orderRouteFor(
    product,
    address: address,
    lat: lat,
    lng: lng,
  );
  context.push('$url&qty=$qty');
}

class _QuantitySheet extends StatefulWidget {
  const _QuantitySheet({required this.product});
  final RemoteProduct product;

  @override
  State<_QuantitySheet> createState() => _QuantitySheetState();
}

class _QuantitySheetState extends State<_QuantitySheet> {
  int _qty = 1;

  @override
  Widget build(BuildContext context) {
    final p = widget.product;
    final total = p.priceKes * _qty;

    return SafeArea(
      top: false,
      child: Padding(
        padding: EdgeInsets.only(
          left: 20,
          right: 20,
          top: 14,
          bottom: 20 + MediaQuery.of(context).viewInsets.bottom,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Drag handle
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.grey.shade300,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 14),

            // Product header
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: SizedBox(
                    width: 72,
                    height: 72,
                    child: _PhotoOrPlaceholder(product: p),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        p.capacityLabel,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Row(
                        children: [
                          _SupplierDot(
                            url: p.supplierLogoUrl,
                            fallback: p.supplierName,
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              p.supplierName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 12,
                                color: Colors.grey.shade700,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'KES ${p.priceKes.toStringAsFixed(0)} per ${formatLitres(p.litres)}',
                        style: TextStyle(
                          fontSize: 12,
                          color: Colors.grey.shade700,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),

            if ((p.description ?? '').isNotEmpty) ...[
              const SizedBox(height: 12),
              Text(
                p.description!,
                style: TextStyle(fontSize: 13, color: Colors.grey.shade700),
              ),
            ],

            const SizedBox(height: 18),

            // Quantity stepper
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'Quantity',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                  ),
                ),
                _StepButton(
                  icon: Icons.remove,
                  enabled: _qty > 1,
                  onTap: () => setState(() => _qty--),
                ),
                SizedBox(
                  width: 54,
                  child: Text(
                    '$_qty',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                _StepButton(
                  icon: Icons.add,
                  enabled: _qty < 999,
                  onTap: () => setState(() => _qty++),
                ),
              ],
            ),

            const SizedBox(height: 10),
            // Total volume hint
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: Colors.blue.shade50,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                children: [
                  const Icon(Icons.local_drink,
                      size: 16, color: Color(0xFF1976D2)),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Total volume: ${formatLitres(p.litres * _qty)}',
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF1976D2),
                      ),
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 16),
            const Divider(height: 1),
            const SizedBox(height: 14),

            Row(
              children: [
                const Text('Total',
                    style: TextStyle(fontSize: 14, color: Colors.grey)),
                const Spacer(),
                Text(
                  'KES ${total.toStringAsFixed(0)}',
                  style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF00A651),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),

            FilledButton.icon(
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(50),
                backgroundColor: const Color(0xFF00A651),
                textStyle: const TextStyle(
                    fontWeight: FontWeight.bold, fontSize: 15),
              ),
              icon: const Icon(Icons.arrow_forward),
              label: Text(_qty == 1 ? 'Continue' : 'Continue · $_qty items'),
              onPressed: () => Navigator.of(context).pop(_qty),
            ),
          ],
        ),
      ),
    );
  }
}

class _StepButton extends StatelessWidget {
  const _StepButton({
    required this.icon,
    required this.enabled,
    required this.onTap,
  });
  final IconData icon;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final bg = enabled ? const Color(0xFF00A651) : Colors.grey.shade300;
    return InkWell(
      onTap: enabled ? onTap : null,
      borderRadius: BorderRadius.circular(999),
      child: Container(
        width: 36,
        height: 36,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: bg,
          shape: BoxShape.circle,
        ),
        child: Icon(icon, color: Colors.white, size: 20),
      ),
    );
  }
}

class _PhotoOrPlaceholder extends StatelessWidget {
  const _PhotoOrPlaceholder({required this.product});
  final RemoteProduct product;

  @override
  Widget build(BuildContext context) {
    final url = product.photoUrl;
    if (url != null && url.isNotEmpty) {
      return Image.network(url,
          fit: BoxFit.cover,
          errorBuilder: (_, _, _) => _placeholder());
    }
    return _placeholder();
  }

  Widget _placeholder() => Container(
        color: Colors.blue.shade50,
        alignment: Alignment.center,
        child: const Icon(Icons.local_drink,
            color: Color(0xFF1976D2), size: 32),
      );
}

class _SupplierDot extends StatelessWidget {
  const _SupplierDot({required this.url, required this.fallback});
  final String? url;
  final String fallback;

  @override
  Widget build(BuildContext context) {
    const size = 18.0;
    if (url != null && url!.isNotEmpty) {
      return ClipOval(
        child: Image.network(
          url!,
          width: size,
          height: size,
          fit: BoxFit.cover,
          errorBuilder: (_, _, _) => _initials(size),
        ),
      );
    }
    return _initials(size);
  }

  Widget _initials(double s) {
    final first =
        fallback.trim().isEmpty ? '?' : fallback.trim()[0].toUpperCase();
    return Container(
      width: s,
      height: s,
      alignment: Alignment.center,
      decoration: const BoxDecoration(
        color: Color(0xFF1976D2),
        shape: BoxShape.circle,
      ),
      child: Text(
        first,
        style: TextStyle(
          color: Colors.white,
          fontSize: s * 0.55,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }
}
