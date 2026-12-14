import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/api/auth_api.dart';
import '../../core/api/directory_api.dart';
import '../../core/api/orders_api.dart';
import '../../core/mock/mock_store.dart';
import '../common/order_chat_sheet.dart';

Future<void> _dialPhone(BuildContext context, String phone) async {
  final uri = Uri(scheme: 'tel', path: phone.replaceAll(' ', ''));
  if (!await launchUrl(uri)) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not open dialer for $phone')),
      );
    }
  }
}

/// Backend-driven order detail. Loads the full lifecycle, exposes the
/// acknowledge / cancel / review actions based on the server's flags.
class BackendOrderDetailScreen extends ConsumerStatefulWidget {
  const BackendOrderDetailScreen({super.key, required this.orderId});
  final int orderId;

  @override
  ConsumerState<BackendOrderDetailScreen> createState() =>
      _BackendOrderDetailScreenState();
}

class _BackendOrderDetailScreenState
    extends ConsumerState<BackendOrderDetailScreen> {
  final _api = OrdersApi();
  bool _loading = true;
  String? _error;
  RemoteOrderDetail? _data;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final token = ref.read(mockStoreProvider).authToken;
    if (token == null) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = 'You need to sign in to see this order.';
      });
      return;
    }
    try {
      final data = await _api.fetchOrder(token: token, orderId: widget.orderId);
      if (!mounted) return;
      setState(() {
        _data = data;
        _loading = false;
        _error = null;
      });
    } on AuthApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = e.message;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = 'Could not reach the server.';
      });
    }
  }

  Future<void> _acknowledge() async {
    final token = ref.read(mockStoreProvider).authToken;
    if (token == null) return;
    final note = await _askForNote(
      title: 'Confirm delivery',
      message:
          'Did you receive the water? You only need to acknowledge — no payment through the app.',
      hint: 'Optional note (e.g. clean water, friendly driver)',
      okLabel: 'Yes, I received it',
    );
    if (note == null) return; // cancelled
    try {
      await _api.acknowledge(
          token: token, orderId: widget.orderId, note: note.isEmpty ? null : note);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Delivery acknowledged. Thanks!'),
          backgroundColor: Color(0xFF00A651),
        ),
      );
      _load();
    } on AuthApiException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message), backgroundColor: Colors.red),
      );
    }
  }

  Future<void> _cancel() async {
    final token = ref.read(mockStoreProvider).authToken;
    if (token == null) return;
    final reason = await _askForNote(
      title: 'Cancel order?',
      message: 'This is only possible while the supplier hasn’t accepted yet.',
      hint: 'Reason (optional)',
      okLabel: 'Cancel order',
      destructive: true,
    );
    if (reason == null) return;
    try {
      await _api.cancel(
          token: token,
          orderId: widget.orderId,
          reason: reason.isEmpty ? null : reason);
      if (!mounted) return;
      _load();
    } on AuthApiException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message), backgroundColor: Colors.red),
      );
    }
  }

  Future<String?> _askForNote({
    required String title,
    required String message,
    required String hint,
    required String okLabel,
    bool destructive = false,
  }) {
    final c = TextEditingController();
    return showDialog<String?>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(message),
            const SizedBox(height: 10),
            TextField(
              controller: c,
              decoration: InputDecoration(
                labelText: hint,
                border: const OutlineInputBorder(),
              ),
              maxLines: 2,
              maxLength: 300,
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Back'),
          ),
          FilledButton(
            style: destructive
                ? FilledButton.styleFrom(backgroundColor: Colors.red)
                : null,
            onPressed: () => Navigator.pop(ctx, c.text.trim()),
            child: Text(okLabel),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF7F9FC),
      appBar: AppBar(
        title: const Text('Order details'),
        backgroundColor: const Color(0xFF1976D2),
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            tooltip: 'Chat with supplier',
            icon: const Icon(Icons.chat_bubble_outline),
            onPressed: () => openOrderChat(context, widget.orderId),
          ),
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _loading ? null : _load,
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? _ErrorBlock(message: _error!, onRetry: _load)
              : _Content(
                  data: _data!,
                  onAcknowledge: _acknowledge,
                  onCancel: _cancel,
                  onSubmitReview: (stars, comment, photos) async {
                    final token = ref.read(mockStoreProvider).authToken;
                    if (token == null) return;
                    try {
                      await _api.review(
                        token: token,
                        orderId: widget.orderId,
                        stars: stars,
                        comment: comment,
                        photoPaths: photos,
                      );
                      if (!mounted) return;
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Thanks for the review!')),
                      );
                      _load();
                    } on AuthApiException catch (e) {
                      if (!mounted) return;
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                            content: Text(e.message),
                            backgroundColor: Colors.red),
                      );
                    }
                  },
                ),
    );
  }
}

