/// Asset path constants. Keep references here so renames are painless.
///
/// Only real, bundled assets belong in this file. Every constant here must
/// point at a file that exists under `assets/`; the previous revisions
/// declared placeholder paths (`assets/icons/ic_attendance.png`,
/// `assets/animations/confetti.json`, `assets/avatars/avatar.png`, …) for
/// files that were never added, and nothing referenced them.
class AppAssets {
  AppAssets._();

  /// The one real College Sewa logo, also used for the splash, login and
  /// teacher header marks.
  static const String logo = 'assets/images/logo.jpeg';
}
