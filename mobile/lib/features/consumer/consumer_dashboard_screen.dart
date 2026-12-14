import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/api/auth_api.dart';
import '../../core/api/directory_api.dart';
import '../../core/api/orders_api.dart';
import '../../core/mock/mock_store.dart';
import '../auth/location_picker_screen.dart';
import 'widgets/consumer_bottom_nav.dart';

/// Consumer "Account" dashboard — the equivalent of the supplier dashboard.
/// Lives at /consumer and is auth-gated.
class ConsumerDashboardScreen extends ConsumerStatefulWidget {
  const ConsumerDashboardScreen({super.key});

  @override
  ConsumerState<ConsumerDashboardScreen> createState() =>
      _ConsumerDashboardScreenState();
}

const _activeStatuses = {'pending', 'accepted', 'en_route', 'delivered'};

class _ConsumerDashboardScreenState
    extends ConsumerState<ConsumerDashboardScreen> {
  final _ordersApi = OrdersApi();
  final _authApi = AuthApi();

  List<RemoteOrder> _orders = const [];
  bool _loading = true;
  String? _error;

  // Pinned delivery location (editable from this screen too).
  double? _myLat;
  double? _myLng;
  String? _myAddress;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<String?> _ensureBackendToken() async {
    final store = ref.read(mockStoreProvider);
    final existing = store.authToken;
    if (existing != null) return existing;
    final user = store.currentUser;
    if (user == null || user.password == null) return null;
    try {
      final r = await _authApi.login(phone: user.phone, password: user.password!);
      store.setAuthToken(r.token);
      return r.token;
    } on AuthApiException catch (e) {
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

  Future<void> _load() async {
    try {
      final token = await _ensureBackendToken();
      if (token == null) {
        if (!mounted) return;
        setState(() {
          _loading = false;
          _error = 'Sign in to see your dashboard.';
        });
        return;
      }
      final list = await _ordersApi.fetchMyOrders(token: token);
      if (!mounted) return;
      setState(() {
        _orders = list;
        _loading = false;
        _error = null;
      });
    } on AuthApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = e.message;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = 'Could not reach the server.';
      });
    }
  }

  RemoteOrder? get _activeOrder {
    for (final o in _orders) {
      if (_activeStatuses.contains(o.status)) return o;
    }
    return null;
  }

  RemoteOrder? get _mostRecentCompleted {
    for (final o in _orders) {
      if (o.status == 'completed') return o;
    }
    return null;
  }

  Future<void> _pickLocation() async {
    final result = await Navigator.of(context).push<dynamic>(
      MaterialPageRoute(builder: (_) => const LocationPickerScreen()),
    );
    if (!mounted || result == null) return;
    setState(() {
      _myLat = (result as dynamic).lat as double?;
      _myLng = (result as dynamic).lng as double?;
      _myAddress = (result as dynamic).address as String?;
    });
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(mockStoreProvider).currentUser;
    return Scaffold(
      backgroundColor: const Color(0xFFF7F9FC),
      bottomNavigationBar: const ConsumerBottomNav(current: ConsumerTab.dashboard),
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          padding: EdgeInsets.zero,
          children: [
            _ProfileHeader(
              name: user?.name ?? '—',
              phone: user?.phone ?? '',
              orderCount: _orders.length,
              completedCount:
                  _orders.where((o) => o.status == 'completed').length,
            ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (_activeOrder != null) ...[
                    _ActiveOrderBanner(
                      order: _activeOrder!,
                      onTap: () => context.push('/order/${_activeOrder!.id}'),
                    ),
                    const SizedBox(height: 14),
                  ],
                  _OrderStatsCard(
                    pending: _orders.where((o) => o.status == 'pending').length,
                    inProgress: _orders
                        .where((o) =>
                            o.status == 'accepted' || o.status == 'en_route')
                        .length,
                    delivered: _orders
                        .where((o) => o.status == 'delivered')
                        .length,
                    completed: _orders
                        .where((o) => o.status == 'completed')
                        .length,
                    cancelled: _orders
                        .where((o) =>
                            o.status == 'cancelled' ||
                            o.status == 'declined' ||
                            o.status == 'expired')
                        .length,
                    onOpen: () => context.push('/consumer/orders'),
                  ),
                  const SizedBox(height: 14),
                  _SectionTitle('Quick actions'),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: _ActionTile(
                          icon: Icons.search,
                          label: 'Find water',
                          color: const Color(0xFF1976D2),
                          onTap: () => context.go('/'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _ActionTile(
                          icon: Icons.replay,
                          label: 'Reorder',
                          color: const Color(0xFF00A651),
                          disabled: _mostRecentCompleted == null,
                          onTap: _mostRecentCompleted == null
                              ? null
                              : () => context.push(
                                  '/order/${_mostRecentCompleted!.id}'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _ActionTile(
                          icon: Icons.local_shipping,
                          label: 'My orders',
                          color: const Color(0xFF283593),
                          badge: _orders
                                  .where(
                                      (o) => _activeStatuses.contains(o.status))
                                  .isEmpty
                              ? null
                              : '${_orders.where((o) => _activeStatuses.contains(o.status)).length}',
                          onTap: () => context.push('/consumer/orders'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _ActionTile(
                          icon: Icons.place,
                          label: 'Location',
                          color: const Color(0xFF6A1B9A),
                          onTap: _pickLocation,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  _SectionTitle('Account'),
                  const SizedBox(height: 8),
                  _ListCard(
                    children: [
                      _row(
                        icon: Icons.person,
                        title: user?.name ?? '—',
                        subtitle: [
                          if ((user?.email ?? '').isNotEmpty) user!.email,
                          if ((user?.phone ?? '').isNotEmpty) user!.phone,
                        ].whereType<String>().join(' · '),
                        trailing: const Icon(Icons.edit,
                            size: 18, color: Color(0xFF00A651)),
                        onTap: () => context.push('/consumer/profile'),
                      ),
                      _divider(),
                      _row(
                        icon: Icons.place,
                        title: _myAddress ?? 'Set delivery location',
                        subtitle: _myAddress == null
                            ? 'Pick on the map for faster matching'
                            : (_myLat != null && _myLng != null
                                ? '${_myLat!.toStringAsFixed(5)}, ${_myLng!.toStringAsFixed(5)}'
                                : ''),
                        onTap: _pickLocation,
                        trailing:
                            const Icon(Icons.edit_location_alt, size: 18, color: Color(0xFF00A651)),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  _ListCard(
                    children: [
                      _row(
                        icon: Icons.notifications_none,
                        title: 'Notifications',
                        subtitle: 'Order updates will show here',
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () =>
                            ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text(
                                'Nothing new — you\'ll see order updates here.'),
                          ),
                        ),
                      ),
                      _divider(),
                      _row(
                        icon: Icons.help_outline,
                        title: 'Help & support',
                        subtitle: 'Reach the WaterPlug team',
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () =>
                            ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                              content: Text('Email: support@waterplug.local')),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  _ListCard(
                    children: [
                      _row(
                        icon: Icons.logout,
                        iconColor: Colors.red,
                        titleColor: Colors.red,
                        title: 'Sign out',
                        onTap: () {
                          ref.read(mockStoreProvider).signOut();
                          context.go('/');
                        },
                      ),
                    ],
                  ),
                  if (_loading && _orders.isEmpty)
                    const Padding(
                      padding: EdgeInsets.all(24),
                      child: Center(child: CircularProgressIndicator()),
                    ),
                  if (_error != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 12),
                      child: Text(
                        _error!,
                        textAlign: TextAlign.center,
                        style: const TextStyle(color: Colors.red),
                      ),
                    ),
                  const SizedBox(height: 24),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ----------------------------- row helpers -----------------------------

  Widget _row({
    required IconData icon,
    required String title,
    String? subtitle,
    Widget? trailing,
    VoidCallback? onTap,
    Color? iconColor,
    Color? titleColor,
  }) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(
          children: [
            Container(
              width: 36,
              height: 36,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: (iconColor ?? const Color(0xFF1976D2))
                    .withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon,
                  size: 20, color: iconColor ?? const Color(0xFF1976D2)),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                        fontWeight: FontWeight.w600, color: titleColor),
                  ),
                  if (subtitle != null && subtitle.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(subtitle,
                        style:
                            TextStyle(fontSize: 11, color: Colors.grey.shade600)),
                  ],
                ],
              ),
            ),
            if (trailing != null) trailing,
          ],
        ),
      ),
    );
  }

  Widget _divider() => Divider(height: 1, color: Colors.grey.shade200);
}

// ----------------------------- header -----------------------------

class _ProfileHeader extends StatelessWidget {
  const _ProfileHeader({
    required this.name,
    required this.phone,
    required this.orderCount,
    required this.completedCount,
  });

  final String name;
  final String phone;
  final int orderCount;
  final int completedCount;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 22),
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF0D47A1), Color(0xFF1976D2), Color(0xFF42A5F5)],
        ),
      ),
      child: SafeArea(
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(
                  radius: 28,
                  backgroundColor: Colors.white.withValues(alpha: 0.2),
                  child: Text(
                    name.isEmpty ? '?' : name[0].toUpperCase(),
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 24,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Hello, $name',
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                          fontSize: 18,
                        ),
                      ),
                      if (phone.isNotEmpty)
                        Text(
                          phone,
                          style: const TextStyle(
                              color: Colors.white70, fontSize: 12),
                        ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                _StatPill(label: 'Lifetime orders', value: '$orderCount'),
                const SizedBox(width: 8),
                _StatPill(label: 'Completed', value: '$completedCount'),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _StatPill extends StatelessWidget {
  const _StatPill({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white.withValues(alpha: 0.3)),
      ),
      child: Row(
        children: [
          Text(value,
              style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                  fontSize: 14)),
          const SizedBox(width: 6),
          Text(label,
              style: const TextStyle(color: Colors.white70, fontSize: 11)),
        ],
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 4,
          height: 18,
          margin: const EdgeInsets.only(right: 8),
          decoration: BoxDecoration(
            color: const Color(0xFF1976D2),
            borderRadius: BorderRadius.circular(4),
          ),
        ),
        Text(text,
            style:
                const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
      ],
    );
  }
}

