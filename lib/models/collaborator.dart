class Collaborator {
  final String id;
  final String documentId;
  final String userId;
  final String? email;
  final String? name;
  final DateTime addedAt;

  const Collaborator({
    required this.id,
    required this.documentId,
    required this.userId,
    this.email,
    this.name,
    required this.addedAt,
  });

  factory Collaborator.fromJson(Map<String, dynamic> json) => Collaborator(
    id: json['id'] as String,
    documentId: json['document_id'] as String,
    userId: json['user_id'] as String,
    email: json['profiles'] != null
        ? (json['profiles'] as Map<String, dynamic>)['email'] as String?
        : null,
    name: json['profiles'] != null
        ? (json['profiles'] as Map<String, dynamic>)['name'] as String?
        : null,
    addedAt: DateTime.parse(json['added_at'] as String),
  );
}