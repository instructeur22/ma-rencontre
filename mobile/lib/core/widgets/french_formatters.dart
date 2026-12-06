abstract final class FrenchFormatters {
  static String formatXof(num? amount) {
    final value = (amount ?? 0).round();
    final isNegative = value < 0;
    final digits = value.abs().toString();
    final buffer = StringBuffer();
    for (var i = 0; i < digits.length; i++) {
      final remaining = digits.length - i;
      buffer.write(digits[i]);
      if (remaining > 1 && remaining % 3 == 1) {
        buffer.write(' ');
      }
    }
    return '${isNegative ? '-' : ''}${buffer.toString()} FCFA';
  }

  static DateTime? parseServerTimestamp(String? iso) {
    if (iso == null) {
      return null;
    }
    final trimmed = iso.trim();
    if (trimmed.isEmpty) {
      return null;
    }
    final normalized = trimmed.contains('T')
        ? trimmed
        : '${trimmed.replaceFirst(' ', 'T')}Z';
    return DateTime.tryParse(normalized);
  }

  static String formatTimeShort(String? iso, {bool toLocal = true}) {
    final parsed = parseServerTimestamp(iso);
    if (parsed == null) {
      return '';
    }
    final dt = toLocal ? parsed.toLocal() : parsed.toUtc();
    final hh = dt.hour.toString().padLeft(2, '0');
    final mm = dt.minute.toString().padLeft(2, '0');
    return '$hh:$mm';
  }

  static String formatDateFr(String? iso, {bool toLocal = true}) {
    final parsed = parseServerTimestamp(iso);
    if (parsed == null) {
      return '';
    }
    final dt = toLocal ? parsed.toLocal() : parsed.toUtc();
    final dd = dt.day.toString().padLeft(2, '0');
    final mm = dt.month.toString().padLeft(2, '0');
    final yyyy = dt.year.toString().padLeft(4, '0');
    return '$dd/$mm/$yyyy';
  }

  static String formatDuration(int seconds) {
    final safe = seconds < 0 ? 0 : seconds;
    final mins = safe ~/ 60;
    final secs = (safe % 60).toString().padLeft(2, '0');
    return '$mins:$secs';
  }

  /// Mirrors `server/services/whatsappOtpService.js:normalizePhoneE164`.
  static String? normalizePhoneE164(String? raw) {
    if (raw == null) {
      return null;
    }
    var cleaned = raw.trim().replaceAll(RegExp(r'[\s\-().]'), '');
    if (cleaned.isEmpty) {
      return null;
    }
    if (cleaned.startsWith('00')) {
      cleaned = '+${cleaned.substring(2)}';
    } else if (RegExp(r'^0[157]\d{8}$').hasMatch(cleaned)) {
      cleaned = '+225$cleaned';
    } else if (RegExp(r'^2250[157]\d{8}$').hasMatch(cleaned)) {
      cleaned = '+$cleaned';
    }
    if (!RegExp(r'^\+[1-9]\d{7,14}$').hasMatch(cleaned)) {
      return null;
    }
    return cleaned;
  }
}
