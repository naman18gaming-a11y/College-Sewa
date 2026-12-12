import 'package:flutter_test/flutter_test.dart';
import 'package:college_sewa/data/services/seat_parser.dart';

void main() {
  // Sample text mirroring the real college seating-plan PDF
  // (seting plan.pdf — GALGOTIAS EDUCATIONAL INSTITUTIONS, CAE-I 2026-27 ODD):
  // one page per room, seat numbers with two roll series per row,
  // program tags (CS-V / MBA-III) on the line below.
  final page1 = '''
GALGOTIAS EDUCATIONAL INSTITUTIONS
CAE-I (2026-27 ODD)
Seating Plan – B.Tech V Sem and MBA III Sem  Date:1st September 2026 (Morning Shift: 10:00 AM – 11:30 AM)
Room Number: D-104
Total Students: 64
Seat No.  Roll Series 1.  Roll Series 2.
1         2300970100006  2500970700002
          CS-V           MBA-III
2         2400970310115  2500970700003
          CS-V           MBA-III
3         2400970310116  2500970700004
          CS-V           MBA-III
''';

  final page2 = '''
GALGOTIAS EDUCATIONAL INSTITUTIONS
CAE-I (2026-27 ODD)
Seating Plan – B.Tech V Sem and MBA III Sem  Date:1st September 2026 (Morning Shift: 10:00 AM – 11:30 AM)
Room Number: D-107
Total Students: 64
1  2300970100010  2500970700010
   CS-V           MBA-III
''';

  test('parses rooms, header info and seat→roll rows', () {
    final r = parseSeatingPlanText([page1, page2]);

    expect(r.rooms, ['D-104', 'D-107']);
    expect(r.pagesParsed, 2);
    expect(r.examTitle, contains('CAE'));
    expect(r.examDate, contains('1st September 2026'));
    expect(r.shift, contains('Morning Shift'));

    // 6 seats on page 1 (seats 1–3 × 2 series) + 2 on page 2.
    expect(r.seats.length, 8);
    expect(r.validSeatCount, 8);

    // Seat 1 in D-104 → the first roll on the line.
    final seat1 = r.seats
        .firstWhere((s) => s.room == 'D-104' && s.seatNumber == '1');
    expect(seat1.rollNumber, '2300970100006');
    expect(seat1.program, 'CS-V');

    // Second series shares the room: seat 2 → second roll of the row.
    final seat2 = r.seats
        .firstWhere((s) => s.room == 'D-104' && s.seatNumber == '2');
    expect(seat2.rollNumber, '2500970700002');
    expect(seat2.program, 'MBA-III');

    // The student-facing test roll.
    final mine = r.seats.firstWhere((s) => s.rollNumber == '2400970310115');
    expect(mine.room, 'D-104');
    expect(mine.seatNumber, '2');
  });

  test('flags pages without a room header as warnings', () {
    final r = parseSeatingPlanText(['no room header here at all\n1 2300970100006']);
    expect(r.rooms, isEmpty);
    expect(r.warnings, isNotEmpty);
  });

  test('rejects rolls that are too short to be real', () {
    final page = '''
Room Number: D-104
1  12345  2300970100006
''';
    final r = parseSeatingPlanText([page]);
    // 12345 (5 digits) must not parse as a roll.
    expect(r.seats.any((s) => s.rollNumber == '12345'), isFalse);
    expect(r.seats.any((s) => s.rollNumber == '2300970100006'), isTrue);
  });
}
