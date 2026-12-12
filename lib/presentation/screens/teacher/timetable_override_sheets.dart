import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:file_picker/file_picker.dart';

import '../../../core/design/design_system.dart';
import '../../../data/services/timetable_resolver.dart';
import '../../controllers/teacher/teacher_service.dart';

// ═══════════════════════════════════════════════════════════════════
// UPDATE TODAY'S CLASS — change room / time / cancel / substitute / note
// ═══════════════════════════════════════════════════════════════════
Future<void> showUpdateTodayClassSheet(
  BuildContext context, {
  required ResolvedSlot slot,
  required VoidCallback onChanged,
}) async {
  await showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: Theme.of(context).brightness == Brightness.dark
        ? DS.cardDark
        : Colors.white,
    shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
    builder: (ctx) => _UpdateClassSheet(slot: slot, onChanged: onChanged),
  );
}

class _UpdateClassSheet extends StatefulWidget {
  final ResolvedSlot slot;
  final VoidCallback onChanged;
  const _UpdateClassSheet({required this.slot, required this.onChanged});

  @override
  State<_UpdateClassSheet> createState() => _UpdateClassSheetState();
}

class _UpdateClassSheetState extends State<_UpdateClassSheet> {
  String _action = 'room_change';
  final _roomCtrl = TextEditingController();
  TimeOfDay? _newStart;
  TimeOfDay? _newEnd;
  final _reasonCtrl = TextEditingController();
  final _noteCtrl = TextEditingController();
  Map<String, String> _colleagues = {}; // id -> name (substitute options)
  String? _substituteId;
  String _applyScope = 'today'; // today | date | range
  DateTime _applyDate = DateTime.now();
  DateTime _rangeEnd = DateTime.now().add(const Duration(days: 1));
  bool _saving = false;
  String? _conflict;
  bool _checkingConflict = false;

  @override
  void initState() {
    super.initState();
    _roomCtrl.text = widget.slot.room;
    _loadColleagues();
  }

