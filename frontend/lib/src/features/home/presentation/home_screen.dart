import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/api/api_client.dart';
import '../../../shared/app_scaffold.dart';
import '../../../shared/async_page.dart';

final homeSummaryProvider = FutureProvider.autoDispose<Map<String, dynamic>>((ref) async {
  final response = await ref.watch(apiClientProvider).dio.get('/home/summary');
  return Map<String, dynamic>.from(response.data);
});

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return AppScaffold(
      title: 'Today',
      actions: [
        IconButton(
          onPressed: () => context.push('/moods'),
          icon: const Icon(Icons.insights_rounded),
          tooltip: 'Mood dashboard',
        ),
      ],
      child: RefreshIndicator(
        onRefresh: () => ref.refresh(homeSummaryProvider.future),
        child: AsyncPage(
          value: ref.watch(homeSummaryProvider),
          builder: (summary) {
            final stats = Map<String, dynamic>.from(summary['stats']);
            final hour = DateTime.now().hour;
            final greeting = hour < 12
                ? 'Good Morning'
                : hour < 17
                    ? 'Good Afternoon'
                    : 'Good Evening';

            final currentMood = stats['today_mood']?.toString();

            Future<void> updateMood(String moodValue) async {
              try {
                final todayStr = DateFormat('yyyy-MM-dd').format(DateTime.now());
                await ref.read(apiClientProvider).dio.put('/moods/daily', data: {
                  'mood': moodValue,
                  'date': todayStr,
                  'chapter_id': null,
                });
                ref.invalidate(homeSummaryProvider);
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text("Today's mood updated to $moodValue!"),
                      duration: const Duration(seconds: 2),
                    ),
                  );
                }
              } catch (_) {
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Failed to update mood. Are you offline?')),
                  );
                }
              }
            }

            return ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Text(
                  '$greeting, ${summary['greeting_name']}',
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                ),
                const SizedBox(height: 16),
                _MoodSelectorCard(
                  currentMood: currentMood,
                  onSelected: updateMood,
                ),
                const SizedBox(height: 20),
                Text(
                  'Your Stats',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                ),
                const SizedBox(height: 8),
                SizedBox(
                  height: 100,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    children: [
                      _StatCard(label: 'Books', value: '${stats['total_books']}', icon: Icons.menu_book),
                      _StatCard(label: 'Chapters', value: '${stats['total_chapters']}', icon: Icons.library_books),
                      _StatCard(label: 'Memories', value: '${stats['total_memories']}', icon: Icons.photo_library),
                      _StatCard(label: 'Tasks Due', value: '${stats['pending_tasks']}', icon: Icons.playlist_add_check),
                    ],
                  ),
                ),
                const SizedBox(height: 24),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Continue Writing',
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(
                            fontWeight: FontWeight.bold,
                          ),
                    ),
                    TextButton(
                      onPressed: () => context.go('/books'),
                      child: const Text('View Books'),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                if (List.from(summary['continue_writing']).isEmpty)
                  Card(
                    color: Theme.of(context).colorScheme.surfaceContainerLowest,
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        children: [
                          const Icon(Icons.note_alt_outlined, size: 40, color: Colors.grey),
                          const SizedBox(height: 8),
                          const Text(
                            'No recently edited chapters found.',
                            style: TextStyle(color: Colors.grey),
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: 8),
                          FilledButton(
                            onPressed: () => context.go('/books'),
                            child: const Text('Go to Books'),
                          ),
                        ],
                      ),
                    ),
                  )
                else
                  for (final item in List<Map<String, dynamic>>.from(summary['continue_writing']))
                    Card(
                      elevation: 1,
                      margin: const EdgeInsets.only(bottom: 12),
                      child: ListTile(
                        leading: const CircleAvatar(
                          child: Icon(Icons.edit_note_rounded),
                        ),
                        title: Text(
                          item['chapter_title'],
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                        subtitle: Text(
                          '${item['book_title']} • Edited ${DateFormat.yMMMd().format(DateTime.parse(item['last_edited']))}',
                          style: TextStyle(color: Colors.grey[600]),
                        ),
                        trailing: const Icon(Icons.arrow_forward_ios, size: 16),
                        onTap: () => context.go('/editor/${item['book_id']}/${item['chapter_id']}'),
                      ),
                    ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _MoodSelectorCard extends StatelessWidget {
  const _MoodSelectorCard({required this.currentMood, required this.onSelected});

  final String? currentMood;
  final ValueChanged<String> onSelected;

  static const moods = [
    {'value': 'happy', 'emoji': '😊', 'label': 'Happy'},
    {'value': 'calm', 'emoji': '😌', 'label': 'Calm'},
    {'value': 'sad', 'emoji': '😔', 'label': 'Sad'},
    {'value': 'angry', 'emoji': '😡', 'label': 'Angry'},
    {'value': 'tired', 'emoji': '😴', 'label': 'Tired'},
  ];

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 2,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              "How's your mood today?",
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
            ),
            const SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: moods.map((m) {
                final isSelected = currentMood == m['value'];
                return InkWell(
                  onTap: () => onSelected(m['value']!),
                  borderRadius: BorderRadius.circular(12),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                    decoration: BoxDecoration(
                      color: isSelected
                          ? Theme.of(context).colorScheme.primaryContainer
                          : Colors.transparent,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: isSelected
                            ? Theme.of(context).colorScheme.primary
                            : Colors.transparent,
                        width: 1.5,
                      ),
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          m['emoji']!,
                          style: const TextStyle(fontSize: 28),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          m['label']!,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }).toList(),
            ),
          ],
        ),
      ),
    );
  }
}

class _StatCard extends StatelessWidget {
  const _StatCard({required this.label, required this.value, required this.icon});

  final String label;
  final String value;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 125,
      margin: const EdgeInsets.only(right: 12),
      child: Card(
        elevation: 1,
        color: Theme.of(context).colorScheme.surfaceContainerLow,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    value,
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                  ),
                  Icon(icon, size: 18, color: Theme.of(context).colorScheme.secondary),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                label,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: Colors.grey[600],
                    ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
