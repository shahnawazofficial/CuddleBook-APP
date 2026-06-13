import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/api_client.dart';
import '../../../core/auth/auth_controller.dart';
import '../../../shared/app_scaffold.dart';
import '../../../shared/async_page.dart';

final profileProvider = FutureProvider.autoDispose<Map<String, dynamic>>((ref) async {
  final response = await ref.watch(apiClientProvider).dio.get('/profile');
  return Map<String, dynamic>.from(response.data);
});

class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return AppScaffold(
      title: 'Profile',
      child: AsyncPage(
        value: ref.watch(profileProvider),
        builder: (profile) {
          final user = Map<String, dynamic>.from(profile['user']);
          final stats = Map<String, dynamic>.from(profile['stats']);
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              CircleAvatar(radius: 42, child: Text(user['name'].toString().substring(0, 1).toUpperCase())),
              const SizedBox(height: 12),
              Center(child: Text(user['name'], style: Theme.of(context).textTheme.headlineSmall)),
              Center(child: Text(user['email'])),
              const SizedBox(height: 24),
              Card(
                child: Column(
                  children: [
                    ListTile(title: const Text('Books created'), trailing: Text('${stats['books_created']}')),
                    ListTile(title: const Text('Chapters written'), trailing: Text('${stats['chapters_written']}')),
                    ListTile(title: const Text('Tasks completed'), trailing: Text('${stats['tasks_completed']}')),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              OutlinedButton.icon(
                onPressed: () => ref.read(authControllerProvider.notifier).logout(),
                icon: const Icon(Icons.logout),
                label: const Text('Logout'),
              ),
            ],
          );
        },
      ),
    );
  }
}
