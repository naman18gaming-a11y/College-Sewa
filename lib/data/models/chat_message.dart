class ChatMessage {
  final String id;
  final String channelId;
  final String senderId;
  final String senderName;
  final String? senderPhotoUrl;
  final String content;
  final DateTime createdAt;
  final DateTime? editedAt;

  const ChatMessage({
    required this.id,
    required this.channelId,
    required this.senderId,
    required this.senderName,
    this.senderPhotoUrl,
    required this.content,
    required this.createdAt,
    this.editedAt,
  });

  /// Parse a Supabase row joined with the sender's student profile.
  ///
  /// Accepts either a flat row (content/created_at etc. directly on the
  /// `chat_messages` row) or a row that already contains a `sender` join
  /// produced by the service layer.
  factory ChatMessage.fromJson(
    Map<String, dynamic> json, {
    Map<String, dynamic>? sender,
  }) {
    final s = sender ?? _extractSender(json);
    final name = (s?['name'] ?? 'Unknown') as String;
    final photo = (s?['photo_url'] ?? s?['photoUrl']) as String?;

    return ChatMessage(
      id: json['id'] as String,
      channelId: json['channel_id'] as String,
      senderId: json['sender_id'] as String,
      senderName: name,
      senderPhotoUrl: (photo != null && photo.isNotEmpty) ? photo : null,
      content: (json['content'] ?? '') as String,
      createdAt: DateTime.parse(json['created_at'] as String).toLocal(),
      editedAt: json['edited_at'] == null
          ? null
          : DateTime.parse(json['edited_at'] as String).toLocal(),
    );
  }

  static Map<String, dynamic>? _extractSender(Map<String, dynamic> json) {
    final s = json['sender'];
    if (s is Map<String, dynamic>) return s;
    if (s is Map) return Map<String, dynamic>.from(s);
    return null;
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'channel_id': channelId,
      'sender_id': senderId,
      'sender_name': senderName,
      'sender_photo_url': senderPhotoUrl,
      'content': content,
      'created_at': createdAt.toUtc().toIso8601String(),
      'edited_at': editedAt?.toUtc().toIso8601String(),
    };
  }

  ChatMessage copyWith({
    String? id,
    String? channelId,
    String? senderId,
    String? senderName,
    String? senderPhotoUrl,
    String? content,
    DateTime? createdAt,
    DateTime? editedAt,
  }) {
    return ChatMessage(
      id: id ?? this.id,
      channelId: channelId ?? this.channelId,
      senderId: senderId ?? this.senderId,
      senderName: senderName ?? this.senderName,
      senderPhotoUrl: senderPhotoUrl ?? this.senderPhotoUrl,
      content: content ?? this.content,
      createdAt: createdAt ?? this.createdAt,
      editedAt: editedAt ?? this.editedAt,
    );
  }
}
