import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../app/theme.dart';
import '../../core/utils/extensions.dart';
import '../../data/models/seating_plan.dart';
import '../../data/services/auth_service_supabase.dart';
import '../../data/services/seat_assignment_service.dart';
import '../../data/services/seating_plan_service.dart';
import 'pdf_viewer_screen.dart';

/// Student-facing seating plan — REAL data from `seating_plans` (RLS:
/// students only ever see published plans). Shows the current plan with
/// in-app PDF viewing + Open Externally, previous plans, and the verified
/// MY SEAT layer (`seating_assignments`): the logged-in student's roll
/// number is looked up automatically, with manual roll search as fallback.
class SeatingPlanScreen extends StatefulWidget {
  const SeatingPlanScreen({super.key});

  @override
  State<SeatingPlanScreen> createState() => _SeatingPlanScreenState();
}

class _SeatingPlanScreenState extends State<SeatingPlanScreen> {
  final _service = SeatingPlanService.instance;

  bool _loading = true;
  String? _error;
  List<SeatingPlanFull> _published = const [];

  // MY SEAT (verified extraction layer)
  SeatRecord? _mySeat;
  String? _myRoll;
  String? _seatPlanId; // plan whose assignments were last queried

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final all = await _service.getPlans();
      // Students (and this screen) only care about published plans.
      final published = all.where((p) => p.isPublished).toList()
        ..sort((a, b) {
          final pa = a.publishedAt ?? a.createdAt;
          final pb = b.publishedAt ?? b.createdAt;
          return pb.compareTo(pa);
        });
      if (!mounted) return;
      setState(() {
        _published = published;
        _loading = false;
      });
      // MY SEAT: resolve automatically for the signed-in student.
      if (published.isNotEmpty) {
        await _resolveMySeat(published.first);
      }
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = 'Unable to load the seating plan. Please try again.';
      });
    }
  }

  /// Look up the signed-in student's seat in [plan] by their roll number.
  Future<void> _resolveMySeat(SeatingPlanFull plan) async {
    final roll = AuthService.instance.currentUser?.rollNumber.trim() ?? '';
    if (roll.isEmpty) return;
    final seat = await SeatAssignmentService.instance
        .findSeat(planId: plan.id, rollNumber: roll);
    if (!mounted) return;
    setState(() {
      _mySeat = seat;
      _myRoll = roll;
      _seatPlanId = plan.id;
    });
  }

  /// Manual roll search (shared device / roll not auto-matched).
  Future<void> _searchSeatManually() async {
    final current = _published.isNotEmpty ? _published.first : null;
    if (current == null) return;
    final controller = TextEditingController(text: _myRoll ?? '');
    final roll = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Find My Seat'),
        content: TextField(
          controller: controller,
          autofocus: true,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(
            labelText: 'Roll Number',
            hintText: 'e.g. 2400970310115',
            prefixIcon: Icon(Icons.badge_rounded),
          ),
          onSubmitted: (v) => Navigator.of(ctx).pop(v.trim()),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Cancel')),
          FilledButton(
              onPressed: () => Navigator.of(ctx).pop(controller.text.trim()),
              child: const Text('Search')),
        ],
      ),
    );
    if (roll == null || roll.isEmpty || !mounted) return;
    final seat = await SeatAssignmentService.instance
        .findSeat(planId: current.id, rollNumber: roll);
    if (!mounted) return;
    setState(() {
      _mySeat = seat;
      _myRoll = roll;
      _seatPlanId = current.id;
    });
    if (seat == null) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text('No seat found for roll $roll in this seating plan.'),
      ));
    }
  }

  /// Room seat map — every verified seat in my room, mine highlighted.
  Future<void> _openRoomMap() async {
    final seat = _mySeat;
    final planId = _seatPlanId;
    if (seat == null || planId == null) return;
    final seats = await SeatAssignmentService.instance
        .seatsForRoom(planId: planId, room: seat.room);
    if (!mounted) return;
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (_) => _RoomMapSheet(
          room: seat.room, seats: seats, mySeatNumber: seat.seatNumber),
    );
  }

  void _openPdf(SeatingPlanFull plan) {
    if (!plan.hasFile) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('No PDF attached to this seating plan.')));
      return;
    }
    Get.to(() => PdfViewerScreen(
          bucket: SeatingPlanService.bucket,
          pathOrUrl: plan.storagePath!,
          title: plan.title,
        ));
  }

  @override
  Widget build(BuildContext context) {
    final isDark = context.isDark;
    final bg = isDark ? AppColors.surfaceDark : AppColors.surface;
    final card = isDark ? AppColors.cardDark : Colors.white;
    final sub = isDark ? Colors.white60 : Colors.black54;

    return Scaffold(
      backgroundColor: bg,
      appBar: AppBar(
        backgroundColor: bg,
        elevation: 0,
        title: const Text('🪑 Seating Plan',
            style: TextStyle(fontWeight: FontWeight.w800)),
        leading: IconButton(
            icon: const Icon(Icons.arrow_back), onPressed: () => Get.back()),
      ),
      body: _loading
          ? _Skel(isDark: isDark)
          : _error != null
              ? _Err(message: _error!, onRetry: _load)
              : RefreshIndicator(
                  onRefresh: _load,
                  child: ListView(
                    padding: const EdgeInsets.all(16),
                    children: [
                      if (_published.isEmpty)
                        _Empty(isDark: isDark)
                      else
                        ..._buildPlanSections(card, sub, isDark),
                    ],
                  ),
                ),
    );
  }

  List<Widget> _buildPlanSections(Color card, Color sub, bool isDark) {
    final current = _published.first;
    final previous = _published.skip(1).toList();

    return [
      // Current plan card
      Container(
        width: double.infinity,
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
              colors: [Color(0xFF1A2130), Color(0xFF151A21)]),
          border: Border.all(
              color: AppColors.accentPrimary.withValues(alpha: 0.18)),
          borderRadius: BorderRadius.circular(18),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.22),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: const Text('CURRENT',
                      style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w900,
                          color: Colors.white,
                          letterSpacing: 0.8)),
                ),
                const Spacer(),
                Text('v${current.versionNumber}',
                    style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                        color: Colors.white.withValues(alpha: 0.85))),
              ],
            ),
            const SizedBox(height: 12),
            Text(current.title,
                style: const TextStyle(
                    color: Colors.white,
                    fontSize: 20,
                    fontWeight: FontWeight.w900)),
            if (current.examType != null) ...[
              const SizedBox(height: 4),
              Text(current.examType!,
                  style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.85),
                      fontSize: 13,
                      fontWeight: FontWeight.w600)),
            ],
            const SizedBox(height: 12),
            _infoRow('Class', current.className ?? 'All Students'),
            if (current.examDate != null)
              _infoRow('Exam Date', _fmt(current.examDate!)),
            if (current.examTime != null && current.examTime!.isNotEmpty)
              _infoRow('Time', current.examTime!),
            _infoRow('Published', _fmt(current.publishedAt ?? current.createdAt)),
          ],
        ),
      ),
      const SizedBox(height: 14),

      // Actions
      Row(
        children: [
          Expanded(
            child: FilledButton.icon(
              onPressed: () => _openPdf(current),
              icon: const Icon(Icons.menu_book_rounded, size: 18),
              label: const Text('View in App',
                  style: TextStyle(fontWeight: FontWeight.w800)),
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.primary,
                minimumSize: const Size(0, 46),
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: OutlinedButton.icon(
              onPressed: () => _openPdf(current), // viewer's ⋮ → Open Externally
              icon: const Icon(Icons.open_in_new_rounded, size: 18),
              label: const Text('Open Externally',
                  style: TextStyle(fontWeight: FontWeight.w800)),
              style: OutlinedButton.styleFrom(
                minimumSize: const Size(0, 46),
              ),
            ),
          ),
        ],
      ),

      if (current.description != null && current.description!.isNotEmpty) ...[
        const SizedBox(height: 14),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: card,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
                color: isDark ? Colors.white10 : const Color(0xFFE2E8F0)),
          ),
          child: Text(current.description!,
              style: TextStyle(fontSize: 13, color: sub)),
        ),
      ],

      // ── MY SEAT (verified extraction layer) ────────────────────────────
      const SizedBox(height: 24),
      _MySeatCard(
        seat: _mySeat,
        roll: _myRoll,
        isDark: isDark,
        card: card,
        onSearch: _searchSeatManually,
        onRoomMap: _openRoomMap,
      ),

      // Previous plans
      if (previous.isNotEmpty) ...[
        const SizedBox(height: 24),
        const Text('PREVIOUS PLANS',
            style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.8,
                color: Colors.black45)),
        const SizedBox(height: 10),
        ...previous.map((p) => Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: _PastTile(plan: p, isDark: isDark, card: card, onOpen: _openPdf),
            )),
      ],
    ];
  }

  Widget _infoRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 92,
            child: Text(label,
                style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: Colors.white.withValues(alpha: 0.72))),
          ),
          Expanded(
            child: Text(value,
                style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: Colors.white)),
          ),
        ],
      ),
    );
  }

  static String _fmt(DateTime d) {
    const m = ['Jan','Feb','Mar','Apr','May','Jun','Jul','Aug','Sep','Oct','Nov','Dec'];
    return '${d.day} ${m[d.month - 1]} ${d.year}';
  }
}

