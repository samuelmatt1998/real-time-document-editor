// lib/services/document_service.dart
import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/document.dart' as app;
import 'auth_service.dart';
import '../models/collaborator.dart';

class DocumentService {
  static final _client = Supabase.instance.client;

    // Fetches all documents the current user can access
    // This includes documents they own AND documents shared with them
    //@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@
    static Future<List<app.Document>> fetchDocuments() async {
        final uid = AuthService.currentUserId!;
        

        final owned = await _client
            .from('documents')
            .select()
            .eq('owner_id', uid)
            .order('updated_at', ascending: false);
        

        final collabRows = await _client
            .from('collaborators')
            .select('document_id')
            .eq('user_id', uid);
       

        final collabIds = (collabRows as List)
            .map((r) => r['document_id'] as String)
            .toList();
        

        List<Map<String, dynamic>> shared = [];
        if (collabIds.isNotEmpty) {
          shared = await _client
              .from('documents')
              .select()
              .inFilter('id', collabIds)
              .order('updated_at', ascending: false);
          
        } else {
          
        }

        final all = <String, app.Document>{};
        for (final row in [...(owned as List), ...shared]) {
          final doc = app.Document.fromJson(row as Map<String, dynamic>);
          all[doc.id] = doc;
        }

        final list = all.values.toList();
        list.sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
        
        return list;
      }
    //@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@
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

   static Future<List<Collaborator>> fetchCollaborators(
      String documentId) async {
      final rows = await _client
          .from('collaborators')
          .select()
          .eq('document_id', documentId)
          .order('added_at');

      if ((rows as List).isEmpty) return [];

      final userIds = rows.map((r) => r['user_id'] as String).toList();
      

      final profiles = await _client
          .from('profiles')
          .select('id, email, name')
          .inFilter('id', userIds);
     

      final profileMap = <String, Map<String, dynamic>>{};
      for (final p in (profiles as List)) {
        profileMap[p['id'] as String] = p as Map<String, dynamic>;
      }
      

      return rows.map((r) {
        final row = Map<String, dynamic>.from(r as Map);
        final profile = profileMap[row['user_id'] as String] ?? {};
         
        return Collaborator.fromJson({
          ...row,
          'profiles': profile,
        });
      }).toList();
  }


  static Future<void> addCollaborator(
      String documentId, String email) async {
    // Look up user by email in profiles
    final rows = await _client
        .from('profiles')
        .select('id')
        .eq('email', email)
        .limit(1);

    if ((rows as List).isEmpty) {
      throw Exception('No user found with email "$email"');
    }

    final userId = rows.first['id'] as String;

    if (userId == AuthService.currentUserId) {
      throw Exception('You cannot add yourself as a collaborator');
    }

    // Check max collaborators
    final existing = await fetchCollaborators(documentId);
    if (existing.length >= 10) {
      throw Exception('Maximum of 10 collaborators reached');
    }

    // Check already added
    final alreadyAdded = existing.any((c) => c.userId == userId);
    if (alreadyAdded) {
      throw Exception('This user is already a collaborator');
    }

    await _client.from('collaborators').insert({
      'document_id': documentId,
      'user_id': userId,
    });
  }

  static Future<void> removeCollaborator(String collaboratorId) async {
    await _client
        .from('collaborators')
        .delete()
        .eq('id', collaboratorId);
  }
}