import 'package:supabase_flutter/supabase_flutter.dart';

/// A single resolved class slot for a specific date.
///
/// Produced exclusively by [TimetableResolver] — official `timetable` rows
/// merged with valid `timetable_overrides`. Both portals render these; no
/// screen applies overrides itself.
class ResolvedSlot {
  /// Official timetable entry id, or '' for extra classes.
  final String entryId;
  final String classId;
  final String className;
  final String subjectName;
  final String subjectCode;
  final String teacherName;
  final String teacherId;
  final String startTime; // "HH:mm" (may be '' when official has no times)
  final String endTime;
  final String room;

  /// Null = plain official class, unchanged.
  final String? changeType; // room_change|time_change|cancelled|extra_class|substitution|note
  final String? note;
  final String? originalRoom; // for room_change audit display
  final String? originalStart; // for time_change audit display
  final String? substituteName;

  /// timetable_overrides row id that produced this slot (for undo/delete).
  final String? overrideId;

  const ResolvedSlot({
    required this.entryId,
    required this.classId,
    required this.className,
    required this.subjectName,
    required this.subjectCode,
    required this.teacherName,
    required this.teacherId,
    required this.startTime,
    required this.endTime,
    required this.room,
    this.changeType,
    this.note,
    this.originalRoom,
    this.originalStart,
    this.substituteName,
    this.overrideId,
  });

  bool get isCancelled => changeType == 'cancelled';
  bool get isExtra => changeType == 'extra_class';
  bool get hasChange => changeType != null;
}

/// Override row as returned by the DB (used by the teacher UI to build and
/// cancel overrides).
class TimetableOverrideRow {
  final String id;
  final String classId;
  final String timetableEntryId;
  final String changeType;
  final String date; // yyyy-MM-dd
  final String? endDate;
  final String? newRoom;
  final String? newStart;
  final String? newEnd;
  final String? note;
  final String? reason;
  final String? substituteTeacherId;
  final String? substituteName;
  final String createdByName;

  const TimetableOverrideRow({
    required this.id,
    required this.classId,
    required this.timetableEntryId,
    required this.changeType,
    required this.date,
    this.endDate,
    this.newRoom,
    this.newStart,
    this.newEnd,
    this.note,
    this.reason,
    this.substituteTeacherId,
    this.substituteName,
    this.createdByName = '',
  });
}

/// ONE centralized resolver: official timetable + valid overrides for a date
/// → today's actual schedule. Used by student timetable, teacher timetable,
/// both dashboards — the logic is never duplicated.
class TimetableResolver {
  TimetableResolver._();
  static final TimetableResolver instance = TimetableResolver._();

  SupabaseClient get _db => Supabase.instance.client;

  static String dateKey(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-'
      '${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  static String dayNameOf(DateTime d) => switch (d.weekday) {
        DateTime.monday => 'Monday',
        DateTime.tuesday => 'Tuesday',
        DateTime.wednesday => 'Wednesday',
        DateTime.thursday => 'Thursday',
        DateTime.friday => 'Friday',
        DateTime.saturday => 'Saturday',
        _ => 'Sunday',
      };

  // ─────────────────────────────────────────────────────────────
  // STUDENT: resolved timetable for a class on a date
  // ─────────────────────────────────────────────────────────────

  /// Official weekly timetable for a class.
  Future<List<Map<String, dynamic>>> officialForClass(String classId) async {
    if (classId.isEmpty) return const [];
    try {
      final rows = await _db
          .from('timetable')
          .select(
            'id, class_id, day_of_week, period_order, start_time, end_time, room, '
            'subject:subjects(code, name), teacher:profiles(id, full_name)',
          )
          .eq('class_id', classId)
          .eq('is_active', true)
          .order('day_of_week')
          .order('period_order');
      return (rows as List).cast<Map<String, dynamic>>();
    } catch (_) {
      return const [];
    }
  }

