import 'ai_types.dart';

/// Contract that any AI backend provider must satisfy.
///
/// Providers receive a fully-formed [AiRequest] (already sanitized, scoped to
/// the authenticated student) and return an [AiResponse]. They must:
/// - never receive or store provider API keys (keys live server-side);
/// - only respond with safe, allow-listed action links;
/// - throw [AiException] with user-safe messages on failure.
///
/// The provider layer is intentionally swappable: tests inject a fake, and the
/// app can switch providers without touching callers.
abstract class AiProvider {
  /// Executes a single chat turn.
  ///
  /// Throws [AiException] (with `AiFailureKind.cancelled`) when [cancel] is set
  /// before/during the call.
  Future<AiResponse> request(AiRequest request, {AiCancelToken? cancel});
}