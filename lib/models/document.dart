// lib/models/document.dart

class Document {
  final String id;
  final String title;
  final String content;
  final String ownerId;
  final String? lastEditedBy;  // nullable — might not exist yet
  final DateTime createdAt;
  final DateTime updatedAt;

  const Document({
    required this.id,
    required this.title,
    required this.content,
    required this.ownerId,
    this.lastEditedBy,
    required this.createdAt,
    required this.updatedAt,
  });

  // Converts a raw Supabase row into a Document object
  // This is called fromJson but it's really fromMap —
  // Supabase returns rows as Map<String, dynamic>
  factory Document.fromJson(Map<String, dynamic> json) => Document(
    id: json['id'] as String,
    title: json['title'] as String,
    content: json['content'] as String,
    ownerId: json['owner_id'] as String,
    lastEditedBy: json['last_edited_by'] as String?,
    createdAt: DateTime.parse(json['created_at'] as String),
    updatedAt: DateTime.parse(json['updated_at'] as String),
  );

  // Creates a copy of this document with some fields changed
  // Used when updating local state without refetching from DB
  Document copyWith({
    String? id,
    String? title,
    String? content,
    String? ownerId,
    String? lastEditedBy,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) => Document(
    id: id ?? this.id,
    title: title ?? this.title,
    content: content ?? this.content,
    ownerId: ownerId ?? this.ownerId,
    lastEditedBy: lastEditedBy ?? this.lastEditedBy,
    createdAt: createdAt ?? this.createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
  );
}