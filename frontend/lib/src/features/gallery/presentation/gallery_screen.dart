import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/api_client.dart';
import '../../../shared/app_scaffold.dart';
import '../../../shared/async_page.dart';

final galleryProvider = FutureProvider.autoDispose<List<Map<String, dynamic>>>((ref) async {
  final response = await ref.watch(apiClientProvider).dio.get('/images');
  return List<Map<String, dynamic>>.from(response.data);
});

class GalleryScreen extends ConsumerWidget {
  const GalleryScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return AppScaffold(
      title: 'Memory Gallery',
      child: RefreshIndicator(
        onRefresh: () => ref.refresh(galleryProvider.future),
        child: AsyncPage(
          value: ref.watch(galleryProvider),
          builder: (images) {
            if (images.isEmpty) return const Center(child: Text('No memories yet'));
            return GridView.builder(
              padding: const EdgeInsets.all(16),
              gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                maxCrossAxisExtent: 220,
                mainAxisSpacing: 12,
                crossAxisSpacing: 12,
                childAspectRatio: 0.8,
              ),
              itemCount: images.length,
              itemBuilder: (context, index) {
                final image = images[index];
                return Card(
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: () => showDialog<void>(
                      context: context,
                      builder: (context) => Dialog(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            AspectRatio(
                              aspectRatio: 4 / 3,
                              child: _ImagePreview(url: image['url']),
                            ),
                            ListTile(
                              title: Text(image['caption'] ?? 'No Caption'),
                              subtitle: Text('${image['book_title']} • ${image['chapter_title']}'),
                            ),
                          ],
                        ),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Expanded(child: _ImagePreview(url: image['url'])),
                        Padding(
                          padding: const EdgeInsets.all(8),
                          child: Text(
                            image['caption'] ?? image['chapter_title'] ?? 'Memory',
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            );
          },
        ),
      ),
    );
  }
}

class _ImagePreview extends ConsumerWidget {
  const _ImagePreview({required this.url});

  final String url;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    String finalUrl = url;
    if (!url.startsWith('http') && !url.startsWith('https')) {
      final base = ref.read(apiClientProvider).dio.options.baseUrl.replaceAll('/api/v1', '');
      finalUrl = '$base/$url';
    }
    return Image.network(
      finalUrl,
      fit: BoxFit.cover,
      errorBuilder: (_, __, ___) => Container(
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
        child: const Icon(Icons.broken_image, size: 36, color: Colors.grey),
      ),
    );
  }
}
