import 'dart:async';

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../core/constants/app_strings.dart';
import '../../data/services/ai/ai_assistant_service.dart';
import '../../data/services/ai/ai_types.dart';
import '../../data/services/ai_context_builder.dart';
import '../../data/services/network_service.dart';
import '../../data/services/auth_service_supabase.dart';

/// Who authored a chat message.
enum ChatAuthor { user, ai }

/// A single chat message between the student and Sewa AI.
///
/// Carries optional in-app [actions] (allow-listed deep links) rendered as
/// chips under AI replies.
class ChatMessage {
  /// The text body of the message.
  final String text;

  /// Whether the student or the AI sent this message.
  final ChatAuthor author;

  /// Timestamp of when the message was created.
  final DateTime timestamp;

  /// Whether the AI is currently typing this message (used while awaiting an
  /// AI response).
  final bool isTyping;

  /// Safe action links suggested alongside an AI reply.
  final List<AiActionLink> actions;

  /// Suggested follow-up prompts surfaced under an AI reply.
  final List<String> followUps;

  const ChatMessage({
    required this.text,
    required this.author,
    required this.timestamp,
    this.isTyping = false,
    this.actions = const [],
    this.followUps = const [],
  });

  /// Returns a copy of this message with optional overridden fields.
  ChatMessage copyWith({
    String? text,
    ChatAuthor? author,
    DateTime? timestamp,
    bool? isTyping,
    List<AiActionLink>? actions,
    List<String>? followUps,
  }) {
    return ChatMessage(
      text: text ?? this.text,
      author: author ?? this.author,
      timestamp: timestamp ?? this.timestamp,
      isTyping: isTyping ?? this.isTyping,
      actions: actions ?? this.actions,
      followUps: followUps ?? this.followUps,
    );
  }
}

/// GetX controller that powers the Sewa AI chat experience.
///
/// All AI work is delegated to the centralized [AiAssistantService]:
/// - input sanitization + prompt-injection guard,
/// - scoped student context,
/// - timeout / retries / rate-limit / cancellation,
/// - user-safe errors (never secrets or raw internals).
///
/// The controller owns conversation state, typing/loading/error UI state, and
/// retry + clear (cancel) flows.
class AiChatController extends GetxController {
  /// Reactive list of all messages in the current conversation.
  final RxList<ChatMessage> messages = <ChatMessage>[].obs;

  /// Whether the AI is currently composing / awaiting a response.
  final RxBool isTyping = false.obs;

  /// Whether a backend turn is in flight.
  final RxBool isBackendCall = false.obs;

  /// Human-friendly error message, or `null` when healthy.
  final RxnString errorMessage = RxnString();

  /// Category of the last failure (drives offline/rate-limit UI).
  final Rxn<AiFailureKind> failureKind = Rxn<AiFailureKind>();

  /// True after a failed turn so the UI can offer a retry.
  final RxBool canRetry = false.obs;

  /// Quick-reply suggestions shown above the input field.
  final RxList<String> quickReplies = <String>[
    "What's my next class?",
    'Any assignments due?',
    'Show my attendance',
    'Any new AKTU update?',
    'Summarize my notifications',
    'Find notes for a subject',
  ].obs;

  /// Welcome-state suggestion cards shown when no user message has been sent.
  /// Static base set — personalised by [refreshSmartSuggestions] once real
  /// dashboard data is available (never fake suggestions).
  final RxList<WelcomeSuggestion> welcomeSuggestions = <WelcomeSuggestion>[const WelcomeSuggestion(
    title: "What's my next class?",
    subtitle: 'Today\'s schedule & rooms',
    icon: Icons.schedule_rounded,
    color: Color(0xFF7C9BFF),
  ), const WelcomeSuggestion(
    title: 'Any assignments due?',
    subtitle: 'Pending work & deadlines',
    icon: Icons.assignment_outlined,
    color: Color(0xFF6CC7B6),
  ), const WelcomeSuggestion(
    title: 'Check my attendance',
    subtitle: 'Subject-wise percentage',
    icon: Icons.fact_check_outlined,
    color: Color(0xFFE2B76A),
  ), const WelcomeSuggestion(
    title: 'Find notes',
    subtitle: 'Search your notes library',
    icon: Icons.menu_book_rounded,
    color: Color(0xFFA58BDA),
  )].obs;

