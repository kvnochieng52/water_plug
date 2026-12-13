import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Mocked M-Pesa STK push flow. Opens as a bottom sheet, walks through
/// phone entry → STK sent → PIN prompt → processing → success, and resolves
/// with a [MpesaResult] when the user either completes or cancels.
///
/// All timing is simulated; nothing hits the network.
enum MpesaOutcome { success, cancelled, failed }

class MpesaResult {
  const MpesaResult({required this.outcome, this.transactionCode, this.phone});
  final MpesaOutcome outcome;
  final String? transactionCode;
  final String? phone;

  bool get isSuccess => outcome == MpesaOutcome.success;
}

Future<MpesaResult?> showMpesaPayment({
  required BuildContext context,
  required double amountKes,
  required String purpose,
  String? defaultPhone,
}) {
  return showModalBottomSheet<MpesaResult>(
    context: context,
    isScrollControlled: true,
    isDismissible: false,
    enableDrag: false,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (_) => Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: _MpesaSheet(
        amountKes: amountKes,
        purpose: purpose,
        defaultPhone: defaultPhone,
      ),
    ),
  );
}

class _MpesaSheet extends StatefulWidget {
  const _MpesaSheet({
    required this.amountKes,
    required this.purpose,
    this.defaultPhone,
  });

  final double amountKes;
  final String purpose;
  final String? defaultPhone;

  @override
  State<_MpesaSheet> createState() => _MpesaSheetState();
}

enum _Step { phone, waiting, pin, processing, success, failed }

class _MpesaSheetState extends State<_MpesaSheet> {
  late final TextEditingController _phone;
  final _pin = TextEditingController();
  _Step _step = _Step.phone;
  int _countdown = 20;
  Timer? _timer;
  String? _txCode;

  @override
  void initState() {
    super.initState();
    _phone = TextEditingController(text: widget.defaultPhone ?? '');
  }

  @override
  void dispose() {
    _timer?.cancel();
    _phone.dispose();
    _pin.dispose();
    super.dispose();
  }

  void _close([MpesaResult? result]) {
    _timer?.cancel();
    Navigator.of(context).pop(result);
  }