// ----------------------------- content -----------------------------

class _Content extends StatelessWidget {
  const _Content({
    required this.data,
    required this.onAcknowledge,
    required this.onCancel,
    required this.onSubmitReview,
  });

  final RemoteOrderDetail data;
  final VoidCallback onAcknowledge;
  final VoidCallback onCancel;
  final void Function(int stars, String? comment, List<String> photos)
      onSubmitReview;

  @override
  Widget build(BuildContext context) {
    final o = data.order;
    return ListView(
      padding: EdgeInsets.zero,
      children: [
        _Header(order: o),
        Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _Timeline(order: o),
              const SizedBox(height: 14),
              _DetailsCard(order: o),
              const SizedBox(height: 14),
              if (data.canAcknowledge) ...[
                _AcknowledgeCard(onAcknowledge: onAcknowledge),
                const SizedBox(height: 14),
              ],
              if (data.canCancel) ...[
                _CancelCard(onCancel: onCancel),
                const SizedBox(height: 14),
              ],
              if (data.canReview) _ReviewForm(onSubmit: onSubmitReview),
              if (o.reviewStars != null) _ReviewSummary(order: o),
              if (_canReorder(o.status)) ...[
                const SizedBox(height: 14),
                _ReorderCard(order: o),
              ],
            ],
          ),
        ),
      ],
    );
  }

  static const _reorderableStatuses = {
    'completed',
    'delivered',
    'declined',
    'cancelled',
    'expired',
  };

  static bool _canReorder(String status) =>
      _reorderableStatuses.contains(status);
}

class _ReorderCard extends StatelessWidget {
  const _ReorderCard({required this.order});
  final RemoteOrder order;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(14),
      elevation: 1,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: const [
                Icon(Icons.replay, color: Color(0xFF00A651)),
                SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Order this again?',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            const Text(
              'One tap re-opens the order form with the same supplier, size, quantity, and address.',
              style: TextStyle(fontSize: 12),
            ),
            const SizedBox(height: 10),
            FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFF00A651),
                minimumSize: const Size.fromHeight(46),
              ),
              icon: const Icon(Icons.replay),
              label: const Text('Reorder'),
              onPressed: () {
                final route = reorderRouteFor(order);
                if (route != null) {
                  context.push(route);
                } else {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text(
                          'This order is missing details needed to reorder.'),
                    ),
                  );
                }
              },
            ),
          ],
        ),
      ),
    );
  }
}

// ----------------------------- header -----------------------------

class _Header extends StatelessWidget {
  const _Header({required this.order});
  final RemoteOrder order;