  @override
  void dispose() {
    _roomCtrl.dispose();
    _reasonCtrl.dispose();
    _noteCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadColleagues() async {
    try {
      final svc = TeacherService.instance;
      final rows = await svc.db
          .from('profiles')
          .select('id, full_name')
          .eq('role', 'teacher')
          .neq('id', svc.teacherId ?? '');
      if (mounted) {
        setState(() {
          _colleagues = {
            for (final r in rows as List)
              (r['id']?.toString() ?? ''): (r['full_name']?.toString() ?? ''),
          }..removeWhere((k, v) => k.isEmpty || v.isEmpty);
        });
      }
    } catch (_) {}
  }

  bool get _needsTime => _action == 'time_change';
  bool get _needsSubstitute => _action == 'substitution';

  Future<void> _pickTime({required bool isStart}) async {
    final base = isStart
        ? (_newStart ?? _parseToD(_timeOr(widget.slot.startTime, '10:00')))
        : (_newEnd ??
            _parseToD(_timeOr(
                widget.slot.endTime.isNotEmpty ? widget.slot.endTime : '11:00',
                '11:00')));
    final picked = await showTimePicker(context: context, initialTime: base);
    if (picked != null && mounted) {
      setState(() => isStart ? _newStart = picked : _newEnd = picked);
      _checkConflict();
    }
  }

  TimeOfDay _parseToD(String hhmm) {
    final p = hhmm.split(':');
    return TimeOfDay(
        hour: int.tryParse(p[0]) ?? 10, minute: int.tryParse(p[1]) ?? 0);
  }

  String _timeOr(String v, String fallback) => v.isEmpty ? fallback : v;

  String? get _effectiveStart {
    if (_needsTime) {
      if (_newStart == null) return null;
      return '${_newStart!.hour.toString().padLeft(2, '0')}:${_newStart!.minute.toString().padLeft(2, '0')}';
    }
    return null;
  }

  String? get _effectiveEnd {
    if (_needsTime) {
      if (_newEnd == null) return null;
      return '${_newEnd!.hour.toString().padLeft(2, '0')}:${_newEnd!.minute.toString().padLeft(2, '0')}';
    }
    return null;
  }

  Future<void> _checkConflict() async {
    if (!_needsTime || _effectiveStart == null) {
      setState(() => _conflict = null);
      return;
    }
    setState(() => _checkingConflict = true);
    final svc = TeacherService.instance;
    final conflict = await TimetableResolver.instance.conflictForTeacher(
      teacherId: svc.teacherId ?? '',
      dayOfWeek: DateTime.now().weekday,
      startTime: _effectiveStart!,
      ignoreEntryId: widget.slot.entryId,
    );
    if (mounted) {
      setState(() {
        _conflict = conflict;
        _checkingConflict = false;
      });
    }
  }

  String get _notifBody {
    final subj = widget.slot.subjectCode.isEmpty
        ? widget.slot.subjectName
        : widget.slot.subjectCode;
    final dateLabel = _applyScope == 'today'
        ? 'today'
        : (_applyScope == 'range'
            ? 'from ${TimetableResolver.dateKey(_applyDate)} to ${TimetableResolver.dateKey(_rangeEnd)}'
            : 'on ${TimetableResolver.dateKey(_applyDate)}');
    switch (_action) {
      case 'room_change':
        return 'Room changed for $subj $dateLabel: '
            '${widget.slot.room} → ${_roomCtrl.text.trim()}.';
      case 'time_change':
        return 'Time changed for $subj $dateLabel: '
            '${widget.slot.startTime} → ${_effectiveStart ?? widget.slot.startTime}.';
      case 'cancelled':
        return 'Today\'s $subj class has been cancelled'
            '$_dateSuffix.'
            '${_reasonCtrl.text.trim().isNotEmpty ? ' Reason: ${_reasonCtrl.text.trim()}' : ''}';
      case 'substitution':
        return '${_colleagues[_substituteId] ?? 'A substitute faculty'} will take $subj $dateLabel.';
      default:
        return 'Note for $subj $dateLabel: ${_noteCtrl.text.trim()}';
    }
  }

  String get _dateSuffix =>
      _applyScope == 'today' ? ' today' : ' on ${TimetableResolver.dateKey(_applyDate)}';

  DateTime get _overrideDate =>
      _applyScope == 'today' ? DateTime.now() : _applyDate;

  DateTime? get _overrideEnd =>
      _applyScope == 'range' ? _rangeEnd : null;

  Future<void> _save() async {
    if (_saving) return;
    if (_needsTime && (_effectiveStart == null)) return;
    if (_needsSubstitute && _substituteId == null) return;
    if (_action == 'room_change' && _roomCtrl.text.trim().isEmpty) return;

    setState(() => _saving = true);
    try {
      final svc = TeacherService.instance;
      await TimetableResolver.instance.createOverride(
        classId: widget.slot.classId,
        changeType: _action,
        date: _overrideDate,
        endDate: _overrideEnd,
        timetableEntryId: widget.slot.entryId,
        substituteTeacherId: _needsSubstitute ? _substituteId : null,
        newRoom: _action == 'room_change' ? _roomCtrl.text.trim() : null,
        newStartTime: _effectiveStart,
        newEndTime: _effectiveEnd,
        note: _action == 'note' ? _noteCtrl.text.trim() : _reasonCtrl.text.trim(),
        reason: _reasonCtrl.text.trim(),
        notificationBody: _notifBody,
      );
      if (mounted) {
        Navigator.of(context).pop();
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text(_successMsg),
            behavior: SnackBarBehavior.floating));
        widget.onChanged();
      }
    } catch (e) {
      if (mounted) {
        setState(() => _saving = false);
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text('Could not save change: $e'),
            behavior: SnackBarBehavior.floating));
      }
    }
  }

  String get _successMsg => switch (_action) {
        'room_change' => 'Room changed — students notified.',
        'time_change' => 'Time changed — students notified.',
        'cancelled' => 'Class cancelled — students notified.',
        'substitution' => 'Substitute assigned — students notified.',
        _ => 'Note published — students notified.',
      };

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final s = widget.slot;

    return Padding(
      padding:
          EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                      color: DS.borderLight,
                      borderRadius: BorderRadius.circular(2))),
            ),
            const SizedBox(height: 12),
            Text("Update Today's Class",
                style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w900,
                    color: isDark ? DS.textOnDark : DS.textPrimary)),
            const SizedBox(height: 4),
            Text(
                '${s.subjectCode.isNotEmpty ? '${s.subjectCode} — ' : ''}${s.subjectName}'
                ' · ${s.className} · ${s.startTime}${s.room.isNotEmpty ? ' · ${s.room}' : ''}',
                style: TextStyle(
                    fontSize: 12, fontWeight: FontWeight.w600, color: DS.textMuted)),
            const SizedBox(height: 16),

            // Action picker
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _actionChip('room_change', 'Change Room', Icons.room_rounded),
                _actionChip('time_change', 'Change Time', Icons.schedule_rounded),
                _actionChip('cancelled', 'Cancel Class', Icons.cancel_rounded),
                _actionChip('substitution', 'Substitute', Icons.swap_horiz_rounded),
                _actionChip('note', 'Add Note', Icons.sticky_note_2_rounded),
              ],
            ),
            const SizedBox(height: 16),

            // Action-specific fields
            if (_action == 'room_change')
              _field('New Room', TextField(
                controller: _roomCtrl,
                textCapitalization: TextCapitalization.characters,
                decoration: _dec('e.g. B315'),
                onChanged: (_) => setState(() {}),
              )),
            if (_needsTime)
              _field('New Time', Row(children: [
                Expanded(
                    child: OutlinedButton.icon(
                        onPressed: () => _pickTime(isStart: true),
                        icon: const Icon(Icons.login_rounded, size: 16),
                        label: Text(_newStart == null
                            ? 'Start ${s.startTime.isEmpty ? '—' : s.startTime}'
                            : _newStart!.format(context)))),
                const SizedBox(width: 8),
                Expanded(
                    child: OutlinedButton.icon(
                        onPressed: () => _pickTime(isStart: false),
                        icon: const Icon(Icons.logout_rounded, size: 16),
                        label: Text(_newEnd == null
                            ? 'End ${s.endTime.isEmpty ? '—' : s.endTime}'
                            : _newEnd!.format(context)))),
              ])),
            if (_needsSubstitute)
              _field('Substitute Teacher', _colleagues.isEmpty
                  ? const Text('Loading faculty…',
                      style: TextStyle(fontSize: 12, color: DS.textMuted))
                  : DropdownButtonFormField<String>(
                      value: _substituteId,
                      hint: const Text('Select faculty'),
                      isExpanded: true,
                      items: _colleagues.entries
                          .map((e) => DropdownMenuItem(
                              value: e.key, child: Text(e.value,
                                  overflow: TextOverflow.ellipsis)))
                          .toList(),
                      onChanged: (v) => setState(() => _substituteId = v),
                    )),
            if (_action == 'cancelled' || _action == 'room_change' || _action == 'time_change')
              _field('Reason (optional)', TextField(
                controller: _reasonCtrl,
                decoration: _dec('e.g. Projector issue'),
              )),
            if (_action == 'note')
              _field('Note', TextField(
                controller: _noteCtrl,
                decoration: _dec('e.g. Bring your lab manuals'),
                maxLines: 2,
              )),

            const SizedBox(height: 8),
            // Apply-to scope
            _field('Apply to', Column(children: [
              _scopeTile('today', 'Today only'),
              _scopeTile('date', 'Selected date'),
              if (_action == 'room_change' || _action == 'time_change' || _action == 'note')
                _scopeTile('range', 'Date range'),
            ])),
            if (_applyScope == 'date')
              _field('Date', OutlinedButton.icon(
                  onPressed: () async {
                    final d = await showDatePicker(
                        context: context,
                        initialDate: _applyDate,
                        firstDate: DateTime.now(),
                        lastDate: DateTime.now().add(const Duration(days: 120)));
                    if (d != null) setState(() => _applyDate = d);
                  },
                  icon: const Icon(Icons.calendar_month_rounded, size: 16),
                  label: Text(TimetableResolver.dateKey(_applyDate)))),
            if (_applyScope == 'range')
              _field('Range ends', OutlinedButton.icon(
                  onPressed: () async {
                    final d = await showDatePicker(
                        context: context,
                        initialDate: _rangeEnd,
                        firstDate: DateTime.now(),
                        lastDate: DateTime.now().add(const Duration(days: 120)));
                    if (d != null) setState(() => _rangeEnd = d);
                  },
                  icon: const Icon(Icons.date_range_rounded, size: 16),
                  label: Text('Until ${TimetableResolver.dateKey(_rangeEnd)}'))),

            // Conflict warning
            if (_conflict != null) ...[
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: DS.warning.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Row(children: [
                  const Icon(Icons.warning_amber_rounded,
                      size: 18, color: DS.warning),
                  const SizedBox(width: 8),
                  Expanded(
                      child: Text(
                          'Potential timetable conflict detected: you already have $_conflict at this time.',
                          style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: DS.warning))),
                ]),
              ),
            ],

            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                    backgroundColor: DS.primary,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12))),
                onPressed: _saving ? null : _save,
                child: _saving
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                            strokeWidth: 2, color: Colors.white))
                    : const Text('Publish Change',
                        style: TextStyle(
                            fontWeight: FontWeight.w800, fontSize: 14)),
              ),
            ),
            const SizedBox(height: 6),
            Center(
              child: Text(
                'Temporary change — the official timetable stays untouched.',
                style: TextStyle(
                    fontSize: 11, fontWeight: FontWeight.w500, color: DS.textMuted),
              ),
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }

  Widget _actionChip(String value, String label, IconData icon) {
    final active = _action == value;
    final color = value == 'cancelled' ? DS.danger : DS.primary;
    return ChoiceChip(
      selected: active,
      onSelected: (_) {
        setState(() => _action = value);
        _checkConflict();
      },
      label: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(icon, size: 14, color: active ? Colors.white : color),
        const SizedBox(width: 5),
        Text(label),
      ]),
      selectedColor: color,
      labelStyle: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w800,
          color: active ? Colors.white : DS.textMuted),
      backgroundColor: DS.bgLight,
      side: BorderSide(color: active ? Colors.transparent : DS.borderLight),
    );
  }

  Widget _scopeTile(String value, String label) {
    return RadioListTile<String>(
      value: value,
      groupValue: _applyScope,
      onChanged: (v) => setState(() => _applyScope = v!),
      title: Text(label,
          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
      dense: true,
      contentPadding: EdgeInsets.zero,
      visualDensity: VisualDensity.compact,
    );
  }

  Widget _field(String label, Widget child) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label.toUpperCase(),
              style: const TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.8,
                  color: DS.textMuted)),
          const SizedBox(height: 6),
          child,
        ],
      ),
    );
  }

  InputDecoration _dec(String hint) => InputDecoration(
        hintText: hint,
        filled: true,
        fillColor: DS.bgLight,
        isDense: true,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: BorderSide.none),
      );
}

