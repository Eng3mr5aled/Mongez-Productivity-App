/// Pure-Dart RFC 5545 `.ics` Calendar Parser (v4.4).
/// Imports university lectures, labs, and exam deadlines directly into Mongez Time Blocks.
class IcsEvent {
  const IcsEvent({
    required this.summary,
    required this.start,
    this.end,
    this.location = '',
    this.description = '',
  });

  final String summary;
  final DateTime start;
  final DateTime? end;
  final String location;
  final String description;

  String get formattedTimeSlot {
    String hhmm(DateTime d) =>
        '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
    if (end != null && (end!.hour != 0 || end!.minute != 0 || start.hour != 0)) {
      return '${hhmm(start)} - ${hhmm(end!)}';
    }
    return start.hour == 0 && start.minute == 0 ? '' : hhmm(start);
  }
}

class IcsParser {
  static List<IcsEvent> parse(String rawIcs) {
    // Unfold RFC 5545 continuation lines (CRLF + single space or tab)
    final unfolded = rawIcs
        .replaceAll('\r\n ', '')
        .replaceAll('\r\n\t', '')
        .replaceAll('\n ', '')
        .replaceAll('\n\t', '');
    final lines = unfolded.split(RegExp(r'\r?\n'));

    final events = <IcsEvent>[];
    bool inEvent = false;
    String summary = '';
    DateTime? dtStart;
    DateTime? dtEnd;
    String location = '';
    String description = '';

    for (final rawLine in lines) {
      final line = rawLine.trim();
      if (line == 'BEGIN:VEVENT') {
        inEvent = true;
        summary = '';
        dtStart = null;
        dtEnd = null;
        location = '';
        description = '';
      } else if (line == 'END:VEVENT') {
        if (inEvent && summary.isNotEmpty && dtStart != null) {
          events.add(IcsEvent(
            summary: _unescape(summary),
            start: dtStart,
            end: dtEnd,
            location: _unescape(location),
            description: _unescape(description),
          ));
        }
        inEvent = false;
      } else if (inEvent) {
        final colon = line.indexOf(':');
        if (colon <= 0) continue;
        final keyPart = line.substring(0, colon).toUpperCase();
        final value = line.substring(colon + 1).trim();
        final baseKey = keyPart.split(';').first;

        switch (baseKey) {
          case 'SUMMARY':
            summary = value;
            break;
          case 'DTSTART':
            dtStart = _parseIcsDate(value);
            break;
          case 'DTEND':
            dtEnd = _parseIcsDate(value);
            break;
          case 'LOCATION':
            location = value;
            break;
          case 'DESCRIPTION':
            description = value;
            break;
        }
      }
    }
    return events;
  }

  static String _unescape(String s) => s
      .replaceAll(r'\n', '\n')
      .replaceAll(r'\,', ',')
      .replaceAll(r'\;', ';')
      .replaceAll(r'\\', r'\');

  static DateTime? _parseIcsDate(String v) {
    final clean = v.trim();
    final full = RegExp(r'^(\d{4})(\d{2})(\d{2})T(\d{2})(\d{2})(\d{2})(Z?)$').firstMatch(clean);
    if (full != null) {
      final y = int.parse(full.group(1)!);
      final mo = int.parse(full.group(2)!);
      final d = int.parse(full.group(3)!);
      final h = int.parse(full.group(4)!);
      final mi = int.parse(full.group(5)!);
      final s = int.parse(full.group(6)!);
      final isUtc = full.group(7) == 'Z';
      return isUtc
          ? DateTime.utc(y, mo, d, h, mi, s).toLocal()
          : DateTime(y, mo, d, h, mi, s);
    }
    final dateOnly = RegExp(r'^(\d{4})(\d{2})(\d{2})$').firstMatch(clean);
    if (dateOnly != null) {
      return DateTime(
        int.parse(dateOnly.group(1)!),
        int.parse(dateOnly.group(2)!),
        int.parse(dateOnly.group(3)!),
      );
    }
    return null;
  }
}