  /// Swaps in data-aware suggestions based on the student's REAL state:
  /// due-tomorrow assignments, new circulars, low attendance, reviewed work.
  Future<void> refreshSmartSuggestions() async {
    try {
      final student = AuthService.instance.currentUser;
      if (student == null) return;
      final ctx = await AiContextBuilder.instance.buildForCurrentStudent(
        student,
        userMessage: 'daily summary overview',
      );
      final smart = <WelcomeSuggestion>[];

      // Assignment due tomorrow → highest priority chip.
      final assignments = ctx['assignments_status'] as List<dynamic>? ?? const [];
      final dueTomorrow = assignments.any((a) {
        final m = Map<String, dynamic>.from(a as Map);
        if (m['submitted'] == true) return false;
        final due = DateTime.tryParse((m['due_date'] ?? '').toString());
        if (due == null) return false;
        final now = DateTime.now();
        final today = DateTime(now.year, now.month, now.day);
        final dueDay = DateTime(due.year, due.month, due.day);
        return dueDay.difference(today).inDays <= 1;
      });
      if (dueTomorrow) {
        smart.add(const WelcomeSuggestion(
          title: 'Assignment due tomorrow',
          subtitle: 'Tap to see what\'s pending',
          icon: Icons.alarm_rounded,
          color: Color(0xFFE28D94),
        ));
      }

      // New AKTU circular.
      final updates = ctx['college_updates'] as List<dynamic>? ?? const [];
      final hasRecentUpdate = updates.any((u) {
        final m = Map<String, dynamic>.from(u as Map);
        final pub = DateTime.tryParse((m['publish_date'] ?? '').toString());
        return pub != null &&
            DateTime.now().difference(pub).inDays <= 3;
      });
      if (hasRecentUpdate) {
        smart.add(const WelcomeSuggestion(
          title: 'New AKTU circular',
          subtitle: 'See the latest official update',
          icon: Icons.campaign_rounded,
          color: Color(0xFFA58BDA),
        ));
      }

      // Low attendance risk.
      final attendance = ctx['attendance'] as Map<String, dynamic>?;
      final risky = (attendance?['subjects'] as List<dynamic>? ?? const [])
          .map((s) => Map<String, dynamic>.from(s as Map))
          .where((s) => ((s['percentage'] as num?)?.toDouble() ?? 100) < 75)
          .isNotEmpty;
      if (risky) {
        smart.add(const WelcomeSuggestion(
          title: 'Check attendance',
          subtitle: 'A subject is below 75%',
          icon: Icons.warning_amber_rounded,
          color: Color(0xFFE2B76A),
        ));
      }

      // Reviewed assignment.
      final reviewed = assignments.any((a) {
        final m = Map<String, dynamic>.from(a as Map);
        return m['submitted'] == true && m['grade'] != null;
      });
      if (reviewed) {
        smart.add(const WelcomeSuggestion(
          title: 'Assignment reviewed',
          subtitle: 'See your marks & feedback',
          icon: Icons.grading_rounded,
          color: Color(0xFF76C4A6),
        ));
      }

      // Smart chips go first (max 2); drop base chips that duplicate a
      // smart chip's topic so the grid never shows near-identical cards.
      final smartTopics = smart
          .map((s) => s.title.toLowerCase())
          .toSet();
      bool duplicatesSmart(WelcomeSuggestion s) {
        final t = s.title.toLowerCase();
        if (smartTopics.any((x) => x.contains('attendance')) &&
            t.contains('attendance')) {
          return true;
        }
        if (smartTopics.any((x) => x.contains('assignment')) &&
            t.contains('assignment')) {
          return true;
        }
        return false;
      }

      welcomeSuggestions.assignAll([
        ...smart.take(2),
        ...welcomeSuggestions.where((s) => !duplicatesSmart(s)),
      ]);
    } catch (_) {
      // Suggestions are cosmetic — never break the chat on data failure.
    }
  }

  // ─── In-flight state ────────────────────────────────────────────────────