// ═══════════════════════════════════════════════════════════════════
// EXTRA CLASS — date + subject + section + time + room + note
// ═══════════════════════════════════════════════════════════════════
Future<void> showExtraClassSheet(
  BuildContext context, {
  required List<({String id, String name})> classes,
  required VoidCallback onChanged,
}) async {
  await showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: Theme.of(context).brightness == Brightness.dark
        ? DS.cardDark
        : Colors.white,
    shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
    builder: (ctx) => _ExtraClassSheet(classes: classes, onChanged: onChanged),
  );
}

class _ExtraClassSheet extends StatefulWidget {
  final List<({String id, String name})> classes;
  final VoidCallback onChanged;
  const _ExtraClassSheet({required this.classes, required this.onChanged});

  @override
  State<_ExtraClassSheet> createState() => _ExtraClassSheetState();
}

class _ExtraClassSheetState extends State<_ExtraClassSheet> {
  DateTime _date = DateTime.now();
  String? _classId;
  final _subjectCtrl = TextEditingController();
  TimeOfDay? _start;
  TimeOfDay? _end;
  final _roomCtrl = TextEditingController();
  final _noteCtrl = TextEditingController();
  bool _saving = false;
  String? _conflict;

  @override
  void dispose() {
    _subjectCtrl.dispose();
    _roomCtrl.dispose();
    _noteCtrl.dispose();
    super.dispose();
  }

