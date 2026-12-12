import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../app/theme.dart';
import '../../core/utils/extensions.dart';
import '../../data/services/directory_service.dart';

class SearchResultsScreen extends StatefulWidget {
  const SearchResultsScreen({super.key});

  @override
  State<SearchResultsScreen> createState() => _SearchResultsScreenState();
}

class _SearchResultsScreenState extends State<SearchResultsScreen> {
  final _searchController = TextEditingController();
  Map<String, List<dynamic>> _results = {'faculty': [], 'departments': [], 'offices': []};
  final _service = DirectoryService.instance;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _search(String q) {
    setState(() => _results = _service.search(q));
  }

  @override
  Widget build(BuildContext context) {
    final isDark = context.isDark;
    final bgColor = isDark ? AppColors.surfaceDark : AppColors.surface;
    final cardColor = isDark ? AppColors.cardDark : Colors.white;

    return Scaffold(
      backgroundColor: bgColor,
      appBar: AppBar(
        backgroundColor: bgColor, elevation: 0,
        title: TextField(
          controller: _searchController,
          autofocus: true,
          onChanged: _search,
          decoration: const InputDecoration(
            hintText: 'Search faculty, office, department...',
            border: InputBorder.none,
          ),
        ),
        leading: IconButton(icon: const Icon(Icons.arrow_back), onPressed: () => Get.back()),
      ),
      body: _searchController.text.isEmpty
          ? _buildSuggestions(isDark, cardColor)
          : _buildResults(isDark, cardColor),
    );
  }

  Widget _buildSuggestions(bool isDark, Color cardColor) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.search, size: 64, color: isDark ? Colors.white24 : Colors.grey[300]),
            const SizedBox(height: 16),
            Text('Search College Directory', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: isDark ? Colors.white70 : Colors.black54)),
            const SizedBox(height: 8),
            Text('Search by faculty name, department, office, room number, or subject.', textAlign: TextAlign.center, style: TextStyle(fontSize: 13, color: isDark ? Colors.white54 : Colors.black45)),
            const SizedBox(height: 16),
            Wrap(
              alignment: WrapAlignment.center,
              spacing: 8,
              children: ['Dr Sharma', 'ECE', 'Exam Cell', 'E-204', 'Library'].map((s) => ActionChip(
                label: Text(s),
                onPressed: () {
                  _searchController.text = s;
                  _search(s);
                },
              )).toList(),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildResults(bool isDark, Color cardColor) {
    final total = (_results['faculty'] as List).length + (_results['departments'] as List).length + (_results['offices'] as List).length;
    if (total == 0) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.search_off, size: 64, color: isDark ? Colors.white24 : Colors.grey[300]),
            const SizedBox(height: 16),
            Text('No results found', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: isDark ? Colors.white70 : Colors.black54)),
            const SizedBox(height: 8),
            Text('Try a different keyword', style: TextStyle(fontSize: 13, color: isDark ? Colors.white54 : Colors.black45)),
          ],
        ),
      );
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Text('$total results for "${_searchController.text}"', style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
          ),
          if ((_results['faculty'] as List).isNotEmpty) ...[
            _section('Faculty', isDark),
            for (final f in _results['faculty'] as List) _facultyTile(f, cardColor, isDark),
            const SizedBox(height: 16),
          ],
          if ((_results['departments'] as List).isNotEmpty) ...[
            _section('Departments', isDark),
            for (final d in _results['departments'] as List) _deptTile(d, cardColor, isDark),
            const SizedBox(height: 16),
          ],
          if ((_results['offices'] as List).isNotEmpty) ...[
            _section('Offices', isDark),
            for (final o in _results['offices'] as List) _officeTile(o, cardColor, isDark),
          ],
        ],
      ),
    );
  }

  Widget _section(String label, bool isDark) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8, top: 4),
      child: Text(label, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: isDark ? Colors.white60 : Colors.black54, letterSpacing: 0.5)),
    );
  }

  Widget _facultyTile(dynamic f, Color cardColor, bool isDark) {
    return Card(
      color: cardColor, margin: const EdgeInsets.only(bottom: 8),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: ListTile(
        leading: CircleAvatar(backgroundColor: AppColors.primary.withValues(alpha: 0.12), child: Icon(Icons.person, color: AppColors.primary)),
        title: Text(f.name, style: const TextStyle(fontWeight: FontWeight.w700)),
        subtitle: Text('${f.designation} • Room ${f.room}'),
        trailing: const Icon(Icons.chevron_right),
        onTap: () {
          _service.addToRecent('faculty', f.id);
          Get.toNamed('/directory/faculty/profile', arguments: f.id);
        },
      ),
    );
  }

  Widget _deptTile(dynamic d, Color cardColor, bool isDark) {
    return Card(
      color: cardColor, margin: const EdgeInsets.only(bottom: 8),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: ListTile(
        leading: Container(width: 40, height: 40, decoration: BoxDecoration(color: AppColors.accentPrimary.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(8)), child: Center(child: Text(d.shortName, style: const TextStyle(color: AppColors.accentPrimary, fontWeight: FontWeight.w800, fontSize: 11)))),
        title: Text(d.name, style: const TextStyle(fontWeight: FontWeight.w700)),
        subtitle: Text('Block ${d.building} • Room ${d.room}'),
        trailing: const Icon(Icons.chevron_right),
        onTap: () {
          _service.addToRecent('department', d.id);
          Get.toNamed('/directory/department/profile', arguments: d.id);
        },
      ),
    );
  }

  Widget _officeTile(dynamic o, Color cardColor, bool isDark) {
    return Card(
      color: cardColor, margin: const EdgeInsets.only(bottom: 8),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: ListTile(
        leading: Container(width: 40, height: 40, decoration: BoxDecoration(color: AppColors.success.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(8)), child: Icon(Icons.location_on_rounded, color: AppColors.success)),
        title: Text(o.name, style: const TextStyle(fontWeight: FontWeight.w700)),
        subtitle: Text('${o.category} • Room ${o.room}'),
        trailing: const Icon(Icons.chevron_right),
        onTap: () {
          _service.addToRecent('office', o.id);
          Get.toNamed('/directory/office/profile', arguments: o.id);
        },
      ),
    );
  }
}