  /// Cancellation token for the current turn (cleared by [clearConversation]).
  AiCancelToken? _activeCancel;

  /// Last user text, so [retryLast] can resend after a recoverable error.
  String? _lastUserText;

  // ─── Lifecycle ──────────────────────────────────────────────────────────

  @override
  void onInit() {
    super.onInit();
    // Re-initialize state cleanly on every open so navigation never breaks AI.
    _clearError();
    isTyping.value = false;
    isBackendCall.value = false;
    _activeCancel = null;
    _lastUserText = null;
    // Do NOT clear messages automatically — preserve conversation.
    // Personalise suggestions from the student's real data (non-blocking).
    refreshSmartSuggestions();
  }

  @override
  void onClose() {
    _activeCancel?.cancel();
    messages.close();
    super.onClose();
  }

  // ─── Public API ─────────────────────────────────────────────────────────

  /// Whether the user has sent at least one message in this conversation.
  bool get hasConversation =>
      messages.any((message) => message.author == ChatAuthor.user);

  /// Number of messages currently in the conversation.
  int get messageCount => messages.length;

  /// Sends [text] as a user message and triggers an AI reply.
  ///
  /// Empty / whitespace input is silently ignored.
  /// NOTE: there is deliberately no "same text as before" guard — it used to
  /// block resending a suggestion after a failed turn (the failed user
  /// message stays in the list), making the chat look dead. Double-taps are
  /// already prevented by the in-flight guard below.
  Future<void> sendMessage(String text) async {
    final trimmed = text.trim();
    if (trimmed.isEmpty) return;

    // Guard against concurrent turns.
    if (isTyping.value) {
      _setError('Please wait for the current reply to finish.', canRetry: false);
      return;
    }

    _clearError();
    _lastUserText = trimmed;
    _addUserMessage(trimmed);
    await _requestAssistantReply(trimmed);
  }

  /// Tapping a quick-reply chip sends its text directly.
  void sendQuickReply(String text) => sendMessage(text);

  /// Tapping a welcome suggestion sends its title as the user message.
  void sendWelcomeSuggestion(WelcomeSuggestion suggestion) =>
      sendMessage(suggestion.title);

  /// Re-sends the last failed user message. Safe to call repeatedly.
  /// Does NOT add a duplicate user message — it re-uses the existing one.
  Future<void> retryLast() async {
    final text = _lastUserText;
    if (text == null || text.isEmpty || isTyping.value) return;

    // Check connectivity first; if offline, keep the banner visible and return.
    if (!NetworkService.instance.isOnline.value) {
      _setError(AppStrings.aiOffline, canRetry: true);
      return;
    }

    _clearError();
    // Do NOT re-add the user message — it is already in the conversation.
    await _requestAssistantReply(text);
  }

  /// Dismisses the current error banner (conversation is kept).
  void dismissError() {
    _clearError();
  }

  /// Clears the conversation and cancels any in-flight turn.
  void clearConversation() {
    _activeCancel?.cancel();
    isTyping.value = false;
    isBackendCall.value = false;
    messages.clear();
    _clearError();
    _lastUserText = null;
  }

  // ─── AI routing ─────────────────────────────────────────────────────────

  /// Runs a single assistant turn through [AiAssistantService].
  Future<void> _requestAssistantReply(String text) async {
    final student = AuthService.instance.currentUser;
    if (student == null) {
      // A teacher/admin has a valid session but no Student record. Telling
      // them to "sign in" is false and leaves them at a dead end, so say what
      // actually applies.
      _setError(
        AuthService.instance.hasSession
            ? 'Sewa AI answers from your own student records. Sign in with a student account to use it.'
            : 'Please sign in before asking the AI assistant.',
        canRetry: false,
      );
      isTyping.value = false;
      return;
    }

    final cancel = AiCancelToken();
    _activeCancel = cancel;
    isTyping.value = true;
    isBackendCall.value = true;

    // Placeholder so the UI shows the typing bubble.
    final placeholder = ChatMessage(
      text: '',
      author: ChatAuthor.ai,
      timestamp: DateTime.now(),
      isTyping: true,
    );
    _addMessage(placeholder);

    try {
      final response = await AiAssistantService.instance.ask(
        userMessage: text,
        history: _buildHistory(),
        studentId: student.id,
        accessToken: _sessionToken(),
        student: student,
        cancel: cancel,
      );

      // Keep the placeholder, swap in the real reply (typing off).
      _finalizeStreamingMessage(
        placeholder,
        response.text,
        actions: response.actions,
        followUps: response.followUps,
      );
    } on AiException catch (e) {
      _handleAiFailure(placeholder, e);
    } catch (_) {
      _handleAiFailure(
        placeholder,
        const AiException(
          kind: AiFailureKind.unknown,
          message: 'Something went wrong while talking to the assistant. '
              'Please try again.',
          canRetry: true,
        ),
      );
    } finally {
      isTyping.value = false;
      isBackendCall.value = false;
      _activeCancel = null;
    }
  }