  @override
  Widget build(BuildContext context) {
    final meta = _statusMeta(order.status);
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 22),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [meta.darkColor, meta.lightColor],
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.15),
                  shape: BoxShape.circle,
                ),
                child: Icon(meta.icon, color: Colors.white),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      meta.label,
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 18,
                      ),
                    ),
                    Text(
                      meta.subtitle,
                      style: const TextStyle(color: Colors.white70, fontSize: 12),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              const Icon(Icons.receipt_long, color: Colors.white70, size: 14),
              const SizedBox(width: 6),
              Text(
                order.reference,
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(width: 16),
              const Icon(Icons.local_drink, color: Colors.white70, size: 14),
              const SizedBox(width: 6),
              Text(
                order.quantity > 1
                    ? '${formatLitres(order.litres)} · ×${order.quantity}'
                    : formatLitres(order.litres),
                style: const TextStyle(color: Colors.white, fontSize: 13),
              ),
              const Spacer(),
              Text(
                'KES ${order.priceKes.toStringAsFixed(0)}',
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                  fontSize: 16,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _StatusMeta {
  const _StatusMeta({
    required this.label,
    required this.subtitle,
    required this.icon,
    required this.darkColor,
    required this.lightColor,
  });
  final String label;
  final String subtitle;
  final IconData icon;
  final Color darkColor;
  final Color lightColor;
}

_StatusMeta _statusMeta(String status) {
  switch (status) {
    case 'pending':
      return const _StatusMeta(
        label: 'Waiting for supplier',
        subtitle: 'Supplier will accept or decline shortly.',
        icon: Icons.hourglass_top,
        darkColor: Color(0xFFFF8F00),
        lightColor: Color(0xFFFFB300),
      );
    case 'accepted':
      return const _StatusMeta(
        label: 'Accepted',
        subtitle: 'Supplier confirmed your order.',
        icon: Icons.check_circle_outline,
        darkColor: Color(0xFF0D47A1),
        lightColor: Color(0xFF42A5F5),
      );
    case 'en_route':
      return const _StatusMeta(
        label: 'On the way',
        subtitle: 'Your delivery is en route.',
        icon: Icons.local_shipping,
        darkColor: Color(0xFF283593),
        lightColor: Color(0xFF5C6BC0),
      );
    case 'delivered':
      return const _StatusMeta(
        label: 'Delivered',
        subtitle: 'Tap below to confirm you received it.',
        icon: Icons.task_alt,
        darkColor: Color(0xFF1B5E20),
        lightColor: Color(0xFF66BB6A),
      );
    case 'completed':
      return const _StatusMeta(
        label: 'Completed',
        subtitle: 'Thanks for using WaterPlug!',
        icon: Icons.verified,
        darkColor: Color(0xFF004D40),
        lightColor: Color(0xFF26A69A),
      );
    case 'cancelled':
      return const _StatusMeta(
        label: 'Cancelled',
        subtitle: 'This order was cancelled.',
        icon: Icons.cancel,
        darkColor: Color(0xFF616161),
        lightColor: Color(0xFFBDBDBD),
      );
    case 'declined':
      return const _StatusMeta(
        label: 'Declined',
        subtitle: 'The supplier couldn’t take this order.',
        icon: Icons.block,
        darkColor: Color(0xFFB71C1C),
        lightColor: Color(0xFFEF5350),
      );
    case 'expired':
      return const _StatusMeta(
        label: 'Expired',
        subtitle: 'No supplier accepted in time.',
        icon: Icons.schedule,
        darkColor: Color(0xFF424242),
        lightColor: Color(0xFF9E9E9E),
      );
    default:
      return _StatusMeta(
        label: status,
        subtitle: '',
        icon: Icons.info_outline,
        darkColor: Colors.grey.shade700,
        lightColor: Colors.grey.shade500,
      );
  }
}

// ----------------------------- timeline -----------------------------

class _Timeline extends StatelessWidget {
  const _Timeline({required this.order});
  final RemoteOrder order;

  @override
  Widget build(BuildContext context) {
    final steps = <(String label, bool done, String? at)>[
      ('Order placed', order.createdAt != null, _fmt(order.createdAt)),
      ('Supplier accepted', order.acceptedAt != null, _fmt(order.acceptedAt)),
      ('On the way', order.enRouteAt != null, _fmt(order.enRouteAt)),
      ('Delivered', order.deliveredAt != null, _fmt(order.deliveredAt)),
      (
        'You confirmed receipt',
        order.acknowledgedAt != null || order.completedAt != null,
        _fmt(order.acknowledgedAt ?? order.completedAt)
      ),
    ];

    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(14),
      elevation: 1,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Progress',
                style: TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(height: 10),
            for (var i = 0; i < steps.length; i++)
              _TimelineRow(
                label: steps[i].$1,
                done: steps[i].$2,
                at: steps[i].$3,
                isLast: i == steps.length - 1,
              ),
          ],
        ),
      ),
    );
  }

  static String? _fmt(DateTime? d) {
    if (d == null) return null;
    final local = d.toLocal();
    final hh = local.hour.toString().padLeft(2, '0');
    final mm = local.minute.toString().padLeft(2, '0');
    return '${local.day.toString().padLeft(2, '0')}/${local.month.toString().padLeft(2, '0')} $hh:$mm';
  }
}

