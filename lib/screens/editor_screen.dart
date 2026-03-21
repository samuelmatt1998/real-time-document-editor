import 'dart:async';
import 'package:flutter/material.dart';
import '../models/document.dart';
import '../services/auth_service.dart';
import '../services/document_service.dart';

class EditorScreen extends StatefulWidget {
  final Document document;

  const EditorScreen({super.key, required this.document});

  @override
  State<EditorScreen> createState() => _EditorScreenState();
}

class _EditorScreenState extends State<EditorScreen> {
  late Document _doc;
  late TextEditingController _titleCtrl;
  late TextEditingController _contentCtrl;

  Timer? _saveTimer;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _doc = widget.document;
    _titleCtrl = TextEditingController(text: _doc.title);
    _contentCtrl = TextEditingController(text: _doc.content);

    // Listen for content changes — debounce save
    _contentCtrl.addListener(_onContentChanged);
    _titleCtrl.addListener(_onTitleChanged);
  }

  @override
  void dispose() {
    // Cancel any pending save timer
    _saveTimer?.cancel();
    _contentCtrl.removeListener(_onContentChanged);
    _titleCtrl.removeListener(_onTitleChanged);
    _contentCtrl.dispose();
    _titleCtrl.dispose();
    super.dispose();
  }

  // ── Debounce — waits 600ms after user stops typing before saving
  void _onContentChanged() {
    _saveTimer?.cancel();
    _saveTimer = Timer(
      const Duration(milliseconds: 600),
      _saveContent,
    );
  }

  void _onTitleChanged() {
    _saveTimer?.cancel();
    _saveTimer = Timer(
      const Duration(milliseconds: 800),
      _saveTitle,
    );
  }

  Future<void> _saveContent() async {
    if (!mounted) return;
    setState(() => _saving = true);
    try {
      await DocumentService.updateContent(_doc.id, _contentCtrl.text);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Save failed — check connection')),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _saveTitle() async {
    if (_titleCtrl.text.trim().isEmpty) return;
    try {
      await DocumentService.updateTitle(_doc.id, _titleCtrl.text.trim());
    } catch (_) {}
  }

  void _goBack() {
    // Flush any pending saves before leaving
    _saveTimer?.cancel();
    _saveContent();
    _saveTitle();
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey[50],
      body: Column(
        children: [

          // ── Top bar
          Container(
            height: 56,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            color: Colors.white,
            child: Row(
              children: [
                // Back button
                IconButton(
                  onPressed: _goBack,
                  tooltip: 'Back',
                  icon: const Icon(Icons.arrow_back, size: 20),
                ),
                const SizedBox(width: 8),

                // Editable title
                Expanded(
                  child: TextField(
                    controller: _titleCtrl,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                    ),
                    decoration: const InputDecoration(
                      border: InputBorder.none,
                      enabledBorder: InputBorder.none,
                      focusedBorder: InputBorder.none,
                      filled: false,
                      contentPadding: EdgeInsets.zero,
                      hintText: 'Untitled Document',
                    ),
                  ),
                ),

                const SizedBox(width: 12),

                // Save status indicator
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 200),
                  child: _saving
                      ? Row(
                          key: const ValueKey('saving'),
                          mainAxisSize: MainAxisSize.min,
                          children: const [
                            SizedBox(
                              width: 12,
                              height: 12,
                              child: CircularProgressIndicator(
                                strokeWidth: 1.5,
                              ),
                            ),
                            SizedBox(width: 6),
                            Text(
                              'Saving',
                              style: TextStyle(
                                color: Colors.grey,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        )
                      : Row(
                          key: const ValueKey('saved'),
                          mainAxisSize: MainAxisSize.min,
                          children: const [
                            Icon(
                              Icons.cloud_done_outlined,
                              size: 14,
                              color: Colors.green,
                            ),
                            SizedBox(width: 6),
                            Text(
                              'Saved',
                              style: TextStyle(
                                color: Colors.green,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                ),
              ],
            ),
          ),

          // ── Formatting toolbar
          Container(
            height: 44,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            color: Colors.white,
            child: Row(
              children: [
                // Undo
                IconButton(
                  onPressed: () => _contentCtrl.value = _contentCtrl.value,
                  tooltip: 'Undo (Ctrl+Z)',
                  icon: const Icon(Icons.undo, size: 20, color: Colors.black87),
                ),
                // Redo
                IconButton(
                  onPressed: () => _contentCtrl.value = _contentCtrl.value,
                  tooltip: 'Redo (Ctrl+Y)',
                  icon: const Icon(Icons.redo, size: 20, color: Colors.black87),
                ),
              ],
            ),
          ),

          const Divider(height: 1),

          // ── Editor body
          Expanded(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 760),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 48,
                    vertical: 48,
                  ),
                  child: TextField(
                    controller: _contentCtrl,
                    maxLines: null,
                    expands: true,
                    style: const TextStyle(
                      fontSize: 16,
                      height: 1.75,
                    ),
                    decoration: const InputDecoration(
                      border: InputBorder.none,
                      enabledBorder: InputBorder.none,
                      focusedBorder: InputBorder.none,
                      filled: false,
                      hintText: 'Start writing...',
                      contentPadding: EdgeInsets.zero,
                    ),
                  ),
                ),
              ),
            ),
          ),

        ],
      ),
    );
  }
}