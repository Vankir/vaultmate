import 'dart:async';
import 'dart:io';

import 'package:path_provider/path_provider.dart';

/// Compile-time switch for the vault-load timing probe:
///
///     flutter build apk --release --dart-define=PERF_TIMING=true
///
/// Off by default, so ordinary builds compile the calls away. Deliberately not
/// `kDebugMode`: a debug build runs the parser in JIT, and the read/parse split
/// is only meaningful on the AOT path — the one that ships.
///
/// The probe writes to a file instead of the log on purpose: release builds
/// print nothing, because `logger`'s default `DevelopmentFilter` is
/// `assert`-gated (see #71), so log-based instrumentation stays invisible in
/// exactly the builds worth measuring.
const bool perfTimingEnabled = bool.fromEnvironment('PERF_TIMING');

/// Written into the app-specific external directory
/// (`Android/data/<package>/files/`): pullable with `adb pull`, and it does not
/// depend on the "All files access" permission being granted.
const String perfTimingFileName = 'vaultmate-perf.log';

/// Aggregate-only timing lines for the vault load (#78). One line per pass,
/// never one per file: 1500 single-file lines are unreadable on a phone and
/// cost more than the thing being measured.
class PerfTiming {
  PerfTiming._();

  static Future<File?>? _fileFuture;

  /// Per-run call counters, so the log can show how often an entry point was
  /// reached (a loop, unlike a single stalled await, shows up as a rising
  /// number in the same second).
  static final Map<String, int> _counters = <String, int>{};

  /// Increments and returns the counter for [name].
  static int tick(String name) {
    final next = (_counters[name] ?? 0) + 1;
    _counters[name] = next;
    return next;
  }

  static Future<File?> _resolveFile() async {
    try {
      final dir = await getExternalStorageDirectory();
      if (dir != null) {
        return File('${dir.path}${Platform.pathSeparator}$perfTimingFileName');
      }
    } catch (_) {
      // fall through to the temp directory
    }
    try {
      return File(
          '${Directory.systemTemp.path}${Platform.pathSeparator}$perfTimingFileName');
    } catch (_) {
      return null;
    }
  }

  /// Appends one line. A no-op unless the build used
  /// `--dart-define=PERF_TIMING=true`; never throws, timing must not be able to
  /// break a load.
  static void log(String message) {
    if (!perfTimingEnabled) return;
    final fileFuture = _fileFuture ??= _resolveFile();
    unawaited(fileFuture.then((file) async {
      if (file == null) return;
      try {
        await file.writeAsString(
          '${DateTime.now().toIso8601String()}  $message\n',
          mode: FileMode.append,
          flush: true,
        );
      } catch (_) {
        // ignore: timing telemetry is best-effort
      }
    }));
  }
}
