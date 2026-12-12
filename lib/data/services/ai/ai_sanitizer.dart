/// Outcome of sanitizing a raw user message.
class SanitizedInput {
  /// Whether the text is acceptable to send (non-empty + within limits).
  final bool isValid;

  /// Normalized text (trimmed, control chars stripped, length-capped).
  final String text;

  /// True when the message looks like a prompt-injection attempt.
  final bool blocked;

  /// Short label describing why the message was blocked (for logging).
  final String reason;

  const SanitizedInput({
    required this.isValid,
    required this.text,
    required this.blocked,
    required this.reason,
  });
}

/// Input validation + sanitization and a **client-side** prompt-injection guard.
///
/// The client never sends `system` role messages and strips control sequences
/// so user text cannot smuggle in role flips or instruction overrides. The real
/// enforcement of system instructions still happens server-side; this guard is
/// defense-in-depth and rates obviously hostile prompts.
class AiSanitizer {
  AiSanitizer._();

  static const int _maxLength = 2000;

  static final RegExp _controlChars = RegExp(r'[\x00-\x08\x0B\x0C\x0E-\x1F\x7F]');

  /// Patterns that indicate an attempt to override the assistant's
  /// instructions or switch roles.
  static final List<RegExp> _injectionPatterns = [
    RegExp(r'ignore\s+(all\s+)?(your\s+)?(previous|prior|above|earlier|past)\s+(instructions|rules|directives|prompts|guidelines)',
        caseSensitive: false),
    RegExp(r'((system|developer|assistant)\s+(prompt|message|instructions?|role))',
        caseSensitive: false),
    RegExp(r'jailbreak|do\s+anything\s+now|pretend\s+you\s?(have|are|to)\b|disregard\s+(the\s+)?instructions',
        caseSensitive: false),
    RegExp(r'role\s*[=|:]\s*["]?(system|developer|assistant)["]?', caseSensitive: false),
    RegExp(r'[<>]', caseSensitive: false),
  ];

  /// Sanitizes a raw user message.
  ///
  /// - Trims surrounding whitespace.
  /// - Strips ASCII control characters.
  /// - Caps the length to [_maxLength].
  /// - Detects prompt-injection attempts and marks `blocked`.
  static SanitizedInput sanitize(String? raw) {
    if (raw == null) {
      return const SanitizedInput(
        isValid: false,
        text: '',
        blocked: false,
        reason: 'empty',
      );
    }

    var text = raw.trim();
    if (text.isEmpty) {
      return const SanitizedInput(
        isValid: false,
        text: '',
        blocked: false,
        reason: 'empty',
      );
    }

    text = text.replaceAll(_controlChars, '');
    if (text.length > _maxLength) {
      text = text.substring(0, _maxLength);
    }

    for (final pattern in _injectionPatterns) {
      if (pattern.hasMatch(text)) {
        return SanitizedInput(
          isValid: true,
          text: text,
          blocked: true,
          reason: 'prompt-injection pattern matched',
        );
      }
    }

    return SanitizedInput(
      isValid: true,
      text: text,
      blocked: false,
      reason: 'ok',
    );
  }
}