  /// Overrides applicable to [classId] on [date] (single-day and ranges).
  Future<List<TimetableOverrideRow>> overridesForClass(
      String classId, DateTime date) async {
    if (classId.isEmpty) return const [];
    final key = dateKey(date);
    try {
      final rows = await _db
          .from('timetable_overrides')
          .select(
            'id, class_id, timetable_entry_id, change_type, override_date, end_date, '
            'new_start_time, new_end_time, new_room, note, reason, '
            'substitute_teacher_id, sub:profiles!timetable_overrides_substitute_teacher_id_fkey(full_name), '
            'creator:profiles!timetable_overrides_created_by_fkey(full_name)',
          )
          .eq('class_id', classId)
          .lte('override_date', key)
          .or('end_date.is.null,end_date.gte.$key');
      return (rows as List).map((j) {
        final r = j as Map<String, dynamic>;
        final sub = r['sub'];
        final creator = r['creator'];
        return TimetableOverrideRow(
          id: r['id']?.toString() ?? '',
          classId: r['class_id']?.toString() ?? '',
          timetableEntryId: r['timetable_entry_id']?.toString() ?? '',
          changeType: r['change_type']?.toString() ?? 'note',
          date: r['override_date']?.toString() ?? key,
          endDate: r['end_date']?.toString(),
          newRoom: r['new_room']?.toString(),
          newStart: _hhmm(r['new_start_time']?.toString() ?? ''),
          newEnd: _hhmm(r['new_end_time']?.toString() ?? ''),
          note: r['note']?.toString(),
          reason: r['reason']?.toString(),
          substituteTeacherId: r['substitute_teacher_id']?.toString(),
          substituteName:
              sub is Map ? (sub['full_name']?.toString() ?? '') : '',
          createdByName:
              creator is Map ? (creator['full_name']?.toString() ?? '') : '',
        );
      }).toList();
    } catch (_) {
      return const [];
    }
  }

  /// THE core API: resolved (official + overrides) slots for [classId] on [date].
  Future<List<ResolvedSlot>> resolveForClass(
      String classId, DateTime date) async {
    final dow = date.weekday;
    final official = await officialForClass(classId);
    final overrides = await overridesForClass(classId, date);

    // Group overrides by official entry.
    final byEntry = <String, List<TimetableOverrideRow>>{};
    final freestanding = <TimetableOverrideRow>[];
    for (final o in overrides) {
      if (o.timetableEntryId.isEmpty) {
        freestanding.add(o);
      } else {
        byEntry.putIfAbsent(o.timetableEntryId, () => []).add(o);
      }
    }
    // Latest override wins for the same entry.
    TimetableOverrideRow? latestOf(List<TimetableOverrideRow> l) {
      TimetableOverrideRow? best;
      for (final o in l) {
        if (best == null || o.date.compareTo(best.date) >= 0) best = o;
      }
      return best;
    }

    final out = <ResolvedSlot>[];
    for (final r in official) {
      if ((r['day_of_week'] as num?)?.toInt() != dow) continue;
      final subj = r['subject'];
      final tch = r['teacher'];
      final entryId = r['id']?.toString() ?? '';
      final start = _hhmm(r['start_time']?.toString() ?? '');
      final end = _hhmm(r['end_time']?.toString() ?? '');
      final room = (r['room'] as String?) ?? '';

      var slot = ResolvedSlot(
        entryId: entryId,
        classId: classId,
        className: '', // filled by caller if needed (classes.name not joined)
        subjectName: subj is Map ? (subj['name']?.toString() ?? '') : '',
        subjectCode: subj is Map ? (subj['code']?.toString() ?? '') : '',
        teacherName: tch is Map ? (tch['full_name']?.toString() ?? '') : '',
        teacherId: tch is Map ? (tch['id']?.toString() ?? '') : '',
        startTime: start,
        endTime: end,
        room: room,
      );

      final list = byEntry[entryId];
      if (list != null && list.isNotEmpty) {
        final o = latestOf(list)!;
        switch (o.changeType) {
          case 'cancelled':
            slot = _copy(slot,
                changeType: 'cancelled', note: o.note ?? o.reason, overrideId: o.id);
            break;
          case 'room_change':
            slot = _copy(slot,
                changeType: 'room_change',
                room: o.newRoom ?? slot.room,
                originalRoom: slot.room,
                note: o.note ?? o.reason,
                overrideId: o.id);
            break;
          case 'time_change':
            slot = _copy(slot,
                changeType: 'time_change',
                startTime: o.newStart ?? slot.startTime,
                endTime: o.newEnd ?? slot.endTime,
                originalStart: slot.startTime,
                room: o.newRoom ?? slot.room,
                note: o.note ?? o.reason,
                overrideId: o.id);
            break;
          case 'substitution':
            slot = _copy(slot,
                changeType: 'substitution',
                teacherName: o.substituteName ?? slot.teacherName,
                teacherId: o.substituteTeacherId ?? slot.teacherId,
                substituteName: o.substituteName,
                room: o.newRoom ?? slot.room,
                note: o.note ?? o.reason,
                overrideId: o.id);
            break;
          case 'note':
            slot = _copy(slot,
                changeType: 'note', note: o.note ?? o.reason, overrideId: o.id);
            break;
        }
      }
      out.add(slot);
    }

    // Extra classes = freestanding overrides with concrete times.
    for (final o in freestanding) {
      if (o.changeType != 'extra_class') continue;
      out.add(ResolvedSlot(
        entryId: '',
        classId: classId,
        className: '',
        subjectName: o.note?.split('|').first.trim() ?? 'Extra Class',
        subjectCode: '',
        teacherName: (o.substituteName ?? '').isNotEmpty ? o.substituteName! : '',
        teacherId: o.substituteTeacherId ?? '',
        startTime: o.newStart ?? '',
        endTime: o.newEnd ?? '',
        room: o.newRoom ?? '',
        changeType: 'extra_class',
        note: o.reason,
        overrideId: o.id,
      ));
    }

    // Cancelled classes stay visible (UI shows CANCELLED); sort by time.
    out.sort((a, b) => a.startTime.compareTo(b.startTime));
    return out;
  }

