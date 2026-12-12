/// Shared, typed contracts for the AI assistant pipeline.
///
/// Kept in one file because the types are small and cohesive. Everything an
/// [AiProvider] needs to describe a turn lives here so providers stay
/// replaceable.
library;

/// One conversation turn in the chat history sent to the backend.
class AiMessage {
  /// Role, one of `user` / `assistant` (client never sends `system`).
  final String role;

  /// Message body.
  final String content;

  const AiMessage({required this.role, required this.content});

  Map<String, String> toJson() => {'role': role, 'content': content};
}

/// A safe, allow-listed deep link shown under an AI reply.
class AiActionLink {
  /// Human-readable label, e.g. `Open Attendance`.
  final String label;

  /// In-app route (from `AppRoutes`), validated against the allow-list.
  final String route;

  const AiActionLink({required this.label, required this.route});
}

/// Structured response produced by an [AiProvider].
class AiResponse {
  /// The assistant's reply text.
  final String text;

  /// Safe action links surfaced for the user.
  final List<AiActionLink> actions;

  /// Suggested follow-up prompts.
  final List<String> followUps;

  const AiResponse({
    required this.text,
    this.actions = const [],
    this.followUps = const [],
  });
}

/// The full request handed to an [AiProvider].
class AiRequest {
  /// Sanitized user message.
  final String userMessage;

  /// Recent conversation history (user/assistant turns only).
  final List<AiMessage> history;

  /// Scoped, JSON-serializable student context.
  final Map<String, dynamic> studentContext;

  /// Authenticated student id.
  final String? studentId;

  /// Model override, or null/empty for the backend default.
  final String? model;

  /// Supabase session token so the backend can authenticate + rate-limit.
  final String? accessToken;

  const AiRequest({
    required this.userMessage,
    required this.history,
    required this.studentContext,
    this.studentId,
    this.model,
    this.accessToken,
  });
}

/// Classifies why an AI turn could not complete, so UI can react precisely.
enum AiFailureKind {
  /// Request exceeded the timeout.
  timeout,

  /// No connection / DNS failure / short read.
  network,

  /// 429 — user is going too fast (with optional retry-after).
  rateLimited,

  /// 401/403 — session invalid.
  unauthorized,

  /// 5xx or malformed payload.
  server,

  /// The client rejected the input (empty, too long, blocked).
  invalidInput,

  /// The user asked the assistant to ignore its instructions.
  promptInjection,

  /// The turn was cancelled by the user.
  cancelled,

  /// Anything not classified above.
  unknown,
}

/// Error surfaced by the AI pipeline with a **user-safe** message.
///
/// `message` only ever contains friendly text — never raw exceptions, database
/// details, or private student information.
class AiException implements Exception {
  final AiFailureKind kind;
  final String message;
  final bool canRetry;

  /// Present when the backend asked us to wait (429 Retry-After).
  final Duration? retryAfter;

  const AiException({
    required this.kind,
    required this.message,
    this.canRetry = false,
    this.retryAfter,
  });

  bool get isOffline => kind == AiFailureKind.network || kind == AiFailureKind.timeout;

  @override
  String toString() => 'AiException(${kind.name}): $message';
}

/// Cooperative cancellation token so UI can abort an in-flight turn.
class AiCancelToken {
  bool _cancelled = false;

  bool get isCancelled => _cancelled;

  void cancel() => _cancelled = true;

  /// Throws [AiException] with `kind: cancelled` when the turn was aborted.
  void throwIfCancelled() {
    if (_cancelled) {
      throw const AiException(
        kind: AiFailureKind.cancelled,
        message: 'The request was cancelled.',
      );
    }
  }
}