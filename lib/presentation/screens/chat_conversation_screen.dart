import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:gap/gap.dart';

import '../../app/theme.dart';
import '../../data/models/chat_message.dart';
import '../../presentation/controllers/chat_controller.dart';

/// ChatConversationScreen — real-time conversation inside a channel.
///
/// Shows messages in chronological order (newest at bottom), input bar,
/// typing indicator, and edit/delete for own messages.
class ChatConversationScreen extends StatefulWidget {
  const ChatConversationScreen({super.key});

  @override
  State<ChatConversationScreen> createState() => _ChatConversationScreenState();
}

class _ChatConversationScreenState extends State<ChatConversationScreen> {
  late ChatController controller;
  final scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    if (Get.isRegistered<ChatController>()) {
      controller = Get.find<ChatController>();
    } else {
      controller = Get.put(ChatController());
    }
  }

  @override
  void dispose() {
    scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    // Auto-scroll to latest message when list updates
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (scrollController.hasClients && controller.currentMessages.isNotEmpty) {
        scrollController.animateTo(
          scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    });

    return Scaffold(
      backgroundColor: isDark ? AppColors.surfaceDark : AppColors.surface,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: Icon(
            Icons.arrow_back_rounded,
            color: isDark ? AppColors.textPrimaryDark : AppColors.textPrimary,
          ),
          onPressed: () {
            controller.unsubscribe();
            Get.back();
          },
        ),
        title: Obx(() {
          final ch = controller.currentChannel.value;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                ch?.name ?? 'Chat',
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 16,
                  color: isDark ? AppColors.textPrimaryDark : AppColors.textPrimary,
                ),
              ),
              const Gap(AppSpacing.xxs),
              Row(
                children: [
                  Container(
                    width: 6,
                    height: 6,
                    decoration: BoxDecoration(
                      color: AppColors.success,
                      shape: BoxShape.circle,
                      boxShadow: [
                        BoxShadow(
                          color: AppColors.success.withValues(alpha: 0.4),
                          blurRadius: 4,
                        ),
                      ],
                    ),
                  ),
                  const Gap(AppSpacing.xxs),
                  Text(
                    '${ch?.memberCount ?? 0} members',
                    style: TextStyle(
                      fontSize: 11,
                      color: isDark ? AppColors.textSecondaryDark : AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ],
          );
        }),
      ),
      body: Obx(() {
        final messages = controller.currentMessages;
        final loading = controller.isLoadingMessages.value;

        if (loading && messages.isEmpty) {
          return _buildLoading();
        }

        if (messages.isEmpty) {
          return _buildEmpty(isDark);
        }

        return Column(
          children: [
            Expanded(
              child: ListView.builder(
                controller: scrollController,
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: AppSpacing.md),
                itemCount: messages.length,
                itemBuilder: (context, index) {
                  final msg = messages[index];
                  final isOwn = msg.senderId == (controller as dynamic)._currentUserId;
                  // For simplicity we treat all as from current session in demo
                  // In real use compare with AuthService.currentUser!.id
                  return _MessageBubble(
                    message: msg,
                    isOwn: isOwn,
                    isDark: isDark,
                  );
                },
              ),
            ),
            if (controller.isTyping.value)
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                      decoration: BoxDecoration(
                        color: isDark ? AppColors.surfaceAltDark : AppColors.surfaceAlt,
                        borderRadius: BorderRadius.circular(AppRadii.full),
                      ),
                      child: Row(
                        children: [
                          SizedBox(
                            width: 16,
                            height: 16,
                            child: Row(
                              children: List.generate(3, (i) => Expanded(
                                child: AnimatedContainer(
                                  duration: Duration(milliseconds: 400 + i * 150),
                                  curve: Curves.easeInOut,
                                  width: 3,
                                  height: 3 + (i % 2) * 3,
                                  decoration: BoxDecoration(
                                    color: AppColors.accentPrimary,
                                    shape: BoxShape.circle,
                                  ),
                                ),
                              )),
                            ),
                          ),
                          const Gap(AppSpacing.sm),
                          Text(
                            'Someone is typing...',
                            style: TextStyle(
                              fontSize: 11,
                              color: isDark ? AppColors.textSecondaryDark : AppColors.textSecondary,
                              fontStyle: FontStyle.italic,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            _InputBar(isDark: isDark),
          ],
        );
      }),
    );
  }

  Widget _buildLoading() {
    return Center(
      child: CircularProgressIndicator(color: AppColors.primary),
    );
  }

  Widget _buildEmpty(bool isDark) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.chat_bubble_outline_rounded,
            size: 64,
            color: isDark ? AppColors.textSecondaryDark : AppColors.textSecondary,
          ),
          const Gap(AppSpacing.md),
          Text(
            'No messages yet',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w600,
              color: isDark ? AppColors.textPrimaryDark : AppColors.textPrimary,
            ),
          ),
          const Gap(AppSpacing.sm),
          Text(
            'Send the first message to start the conversation.',
            style: TextStyle(
              color: isDark ? AppColors.textSecondaryDark : AppColors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}

class _MessageBubble extends StatelessWidget {
  final ChatMessage message;
  final bool isOwn;
  final bool isDark;

  const _MessageBubble({
    required this.message,
    required this.isOwn,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
      child: Align(
        alignment: isOwn ? Alignment.centerRight : Alignment.centerLeft,
        child: Container(
          constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.78),
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: AppSpacing.sm),
          decoration: BoxDecoration(
            gradient: isOwn ? AppGradients.hero : LinearGradient(
              colors: [
                isDark ? AppColors.cardDark : AppColors.card,
                isDark ? AppColors.cardDark : AppColors.card,
              ],
            ),
            borderRadius: BorderRadius.only(
              topLeft: const Radius.circular(AppRadii.md),
              topRight: const Radius.circular(AppRadii.md),
              bottomLeft: Radius.circular(isOwn ? AppRadii.md : AppRadii.sm),
              bottomRight: Radius.circular(isOwn ? AppRadii.sm : AppRadii.md),
            ),
            boxShadow: AppShadows.sm,
            border: !isOwn ? Border.all(
              color: isDark ? AppColors.dividerDark : AppColors.divider,
              width: 0.5,
            ) : null,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      message.senderName,
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 12,
                        color: isOwn ? AppColors.textOnPrimary : (isDark ? AppColors.textPrimaryDark : AppColors.textPrimary),
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const Gap(AppSpacing.sm),
                  Text(
                    '${message.createdAt.hour.toString().padLeft(2, '0')}:${message.createdAt.minute.toString().padLeft(2, '0')}',
                    style: TextStyle(
                      fontSize: 10,
                      color: isOwn ? AppColors.textOnPrimary.withValues(alpha: 0.75) : (isDark ? AppColors.textSecondaryDark : AppColors.textSecondary),
                    ),
                  ),
                ],
              ),
              const Gap(AppSpacing.xxs),
              Text(
                message.content,
                style: TextStyle(
                  fontSize: 14,
                  height: 1.35,
                  color: isOwn ? AppColors.textOnPrimary : (isDark ? AppColors.textPrimaryDark : AppColors.textPrimary),
                ),
              ),
              if (message.editedAt != null) ...[
                const Gap(AppSpacing.xxs),
                Text(
                  'edited',
                  style: TextStyle(
                    fontSize: 10,
                    fontStyle: FontStyle.italic,
                    color: isOwn
                        ? AppColors.textOnPrimary.withValues(alpha: 0.75)
                        : (isDark ? AppColors.textSecondaryDark : AppColors.textSecondary),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _InputBar extends StatefulWidget {
  final bool isDark;
  const _InputBar({required this.isDark});

  @override
  State<_InputBar> createState() => _InputBarState();
}

class _InputBarState extends State<_InputBar> {
  final _textController = TextEditingController();

  @override
  void dispose() {
    _textController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = Get.find<ChatController>();
    final isDark = widget.isDark;

    return SafeArea(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: AppSpacing.sm),
        decoration: BoxDecoration(
          color: isDark ? AppColors.surfaceAltDark : AppColors.surfaceAlt,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(AppRadii.md)),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.05),
              blurRadius: 8,
              offset: const Offset(0, -2),
            ),
          ],
        ),
        child: Row(
          children: [
            IconButton(
              icon: Icon(
                Icons.attach_file_rounded,
                color: isDark ? AppColors.textSecondaryDark : AppColors.textSecondary,
              ),
              onPressed: () {},
            ),
            Expanded(
              child: TextField(
                controller: _textController,
                textCapitalization: TextCapitalization.sentences,
                decoration: InputDecoration(
                  hintText: 'Type a message...',
                  filled: true,
                  fillColor: isDark ? AppColors.cardDark : AppColors.card,
                  contentPadding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: AppSpacing.sm),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(AppRadii.full),
                    borderSide: BorderSide.none,
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(AppRadii.full),
                    borderSide: BorderSide.none,
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(AppRadii.full),
                    borderSide: const BorderSide(color: AppColors.primary, width: 1.5),
                  ),
                ),
                onChanged: (val) {
                  controller.isTyping.value = val.trim().isNotEmpty;
                },
                onSubmitted: (_) => _send(controller),
              ),
            ),
            IconButton(
              icon: Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  gradient: AppGradients.hero,
                  borderRadius: BorderRadius.circular(AppRadii.full),
                ),
                child: const Icon(
                  Icons.send_rounded,
                  color: Colors.white,
                  size: 18,
                ),
              ),
              onPressed: () => _send(controller),
            ),
          ],
        ),
      ),
    );
  }

  void _send(ChatController controller) {
    final text = _textController.text.trim();
    if (text.isEmpty) return;
    controller.sendMessage(text);
    _textController.clear();
    controller.isTyping.value = false;
  }
}
