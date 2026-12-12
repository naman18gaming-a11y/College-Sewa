import 'package:flutter/foundation.dart' show debugPrint, visibleForTesting;

import '../ai_context_builder.dart';
import '../../models/student.dart';
import 'ai_action_registry.dart';
import 'ai_config.dart';
import 'ai_http_provider.dart';
import 'ai_local_provider.dart';
import 'ai_provider.dart';
import 'ai_sanitizer.dart';
import 'ai_types.dart';

/// Central, typed entrypoint for every AI call in the Student Portal.
///
/// UI components and controllers talk to **only** this class — no direct HTTP
/// or provider API usage. Responsibilities:
///
/// - Input validation + sanitization (length caps, control chars, client-side
///   prompt-injection guard).
/// - Conversation history is passed through unchanged (user/assistant roles
///   only — never `system`, so the user can't override instructions).
/// - Builds a scoped student context from the existing services.
/// - Delegates transport to a replaceable [AiProvider] (retries, timeout,
///   cancellation and rate-limit handling live in the provider).
/// - Never exposes secrets, internal errors, database details, or private data;
///   never fabricates student-specific facts — when data is unavailable the
///   reply says so.
///
/// ## Configuration
/// See [AiConfig] — provider/model come from build-time environment defines,
/// keys stay server-side.
class AiAssistantService {
  AiAssistantService({AiProvider? provider, AiProvider? fallbackProvider})
      : _provider = provider ?? AiHttpProvider(),
        _fallbackProvider = fallbackProvider ?? AiLocalProvider();

  /// The app-wide singleton. Tests may call [installForTest] to swap the
  /// transport; normal callers should use this instance.
  static AiAssistantService instance = AiAssistantService();

  final AiProvider _provider;
  final AiProvider _fallbackProvider;

  /// Base cooldown after the first outright backend failure.
  static const Duration _remoteCooldownBase = Duration(minutes: 2);

  /// Ceiling for the escalating cooldown, so a long outage stops causing a
  /// full timeout stall on every turn.
  static const Duration _remoteCooldownMax = Duration(minutes: 15);

  /// Set when the remote backend failed in a way that means "not reachable",
  /// so later turns can skip it instead of paying the full request timeout in
  /// dead air. Observed failure mode: the deployed `sewa-ai` function can stop
  /// answering entirely (gateway 504, empty body), in which case EVERY turn
  /// waited out [AiConfig.requestTimeout] before the local reply appeared.
  DateTime? _remoteDownUntil;

  /// Consecutive reachability failures; drives the escalating cooldown and
  /// resets the moment the backend answers again.
  int _remoteFailureStreak = 0;

  /// True while the backend is in its post-failure cooldown.
  bool get _remoteSkipped {
    final until = _remoteDownUntil;
    return until != null && DateTime.now().isBefore(until);
  }

  /// 2m, 4m, 8m … capped at [_remoteCooldownMax]. Backing off means a backend
  /// that is down for an hour costs one timeout, not one every two minutes.
  Duration get _currentCooldown {
    final exponent = _remoteFailureStreak <= 1 ? 0 : _remoteFailureStreak - 1;
    final minutes = _remoteCooldownBase.inMinutes << exponent;
    return Duration(
      minutes: minutes.clamp(
        _remoteCooldownBase.inMinutes,
        _remoteCooldownMax.inMinutes,
      ),
    );
  }

  /// Only reachability failures trip the breaker — an expired session or a
  /// rate limit must keep hitting the backend so they can recover.
  static bool _tripsBreaker(AiFailureKind kind) =>
      kind == AiFailureKind.timeout ||
      kind == AiFailureKind.network ||
      kind == AiFailureKind.server;

  /// Exposed for diagnostics/tests: null when the backend is considered up.
  DateTime? get remoteDownUntil => _remoteDownUntil;

  /// Swaps the transport for tests. Pass the previous instance via [restore]
  /// to keep subsequent tests hermetic.
  @visibleForTesting
  static void installForTest(AiProvider provider) {
    instance = AiAssistantService(provider: provider);
  }