// ----------------------------- active order banner -----------------------------

class _ActiveOrderBanner extends StatelessWidget {
  const _ActiveOrderBanner({required this.order, required this.onTap});
  final RemoteOrder order;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final meta = _bannerMeta(order.status);
    return Material(
      elevation: 3,
      borderRadius: BorderRadius.circular(16),
      clipBehavior: Clip.antiAlias,
      shadowColor: Colors.black.withValues(alpha: 0.15),
      child: InkWell(
        onTap: onTap,
        child: Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [meta.dark, meta.light],
            ),
          ),
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.2),
                  shape: BoxShape.circle,
                ),
                child: Icon(meta.icon, color: Colors.white),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(meta.headline,
                        style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                            fontSize: 15)),
                    const SizedBox(height: 2),
                    Text(
                      '${order.capacityLabel ?? formatLitres(order.litres)} · ${order.supplierName}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          color: Colors.white70, fontSize: 12),
                    ),
                  ],
                ),
              ),
              Column(
                children: [
                  const Icon(Icons.arrow_forward_ios,
                      color: Colors.white, size: 14),
                  const SizedBox(height: 2),
                  Text('Track',
                      style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.9),
                          fontSize: 10,
                          fontWeight: FontWeight.bold)),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _BannerMeta {
  const _BannerMeta({
    required this.icon,
    required this.headline,
    required this.dark,
    required this.light,
  });
  final IconData icon;
  final String headline;
  final Color dark;
  final Color light;
}

