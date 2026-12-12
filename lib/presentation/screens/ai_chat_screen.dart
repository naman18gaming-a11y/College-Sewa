import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../app/theme.dart';
import '../../core/constants/app_logo.dart';
import '../../core/constants/app_strings.dart';
import '../../core/utils/extensions.dart';
import '../../core/utils/haptic.dart';
import '../../data/services/network_service.dart';
import '../controllers/ai_chat_controller.dart';
import '../widgets/empty_state.dart';

// =============================================================================
// AI Chat Screen — Full chat experience powered by [AiChatController].
//
// Features:
//   • Header with AI avatar, name, and online status
//   • Welcome state with 4 suggestion cards
//   • Message list with right-aligned user / left-aligned AI bubbles
//   • Animated 3-dot typing indicator
//   • Quick reply chips above the input area
//   • Safe action-link and follow-up chips under AI replies
//   • Error / offline / rate-limit banner with retry
//   • Input row: attachment (coming soon), text field, voice (coming soon), send
//   • Pull-to-refresh resets the conversation
//   • Haptic feedback on every interaction
// =============================================================================

/// Default landing screen for chatting with Sewa AI.
class AiChatScreen extends StatelessWidget {
  const AiChatScreen({super.key});

  @override
  Widget build(BuildContext context) {
    // Lazily register the controller so it persists across navigation.
    final controller = Get.put(AiChatController(), permanent: true);
    return _AiChatBody(controller: controller);
  }
}

// -----------------------------------------------------------------------------
// Body — Stateful so we can own local animations (typing indicator, scroll)
// -----------------------------------------------------------------------------

class _AiChatBody extends StatefulWidget {
  const _AiChatBody({required this.controller});
  final AiChatController controller;

  @override
  State<_AiChatBody> createState() => _AiChatBodyState();
}

