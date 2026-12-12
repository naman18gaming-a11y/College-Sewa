import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:pdfx/pdfx.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import '../widgets/pdf_raster_pager.dart';
import 'image_viewer_screen.dart';

/// College Sewa in-app PDF viewer.
///
/// Real page rendering (pdfx): page scrolling, page X/Y indicator, zoom
/// controls + pinch zoom, previous/next page, fullscreen, loading/error/retry,
/// and a ⋮ menu with Open Externally. Works on web (vendored pdf.js worker
/// at web/pdfjs/), Android, iOS, Windows, macOS, Linux.
///
/// Pass either a bucket+storage path (private buckets are downloaded through
/// the user's own session — no URL sharing), or a direct https URL.
class PdfViewerScreen extends StatefulWidget {
  final String? bucket;
  final String pathOrUrl;
  final String title;

  const PdfViewerScreen({
    super.key,
    this.bucket,
    required this.pathOrUrl,
    required this.title,
  });

  @override
  State<PdfViewerScreen> createState() => _PdfViewerScreenState();
}

class _PdfViewerScreenState extends State<PdfViewerScreen> {
  PdfDocument? _doc;
  final GlobalKey<PdfRasterPagerState> _pagerKey = GlobalKey();
  bool _loading = true;
  String? _error;
  int _pages = 0;
  int _currentPage = 1;
  bool _fullscreen = false;

  /// A [pathOrUrl] whose first segment names a real bucket
  /// ('attachments/…', 'submissions/…', …) is self-describing: the bucket
  /// from the path wins over the constructor's [bucket]. This is how the
  /// teacher's reviewed copy ('attachments/{uid}/reviewed/…') opens even
  /// though callers pass bucket: 'submissions' for legacy reasons.
  static const _knownBuckets = {
    'attachments', 'submissions', 'notes-files', 'circulars',
    'profile-photos', 'admit-cards',
  };

