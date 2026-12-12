import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../app/theme.dart';
import '../../../core/utils/extensions.dart';
import '../../../data/models/seating_plan.dart';
import '../../../data/services/seat_assignment_service.dart';
import '../../../data/services/seat_parser.dart';
import '../../../data/services/seating_plan_service.dart';
import '../../../presentation/screens/pdf_viewer_screen.dart';
import 'seat_extraction_bridge.dart';

/// TEACHER SEAT EXTRACTION — turns the uploaded seating-plan PDF into
/// verified structured seats (room + seat number + roll number per student).
///
/// Flow: [SeatingPlanFull] with a storage_path → download through the
/// teacher's own session → pdf.js (window.sewaExtractPdfText) extracts text
/// → [parseSeatingPlanText] builds ParsedSeat rows → teacher verifies
/// (search / room filter / invalid-row flags / remove row) → confirm →
/// SeatAssignmentService.saveVerifiedSeats.
class SeatExtractionSheet {
  SeatExtractionSheet._();

  static Future<void> show(BuildContext context, SeatingPlanFull plan) {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _ExtractionBody(plan: plan),
    );
  }
}

class _ExtractionBody extends StatefulWidget {
  final SeatingPlanFull plan;
  const _ExtractionBody({required this.plan});

  @override
  State<_ExtractionBody> createState() => _ExtractionBodyState();
}

class _ExtractionBodyState extends State<_ExtractionBody> {
  bool _extracting = true;
  String? _error;
  SeatParseResult? _result;
  final Set<int> _removed = {}; // indexes of rows the teacher rejected
  String _search = '';
  String? _roomFilter;
  bool _saving = false;
  int? _savedCount;

  @override
  void initState() {
    super.initState();
    _extract();
  }

  Future<void> _extract() async {
    setState(() {
      _extracting = true;
      _error = null;
      _removed.clear();
      _savedCount = null;
    });
    try {
      final client = Supabase.instance.client;
      final bytes = await client.storage
          .from(SeatingPlanService.bucket)
          .download(widget.plan.storagePath!);
      final pages = await _jsExtract(Uint8List.fromList(bytes));
      if (!mounted) return;
      if (pages.isEmpty) {
        setState(() {
          _extracting = false;
          _error =
              'No text could be extracted from this PDF. It may be a scanned image — seat extraction needs a text-based PDF.';
        });
        return;
      }
      final result = parseSeatingPlanText(pages);
      if (!mounted) return;
      setState(() {
        _extracting = false;
        _result = result;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _extracting = false;
        _error = 'Extraction failed. Please try again.';
      });
    }
  }

  /// Bridge to window.sewaExtractPdfText (web) via the conditional-import
  /// bridge; UnsupportedError on native surfaces as the scan-PDF guidance.
  Future<List<String>> _jsExtract(Uint8List bytes) => extractPdfText(bytes);