  Future<void> _sendStkPush() async {
    if (_phone.text.trim().isEmpty) return;
    setState(() {
      _step = _Step.waiting;
      _countdown = 20;
    });
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) return t.cancel();
      setState(() => _countdown--);
      if (_countdown <= 0) {
        t.cancel();
        setState(() => _step = _Step.pin);
      }
    });
  }

  Future<void> _submitPin() async {
    _timer?.cancel();
    if (_pin.text.length < 4) return;
    setState(() => _step = _Step.processing);
    await Future<void>.delayed(const Duration(seconds: 2));
    if (!mounted) return;
    final random = Random().nextInt(900000) + 100000;
    _txCode = 'SJA${random}RK';
    setState(() => _step = _Step.success);
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _header(),
            const SizedBox(height: 16),
            _amountCard(),
            const SizedBox(height: 20),
            _body(),
          ],
        ),
      ),
    );
  }

  Widget _header() {
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: const Color(0xFF00A651),
            borderRadius: BorderRadius.circular(8),
          ),
          child: const Text(
            'M-PESA',
            style: TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.bold,
              letterSpacing: 1,
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            widget.purpose,
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
          ),
        ),
        if (_step != _Step.processing && _step != _Step.success)
          IconButton(
            icon: const Icon(Icons.close),
            onPressed: () => _close(const MpesaResult(outcome: MpesaOutcome.cancelled)),
          ),
      ],
    );
  }

  Widget _amountCard() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.green.shade50,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.green.shade200),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          const Text('Amount', style: TextStyle(color: Colors.grey)),
          Text(
            'KES ${widget.amountKes.toStringAsFixed(0)}',
            style: const TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.bold,
              color: Color(0xFF00A651),
            ),
          ),
        ],
      ),
    );
  }

  Widget _body() => switch (_step) {
        _Step.phone => _phoneStep(),
        _Step.waiting => _waitingStep(),
        _Step.pin => _pinStep(),
        _Step.processing => _processingStep(),
        _Step.success => _successStep(),
        _Step.failed => _failedStep(),
      };

  Widget _phoneStep() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          controller: _phone,
          keyboardType: TextInputType.phone,
          decoration: const InputDecoration(
            labelText: 'M-Pesa phone number',
            hintText: '+254 7xx xxx xxx',
            prefixIcon: Icon(Icons.phone_android),
            border: OutlineInputBorder(),
          ),
        ),
        const SizedBox(height: 8),
        Text(
          'You will receive an STK push on this phone to confirm the payment.',
          style: TextStyle(color: Colors.grey.shade700, fontSize: 12),
        ),
        const SizedBox(height: 16),
        FilledButton.icon(
          style: FilledButton.styleFrom(
            backgroundColor: const Color(0xFF00A651),
            minimumSize: const Size.fromHeight(50),
          ),
          icon: const Icon(Icons.send),
          label: const Text('Send STK push'),
          onPressed: _sendStkPush,
        ),
      ],
    );
  }

  Widget _waitingStep() {
    return Column(
      children: [
        const SizedBox(
          height: 80,
          width: 80,
          child: CircularProgressIndicator(
            strokeWidth: 6,
            color: Color(0xFF00A651),
          ),
        ),
        const SizedBox(height: 16),
        const Text(
          'Check your phone',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 8),
        Text(
          'An M-Pesa prompt was sent to ${_phone.text}. Enter your PIN on the phone to complete.',
          textAlign: TextAlign.center,
          style: TextStyle(color: Colors.grey.shade700),
        ),
        const SizedBox(height: 16),
        Text(
          '$_countdown s remaining',
          style: const TextStyle(color: Colors.grey),
        ),
        const SizedBox(height: 12),
        TextButton(
          onPressed: () => setState(() => _step = _Step.pin),
          child: const Text('I already entered my PIN'),
        ),
      ],
    );
  }

  Widget _pinStep() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text(
          'Enter M-Pesa PIN',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 4),
        Text(
          'Simulated PIN pad — any 4 digits will approve the payment.',
          style: TextStyle(color: Colors.grey.shade700, fontSize: 12),
        ),
        const SizedBox(height: 16),
        TextField(
          controller: _pin,
          obscureText: true,
          keyboardType: TextInputType.number,
          maxLength: 4,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 28, letterSpacing: 16),
          decoration: const InputDecoration(
            counterText: '',
            border: OutlineInputBorder(),
          ),
        ),
        const SizedBox(height: 12),
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: const Color(0xFF00A651),
            minimumSize: const Size.fromHeight(50),
          ),
          onPressed: _submitPin,
          child: const Text('Approve payment'),
        ),
      ],
    );
  }

  Widget _processingStep() {
    return const Column(
      children: [
        SizedBox(
          height: 80,
          width: 80,
          child: CircularProgressIndicator(strokeWidth: 6, color: Color(0xFF00A651)),
        ),
        SizedBox(height: 16),
        Text(
          'Processing payment…',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
        ),
      ],
    );
  }

  Widget _successStep() {
    return Column(
      children: [
        Container(
          height: 80,
          width: 80,
          decoration: const BoxDecoration(
            color: Color(0xFF00A651),
            shape: BoxShape.circle,
          ),
          child: const Icon(Icons.check, color: Colors.white, size: 48),
        ),
        const SizedBox(height: 16),
        const Text(
          'Payment successful',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 4),
        Text(
          'KES ${widget.amountKes.toStringAsFixed(0)} paid from ${_phone.text}',
          style: TextStyle(color: Colors.grey.shade700),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            color: Colors.grey.shade100,
            borderRadius: BorderRadius.circular(6),
          ),
          child: Text(
            'TX: $_txCode',
            style: const TextStyle(
                fontFamily: 'monospace', fontWeight: FontWeight.bold),
          ),
        ),
        const SizedBox(height: 20),
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: const Color(0xFF00A651),
            minimumSize: const Size.fromHeight(50),
          ),
          onPressed: () => _close(
            MpesaResult(
              outcome: MpesaOutcome.success,
              transactionCode: _txCode,
              phone: _phone.text,
            ),
          ),
          child: const Text('Done'),
        ),
      ],
    );
  }

  Widget _failedStep() {
    return Column(
      children: [
        const Icon(Icons.error, color: Colors.red, size: 64),
        const SizedBox(height: 12),
        const Text('Payment failed',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
        const SizedBox(height: 20),
        OutlinedButton(
          onPressed: () => setState(() => _step = _Step.phone),
          child: const Text('Try again'),
        ),
      ],
    );
  }
}
