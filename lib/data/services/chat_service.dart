import 'dart:async';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/utils/safe_search.dart';

import '../models/chat_channel.dart';
import '../models/chat_message.dart';

/// Real-time chat service backed by Supabase.
///
/// Uses the `chat_channels`, `chat_channel_members`, and `chat_messages`
/// tables, with Realtime subscriptions for instant updates.
class ChatService {
  ChatService._();
  static final ChatService instance = ChatService._();
  final SupabaseClient _supabase = Supabase.instance.client;

  String get _currentUserId => _supabase.auth.currentUser?.id ?? '';

  /// List of channels the current user is a member of, with latest message
  /// and unread counts.
  Future<List<ChatChannel>> getChannels() async {
    final userId = _currentUserId;
    if (userId.isEmpty) return [];

    // Fetch memberships + last message + unread count via subqueries.
    // We separate the query into a simpler approach for reliability.
    final membersResponse = await _supabase
        .from('chat_channel_members')
        .select('channel_id, joined_at, last_read_at')
        .eq('student_id', userId);

    final List<ChatChannel> result = [];
    for (final row in membersResponse) {
      final channelId = row['channel_id'] as String;

      // Fetch channel info
      final channelResp = await _supabase
          .from('chat_channels')
          .select('id, name, description, type, created_at')
          .eq('id', channelId)
          .maybeSingle();
      if (channelResp == null) continue;

      // Fetch last message (newest, non-deleted)
      final msgResp = await _supabase
          .from('chat_messages')
          .select('id, channel_id, sender_id, content, created_at, edited_at, deleted_at, sender:sender_id (id, name, photo_url)')
          .eq('channel_id', channelId)
          .isFilter('deleted_at', null)
          .order('created_at', ascending: false)
          .limit(1);

      // Unread count = messages created after last_read_at (or all if never read)
      final lastReadStr = row['last_read_at'];
      int unreadCount = 0;
      final unreadResp = await _supabase
          .from('chat_messages')
          .select('id')
          .eq('channel_id', channelId)
          .isFilter('deleted_at', null);

      final lastReadDt = lastReadStr == null ? null : DateTime.parse(lastReadStr as String);
      for (final msg in unreadResp) {
        final msgCreated = DateTime.parse(msg['created_at'] as String);
        if (lastReadDt == null || msgCreated.isAfter(lastReadDt)) {
          unreadCount++;
        }
      }

      // Member count
      final countResp = await _supabase
          .from('chat_channel_members')
          .select('student_id')
          .eq('channel_id', channelId);
      final memberCount = countResp.length;

      result.add(ChatChannel.fromJson(
        channelResp,
        lastMessageRow: msgResp.isNotEmpty ? msgResp.first : null,
        memberCount: memberCount,
        unreadCount: unreadCount,
      ));
    }
    // Sort by last message time or created_at desc
    result.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return result;
  }

  /// Paginated messages for a channel (newest first).
  Future<List<ChatMessage>> getChannelMessages(
    String channelId, {
    int limit = 30,
    String? before,
  }) async {
    var query = _supabase
        .from('chat_messages')
        .select('id, channel_id, sender_id, content, created_at, edited_at, deleted_at, sender:sender_id (id, name, photo_url)')
        .eq('channel_id', channelId)
        .isFilter('deleted_at', null)
        .order('created_at', ascending: false)
        .limit(limit);

    final rows = await query;
    final result = <ChatMessage>[];
    for (final row in rows) {
      result.add(ChatMessage.fromJson(
        row,
        sender: row['sender'] as Map<String, dynamic>?,
      ));
    }
    // Return oldest-first for chat display by reversing
    return result.reversed.toList();
  }

  /// Send a new message to a channel.
  Future<ChatMessage?> sendMessage(String channelId, String content) async {
    final userId = _currentUserId;
    if (userId.isEmpty) return null;

    final insertResp = await _supabase
        .from('chat_messages')
        .insert({
          'channel_id': channelId,
          'sender_id': userId,
          'content': content.trim(),
        })
        .select('id, channel_id, sender_id, content, created_at, edited_at, deleted_at, sender:sender_id (id, name, photo_url)')
        .single();

    return ChatMessage.fromJson(
      insertResp,
      sender: insertResp['sender'] as Map<String, dynamic>?,
    );
  }

  /// Subscribe to realtime message inserts for a given channel.
  /// Uses a simple stream that emits new rows from Supabase realtime.
  Stream<ChatMessage> subscribeToMessages(String channelId) {
    final streamController = StreamController<ChatMessage>.broadcast();
    // Supabase realtime stream for inserts — practical for demo
    final stream = _supabase
        .from('chat_messages')
        .stream(primaryKey: ['id'])
        .eq('channel_id', channelId)
        .map((rows) {
          if (rows.isEmpty) return <ChatMessage>[];
          final list = <ChatMessage>[];
          for (final row in rows) {
            final rm = Map<String, dynamic>.from(row);
            if (rm['deleted_at'] != null) continue;
            list.add(ChatMessage.fromJson(rm));
          }
          return list;
        });

    // For this implementation we expose the latest emitted batch
    // as a continuous broadcast; clients listen to the latest message.
    stream.listen((messages) {
      if (messages.isNotEmpty) {
        streamController.add(messages.last);
      }
    });

    return streamController.stream;
  }

  /// Mark a channel as read for the current user.
  Future<void> markAsRead(String channelId) async {
    final userId = _currentUserId;
    if (userId.isEmpty) return;
    await _supabase.rpc('mark_channel_read', params: {
      'p_channel_id': channelId,
      'p_user_id': userId,
    });
  }

  /// Create a new channel and add current user as member.
  Future<ChatChannel?> createChannel(
    String name,
    String description,
    String type,
  ) async {
    final userId = _currentUserId;
    if (userId.isEmpty) return null;

    final insertResp = await _supabase
        .from('chat_channels')
        .insert({
          'name': name,
          'description': description,
          'type': type,
        })
        .select()
        .single();

    final channelId = insertResp['id'] as String;

    await _supabase.from('chat_channel_members').insert({
      'channel_id': channelId,
      'student_id': userId,
    });

    return ChatChannel.fromJson(insertResp, memberCount: 1, unreadCount: 0);
  }

  /// Add current user to a channel.
  Future<void> joinChannel(String channelId) async {
    final userId = _currentUserId;
    if (userId.isEmpty) return;
    await _supabase.from('chat_channel_members').upsert({
      'channel_id': channelId,
      'student_id': userId,
    }, onConflict: 'channel_id,student_id');
  }

  /// Search students by name for starting a DM.
  ///
  /// Identity fields live in `profiles` (the clean schema keeps `students`
  /// minimal), so we search there and map to the shape the UI expects.
  Future<List<Map<String, dynamic>>> searchUsers(String query) async {
    // SEC-016: never interpolate a raw search term into a PostgREST filter.
    final trimmed = safeSearchTerm(query);
    if (trimmed.isEmpty) return [];
    final resp = await _supabase
        .from('profiles')
        .select('id, full_name, name, roll_number, photo_url')
        .eq('role', 'student')
        .or('full_name.ilike.%$trimmed%,name.ilike.%$trimmed%')
        .limit(20);
    return (resp as List).map((row) {
      final r = row as Map<String, dynamic>;
      return {
        'id': r['id'],
        'name': (r['full_name'] ?? r['name'] ?? 'Unknown').toString(),
        'roll_number': (r['roll_number'] ?? '').toString(),
        'photo_url': r['photo_url'],
      };
    }).toList();
  }
}
