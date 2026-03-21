import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_quill/flutter_quill.dart';
import '../models/document.dart' as app;
import '../services/document_service.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class EditorScreen extends StatefulWidget {
  final app.Document document;
  const EditorScreen({super.key, required this.document});

  @override
  State<EditorScreen> createState() => _EditorScreenState();
}

class _EditorScreenState extends State<EditorScreen> {
  late app.Document _doc;
  late TextEditingController _titleCtrl;
  late QuillController _quillCtrl;

  RealtimeChannel? _realtimeChannel;
  bool _syncing = false;
  bool _localChange = false;

  Timer? _saveTimer;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _doc = widget.document;
    _titleCtrl = TextEditingController(text: _doc.title);
    _quillCtrl = _buildQuillController(_doc.content);
    _quillCtrl.addListener(_onContentChanged);
    _titleCtrl.addListener(_onTitleChanged);
    _subscribeRealtime(); 
  }

  void _subscribeRealtime() {
  _realtimeChannel = DocumentService.subscribeToDocument(
    _doc.id,
    (updatedDoc) {
      if (!mounted) return;

      // Skip if this update was triggered by us
      if (_localChange) {
        _localChange = false;
        return;
      }

      setState(() {
        _syncing = true;
        _doc = updatedDoc;
      });

      // Update editor content with incoming changes
      _quillCtrl.removeListener(_onContentChanged);
      final incoming = _buildQuillController(updatedDoc.content);
      _quillCtrl.document = incoming.document;
      _quillCtrl.addListener(_onContentChanged);

      // Update title if changed
      if (updatedDoc.title != _titleCtrl.text) {
        _titleCtrl.removeListener(_onTitleChanged);
        _titleCtrl.text = updatedDoc.title;
        _titleCtrl.addListener(_onTitleChanged);
      }

      // Hide syncing indicator after 1 second
      Future.delayed(const Duration(seconds: 1), () {
        if (mounted) setState(() => _syncing = false);
      });
    },
  );
}

  @override
  void dispose() {
    _saveTimer?.cancel();
    _quillCtrl.removeListener(_onContentChanged);
    _titleCtrl.removeListener(_onTitleChanged);
    _quillCtrl.dispose();
    _titleCtrl.dispose();
    if (_realtimeChannel != null) {
      DocumentService.unsubscribe(_realtimeChannel!);
    }
    super.dispose();
  }

  // ── Builds QuillController from saved Delta JSON
  // Falls back to empty doc if content is plain text or empty
  QuillController _buildQuillController(String content) {
    try {
      if (content.isNotEmpty) {
        final deltaJson = jsonDecode(content) as List;
        final doc = Document.fromJson(deltaJson);
        return QuillController(
          document: doc,
          selection: const TextSelection.collapsed(offset: 0),
        );
      }
    } catch (_) {
      // Old plain text doc — start fresh
    }
    return QuillController.basic();
  }

  // ── Debounce save
  void _onContentChanged() {
    _saveTimer?.cancel();
    _saveTimer = Timer(
      const Duration(milliseconds: 600),// change to seconds:value for testing real time loading and remove after testing
      _saveContent,
    );
  }

  void _onTitleChanged() {
    _saveTimer?.cancel();
    _saveTimer = Timer(
      const Duration(milliseconds: 800),// change to seconds:value for testing real time loading and remove after testing
      _saveTitle,
    );
  }

  Future<void> _saveContent() async {
      if (!mounted) return;
      setState(() => _saving = true);
      _localChange = true; 
      try {
        final deltaJson = jsonEncode(
          _quillCtrl.document.toDelta().toJson(),
        );
        await DocumentService.updateContent(_doc.id, deltaJson);
      } catch (_) {
        _localChange = false; 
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
                IconButton(
                  onPressed: _goBack,
                  tooltip: 'Back',
                  icon: const Icon(Icons.arrow_back, size: 20),
                ),
                const SizedBox(width: 8),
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
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 200),
                  child: _syncing
                      ? Row(
                          key: const ValueKey('syncing'),
                          mainAxisSize: MainAxisSize.min,
                          children: const [
                            Icon(Icons.sync, size: 14, color: Colors.orange),
                            SizedBox(width: 6),
                            Text(
                              'Syncing',
                              style: TextStyle(color: Colors.orange, fontSize: 12),
                            ),
                          ],
                        )
                      : _saving
                          ? Row(
                              key: const ValueKey('saving'),
                              mainAxisSize: MainAxisSize.min,
                              children: const [
                                SizedBox(
                                  width: 12,
                                  height: 12,
                                  child: CircularProgressIndicator(strokeWidth: 1.5),
                                ),
                                SizedBox(width: 6),
                                Text(
                                  'Saving',
                                  style: TextStyle(color: Colors.grey, fontSize: 12),
                                ),
                              ],
                            )
                          : Row(
                              key: const ValueKey('saved'),
                              mainAxisSize: MainAxisSize.min,
                              children: const [
                                Icon(Icons.cloud_done_outlined, size: 14, color: Colors.green),
                                SizedBox(width: 6),
                                Text(
                                  'Saved',
                                  style: TextStyle(color: Colors.green, fontSize: 12),
                                ),
                              ],
                            ),
                ),
              ],
            ),
          ),

          // ── Formatting toolbar
          // US-08: bold, italic, font size
          // US-17: undo, redo
          Container(
            color: Colors.white,
            child: QuillSimpleToolbar(
              controller: _quillCtrl,
              config: const QuillSimpleToolbarConfig(
                showBoldButton: true,
                showItalicButton: true,
                showUnderLineButton: false,
                showStrikeThrough: false,
                showInlineCode: false,
                showColorButton: false,
                showBackgroundColorButton: false,
                showClearFormat: false,
                showAlignmentButtons: false,
                showLeftAlignment: false,
                showCenterAlignment: false,
                showRightAlignment: false,
                showJustifyAlignment: false,
                showHeaderStyle: false,
                showListNumbers: false,
                showListBullets: false,
                showListCheck: false,
                showCodeBlock: false,
                showQuote: false,
                showIndent: false,
                showLink: false,
                showUndo: true,
                showRedo: true,
                showFontSize: true,
                showDividers: true,
                showSubscript: false,      
                showSuperscript: false,
              ),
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
                  // US-13: placeholder text built into Quill
                  child: QuillEditor.basic(
                    controller: _quillCtrl,
                    config: const QuillEditorConfig(
                      placeholder: 'Start writing...',
                      expands: true,
                      padding: EdgeInsets.zero,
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