class _TimelineRow extends StatelessWidget {
  const _TimelineRow({
    required this.label,
    required this.done,
    required this.at,
    required this.isLast,
  });
  final String label;
  final bool done;
  final String? at;
  final bool isLast;

  @override
  Widget build(BuildContext context) {
    final activeColor = done ? const Color(0xFF00A651) : Colors.grey.shade300;
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Column(
            children: [
              Container(
                width: 20,
                height: 20,
                decoration: BoxDecoration(
                  color: activeColor,
                  shape: BoxShape.circle,
                ),
                alignment: Alignment.center,
                child: done
                    ? const Icon(Icons.check, size: 12, color: Colors.white)
                    : null,
              ),
              if (!isLast)
                Expanded(
                  child: Container(
                    width: 2,
                    color: activeColor,
                  ),
                ),
            ],
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: TextStyle(
                      color: done ? Colors.black : Colors.grey.shade600,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  if (at != null)
                    Text(
                      at!,
                      style:
                          TextStyle(fontSize: 11, color: Colors.grey.shade600),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ----------------------------- details card -----------------------------

class _DetailsCard extends StatelessWidget {
  const _DetailsCard({required this.order});
  final RemoteOrder order;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(14),
      elevation: 1,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Order details',
                style: TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(height: 10),
            _row('Supplier', order.supplierName),
            if (order.supplierPhone != null)
              _callRow(
                context,
                label: 'Supplier phone',
                phone: order.supplierPhone!,
              ),
            if (order.capacityLabel != null)
              _row('Product', order.capacityLabel!),
            _row('Quantity', '${order.quantity}'),
            _row('Total volume', formatLitres(order.litres)),
            _row('Deliver to', order.deliveryAddress),
            if (order.deliveryContactName != null)
              _row('Contact', order.deliveryContactName!),
            if (order.deliveryContactPhone != null)
              _row('Phone', order.deliveryContactPhone!),
            if ((order.notes ?? '').isNotEmpty) _row('Notes', order.notes!),
            if (order.etaMinutes != null)
              _row('ETA', '~ ${order.etaMinutes} minutes'),
            const Divider(),
            _row(
              'Total',
              'KES ${order.priceKes.toStringAsFixed(0)}',
              valueStyle: const TextStyle(
                fontWeight: FontWeight.bold,
                color: Color(0xFF00A651),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _row(String k, String v, {TextStyle? valueStyle}) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 110,
              child: Text(k, style: const TextStyle(color: Colors.grey, fontSize: 12)),
            ),
            Expanded(child: Text(v, style: valueStyle)),
          ],
        ),
      );

  Widget _callRow(
    BuildContext context, {
    required String label,
    required String phone,
  }) =>
      Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            SizedBox(
              width: 110,
              child: Text(label,
                  style: const TextStyle(color: Colors.grey, fontSize: 12)),
            ),
            Expanded(
              child: Text(
                phone,
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
            ),
            TextButton.icon(
              style: TextButton.styleFrom(
                foregroundColor: const Color(0xFF00A651),
                minimumSize: const Size(60, 32),
                padding: const EdgeInsets.symmetric(horizontal: 8),
              ),
              onPressed: () => _dialPhone(context, phone),
              icon: const Icon(Icons.call, size: 16),
              label: const Text('Call'),
            ),
          ],
        ),
      );
}

// ----------------------------- acknowledge card -----------------------------

class _AcknowledgeCard extends StatelessWidget {
  const _AcknowledgeCard({required this.onAcknowledge});
  final VoidCallback onAcknowledge;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: const Color(0xFF00A651).withValues(alpha: 0.08),
      borderRadius: BorderRadius.circular(14),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: const [
                Icon(Icons.task_alt, color: Color(0xFF00A651)),
                SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Did you receive the water?',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            const Text(
              'Confirm so the supplier’s side can mark this order complete.',
              style: TextStyle(fontSize: 12),
            ),
            const SizedBox(height: 10),
            FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFF00A651),
                minimumSize: const Size.fromHeight(46),
              ),
              icon: const Icon(Icons.check_circle),
              label: const Text('Yes, I received the delivery'),
              onPressed: onAcknowledge,
            ),
          ],
        ),
      ),
    );
  }
}

