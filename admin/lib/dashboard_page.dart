// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'admin_repository.dart';
import 'app_theme.dart';
import 'auth.dart';
import 'content_schema.dart';

class DashboardPage extends StatefulWidget {
  const DashboardPage({super.key});

  @override
  State<DashboardPage> createState() => _DashboardPageState();
}

class _DashboardPageState extends State<DashboardPage> {
  Future<List<_DashboardMetric>>? _metrics;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _metrics ??= _load();
  }

  Future<List<_DashboardMetric>> _load() async {
    final repository = context.read<AdminRepository>();
    final roles = context.read<AdminSession>().roles;
    const candidates = <(String, String, String)>[
      ('professionals', 'Professionals', 'professionals'),
      ('appointments', 'Appointments', 'appointments'),
      ('audioContent', 'Audio content', 'audioContent'),
      ('articles', 'Website articles', 'articles'),
      ('resources', 'Library resources', 'resources'),
      ('videoContent', 'Website videos', 'videoContent'),
      ('contactMessages', 'Contact messages', 'contactMessages'),
      ('users', 'User accounts', 'users'),
      ('orders', 'Orders', 'orders'),
      ('medicines', 'Medicines', 'medicines'),
    ];
    final visible = candidates.where((candidate) {
      final schema = adminContentSchemas.firstWhere(
        (item) => item.id == candidate.$1,
      );
      return schema.canRead(roles);
    }).toList();
    return Future.wait(
      visible.map((candidate) async {
        final count = await repository.count(candidate.$3);
        return _DashboardMetric(candidate.$2, count);
      }),
    );
  }

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      onRefresh: () async => setState(() => _metrics = _load()),
      child: ListView(
        key: const Key('dashboard-page'),
        padding: const EdgeInsets.all(20),
        children: [
          const Text(
            'Platform overview',
            style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 5),
          const Text(
            'Only live Firestore aggregate counts are shown. No estimated or sample metrics.',
            style: TextStyle(color: AdminColors.muted, height: 1.4),
          ),
          const SizedBox(height: 18),
          FutureBuilder<List<_DashboardMetric>>(
            future: _metrics,
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Padding(
                  padding: EdgeInsets.all(40),
                  child: Center(child: CircularProgressIndicator()),
                );
              }
              if (snapshot.hasError) {
                return _DashboardError(
                  error: snapshot.error.toString(),
                  onRetry: () => setState(() => _metrics = _load()),
                );
              }
              final metrics = snapshot.data ?? const <_DashboardMetric>[];
              return Wrap(
                spacing: 12,
                runSpacing: 12,
                children: metrics
                    .map(
                      (metric) => SizedBox(
                        width: 200,
                        child: Card(
                          child: Padding(
                            padding: const EdgeInsets.all(18),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  metric.label,
                                  style: const TextStyle(
                                    color: AdminColors.muted,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  '${metric.count}',
                                  key: Key('dashboard-count-${metric.label}'),
                                  style: const TextStyle(
                                    color: AdminColors.cyan,
                                    fontWeight: FontWeight.w800,
                                    fontSize: 30,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    )
                    .toList(),
              );
            },
          ),
          const SizedBox(height: 18),
          const Card(
            child: Padding(
              padding: EdgeInsets.all(18),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.privacy_tip_outlined, color: AdminColors.cyan),
                  SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'Private journals, mood records, and assistant conversations are excluded from admin queries and forms. Account administration is limited to non-private operational fields.',
                      style: TextStyle(height: 1.5),
                    ),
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

class _DashboardMetric {
  const _DashboardMetric(this.label, this.count);

  final String label;
  final int count;
}

class _DashboardError extends StatelessWidget {
  const _DashboardError({required this.error, required this.onRetry});

  final String error;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          children: [
            const Icon(Icons.error_outline, color: AdminColors.coral),
            const SizedBox(height: 8),
            Text(error, textAlign: TextAlign.center),
            TextButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh),
              label: const Text('Retry aggregate counts'),
            ),
          ],
        ),
      ),
    );
  }
}
