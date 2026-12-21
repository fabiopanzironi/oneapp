import 'package:ainapp/utils/attivita_form_utils.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('One-day reminder preserves local calendar hour', () {
    expect(notificationAdvanceTime(DateTime(2026, 12, 22, 11, 20), 1440),
        DateTime(2026, 12, 21, 11, 20));
    expect(notificationAdvanceTime(DateTime(2026, 3, 29, 11, 20), 1440),
        DateTime(2026, 3, 28, 11, 20));
    expect(notificationAdvanceTime(DateTime(2026, 10, 25, 11, 20), 1440),
        DateTime(2026, 10, 24, 11, 20));
  });
  test('Minute reminder crosses midnight and year', () {
    expect(notificationAdvanceTime(DateTime(2027, 1, 1, 0, 10), 30),
        DateTime(2026, 12, 31, 23, 40));
  });
}
