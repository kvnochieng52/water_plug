import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/mock/mock_store.dart';
import '../payments/mpesa_payment_sheet.dart';

class RequestWaterScreen extends ConsumerStatefulWidget {
  const RequestWaterScreen({super.key, this.supplierId});
  final int? supplierId;

  @override
  ConsumerState<RequestWaterScreen> createState() => _RequestWaterScreenState();
}

class _RequestWaterScreenState extends ConsumerState<RequestWaterScreen> {
  int? _areaId;
  int? _capacityId;
  final _address = TextEditingController();
  final _guestName = TextEditingController();
  final _guestPhone = TextEditingController();

  @override
  void dispose() {
    _address.dispose();
    _guestName.dispose();
    _guestPhone.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final store = ref.read(mockStoreProvider);
    if (_areaId == null || _capacityId == null || _address.text.trim().isEmpty) {
      _snack('Fill area, capacity and delivery address');
      return;
    }

    // Pre-selected supplier flow — pay first, then create the order.
    if (widget.supplierId != null) {
      final supplier = store.supplierById(widget.supplierId!);
      if (supplier == null || !supplier.capacityPrices.containsKey(_capacityId)) {
        _snack('This supplier does not offer that capacity');
        return;
      }
      if (store.currentUser == null &&
          (_guestName.text.trim().isEmpty || _guestPhone.text.trim().isEmpty)) {
        _snack('Enter your name and phone to continue as guest');
        return;
      }
      final price = supplier.capacityPrices[_capacityId]!;
      final result = await showMpesaPayment(
        context: context,
        amountKes: price,
        purpose: 'Water delivery • ${store.supplierName(supplier)}',
        defaultPhone: store.currentUser?.phone ??
            (_guestPhone.text.trim().isEmpty ? null : _guestPhone.text.trim()),
      );
      if (!mounted) return;
      if (result == null || !result.isSuccess) return;

      final order = store.createPaidOrder(
        areaId: _areaId!,
        capacityId: _capacityId!,
        supplierId: widget.supplierId!,
        address: _address.text.trim(),
        mpesaRef: result.transactionCode ?? '',
        guestName: _guestName.text.trim(),
        guestPhone: _guestPhone.text.trim(),
      );
      if (!mounted) return;
      context.go('/consumer/orders/${order.id}');
      return;
    }

    // Nearby flow — the picker will open M-Pesa before each booking.
    context.push(
      '/consumer/nearby?area=$_areaId&cap=$_capacityId'
      '&addr=${Uri.encodeComponent(_address.text.trim())}'
      '&gname=${Uri.encodeComponent(_guestName.text.trim())}'
      '&gphone=${Uri.encodeComponent(_guestPhone.text.trim())}',
    );
  }