  /// Class display names for a set of class ids (one query).
  Future<Map<String, String>> classNamesFor(Set<String> ids) async {
    if (ids.isEmpty) return {};
    try {
      final rows = await _db
          .from('classes')
          .select('id, name')
          .inFilter('id', ids.toList());
      return {
        for (final r in rows as List)
          (r['id']?.toString() ?? ''): (r['name']?.toString() ?? ''),
      };
    } catch (_) {
      return {};
    }
  }

  // ─────────────────────────────────────────────────────────────
  // TEACHER: resolved timetable across ALL their classes for a date
  // ─────────────────────────────────────────────────────────────

  /// Resolved slots for the signed-in teacher on [date]: their official
  /// timetable entries (resolved like students) plus extra classes where
  /// they are the substitute.
  Future<List<ResolvedSlot>> resolveForTeacher(
      List<({String entryId, String classId})> officialEntries,
      DateTime date) async {
    final uid = _db.auth.currentUser?.id;
    if (uid == null) return const [];
    final dow = date.weekday;
    final key = dateKey(date);

    // Fetch the official rows for the given entry ids in one query.
    final official = <Map<String, dynamic>>[];
    final entryIds = officialEntries.map((e) => e.entryId).toList();
    if (entryIds.isNotEmpty) {
      try {
        final rows = await _db
            .from('timetable')
            .select(
              'id, class_id, day_of_week, period_order, start_time, end_time, room, '
              'subject:subjects(code, name), teacher:profiles(id, full_name), '
              'class:classes(name)',
            )
            .inFilter('id', entryIds);
        official.addAll((rows as List).cast<Map<String, dynamic>>());
      } catch (_) {}
    }

    // Overrides created BY me or where I substitute (covers all my classes).
    List<TimetableOverrideRow> overrides = const [];
    try {
      final rows = await _db
          .from('timetable_overrides')
          .select(
            'id, class_id, timetable_entry_id, change_type, override_date, end_date, '
            'new_start_time, new_end_time, new_room, note, reason, '
            'substitute_teacher_id, sub:profiles!timetable_overrides_substitute_teacher_id_fkey(full_name)',
          )
          .lte('override_date', key)
          .or('end_date.is.null,end_date.gte.$key');
      overrides = (rows as List)
          .map((j) {
            final r = j as Map<String, dynamic>;
            final sub = r['sub'];
            return TimetableOverrideRow(
              id: r['id']?.toString() ?? '',
              classId: r['class_id']?.toString() ?? '',
              timetableEntryId: r['timetable_entry_id']?.toString() ?? '',
              changeType: r['change_type']?.toString() ?? 'note',
              date: r['override_date']?.toString() ?? key,
              newRoom: r['new_room']?.toString(),
              newStart: _hhmm(r['new_start_time']?.toString() ?? ''),
              newEnd: _hhmm(r['new_end_time']?.toString() ?? ''),
              note: r['note']?.toString(),
              reason: r['reason']?.toString(),
              substituteTeacherId: r['substitute_teacher_id']?.toString(),
              substituteName:
                  sub is Map ? (sub['full_name']?.toString() ?? '') : '',
            );
          })
          .where((o) =>
              o.date == key || (o.endDate != null && o.endDate!.compareTo(key) >= 0 && o.date.compareTo(key) <= 0))
          .toList();
    } catch (_) {}

    final byEntry = <String, List<TimetableOverrideRow>>{};
    for (final o in overrides) {
      if (o.timetableEntryId.isNotEmpty) {
        byEntry.putIfAbsent(o.timetableEntryId, () => []).add(o);
      }
    }
    TimetableOverrideRow? latestOf(List<TimetableOverrideRow> l) {
      TimetableOverrideRow? best;
      for (final o in l) {
        if (best == null || o.date.compareTo(best.date) >= 0) best = o;
      }
      return best;
    }

    final out = <ResolvedSlot>[];
    for (final r in official) {
      if ((r['day_of_week'] as num?)?.toInt() != dow) continue;
      final subj = r['subject'];
      final tch = r['teacher'];
      final cls = r['class'];
      final entryId = r['id']?.toString() ?? '';
      var slot = ResolvedSlot(
        entryId: entryId,
        classId: r['class_id']?.toString() ?? '',
        className: cls is Map ? (cls['name']?.toString() ?? '') : '',
        subjectName: subj is Map ? (subj['name']?.toString() ?? '') : '',
        subjectCode: subj is Map ? (subj['code']?.toString() ?? '') : '',
        teacherName: tch is Map ? (tch['full_name']?.toString() ?? '') : '',
        teacherId: tch is Map ? (tch['id']?.toString() ?? '') : '',
        startTime: _hhmm(r['start_time']?.toString() ?? ''),
        endTime: _hhmm(r['end_time']?.toString() ?? ''),
        room: (r['room'] as String?) ?? '',
      );
      final list = byEntry[entryId];
      if (list != null && list.isNotEmpty) {
        final o = latestOf(list)!;
        if (o.changeType == 'cancelled') {
          slot = _copy(slot,
              changeType: 'cancelled', note: o.note ?? o.reason, overrideId: o.id);
        } else if (o.changeType == 'room_change') {
          slot = _copy(slot,
              changeType: 'room_change',
              room: o.newRoom ?? slot.room,
              originalRoom: slot.room,
              note: o.note ?? o.reason,
              overrideId: o.id);
        } else if (o.changeType == 'time_change') {
          slot = _copy(slot,
              changeType: 'time_change',
              startTime: o.newStart ?? slot.startTime,
              endTime: o.newEnd ?? slot.endTime,
              originalStart: slot.startTime,
              room: o.newRoom ?? slot.room,
              note: o.note ?? o.reason,
              overrideId: o.id);
        } else if (o.changeType == 'substitution') {
          slot = _copy(slot,
              changeType: 'substitution',
              teacherName: o.substituteName ?? slot.teacherName,
              teacherId: o.substituteTeacherId ?? slot.teacherId,
              substituteName: o.substituteName,
              room: o.newRoom ?? slot.room,
              note: o.note ?? o.reason,
              overrideId: o.id);
        } else if (o.changeType == 'note') {
          slot = _copy(slot,
              changeType: 'note', note: o.note ?? o.reason, overrideId: o.id);
        }
      }
      out.add(slot);
    }

    // Extra classes where THIS teacher substitutes.
    for (final o in overrides) {
      if (o.changeType == 'extra_class' &&
          (o.substituteTeacherId == uid ||
              (o.substituteTeacherId ?? '').isEmpty)) {
        out.add(ResolvedSlot(
          entryId: '',
          classId: o.classId,
          className: '',
          subjectName: o.note?.split('|').first.trim() ?? 'Extra Class',
          subjectCode: '',
          teacherName: o.substituteName ?? '',
          teacherId: o.substituteTeacherId ?? uid,
          startTime: o.newStart ?? '',
          endTime: o.newEnd ?? '',
          room: o.newRoom ?? '',
          changeType: 'extra_class',
          note: o.reason,
          overrideId: o.id,
        ));
      }
    }

    out.sort((a, b) => a.startTime.compareTo(b.startTime));
    return out;
  }