  /// Sends [userMessage] as a single turn with [history].
  ///
  /// Throws [AiException] on failure; the caller decides how to surface
  /// `rateLimited` / `network` / `unauthorized` states.
  ///
  /// - [student] — authenticated student (context builder overload).
  /// - [studentId] / [accessToken] — used by the provider for auth.
  /// - [cancel] — cooperative cancellation token.
  Future<AiResponse> ask({
    required String userMessage,
    required List<AiMessage> history,
    String? studentId,
    String? accessToken,
    Student? student,
    AiCancelToken? cancel,
  }) async {
    final sanitized = AiSanitizer.sanitize(userMessage);

    if (!sanitized.isValid) {
      throw const AiException(
        kind: AiFailureKind.invalidInput,
        message: 'Please type a question before sending.',
        canRetry: false,
      );
    }

    // Client-side prompt-injection guard: refuse to process hostile input and
    // steer the user back to valid campus questions.
    if (sanitized.blocked) {
      return const AiResponse(
        text:
            "I can only help with your campus questions — like attendance, timetable, assignments, notes, exams, or clubs. "
            "Let's ask one of those instead.",
        actions: AiActionRegistry.offlineFallbackLinks,
      );
    }

    final context = await _buildContext(student, studentId,
        userMessage: sanitized.text);

    final request = AiRequest(
      userMessage: sanitized.text,
      history: _sanitizeHistory(history),
      studentContext: context,
      studentId: studentId,
      accessToken: accessToken,
    );

    // Backend known-unreachable: answer locally immediately rather than making
    // the student wait out another full timeout for the same outcome.
    if (_remoteSkipped) {
      debugPrint(
        '[sewa-ai] backend marked unavailable — answering locally (cooldown active)',
      );
      return _fallbackProvider.request(request, cancel: cancel);
    }

    try {
      final response = await _provider.request(request, cancel: cancel);
      _remoteDownUntil = null; // healthy — re-arm the remote for next turn
      _remoteFailureStreak = 0;
      // Diagnostics only: never log the student's message or the reply text.
      debugPrint(
        '[sewa-ai] remote answered — ${response.text.length} chars, '
        '${response.actions.length} action link(s)',
      );
      return response;
    } on AiException catch (e) {
      // Fall back to the local provider on ANY provider failure except an
      // explicit user cancellation. This guarantees the student always gets
      // a reply (computed from their real data) even when the remote backend
      // is missing, down, or slow to start.
      if (e.kind == AiFailureKind.cancelled) rethrow;
      if (_tripsBreaker(e.kind)) {
        _remoteFailureStreak++;
        final cooldown = _currentCooldown;
        _remoteDownUntil = DateTime.now().add(cooldown);
        debugPrint(
          '[sewa-ai] remote ${e.kind.name} — answering locally for the next '
          '${cooldown.inMinutes}m (failure #$_remoteFailureStreak)',
        );
      }
      try {
        return await _fallbackProvider.request(request, cancel: cancel);
      } on AiException catch (_) {
        // Fallback also failed — surface the original error.
        rethrow;
      }
    }
  }

  /// Builds a scoped, JSON-serializable context for the authenticated student.
  ///
  /// If the context cannot be built (offline, missing data) the turn still
  /// proceeds with an empty context — the provider/backend will say it does
  /// not have the data rather than fabricate an answer.
  Future<Map<String, dynamic>> _buildContext(Student? student, String? studentId,
      {String? userMessage}) async {
    if (student != null) {
      try {
        return await AiContextBuilder.instance
            .buildForCurrentStudent(student, userMessage: userMessage);
      } catch (_) {
        return const {};
      }
    }
    if (studentId != null && studentId.isNotEmpty) {
      try {
        return await AiContextBuilder.instance
            .buildFor(studentId: studentId, userMessage: userMessage);
      } catch (_) {
        return const {};
      }
    }
    return const {};
  }

  /// Copies history so callers can't accidentally mutate provider-bound lists,
  /// strips any non `user`/`assistant` roles, and bounds the size.
  List<AiMessage> _sanitizeHistory(List<AiMessage> history) {
    final safe = <AiMessage>[];
    for (final m in history) {
      if (m.role != 'user' && m.role != 'assistant') continue;
      safe.add(AiMessage(role: m.role, content: m.content));
      if (safe.length >= 12) break;
    }
    return safe;
  }
}