  void _snack(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  @override
  Widget build(BuildContext context) {
    final store = ref.watch(mockStoreProvider);
    final preSelected =
        widget.supplierId == null ? null : store.supplierById(widget.supplierId!);
    final isGuest = store.currentUser == null;

    return Scaffold(
      appBar: AppBar(title: const Text('Request water')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (preSelected != null)
            Card(
              color: Colors.blue.shade50,
              child: ListTile(
                leading: CircleAvatar(
                  backgroundColor: store.supplierColor(preSelected),
                  child: Text(
                    store.supplierInitials(preSelected),
                    style: const TextStyle(color: Colors.white),
                  ),
                ),
                title: Text(store.supplierName(preSelected)),
                subtitle: const Text('Booking directly'),
              ),
            ),
          const SizedBox(height: 12),
          DropdownButtonFormField<int>(
            initialValue: _areaId,
            decoration: const InputDecoration(
              labelText: 'Area',
              border: OutlineInputBorder(),
            ),
            items: store.areas
                .map((a) => DropdownMenuItem<int>(
                      value: a.id,
                      child: Text('${a.name} (${a.region})'),
                    ))
                .toList(),
            onChanged: (v) => setState(() => _areaId = v),
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<int>(
            initialValue: _capacityId,
            decoration: const InputDecoration(
              labelText: 'Capacity',
              border: OutlineInputBorder(),
            ),
            items: store.capacities
                .where((c) =>
                    preSelected == null ||
                    preSelected.capacityPrices.containsKey(c.id))
                .map((c) => DropdownMenuItem<int>(
                      value: c.id,
                      child: Text(
                        preSelected == null
                            ? c.label
                            : '${c.label} — KES ${preSelected.capacityPrices[c.id]!.toStringAsFixed(0)}',
                      ),
                    ))
                .toList(),
            onChanged: (v) => setState(() => _capacityId = v),
          ),
          const SizedBox(height: 12),
          const _MapPlaceholder(),
          const SizedBox(height: 12),
          TextField(
            controller: _address,
            decoration: const InputDecoration(
              labelText: 'Delivery address',
              hintText: 'e.g. Rhapta Road, Apartment 4B',
              border: OutlineInputBorder(),
            ),
          ),
          if (isGuest) ...[
            const SizedBox(height: 24),
            const Text('Your contact details',
                style: TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            TextField(
              controller: _guestName,
              decoration: const InputDecoration(
                labelText: 'Your name',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _guestPhone,
              keyboardType: TextInputType.phone,
              decoration: const InputDecoration(
                labelText: 'Phone number',
                hintText: '+254 7xx xxx xxx',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'No account needed — sign in later to keep your order history.',
              style: TextStyle(color: Colors.grey.shade700, fontSize: 12),
            ),
          ],
          const SizedBox(height: 24),
          FilledButton.icon(
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(52),
              backgroundColor: preSelected == null
                  ? null
                  : const Color(0xFF00A651),
            ),
            icon: Icon(preSelected == null ? Icons.search : Icons.payments),
            label: Text(preSelected == null
                ? 'Find suppliers'
                : 'Pay & book with M-Pesa'),
            onPressed: _submit,
          ),
        ],
      ),
    );
  }
}

class _MapPlaceholder extends StatelessWidget {
  const _MapPlaceholder();

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: Container(
        height: 180,
        decoration: BoxDecoration(
          border: Border.all(color: Colors.grey.shade400),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Stack(
          children: [
            Positioned.fill(
              child: CustomPaint(painter: _MapPainter()),
            ),
            const Center(
              child: Icon(
                Icons.location_pin,
                color: Color(0xFFEA4335),
                size: 44,
              ),
            ),
            Positioned(
              top: 8,
              left: 8,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(4),
                  boxShadow: const [
                    BoxShadow(
                      color: Colors.black26,
                      blurRadius: 2,
                      offset: Offset(0, 1),
                    ),
                  ],
                ),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.map_outlined, size: 14, color: Colors.black87),
                    SizedBox(width: 4),
                    Text(
                      'Google Maps',
                      style: TextStyle(
                        fontSize: 11,
                        color: Colors.black87,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Positioned(
              bottom: 8,
              right: 8,
              child: Column(
                children: [
                  _mapButton(Icons.add),
                  const SizedBox(height: 4),
                  _mapButton(Icons.remove),
                ],
              ),
            ),
            Positioned(
              bottom: 8,
              left: 8,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.9),
                  borderRadius: BorderRadius.circular(4),
                ),
                child: const Text(
                  'Pick location',
                  style: TextStyle(fontSize: 11, color: Colors.black87),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _mapButton(IconData icon) {
    return Container(
      width: 28,
      height: 28,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(4),
        boxShadow: const [
          BoxShadow(
            color: Colors.black26,
            blurRadius: 2,
            offset: Offset(0, 1),
          ),
        ],
      ),
      child: Icon(icon, size: 16, color: Colors.black87),
    );
  }
}

class _MapPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final bg = Paint()..color = const Color(0xFFE8EEE4);
    canvas.drawRect(Offset.zero & size, bg);

    final block = Paint()..color = const Color(0xFFF1EDE4);
    canvas.drawRect(
      Rect.fromLTWH(0, 0, size.width * 0.55, size.height * 0.45),
      block,
    );
    canvas.drawRect(
      Rect.fromLTWH(
        size.width * 0.6,
        size.height * 0.55,
        size.width * 0.4,
        size.height * 0.45,
      ),
      block,
    );

    final water = Paint()..color = const Color(0xFFBFD8EA);
    canvas.drawRect(
      Rect.fromLTWH(
        size.width * 0.75,
        0,
        size.width * 0.25,
        size.height * 0.35,
      ),
      water,
    );

    final roadWide = Paint()
      ..color = Colors.white
      ..strokeWidth = 10
      ..strokeCap = StrokeCap.square;
    canvas.drawLine(
      Offset(0, size.height * 0.5),
      Offset(size.width, size.height * 0.5),
      roadWide,
    );
    canvas.drawLine(
      Offset(size.width * 0.58, 0),
      Offset(size.width * 0.58, size.height),
      roadWide,
    );

    final roadThin = Paint()
      ..color = Colors.white
      ..strokeWidth = 4;
    canvas.drawLine(
      Offset(0, size.height * 0.2),
      Offset(size.width * 0.58, size.height * 0.2),
      roadThin,
    );
    canvas.drawLine(
      Offset(size.width * 0.2, size.height * 0.5),
      Offset(size.width * 0.2, size.height),
      roadThin,
    );
    canvas.drawLine(
      Offset(size.width * 0.58, size.height * 0.75),
      Offset(size.width, size.height * 0.75),
      roadThin,
    );

    final dashed = Paint()
      ..color = Colors.grey.shade300
      ..strokeWidth = 1;
    const dash = 6.0;
    for (double x = 0; x < size.width; x += dash * 2) {
      canvas.drawLine(
        Offset(x, size.height * 0.5),
        Offset(x + dash, size.height * 0.5),
        dashed,
      );
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