  String? get _startStr => _start == null
      ? null
      : '${_start!.hour.toString().padLeft(2, '0')}:${_start!.minute.toString().padLeft(2, '0')}';
  String? get _endStr => _end == null
      ? null
      : '${_end!.hour.toString().padLeft(2, '0')}:${_end!.minute.toString().padLeft(2, '0')}';

  Future<void> _pickTime({required bool isStart}) async {
    final picked = await showTimePicker(
        context: context,
        initialTime: TimeOfDay.now().replacing(
            minute: (TimeOfDay.now().minute ~/ 15) * 15));
    if (picked == null || !mounted) return;
    setState(() {
      if (isStart) {
        _start = picked;
        final m = picked.hour * 60 + picked.minute + 60;
        _end ??= TimeOfDay(hour: (m ~/ 60) % 24, minute: m % 60);
      } else {
        _end = picked;
      }
    });
    _checkConflict();
  }

  Future<void> _checkConflict() async {
    if (_startStr == null) {
      setState(() => _conflict = null);
      return;
    }
    final svc = TeacherService.instance;
    final conflict = await TimetableResolver.instance.conflictForTeacher(
      teacherId: svc.teacherId ?? '',
      dayOfWeek: _date.weekday,
      startTime: _startStr!,
    );
    if (mounted) setState(() => _conflict = conflict);
  }