class _AiChatBodyState extends State<_AiChatBody>
    with TickerProviderStateMixin {
  final ScrollController _scrollController = ScrollController();
  final TextEditingController _textController = TextEditingController();
  final FocusNode _focusNode = FocusNode();

  late final AnimationController _messageAnimController;
  late final Animation<double> _messageFade;
  late final Animation<Offset> _messageSlide;

  late final AnimationController _typingBounceController;

  int _prevMessageCount = 0;

  @override
  void initState() {
    super.initState();

    // Per-message entrance animation (re-used across messages).
    _messageAnimController = AnimationController(
      duration: const Duration(milliseconds: 320),
      vsync: this,
    );
    _messageFade = CurvedAnimation(
      parent: _messageAnimController,
      curve: Curves.easeOut,
    );
    _messageSlide = Tween<Offset>(
      begin: const Offset(0, 0.08),
      end: Offset.zero,
    ).animate(
      CurvedAnimation(
        parent: _messageAnimController,
        curve: Curves.easeOutCubic,
      ),
    );

    // Typing-indicator bounce (3 dots).
    _typingBounceController = AnimationController(
      duration: const Duration(milliseconds: 1100),
      vsync: this,
    )..repeat();

    // Scroll to bottom whenever messages grow.
    ever<List<ChatMessage>>(widget.controller.messages, (_) => _onMessagesChanged());

    // Reset typing animation on each typing-state flip.
    ever<bool>(widget.controller.isTyping, (typing) {
      if (typing) _messageAnimController.forward(from: 0.0);
    });

    _textController.addListener(() => setState(() {}));
  }

  void _onMessagesChanged() {
    final count = widget.controller.messageCount;
    if (count > _prevMessageCount) {
      _messageAnimController.forward(from: 0.0);
      WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToBottom());
    }
    _prevMessageCount = count;
  }

  void _scrollToBottom() {
    if (!_scrollController.hasClients) return;
    _scrollController.animateTo(
      _scrollController.position.maxScrollExtent,
      duration: const Duration(milliseconds: 320),
      curve: Curves.easeOutCubic,
    );
  }

  @override
  void dispose() {
    _scrollController.dispose();
    _textController.dispose();
    _focusNode.dispose();
    _messageAnimController.dispose();
    _typingBounceController.dispose();
    super.dispose();
  }

  // ---------------------------------------------------------------------------
  // Build
  // ---------------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final isDark = context.isDark;

    return Scaffold(
      backgroundColor:
          isDark ? AppColors.surfaceDark : AppColors.surface,
      appBar: _ChatHeader(
        controller: widget.controller,
        onClear: () {
          HapticUtil.medium();
          widget.controller.clearConversation();
        },
      ),
      body: Column(
        children: [
          Expanded(
            child: Obx(() {
              if (widget.controller.messages.isEmpty) {
                return _WelcomeState(
                  controller: widget.controller,
                  onSend: (text) => widget.controller.sendMessage(text),
                );
              }
              return _MessageList(
                controller: widget.controller,
                scrollController: _scrollController,
                fadeAnim: _messageFade,
                slideAnim: _messageSlide,
                animController: _messageAnimController,
                typingBounce: _typingBounceController,
                onSend: (text) => widget.controller.sendMessage(text),
              );
            }),
          ),
          _ErrorBanner(controller: widget.controller),
          _QuickReplyBar(
            controller: widget.controller,
          ),
          _InputArea(
            controller: widget.controller,
            textController: _textController,
            focusNode: _focusNode,
            onSend: () {
              HapticUtil.medium();
              final text = _textController.text.trim();
              if (text.isEmpty) return;
              widget.controller.sendMessage(text);
              _textController.clear();
              _focusNode.unfocus();
            },
          ),
        ],
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// Header
// -----------------------------------------------------------------------------

class _ChatHeader extends StatelessWidget implements PreferredSizeWidget {
  const _ChatHeader({required this.controller, required this.onClear});
  final AiChatController controller;
  final VoidCallback onClear;

  @override
  Size get preferredSize => const Size.fromHeight(kToolbarHeight + 8);

  @override
  Widget build(BuildContext context) {
    final isDark = context.isDark;

    return AppBar(
      backgroundColor:
          isDark ? AppColors.surfaceDark : AppColors.surface,
      elevation: 0,
      scrolledUnderElevation: 0,
      leading: IconButton(
        icon: Icon(
          Icons.arrow_back_rounded,
          color: isDark ? AppColors.textPrimaryDark : AppColors.textPrimary,
        ),
        tooltip: AppStrings.back,
        onPressed: () {
          HapticUtil.light();
          Get.back();
        },
      ),
      titleSpacing: 0,
      title: Row(
        children: [
          // AI avatar with gradient
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: AppGradients.ai,
              boxShadow: [
                BoxShadow(
                  color: AppColors.primary.withValues(alpha: 0.35),
                  blurRadius: 10,
                  spreadRadius: 1,
                ),
              ],
            ),
            child: Center(
              child: AppLogo(size: 26),
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'Sewa AI',
                  style: GoogleFonts.inter(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: isDark
                        ? AppColors.textPrimaryDark
                        : AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                // Status reflects real state. It used to be a hardcoded
                // "Online · replies in seconds" even while the backend was
                // unreachable and the composer was refusing to send.
                Obx(() {
                  final typing = controller.isTyping.value;
                  final online = NetworkService.instance.isOnline.value;
                  final label = typing
                      ? AppStrings.aiTyping
                      : (online ? AppStrings.aiOnline : AppStrings.aiOfflineTitle);
                  final dotColor =
                      online ? AppColors.success : AppColors.accentErrorDark;
                  return Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 7,
                        height: 7,
                        decoration: BoxDecoration(
                          color: dotColor,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 4),
                      Text(
                        label,
                        style: GoogleFonts.inter(
                          fontSize: 11,
                          fontWeight: FontWeight.w500,
                          color: isDark
                              ? AppColors.textSecondaryDark
                              : AppColors.textSecondary,
                        ),
                      ),
                    ],
                  );
                }),
              ],
            ),
          ),
        ],
      ),
      actions: [
        IconButton(
          icon: Icon(
            Icons.refresh_rounded,
            color: isDark ? AppColors.textPrimaryDark : AppColors.textPrimary,
          ),
          tooltip: 'Clear conversation',
          onPressed: onClear,
        ),
        const SizedBox(width: AppSpacing.xs),
      ],
    );
  }
}

// -----------------------------------------------------------------------------
// Welcome state
// -----------------------------------------------------------------------------

class _WelcomeState extends StatelessWidget {
  const _WelcomeState({required this.controller, required this.onSend});
  final AiChatController controller;
  final ValueChanged<String> onSend;

  @override
  Widget build(BuildContext context) {
    final isDark = context.isDark;

    return SingleChildScrollView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.xl,
        AppSpacing.lg,
        AppSpacing.xl,
        AppSpacing.xl,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: AppSpacing.lg),

