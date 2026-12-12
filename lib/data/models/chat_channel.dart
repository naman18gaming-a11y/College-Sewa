import 'chat_message.dart';

class ChatChannel {
  final String id;
  final String name;
  final String description;
  final String type;
  final int memberCount;
  final ChatMessage? lastMessage;
  final int unreadCount;
  final DateTime createdAt;

  const ChatChannel({
    required this.id,
    required this.name,
    required this.description,
    required this.type,
    required this.memberCount,
    this.lastMessage,
    required this.unreadCount,
    required this.createdAt,
  });

  factory ChatChannel.fromJson(
    Map<String, dynamic> json, {
    Map<String, dynamic>? lastMessageRow,
    int memberCount = 0,
    int unreadCount = 0,
  }) {
    ChatMessage? last;
    final lm = lastMessageRow ?? _extractLastMessage(json);
    if (lm != null) {
      last = ChatMessage.fromJson(lm);
    }
    return ChatChannel(
      id: json['id'] as String,
      name: (json['name'] ?? '') as String,
      description: (json['description'] ?? '') as String,
      type: (json['type'] ?? 'general') as String,
      memberCount: memberCount,
      lastMessage: last,
      unreadCount: unreadCount,
      createdAt: DateTime.parse(json['created_at'] as String).toLocal(),
    );
  }

  static Map<String, dynamic>? _extractLastMessage(Map<String, dynamic> json) {
    final v = json['last_message'];
    if (v is Map<String, dynamic>) return v;
    if (v is Map) return Map<String, dynamic>.from(v);
    return null;
  }

  ChatChannel copyWith({
    String? id,
    String? name,
    String? description,
    String? type,
    int? memberCount,
    ChatMessage? lastMessage,
    bool clearLastMessage = false,
    int? unreadCount,
    DateTime? createdAt,
  }) {
    return ChatChannel(
      id: id ?? this.id,
      name: name ?? this.name,
      description: description ?? this.description,
      type: type ?? this.type,
      memberCount: memberCount ?? this.memberCount,
      lastMessage: clearLastMessage ? null : (lastMessage ?? this.lastMessage),
      unreadCount: unreadCount ?? this.unreadCount,
      createdAt: createdAt ?? this.createdAt,
    );
  }
}
