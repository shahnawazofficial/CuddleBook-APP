import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_quill/flutter_quill.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:image_picker/image_picker.dart';
import 'package:image_cropper/image_cropper.dart';
import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'package:dio/dio.dart' as dio_pkg;

import '../../../core/api/api_client.dart';

final chapterProvider = FutureProvider.autoDispose.family<Map<String, dynamic>, int>((ref, chapterId) async {
  final response = await ref.watch(apiClientProvider).dio.get('/chapters/$chapterId');
  return Map<String, dynamic>.from(response.data);
});

class EditorScreen extends ConsumerStatefulWidget {
  const EditorScreen({required this.bookId, required this.chapterId, super.key});

  final int bookId;
  final int chapterId;

  @override
  ConsumerState<EditorScreen> createState() => _EditorScreenState();
}

class _EditorScreenState extends ConsumerState<EditorScreen> {
  QuillController? _controller;
  Timer? _autosaveTimer;
  String _saveState = 'Saved';
  late TextEditingController _titleController;
  late FocusNode _titleFocusNode;
  bool _isTitleInitialized = false;

  @override
  void initState() {
    super.initState();
    _titleController = TextEditingController();
    _titleFocusNode = FocusNode();
    _titleFocusNode.addListener(_onTitleFocusChanged);
  }

  @override
  void dispose() {
    _autosaveTimer?.cancel();
    _titleController.dispose();
    _titleFocusNode.dispose();
    _controller?.removeListener(_onEditorChanged);
    _controller?.dispose();
    super.dispose();
  }

  void _onTitleFocusChanged() {
    if (!_titleFocusNode.hasFocus) {
      _saveTitle(_titleController.text);
    }
  }

  void _onEditorChanged() {
    if (mounted) {
      setState(() {});
    }
  }

  int _getWordCount() {
    final text = _controller?.document.toPlainText().trim() ?? '';
    if (text.isEmpty) return 0;
    // Split on any whitespace
    return text.split(RegExp(r'\s+')).length;
  }

  int _getReadingTime(int wordCount) {
    return (wordCount / 200).ceil();
  }

