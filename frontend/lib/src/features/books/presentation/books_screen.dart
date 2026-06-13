import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/api/api_client.dart';
import '../../../shared/app_scaffold.dart';
import '../../../shared/async_page.dart';

final booksProvider = FutureProvider.autoDispose<List<Map<String, dynamic>>>((ref) async {
  final response = await ref.watch(apiClientProvider).dio.get('/books');
  return List<Map<String, dynamic>>.from(response.data);
});

final chaptersProvider = FutureProvider.autoDispose.family<List<Map<String, dynamic>>, int>((ref, bookId) async {
  final response = await ref.watch(apiClientProvider).dio.get('/books/$bookId/chapters');
  return List<Map<String, dynamic>>.from(response.data);
});

class BooksScreen extends ConsumerWidget {
  const BooksScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final booksAsync = ref.watch(booksProvider);

    return AppScaffold(
      title: 'My Bookshelf',
      actions: [
        IconButton(
          onPressed: () => _createBookDialog(context, ref),
          icon: const Icon(Icons.library_add_rounded),
          tooltip: 'New Book',
        ),
      ],
      child: RefreshIndicator(
        onRefresh: () => ref.refresh(booksProvider.future),
        child: AsyncPage(
          value: booksAsync,
          builder: (books) {
            if (books.isEmpty) {
              return Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(Icons.collections_bookmark_outlined, size: 80, color: Colors.grey),
                      const SizedBox(height: 16),
                      Text(
                        'Your bookshelf is empty',
                        style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        'Create a book like "Travel Diaries" or "My Memoir" to start writing chapters.',
                        style: TextStyle(color: Colors.grey),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 20),
                      FilledButton.icon(
                        onPressed: () => _createBookDialog(context, ref),
                        icon: const Icon(Icons.add),
                        label: const Text('Create Book'),
                      ),
                    ],
                  ),
                ),
              );
            }
            return GridView.builder(
              padding: const EdgeInsets.all(16),
              gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                maxCrossAxisExtent: 460,
                mainAxisExtent: 220,
                crossAxisSpacing: 16,
                mainAxisSpacing: 16,
              ),
              itemCount: books.length,
              itemBuilder: (context, index) => _BookShelfCard(book: books[index]),
            );
          },
        ),
      ),
    );
  }

  Future<void> _createBookDialog(BuildContext context, WidgetRef ref) async {
    final titleController = TextEditingController();
    final descController = TextEditingController();
    final coverController = TextEditingController();
    final formKey = GlobalKey<FormState>();

    final result = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Create New Book'),
        content: Form(
          key: formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  controller: titleController,
                  autofocus: true,
                  decoration: const InputDecoration(
                    labelText: 'Book Title *',
                    border: OutlineInputBorder(),
                  ),
                  validator: (val) => val == null || val.trim().isEmpty ? 'Title is required' : null,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: descController,
                  decoration: const InputDecoration(
                    labelText: 'Optional Description',
                    border: OutlineInputBorder(),
                  ),
                  maxLines: 2,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: coverController,
                  decoration: const InputDecoration(
                    labelText: 'Optional Cover Image URL',
                    prefixIcon: Icon(Icons.image),
                    border: OutlineInputBorder(),
                  ),
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          FilledButton(
            onPressed: () {
              if (formKey.currentState!.validate()) {
                Navigator.pop(context, true);
              }
            },
            child: const Text('Create'),
          ),
        ],
      ),
    );

    if (result == true) {
      await ref.read(apiClientProvider).dio.post('/books', data: {
        'title': titleController.text.trim(),
        'description': descController.text.trim().isEmpty ? null : descController.text.trim(),
        'cover_url': coverController.text.trim().isEmpty ? null : coverController.text.trim(),
      });
      ref.invalidate(booksProvider);
    }
  }
}

class _BookShelfCard extends ConsumerWidget {
  const _BookShelfCard({required this.book});

  final Map<String, dynamic> book;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final hasCover = book['cover_url'] != null && book['cover_url'].toString().startsWith('http');
    final desc = book['description'] ?? 'No description added yet.';
    final theme = Theme.of(context);