  // ─────────────────────────────────────────────────────────────
  // WRITE PATHS (teacher actions) + conflict detection + notify
  // ─────────────────────────────────────────────────────────────

  /// Classes the signed-in teacher may create overrides for.
  Future<Set<String>> myManagedClassIds() async {
    final uid = _db.auth.currentUser?.id;
    if (uid == null) return {};
    try {
      final rows = await _db
          .from('teacher_class_assignments')
          .select('class_id')
          .eq('teacher_id', uid);
      return {
        for (final r in rows as List) r['class_id']?.toString() ?? '',
      }..remove('');
    } catch (_) {
      return {};
    }
  }

  /// Whether the signed-in user may manage the OFFICIAL timetable.
  Future<bool> canManageOfficial() async {
    try {
      final res = await _db.rpc('can_manage_official_timetable');
      return res == true;
    } catch (_) {
      // Pre-migration: fall back to role check (admins only).
      try {
        final uid = _db.auth.currentUser?.id;
        if (uid == null) return false;
        final p = await _db
            .from('profiles')
            .select('role')
            .eq('id', uid)
            .maybeSingle();
        final role = p?['role']?.toString();
        return role == 'admin' || role == 'super_admin';
      } catch (_) {
        return false;
      }
    }
  }

  /// Lightweight conflict check: does the teacher already have another
  /// official class at [startTime] on [dow]? Returns the conflicting subject.
  Future<String?> conflictForTeacher({
    required String teacherId,
    required int dayOfWeek,
    required String startTime,
    String? ignoreEntryId,
  }) async {
    if (startTime.isEmpty) return null;
    try {
      var q = _db
          .from('timetable')
          .select('id, start_time, subject:subjects(name), class:classes(name)')
          .eq('teacher_id', teacherId)
          .eq('day_of_week', dayOfWeek)
          .eq('is_active', true);
      if (ignoreEntryId != null && ignoreEntryId.isNotEmpty) {
        q = q.neq('id', ignoreEntryId);
      }
      for (final r in (await q) as List) {
        final st = _hhmm(r['start_time']?.toString() ?? '');
        if (st.isNotEmpty && st == startTime) {
          final subj = r['subject'];
          final cls = r['class'];
          return '${subj is Map ? subj['name'] : 'class'} '
              '(${cls is Map ? cls['name'] : ''})';
        }
      }
    } catch (_) {}
    return null;
  }