  void _handleAiFailure(ChatMessage placeholder, AiException e) {
    _removeMessage(placeholder);
    failureKind.value = e.kind;

    switch (e.kind) {
      case AiFailureKind.cancelled:
        // User cleared the conversation — nothing to show.
        canRetry.value = false;
        break;
      case AiFailureKind.network:
      case AiFailureKind.timeout:
        _setError(AppStrings.aiOffline, canRetry: true);
        break;
      case AiFailureKind.rateLimited:
        _setError(AppStrings.aiRateLimited, canRetry: e.retryAfter != null);
        break;
      case AiFailureKind.unauthorized:
        _setError(AppStrings.aiSignIn, canRetry: false);
        break;
      case AiFailureKind.promptInjection:
        canRetry.value = false;
        break;
      default:
        _setError(AppStrings.aiUnavailable, canRetry: e.canRetry);
    }
  }

  // ─── Conversation history ───────────────────────────────────────────────

  /// Builds the message history as a list of user/assistant turns.
  /// The most recent AI turn may already be in the list; the service dedupes.
  List<AiMessage> _buildHistory() {
    final history = <AiMessage>[];
    final recent = messages.length > 10
        ? messages.sublist(messages.length - 10)
        : messages;

    for (final msg in recent) {
      if (msg.author == ChatAuthor.user && msg.text.isNotEmpty) {
        history.add(AiMessage(role: 'user', content: msg.text));
      } else if (msg.author == ChatAuthor.ai &&
          msg.text.isNotEmpty &&
          !msg.isTyping) {
        history.add(AiMessage(role: 'assistant', content: msg.text));
      }
    }
    return history;
  }

  String? _sessionToken() {
    return AuthService.instance.client.auth.currentSession?.accessToken;
  }

  // ─── Message helpers ────────────────────────────────────────────────────

  void _addUserMessage(String text) {
    messages.add(
      ChatMessage(
        text: text,
        author: ChatAuthor.user,
        timestamp: DateTime.now(),
      ),
    );
  }

  void _addMessage(ChatMessage message) {
    messages.add(message);
  }

  void _removeMessage(ChatMessage original) {
    messages.remove(original);
  }

  void _finalizeStreamingMessage(
    ChatMessage original,
    String text, {
    List<AiActionLink> actions = const [],
    List<String> followUps = const [],
  }) {
    final index = messages.indexWhere((m) => identical(m, original));
    if (index != -1) {
      messages[index] = original.copyWith(
        text: text,
        isTyping: false,
        actions: actions,
        followUps: followUps,
      );
    }
  }

  // ─── Error helpers ──────────────────────────────────────────────────────

  void _clearError() {
    errorMessage.value = null;
    failureKind.value = null;
    canRetry.value = false;
  }

  void _setError(String message, {required bool canRetry}) {
    errorMessage.value = message;
    this.canRetry.value = canRetry;
  }
}

/// A suggestion card shown in the welcome state of the AI chat screen.
class WelcomeSuggestion {
  /// Title shown on the card.
  final String title;

  /// Short helper subtitle.
  final String subtitle;

  /// Icon displayed on the left of the card.
  final IconData icon;

  /// Accent color for the card.
  final Color color;

  const WelcomeSuggestion({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.color,
  });
}