class _PastTile extends StatelessWidget {
  final SeatingPlanFull plan;
  final bool isDark;
  final Color card;
  final void Function(SeatingPlanFull) onOpen;

  const _PastTile({
    required this.plan,
    required this.isDark,
    required this.card,
    required this.onOpen,
  });

  @override
  Widget build(BuildContext context) {
    final sub = isDark ? Colors.white60 : Colors.black54;
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      decoration: BoxDecoration(
        color: card,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
            color: isDark ? Colors.white10 : const Color(0xFFE2E8F0)),
      ),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: AppColors.primary.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Icon(Icons.history_rounded,
                color: AppColors.primary, size: 20),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(plan.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                        color: isDark ? Colors.white : const Color(0xFF0F172A))),
                Text(
                  'v${plan.versionNumber}  •  ${plan.className ?? 'All Students'}'
                  '${plan.publishedAt != null ? '  •  ${_SeatingPlanScreenState._fmt(plan.publishedAt!)}' : ''}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 12, color: sub),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Open',
            icon: const Icon(Icons.chevron_right_rounded),
            onPressed: () => onOpen(plan),
          ),
        ],
      ),
    );
  }
}

class _Empty extends StatelessWidget {
  final bool isDark;
  const _Empty({required this.isDark});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 60),
      child: Column(
        children: [
          Icon(Icons.event_seat_rounded,
              size: 64, color: isDark ? Colors.white24 : Colors.grey[300]),
          const SizedBox(height: 16),
          Text('Seating plan has not been published yet',
              textAlign: TextAlign.center,
              style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: isDark ? Colors.white70 : Colors.black54)),
          const SizedBox(height: 8),
          Text('When the college publishes an exam seating plan,\nit will appear here.',
              textAlign: TextAlign.center,
              style: TextStyle(
                  fontSize: 13,
                  color: isDark ? Colors.white54 : Colors.black45)),
        ],
      ),
    );
  }
}

