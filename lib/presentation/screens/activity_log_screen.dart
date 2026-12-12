import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../app/theme.dart';
import '../../core/utils/extensions.dart';
import '../../data/models/admin_models.dart';
import '../../data/services/admin_service.dart';

/// Full activity log viewer (admin-only).
class ActivityLogScreen extends StatefulWidget {
  const ActivityLogScreen({super.key});

  @override
  State<ActivityLogScreen> createState() => _ActivityLogScreenState();
}

class _ActivityLogScreenState extends State<ActivityLogScreen> {
  final _service = AdminService.instance;
  List<ActivityLogEntry> _logs = [];
  bool _loading = true;
  String _filter = 'all';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final logs = await _service.getRecentActivity(limit: 100);
    if (mounted) setState(() { _logs = logs; _loading = false; });
  }

  List<ActivityLogEntry> get _filtered {
    if (_filter == 'all') return _logs;
    return _logs.where((l) => l.module.toLowerCase() == _filter).toList();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = context.isDark;
    final bgColor = isDark ? AppColors.surfaceDark : AppColors.surface;
    final cardColor = isDark ? AppColors.cardDark : Colors.white;

    final modules = _logs.map((l) => l.module).toSet().toList()..sort();

    return Scaffold(
      backgroundColor: bgColor,
      appBar: AppBar(
        backgroundColor: bgColor, elevation: 0,
        title: const Text('🔐 Activity Logs', style: TextStyle(fontWeight: FontWeight.w800)),
        leading: IconButton(icon: const Icon(Icons.arrow_back), onPressed: () => Get.back()),
      ),
      body: Column(
        children: [
          // Filter chips
          SizedBox(
            height: 44,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              children: [
                _chip('All (${_logs.length})', 'all'),
                ...modules.map((m) => Padding(padding: const EdgeInsets.only(left: 6), child: _chip(m, m))),
              ],
            ),
          ),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : _filtered.isEmpty
                    ? _empty(isDark)
                    : RefreshIndicator(
                        onRefresh: _load,
                        child: ListView.builder(
                          padding: const EdgeInsets.all(16),
                          itemCount: _filtered.length,
                          itemBuilder: (ctx, i) {
                            final entry = _filtered[i];
                            return _logTile(entry, cardColor, isDark);
                          },
                        ),
                      ),
          ),
        ],
      ),
    );
  }

  Widget _chip(String label, String value) {
    final selected = _filter == value;
    return ChoiceChip(
      label: Text(label, style: const TextStyle(fontSize: 12)),
      selected: selected,
      onSelected: (_) => setState(() => _filter = value),
      selectedColor: AppColors.accentPrimary,
    );
  }

  Widget _empty(bool isDark) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.history_rounded, size: 64, color: isDark ? Colors.white24 : Colors.grey[300]),
          const SizedBox(height: 16),
          Text('No activity yet', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: isDark ? Colors.white70 : Colors.black54)),
        ],
      ),
    );
  }

  Widget _logTile(ActivityLogEntry e, Color cardColor, bool isDark) {
    IconData icon;
    Color color;
    switch (e.module.toLowerCase()) {
      case 'seating plan': icon = Icons.event_seat_rounded; color = AppColors.success; break;
      case 'assignments': icon = Icons.assignment_rounded; color = AppColors.danger; break;
      case 'circulars': icon = Icons.campaign_rounded; color = AppColors.accentWarningDark; break;
      case 'attendance': icon = Icons.check_circle_rounded; color = const Color(0xFF00BCD4); break;
      case 'notes': icon = Icons.menu_book_rounded; color = AppColors.accentPurple; break;
      case 'helpdesk': icon = Icons.support_agent_rounded; color = AppColors.danger; break;
      case 'teachers': icon = Icons.person_rounded; color = const Color(0xFF7B2FF7); break;
      case 'students': icon = Icons.school_rounded; color = AppColors.primary; break;
      default: icon = Icons.info_rounded; color = AppColors.primary;
    }

    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      color: cardColor,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 40, height: 40,
              decoration: BoxDecoration(color: color.withValues(alpha: 0.12), shape: BoxShape.circle),
              child: Icon(icon, color: color, size: 18),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(e.action, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 2),
                  Row(
                    children: [
                      Icon(Icons.person_outline, size: 12, color: isDark ? Colors.white54 : Colors.black54),
                      const SizedBox(width: 2),
                      Text(e.userName, style: TextStyle(fontSize: 11, color: isDark ? Colors.white60 : Colors.black54)),
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                        decoration: BoxDecoration(
                          color: color.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text(e.userRole, style: TextStyle(fontSize: 9, fontWeight: FontWeight.w700, color: color)),
                      ),
                      const SizedBox(width: 6),
                      Text('• ${e.module}', style: TextStyle(fontSize: 11, color: isDark ? Colors.white60 : Colors.black54)),
                    ],
                  ),
                ],
              ),
            ),
            Text(_format(e.timestamp), textAlign: TextAlign.right, style: const TextStyle(fontSize: 10, color: Colors.black38)),
          ],
        ),
      ),
    );
  }

  String _format(DateTime dt) {
    final h = dt.hour.toString().padLeft(2, '0');
    final m = dt.minute.toString().padLeft(2, '0');
    return '${dt.day}/${dt.month} $h:$m';
  }
}
