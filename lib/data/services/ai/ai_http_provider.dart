import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import 'ai_action_registry.dart';
import 'ai_config.dart';
import 'ai_provider.dart';
import 'ai_types.dart';

/// Real HTTP provider for the College Sewa AI backend (Supabase Edge Function
/// or a custom endpoint).
///
/// ## Security
/// - No provider API keys are ever kept or sent on the client — keys live in
///   the backend environment.
/// - The user's Supabase session token is forwarded so the backend can
///   authenticate the request and apply per-user rate limiting.
/// - Action links are resolved through the allow-list in [AiActionRegistry];
///   anything unrecognized is dropped.
///
/// ## Robustness
/// - Timeout, cancellation, limited retries (transient failures only) and
///   rate-limit (429) handling.
/// - All failures are surfaced as [AiException] with user-safe messages.
class AiHttpProvider implements AiProvider {
  AiHttpProvider({
    http.Client? client,
    String? endpoint,
    Duration? timeout,
    int? maxRetries,
  })  : _client = client ?? http.Client(),
        _endpoint = endpoint ?? AiConfig.resolveEndpoint(),
        _timeout = timeout ?? AiConfig.requestTimeout,
        _maxRetries = maxRetries ?? AiConfig.maxRetries;

  final http.Client _client;
  final String _endpoint;
  final Duration _timeout;
  final int _maxRetries;

  @override
  Future<AiResponse> request(AiRequest request, {AiCancelToken? cancel}) async {
    cancel?.throwIfCancelled();

    if (_endpoint.isEmpty) {
      throw const AiException(
        kind: AiFailureKind.unknown,
        message: 'AI is not configured yet.',
        canRetry: false,
      );
    }

    var attempt = 0;
    while (true) {
      cancel?.throwIfCancelled();
      try {
        final response =
            await _post(request).timeout(_timeout, onTimeout: () {
          throw TimeoutException('AI request timed out.');
        });
        return _parseSuccess(response);
      } on AiException catch (e) {
        // Rate limits are not retried (the user must slow down); auth failures
        // are not retried either. Everything else gets limited retries.
        final retryable = e.canRetry && attempt < _maxRetries;
        if (!retryable) rethrow;
        attempt++;
        await Future<void>.delayed(AiConfig.retryBackoff);
      } on TimeoutException {
        if (attempt < _maxRetries) {
          attempt++;
          await Future<void>.delayed(AiConfig.retryBackoff);
          continue;
        }
        throw const AiException(
          kind: AiFailureKind.timeout,
          message: 'The AI assistant took too long to reply. Please try again.',
          canRetry: true,
        );
      } on http.ClientException {
        if (attempt < _maxRetries) {
          attempt++;
          await Future<void>.delayed(AiConfig.retryBackoff);
          continue;
        }
        throw const AiException(
          kind: AiFailureKind.network,
          message:
              'Looks like you are offline right now. Check your connection and try again.',
          canRetry: true,
        );
      }
    }
  }

  Future<http.Response> _post(AiRequest request) async {
    final headers = <String, String>{
      'Accept': 'application/json',
      'Content-Type': 'application/json',
      if (request.accessToken != null && request.accessToken!.isNotEmpty)
        'Authorization': 'Bearer ${request.accessToken}',
    };

    final body = <String, dynamic>{
      'message': request.userMessage,
      'history': request.history.map((m) => m.toJson()).toList(),
      'student_context': request.studentContext,
      'provider': AiConfig.provider,
      if (AiConfig.model.isNotEmpty) 'model': AiConfig.model,
    };

    return _client.post(
      Uri.parse(_endpoint),
      headers: headers,
      body: jsonEncode(body),
    );
  }

  AiResponse _parseSuccess(http.Response response) {
    final status = response.statusCode;
    if (status == 200) {
      final json = _tryDecode(response.body);
      if (json != null && json is Map<String, dynamic>) {
        final text = (json['content'] ?? json['reply'] ?? '')
            .toString()
            .trim();
        final actions = AiActionRegistry.parseAll(json['actions'] as List<dynamic>?);
        final followUps = _stringsOf(json['follow_ups'] as List<dynamic>?);
        if (text.isNotEmpty) {
          return AiResponse(text: text, actions: actions, followUps: followUps);
        }
        throw const AiException(
          kind: AiFailureKind.server,
          message: 'The assistant returned an empty reply. Please try again.',
          canRetry: true,
        );
      }
      final plain = response.body.trim();
      if (plain.isNotEmpty) {
        return AiResponse(text: plain);
      }
      throw const AiException(
        kind: AiFailureKind.server,
        message: 'The assistant returned an empty reply. Please try again.',
        canRetry: true,
      );
    }

    if (status == 429) {
      throw AiException(
        kind: AiFailureKind.rateLimited,
        message:
            'You have sent a lot of messages in a short time. Give me a moment, then try again.',
        canRetry: false,
        retryAfter: _retryAfter(response),
      );
    }
    if (status == 401 || status == 403) {
      throw const AiException(
        kind: AiFailureKind.unauthorized,
        message: 'Your session expired. Please sign in again.',
        canRetry: false,
      );
    }
    if (status >= 500) {
      throw const AiException(
        kind: AiFailureKind.server,
        message:
            'The AI service is having a rough moment. Please try again shortly.',
        canRetry: true,
      );
    }
    throw const AiException(
      kind: AiFailureKind.unknown,
      message: 'Something went wrong while talking to the assistant. Please try again.',
      canRetry: false,
    );
  }

  Object? _tryDecode(String body) {
    try {
      return jsonDecode(body);
    } catch (_) {
      return null;
    }
  }

  List<String> _stringsOf(List<dynamic>? raw) {
    if (raw == null) return const [];
    return raw
        .whereType<String>()
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty)
        .toList(growable: false);
  }

  Duration? _retryAfter(http.Response response) {
    final value = response.headers['retry-after'];
    final seconds = int.tryParse(value ?? '');
    if (seconds != null && seconds > 0) return Duration(seconds: seconds);
    return null;
  }
}