class _Err extends StatelessWidget {
  final String message;
  final Future<void> Function() onRetry;
  const _Err({required this.message, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.cloud_off_rounded, size: 44, color: Colors.black26),
            const SizedBox(height: 12),
            Text(message,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 14, color: Colors.black54)),
            const SizedBox(height: 16),
            OutlinedButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh_rounded, size: 16),
              label: const Text('Try Again'),
            ),
          ],
        ),
      ),
    );
  }
}

class _Skel extends StatelessWidget {
  final bool isDark;
  const _Skel({required this.isDark});

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        _box(230),
        const SizedBox(height: 14),
        Row(children: [
          Expanded(child: _box(46)),
          const SizedBox(width: 10),
          Expanded(child: _box(46)),
        ]),
      ],
    );
  }

  Widget _box(double h) => Container(
        width: double.infinity,
        height: h,
        decoration: BoxDecoration(
          color: Colors.grey.withValues(alpha: 0.15),
          borderRadius: BorderRadius.circular(18),
        ),
      );
}

// ═══════════════════════════════════════════════════════════════════════
// MY SEAT — verified structured seat (seating_assignments layer)
// ═══════════════════════════════════════════════════════════════════════

class _MySeatCard extends StatelessWidget {
  final SeatRecord? seat;
  final String? roll;
  final bool isDark;
  final Color card;
  final Future<void> Function() onSearch;
  final Future<void> Function() onRoomMap;

  const _MySeatCard({
    required this.seat,
    required this.roll,
    required this.isDark,
    required this.card,
    required this.onSearch,
    required this.onRoomMap,
  });