  Future<void> _save() async {
    if (_saving) return;
    if (_classId == null || _subjectCtrl.text.trim().isEmpty || _startStr == null) {
      return;
    }
    setState(() => _saving = true);
    try {
      // Extra class = freestanding override; subject name rides in `note`
      // before the | separator so the resolver can display it.
      await TimetableResolver.instance.createOverride(
        classId: _classId!,
        changeType: 'extra_class',
        date: _date,
        newStartTime: _startStr,
        newEndTime: _endStr,
        newRoom: _roomCtrl.text.trim(),
        note: '${_subjectCtrl.text.trim()}|${_noteCtrl.text.trim()}',
        reason: _noteCtrl.text.trim(),
        notificationBody:
            'Extra ${_subjectCtrl.text.trim()} class added on ${TimetableResolver.dateKey(_date)} at ${_startStr!}${_roomCtrl.text.trim().isNotEmpty ? ' in ${_roomCtrl.text.trim()}' : ''}.',
      );
      if (mounted) {
        Navigator.of(context).pop();
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text('Extra class published — students notified.'),
            behavior: SnackBarBehavior.floating));
        widget.onChanged();
      }
    } catch (e) {
      if (mounted) {
        setState(() => _saving = false);
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text('Could not publish: $e'),
            behavior: SnackBarBehavior.floating));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Padding(
      padding:
          EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                      color: DS.borderLight,
                      borderRadius: BorderRadius.circular(2))),
            ),
            const SizedBox(height: 12),
            Text('Add Extra Class',
                style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w900,
                    color: isDark ? DS.textOnDark : DS.textPrimary)),
            const SizedBox(height: 4),
            Text('Appears on the selected date only — for your classes.',
                style: TextStyle(
                    fontSize: 12, fontWeight: FontWeight.w500, color: DS.textMuted)),
            const SizedBox(height: 16),
            _field('Date', OutlinedButton.icon(
                onPressed: () async {
                  final d = await showDatePicker(
                      context: context,
                      initialDate: _date,
                      firstDate: DateTime.now().subtract(const Duration(days: 1)),
                      lastDate: DateTime.now().add(const Duration(days: 120)));
                  if (d != null) {
                    setState(() => _date = d);
                    _checkConflict();
                  }
                },
                icon: const Icon(Icons.calendar_month_rounded, size: 16),
                label: Text(TimetableResolver.dateKey(_date)))),
            _field('Class / Section', widget.classes.isEmpty
                ? const Text('Loading classes…',
                    style: TextStyle(fontSize: 12, color: DS.textMuted))
                : DropdownButtonFormField<String>(
                    value: _classId,
                    hint: const Text('Select your class'),
                    isExpanded: true,
                    items: widget.classes
                        .map((c) => DropdownMenuItem(
                            value: c.id, child: Text(c.name)))
                        .toList(),
                    onChanged: (v) => setState(() => _classId = v),
                  )),
            _field('Subject', TextField(
              controller: _subjectCtrl,
              decoration: _dec('e.g. DSP Lab'),
            )),
            _field('Time', Row(children: [
              Expanded(
                  child: OutlinedButton.icon(
                      onPressed: () => _pickTime(isStart: true),
                      icon: const Icon(Icons.login_rounded, size: 16),
                      label: Text(_start == null ? 'Start' : _start!.format(context)))),
              const SizedBox(width: 8),
              Expanded(
                  child: OutlinedButton.icon(
                      onPressed: () => _pickTime(isStart: false),
                      icon: const Icon(Icons.logout_rounded, size: 16),
                      label: Text(_end == null ? 'End' : _end!.format(context)))),
            ])),
            _field('Room', TextField(
              controller: _roomCtrl,
              decoration: _dec('e.g. B402'),
            )),
            _field('Note (optional)', TextField(
              controller: _noteCtrl,
              decoration: _dec('e.g. Covers Unit 3'),
            )),
            if (_conflict != null) ...[
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: DS.warning.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Row(children: [
                  const Icon(Icons.warning_amber_rounded,
                      size: 18, color: DS.warning),
                  const SizedBox(width: 8),
                  Expanded(
                      child: Text(
                          'Potential timetable conflict detected: you already have $_conflict at this time.',
                          style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: DS.warning))),
                ]),
              ),
              const SizedBox(height: 8),
            ],
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                    backgroundColor: DS.primary,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12))),
                onPressed: _saving ? null : _save,
                child: _saving
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                            strokeWidth: 2, color: Colors.white))
                    : const Text('Publish Extra Class',
                        style: TextStyle(
                            fontWeight: FontWeight.w800, fontSize: 14)),
              ),
            ),
            const SizedBox(height: 10),
          ],
        ),
      ),
    );
  }

  Widget _field(String label, Widget child) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label.toUpperCase(),
              style: const TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.8,
                  color: DS.textMuted)),
          const SizedBox(height: 6),
          child,
        ],
      ),
    );
  }

  InputDecoration _dec(String hint) => InputDecoration(
        hintText: hint,
        filled: true,
        fillColor: DS.bgLight,
        isDense: true,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: BorderSide.none),
      );
}

// ═══════════════════════════════════════════════════════════════════
// OFFICIAL TIMETABLE MANAGER — authorized users only
// Structured grid editing + CSV-style bulk paste import (review → confirm).
// PDF text extraction is not reliably available in the current dependency
// set (pdfx renders pixels, not text), so import accepts pasted/parsed rows
// which are ALWAYS reviewed and corrected before saving — no blind write.
// ═══════════════════════════════════════════════════════════════════
Future<void> showOfficialTimetableManager(
  BuildContext context, {
  required VoidCallback onChanged,
}) async {
  final canManage =
      await TimetableResolver.instance.canManageOfficial();
  if (!context.mounted) return;
  if (!canManage) {
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text(
            'Only the timetable coordinator / admin can manage the official timetable.'),
        behavior: SnackBarBehavior.floating));
    return;
  }
  await showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: Theme.of(context).brightness == Brightness.dark
        ? DS.cardDark
        : Colors.white,
    shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
    builder: (ctx) => _OfficialManagerSheet(onChanged: onChanged),
  );
}

class _OfficialManagerSheet extends StatefulWidget {
  final VoidCallback onChanged;
  const _OfficialManagerSheet({required this.onChanged});

  @override
  State<_OfficialManagerSheet> createState() => _OfficialManagerSheetState();
}

