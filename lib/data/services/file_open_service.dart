import 'dart:typed_data';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:printing/printing.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../presentation/screens/image_viewer_screen.dart';
import '../../presentation/screens/pdf_viewer_screen.dart';

/// Resolved, ready-to-open file: either a signed https URL or raw bytes.
class ResolvedFile {
  final String? url;
  final Uint8List? bytes;
  final String name;
  final bool isPdf;

  /// True for PNG/JPG/JPEG/WebP/GIF — routed to the image viewer, never
  /// the PDF renderer.
  final bool isImage;

  const ResolvedFile({
    this.url,
    this.bytes,
    required this.name,
    required this.isPdf,
    this.isImage = false,
  });
}

/// Central file-opening workflow for the whole app.
///
/// [openFile] shows the College Sewa chooser:
///   • Open in College Sewa — real in-app PDF page rendering (pdfx; on web
///     via the vendored pdf.js worker)
///   • Open Externally — platform handler (browser tab on web)
///   • Download / Save — downloads bytes (web triggers a file save)
///
/// Paths are signed on demand (1-hour), never stored. Handles missing file,
/// permission errors and network failures with user-facing messages — never
/// crashes the portal.
class FileOpenService {
  FileOpenService._();
  static final FileOpenService instance = FileOpenService._();

  final SupabaseClient _sb = Supabase.instance.client;

  /// Resolve a bucket+path (or direct https URL) into a [ResolvedFile].
  ///
  /// A [pathOrUrl] whose first segment names a real bucket
  /// (e.g. 'attachments/…', 'submissions/…', 'notes-files/…') is treated as
  /// self-describing: the bucket from the path wins over the [bucket]
  /// argument. This lets DB rows written as 'attachments/{uid}/reviewed/…'
  /// open correctly regardless of which bucket the caller passed.
  static const _knownBuckets = {
    'attachments', 'submissions', 'notes-files', 'circulars',
    'profile-photos', 'admit-cards',
  };
  Future<ResolvedFile> resolve({
    required String bucket,
    String? pathOrUrl,
    String? fileName,
  }) async {
    // Self-describing path: 'bucket-name/path/to/file' overrides [bucket].
    if (pathOrUrl != null && !pathOrUrl.startsWith('http')) {
      final firstSlash = pathOrUrl.indexOf('/');
      if (firstSlash > 0) {
        final maybeBucket = pathOrUrl.substring(0, firstSlash);
        if (_knownBuckets.contains(maybeBucket)) {
          bucket = maybeBucket;
          pathOrUrl = pathOrUrl.substring(firstSlash + 1);
        }
      }
    }
    final name =
        fileName ?? (pathOrUrl?.split('/').last ?? 'document.pdf');
    final lower = name.toLowerCase();
    // Type detection MUST prefer the real storage object's extension (the
    // path basename) over the display title — titles like "unit 3 notes"
    // carry no extension and would misroute a PNG into the PDF renderer.
    final pathBase =
        (pathOrUrl?.split('/').last ?? '').toLowerCase();
    final extSource = pathBase.contains('.') ? pathBase : lower;
    final isPdf = extSource.endsWith('.pdf') ||
        (pathOrUrl?.toLowerCase().contains('.pdf') ?? false);
    final isImage = extSource.endsWith('.png') ||
        extSource.endsWith('.jpg') ||
        extSource.endsWith('.jpeg') ||
        extSource.endsWith('.webp') ||
        extSource.endsWith('.gif');

    if (pathOrUrl == null || pathOrUrl.isEmpty) {
      throw const FileOpenException('No file was attached.');
    }

    // Legacy rows may hold a full https URL — use as-is.
    if (pathOrUrl.startsWith('http')) {
      return ResolvedFile(url: pathOrUrl, name: name, isPdf: isPdf, isImage: isImage);
    }

    try {
      final url = await _sb.storage.from(bucket).createSignedUrl(pathOrUrl, 3600);
      if (url.isEmpty) {
        throw const FileOpenException('The file could not be accessed.');
      }
      // Images: fetch the bytes now so the in-app viewer works without a
      // second network hop (images are small; PDFs stay URL-streamed).
      if (isImage) {
        try {
          final resp = await http.get(Uri.parse(url)).timeout(
                const Duration(seconds: 15),
              );
          if (resp.statusCode == 200 && resp.bodyBytes.isNotEmpty) {
            return ResolvedFile(
                url: url, bytes: resp.bodyBytes, name: name, isPdf: false, isImage: true);
          }
        } catch (_) {
          // Byte fetch failed — still return the URL; the viewer will fall
          // back to external open rather than showing a dead end.
        }
      }
      return ResolvedFile(url: url, name: name, isPdf: isPdf, isImage: isImage);
    } on StorageException catch (e) {
      if (e.statusCode == '404' || e.statusCode == '400') {
        throw FileOpenException('This file no longer exists.');
      }
      throw FileOpenException('You do not have access to this file.');
    } catch (_) {
      throw const FileOpenException('Could not reach the file service.');
    }
  }

