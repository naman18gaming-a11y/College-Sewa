/// Escapes a user-supplied search term before it is interpolated into a
/// PostgREST filter expression such as `.or('title.ilike.%term%')`.
///
/// PostgREST parses that string with its own grammar: a comma starts another
/// filter, parentheses group, and a backslash escapes. An unsanitised term
/// like `x,id.gt.0` can therefore rewrite the query the app intended to run.
///
/// RLS still bounds what any caller can read, so this is query-integrity
/// hardening rather than a data-exposure fix — but user input must never be
/// able to change the structure of a filter.
///
/// The surrounding `%` LIKE wildcards are added by the caller, so `%`, `*`
/// and `"` are stripped here as well to keep the wildcard surface predictable.
String safeSearchTerm(String raw) {
  final trimmed = raw.trim();
  if (trimmed.isEmpty) return '';
  return trimmed
      .replaceAll(RegExp(r'[,()\\%"*]'), ' ')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
}