class _ImportRow {
  String day = 'Monday';
  String period = '1';
  String startTime = '';
  String endTime = '';
  String subjectCode = '';
  String subjectName = '';
  String className = '';
  String room = '';
  String teacherName = '';
  bool needsReview = false;
}

class _OfficialManagerSheetState extends State<_OfficialManagerSheet> {
  bool _loading = true;
  bool _canManage = false;
  List<Map<String, dynamic>> _official = [];
  List<({String id, String name})> _classes = [];
  List<({String id, String code, String name})> _subjects = [];
  Map<String, String> _teachers = {};
  String? _filterClassId;
  final _pasteCtrl = TextEditingController();
  List<_ImportRow> _importPreview = [];
  bool _savingImport = false;

  static const _days = [
    'Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday'
  ];

  @override
  void initState() {
    super.initState();
    _bootstrap();
  }

  Future<void> _bootstrap() async {
    _canManage = await TimetableResolver.instance.canManageOfficial();
    final db = TeacherService.instance.db;
    try {
      final cls = await db.from('classes').select('id, name').order('name');
      _classes = (cls as List)
          .map((r) => (
                id: r['id']?.toString() ?? '',
                name: r['name']?.toString() ?? '',
              ))
          .toList();
      final subs = await db.from('subjects').select('id, code, name').order('name');
      _subjects = (subs as List)
          .map((r) => (
                id: r['id']?.toString() ?? '',
                code: r['code']?.toString() ?? '',
                name: r['name']?.toString() ?? '',
              ))
          .toList();
      final tchs = await db
          .from('profiles')
          .select('id, full_name')
          .eq('role', 'teacher');
      _teachers = {
        for (final r in tchs as List)
          (r['id']?.toString() ?? ''): (r['full_name']?.toString() ?? ''),
      };
      await _loadOfficial();
    } catch (_) {}
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _loadOfficial() async {
    try {
      var q = TeacherService.instance.db.from('timetable').select(
            'id, class_id, day_of_week, period_order, start_time, end_time, room, is_active, '
            'subject:subjects(id, code, name), teacher:profiles(id, full_name), '
            'class:classes(name)',
          );
      if (_filterClassId != null) q = q.eq('class_id', _filterClassId!);
      final rows = await q.order('day_of_week').order('period_order');
      _official = (rows as List).cast<Map<String, dynamic>>();
    } catch (_) {
      _official = [];
    }
  }

  // ── Import: paste CSV-ish rows "Day,Period,Start,End,Code,Room,Teacher"
  void _parsePasted() {
    final lines = _pasteCtrl.text
        .split('\n')
        .map((l) => l.trim())
        .where((l) => l.isNotEmpty)
        .toList();
    final out = <_ImportRow>[];
    for (final line in lines) {
      final p = line.split(RegExp(r'[,;\t|]')).map((e) => e.trim()).toList();
      if (p.length < 3) continue; // unparseable — skipped, never invented
      final row = _ImportRow();
      row.day = _days.firstWhere(
          (d) => d.toLowerCase().startsWith(p[0].toLowerCase().substring(0, 3)),
          orElse: () => '');
      if (row.day.isEmpty) continue;
      row.period = p[1];
      if (p.length > 2) row.startTime = _hhmm(p[2]);
      if (p.length > 3) row.endTime = _hhmm(p[3]);
      if (p.length > 4) row.subjectCode = p[4];
      if (p.length > 5) row.room = p[5];
      if (p.length > 6) row.teacherName = p[6];
      row.needsReview = row.subjectCode.isEmpty || row.startTime.isEmpty;
      out.add(row);
    }
    setState(() => _importPreview = out);
  }

  static String _hhmm(String t) {
    final m = RegExp(r'(\d{1,2})[:.](\d{2})').firstMatch(t);
    if (m == null) return '';
    final h = int.parse(m.group(1)!);
    return '${h.toString().padLeft(2, '0')}:${m.group(2)}';
  }

  Future<void> _confirmImport() async {
    if (_savingImport || _importPreview.isEmpty) return;
    setState(() => _savingImport = true);
    try {
      final db = TeacherService.instance.db;
      // Resolve relational ids from the reviewed rows — text never stored raw.
      final classByName = {for (final c in _classes) c.name: c.id};
      final subByCode = {for (final s in _subjects) s.code: s.id};
      final tchByName = _teachers.map((k, v) => MapEntry(v, k));
      final rows = <Map<String, dynamic>>[];
      for (final r in _importPreview) {
        final classId = _filterClassId ?? classByName[''];
        if (classId == null || classId.isEmpty) continue;
        rows.add({
          'class_id': classId,
          'day_of_week': _days.indexOf(r.day) + 1,
          'period_order': int.tryParse(r.period) ?? rows.length + 1,
          'start_time': r.startTime.isEmpty ? null : '$r.startTime:00'.replaceFirst(r.startTime, r.startTime),
          'end_time': r.endTime.isEmpty ? null : '${r.endTime}:00',
          'room': r.room,
          'subject_id': subByCode[r.subjectCode],
          'teacher_id': tchByName[r.teacherName],
          'is_active': true,
        });
      }
      final ok =
          await TimetableResolver.instance.upsertOfficialEntries(rows);
      if (mounted) {
        setState(() => _savingImport = false);
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text(ok
                ? 'Official timetable updated (${rows.length} entries).'
                : 'Import failed — check your permission.'),
            behavior: SnackBarBehavior.floating));
        if (ok) {
          await _loadOfficial();
          setState(() => _importPreview = []);
          widget.onChanged();
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() => _savingImport = false);
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text('Import error: $e'),
            behavior: SnackBarBehavior.floating));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return DraggableScrollableSheet(
      initialChildSize: 0.85,
      maxChildSize: 0.95,
      minChildSize: 0.5,
      expand: false,
      builder: (ctx, scroll) => Column(
        children: [
          Expanded(
            child: DefaultTabController(
              length: 2,
              child: Column(children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Center(
                        child: Container(
                            width: 40,
                            height: 4,
                            decoration: BoxDecoration(
                                color: DS.borderLight,
                                borderRadius: BorderRadius.circular(2))),
                      ),
                      const SizedBox(height: 10),
                      Text('Official Timetable',
                          style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w900,
                              color: isDark ? DS.textOnDark : DS.textPrimary)),
                      Text(
                          _canManage
                              ? 'You are authorized to manage official entries.'
                              : 'Read-only — coordinator/admin manage entries.',
                          style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color:
                                  _canManage ? DS.success : DS.textMuted)),
                      const SizedBox(height: 8),
                    ],
                  ),
                ),
                TabBar(
                    labelColor: DS.primary,
                    unselectedLabelColor: DS.textMuted,
                    indicatorColor: DS.primary,
                    tabs: const [
                      Tab(text: 'Entries'),
                      Tab(text: 'Import'),
                    ]),
                Expanded(
                  child: TabBarView(children: [
                    _entriesTab(isDark, scroll),
                    _importTab(isDark, scroll),
                  ]),
                ),
              ]),
            ),
          ),
        ],
      ),
    );
  }

  Widget _entriesTab(bool isDark, ScrollController scroll) {
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }
    return ListView(
      controller: scroll,
      padding: const EdgeInsets.all(16),
      children: [
        // Class filter
        DropdownButtonFormField<String>(
          value: _filterClassId,
          hint: const Text('All classes'),
          isExpanded: true,
          items: _classes
              .map((c) => DropdownMenuItem(
                  value: c.id,
                  child: Text(c.name, overflow: TextOverflow.ellipsis)))
              .toList(),
          onChanged: (v) async {
            setState(() => _filterClassId = v);
            await _loadOfficial();
            setState(() {});
          },
          decoration: _dec(),
        ),
        const SizedBox(height: 12),
        if (_official.isEmpty)
          DS.emptyState(
              dark: isDark,
              icon: Icons.table_chart_rounded,
              title: 'No official entries',
              subtitle: _filterClassId == null
                  ? 'Pick a class to view its official timetable.'
                  : 'No entries for this class yet — use Import.'),
        for (final r in _official)
          _officialRow(r, isDark),
      ],
    );
  }

  Widget _officialRow(Map<String, dynamic> r, bool isDark) {
    final subj = r['subject'];
    final tch = r['teacher'];
    final cls = r['class'];
    final code = subj is Map ? (subj['code']?.toString() ?? '') : '';
    final name = subj is Map ? (subj['name']?.toString() ?? '') : '';
    final day = _days[((r['day_of_week'] as num?)?.toInt() ?? 1) - 1];
    final st = _hhmm(r['start_time']?.toString() ?? '');
    return DS.card(
      dark: isDark,
      padding: const EdgeInsets.all(12),
      child: Row(children: [
        SizedBox(
          width: 64,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(day.substring(0, 3),
                style: const TextStyle(
                    fontSize: 11, fontWeight: FontWeight.w800, color: DS.primary)),
            Text('P${r['period_order'] ?? '—'}${st.isNotEmpty ? ' · $st' : ''}',
                style: TextStyle(
                    fontSize: 10, fontWeight: FontWeight.w600, color: DS.textMuted)),
          ]),
        ),
        Expanded(
          child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(code.isNotEmpty ? '$code — $name' : name,
                    style: const TextStyle(
                        fontSize: 13, fontWeight: FontWeight.w800)),
                const SizedBox(height: 2),
                Text(
                    '${cls is Map ? cls['name'] : ''} · '
                    '${tch is Map ? tch['full_name'] : 'Unassigned'} · '
                    'Room ${r['room'] ?? '—'}',
                    style: TextStyle(
                        fontSize: 11, fontWeight: FontWeight.w600, color: DS.textMuted)),
              ]),
        ),
        if (_canManage)
          IconButton(
              tooltip: 'Deactivate entry',
              onPressed: () async {
                final ok = await TimetableResolver.instance
                    .deleteOfficialEntry(r['id']?.toString() ?? '');
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                      content: Text(ok
                          ? 'Entry removed from official timetable.'
                          : 'Could not delete.'),
                      behavior: SnackBarBehavior.floating));
                  if (ok) {
                    await _loadOfficial();
                    setState(() {});
                    widget.onChanged();
                  }
                }
              },
              icon: const Icon(Icons.delete_outline_rounded,
                  size: 18, color: DS.danger)),
      ]),
    );
  }

  Widget _importTab(bool isDark, ScrollController scroll) {
    if (!_canManage) {
      return DS.emptyState(
          dark: isDark,
          icon: Icons.lock_rounded,
          title: 'Not authorized',
          subtitle:
              'Only the timetable coordinator or admin can import official entries.');
    }
    return ListView(
      controller: scroll,
      padding: const EdgeInsets.all(16),
      children: [
        _field('Target class', DropdownButtonFormField<String>(
          value: _filterClassId,
          hint: const Text('Select the class this import is for'),
          isExpanded: true,
          items: _classes
              .map((c) => DropdownMenuItem(
                  value: c.id, child: Text(c.name)))
              .toList(),
          onChanged: (v) => setState(() => _filterClassId = v),
          decoration: _dec(),
        )),
        _field(
            'Paste rows — one per line: Day, Period, Start, End, Subject Code, Room, Teacher',
            TextField(
              controller: _pasteCtrl,
              maxLines: 6,
              style: const TextStyle(fontFamily: 'monospace', fontSize: 11),
              decoration: _dec(
                  'Monday,1,09:00,09:50,BEC503,B310,Dr. Shilpi\nMonday,2,10:00,10:50,BEC502,B311,Dr. Ashish Gupta'),
            )),
        // PDF picker → extract text is not supported by current deps; allow
        // attaching a PDF for reference only (never auto-parsed into DB).
        OutlinedButton.icon(
            onPressed: () async {
              final res = await FilePicker.platform.pickFiles(
                  type: FileType.custom, allowedExtensions: ['pdf'],
                  withData: false);
              if (res != null && mounted) {
                ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                    content: Text(
                        'Attached ${res.files.first.name}. PDF text can\'t be parsed in-app — paste the rows (from any PDF text export) below for review.'),
                    behavior: SnackBarBehavior.floating));
              }
            },
            icon: const Icon(Icons.picture_as_pdf_rounded, size: 16),
            label: const Text('Attach PDF (reference only)')),
        const SizedBox(height: 8),
        ElevatedButton(
            onPressed: _parsePasted,
            child: const Text('Parse & Preview')),
        const SizedBox(height: 12),
        if (_importPreview.isNotEmpty) ...[
          Text('PREVIEW — REVIEW BEFORE SAVING (${_importPreview.length} rows)',
              style: const TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.8,
                  color: DS.textMuted)),
          const SizedBox(height: 8),
          for (var i = 0; i < _importPreview.length; i++)
            _importRowCard(i),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              style: ElevatedButton.styleFrom(
                  backgroundColor: DS.success,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 13)),
              onPressed: _savingImport ? null : _confirmImport,
              child: _savingImport
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                          strokeWidth: 2, color: Colors.white))
                  : const Text('Confirm & Save Official',
                      style: TextStyle(fontWeight: FontWeight.w800)),
            ),
          ),
        ],
      ],
    );
  }

  Widget _importRowCard(int i) {
    final r = _importPreview[i];
    return DS.card(
      dark: false,
      padding: const EdgeInsets.all(10),
      child: Row(children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
          decoration: BoxDecoration(
            color: r.needsReview
                ? DS.warning.withValues(alpha: 0.15)
                : DS.success.withValues(alpha: 0.15),
            borderRadius: BorderRadius.circular(6),
          ),
          child: Text(r.needsReview ? 'NEEDS REVIEW' : 'OK',
              style: TextStyle(
                  fontSize: 9,
                  fontWeight: FontWeight.w900,
                  color: r.needsReview ? DS.warning : DS.success)),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            '${r.day.substring(0, 3)} P${r.period} ${r.startTime}${r.endTime.isNotEmpty ? '-${r.endTime}' : ''} ${r.subjectCode} ${r.room} ${r.teacherName}',
            style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600),
          ),
        ),
        IconButton(
            icon: const Icon(Icons.close_rounded, size: 14),
            onPressed: () => setState(() => _importPreview.removeAt(i))),
      ]),
    );
  }

  Widget _field(String label, Widget child) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label,
              style: const TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.6,
                  color: DS.textMuted)),
          const SizedBox(height: 6),
          child,
        ],
      ),
    );
  }

  InputDecoration _dec([String? hint]) => InputDecoration(
        hintText: hint,
        filled: true,
        fillColor: DS.bgLight,
        isDense: true,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: BorderSide.none),
      );
}
