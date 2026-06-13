import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/api_client.dart';
import '../../../shared/app_scaffold.dart';
import '../../../shared/async_page.dart';

final moodStatsProvider = FutureProvider.autoDispose<Map<String, dynamic>>((ref) async {
  final response = await ref.watch(apiClientProvider).dio.get('/moods/stats?days=365');
  return Map<String, dynamic>.from(response.data);
});

class MoodDashboardScreen extends ConsumerWidget {
  const MoodDashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return AppScaffold(
      title: 'Mood Dashboard',
      child: AsyncPage(
        value: ref.watch(moodStatsProvider),
        builder: (stats) {
          final distribution = Map<String, dynamic>.from(stats['distribution']);
          if (distribution.isEmpty) return const Center(child: Text('No mood entries yet'));
          final colors = [Colors.teal, Colors.blue, Colors.indigo, Colors.red, Colors.amber];
          final entries = distribution.entries.toList();
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              SizedBox(
                height: 260,
                child: PieChart(
                  PieChartData(
                    sections: [
                      for (var i = 0; i < entries.length; i++)
                        PieChartSectionData(
                          color: colors[i % colors.length],
                          value: (entries[i].value as num).toDouble(),
                          title: entries[i].key,
                          radius: 90,
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
              for (final entry in entries) ListTile(title: Text(entry.key), trailing: Text('${entry.value}')),
            ],
          );
        },
      ),
    );
  }
}