  /// Create an override + ONE notification fan-out to the class students.
  /// Returns the created override id. Throws on failure (UI shows error).
  Future<String> createOverride({
    required String classId,
    required String changeType,
    required DateTime date,
    DateTime? endDate,
    String? timetableEntryId,
    String? subjectId,
    String? originalTeacherId,
    String? substituteTeacherId,
    String? newRoom,
    String? newStartTime,
    String? newEndTime,
    String? note,
    String? reason,
    required String notificationBody,
  }) async {
    final uid = _db.auth.currentUser?.id;
    if (uid == null) throw StateError('Not signed in');

    final row = <String, dynamic>{
      'class_id': classId,
      'change_type': changeType,
      'override_date': dateKey(date),
      'end_date': endDate == null ? null : dateKey(endDate),
      'timetable_entry_id': timetableEntryId,
      'subject_id': subjectId,
      'original_teacher_id': originalTeacherId,
      'substitute_teacher_id': substituteTeacherId,
      'new_room': newRoom,
      'new_start_time': newStartTime,
      'new_end_time': newEndTime,
      'note': note,
      'reason': reason,
      'created_by': uid,
    };

    final res = await _db.from('timetable_overrides').insert(row).select('id').single();
    final id = res['id']?.toString() ?? '';

    // Notify the class's students (single insert of many rows — no dupes).
    try {
      final students = await _db
          .from('students')
          .select('id')
          .eq('class_id', classId);
      final recipients = (students as List)
          .map((r) => r['id']?.toString() ?? '')
          .where((s) => s.isNotEmpty)
          .toList();
      if (recipients.isNotEmpty) {
        await _db.from('notifications').insert(recipients
            .map((rid) => {
                  'user_id': rid,
                  'title': 'Timetable update',
                  'body': notificationBody,
                  'type': 'timetable',
                  'related_id': id,
                  'is_read': false,
                })
            .toList());
      }
    } catch (_) {
      // fan-out best-effort
    }
    return id;
  }