  @override
  Widget build(BuildContext context) {
    final chapter = ref.watch(chapterProvider(widget.chapterId));
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: isDark ? const Color(0xFF121824) : const Color(0xFFF9F6F0),
      appBar: AppBar(
        backgroundColor: theme.colorScheme.surface,
        elevation: 0,
        automaticallyImplyLeading: false,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded),
          tooltip: 'Back',
          onPressed: () {
            if (context.canPop()) {
              context.pop();
            } else {
              context.go('/books');
            }
          },
        ),
        title: Text(
          _titleController.text.isNotEmpty ? _titleController.text : 'Editor',
          style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 18),
        ),
        actions: [
          _buildSaveStatusIndicator(),
          const SizedBox(width: 8),
          IconButton(
            onPressed: _saveNow,
            icon: const Icon(Icons.save_outlined),
            tooltip: 'Save Progress',
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: chapter.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, _) => Center(
          child: Card(
            margin: const EdgeInsets.all(24),
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.error_outline, size: 48, color: Colors.red),
                  const SizedBox(height: 16),
                  Text('Failed to load chapter content', style: theme.textTheme.titleMedium),
                  const SizedBox(height: 8),
                  Text(error.toString(), textAlign: TextAlign.center, style: const TextStyle(color: Colors.grey)),
                  const SizedBox(height: 16),
                  FilledButton(
                    onPressed: () => ref.invalidate(chapterProvider(widget.chapterId)),
                    child: const Text('Retry'),
                  ),
                ],
              ),
            ),
          ),
        ),
        data: (data) {
          if (_controller == null) {
            _controller = _controllerFrom(data['content']);
            _controller!.addListener(_onEditorChanged);
            _autosaveTimer ??= Timer.periodic(const Duration(seconds: 5), (_) => _saveNow());
          }
          if (!_isTitleInitialized) {
            _titleController.text = data['title'] ?? '';
            _isTitleInitialized = true;
          }

          final wordCount = _getWordCount();
          final readTime = _getReadingTime(wordCount);

          return Column(
            children: [
              // Editor Formatting Toolbar
              Container(
                color: theme.colorScheme.surface,
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      QuillSimpleToolbar(
                        controller: _controller!,
                        config: const QuillSimpleToolbarConfig(
                          showSearchButton: false,
                          showFontFamily: false,
                          showFontSize: false,
                          showBoldButton: true,
                          showItalicButton: true,
                          showUnderLineButton: true,
                          showStrikeThrough: false,
                          showColorButton: true,
                          showBackgroundColorButton: true,
                          showListNumbers: true,
                          showListBullets: true,
                          showListCheck: true,
                          showQuote: true,
                          showIndent: false,
                          showLink: true,
                        ),
                      ),
                      const VerticalDivider(width: 1, indent: 8, endIndent: 8),
                      IconButton(
                        onPressed: _pickAndInsertImage,
                        icon: const Icon(Icons.add_photo_alternate_outlined),
                        tooltip: 'Insert Image',
                      ),
                      const SizedBox(width: 8),
                    ],
                  ),
                ),
              ),
              const Divider(height: 1),
              
              // Editor Workspace
              Expanded(
                child: SingleChildScrollView(
                  child: Center(
                    child: Container(
                      constraints: const BoxConstraints(maxWidth: 800),
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
                      child: Card(
                        elevation: 1,
                        color: theme.colorScheme.surface,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                          side: BorderSide(
                            color: isDark ? Colors.white10 : Colors.black.withOpacity(0.05),
                          ),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              // Elegant Chapter Label
                              Text(
                                'CHAPTER ${data['chapter_number']}'.toUpperCase(),
                                style: theme.textTheme.labelMedium?.copyWith(
                                  letterSpacing: 2,
                                  color: theme.colorScheme.primary.withOpacity(0.8),
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              const SizedBox(height: 12),
                              
                              // Chapter Title field
                              TextFormField(
                                controller: _titleController,
                                focusNode: _titleFocusNode,
                                decoration: const InputDecoration(
                                  hintText: 'Enter Chapter Title...',
                                  border: InputBorder.none,
                                  focusedBorder: InputBorder.none,
                                  enabledBorder: InputBorder.none,
                                  contentPadding: EdgeInsets.zero,
                                ),
                                style: theme.textTheme.headlineMedium?.copyWith(
                                  fontWeight: FontWeight.bold,
                                  letterSpacing: -0.5,
                                ),
                              ),
                              const SizedBox(height: 16),
                              Divider(color: theme.dividerColor.withOpacity(0.5)),
                              const SizedBox(height: 16),
                              
                              // Quill Rich Text Editor
                              QuillEditor.basic(
                                controller: _controller!,
                                config: const QuillEditorConfig(
                                  autoFocus: true,
                                  placeholder: 'Start writing your memory chapter here...',
                                  scrollable: false, // Scroll handled by external SingleChildScrollView
                                  padding: EdgeInsets.zero,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),

              // Bottom Stats Bar
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                decoration: BoxDecoration(
                  color: theme.colorScheme.surface,
                  border: Border(top: BorderSide(color: theme.dividerColor.withOpacity(0.5))),
                ),
                child: SafeArea(
                  top: false,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        '$wordCount words  •  $readTime min read',
                        style: theme.textTheme.bodySmall?.copyWith(fontWeight: FontWeight.w500),
                      ),
                      Text(
                        'Autosave active',
                        style: theme.textTheme.bodySmall?.copyWith(color: Colors.grey[500]),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          );
        },
      ),
      // AI Sparks Assistant Menu
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _showAiMenu,
        icon: const Icon(Icons.auto_awesome),
        label: const Text('AI Assistant'),
        backgroundColor: Colors.deepPurple[400],
        foregroundColor: Colors.white,
      ),
    );
  }

  Widget _buildSaveStatusIndicator() {
    final theme = Theme.of(context);
    Color color = Colors.grey;
    String text = _saveState;

    if (_saveState == 'Saved') {
      color = Colors.green;
    } else if (_saveState.contains('Saving') || _saveState.contains('Generating') || _saveState.contains('Uploading')) {
      color = Colors.orange;
    } else if (_saveState == 'Offline draft') {
      color = Colors.blueGrey;
    }

    return Chip(
      avatar: CircleAvatar(
        radius: 4,
        backgroundColor: color,
      ),
      label: Text(
        text,
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.bold,
          color: theme.colorScheme.onSurface,
        ),
      ),
      backgroundColor: theme.colorScheme.surfaceContainerHighest.withOpacity(0.3),
      visualDensity: VisualDensity.compact,
      side: BorderSide.none,
    );
  }

  QuillController _controllerFrom(dynamic content) {
    final box = Hive.box('drafts');
    final draft = box.get('chapter-${widget.chapterId}');
    final source = draft ?? content ?? {'ops': []};

    final opsList = List.from(source['ops'] ?? []);
    if (opsList.isEmpty) {
      return QuillController(
        document: Document(),
        selection: const TextSelection.collapsed(offset: 0),
      );
    }

    try {
      final safeOps = opsList.map((op) {
        if (op is Map) {
          return Map<String, dynamic>.from(op);
        }
        return <String, dynamic>{};
      }).toList();

      return QuillController(
        document: Document.fromJson(safeOps),
        selection: const TextSelection.collapsed(offset: 0),
      );
    } catch (e) {
      debugPrint("Error loading document: $e");
      return QuillController(
        document: Document(),
        selection: const TextSelection.collapsed(offset: 0),
      );
    }
  }

  Future<void> _saveTitle(String title) async {
    if (title.trim().isEmpty) return;
    try {
      await ref.read(apiClientProvider).dio.patch('/chapters/${widget.chapterId}', data: {'title': title.trim()});
      ref.invalidate(chapterProvider(widget.chapterId));
    } catch (_) {
      // Offline fallback
    }
  }

  Future<void> _saveNow() async {
    final controller = _controller;
    if (controller == null) return;
    if (mounted) setState(() => _saveState = 'Saving...');
    final content = {'ops': controller.document.toDelta().toJson()};
    await Hive.box('drafts').put('chapter-${widget.chapterId}', content);
    try {
      await ref.read(apiClientProvider).dio.patch('/chapters/${widget.chapterId}', data: {
        'content': content,
        'title': _titleController.text.trim().isNotEmpty ? _titleController.text.trim() : null,
      });
      await Hive.box('drafts').delete('chapter-${widget.chapterId}');
      if (mounted) setState(() => _saveState = 'Saved');
    } catch (_) {
      if (mounted) setState(() => _saveState = 'Offline draft');
    }
  }

  void _showAiMenu() {
    final theme = Theme.of(context);
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: theme.colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (context) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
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
                  children: [
                    Icon(Icons.auto_awesome, color: Colors.deepPurple[400]),
                    const SizedBox(width: 8),
                    Text(
                      'AI Book Assistant',
                      style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
                    ),
                  ],
                ),
              ),
              const Divider(height: 1),
              ListTile(
                leading: const Icon(Icons.spellcheck, color: Colors.indigo),
                title: const Text('Fix Grammar & Flow'),
                subtitle: const Text('Polishes vocabulary, sentence structures and fixes typos'),
                onTap: () {
                  Navigator.pop(context);
                  _aiPreview('/ai/fix-grammar');
                },
              ),
              ListTile(
                leading: const Icon(Icons.auto_stories, color: Colors.purple),
                title: const Text('Story Mode (Enhance Description)'),
                subtitle: const Text('Expands on descriptions to make it feel like a novel'),
                onTap: () {
                  Navigator.pop(context);
                  _aiPreview('/ai/story-mode');
                },
              ),
              ListTile(
                leading: const Icon(Icons.title, color: Colors.amber),
                title: const Text('Suggest Chapter Titles'),
                subtitle: const Text('Analyzes your writing to suggest alternative titles'),
                onTap: () {
                  Navigator.pop(context);
                  _titleSuggestions();
                },
              ),
              ListTile(
                leading: const Icon(Icons.summarize, color: Colors.teal),
                title: const Text('Generate AI Summary'),
                subtitle: const Text('Summarizes the chapter for your bookshelf directory'),
                onTap: () {
                  Navigator.pop(context);
                  _summary();
                },
              ),
              const SizedBox(height: 12),
            ],
          ),
        );
      },
    );
  }

  Future<void> _aiPreview(String endpoint) async {
    final text = _controller?.document.toPlainText() ?? '';
    if (text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Cannot call AI on empty text.')),
      );
      return;
    }

    setState(() => _saveState = 'AI generating...');
    try {
      final response = await ref.read(apiClientProvider).dio.post(endpoint, data: {'text': text});
      if (!mounted) return;

      final resultText = response.data['result'];

      final accepted = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Row(
            children: [
              Icon(Icons.auto_awesome, color: Colors.purple),
              SizedBox(width: 8),
              Text('AI Assistant Suggestion'),
            ],
          ),
          content: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text('AI suggested content:', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: Colors.grey)),
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.grey.withOpacity(0.08),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(resultText),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Reject'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Accept & Replace'),
            ),
          ],
        ),
      );

      if (accepted == true) {
        // Safe replace content in Quill
        final length = _controller!.document.length;
        _controller!.replaceText(0, length - 1, resultText, null);
        await _saveNow();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('AI Assistant error: ${e.toString().replaceAll('Exception: ', '')}')),
        );
      }
    } finally {
      if (mounted) setState(() => _saveState = 'Saved');
    }
  }

  Future<void> _titleSuggestions() async {
    final content = {'ops': _controller?.document.toDelta().toJson() ?? []};
    setState(() => _saveState = 'AI generating...');
    try {
      final response = await ref.read(apiClientProvider).dio.post('/ai/titles', data: {'content': content});
      if (!mounted) return;

      final suggestions = List<String>.from(response.data['titles']);

      await showDialog<void>(
        context: context,
        builder: (context) => SimpleDialog(
          title: const Row(
            children: [
              Icon(Icons.title_rounded, color: Colors.amber),
              SizedBox(width: 8),
              Text('Choose a Title Suggestion'),
            ],
          ),
          children: [
            for (final title in suggestions)
              SimpleDialogOption(
                child: Card(
                  elevation: 0,
                  color: Theme.of(context).colorScheme.surfaceContainerLow,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                    child: Text(title, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w500)),
                  ),
                ),
                onPressed: () async {
                  setState(() => _titleController.text = title);
                  await _saveTitle(title);
                  if (context.mounted) Navigator.pop(context);
                },
              ),
          ],
        ),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('AI Title error: ${e.toString().replaceAll('Exception: ', '')}')),
        );
      }
    } finally {
      if (mounted) setState(() => _saveState = 'Saved');
    }
  }

  Future<void> _summary() async {
    final content = {'ops': _controller?.document.toDelta().toJson() ?? []};
    setState(() => _saveState = 'AI generating...');
    try {
      final response = await ref.read(apiClientProvider).dio.post('/ai/summary', data: {'content': content});
      if (!mounted) return;

      final summaryText = response.data['result'];

      final accepted = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Row(
            children: [
              Icon(Icons.summarize_outlined, color: Colors.teal),
              SizedBox(width: 8),
              Text('AI Chapter Summary'),
            ],
          ),
          content: SingleChildScrollView(child: Text(summaryText)),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Reject')),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Accept & Save'),
            ),
          ],
        ),
      );

      if (accepted == true) {
        await ref.read(apiClientProvider).dio.patch('/chapters/${widget.chapterId}', data: {'summary': summaryText});
        ref.invalidate(chapterProvider(widget.chapterId));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('AI Summary error: ${e.toString().replaceAll('Exception: ', '')}')),
        );
      }
    } finally {
      if (mounted) setState(() => _saveState = 'Saved');
    }
  }

  Future<void> _pickAndInsertImage() async {
    final picker = ImagePicker();
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.camera_alt_outlined),
              title: const Text('Camera'),
              onTap: () => Navigator.pop(context, ImageSource.camera),
            ),
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: const Text('Gallery'),
              onTap: () => Navigator.pop(context, ImageSource.gallery),
            ),
          ],
        ),
      ),
    );

    if (source == null) return;
    final pickedFile = await picker.pickImage(source: source);
    if (pickedFile == null) return;

    File imageFile = File(pickedFile.path);

    // 1. Crop Image
    try {
      final croppedFile = await ImageCropper().cropImage(
        sourcePath: imageFile.path,
        uiSettings: [
          AndroidUiSettings(
            toolbarTitle: 'Crop Cover Image',
            toolbarColor: Theme.of(context).colorScheme.primary,
            toolbarWidgetColor: Colors.white,
            initAspectRatio: CropAspectRatioPreset.original,
            lockAspectRatio: false,
            aspectRatioPresets: [
              CropAspectRatioPreset.square,
              CropAspectRatioPreset.ratio3x2,
              CropAspectRatioPreset.original,
              CropAspectRatioPreset.ratio4x3,
              CropAspectRatioPreset.ratio16x9
            ],
          ),
          IOSUiSettings(
            title: 'Crop Cover Image',
            aspectRatioPresets: [
              CropAspectRatioPreset.square,
              CropAspectRatioPreset.ratio3x2,
              CropAspectRatioPreset.original,
              CropAspectRatioPreset.ratio4x3,
              CropAspectRatioPreset.ratio16x9
            ],
          ),
        ],
      );
      if (croppedFile != null) {
        imageFile = File(croppedFile.path);
      }
    } catch (e) {
      debugPrint("Cropper fail or not supported: $e");
    }

    // 2. Compress Image
    try {
      final targetPath = '${imageFile.parent.path}/compressed_${DateTime.now().millisecondsSinceEpoch}.jpg';
      final compressedFile = await FlutterImageCompress.compressAndGetFile(
        imageFile.absolute.path,
        targetPath,
        quality: 80,
        minWidth: 1080,
        minHeight: 1080,
      );
      if (compressedFile != null) {
        imageFile = File(compressedFile.path);
      }
    } catch (e) {
      debugPrint("Compression fail or not supported: $e");
    }

    // 3. Ask for caption
    if (!mounted) return;
    final caption = await showDialog<String>(
      context: context,
      builder: (context) {
        final captionController = TextEditingController();
        return AlertDialog(
          title: const Text('Add Image Caption'),
          content: TextField(
            controller: captionController,
            decoration: const InputDecoration(
              labelText: 'Caption (e.g. Dal Lake, Srinagar)',
              border: OutlineInputBorder(),
            ),
            autofocus: true,
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context, ''), child: const Text('Skip')),
            FilledButton(
              onPressed: () => Navigator.pop(context, captionController.text),
              child: const Text('Save'),
            ),
          ],
        );
      },
    );

    if (caption == null) return;

    // 4. Upload to Backend
    setState(() => _saveState = 'Uploading image...');
    try {
      final formData = dio_pkg.FormData.fromMap({
        'chapter_id': widget.chapterId,
        'caption': caption.trim().isEmpty ? null : caption.trim(),
        'file': await dio_pkg.MultipartFile.fromFile(imageFile.path),
      });

      final response = await ref.read(apiClientProvider).dio.post(
        '/images/upload',
        data: formData,
      );

      final imageUrl = response.data['url'];

      String finalUrl = imageUrl;
      if (!imageUrl.startsWith('http')) {
        final base = ref.read(apiClientProvider).dio.options.baseUrl.replaceAll('/api/v1', '');
        finalUrl = '$base/$imageUrl';
      }

      // 5. Insert Image Embed and Caption in Quill document
      final controller = _controller;
      if (controller != null) {
        final index = controller.selection.baseOffset;
        controller.document.insert(index, '\n');
        controller.document.insert(index + 1, BlockEmbed.image(finalUrl));
        controller.document.insert(index + 2, '\n');

        if (caption.trim().isNotEmpty) {
          final captionText = '${caption.trim()}\n';
          controller.document.insert(index + 3, captionText);
          controller.formatText(index + 3, captionText.length - 1, Attribute.italic);
        }

        final newOffset = index + 3 + (caption.trim().isNotEmpty ? caption.trim().length + 1 : 0);
        controller.updateSelection(TextSelection.collapsed(offset: newOffset), ChangeSource.local);
      }

      await _saveNow();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to upload image: ${e.toString()}')),
        );
      }
    } finally {
      if (mounted) setState(() => _saveState = 'Saved');
    }
  }
}

