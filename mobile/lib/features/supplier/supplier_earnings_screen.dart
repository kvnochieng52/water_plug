import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/api/auth_api.dart';
import '../../core/api/earnings_api.dart';
import '../../core/mock/mock_store.dart';

const _brandGreen = Color(0xFF00A651);

class SupplierEarningsScreen extends ConsumerStatefulWidget {
  const SupplierEarningsScreen({super.key});

  @override
  ConsumerState<SupplierEarningsScreen> createState() =>
      _SupplierEarningsScreenState();
}

class _SupplierEarningsScreenState
    extends ConsumerState<SupplierEarningsScreen> {
  final _api = EarningsApi();
  EarningsSummary? _data;
  bool _loading = true;
  String? _error;
  bool _weeklyView = false; // false = monthly

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final token = ref.read(mockStoreProvider).authToken;
    if (token == null) {
      setState(() {
        _loading = false;
        _error = 'Please sign in.';
      });
      return;
    }
    try {
      final d = await _api.fetch(token: token);
      if (!mounted) return;
      setState(() {
        _data = d;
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
        _error = 'Could not load: $e';
      });
    }
  }

  Future<void> _openCsv() async {
    final token = ref.read(mockStoreProvider).authToken;
    if (token == null) return;
    // Download via the browser using the Bearer token in a URL param — simplest.
    // The dedicated sanctum endpoint requires an Authorization header, so we
    // stream the CSV contents inline into the device share sheet via a short
    // hack: open the URL + token in the external browser. For MVP we just
    // open the base URL; users signed in via web console can then download.
    final url = _api.exportCsvUrl();
    final uri = Uri.parse(url);
    if (!await launchUrl(uri, mode: LaunchMode.externalApplication)) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not open $url')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF7F9FC),
      appBar: AppBar(
        title: const Text('Earnings'),
        backgroundColor: _brandGreen,
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            tooltip: 'Download CSV',
            icon: const Icon(Icons.file_download_outlined),
            onPressed: _openCsv,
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
              : RefreshIndicator(
                  color: _brandGreen,
                  onRefresh: _load,
                  child: ListView(
                    padding: const EdgeInsets.all(16),
                    children: [
                      _metrics(_data!),
                      const SizedBox(height: 14),
                      ToggleButtons(
                        isSelected: [_weeklyView, !_weeklyView],
                        onPressed: (i) =>
                            setState(() => _weeklyView = i == 0),
                        borderRadius: BorderRadius.circular(8),
                        selectedColor: Colors.white,
                        fillColor: _brandGreen,
                        constraints: const BoxConstraints(
                            minHeight: 36, minWidth: 100),
                        children: const [
                          Text('Last 28 days'),
                          Text('Last 12 months'),
                        ],
                      ),
                      const SizedBox(height: 10),
                      _BarChart(
                        points: _weeklyView ? _data!.daily : _data!.monthly,
                      ),
                      const SizedBox(height: 16),
                      if (_data!.payouts.isNotEmpty) ...[
                        const Padding(
                          padding: EdgeInsets.only(left: 4, bottom: 6),
                          child: Text(
                            'Recent payouts',
                            style: TextStyle(fontWeight: FontWeight.bold),
                          ),
                        ),
                        ..._data!.payouts.map((p) => Material(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(10),
                              elevation: 1,
                              child: ListTile(
                                leading: Icon(
                                  _payoutIcon(p['status'] as String? ?? ''),
                                  color: _payoutColor(p['status'] as String? ?? ''),
                                ),
                                title: Text(
                                  'KES ${(double.tryParse('${p['amount_kes']}') ?? 0).toStringAsFixed(0)}',
                                  style: const TextStyle(
                                      fontWeight: FontWeight.bold),
                                ),
                                subtitle: Text(
                                  '${p['status']?.toString().toUpperCase() ?? ''}'
                                  '${(p['method'] as String?) != null ? ' · ${p['method']}' : ''}'
                                  '${(p['paid_at'] as String?) != null ? ' · ${(p['paid_at'] as String).substring(0, 10)}' : ''}',
                                ),
                              ),
                            )),
                      ],
                    ],
                  ),
                ),
    );
  }

  Widget _metrics(EarningsSummary d) {
    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: _MetricCard(
                label: 'Net earned',
                value: 'KES ${d.totalNet.toStringAsFixed(0)}',
                icon: Icons.account_balance_wallet,
                color: _brandGreen,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _MetricCard(
                label: 'Pending payout',
                value: 'KES ${d.pendingPayout.toStringAsFixed(0)}',
                icon: Icons.hourglass_top,
                color: Colors.orange,
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: _MetricCard(
                label: 'Commission',
                value: 'KES ${d.totalCommission.toStringAsFixed(0)}',
                icon: Icons.percent,
                color: Colors.blueGrey,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _MetricCard(
                label: 'Paid out',
                value: 'KES ${d.totalPaidOut.toStringAsFixed(0)}',
                icon: Icons.task_alt,
                color: Colors.blue,
              ),
            ),
          ],
        ),
      ],
    );
  }

  IconData _payoutIcon(String status) => switch (status) {
        'paid' => Icons.check_circle,
        'cancelled' => Icons.cancel,
        _ => Icons.hourglass_empty,
      };

  Color _payoutColor(String status) => switch (status) {
        'paid' => _brandGreen,
        'cancelled' => Colors.red,
        _ => Colors.orange,
      };
}

class _MetricCard extends StatelessWidget {
  const _MetricCard({
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
  });
  final String label;
  final String value;
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
              color: Colors.black.withValues(alpha: 0.04),
              blurRadius: 8,
              offset: const Offset(0, 2)),
        ],
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.12),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: color, size: 20),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(value,
                    style: const TextStyle(
                        fontWeight: FontWeight.bold, fontSize: 14)),
                Text(label,
                    style:
                        TextStyle(fontSize: 11, color: Colors.grey.shade700)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _BarChart extends StatelessWidget {
  const _BarChart({required this.points});
  final List<EarningPoint> points;

  @override
  Widget build(BuildContext context) {
    if (points.isEmpty) {
      return const Padding(
        padding: EdgeInsets.all(24),
        child: Center(
          child: Text(
            'No earnings in this range yet.',
            style: TextStyle(color: Colors.grey),
          ),
        ),
      );
    }
    final max = points
        .map((p) => p.net)
        .fold<double>(0, (a, b) => a > b ? a : b);
    return Container(
      height: 180,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
      ),
      child: LayoutBuilder(builder: (ctx, box) {
        final barWidth = (box.maxWidth - 12 * (points.length - 1)) / points.length;
        return Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            for (var i = 0; i < points.length; i++) ...[
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    Container(
                      width: barWidth.clamp(6.0, 36.0),
                      height: max == 0
                          ? 0
                          : (points[i].net / max) * 130,
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          begin: Alignment.bottomCenter,
                          end: Alignment.topCenter,
                          colors: [_brandGreen, Color(0xFF66BB6A)],
                        ),
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      points[i].label.length > 5
                          ? points[i].label.substring(points[i].label.length - 5)
                          : points[i].label,
                      style: const TextStyle(fontSize: 8),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
            ],
          ],
        );
      }),
    );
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
