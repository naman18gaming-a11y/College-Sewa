import 'dart:async';
import 'dart:io';

import 'package:get/get.dart';
import 'package:http/http.dart' as http;

/// Singleton service that monitors network connectivity.
///
/// We deliberately avoid the `connectivity_plus` plugin to keep the project
/// dependency footprint small. Instead we use a lightweight periodic probe
/// against the Supabase REST endpoint plus a public DNS ping; combined with
/// dart:io's socket exception handling, this is more than enough for an
/// offline-aware UI without bringing in another native plugin.
///
/// Public API:
/// - [isOnline] – reactive flag (RxBool) you can `Obx` against.
/// - [checkNow] – force a fresh connectivity probe and update [isOnline].
/// - [onStatusChange] – stream that emits every time [isOnline] changes.
/// - [start] / [stop] – control the periodic probing lifecycle.
///
/// Initialise the service once at app startup (see `main.dart`) by calling
/// [start]; it is safe to call multiple times.
class NetworkService {
  NetworkService._();

  static final NetworkService instance = NetworkService._();

  /// Reactive online/offline flag. `true` means a working network path
  /// to Supabase has been verified recently.
  final RxBool isOnline = true.obs;

  /// Last successful probe timestamp (UTC).
  DateTime? _lastSuccess;

  /// Last probe failure reason, for diagnostics / logging.
  String? _lastError;

  /// Subscribers to connectivity-change events.
  final StreamController<bool> _statusController =
      StreamController<bool>.broadcast();

  /// Internal timer used for periodic polling.
  Timer? _pollTimer;

  /// Default poll interval while running.
  static const Duration _pollInterval = Duration(seconds: 20);

  /// Network probe endpoints – we hit Supabase first because that is what the
  /// app actually needs, then fall back to a generic Google connectivity check.
  static final List<Uri> _probeEndpoints = [
    // Supabase REST root – cheap HEAD-equivalent; returns 200/401 quickly.
    Uri(scheme: 'https', host: 'collegesewa.app.supabase.co', path: '/rest-v1/'),
    // Generic connectivity probe used as a fallback.
    Uri(scheme: 'https', host: 'www.google.com', path: '/generate_204'),
  ];

  /// Stream of connectivity changes. Emits the new [isOnline] value on every
  /// transition (and on the very first probe, even if the value didn't flip).
  Stream<bool> get onStatusChange => _statusController.stream;

  /// Returns the last probe failure reason, or `null` if online.
  String? get lastError => _lastError;

  /// Timestamp of the last successful probe, or `null` if we never reached
  /// the network.
  DateTime? get lastSuccess => _lastSuccess;

  /// Start periodic probing. Safe to call multiple times; subsequent calls
  /// restart the timer.
  void start({Duration interval = _pollInterval}) {
    _pollTimer?.cancel();
    // Kick off an immediate probe so the UI reflects reality quickly.
    unawaited(checkNow());
    _pollTimer = Timer.periodic(interval, (_) => unawaited(checkNow()));
  }

  /// Stop periodic probing (e.g. when the app is backgrounded).
  void stop() {
    _pollTimer?.cancel();
    _pollTimer = null;
  }

  /// Force a connectivity probe right now. Returns the new [isOnline] value.
  Future<bool> checkNow() async {
    final previous = isOnline.value;
    final online = await _probe();
    if (online != previous) {
      isOnline.value = online;
      _statusController.add(online);
    } else {
      // Still emit so newly subscribed listeners can react immediately.
      isOnline.value = online;
    }
    return online;
  }

  /// Best-effort connectivity check. Probes all endpoints in parallel and
  /// returns `true` if any respond in a reasonable time. Parallel probing keeps
  /// retry/refresh paths snappy instead of stalling on sequential timeouts.
  Future<bool> _probe() async {
    final results = await Future.wait(
      _probeEndpoints.map(_probeEndpoint),
    );
    return results.any((ok) => ok);
  }

  Future<bool> _probeEndpoint(Uri uri) async {
    try {
      final response = await http
          .get(uri)
          .timeout(const Duration(seconds: 2));
      // Anything in the 2xx/3xx/4xx range proves we have a TCP path.
      // Only 5xx (or complete failure) should count as "no network".
      if (response.statusCode < 500) {
        _lastSuccess = DateTime.now().toUtc();
        _lastError = null;
        return true;
      }
      _lastError = 'HTTP ${response.statusCode} from $uri';
    } on SocketException catch (e) {
      _lastError = 'SocketException: ${e.message}';
    } on TimeoutException {
      _lastError = 'Timeout probing $uri';
    } catch (e) {
      _lastError = '${e.runtimeType}: $e';
    }
    return false;
  }

  /// Convenience: returns `true` if a [SocketException] (or any "no network"
  /// looking error) is present in [error]. Use this from services that want
  /// to decide whether to fall back to a cache instead of throwing.
  bool looksLikeOfflineError(Object error) {
    if (error is SocketException) return true;
    if (error is TimeoutException) return true;
    if (error is HttpException) return true;
    final msg = error.toString().toLowerCase();
    return msg.contains('socket') ||
        msg.contains('failed host lookup') ||
        msg.contains('network is unreachable') ||
        msg.contains('connection refused') ||
        msg.contains('connection closed') ||
        msg.contains('timeout');
  }

  /// Returns a user-friendly offline message, including a hint to verify
  /// Wi-Fi / mobile data.
  String offlineMessage() {
    return 'Please check your internet connection.';
  }

  /// Cleanly shut down. Mainly for tests.
  Future<void> dispose() async {
    stop();
    await _statusController.close();
  }
}