    return Card(
      clipBehavior: Clip.antiAlias,
      elevation: 2,
      child: InkWell(
        onTap: () => _showChapterSheet(context, ref),
        child: Row(
          children: [
            // Cover Image Card
            Container(
              width: 130,
              height: double.infinity,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [theme.colorScheme.primary, theme.colorScheme.secondary],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
              ),
              child: hasCover
                  ? Image.network(
                      book['cover_url'],
                      fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) => _BookPlaceholder(title: book['title']),
                    )
                  : _BookPlaceholder(title: book['title']),
            ),
            // Info Column
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      book['title'],
                      style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      desc,
                      style: theme.textTheme.bodySmall?.copyWith(color: Colors.grey[600]),
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const Spacer(),
                    Row(
                      children: [
                        Icon(Icons.library_books, size: 16, color: theme.colorScheme.primary),
                        const SizedBox(width: 4),
                        Text(
                          '${book['chapter_count']} Chapters',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                            color: theme.colorScheme.primary,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    // Action Buttons Row
                    Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        IconButton(
                          icon: const Icon(Icons.picture_as_pdf, size: 20),
                          onPressed: () => _exportPdf(context, ref),
                          tooltip: 'Generate Book PDF',
                          color: Colors.red[700],
                        ),
                        IconButton(
                          icon: const Icon(Icons.edit_outlined, size: 20),
                          onPressed: () => _editBookDialog(context, ref),
                          tooltip: 'Edit Book info',
                        ),
                        IconButton(
                          icon: const Icon(Icons.delete_outline, size: 20),
                          onPressed: () => _deleteBookDialog(context, ref),
                          tooltip: 'Delete Book',
                          color: theme.colorScheme.error,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showChapterSheet(BuildContext context, WidgetRef ref) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (context) {
        final chaptersAsync = ref.watch(chaptersProvider(book['id']));

        return DraggableScrollableSheet(
          initialChildSize: 0.6,
          minChildSize: 0.4,
          maxChildSize: 0.9,
          expand: false,
          builder: (context, scrollController) {
            return Column(
              children: [
                const SizedBox(height: 8),
                Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(color: Colors.grey[300], borderRadius: BorderRadius.circular(2)),
                ),
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              book['title'],
                              style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            const Text('Chapters List', style: TextStyle(color: Colors.grey)),
                          ],
                        ),
                      ),
                      FilledButton.icon(
                        onPressed: () => _createChapter(context, ref),
                        icon: const Icon(Icons.add),
                        label: const Text('Add Chapter'),
                      ),
                    ],
                  ),
                ),
                const Divider(height: 1),
                Expanded(
                  child: AsyncPage(
                    value: chaptersAsync,
                    builder: (chapters) {
                      if (chapters.isEmpty) {
                        return const Center(
                          child: Text('No chapters written yet in this book.'),
                        );
                      }
                      return ListView.builder(
                        controller: scrollController,
                        itemCount: chapters.length,
                        itemBuilder: (context, index) {
                          final ch = chapters[index];
                          return ListTile(
                            leading: CircleAvatar(
                              child: Text('${ch['chapter_number']}'),
                            ),
                            title: Text(ch['title']),
                            subtitle: ch['summary'] != null
                                ? Text(ch['summary'], maxLines: 2, overflow: TextOverflow.ellipsis)
                                : const Text('No summary generated.'),
                            trailing: const Icon(Icons.edit, size: 18),
                            onTap: () {
                              Navigator.pop(context);
                              context.go('/editor/${book['id']}/${ch['id']}');
                            },
                          );
                        },
                      );
                    },
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }

  Future<void> _createChapter(BuildContext context, WidgetRef ref) async {
    final titleController = TextEditingController();
    final result = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('New Chapter Title'),
        content: TextField(
          controller: titleController,
          autofocus: true,
          decoration: const InputDecoration(labelText: 'Title', border: OutlineInputBorder()),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
          FilledButton(
            onPressed: () => Navigator.pop(context, titleController.text),
            child: const Text('Create'),
          ),
        ],
      ),
    );

    if (result != null && result.trim().isNotEmpty) {
      final response = await ref.read(apiClientProvider).dio.post(
        '/books/${book['id']}/chapters',
        data: {'title': result.trim(), 'content': {'ops': []}},
      );
      ref.invalidate(chaptersProvider(book['id']));
      ref.invalidate(booksProvider);
      if (context.mounted) {
        Navigator.pop(context); // Close bottom sheet
        context.go('/editor/${book['id']}/${response.data['id']}');
      }
    }
  }

  Future<void> _editBookDialog(BuildContext context, WidgetRef ref) async {
    final titleController = TextEditingController(text: book['title']);
    final descController = TextEditingController(text: book['description'] ?? '');
    final coverController = TextEditingController(text: book['cover_url'] ?? '');
    final formKey = GlobalKey<FormState>();

    final result = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Edit Book Information'),
        content: Form(
          key: formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  controller: titleController,
                  decoration: const InputDecoration(labelText: 'Book Title *', border: OutlineInputBorder()),
                  validator: (val) => val == null || val.trim().isEmpty ? 'Title is required' : null,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: descController,
                  decoration: const InputDecoration(labelText: 'Description', border: OutlineInputBorder()),
                  maxLines: 2,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: coverController,
                  decoration: const InputDecoration(labelText: 'Cover Image URL', border: OutlineInputBorder()),
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          FilledButton(
            onPressed: () {
              if (formKey.currentState!.validate()) {
                Navigator.pop(context, true);
              }
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );

    if (result == true) {
      await ref.read(apiClientProvider).dio.patch('/books/${book['id']}', data: {
        'title': titleController.text.trim(),
        'description': descController.text.trim().isEmpty ? null : descController.text.trim(),
        'cover_url': coverController.text.trim().isEmpty ? null : coverController.text.trim(),
      });
      ref.invalidate(booksProvider);
    }
  }

  Future<void> _deleteBookDialog(BuildContext context, WidgetRef ref) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete Book?'),
        content: Text('Are you sure you want to delete "${book['title']}"? This will soft-delete all chapters in this book as well.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Theme.of(context).colorScheme.error),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirm == true) {
      await ref.read(apiClientProvider).dio.delete('/books/${book['id']}');
      ref.invalidate(booksProvider);
    }
  }

  Future<void> _exportPdf(BuildContext context, WidgetRef ref) async {
    // 1. Trigger generation job
    final response = await ref.read(apiClientProvider).dio.post('/pdf/books/${book['id']}/generate');
    final jobId = response.data['id'];

    if (!context.mounted) return;

    // 2. Show polling status dialog
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (context) {
        return _PdfExportStatusDialog(jobId: jobId);
      },
    );
  }
}

class _BookPlaceholder extends StatelessWidget {
  const _BookPlaceholder({required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(12),
      child: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.menu_book, color: Colors.white, size: 36),
            const SizedBox(height: 8),
            Text(
              title,
              style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.bold),
              maxLines: 2,
              textAlign: TextAlign.center,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }
}

class _PdfExportStatusDialog extends ConsumerStatefulWidget {
  const _PdfExportStatusDialog({required this.jobId});

  final int jobId;

  @override
  ConsumerState<_PdfExportStatusDialog> createState() => _PdfExportStatusDialogState();
}

class _PdfExportStatusDialogState extends ConsumerState<_PdfExportStatusDialog> {
  String _status = 'pending';
  String? _error;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _startPolling();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _startPolling() {
    _timer = Timer.periodic(const Duration(seconds: 2), (timer) async {
      try {
        final response = await ref.read(apiClientProvider).dio.get('/pdf/jobs/${widget.jobId}');
        final status = response.data['status'];
        if (status == 'completed' || status == 'failed') {
          timer.cancel();
          setState(() {
            _status = status;
            _error = response.data['error'];
          });
        } else {
          setState(() {
            _status = status;
          });
        }
      } catch (e) {
        timer.cancel();
        setState(() {
          _status = 'failed';
          _error = 'Connection lost during export.';
        });
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final isDone = _status == 'completed';
    final isFailed = _status == 'failed';
    
    // Construct the download URL dynamically
    final base = ref.read(apiClientProvider).dio.options.baseUrl.replaceAll('/api/v1', '');
    final downloadUrl = '$base/api/v1/pdf/jobs/${widget.jobId}/download';

    return AlertDialog(
      title: const Text('Exporting Book PDF'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (!isDone && !isFailed) ...[
            const CircularProgressIndicator(),
            const SizedBox(height: 16),
            Text('Generating PDF files... Status: $_status'),
          ] else if (isDone) ...[
            const Icon(Icons.check_circle_rounded, color: Colors.green, size: 48),
            const SizedBox(height: 16),
            const Text(
              'Your book PDF has been successfully generated!',
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 12),
            SelectableText(
              downloadUrl,
              style: TextStyle(color: Colors.blue[800], fontSize: 12, decoration: TextDecoration.underline),
              textAlign: TextAlign.center,
            ),
          ] else ...[
            const Icon(Icons.error_outline_rounded, color: Colors.red, size: 48),
            const SizedBox(height: 16),
            Text('Export failed: ${_error ?? "Unknown error"}'),
          ],
        ],
      ),
      actions: [
        if (isDone || isFailed)
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Dismiss'),
          ),
      ],
    );
  }
}
