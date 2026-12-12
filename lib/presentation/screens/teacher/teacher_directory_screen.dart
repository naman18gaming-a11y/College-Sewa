import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../core/design/design_system.dart';

/// Read-only faculty/office directory for teachers. Reuses the College Sewa
/// directory model so data is shared with Student and Admin portals.
class TeacherDirectoryScreen extends StatefulWidget {
  const TeacherDirectoryScreen({super.key});
  @override
  State<TeacherDirectoryScreen> createState() => _TeacherDirectoryScreenState();
}

class _TeacherDirectoryScreenState extends State<TeacherDirectoryScreen> {
  String _query = '';
  String _filter = 'All';
  bool _loading = true;
  List<Map<String, dynamic>> _dir = const [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final rows = await Supabase.instance.client
          .from('directory')
          .select()
          .eq('is_active', true)
          .order('display_order')
          .order('name');
      if (!mounted) return;
      setState(() {
        _dir = (rows as List)
            .map((r) => Map<String, dynamic>.from(r as Map))
            .toList();
        _loading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    if (_loading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    final dir = _dir
        .map((d) => _DirEntry(
              name: (d['name'] as String?) ?? '',
              department: (d['department'] as String?) ?? '',
              role: (d['role'] as String?) ?? '',
              phone: (d['phone'] as String?) ?? '',
              email: (d['email'] as String?) ?? '',
              office: (d['office'] as String?) ?? '',
            ))
        .toList();
    final filtered = dir
        .where((d) =>
            (_query.isEmpty ||
                d.name.toLowerCase().contains(_query.toLowerCase()) ||
                d.department.toLowerCase().contains(_query.toLowerCase())) &&
            (_filter == 'All' || d.department == _filter))
        .toList();

    final cats = <String>{'All', for (final d in dir) d.department}.toList();

    return Scaffold(
      backgroundColor: isDark ? DS.bgDark : DS.bgLight,
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                TextField(
                  decoration: InputDecoration(
                    hintText: 'Search faculty or department',
                    prefixIcon: const Icon(Icons.search_rounded, size: 18),
                    isDense: true,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                      borderSide: BorderSide(
                          color: isDark ? DS.borderDark : DS.borderLight),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                      borderSide: BorderSide(
                          color: isDark ? DS.borderDark : DS.borderLight),
                    ),
                    fillColor: isDark ? DS.cardDark : Colors.white,
                    filled: true,
                    contentPadding:
                        const EdgeInsets.symmetric(horizontal: 12),
                  ),
                  onChanged: (v) => setState(() => _query = v.trim()),
                ),
                const SizedBox(height: 10),
                SizedBox(
                  height: 32,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: cats.length,
                    separatorBuilder: (_, __) => const SizedBox(width: 6),
                    itemBuilder: (_, i) {
                      final c = cats[i];
                      final sel = c == _filter;
                      return ChoiceChip(
                        label: Text(c),
                        selected: sel,
                        onSelected: (_) => setState(() => _filter = c),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: filtered.isEmpty
                ? DS.emptyState(
                    dark: isDark,
                    icon: Icons.contacts_rounded,
                    title: 'No contacts found',
                    subtitle: 'Try a different search or filter.')
                : ListView.separated(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    itemCount: filtered.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 8),
                    itemBuilder: (_, i) {
                      final d = filtered[i];
                      return DS.card(
                        dark: isDark,
                        padding: const EdgeInsets.all(12),
                        child: Row(children: [
                          CircleAvatar(
                            radius: 18,
                            backgroundColor:
                                DS.secondary.withValues(alpha: 0.15),
                            child: Text(
                              d.name.isNotEmpty
                                  ? d.name[0].toUpperCase()
                                  : '?',
                              style: const TextStyle(
                                  color: DS.secondary,
                                  fontSize: 14,
                                  fontWeight: FontWeight.w800),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(d.name,
                                    style: const TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w800)),
                                const SizedBox(height: 2),
                                Text(
                                    '${d.role.isNotEmpty ? d.role : 'Staff'} • ${d.department}',
                                    style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w500,
                                        color: DS.textMuted)),
                                if (d.office.isNotEmpty) ...[
                                  const SizedBox(height: 2),
                                  Row(children: [
                                    Icon(Icons.location_on_rounded,
                                        size: 11, color: DS.textMuted),
                                    const SizedBox(width: 4),
                                    Text(
                                        '${d.office}',
                                        style: TextStyle(
                                            fontSize: 11,
                                            fontWeight: FontWeight.w500,
                                            color: DS.textMuted)),
                                  ]),
                                ],
                              ],
                            ),
                          ),
                          IconButton(
                            icon: const Icon(Icons.email_outlined, size: 16),
                            color: DS.primary,
                            onPressed: () => _copyEmail(d.email),
                          ),
                        ]),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }

  void _copyEmail(String email) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Email copied: $email')),
    );
  }
}

/// Local view-model hydrated from the `directory` table.
class _DirEntry {
  final String name;
  final String department;
  final String role;
  final String phone;
  final String email;
  final String office;

  const _DirEntry({
    required this.name,
    required this.department,
    required this.role,
    required this.phone,
    required this.email,
    required this.office,
  });
}