  /// Delete an override (undo). RLS limits to creator/admin.
  Future<bool> deleteOverride(String id) async {
    try {
      await _db.from('timetable_overrides').delete().eq('id', id);
      return true;
    } catch (_) {
      return false;
    }
  }

  /// List today's (or a date's) overrides created by the signed-in teacher —
  /// used for the "undo" affordance.
  Future<List<TimetableOverrideRow>> myOverridesFor(DateTime date) async {
    final uid = _db.auth.currentUser?.id;
    if (uid == null) return const [];
    try {
      final rows = await _db
          .from('timetable_overrides')
          .select(
            'id, class_id, timetable_entry_id, change_type, override_date, end_date, '
            'new_start_time, new_end_time, new_room, note, reason, substitute_teacher_id',
          )
          .eq('created_by', uid)
          .lte('override_date', dateKey(date))
          .or('end_date.is.null,end_date.gte.${dateKey(date)}');
      return (rows as List).map((j) {
        final r = j as Map<String, dynamic>;
        return TimetableOverrideRow(
          id: r['id']?.toString() ?? '',
          classId: r['class_id']?.toString() ?? '',
          timetableEntryId: r['timetable_entry_id']?.toString() ?? '',
          changeType: r['change_type']?.toString() ?? 'note',
          date: r['override_date']?.toString() ?? '',
          endDate: r['end_date']?.toString(),
          newRoom: r['new_room']?.toString(),
          newStart: _hhmm(r['new_start_time']?.toString() ?? ''),
          newEnd: _hhmm(r['new_end_time']?.toString() ?? ''),
          note: r['note']?.toString(),
          reason: r['reason']?.toString(),
          substituteTeacherId: r['substitute_teacher_id']?.toString(),
        );
      }).toList();
    } catch (_) {
      return const [];
    }
  }

  // ─── Official timetable management (authorized users only) ───

  /// Replace/insert official entries in bulk (import confirm or manual edit).
  /// RLS: only can_manage_official_timetable() users may write `timetable`.
  Future<bool> upsertOfficialEntries(List<Map<String, dynamic>> rows) async {
    if (rows.isEmpty) return false;
    try {
      await _db.from('timetable').upsert(rows,
          onConflict: 'class_id,day_of_week,period_order');
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Removes an official timetable entry. Returns true ONLY when a row was
  /// actually removed (count-verified via .select) — a policy-denied delete
  /// must not report success. Permanent removal is admin-only by RLS
  /// (p_timetable_admin); the UI confirms before calling this.
  Future<bool> deleteOfficialEntry(String id) async {
    try {
      final res = await _db.from('timetable').delete().eq('id', id).select('id');
      return (res as List).isNotEmpty;
    } catch (_) {
      return false;
    }
  }

  // ─── helpers ───
  static String _hhmm(String t) {
    if (t.isEmpty || t == 'null') return '';
    final p = t.split(':');
    return p.length >= 2 ? '${p[0].padLeft(2, '0')}:${p[1]}' : t;
  }

  ResolvedSlot _copy(ResolvedSlot s,
      {String? changeType,
      String? note,
      String? room,
      String? originalRoom,
      String? startTime,
      String? endTime,
      String? originalStart,
      String? teacherName,
      String? teacherId,
      String? substituteName,
      String? overrideId}) {
    return ResolvedSlot(
      entryId: s.entryId,
      classId: s.classId,
      className: s.className,
      subjectName: s.subjectName,
      subjectCode: s.subjectCode,
      teacherName: teacherName ?? s.teacherName,
      teacherId: teacherId ?? s.teacherId,
      startTime: startTime ?? s.startTime,
      endTime: endTime ?? s.endTime,
      room: room ?? s.room,
      changeType: changeType ?? s.changeType,
      note: note ?? s.note,
      originalRoom: originalRoom ?? s.originalRoom,
      originalStart: originalStart ?? s.originalStart,
      substituteName: substituteName ?? s.substituteName,
      overrideId: overrideId ?? s.overrideId,
    );
  }
}