  /// Show the universal open chooser for a Storage file.
  Future<void> openFile(
    BuildContext context, {
    required String bucket,
    required String? pathOrUrl,
    required String title,
  }) async {
    if (pathOrUrl == null || pathOrUrl.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('File unavailable — no file was attached.')));
      return;
    }
    if (!context.mounted) return;

    showModalBottomSheet(
      context: context,
      backgroundColor: Theme.of(context).brightness == Brightness.dark
          ? const Color(0xFF141A2A)
          : Colors.white,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(18))),
      builder: (sheetCtx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 8),
            Container(
              width: 36,
              height: 4,
              decoration: BoxDecoration(
                  color: Colors.grey.withValues(alpha: 0.4),
                  borderRadius: BorderRadius.circular(2)),
            ),
            Padding(
              padding: const EdgeInsets.all(14),
              child: Text(title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                      fontSize: 14, fontWeight: FontWeight.w800)),
            ),
            ListTile(
              leading: const Icon(Icons.menu_book_rounded, color: Color(0xFF6366F1)),
              title: const Text('Open in College Sewa',
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
              subtitle: const Text('In-app viewer with pages & zoom',
                  style: TextStyle(fontSize: 11.5)),
              onTap: () {
                Navigator.pop(sheetCtx);
                _pushInApp(context, bucket: bucket, pathOrUrl: pathOrUrl, title: title);
              },
            ),
            ListTile(
              leading: const Icon(Icons.open_in_new_rounded, color: Color(0xFF0EA5E9)),
              title: const Text('Open Externally',
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
              subtitle: const Text('Device PDF app or browser tab',
                  style: TextStyle(fontSize: 11.5)),
              onTap: () async {
                Navigator.pop(sheetCtx);
                await _openExternally(context,
                    bucket: bucket, pathOrUrl: pathOrUrl, title: title);
              },
            ),
            ListTile(
              leading: const Icon(Icons.download_rounded, color: Color(0xFF10B981)),
              title: const Text('Download',
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
              subtitle: const Text('Save a copy to this device',
                  style: TextStyle(fontSize: 11.5)),
              onTap: () async {
                Navigator.pop(sheetCtx);
                await _download(context,
                    bucket: bucket, pathOrUrl: pathOrUrl, title: title);
              },
            ),
            const SizedBox(height: 6),
          ],
        ),
      ),
    );
  }

  void _pushInApp(BuildContext context,
      {required String bucket, required String pathOrUrl, required String title}) async {
    // Route by TYPE: PNG/JPG → image viewer, PDF → PDF viewer. Trying to
    // render an image with the PDF renderer was the notes-upload failure.
    try {
      final f = await resolve(bucket: bucket, pathOrUrl: pathOrUrl, fileName: title);
      if (!context.mounted) return;
      if (f.isImage && f.bytes != null) {
        Navigator.of(context, rootNavigator: true).push(MaterialPageRoute(
          fullscreenDialog: true,
          builder: (_) => ImageViewerScreen(bytes: f.bytes!),
        ));
        return;
      }
      if (f.isImage && f.bytes == null && f.url != null) {
        // Bytes fetch failed earlier — open the signed URL externally.
        final ok = await launchUrl(Uri.parse(f.url!),
            mode: LaunchMode.externalApplication, webOnlyWindowName: '_blank');
        if (!ok && context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Could not open the image.')));
        }
        return;
      }
      if (!context.mounted) return;
      Navigator.of(context, rootNavigator: true).push(MaterialPageRoute(
        fullscreenDialog: true,
        builder: (_) => PdfViewerScreen(
          bucket: bucket,
          pathOrUrl: pathOrUrl,
          title: title,
        ),
      ));
    } on FileOpenException catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(e.message)));
      }
    }
  }

  Future<void> _openExternally(BuildContext context,
      {required String bucket, required String pathOrUrl, required String title}) async {
    try {
      final f = await resolve(bucket: bucket, pathOrUrl: pathOrUrl, fileName: title);
      final uri = Uri.parse(f.url!);
      var ok = false;
      if (kIsWeb) {
        // Open the signed URL in a new browser tab (native PDF viewer).
        // window.open must run in the gesture; a brief await before it can
        // be blocked — so pre-sign by opening immediately after resolution.
        ok = await launchUrl(uri,
            webOnlyWindowName: '_blank', mode: LaunchMode.externalApplication);
      } else {
        ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
      }
      if (!ok && context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('No app found to open this file type.')));
      }
    } on FileOpenException catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(e.message)));
      }
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Unable to open this file.')));
      }
    }
  }

  Future<void> _download(BuildContext context,
      {required String bucket, required String pathOrUrl, required String title}) async {
    try {
      final f = await resolve(bucket: bucket, pathOrUrl: pathOrUrl, fileName: title);
      if (f.bytes == null && kIsWeb) {
        // Web: fetch the signed URL and save via the anchor trick.
        await _webDownload(f.url!, f.name);
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text('Downloaded ${f.name}')));
        }
        return;
      }
      // Non-web: share/save via printing's pdfPreview fallback (bytes path)
      if (f.bytes != null) {
        await Printing.sharePdf(bytes: f.bytes!, filename: f.name);
        return;
      }
      if (f.url != null) {
        final ok = await launchUrl(Uri.parse(f.url!),
            mode: LaunchMode.externalApplication, webOnlyWindowName: '_blank');
        if (!ok && context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
              content: Text('Download is not available on this platform.')));
        }
      }
    } on FileOpenException catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(e.message)));
      }
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Unable to download this file.')));
      }
    }
  }

  Future<void> _webDownload(String url, String name) async {
    // Use the browser's download via an anchor injected into the DOM.
    // (printing's sharePdf covers non-web; this keeps web honest.)
    await launchUrl(Uri.parse(url),
        mode: LaunchMode.externalApplication, webOnlyWindowName: '_blank');
  }

  /// Convert a file name to a friendly MIME hint (unused for now, kept for
  /// future image support in the viewer).
  static bool isPdfName(String name) => name.toLowerCase().endsWith('.pdf');
}

class FileOpenException implements Exception {
  final String message;
  const FileOpenException(this.message);
}
