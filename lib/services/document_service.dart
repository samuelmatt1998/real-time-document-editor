// lib/services/document_service.dart
import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/document.dart' as app;
import 'auth_service.dart';

class DocumentService {
  static final _client = Supabase.instance.client;

    // Fetches all documents the current user can access
    // This includes documents they own AND documents shared with them
    static Future<List<app.Document>> fetchDocuments() async {
      final uid = AuthService.currentUserId!;

      // Step 1 — get documents owned by this user
      final owned = await _client
          .from('documents')
          .select()
          .eq('owner_id', uid)
          .order('updated_at', ascending: false);

      // Step 2 — get document IDs where user is a collaborator
      final collabRows = await _client
          .from('collaborators')
          .select('document_id')
          .eq('user_id', uid);

      final collabIds = (collabRows as List)
          .map((r) => r['document_id'] as String)
          .toList();

      // Step 3 — get those shared documents
      List<Map<String, dynamic>> shared = [];
      if (collabIds.isNotEmpty) {
        shared = await _client
            .from('documents')
            .select()
            .inFilter('id', collabIds)
            .order('updated_at', ascending: false);
      }

      // Step 4 — combine owned and shared, remove duplicates
      final all = <String, app.Document>{};
      for (final row in [...(owned as List), ...shared]) {
        final doc = app.Document.fromJson(row as Map<String, dynamic>);
        all[doc.id] = doc;
      }

      // Step 5 — sort by most recently updated
      final list = all.values.toList();
      list.sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
      return list;
    }
    static Future<app.Document> createDocument() async {
    final row = await _client
        .from('documents')
        .insert({
          'title': 'Untitled Document',
          'content': '',
          'owner_id': AuthService.currentUserId,
          'last_edited_by': AuthService.currentUserEmail,
        })
        .select()
        .single();
    return app.Document.fromJson(row);
  }
  static Future<void> deleteDocument(String id) async {
    await _client
        .from('documents')
        .delete()
        .eq('id', id);
  }

  static Future<void> renameDocument(String id, String newTitle) async {
    await _client
        .from('documents')
        .update({'title': newTitle.trim()})
        .eq('id', id);
  }

  static Future<app.Document> fetchDocument(String id) async {
    final row = await _client
        .from('documents')
        .select()
        .eq('id', id)
        .single();
    return app.Document.fromJson(row);
  }

  static Future<void> updateTitle(String id, String title) async {
    await _client
        .from('documents')
        .update({'title': title})
        .eq('id', id);
  }

  static Future<void> updateContent(String id, String content) async {
    await _client
        .from('documents')
        .update({
          'content': content,
          'last_edited_by': AuthService.currentUserEmail,
        })
        .eq('id', id);
  }

    static RealtimeChannel subscribeToDocument(
    String documentId,
    void Function(app.Document) onUpdate,
  ) {
    final channel = _client
        .channel('document_$documentId')
        .onPostgresChanges(
          event: PostgresChangeEvent.update,
          schema: 'public',
          table: 'documents',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'id',
            value: documentId,
          ),
          callback: (payload) {
            final doc = app.Document.fromJson(payload.newRecord);
            onUpdate(doc);
          },
        )
        .subscribe();
    return channel;
  }

  static Future<void> unsubscribe(RealtimeChannel channel) async {
    await _client.removeChannel(channel);
  }
}