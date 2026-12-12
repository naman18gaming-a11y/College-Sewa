import 'package:flutter/material.dart';

import '../../../../data/models/club.dart' as models;

/// Premium Leadership card widget with modern styling
class ClubLeadership extends StatelessWidget {
  final models.ClubLeadership leadership;

  const ClubLeadership({
    super.key,
    required this.leadership,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Container(
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E293B) : Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0),
          width: 1,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.25 : 0.06),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        children: [
          _LeadershipProfile(
            title: 'Club Head',
            name: leadership.headName,
            studentId: leadership.headStudentId,
            icon: Icons.star_rounded,
            color: const Color(0xFFF59E0B),
            isDark: isDark,
          ),
          _divider(isDark),
          _LeadershipProfile(
            title: 'Vice Head',
            name: leadership.viceHeadName,
            studentId: leadership.viceHeadStudentId,
            icon: Icons.star_outline_rounded,
            color: const Color(0xFF8B5CF6),
            isDark: isDark,
          ),
          _divider(isDark),
          _LeadershipProfile(
            title: 'Student Representative',
            name: leadership.representativeName,
            studentId: leadership.representativeStudentId,
            icon: Icons.person_rounded,
            color: const Color(0xFF3B82F6),
            isDark: isDark,
            isLast: true,
          ),
        ],
      ),
    );
  }

  Widget _divider(bool isDark) {
    return Container(
      height: 1,
      color: isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0),
    );
  }
}

class _LeadershipProfile extends StatelessWidget {
  final String title;
  final String name;
  final String studentId;
  final IconData icon;
  final Color color;
  final bool isDark;
  final bool isLast;

  const _LeadershipProfile({
    required this.title,
    required this.name,
    required this.studentId,
    required this.icon,
    required this.color,
    required this.isDark,
    this.isLast = false,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        borderRadius: isLast 
            ? const BorderRadius.vertical(bottom: Radius.circular(20))
            : null,
      ),
      child: Row(
        children: [
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: color.withValues(alpha: 0.25),
                width: 1,
              ),
            ),
            child: Icon(
              icon,
              color: color,
              size: 26,
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    title,
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                      color: color,
                      letterSpacing: 0.3,
                    ),
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  name,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: isDark ? Colors.white : const Color(0xFF0F172A),
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'ID: $studentId',
                  style: TextStyle(
                    fontSize: 12,
                    color: isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}