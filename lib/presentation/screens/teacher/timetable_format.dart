/// Shared display helpers for the teacher timetable UI.
///
/// ONE source of truth for:
///   • class display names  (ECE-5B1 → ECE-B per College Sewa convention)
///   • subject codes        (BEC503)
///   • 12-hour time text    ("10:00 AM")
///
/// Pure functions — no DB access, safe everywhere.
library timetable_format;

/// Official class rows are named like "ECE-5B1" / "ECE-5B2" / "CSE-3A".
/// The portal convention (per spec) is to display the SECTION GROUP only:
/// ECE-5B1 and ECE-5B2 both render as **ECE-B** (never B1/B2).
String classDisplayName(String raw) {
  final s = raw.trim();
  if (s.isEmpty) return '';
  // Pattern: <DEPT>-<SEM><SECTION>  e.g. ECE-5B1 → strip the semester digit
  // AND any section number, keep dept + section LETTER only.
  // "ECE-5B1" → ECE-B | "ECE 5B2" → ECE-B | "CSE-3A" → CSE-A
  final m = RegExp(r'^([A-Za-z]+)[\s\-–]*(\d)([A-Za-z])\d?$').firstMatch(s);
  if (m != null) {
    return '${m.group(1)}-${m.group(3)}'.toUpperCase();
  }
  // Fallback: strip any embedded section digit pair like "5B1" → "B".
  final fb = RegExp(r'(\d)([A-Za-z])(\d?)').firstMatch(s);
  if (fb != null) {
    final dept = s.substring(0, fb.start).replaceAll(RegExp(r'[\s\-–]+$'), '');
    final sect = fb.group(2)!;
    return '$dept-$sect'.toUpperCase();
  }
  return s.toUpperCase();
}

/// Extracts the subject code ("BEC503") from a timetable slot. The teacher
/// service currently carries only the subject NAME; the code is derived from
/// the DB where available, otherwise '' (UI hides empty codes).
String subjectCodeOr(String code) => code.trim().toUpperCase();

/// "14:05" → "2:05 PM". Passes through non-time fallbacks (e.g. "P3").
String time12h(String hhmm) {
  final t = hhmm.trim();
  final m = RegExp(r'^(\d{1,2}):(\d{2})$').firstMatch(t);
  if (m == null) return t;
  final h = int.parse(m.group(1)!);
  final min = m.group(2)!;
  final am = h < 12;
  final h12 = h % 12 == 0 ? 12 : h % 12;
  return '$h12:$min ${am ? 'AM' : 'PM'}';
}

/// "B310" → "B310"; ''/'null'/'—' → '' (UI shows "Room not assigned").
String roomOrEmpty(String raw) {
  final r = raw.trim();
  if (r.isEmpty || r == 'null' || r == '—' || r == '-') return '';
  return r;
}
