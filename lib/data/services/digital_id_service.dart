import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:supabase_flutter/supabase_flutter.dart';

/// DIGITAL ID — simple, student-controlled digitization of the PHYSICAL
/// college ID.
///
/// The student photographs their real card (front + back); both images go to
/// the PRIVATE 'digital-ids' bucket under the student's own auth.uid folder
/// and the row is available IMMEDIATELY — no verification workflow. This
/// service NEVER generates card content (no QR, barcode, or text creation) —
/// it only stores and retrieves the authentic captures.
///
/// Ownership: everything is keyed to auth.uid() (RLS mirrors this); a
/// student_id passed from the client is never trusted.
class DigitalIdService {
  DigitalIdService._();
  static final DigitalIdService instance = DigitalIdService._();

  final SupabaseClient _supabase = Supabase.instance.client;

  static const bucket = 'digital-ids';
  static const maxImageBytes = 8 * 1024 * 1024; // 8 MB per side
  static const allowedExtensions = ['jpg', 'jpeg', 'png'];

  // ─── Model ────────────────────────────────────────────────────────────────

  static DigitalIdRequest? parseRow(Map<String, dynamic> json) {
    final id = (json['id'] ?? '').toString();
    final front = (json['front_storage_path'] ?? '').toString();
    final back = (json['back_storage_path'] ?? '').toString();
    if (id.isEmpty || front.isEmpty || back.isEmpty) return null;
    return DigitalIdRequest(
      id: id,
      frontPath: front,
      backPath: back,
      updatedAt: json['updated_at'] != null
          ? DateTime.tryParse(json['updated_at'].toString())
          : null,
    );
  }

  // ─── Student ──────────────────────────────────────────────────────────────

  /// Loads the signed-in student's Digital ID (RLS: own row only).
  Future<DigitalIdRequest?> loadMyDigitalId() async {
    final uid = _supabase.auth.currentUser?.id;
    if (uid == null) return null;
    try {
      final rows = await _supabase
          .from('digital_id_requests')
          .select()
          .eq('student_id', uid)
          .limit(1);
      final list = (rows as List? ?? const [])
          .whereType<Map<String, dynamic>>()
          .toList();
      if (list.isEmpty) return null;
      return parseRow(list.first);
    } on PostgrestException catch (e) {
      // Relation missing / schema-cache miss → migration not applied yet;
      // feature stays "not created" rather than erroring the whole screen.
      if (e.code == '42P01' || e.code == 'PGRST205') return null;
      rethrow;
    }
  }

  /// Downloads one side of the caller's own ID through the authenticated
  /// client (storage RLS scopes it to the caller's folder). The bytes are
  /// rendered directly — no URL is ever persisted, and this behaves the same
  /// on web and native.
  Future<Uint8List> downloadSide(String storagePath) async {
    return _supabase.storage.from(bucket).download(storagePath);
  }

  /// Uploads both sides and saves the Digital ID — create and replace share
  /// one upsert on the unique student_id index, so the new capture replaces
  /// the previous one atomically. Available immediately after success.
  Future<DigitalIdRequest> submit({
    required Uint8List frontBytes,
    required String frontExt,
    required Uint8List backBytes,
    required String backExt,
  }) async {
    final uid = _supabase.auth.currentUser?.id;
    if (uid == null) {
      throw const DigitalIdException('You need to be signed in.');
    }
    if (frontBytes.length > maxImageBytes || backBytes.length > maxImageBytes) {
      throw const DigitalIdException(
          'Each photo must be under 8 MB. Retake with a smaller size.');
    }

    // Reuse the existing row id (stable storage paths, old objects are
    // overwritten) or mint one for a first save.
    DigitalIdRequest? existing;
    try {
      existing = await loadMyDigitalId();
    } catch (_) {
      existing = null; // replace can still proceed via upsert
    }
    final id = existing?.id ?? _genUuid();
    final frontPath = '$uid/${id}_front.${_ext(frontExt)}';
    final backPath = '$uid/${id}_back.${_ext(backExt)}';

    try {
      await _supabase.storage.from(bucket).uploadBinary(
            frontPath,
            frontBytes,
            fileOptions: FileOptions(
                contentType: _contentType(_ext(frontExt)), upsert: true),
          );
      await _supabase.storage.from(bucket).uploadBinary(
            backPath,
            backBytes,
            fileOptions: FileOptions(
                contentType: _contentType(_ext(backExt)), upsert: true),
          );
    } catch (_) {
      throw const DigitalIdException(
          "Couldn't save your Digital ID. Check your connection and try again.");
    }

    final payload = <String, dynamic>{
      // The id is sent explicitly so the row id always matches the storage
      // paths above — without it an INSERT mints a different id and the next
      // replace would write new objects, orphaning the previous pair.
      'id': id,
      'student_id': uid, // RLS requires this to be auth.uid()
      'front_storage_path': frontPath,
      'back_storage_path': backPath,
      'updated_at': DateTime.now().toIso8601String(),
    };

    try {
      final saved = await _supabase
          .from('digital_id_requests')
          .upsert(payload, onConflict: 'student_id')
          .select();
      // Rows written before the id was persisted point at older object paths;
      // once the new save has landed, drop those so a student's ID never
      // leaves stray copies behind. Best effort — never fails the save.
      if (existing != null &&
          (existing.frontPath != frontPath || existing.backPath != backPath)) {
        try {
          await _supabase.storage
              .from(bucket)
              .remove([existing.frontPath, existing.backPath]);
        } catch (_) {}
      }
      final row = (saved as List).first as Map<String, dynamic>;
      final parsed = parseRow(row);
      if (parsed == null) {
        throw const DigitalIdException(
            'Upload succeeded but the record is incomplete. Try again.');
      }
      return parsed;
    } on DigitalIdException {
      rethrow;
    } on PostgrestException catch (e) {
      if (e.code == '42501') {
        throw const DigitalIdException(
            "You can only save your own Digital ID.");
      }
      throw const DigitalIdException(
          'Could not save your Digital ID. Try again.');
    }
  }