          // Big greeting card
          Container(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.lg,
              vertical: AppSpacing.xxl,
            ),
            decoration: BoxDecoration(
              gradient: AppGradients.hero,
              borderRadius: BorderRadius.circular(AppRadii.xl),
              boxShadow: [
                BoxShadow(
                  color: AppColors.primary.withValues(alpha: 0.3),
                  blurRadius: 20,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            child: Column(
              children: [
                Container(
                  width: 72,
                  height: 72,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: Colors.white.withValues(alpha: 0.2),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.35),
                      width: 2,
                    ),
                  ),
                  child: Center(
                    child: AppLogo(size: 34),
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),
                Text(
                  'Hi! I\'m College Sewa AI',
                  style: GoogleFonts.inter(
                    fontSize: 24,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                    height: 1.2,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  'Ask anything about your college life — I answer from YOUR real data: attendance, assignments, notes, timetable, updates and more.',
                  style: GoogleFonts.inter(
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                    color: Colors.white.withValues(alpha: 0.9),
                    height: 1.4,
                  ),
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),

          const SizedBox(height: AppSpacing.xl),

          Text(
            'Try asking',
            style: GoogleFonts.inter(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.5,
              color: isDark
                  ? AppColors.textSecondaryDark
                  : AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: AppSpacing.md),

          // Suggestion cards in a 2-column grid (smart chips refresh from
          // the student's real data — Obx so they appear when ready).
          Obx(() {
            final suggestions = controller.welcomeSuggestions;
            return GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              gridDelegate:
                  const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                mainAxisSpacing: AppSpacing.md,
                crossAxisSpacing: AppSpacing.md,
                childAspectRatio: 1.4,
              ),
              itemCount: suggestions.length,
              itemBuilder: (context, index) {
                final suggestion = suggestions[index];
                return _SuggestionCard(
                  suggestion: suggestion,
                  isDark: isDark,
                  onTap: () {
                    HapticUtil.light();
                    controller.sendWelcomeSuggestion(suggestion);
                  },
                );
              },
            );
          }),

          const SizedBox(height: AppSpacing.xl),

          // Tip card
          Container(
            padding: const EdgeInsets.all(AppSpacing.md),
            decoration: BoxDecoration(
              color: isDark
                  ? AppColors.surfaceAltDark
                  : AppColors.primary.withValues(alpha: 0.06),
              borderRadius: BorderRadius.circular(AppRadii.md),
              border: Border.all(
                color: isDark
                    ? AppColors.dividerDark
                    : AppColors.primary.withValues(alpha: 0.15),
                width: 1,
              ),
            ),
            child: Row(
              children: [
                Icon(
                  Icons.tips_and_updates_outlined,
                  size: 18,
                  color: isDark
                      ? AppColors.primaryLight
                      : AppColors.primary,
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Text(
                    'Tip: ask about timetable, fees, hostel, or notes.',
                    style: GoogleFonts.inter(
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                      color: isDark
                          ? AppColors.textSecondaryDark
                          : AppColors.textSecondary,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SuggestionCard extends StatefulWidget {
  const _SuggestionCard({
    required this.suggestion,
    required this.isDark,
    required this.onTap,
  });

  final WelcomeSuggestion suggestion;
  final bool isDark;
  final VoidCallback onTap;

  @override
  State<_SuggestionCard> createState() => _SuggestionCardState();
}

class _SuggestionCardState extends State<_SuggestionCard> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final suggestion = widget.suggestion;
    final isDark = widget.isDark;

    return Semantics(
      label:
          'Suggestion: ${suggestion.title}. ${suggestion.subtitle}.',
      button: true,
      child: GestureDetector(
        onTapDown: (_) => setState(() => _pressed = true),
        onTapUp: (_) {
          setState(() => _pressed = false);
          widget.onTap();
        },
        onTapCancel: () => setState(() => _pressed = false),
        child: AnimatedScale(
          scale: _pressed ? 0.97 : 1.0,
          duration: const Duration(milliseconds: 140),
          curve: Curves.easeOut,
          child: Container(
            padding: const EdgeInsets.all(AppSpacing.md),
            decoration: BoxDecoration(
              color: isDark ? AppColors.cardDark : AppColors.card,
              borderRadius: BorderRadius.circular(AppRadii.lg),
              border: Border.all(
                color: isDark
                    ? AppColors.dividerDark
                    : AppColors.divider,
                width: 1,
              ),
              boxShadow: isDark
                  ? null
                  : [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.04),
                        blurRadius: 6,
                        offset: const Offset(0, 2),
                      ),
                    ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: suggestion.color.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(AppRadii.sm),
                  ),
                  child: Center(
                    child: Icon(
                      suggestion.icon,
                      size: 20,
                      color: suggestion.color,
                    ),
                  ),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      suggestion.title,
                      style: GoogleFonts.inter(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: isDark
                            ? AppColors.textPrimaryDark
                            : AppColors.textPrimary,
                        height: 1.2,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      suggestion.subtitle,
                      style: GoogleFonts.inter(
                        fontSize: 11,
                        fontWeight: FontWeight.w500,
                        color: isDark
                            ? AppColors.textSecondaryDark
                            : AppColors.textSecondary,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// Message list
// -----------------------------------------------------------------------------

class _MessageList extends StatelessWidget {
  const _MessageList({
    required this.controller,
    required this.scrollController,
    required this.fadeAnim,
    required this.slideAnim,
    required this.animController,
    required this.typingBounce,
    required this.onSend,
  });

  final AiChatController controller;
  final ScrollController scrollController;
  final Animation<double> fadeAnim;
  final Animation<Offset> slideAnim;
  final AnimationController animController;
  final AnimationController typingBounce;
  final ValueChanged<String> onSend;

  @override
  Widget build(BuildContext context) {
    final isDark = context.isDark;

    return RefreshIndicator(
      onRefresh: () async {
        HapticUtil.medium();
        controller.clearConversation();
      },
      color: AppColors.primary,
      backgroundColor:
          isDark ? AppColors.surfaceAltDark : Colors.white,
      child: Obx(() {
        final messages = controller.messages;
        final typing = controller.isTyping.value;

        return ListView.builder(
          controller: scrollController,
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.lg,
            vertical: AppSpacing.md,
          ),
          itemCount: messages.length + (typing ? 1 : 0),
          itemBuilder: (context, index) {
            // Typing indicator at the end of the list.
            if (index == messages.length && typing) {
              return Padding(
                padding: const EdgeInsets.only(
                  top: AppSpacing.sm,
                  bottom: AppSpacing.sm,
                ),
                child: _TypingBubble(bounce: typingBounce, isDark: isDark),
              );
            }

            final message = messages[index];
            final isUser = message.author == ChatAuthor.user;
            final isLast = index == messages.length - 1;

            Widget bubble = _MessageBubble(
              message: message,
              isUser: isUser,
              isDark: isDark,
              onSend: onSend,
            );

            // Animate the most recently added message.
            if (isLast && !typing) {
              bubble = FadeTransition(
                opacity: fadeAnim,
                child: SlideTransition(position: slideAnim, child: bubble),
              );
            }

            return Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.md),
              child: bubble,
            );
          },
        );
      }),
    );
  }
}

// -----------------------------------------------------------------------------
// Message bubble
// -----------------------------------------------------------------------------

class _MessageBubble extends StatelessWidget {
  const _MessageBubble({
    required this.message,
    required this.isUser,
    required this.isDark,
    required this.onSend,
  });

  final ChatMessage message;
  final bool isUser;
  final bool isDark;
  final ValueChanged<String> onSend;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment:
          isUser ? MainAxisAlignment.end : MainAxisAlignment.start,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        if (!isUser) _AiAvatar(isDark: isDark),
        if (!isUser) const SizedBox(width: AppSpacing.sm),
        Flexible(
          child: Column(
            crossAxisAlignment:
                isUser ? CrossAxisAlignment.end : CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                constraints: BoxConstraints(
                  maxWidth: MediaQuery.of(context).size.width * 0.78,
                ),
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.lg,
                  vertical: AppSpacing.md,
                ),
                decoration: BoxDecoration(
                  gradient: isUser
                      ? const LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [Color(0xFF2563EB), Color(0xFF4F46E5)],
                        )
                      : null,
                  color: isUser
                      ? null
                      : (isDark
                          ? AppColors.cardDark
                          : AppColors.card),
                  borderRadius: BorderRadius.only(
                    topLeft: const Radius.circular(AppRadii.lg),
                    topRight: const Radius.circular(AppRadii.lg),
                    bottomLeft:
                        Radius.circular(isUser ? AppRadii.lg : 4),
                    bottomRight:
                        Radius.circular(isUser ? 4 : AppRadii.lg),
                  ),
                  border: isUser
                      ? null
                      : Border.all(
                          color: isDark
                              ? AppColors.dividerDark
                              : AppColors.divider,
                          width: 1,
                        ),
                  boxShadow: isUser
                      ? [
                          BoxShadow(
                            color: AppColors.primary.withValues(alpha: 0.32),
                            blurRadius: 12,
                            offset: const Offset(0, 4),
                          ),
                        ]
                      : (isDark
                          ? null
                          : [
                              BoxShadow(
                                color:
                                    Colors.black.withValues(alpha: 0.05),
                                blurRadius: 10,
                                offset: const Offset(0, 3),
                              ),
                              BoxShadow(
                                color:
                                    Colors.black.withValues(alpha: 0.03),
                                blurRadius: 3,
                                offset: const Offset(0, 1),
                              ),
                            ]),
                ),
                child: Text(
                  message.text,
                  style: GoogleFonts.inter(
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                    height: 1.45,
                    color: isUser
                        ? Colors.white
                        : (isDark
                            ? AppColors.textPrimaryDark
                            : AppColors.textPrimary),
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.xxs),
              Padding(
                padding: EdgeInsets.only(
                  left: isUser ? 0 : AppSpacing.xs,
                  right: isUser ? AppSpacing.xs : 0,
                ),
child: Text(
                  _formatTime(message.timestamp),
                  style: GoogleFonts.inter(
                    fontSize: 10,
                    fontWeight: FontWeight.w500,
                    color: isDark
                        ? AppColors.textSecondaryDark.withValues(alpha: 0.7)
                        : AppColors.textSecondary.withValues(alpha: 0.7),
                  ),
                ),
              ),
              if (!isUser && message.actions.isNotEmpty) ...[
                const SizedBox(height: AppSpacing.xxs),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.only(left: AppSpacing.xs),
                  child: Row(
                    children: message.actions.map((link) => _AiActionChip(label: link.label, route: link.route, isDark: isDark)).toList(),
                  ),
                ),
              ],
              if (!isUser && message.followUps.isNotEmpty) ...[
                const SizedBox(height: AppSpacing.xxs),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.only(left: AppSpacing.xs),
                  child: Row(
                    children: message.followUps.map((suggestion) => _FollowUpChip(
                      label: suggestion,
                      isDark: isDark,
                      onTap: () {
                        HapticUtil.light();
                        onSend(suggestion);
                      },
                    )).toList(),
                  ),
                ),
              ],
            ],
          ),
        ),
        if (isUser) const SizedBox(width: AppSpacing.sm),
        if (isUser) _UserAvatar(isDark: isDark),
      ],
    );
  }

  String _formatTime(DateTime dt) {
    final minute = dt.minute.toString().padLeft(2, '0');
    final isPm = dt.hour >= 12;
    final h12 = dt.hour == 0
        ? 12
        : (dt.hour > 12 ? dt.hour - 12 : dt.hour);
    return '$h12:$minute ${isPm ? 'PM' : 'AM'}';
  }
}

// -----------------------------------------------------------------------------
// AI avatar (small)
// -----------------------------------------------------------------------------

class _AiAvatar extends StatelessWidget {
  const _AiAvatar({required this.isDark});
  final bool isDark;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 30,
      height: 30,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: AppGradients.ai,
        boxShadow: [
          BoxShadow(
            color: AppColors.primary.withValues(alpha: 0.3),
            blurRadius: 6,
          ),
        ],
      ),
      child: Center(
        child: AppLogo(size: 20),
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// User avatar
// -----------------------------------------------------------------------------

class _UserAvatar extends StatelessWidget {
  const _UserAvatar({required this.isDark});
  final bool isDark;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 30,
      height: 30,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: AppColors.accentPrimary,
        boxShadow: [
          BoxShadow(
            color: AppColors.accentPrimary.withValues(alpha: 0.3),
            blurRadius: 6,
          ),
        ],
      ),
      child: const Center(
        child: Icon(
          Icons.person_rounded,
          color: Colors.white,
          size: 16,
        ),
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// Typing bubble (3 bouncing dots)
// -----------------------------------------------------------------------------

class _TypingBubble extends StatelessWidget {
  const _TypingBubble({required this.bounce, required this.isDark});
  final AnimationController bounce;
  final bool isDark;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        _AiAvatar(isDark: isDark),
        const SizedBox(width: AppSpacing.sm),
        Container(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.lg,
            vertical: AppSpacing.md,
          ),
          decoration: BoxDecoration(
            color: isDark ? AppColors.cardDark : AppColors.card,
            borderRadius: const BorderRadius.only(
              topLeft: Radius.circular(AppRadii.lg),
              topRight: Radius.circular(AppRadii.lg),
              bottomRight: Radius.circular(AppRadii.lg),
              bottomLeft: Radius.circular(4),
            ),
            border: Border.all(
              color: isDark
                  ? AppColors.dividerDark
                  : AppColors.divider,
              width: 1,
            ),
            boxShadow: isDark
                ? null
                : [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.04),
                      blurRadius: 8,
                      offset: const Offset(0, 2),
                    ),
                  ],
          ),
          child: _BouncingDots(controller: bounce),
        ),
      ],
    );
  }
}

// -----------------------------------------------------------------------------
// AI action chip (allow-listed deep link)
// -----------------------------------------------------------------------------

class _AiActionChip extends StatelessWidget {
  const _AiActionChip({
    required this.label,
    required this.route,
    required this.isDark,
  });

