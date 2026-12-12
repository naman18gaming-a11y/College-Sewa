/// Seat-extraction parser for the college seating-plan PDF format.
///
/// Reference format (seting plan.pdf — GALGOTIAS EDUCATIONAL INSTITUTIONS):
///   CAE-I (2026-27 ODD)
///   Seating Plan – B.Tech V Sem and MBA III Sem  Date:1st September 2026 (Morning Shift: 10:00 AM – 11:30 AM)
///   Room Number: D-104
///   Total Students: 64
///   Seat No.  Roll Series 1.  Roll Series 2.  …
///   1         2300970100006 2500970700002  …
///             CS-V            MBA-III
///
/// Each PDF page = one room. Each row of the room grid has a seat number
/// followed by 2 roll numbers (two series sharing the room). Program tags
/// (CS-V / MBA-III) appear on the line below.
///
/// Pure functions — no I/O. The teacher ALWAYS verifies the extraction in a
/// preview sheet before it is saved; we never publish unverified data.
library;

/// One parsed seat: seat number inside [room] → roll number.
class ParsedSeat {
  final String room;
  final String seatNumber;
  final String rollNumber;
  final String? program; // CS-V / MBA-III (best-effort)

  const ParsedSeat({
    required this.room,
    required this.seatNumber,
    required this.rollNumber,
    this.program,
  });

  bool get looksValid =>
      rollNumber.length >= 6 &&
      RegExp(r'^\d{6,}$').hasMatch(rollNumber) &&
      int.tryParse(seatNumber) != null;
}

/// Result of parsing one seating-plan PDF.
class SeatParseResult {
  final String examTitle; // CAE-I (2026-27 ODD)
  final String? examDate; // 1st September 2026
  final String? shift; // Morning Shift: 10:00 AM – 11:30 AM
  final List<ParsedSeat> seats;
  final List<String> rooms;
  final int pagesParsed;
  final List<String> warnings;

  const SeatParseResult({
    required this.examTitle,
    this.examDate,
    this.shift,
    required this.seats,
    required this.rooms,
    required this.pagesParsed,
    required this.warnings,
  });

  int get validSeatCount => seats.where((s) => s.looksValid).length;
  bool get isEmpty => seats.isEmpty;
}

/// Parse the text of a seating-plan PDF (one string per page, lines joined
/// with \n) into [SeatParseResult].
SeatParseResult parseSeatingPlanText(List<String> pages) {
  final warnings = <String>[];
  final seats = <ParsedSeat>[];
  final rooms = <String>[];
  String examTitle = '';
  String? examDate;
  String? shift;
  int pagesParsed = 0;

  final rollRe = RegExp(r'^\d{9,14}$');
  final seatRe = RegExp(r'^\d{1,3}$');
  final roomRe = RegExp(r'Room\s*(?:Number|No\.?)?\s*[:\-]\s*([A-Z0-9][A-Z0-9\-]*)',
      caseSensitive: false);
  final programRe = RegExp(r'^([A-Z]{2,4}-[IVX]+|\bMBA-[IVX]+)$');
  final examTitleRe = RegExp(r'^(CAE\s*[-–]?\s*(?:I{1,3}|1|2)|Semester|Practical|Final)',
      caseSensitive: false);

  for (final page in pages) {
    if (page.trim().isEmpty) continue;
    final lines =
        page.split('\n').map((l) => l.trim()).where((l) => l.isNotEmpty).toList();
    if (lines.isEmpty) continue;
    pagesParsed++;

    // ── Page header ──────────────────────────────────────────────────────────
    String? room;
    for (final l in lines) {
      final m = roomRe.firstMatch(l);
      if (m != null) {
        room = m.group(1)!.toUpperCase();
        break;
      }
    }
    if (room == null) {
      warnings.add('A page had no "Room Number:" line — skipped.');
      continue;
    }
    if (!rooms.contains(room)) rooms.add(room);

    if (examTitle.isEmpty) {
      for (final l in lines) {
        if (examTitleRe.hasMatch(l) && l.length < 80) {
          examTitle = l;
          break;
        }
      }
      // Fallback: first line containing "Seating Plan"
      if (examTitle.isEmpty) {
        for (final l in lines) {
          if (l.contains('Seating Plan') && l.length < 120) {
            examTitle = l;
            break;
          }
        }
      }
    }
    if (examDate == null) {
      for (final l in lines) {
        final dm = RegExp(r'Date\s*[:\-]?\s*(.{3,40})').firstMatch(l);
        if (dm != null) {
          examDate = dm.group(1)!.trim();
          break;
        }
      }
    }
    if (shift == null) {
      for (final l in lines) {
        final sm = RegExp(r'\(([^()]*Shift[^()]*)\)').firstMatch(l);
        if (sm != null) {
          shift = sm.group(1)!.trim();
          break;
        }
      }
    }

    // ── Seat rows: "1  2300970100006 2500970700002  9  2400970100003 …" ──────
    // Strategy: walk lines; when we find a line starting with a seat number
    // (1–3 digits), collect every 9–14 digit number on that line as rolls
    // assigned to consecutive seats starting at the line's seat number.
    int parsedThisRoom = 0;
    for (final line in lines) {
      final tokens = line.split(RegExp(r'\s{2,}|\s+'));
      if (tokens.isEmpty) continue;
      if (!seatRe.hasMatch(tokens.first)) continue;

      final startSeat = int.parse(tokens.first);
      final rolls = tokens.where((t) => rollRe.hasMatch(t)).toList();
      if (rolls.isEmpty) continue;

      // Program tags from the following line (CS-V / MBA-III), best-effort.
      final idx = lines.indexOf(line);
      final nextLine =
          idx + 1 < lines.length ? lines[idx + 1] : '';
      final progs = nextLine
          .split(RegExp(r'\s{2,}'))
          .where((t) => programRe.hasMatch(t.trim()))
          .map((t) => t.trim())
          .toList();

      for (var i = 0; i < rolls.length; i++) {
        final seatNo = startSeat + i;
        final roll = rolls[i];
        // Skip header rows accidentally matched (e.g. "Seat No. 1 2 3").
        if (int.parse(roll) <= 0) continue;
        seats.add(ParsedSeat(
          room: room,
          seatNumber: '$seatNo',
          rollNumber: roll,
          program: i < progs.length ? progs[i] : null,
        ));
        parsedThisRoom++;
      }
    }
    if (parsedThisRoom == 0) {
      warnings.add('Room $room: no seat→roll rows recognized.');
    }
  }

  return SeatParseResult(
    examTitle: examTitle.isEmpty ? 'Seating Plan' : examTitle,
    examDate: examDate,
    shift: shift,
    seats: seats,
    rooms: rooms,
    pagesParsed: pagesParsed,
    warnings: warnings,
  );
}
