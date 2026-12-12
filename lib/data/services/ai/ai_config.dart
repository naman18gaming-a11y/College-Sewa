import '../../../core/constants/supabase_config.dart';

/// Non-secret AI configuration for [AiAssistantService].
///
/// Provider/model configuration is read from build-time environment variables
/// (Flutter `--dart-define=...`, never `VITE_*`). Only **non-secret** values
/// live on the client — AI provider API keys remain server-side (Supabase Edge
/// Function or dedicated backend).
///
/// Available `--dart-define` keys:
/// - `AI_PROVIDER` (optional) — informational provider id, e.g. `openai`.
/// - `AI_MODEL` (optional)    — model override sent to the backend; empty means
///   the backend's configured default is used.
/// - `AI_BACKEND_URL` (optional) — direct AI endpoint; when empty the client
///   falls back to the Supabase Edge Function `sewa-ai`.
class AiConfig {
  AiConfig._();

  /// Backend provider id (informational only, never a key/secret).
  static const String provider =
      String.fromEnvironment('AI_PROVIDER', defaultValue: 'supabase-edge');

  /// Optional model override. Empty means "use backend default".
  static const String model =
      String.fromEnvironment('AI_MODEL', defaultValue: '');

  /// Optional direct AI backend URL. Falls back to the Edge Function.
  static const String _backendUrl =
      String.fromEnvironment('AI_BACKEND_URL', defaultValue: '');

  /// Request timeout for a single AI turn.
  ///
  /// Must sit ABOVE the backend's own worst case so the server's clean error
  /// reaches us instead of the client aborting first. The `sewa-ai` function
  /// caps its provider call at 12s, so 15s lets a cold start or a slow model
  /// still answer, while a genuinely broken backend surfaces as a 502 and then
  /// falls back to the local provider.
  static const Duration requestTimeout = Duration(seconds: 15);

  /// Automatic retries for transient failures. Kept at 0: the local fallback
  /// provider answers instantly from real cached context, so a retry would only
  /// add dead air before the same fallback. The fallback provider IS the retry.
  static const int maxRetries = 0;

  /// Backoff delay between retries.
  static const Duration retryBackoff = Duration(milliseconds: 250);

  /// Resolves the AI endpoint, prioritizing a custom URL then the Supabase
  /// Edge Function. Returns `''` when nothing is configured.
  static String resolveEndpoint() {
    if (_backendUrl.isNotEmpty) {
      return _backendUrl.endsWith('/')
          ? _backendUrl.substring(0, _backendUrl.length - 1)
          : _backendUrl;
    }
    const base = SupabaseConfig.supabaseUrl;
    if (base.isEmpty) return '';
    return '$base/functions/v1/${SupabaseConfig.aiFunctionName}';
  }

  /// Whether an AI endpoint is available at runtime.
  static bool get isConfigured => resolveEndpoint().isNotEmpty;
}