  final String label;
  final String route;
  final bool isDark;

  @override
  Widget build(BuildContext context) {
    final chipColor = AppColors.primary.withValues(alpha: 0.12);
    const textColor = AppColors.primary;
    return GestureDetector(
      onTap: () => Get.toNamed(route),
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: AppSpacing.xxs),
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm, vertical: AppSpacing.xxs),
        decoration: BoxDecoration(
          color: chipColor,
          borderRadius: BorderRadius.circular(AppRadii.full),
          border: Border.all(color: textColor.withValues(alpha: 0.4), width: 1),
        ),
        child: Text(
          label,
          style: GoogleFonts.inter(
            fontSize: 9,
            fontWeight: FontWeight.w600,
            color: textColor,
          ),
        ),
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// AI follow-up suggestion chip (sends the suggestion as the next message)
// -----------------------------------------------------------------------------

class _FollowUpChip extends StatelessWidget {
  const _FollowUpChip({
    required this.label,
    required this.isDark,
    required this.onTap,
  });

  final String label;
  final bool isDark;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: AppSpacing.xxs),
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm, vertical: AppSpacing.xxs),
        decoration: BoxDecoration(
          color: (isDark ? AppColors.surfaceAltDark : Colors.white)
              .withValues(alpha: 0.9),
          borderRadius: BorderRadius.circular(AppRadii.full),
          border: Border.all(
            color: (isDark ? AppColors.dividerDark : AppColors.divider),
            width: 1,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.north_east_rounded,
              size: 11,
              color: isDark ? AppColors.textSecondaryDark : AppColors.textSecondary,
            ),
            const SizedBox(width: 4),
            Text(
              label,
              style: GoogleFonts.inter(
                fontSize: 10,
                fontWeight: FontWeight.w600,
                color: isDark ? AppColors.textPrimaryDark : AppColors.textPrimary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _BouncingDots extends StatelessWidget {
  const _BouncingDots({required this.controller});
  final AnimationController controller;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: controller,
      builder: (context, _) {
        return Row(
          mainAxisSize: MainAxisSize.min,
          children: List.generate(3, (i) {
            // Stagger each dot by 0.15 of the loop.
            final t = (controller.value - i * 0.15) % 1.0;
            final clamped = t < 0 ? t + 1 : t;
            final dy = clamped < 0.5
                ? -8 * (clamped * 2)
                : -8 * (1 - (clamped - 0.5) * 2);
            return Padding(
              padding: const EdgeInsets.symmetric(horizontal: 2),
              child: Transform.translate(
                offset: Offset(0, dy),
                child: Container(
                  width: 7,
                  height: 7,
                  decoration: BoxDecoration(
                    color: AppColors.primary.withValues(alpha: 0.65),
                    shape: BoxShape.circle,
                  ),
                ),
              ),
            );
          }),
        );
      },
    );
  }
}

// -----------------------------------------------------------------------------
// Error / offline / rate-limit banner with retry
// -----------------------------------------------------------------------------

class _ErrorBanner extends StatelessWidget {
  const _ErrorBanner({required this.controller});
  final AiChatController controller;

  @override
  Widget build(BuildContext context) {
    final isDark = context.isDark;

    return Obx(() {
      final message = controller.errorMessage.value;
      if (message == null || message.isEmpty) {
        return const SizedBox.shrink();
      }

      final bannerColor = isDark
          ? const Color(0xFF3B2A12)
          : const Color(0xFFFFF7E6);
      final accent = isDark
          ? const Color(0xFFFFB74D)
          : const Color(0xFFB45309);

      return Container(
        width: double.infinity,
        margin: const EdgeInsets.fromLTRB(
          AppSpacing.lg,
          AppSpacing.xs,
          AppSpacing.lg,
          AppSpacing.xs,
        ),
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: AppSpacing.sm,
        ),
        decoration: BoxDecoration(
          color: bannerColor,
          borderRadius: BorderRadius.circular(AppRadii.md),
          border: Border.all(color: accent.withValues(alpha: 0.35), width: 1),
        ),
        child: Row(
          children: [
            Icon(Icons.cloud_off_rounded, size: 18, color: accent),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Text(
                message,
                style: GoogleFonts.inter(
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                  height: 1.3,
                  color: isDark
                      ? AppColors.textPrimaryDark
                      : AppColors.textPrimary,
                ),
              ),
            ),
            if (controller.canRetry.value) ...[
              TextButton(
                onPressed: () {
                  HapticUtil.medium();
                  controller.retryLast();
                },
                style: TextButton.styleFrom(
                  foregroundColor: accent,
                  minimumSize: const Size(0, 36),
                  padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
                ),
                child: Text(
                  AppStrings.aiRetry,
                  style: GoogleFonts.inter(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
            IconButton(
              icon: const Icon(Icons.close_rounded, size: 16),
              color: isDark ? AppColors.textSecondaryDark : AppColors.textSecondary,
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
              tooltip: 'Dismiss error',
              onPressed: controller.dismissError,
            ),
          ],
        ),
      );
    });
  }
}

// -----------------------------------------------------------------------------
// Quick reply bar
// -----------------------------------------------------------------------------

class _QuickReplyBar extends StatelessWidget {
  const _QuickReplyBar({required this.controller});
  final AiChatController controller;

  @override
  Widget build(BuildContext context) {
    final isDark = context.isDark;

    return Obx(() {
      // Only show quick replies after the first exchange (after conversation starts).
      if (!controller.hasConversation) {
        return const SizedBox.shrink();
      }

      return Container(
        height: 44,
        margin: const EdgeInsets.only(bottom: AppSpacing.xs),
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
          itemCount: controller.quickReplies.length,
          separatorBuilder: (_, __) => const SizedBox(width: AppSpacing.sm),
          itemBuilder: (context, index) {
            final label = controller.quickReplies[index];
            return Semantics(
              label: 'Quick reply: $label',
              button: true,
              child: GestureDetector(
                onTap: () {
                  HapticUtil.light();
                  controller.sendQuickReply(label);
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.md,
                    vertical: AppSpacing.sm,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.primary.withValues(alpha: 0.08),
                    borderRadius:
                        BorderRadius.circular(AppRadii.full),
                    border: Border.all(
                      color: AppColors.primary.withValues(alpha: 0.25),
                      width: 1,
                    ),
                  ),
                  child: Center(
                    child: Text(
                      label,
                      style: GoogleFonts.inter(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: isDark
                            ? AppColors.primaryLight
                            : AppColors.primary,
                      ),
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      );
    });
  }
}

// -----------------------------------------------------------------------------
// Input area
// -----------------------------------------------------------------------------

class _InputArea extends StatelessWidget {
  const _InputArea({
    required this.controller,
    required this.textController,
    required this.focusNode,
    required this.onSend,
  });

  final AiChatController controller;
  final TextEditingController textController;
  final FocusNode focusNode;
  final VoidCallback onSend;

  @override
  Widget build(BuildContext context) {
    final isDark = context.isDark;
    final bottomPadding = MediaQuery.of(context).viewPadding.bottom;

    return Container(
      padding: EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.sm,
        AppSpacing.md,
        AppSpacing.sm + bottomPadding,
      ),
      decoration: BoxDecoration(
        color: isDark ? AppColors.surfaceDark : AppColors.surface,
        border: Border(
          top: BorderSide(
            color: isDark ? AppColors.dividerDark : AppColors.divider,
            width: 1,
          ),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          // Attachment button (mock)
          _IconButton(
            icon: Icons.attach_file_rounded,
            tooltip: 'Attach file',
            isDark: isDark,
            onTap: () => _showAttachmentSheet(context),
          ),
          const SizedBox(width: AppSpacing.xs),

          // Text field
          Expanded(
            child: Container(
              constraints: const BoxConstraints(maxHeight: 120),
              decoration: BoxDecoration(
                color: isDark
                    ? AppColors.surfaceAltDark
                    : AppColors.surfaceAlt,
                borderRadius: BorderRadius.circular(AppRadii.xl),
                border: Border.all(
                  color: focusNode.hasFocus
                      ? AppColors.primary.withValues(alpha: 0.5)
                      : (isDark
                          ? AppColors.dividerDark
                          : AppColors.divider),
                  width: 1,
                ),
              ),
              child: TextField(
                controller: textController,
                focusNode: focusNode,
                maxLines: null,
                textCapitalization: TextCapitalization.sentences,
                textInputAction: TextInputAction.send,
                onSubmitted: (_) => onSend(),
                style: GoogleFonts.inter(
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                  color: isDark
                      ? AppColors.textPrimaryDark
                      : AppColors.textPrimary,
                ),
                decoration: InputDecoration(
                  hintText: AppStrings.aiHint,
                  hintStyle: GoogleFonts.inter(
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                    color: isDark
                        ? AppColors.textSecondaryDark
                        : AppColors.textSecondary,
                  ),
                  border: InputBorder.none,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.lg,
                    vertical: AppSpacing.md,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: AppSpacing.xs),

          // Voice button (mock)
          _IconButton(
            icon: Icons.mic_rounded,
            tooltip: 'Voice input',
            isDark: isDark,
            onTap: () => _showVoiceSheet(context),
          ),
          const SizedBox(width: AppSpacing.xs),

          // Send button
          Obx(() {
            final hasText = textController.text.trim().isNotEmpty;
            final typing = controller.isTyping.value;
            return Semantics(
              label: 'Send message',
              button: true,
              enabled: hasText && !typing,
              child: GestureDetector(
                onTap: (hasText && !typing) ? onSend : null,
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  curve: Curves.easeOut,
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    gradient: (hasText && !typing)
                        ? AppGradients.hero
                        : null,
                    color: (hasText && !typing)
                        ? null
                        : (isDark
                            ? AppColors.surfaceAltDark
                            : AppColors.surfaceAlt),
                    shape: BoxShape.circle,
                    boxShadow: (hasText && !typing)
                        ? [
                            BoxShadow(
                              color: AppColors.primary
                                  .withValues(alpha: 0.35),
                              blurRadius: 8,
                              spreadRadius: 1,
                            ),
                          ]
                        : null,
                  ),
                  child: Center(
                    child: typing
                        ? SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              valueColor: AlwaysStoppedAnimation<Color>(
                                isDark
                                    ? AppColors.primaryLight
                                    : AppColors.primary,
                              ),
                            ),
                          )
                        : Icon(
                            Icons.arrow_upward_rounded,
                            color: (hasText && !typing)
                                ? Colors.white
                                : (isDark
                                    ? AppColors.textSecondaryDark
                                    : AppColors.textSecondary),
                            size: 22,
                          ),
                  ),
                ),
              ),
            );
          }),
        ],
      ),
    );
  }

  void _showAttachmentSheet(BuildContext context) {
    HapticUtil.light();
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) => const _ComingSoonSheet(
        title: 'Attach a file',
        icon: Icons.attach_file_rounded,
        message:
            'File upload isn\'t available yet. Ask your question as a text '
            'message instead — Sewa AI can still pull up your attendance, '
            'timetable, notes, exams, and more.',
      ),
    );
  }

  void _showVoiceSheet(BuildContext context) {
    HapticUtil.light();
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) => const _ComingSoonSheet(
        title: 'Voice input',
        icon: Icons.mic_rounded,
        message:
            'Voice input isn\'t available yet. Type your question and I\'ll '
            'get right on it.',
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// Reusable circular icon button (for attachment / voice)
// -----------------------------------------------------------------------------

class _IconButton extends StatelessWidget {
  const _IconButton({
    required this.icon,
    required this.tooltip,
    required this.isDark,
    required this.onTap,
  });

  final IconData icon;
  final String tooltip;
  final bool isDark;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: tooltip,
      button: true,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: isDark
                ? AppColors.surfaceAltDark
                : AppColors.surfaceAlt,
            shape: BoxShape.circle,
          ),
          child: Center(
            child: Icon(
              icon,
              size: 20,
              color: isDark
                  ? AppColors.textSecondaryDark
                  : AppColors.textSecondary,
            ),
          ),
        ),
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// Honest "coming soon" notice sheet for attachment / voice
// -----------------------------------------------------------------------------

class _ComingSoonSheet extends StatelessWidget {
  const _ComingSoonSheet({
    required this.title,
    required this.icon,
    required this.message,
  });

  final String title;
  final IconData icon;
  final String message;

  @override
  Widget build(BuildContext context) {
    final isDark = context.isDark;
    return Container(
      margin: const EdgeInsets.all(AppSpacing.md),
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: isDark ? AppColors.cardDark : AppColors.card,
        borderRadius: BorderRadius.circular(AppRadii.xl),
        boxShadow: AppShadows.lg,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                icon,
                color: isDark ? AppColors.primaryLight : AppColors.primary,
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text(
                  title,
                  style: GoogleFonts.inter(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: isDark
                        ? AppColors.textPrimaryDark
                        : AppColors.textPrimary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            message,
            style: GoogleFonts.inter(
              fontSize: 13,
              fontWeight: FontWeight.w500,
              height: 1.4,
              color: isDark
                  ? AppColors.textSecondaryDark
                  : AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              onPressed: () => Navigator.of(context).pop(),
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
              ),
              child: Text(
                'Got it',
                style: GoogleFonts.inter(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// Silence the unused warning on the EmptyState import when not used elsewhere.
// -----------------------------------------------------------------------------
// ignore: unused_element
typedef _UnusedEmptyStateRef = EmptyState;