  @override
  Widget build(BuildContext context) {
    final border = isDark ? Colors.white10 : const Color(0xFFE2E8F0);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: card,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: border),
      ),
      child: seat == null
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(children: [
                  Icon(Icons.event_seat_rounded,
                      size: 20,
                      color: isDark ? Colors.white54 : Colors.black45),
                  const SizedBox(width: 8),
                  Text('MY SEAT',
                      style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.8,
                          color:
                              isDark ? Colors.white54 : Colors.black45)),
                ]),
                const SizedBox(height: 8),
                Text(
                  roll == null
                      ? 'Sign in to see your assigned seat.'
                      : 'No seat assigned for roll $roll yet. Your seat appears here once the teacher extracts the seating plan.',
                  style: TextStyle(
                      fontSize: 13,
                      height: 1.4,
                      color: isDark ? Colors.white70 : Colors.black54),
                ),
                const SizedBox(height: 10),
                TextButton.icon(
                  onPressed: () => onSearch(),
                  icon: const Icon(Icons.search_rounded, size: 16),
                  label: const Text('Search by roll number'),
                ),
              ],
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: AppColors.success.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(Icons.event_seat_rounded,
                        color: AppColors.success, size: 22),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('YOUR SEAT — Room ${seat!.room}',
                              style: const TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w800)),
                          if (seat!.block != null &&
                              seat!.block!.isNotEmpty)
                            Text(seat!.block!,
                                style: TextStyle(
                                    fontSize: 11.5,
                                    color: isDark
                                        ? Colors.white60
                                        : Colors.black45)),
                        ]),
                  ),
                ]),
                const SizedBox(height: 12),
                Row(children: [
                  Expanded(
                      child: _seatStat('Roll No.', seat!.rollNumber)),
                  Expanded(child: _seatStat('Seat No.', seat!.seatNumber)),
                ]),
                const SizedBox(height: 10),
                Row(children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => onRoomMap(),
                      icon: const Icon(Icons.grid_view_rounded, size: 16),
                      label: const Text('Room Map'),
                      style: OutlinedButton.styleFrom(
                          minimumSize: const Size(0, 38)),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => onSearch(),
                      icon: const Icon(Icons.swap_horiz_rounded, size: 16),
                      label: const Text('Other Roll'),
                      style: OutlinedButton.styleFrom(
                          minimumSize: const Size(0, 38)),
                    ),
                  ),
                ]),
              ],
            ),
    );
  }

  Widget _seatStat(String label, String value) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: (isDark ? Colors.white : Colors.black)
            .withValues(alpha: 0.04),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label,
              style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.6,
                  color: isDark ? Colors.white54 : Colors.black45)),
          const SizedBox(height: 3),
          Text(value,
              style: const TextStyle(
                  fontSize: 16, fontWeight: FontWeight.w900)),
        ],
      ),
    );
  }
}

/// Every verified seat in the student's room — own seat highlighted.
class _RoomMapSheet extends StatelessWidget {
  final String room;
  final List<SeatRecord> seats;
  final String mySeatNumber;

  const _RoomMapSheet({
    required this.room,
    required this.seats,
    required this.mySeatNumber,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      height: MediaQuery.of(context).size.height * 0.75,
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: Column(
        children: [
          const SizedBox(height: 14),
          Container(
            width: 40,
            height: 4,
            decoration: BoxDecoration(
              color: Colors.grey.withValues(alpha: 0.4),
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(height: 14),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Row(children: [
              Text('Room $room — All Seats',
                  style: const TextStyle(
                      fontSize: 17, fontWeight: FontWeight.w800)),
              const Spacer(),
              Text('${seats.length} seats',
                  style: TextStyle(
                      fontSize: 12.5, color: Colors.black45)),
            ]),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: GridView.builder(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
              gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                maxCrossAxisExtent: 110,
                childAspectRatio: 1.5,
                crossAxisSpacing: 8,
                mainAxisSpacing: 8,
              ),
              itemCount: seats.length,
              itemBuilder: (ctx, i) {
                final s = seats[i];
                final mine = s.seatNumber == mySeatNumber;
                return Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: mine
                        ? AppColors.success.withValues(alpha: 0.14)
                        : AppColors.primary.withValues(alpha: 0.05),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: mine
                          ? AppColors.success
                          : AppColors.primary.withValues(alpha: 0.2),
                      width: mine ? 1.6 : 1,
                    ),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text('#${s.seatNumber}',
                          style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w900,
                              color: mine
                                  ? AppColors.success
                                  : AppColors.primary)),
                      const SizedBox(height: 2),
                      Text(s.rollNumber,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                              fontSize: 9.5, color: Colors.black54)),
                    ],
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
