import 'package:flutter_test/flutter_test.dart';
import 'package:ainapp/services/voice/voice_activity_parser.dart';

void main() {
  final now = DateTime(2026, 12, 24, 12);
  VoiceActivityDraft parse(String text) => VoiceActivityParser.parse(
    text,
    now: now,
    categories: ['Altro', 'Casa', 'Lavoro'],
  );

  test('Italian dictated date and time, including written numbers', () {
    final d = parse(
      'ricordami di pagare la bolletta domani alle nove e trenta',
    );
    expect(d.complete, true);
    expect(d.title, 'Pagare la bolletta');
    expect(d.date, DateTime(2026, 12, 25));
    expect(d.hour, 9);
    expect(d.minute, 30);
  });
  test('category and optional amount', () {
    final d = parse(
      'pagare bolletta il quindici gennaio alle 18:30 categoria casa 75 euro',
    );
    expect(d.complete, true);
    expect(d.date, DateTime(2027, 1, 15));
    expect(d.category, 'Casa');
    expect(d.amount, 75);
    expect(d.hour, 18);
    expect(d.minute, 30);
  });
  test(
    'multiple dates, missing time, past and invalid date block direct save',
    () {
      expect(parse('riunione domani dopodomani alle 10').complete, false);
      expect(parse('riunione domani').complete, false);
      expect(parse('riunione oggi alle 9').complete, false);
      expect(parse('riunione 31/02/2027 alle 9').complete, false);
      expect(parse('riunione domani alle 27').complete, false);
    },
  );
  test('unrecognized schedule and category require manual review', () {
    expect(parse('riunione domani alle 9 ogni settimana').complete, false);
    expect(
      parse('riunione domani alle 9 categoria sconosciuta').complete,
      false,
    );
  });
  test('spoken year and afternoon', () {
    final d = parse(
      'riunione il 15 gennaio duemilaventisette alle tre di pomeriggio',
    );
    expect(d.date, DateTime(2027, 1, 15));
    expect(d.hour, 15);
    expect(d.complete, true);
  });
}
