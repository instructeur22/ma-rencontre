import 'package:akwaba_mobile/core/widgets/french_formatters.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('FrenchFormatters', () {
    test('formatXof formats XOF amounts with space separator', () {
      expect(FrenchFormatters.formatXof(0), '0 FCFA');
      expect(FrenchFormatters.formatXof(3500), '3 500 FCFA');
      expect(FrenchFormatters.formatXof(12000), '12 000 FCFA');
      expect(FrenchFormatters.formatXof(1500000), '1 500 000 FCFA');
    });

    test('formatTimeShort handles SQLite UTC strings, ISO strings, and invalid', () {
      expect(
        FrenchFormatters.formatTimeShort(
          '2026-11-28 12:03:02',
          toLocal: false,
        ),
        '12:03',
      );
      expect(
        FrenchFormatters.formatTimeShort(
          '2026-11-28T09:05:10.000Z',
          toLocal: false,
        ),
        '09:05',
      );
      expect(FrenchFormatters.formatTimeShort('not-a-date'), '');
      expect(FrenchFormatters.formatTimeShort(null), '');
    });

    test('formatDateFr formats dd/MM/yyyy', () {
      expect(
        FrenchFormatters.formatDateFr(
          '2026-11-28T12:03:02.000Z',
          toLocal: false,
        ),
        '28/11/2026',
      );
      expect(FrenchFormatters.formatDateFr(''), '');
    });

    test('formatDuration formats m:ss', () {
      expect(FrenchFormatters.formatDuration(4), '0:04');
      expect(FrenchFormatters.formatDuration(65), '1:05');
      expect(FrenchFormatters.formatDuration(-3), '0:00');
    });

    test('normalizePhoneE164 handles CI local, 225, 00 intl, and invalid', () {
      expect(
        FrenchFormatters.normalizePhoneE164('07 08 11 22 33'),
        '+2250708112233',
      );
      expect(
        FrenchFormatters.normalizePhoneE164('2250554334455'),
        '+2250554334455',
      );
      expect(
        FrenchFormatters.normalizePhoneE164('0033612345678'),
        '+33612345678',
      );
      expect(
        FrenchFormatters.normalizePhoneE164('+1 514 555 0199'),
        '+15145550199',
      );
      expect(FrenchFormatters.normalizePhoneE164('abc'), isNull);
      expect(FrenchFormatters.normalizePhoneE164('0200000000'), isNull);
    });
  });
}
