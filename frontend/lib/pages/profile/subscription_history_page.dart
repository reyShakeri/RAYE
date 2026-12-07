import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../common/helper/error_message.dart';
import '../Auth/auth_provider.dart';

class SubscriptionHistoryPage extends StatefulWidget {
  const SubscriptionHistoryPage({super.key});

  @override
  State<SubscriptionHistoryPage> createState() => _SubscriptionHistoryPageState();
}

class _SubscriptionHistoryPageState extends State<SubscriptionHistoryPage> {
  Future<List<Map<String, dynamic>>>? _historyFuture;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _historyFuture ??= context.read<AuthProvider>().subscriptionHistory();
  }

  void _retry() {
    setState(() {
      _historyFuture = context.read<AuthProvider>().subscriptionHistory();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Subscription History')),
      body: FutureBuilder<List<Map<String, dynamic>>>(
        future: _historyFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text('Could not load subscription history.'),
                    const SizedBox(height: 8),
                    Text(
                      rayeErrorMessage(
                        snapshot.error!,
                        fallback: 'Please try again in a moment.',
                      ),
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: Colors.red, fontSize: 12),
                    ),
                    const SizedBox(height: 12),
                    OutlinedButton(
                      onPressed: _retry,
                      child: const Text('Retry'),
                    ),
                  ],
                ),
              ),
            );
          }
          final rows = snapshot.data ?? <Map<String, dynamic>>[];
          if (rows.isEmpty) {
            return const Center(child: Text('No subscription payments yet.'));
          }
          return ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: rows.length,
            separatorBuilder: (_, __) => const SizedBox(height: 10),
            itemBuilder: (context, index) {
              final row = rows[index];
              final plan = _planLabel(row['planCode']?.toString() ?? '');
              final amount = _asDouble(row['amount']);
              final starts = _formatDate(row['startsAt']?.toString());
              final expires = _formatDate(row['expiresAt']?.toString());
              final status = row['status']?.toString() ?? 'UNKNOWN';
              return Card(
                child: ListTile(
                  leading: const CircleAvatar(child: Icon(Icons.workspace_premium_outlined)),
                  title: Text(plan, style: const TextStyle(fontWeight: FontWeight.w600)),
                  subtitle: Text('Started: $starts\nExpires: $expires\nStatus: $status'),
                  isThreeLine: true,
                  trailing: Text('\$${amount.toStringAsFixed(2)}',
                      style: const TextStyle(fontWeight: FontWeight.bold)),
                ),
              );
            },
          );
        },
      ),
    );
  }

  static String _planLabel(String value) => switch (value) {
        'MONTHLY' => 'Monthly Premium',
        'THREE_MONTHS' => 'Quarterly Premium',
        'YEARLY' => 'Yearly Premium',
        _ => 'Premium Subscription',
      };

  static double _asDouble(dynamic value) => value is num
      ? value.toDouble()
      : double.tryParse(value?.toString() ?? '') ?? 0;

  static String _formatDate(String? value) {
    final date = DateTime.tryParse(value ?? '');
    if (date == null) return '—';
    final local = date.toLocal();
    return '${local.year.toString().padLeft(4, '0')}-'
        '${local.month.toString().padLeft(2, '0')}-'
        '${local.day.toString().padLeft(2, '0')}';
  }
}
