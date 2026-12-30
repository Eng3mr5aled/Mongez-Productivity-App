import 'dart:collection';
import 'dart:io';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// Structured local diagnostic logger (v4.3) that replaces silent catch blocks,
/// keeps a bounded ring buffer + rotating file on disk, automatically redacts
/// secrets, and can be exported in 1 tap from Settings.
class MongezLogger {
  static const int _maxEntries = 300;
  static const int _maxFileBytes = 256 * 1024;
  static final Queue<String> _buffer = Queue<String>();
  static File? _logFile;

  static Future<void> init({String? overrideDir}) async {
    try {
      final dir = overrideDir != null
          ? Directory(overrideDir)
          : await getApplicationSupportDirectory();
      await dir.create(recursive: true);
      _logFile = File(p.join(dir.path, 'mongez_diagnostics.log'));
    } catch (_) {}
  }

  static void info(String tag, String message) => _record('INFO', tag, message);
  static void warn(String tag, String message) => _record('WARN', tag, message);
  static void error(String tag, String message, [Object? err]) =>
      _record('ERR ', tag, err == null ? message : '$message | $err');

  static void _record(String level, String tag, String raw) {
    final safe = _redact(raw);
    final line = '${DateTime.now().toIso8601String()} [$level] [$tag] $safe';
    _buffer.addLast(line);
    while (_buffer.length > _maxEntries) {
      _buffer.removeFirst();
    }
    final f = _logFile;
    if (f != null) {
      try {
        if (f.existsSync() && f.lengthSync() > _maxFileBytes) {
          f.writeAsStringSync('${_buffer.join('\n')}\n', flush: false);
        } else {
          f.writeAsStringSync('$line\n', mode: FileMode.append, flush: false);
        }
      } catch (_) {}
    }
  }

  static String _redact(String input) {
    return input
        .replaceAll(RegExp(r'(sharedSecret|qrKey|pin|password|token)["=:\s]+[^\s,"\}]+', caseSensitive: false), r'$1=[REDACTED]');
  }

  static List<String> get recentLines => List.unmodifiable(_buffer);

  static Future<String> exportToDocuments() async {
    final dir = await getApplicationDocumentsDirectory();
    final stamp = DateTime.now().toIso8601String().replaceAll(':', '-').split('.').first;
    final out = File(p.join(dir.path, 'mongez_logs_$stamp.txt'));
    final content = _buffer.isEmpty
        ? 'Mongez Diagnostics Log — No warnings or errors recorded.'
        : _buffer.join('\n');
    await out.writeAsString(content, flush: true);
    return out.path;
  }
}