  @override
  Widget build(BuildContext context) {
    final isDark = context.isDark;
    final bg = isDark ? AppColors.surfaceDark : Colors.white;
    final plan = widget.plan;

    return SizedBox(
      height: MediaQuery.of(context).size.height * 0.9,
      child: Container(
        decoration: BoxDecoration(
          color: bg,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        ),
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.grey.withValues(alpha: 0.4),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 14),
            Text('Extract Seats — ${plan.title}',
                style: const TextStyle(
                    fontSize: 17, fontWeight: FontWeight.w800)),
            const SizedBox(height: 4),
            Text(
                'Verify every seat below before saving. Students will see these as their seat.',
                style: TextStyle(
                    fontSize: 12,
                    color: isDark ? Colors.white60 : Colors.black54)),
            const SizedBox(height: 14),

            Expanded(
              child: _extracting
                  ? const Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          CircularProgressIndicator(),
                          SizedBox(height: 14),
                          Text('Reading the PDF and extracting seats…',
                              style: TextStyle(fontSize: 13)),
                        ],
                      ),
                    )
                  : _error != null
                      ? Center(
                          child: Padding(
                            padding: const EdgeInsets.all(24),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(Icons.image_not_supported_rounded,
                                    size: 44, color: Colors.black26),
                                const SizedBox(height: 12),
                                Text(_error!,
                                    textAlign: TextAlign.center,
                                    style: const TextStyle(
                                        fontSize: 13.5, height: 1.5)),
                                const SizedBox(height: 16),
                                Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    OutlinedButton.icon(
                                      onPressed: _extract,
                                      icon: const Icon(Icons.refresh_rounded,
                                          size: 16),
                                      label: const Text('Retry'),
                                    ),
                                    const SizedBox(width: 10),
                                    OutlinedButton.icon(
                                      onPressed: () => Get.to(() =>
                                          PdfViewerScreen(
                                            bucket:
                                                SeatingPlanService.bucket,
                                            pathOrUrl:
                                                plan.storagePath!,
                                            title: plan.title,
                                          )),
                                      icon: const Icon(
                                          Icons.picture_as_pdf_rounded,
                                          size: 16),
                                      label: const Text('Open PDF'),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        )
                      : _buildVerifyList(isDark),
            ),

            // Footer actions
            if (_result != null && !_extracting) ...[
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: _saving
                          ? null
                          : () => Navigator.of(context).pop(),
                      child: const Text('Cancel'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: _saving ? null : _save,
                      icon: _saving
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(
                                  strokeWidth: 2.2, color: Colors.white))
                          : const Icon(Icons.check_circle_rounded, size: 18),
                      label: Text(_savedCount != null
                          ? 'Saved $_savedCount seats ✓'
                          : 'Save ${_keptSeats.length} Verified Seats'),
                      style: FilledButton.styleFrom(
                          backgroundColor: AppColors.success),
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  List<ParsedSeat> get _keptSeats {
    final r = _result;
    if (r == null) return const [];
    final out = <ParsedSeat>[];
    for (var i = 0; i < r.seats.length; i++) {
      if (_removed.contains(i)) continue;
      final s = r.seats[i];
      if (_roomFilter != null && s.room != _roomFilter) continue;
      if (_search.isNotEmpty &&
          !s.rollNumber.contains(_search) &&
          !s.seatNumber.contains(_search)) {
        continue;
      }
      out.add(s);
    }
    return out;
  }

  Widget _buildVerifyList(bool isDark) {
    final r = _result!;
    final allKept = r.seats.length - _removed.length;
    return Column(
      children: [
        // Summary strip
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: AppColors.success.withValues(alpha: 0.08),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppColors.success.withValues(alpha: 0.25)),
          ),
          child: Wrap(
            spacing: 14,
            runSpacing: 6,
            children: [
              _chip('${r.rooms.length} rooms'),
              _chip('$allKept seats found'),
              _chip('${r.validSeatCount} look valid'),
              if (r.examDate != null) _chip(r.examDate!),
              if (r.shift != null) _chip(r.shift!),
            ],
          ),
        ),
        const SizedBox(height: 10),

        // Filters
        Row(
          children: [
            Expanded(
              child: TextField(
                onChanged: (v) => setState(() => _search = v.trim()),
                decoration: const InputDecoration(
                  isDense: true,
                  hintText: 'Search roll or seat no…',
                  prefixIcon: Icon(Icons.search, size: 20),
                  border: OutlineInputBorder(),
                ),
              ),
            ),
            const SizedBox(width: 8),
            DropdownButton<String>(
              value: _roomFilter,
              underline: const SizedBox.shrink(),
              hint: const Text('All rooms'),
              items: [
                const DropdownMenuItem(value: null, child: Text('All rooms')),
                ...r.rooms.map((rm) =>
                    DropdownMenuItem(value: rm, child: Text(rm))),
              ],
              onChanged: (v) => setState(() => _roomFilter = v),
            ),
          ],
        ),
        const SizedBox(height: 8),

        // Rows
        Expanded(
          child: _keptSeats.isEmpty
              ? Center(
                  child: Text(
                    _search.isEmpty
                        ? 'No seats recognized in this PDF.'
                        : 'No seats match "$_search".',
                    style: const TextStyle(fontSize: 13, color: Colors.black45),
                  ),
                )
              : ListView.builder(
                  itemCount: _keptSeats.length,
                  itemBuilder: (ctx, i) {
                    final s = _keptSeats[i];
                    final originalIdx = r.seats.indexOf(s);
                    final invalid = !s.looksValid;
                    return ListTile(
                      dense: true,
                      leading: CircleAvatar(
                        radius: 16,
                        backgroundColor: invalid
                            ? AppColors.accentWarningDark.withValues(alpha: 0.15)
                            : AppColors.accentPrimary.withValues(alpha: 0.12),
                        child: Text(
                          s.seatNumber,
                          style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                              color: invalid
                                  ? AppColors.accentWarningDark
                                  : AppColors.accentPrimary),
                        ),
                      ),
                      title: Text(s.rollNumber,
                          style: const TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700)),
                      subtitle: Text(
                          'Room ${s.room}${s.program != null ? ' • ${s.program}' : ''}',
                          style: const TextStyle(fontSize: 11.5)),
                      trailing: IconButton(
                        tooltip: 'Remove this row',
                        icon: Icon(Icons.close_rounded,
                            size: 18,
                            color: Colors.red.withValues(alpha: 0.7)),
                        onPressed: () =>
                            setState(() => _removed.add(originalIdx)),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }

  Widget _chip(String text) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.6),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(text,
          style: const TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
              color: Colors.black87)),
    );
  }

  Future<void> _save() async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      final n = await SeatAssignmentService.instance
          .saveVerifiedSeats(planId: widget.plan.id, seats: _keptSeats);
      if (!mounted) return;
      setState(() {
        _savedCount = n;
        _saving = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text('$n seats saved — students can now search their roll number.'),
        backgroundColor: AppColors.success,
      ));
      Future.delayed(const Duration(milliseconds: 900), () {
        if (mounted) Navigator.of(context).pop();
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('Could not save seats. Please try again.'),
        backgroundColor: Colors.red,
      ));
    }
  }
}