  /// Removes the student's Digital ID: storage objects first (best effort),
  /// then the row. Only ever touches the caller's own data.
  Future<void> remove() async {
    final uid = _supabase.auth.currentUser?.id;
    if (uid == null) return;
    final existing = await loadMyDigitalId();
    if (existing == null) return;
    try {
      await _supabase.storage.from(bucket).remove([
        existing.frontPath,
        existing.backPath,
      ]);
    } catch (_) {
      // Files are cleaned up best-effort; the row delete is authoritative.
    }
    await _supabase
        .from('digital_id_requests')
        .delete()
        .eq('id', existing.id)
        .eq('student_id', uid);
  }

  // ─── Image quality gate (presentation checks only — never alters content) ─

  /// Cheap quality analysis of a capture: resolution, blur and exposure
  /// heuristics computed on a downscaled decode. Read-only — the image itself
  /// is never modified here; this only decides "usable vs retake".
  static Future<ImageQualityReport> analyzeImage(Uint8List bytes) async {
    ui.Image? image;
    try {
      final codec =
          await ui.instantiateImageCodec(bytes, targetWidth: 1024);
      final frame = await codec.getNextFrame();
      image = frame.image;
      codec.dispose();

      final w = image.width;
      final h = image.height;
      final data = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
      if (data == null) {
        return const ImageQualityReport(
            ok: false, problem: 'Could not read the photo. Try again.');
      }
      final px = data.buffer.asUint8List();

      double sumLuma = 0;
      double sumGrad = 0;
      int samples = 0;
      for (int y = 0; y < h; y++) {
        final row = y * w * 4;
        int prev = -1;
        for (int x = 0; x < w; x++) {
          final o = row + x * 4;
          final lum =
              (px[o] * 299 + px[o + 1] * 587 + px[o + 2] * 114) >> 8;
          sumLuma += lum;
          if (prev >= 0) sumGrad += (lum - prev).abs();
          prev = lum;
          samples++;
        }
      }
      final meanLuma = sumLuma / samples;
      final sharpness = sumGrad / math.max(1, samples - h);

      if (w < 500 || h < 330) {
        return const ImageQualityReport(
            ok: false,
            problem:
                'Image resolution is too low to use. Retake closer to the card.');
      }
      if (sharpness < 2.0) {
        return const ImageQualityReport(
            ok: false,
            problem: 'Image is too blurry to use. Hold steady and retake.');
      }
      if (meanLuma > 238) {
        return const ImageQualityReport(
            ok: false,
            problem:
                'Glare is covering part of the ID. Tilt the card slightly and try again.');
      }
      if (meanLuma < 22) {
        return const ImageQualityReport(
            ok: false,
            problem: 'Photo is too dark. Retake in better lighting.');
      }
      return const ImageQualityReport(ok: true);
    } catch (_) {
      // If analysis itself fails, don't block the student.
      return const ImageQualityReport(ok: true);
    } finally {
      image?.dispose();
    }
  }

  // ─── Helpers ──────────────────────────────────────────────────────────────

  static String _ext(String e) =>
      allowedExtensions.contains(e.toLowerCase()) ? e.toLowerCase() : 'jpg';

  static String _contentType(String ext) =>
      ext == 'png' ? 'image/png' : 'image/jpeg';

  static String _genUuid() {
    // uuid v4 without a dependency — uses only 32-bit math so it compiles
    // for web (JS numbers) as well as mobile/desktop.
    final rnd = math.Random.secure();
    String hex(int n) =>
        List.generate(n, (_) => rnd.nextInt(16).toRadixString(16)).join();
    final a = hex(8);
    final b = hex(4);
    final c = '4${hex(3)}';
    final d = '${'89ab'[rnd.nextInt(4)]}${hex(3)}';
    final e = hex(12);
    return '$a-$b-$c-$d-$e';
  }
}

class ImageQualityReport {
  final bool ok;
  final String? problem;
  const ImageQualityReport({required this.ok, this.problem});
}

class DigitalIdRequest {
  final String id;
  final String frontPath;
  final String backPath;
  final DateTime? updatedAt;

  const DigitalIdRequest({
    required this.id,
    required this.frontPath,
    required this.backPath,
    this.updatedAt,
  });
}

class DigitalIdException implements Exception {
  final String message;
  const DigitalIdException(this.message);
  @override
  String toString() => message;
}