_BannerMeta _bannerMeta(String status) {
  switch (status) {
    case 'pending':
      return const _BannerMeta(
          icon: Icons.hourglass_top,
          headline: 'Waiting for supplier',
          dark: Color(0xFFEF6C00),
          light: Color(0xFFFFB300));
    case 'accepted':
      return const _BannerMeta(
          icon: Icons.check_circle_outline,
          headline: 'Supplier accepted',
          dark: Color(0xFF0D47A1),
          light: Color(0xFF42A5F5));
    case 'en_route':
      return const _BannerMeta(
          icon: Icons.local_shipping,
          headline: 'On the way',
          dark: Color(0xFF283593),
          light: Color(0xFF5C6BC0));
    case 'delivered':
      return const _BannerMeta(
          icon: Icons.task_alt,
          headline: 'Delivered — tap to confirm',
          dark: Color(0xFF1B5E20),
          light: Color(0xFF66BB6A));
    default:
      return const _BannerMeta(
          icon: Icons.info_outline,
          headline: 'Active order',
          dark: Color(0xFF455A64),
          light: Color(0xFF78909C));
  }
}

// ----------------------------- stats card -----------------------------

class _OrderStatsCard extends StatelessWidget {
  const _OrderStatsCard({
    required this.pending,
    required this.inProgress,
    required this.delivered,
    required this.completed,
    required this.cancelled,
    required this.onOpen,
  });

