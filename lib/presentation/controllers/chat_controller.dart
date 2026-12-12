import 'dart:async';

import 'package:get/get.dart';

import '../../data/models/chat_channel.dart';
import '../../data/models/chat_message.dart';
import '../../data/services/chat_service.dart';

/// ChatController — manages channel list, current conversation, and realtime
/// subscriptions for the College Sewa community chat.
///
/// Uses GetX reactive state (Obx) for live UI updates.
class ChatController extends GetxController {
  final ChatService _chatService = ChatService.instance;

  // ── Reactive state ──────────────────────────────────────────
  final RxList<ChatChannel> channels = <ChatChannel>[].obs;
  final RxList<ChatMessage> currentMessages = <ChatMessage>[].obs;
  final Rx<ChatChannel?> currentChannel = Rx<ChatChannel?>(null);
  final RxBool isLoadingChannels = false.obs;
  final RxBool isLoadingMessages = false.obs;
  final RxBool isSending = false.obs;
  final RxString error = ''.obs;
  final RxBool isTyping = false.obs; // placeholder for typing indicators

  // Realtime subscription handle
  StreamSubscription<ChatMessage>? _messageSubscription;

  // ── Channel list ───────────────────────────────────────────
  Future<void> loadChannels() async {
    isLoadingChannels.value = true;
    error.value = '';
    try {
      final result = await _chatService.getChannels();
      channels.assignAll(result);
    } catch (e) {
      error.value = 'Failed to load conversations: $e';
    } finally {
      isLoadingChannels.value = false;
    }
  }

  // ── Open a channel ─────────────────────────────────────────
  Future<void> openChannel(ChatChannel channel) async {
    currentChannel.value = channel;
    currentMessages.clear();
    isLoadingMessages.value = true;
    error.value = '';
    try {
      final msgs = await _chatService.getChannelMessages(channel.id);
      currentMessages.assignAll(msgs);
      await _chatService.markAsRead(channel.id);
    } catch (e) {
      error.value = 'Failed to load messages: $e';
    } finally {
      isLoadingMessages.value = false;
    }
  }

  /// Start a channel by ID (used from deep links).
  Future<void> openChannelById(String channelId) async {
    isLoadingMessages.value = true;
    error.value = '';
    try {
      final msgs = await _chatService.getChannelMessages(channelId);
      currentMessages.assignAll(msgs);
      await _chatService.markAsRead(channelId);
    } catch (e) {
      error.value = 'Failed to load messages: $e';
    } finally {
      isLoadingMessages.value = false;
    }
  }

  // ── Send message ───────────────────────────────────────────
  Future<void> sendMessage(String content) async {
    final channel = currentChannel.value;
    if (channel == null || content.trim().isEmpty) return;
    isSending.value = true;
    try {
      final msg = await _chatService.sendMessage(channel.id, content.trim());
      if (msg != null) {
        currentMessages.add(msg);
        // Update last message in channel list
        final idx = channels.indexWhere((c) => c.id == channel.id);
        if (idx >= 0) {
          channels[idx] = channels[idx].copyWith(lastMessage: msg);
          channels.refresh();
        }
      }
    } catch (e) {
      error.value = 'Failed to send message: $e';
    } finally {
      isSending.value = false;
    }
  }

  // ── Realtime ───────────────────────────────────────────────
  void subscribeToChannel(String channelId) {
    _messageSubscription?.cancel();
    _messageSubscription = _chatService.subscribeToMessages(channelId).listen(
      (msg) {
        if (!currentMessages.any((m) => m.id == msg.id)) {
          currentMessages.add(msg);
        }
      },
      onError: (e) {
        // Realtime is best-effort. There is NO polling loop here: the fallback
        // is openChannel()/openChannelById(), which re-fetch the channel's
        // messages every time the conversation is opened.
      },
    );
  }

  void unsubscribe() {
    _messageSubscription?.cancel();
    _messageSubscription = null;
  }

  // ── Channel management ─────────────────────────────────────
  Future<ChatChannel?> createChannel(String name, String description, String type) async {
    try {
      final channel = await _chatService.createChannel(name, description, type);
      if (channel != null) {
        channels.insert(0, channel);
        channels.refresh();
      }
      return channel;
    } catch (e) {
      error.value = 'Failed to create channel: $e';
      return null;
    }
  }

  Future<void> joinChannel(String channelId) async {
    try {
      await _chatService.joinChannel(channelId);
      await loadChannels();
    } catch (e) {
      error.value = 'Failed to join channel: $e';
    }
  }

  Future<List<Map<String, dynamic>>> searchUsers(String query) async {
    return await _chatService.searchUsers(query);
  }

  // ── Edit / Delete ──────────────────────────────────────────
  Future<void> editMessage(String messageId, String newContent) async {
    // Update locally first for optimistic UI
    final idx = currentMessages.indexWhere((m) => m.id == messageId);
    if (idx >= 0) {
      currentMessages[idx] = currentMessages[idx].copyWith(
        content: newContent,
        editedAt: DateTime.now(),
      );
      currentMessages.refresh();
    }
    // TODO: persist via Supabase update
  }

  Future<void> deleteMessage(String messageId) async {
    // Optimistic remove
    currentMessages.removeWhere((m) => m.id == messageId);
    // TODO: persist via Supabase soft-delete
  }

  // ── Cleanup ────────────────────────────────────────────────
  @override
  void onClose() {
    unsubscribe();
    super.onClose();
  }
}