  (String, String) _resolveBucketAndPath() {
    final p = widget.pathOrUrl;
    if (!p.startsWith('http')) {
      final firstSlash = p.indexOf('/');
      if (firstSlash > 0) {
        final maybeBucket = p.substring(0, firstSlash);
        if (_knownBuckets.contains(maybeBucket)) {
          return (maybeBucket, p.substring(firstSlash + 1));
        }
      }
    }
    return (widget.bucket ?? 'attachments', p);
  }

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    // Drop any previous document before retrying.
    _doc = null;
    if (mounted) {
      setState(() {
        _loading = true;
        _error = null;
        _pages = 0;
        _currentPage = 1;
      });
    }
    try {
      Uint8List bytes;
      if (widget.pathOrUrl.startsWith('http')) {
        // Legacy rows may hold a signed/public URL — fetch it.
        final resp = await http.get(Uri.parse(widget.pathOrUrl));
        if (resp.statusCode != 200 || resp.bodyBytes.isEmpty) {
          throw Exception('HTTP ${resp.statusCode}');
        }
        bytes = resp.bodyBytes;
      } else {
        // Private bucket: download through the user's own session
        // (RLS-checked). No signed URL is shared or persisted.
        final (bucket, path) = _resolveBucketAndPath();
        bytes = await Supabase.instance.client.storage
            .from(bucket)
            .download(path);
      }

      // Safety net: if the bytes are actually a PNG/JPEG (a mislabeled or
      // extension-less upload), route to the image viewer instead of failing
      // PDF parsing with a generic error.
      if (_looksLikeImage(bytes)) {
        if (!mounted) return;
        Navigator.of(context, rootNavigator: true).pushReplacement(
          MaterialPageRoute(
            fullscreenDialog: true,
            builder: (_) => ImageViewerScreen(bytes: bytes),
          ),
        );
        return;
      }

      final doc = await PdfDocument.openData(bytes);
      if (!mounted) {
        await doc.close();
        return;
      }
      _doc = doc;
      setState(() {
        _pages = doc.pagesCount;
        _loading = false;
      });
    } on StorageException catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = (e.statusCode == '404' || e.statusCode == '400')
            ? 'This file no longer exists.'
            : 'You do not have access to this file.';
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error =
            'Unable to open this file. It may be missing, corrupted, or in an unsupported format.';
      });
    }
  }

  /// Magic-byte sniffing: PNG (89 50 4E 47), JPEG (FF D8 FF). Guards against
  /// notes uploaded with a wrong/missing extension being rendered as PDF.
  static bool _looksLikeImage(Uint8List b) {
    if (b.length < 4) return false;
    if (b[0] == 0x89 && b[1] == 0x50 && b[2] == 0x4E && b[3] == 0x47) {
      return true; // PNG
    }
    if (b[0] == 0xFF && b[1] == 0xD8 && b[2] == 0xFF) return true; // JPEG
    return false;
  }

  Future<void> _openExternally() async {
    try {
      if (widget.pathOrUrl.startsWith('http')) {
        await launchUrl(Uri.parse(widget.pathOrUrl),
            webOnlyWindowName: '_blank',
            mode: LaunchMode.externalApplication);
        return;
      }
      final (bucket, path) = _resolveBucketAndPath();
      final url = await Supabase.instance.client.storage
          .from(bucket)
          .createSignedUrl(path, 3600);
      await launchUrl(Uri.parse(url),
          webOnlyWindowName: '_blank', mode: LaunchMode.externalApplication);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text('Unable to open this file externally.')));
      }
    }
  }

  @override
  void dispose() {
    _doc?.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = isDark ? const Color(0xFF0A0E1A) : const Color(0xFFF1F5F9);

    return Scaffold(
      backgroundColor: bg,
      appBar: _fullscreen
          ? null
          : AppBar(
              backgroundColor: isDark ? const Color(0xFF0A0E1A) : Colors.white,
              surfaceTintColor: Colors.transparent,
              elevation: 0.5,
              leading: IconButton(
                icon: const Icon(Icons.arrow_back),
                onPressed: () => Navigator.of(context).maybePop(),
              ),
              title: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(widget.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          fontSize: 14, fontWeight: FontWeight.w800)),
                  if (_pages > 0)
                    Text('Page $_currentPage / $_pages',
                        style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w500,
                            color: isDark ? Colors.white54 : Colors.black45)),
                ],
              ),
              actions: [
                IconButton(
                  tooltip: _fullscreen ? 'Exit fullscreen' : 'Fullscreen',
                  icon: Icon(_fullscreen
                      ? Icons.fullscreen_exit_rounded
                      : Icons.fullscreen_rounded),
                  onPressed: () => setState(() => _fullscreen = !_fullscreen),
                ),
                PopupMenuButton<String>(
                  tooltip: 'More',
                  onSelected: (v) {
                    if (v == 'external') _openExternally();
                  },
                  itemBuilder: (_) => const [
                    PopupMenuItem(
                        value: 'external',
                        child: ListTile(
                          contentPadding: EdgeInsets.zero,
                          dense: true,
                          visualDensity: VisualDensity.compact,
                          leading: Icon(Icons.open_in_new_rounded, size: 20),
                          title: Text('Open Externally',
                              style: TextStyle(fontSize: 13.5)),
                        )),
                  ],
                ),
              ],
            ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? _ErrorView(message: _error!, onRetry: _load)
              : _doc == null
                  ? const SizedBox.shrink()
                  : PdfRasterPager(
                      key: _pagerKey,
                      document: _doc!,
                      pageCount: _pages,
                      onPageChanged: (page) {
                        if (mounted) setState(() => _currentPage = page);
                      },
                    ),
      floatingActionButton: (_pages > 1 && !_fullscreen && _error == null)
          ? Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                _PageFab(
                  icon: Icons.chevron_left_rounded,
                  onTap: _currentPage > 1
                      ? () => _pagerKey.currentState?.jumpTo(_currentPage - 1)
                      : null,
                ),
                const SizedBox(width: 8),
                _PageFab(
                  icon: Icons.chevron_right_rounded,
                  onTap: _currentPage < _pages
                      ? () => _pagerKey.currentState?.jumpTo(_currentPage + 1)
                      : null,
                ),
              ]),
            )
          : null,
    );
  }
}

class _PageFab extends StatelessWidget {
  final IconData icon;
  final VoidCallback? onTap;
  const _PageFab({required this.icon, this.onTap});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 44,
      height: 44,
      child: FloatingActionButton(
        heroTag: null,
        elevation: 2,
        backgroundColor: Theme.of(context).brightness == Brightness.dark
            ? const Color(0xFF1B2337)
            : Colors.white,
        foregroundColor: Theme.of(context).brightness == Brightness.dark
            ? Colors.white
            : const Color(0xFF0F172A),
        shape: const CircleBorder(),
        onPressed: onTap,
        child: Icon(icon, size: 26),
      ),
    );
  }
}

class _ErrorView extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;
  const _ErrorView({required this.message, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Icon(Icons.error_outline_rounded,
              size: 48,
              color:
                  Theme.of(context).colorScheme.error.withValues(alpha: 0.7)),
          const SizedBox(height: 14),
          Text('Unable to open this file',
              style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: isDark ? Colors.white : const Color(0xFF0F172A))),
          const SizedBox(height: 6),
          Text(message,
              textAlign: TextAlign.center,
              style: TextStyle(
                  fontSize: 13, color: isDark ? Colors.white60 : Colors.black54)),
          const SizedBox(height: 20),
          OutlinedButton.icon(
            onPressed: onRetry,
            icon: const Icon(Icons.refresh_rounded, size: 16),
            label: const Text('Retry'),
          ),
        ]),
      ),
    );
  }
}