  final int pending;
  final int inProgress;
  final int delivered;
  final int completed;
  final int cancelled;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      elevation: 1,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onOpen,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: const [
                  Icon(Icons.analytics, color: Color(0xFF1976D2)),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text('Orders overview',
                        style: TextStyle(fontWeight: FontWeight.bold)),
                  ),
                  Icon(Icons.arrow_forward, size: 18, color: Colors.grey),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: _Cell(
                        icon: Icons.hourglass_top,
                        color: Colors.orange,
                        value: pending,
                        label: 'Pending'),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: _Cell(
                        icon: Icons.local_shipping,
                        color: Colors.blue,
                        value: inProgress,
                        label: 'In progress'),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: _Cell(
                        icon: Icons.task_alt,
                        color: Colors.green,
                        value: delivered,
                        label: 'Delivered'),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: _Cell(
                        icon: Icons.verified,
                        color: const Color(0xFF004D40),
                        value: completed,
                        label: 'Completed'),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: _Cell(
                        icon: Icons.cancel,
                        color: Colors.redAccent,
                        value: cancelled,
                        label: 'Cancelled'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Cell extends StatelessWidget {
  const _Cell(
      {required this.icon,
      required this.color,
      required this.value,
      required this.label});
  final IconData icon;
  final Color color;
  final int value;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        children: [
          Icon(icon, color: color, size: 18),
          const SizedBox(height: 2),
          Text('$value',
              style: TextStyle(
                  fontWeight: FontWeight.bold, color: color, fontSize: 16)),
          Text(label,
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 10, color: Colors.grey.shade700)),
        ],
      ),
    );
  }
}

// ----------------------------- action tile -----------------------------

class _ActionTile extends StatelessWidget {
  const _ActionTile({
    required this.icon,
    required this.label,
    required this.color,
    this.badge,
    this.disabled = false,
    this.onTap,
  });

  final IconData icon;
  final String label;
  final Color color;
  final String? badge;
  final bool disabled;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final effective = disabled ? Colors.grey.shade400 : color;
    return Material(
      color: Colors.white,
      elevation: disabled ? 0 : 1,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: disabled ? null : onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
          child: Column(
            children: [
              Stack(
                clipBehavior: Clip.none,
                children: [
                  Container(
                    width: 38,
                    height: 38,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: effective.withValues(alpha: 0.12),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(icon, color: effective, size: 20),
                  ),
                  if (badge != null)
                    Positioned(
                      top: -4,
                      right: -4,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 5, vertical: 1),
                        decoration: const BoxDecoration(
                          color: Color(0xFFE53935),
                          shape: BoxShape.circle,
                        ),
                        constraints:
                            const BoxConstraints(minWidth: 16, minHeight: 16),
                        alignment: Alignment.center,
                        child: Text(
                          badge!,
                          style: const TextStyle(
                              color: Colors.white,
                              fontSize: 10,
                              fontWeight: FontWeight.bold),
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                label,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: disabled ? Colors.grey.shade500 : Colors.black87,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ----------------------------- list card -----------------------------

class _ListCard extends StatelessWidget {
  const _ListCard({required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      elevation: 1,
      borderRadius: BorderRadius.circular(14),
      clipBehavior: Clip.antiAlias,
      child: Column(children: children),
    );
  }
}
