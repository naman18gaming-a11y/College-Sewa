import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../data/models/club.dart' as models;

/// Premium contact & links widget with engaging button styles
class ClubContact extends StatelessWidget {
  final models.ClubContact contact;

  const ClubContact({
    super.key,
    required this.contact,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final links = <_Link>[
      if (contact.email != null)
        _Link(
          icon: Icons.email_rounded,
          label: 'Email Club',
          value: contact.email!,
          color: const Color(0xFF3B82F6),
          onTap: () => _launchUri(Uri.parse('mailto:${contact.email}')),
        ),
      if (contact.whatsapp != null)
        _Link(
          icon: Icons.chat_rounded,
          label: 'Join WhatsApp',
          value: contact.whatsapp!,
          color: const Color(0xFF25D366),
          onTap: () => _launchUri(
            Uri.parse('https://wa.me/${_extractPhone(contact.whatsapp!)}'),
          ),
        ),
      if (contact.instagram != null)
        _Link(
          icon: Icons.camera_alt_rounded,
          label: 'Follow on Instagram',
          value: contact.instagram!,
          color: const Color(0xFFE4405F),
          onTap: () => _launchUri(
            Uri.parse('https://instagram.com/${_extractHandle(contact.instagram!)}'),
          ),
        ),
      if (contact.linkedin != null)
        _Link(
          icon: Icons.business_rounded,
          label: 'Connect on LinkedIn',
          value: contact.linkedin!,
          color: const Color(0xFF0A66C2),
          onTap: () => _launchUri(Uri.parse(_normalizeUrl(contact.linkedin!))),
        ),
      if (contact.website != null)
        _Link(
          icon: Icons.language_rounded,
          label: 'Visit Website',
          value: contact.website!,
          color: const Color(0xFF6366F1),
          onTap: () => _launchUri(Uri.parse(_normalizeUrl(contact.website!))),
        ),
      if (contact.phone != null)
        _Link(
          icon: Icons.phone_rounded,
          label: 'Call Club',
          value: contact.phone!,
          color: const Color(0xFF10B981),
          onTap: () => _launchUri(Uri.parse('tel:${contact.phone}')),
        ),
    ];

    if (links.isEmpty) {
      return Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF1E293B) : Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0),
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.info_outline_rounded,
              size: 20,
              color: isDark ? const Color(0xFF64748B) : const Color(0xFF94A3B8),
            ),
            const SizedBox(width: 10),
            Text(
              'Contact information coming soon',
              style: TextStyle(
                fontSize: 14,
                color: isDark ? const Color(0xFF64748B) : const Color(0xFF94A3B8),
              ),
            ),
          ],
        ),
      );
    }

    return Wrap(
      spacing: 12,
      runSpacing: 12,
      children: links.map((link) => _buildContactButton(link, isDark)).toList(),
    );
  }

  Widget _buildContactButton(_Link link, bool isDark) {
    return Expanded(
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: link.onTap,
          borderRadius: BorderRadius.circular(16),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            decoration: BoxDecoration(
              color: link.color.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: link.color.withValues(alpha: 0.25),
                width: 1,
              ),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                    color: link.color.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(
                    link.icon,
                    size: 18,
                    color: link.color,
                  ),
                ),
                const SizedBox(width: 10),
                Flexible(
                  child: Text(
                    link.label,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: link.color,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Link {
  final IconData icon;
  final String label;
  final String value;
  final Color color;
  final VoidCallback onTap;

  _Link({
    required this.icon,
    required this.label,
    required this.value,
    required this.color,
    required this.onTap,
  });
}

Future<void> _launchUri(Uri uri) async {
  try {
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  } catch (_) {
    // Silently fail - user can copy manually
  }
}

String _extractPhone(String? phone) {
  if (phone == null) return '';
  return phone.replaceAll(RegExp(r'[^\d]'), '');
}

String _extractHandle(String handle) {
  return handle.replaceFirst(RegExp(r'^@'), '');
}

String _normalizeUrl(String url) {
  if (url.startsWith('http')) return url;
  return 'https://$url';
}