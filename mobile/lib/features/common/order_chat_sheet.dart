import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/auth_api.dart';
import '../../core/api/messages_api.dart';
import '../../core/mock/mock_store.dart';

const _brandGreen = Color(0xFF00A651);
const _brandBlue = Color(0xFF1976D2);

/// A bottom-sheet thread for an order, used by both consumer and supplier
/// screens. Fetches on open, exposes canned-reply chips + free-text, and
/// marks the other side's messages read as a side effect of GET.
Future<void> openOrderChat(BuildContext context, int orderId) async {
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (_) => Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      child: _ChatSheet(orderId: orderId),
    ),
  );
}

class _ChatSheet extends ConsumerStatefulWidget {
  const _ChatSheet({required this.orderId});
  final int orderId;

  @override
  ConsumerState<_ChatSheet> createState() => _ChatSheetState();
}

class _ChatSheetState extends ConsumerState<_ChatSheet> {
  final _api = MessagesApi();
  final _controller = TextEditingController();
  final _scroll = ScrollController();

  bool _loading = true;
  bool _sending = false;
  String? _error;
  List<OrderMessage> _messages = const [];
  List<String> _canned = const [];
  String _myRole = 'consumer';

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _controller.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final token = ref.read(mockStoreProvider).authToken;
    if (token == null) {
      setState(() {
        _loading = false;
        _error = 'Please sign in to use chat.';
      });
      return;
    }
    try {
      final r = await _api.fetch(token: token, orderId: widget.orderId);
      if (!mounted) return;
      setState(() {
        _messages = r.messages;
        _canned = r.canned;
        _myRole = r.myRole;
        _loading = false;
        _error = null;
      });
      _jumpToBottom();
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
        _error = 'Could not load messages: $e';
      });
    }
  }

  void _jumpToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) {
        _scroll.jumpTo(_scroll.position.maxScrollExtent);
      }
    });
  }

  Future<void> _send(String body, {String kind = 'custom'}) async {
    final token = ref.read(mockStoreProvider).authToken;
    if (token == null) return;
    if (_sending) return;
    setState(() => _sending = true);
    try {
      final msg = await _api.send(
        token: token,
        orderId: widget.orderId,
        body: body,
        kind: kind,
      );
      if (!mounted) return;
      setState(() {
        _messages = [..._messages, msg];
        _controller.clear();
      });
      _jumpToBottom();
    } on AuthApiException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message), backgroundColor: Colors.red),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Send failed: $e'), backgroundColor: Colors.red),
      );
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final mine = _myRole;
    return SafeArea(
      top: false,
      child: FractionallySizedBox(
        heightFactor: 0.85,
        child: Column(
          children: [
            // Handle
            Container(
              margin: const EdgeInsets.only(top: 8),
              width: 36,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.grey.shade300,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(height: 8),
            // Header
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              child: Row(
                children: [
                  const Icon(Icons.chat_bubble_outline, color: _brandBlue),
                  const SizedBox(width: 8),
                  const Expanded(
                    child: Text(
                      'Order chat',
                      style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.refresh, size: 20),
                    onPressed: _loading ? null : _load,
                  ),
                ],
              ),
            ),
            const Divider(height: 1),
            // Body
            Expanded(
              child: _loading
                  ? const Center(child: CircularProgressIndicator())
                  : _error != null
                      ? _ErrorBlock(message: _error!, onRetry: _load)
                      : _messages.isEmpty
                          ? const Center(
                              child: Padding(
                                padding: EdgeInsets.all(24),
                                child: Text(
                                  'No messages yet. Use the chips below for\na quick reply, or type your own.',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(color: Colors.grey),
                                ),
                              ),
                            )
                          : ListView.builder(
                              controller: _scroll,
                              padding: const EdgeInsets.all(14),
                              itemCount: _messages.length,
                              itemBuilder: (_, i) => _MessageBubble(
                                message: _messages[i],
                                myRole: mine,
                              ),
                            ),
            ),
            // Canned chips
            if (_canned.isNotEmpty)
              SizedBox(
                height: 44,
                child: ListView.separated(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  scrollDirection: Axis.horizontal,
                  itemCount: _canned.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 6),
                  itemBuilder: (_, i) {
                    final c = _canned[i];
                    return ActionChip(
                      label: Text(c, style: const TextStyle(fontSize: 12)),
                      onPressed: _sending
                          ? null
                          : () => _send(c, kind: 'canned'),
                    );
                  },
                ),
              ),
            // Compose row
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _controller,
                      minLines: 1,
                      maxLines: 4,
                      textCapitalization: TextCapitalization.sentences,
                      decoration: const InputDecoration(
                        hintText: 'Type a message…',
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                      onSubmitted: (v) {
                        final t = v.trim();
                        if (t.isNotEmpty) _send(t);
                      },
                    ),
                  ),
                  const SizedBox(width: 8),
                  FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: _brandGreen,
                      minimumSize: const Size(52, 48),
                      padding: EdgeInsets.zero,
                    ),
                    onPressed: _sending
                        ? null
                        : () {
                            final t = _controller.text.trim();
                            if (t.isNotEmpty) _send(t);
                          },
                    child: _sending
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2, color: Colors.white),
                          )
                        : const Icon(Icons.send),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MessageBubble extends StatelessWidget {
  const _MessageBubble({required this.message, required this.myRole});
  final OrderMessage message;
  final String myRole;

  @override
  Widget build(BuildContext context) {
    final mine = message.senderRole == myRole;
    final color = mine ? _brandGreen : Colors.grey.shade200;
    final text = mine ? Colors.white : Colors.black87;
    return Align(
      alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 3),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        constraints: BoxConstraints(
          maxWidth: MediaQuery.of(context).size.width * 0.78,
        ),
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.only(
            topLeft: const Radius.circular(14),
            topRight: const Radius.circular(14),
            bottomLeft: Radius.circular(mine ? 14 : 2),
            bottomRight: Radius.circular(mine ? 2 : 14),
          ),
        ),
        child: Column(
          crossAxisAlignment:
              mine ? CrossAxisAlignment.end : CrossAxisAlignment.start,
          children: [
            Text(message.body, style: TextStyle(color: text, fontSize: 13)),
            const SizedBox(height: 2),
            Text(
              _fmt(message.createdAt.toLocal()),
              style: TextStyle(
                color: text.withValues(alpha: 0.7),
                fontSize: 10,
              ),
            ),
          ],
        ),
      ),
    );
  }

  static String _fmt(DateTime d) {
    final hh = d.hour.toString().padLeft(2, '0');
    final mm = d.minute.toString().padLeft(2, '0');
    return '$hh:$mm';
  }
}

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
