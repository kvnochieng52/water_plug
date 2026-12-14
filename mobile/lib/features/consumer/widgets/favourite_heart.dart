import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/auth_api.dart';
import '../../../core/api/favourites_api.dart';
import '../../../core/mock/mock_store.dart';

/// Tap-to-toggle heart. Only interactive when a consumer is signed in;
/// taps while signed out send the user to /signin via SnackBar action.
class FavouriteHeart extends ConsumerStatefulWidget {
  const FavouriteHeart({
    super.key,
    required this.supplierId,
    this.size = 20,
    this.showSnackBar = true,
  });

  final int supplierId;
  final double size;
  final bool showSnackBar;

  @override
  ConsumerState<FavouriteHeart> createState() => _FavouriteHeartState();
}

class _FavouriteHeartState extends ConsumerState<FavouriteHeart> {
  final _api = FavouritesApi();
  bool _busy = false;

  Future<void> _toggle() async {
    if (_busy) return;
    final store = ref.read(mockStoreProvider);
    final token = store.authToken;
    final user = store.currentUser;
    if (token == null || user?.role != 'consumer') {
      if (widget.showSnackBar) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Sign in as a consumer to save favourite suppliers.'),
          ),
        );
      }
      return;
    }
    final before = store.isFavourite(widget.supplierId);
    store.setFavouriteLocal(widget.supplierId, !before); // optimistic
    setState(() => _busy = true);
    try {
      final after = await _api.toggle(
        token: token,
        supplierId: widget.supplierId,
      );
      if (!mounted) return;
      store.setFavouriteLocal(widget.supplierId, after);
    } on AuthApiException catch (e) {
      // Roll back optimistic toggle.
      if (!mounted) return;
      store.setFavouriteLocal(widget.supplierId, before);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message), backgroundColor: Colors.red),
      );
    } catch (_) {
      if (!mounted) return;
      store.setFavouriteLocal(widget.supplierId, before);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isFavourite =
        ref.watch(mockStoreProvider).isFavourite(widget.supplierId);
    return InkWell(
      onTap: _busy ? null : _toggle,
      borderRadius: BorderRadius.circular(widget.size),
      child: Padding(
        padding: EdgeInsets.all(widget.size * 0.25),
        child: Icon(
          isFavourite ? Icons.favorite : Icons.favorite_border,
          size: widget.size,
          color: isFavourite ? Colors.red : Colors.grey.shade600,
        ),
      ),
    );
  }
}