// ----------------------------- cancel card -----------------------------

class _CancelCard extends StatelessWidget {
  const _CancelCard({required this.onCancel});
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    return OutlinedButton.icon(
      style: OutlinedButton.styleFrom(
        foregroundColor: Colors.red,
        side: const BorderSide(color: Colors.red),
        minimumSize: const Size.fromHeight(46),
      ),
      icon: const Icon(Icons.close),
      label: const Text('Cancel order'),
      onPressed: onCancel,
    );
  }
}

// ----------------------------- review -----------------------------

class _ReviewForm extends StatefulWidget {
  const _ReviewForm({required this.onSubmit});
  final void Function(int stars, String? comment, List<String> photoPaths)
      onSubmit;

  @override
  State<_ReviewForm> createState() => _ReviewFormState();
}

class _ReviewFormState extends State<_ReviewForm> {
  int _stars = 5;
  final _comment = TextEditingController();
  final _picker = ImagePicker();
  final List<String> _photos = [];

  @override
  void dispose() {
    _comment.dispose();
    super.dispose();
  }

  Future<void> _pick() async {
    if (_photos.length >= 3) return;
    try {
      final file = await _picker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 1600,
        maxHeight: 1600,
        imageQuality: 85,
      );
      if (file == null || !mounted) return;
      setState(() => _photos.add(file.path));
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(14),
      elevation: 1,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text('Rate this delivery',
                style: TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(height: 4),
            Row(
              children: List.generate(
                5,
                (i) => IconButton(
                  onPressed: () => setState(() => _stars = i + 1),
                  icon: Icon(
                    i < _stars ? Icons.star : Icons.star_border,
                    color: Colors.amber,
                    size: 32,
                  ),
                ),
              ),
            ),
            TextField(
              controller: _comment,
              decoration: const InputDecoration(
                labelText: 'Comment (optional)',
                border: OutlineInputBorder(),
              ),
              maxLines: 2,
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                for (var i = 0; i < _photos.length; i++) ...[
                  Stack(
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: Image.file(
                          File(_photos[i]),
                          width: 64, height: 64, fit: BoxFit.cover,
                        ),
                      ),
                      Positioned(
                        top: 0, right: 0,
                        child: InkWell(
                          onTap: () => setState(() => _photos.removeAt(i)),
                          child: Container(
                            padding: const EdgeInsets.all(2),
                            decoration: const BoxDecoration(
                              color: Colors.black54,
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(Icons.close,
                                color: Colors.white, size: 12),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(width: 6),
                ],
                if (_photos.length < 3)
                  InkWell(
                    onTap: _pick,
                    borderRadius: BorderRadius.circular(8),
                    child: Container(
                      width: 64, height: 64,
                      decoration: BoxDecoration(
                        border: Border.all(color: Colors.grey.shade400),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Icon(Icons.add_a_photo, color: Colors.grey),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 10),
            FilledButton(
              onPressed: () => widget.onSubmit(
                _stars,
                _comment.text.trim().isEmpty ? null : _comment.text.trim(),
                List<String>.from(_photos),
              ),
              child: const Text('Submit review'),
            ),
          ],
        ),
      ),
    );
  }
}

class _ReviewSummary extends StatelessWidget {
  const _ReviewSummary({required this.order});
  final RemoteOrder order;

  @override
  Widget build(BuildContext context) {
    final stars = order.reviewStars ?? 0;
    return Material(
      color: Colors.amber.shade50,
      borderRadius: BorderRadius.circular(14),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: List.generate(
                5,
                (i) => Icon(
                  i < stars ? Icons.star : Icons.star_border,
                  color: Colors.amber,
                ),
              ),
            ),
            if ((order.reviewComment ?? '').isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(order.reviewComment!),
            ],
          ],
        ),
      ),
    );
  }
}

// ----------------------------- error -----------------------------

class _ErrorBlock extends StatelessWidget {
  const _ErrorBlock({required this.message, required this.onRetry});
  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.cloud_off, size: 48, color: Colors.red),
          const SizedBox(height: 8),
          Text(message, textAlign: TextAlign.center),
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: onRetry,
            icon: const Icon(Icons.refresh),
            label: const Text('Retry'),
          ),
        ],
      ),
    );
  }
}
