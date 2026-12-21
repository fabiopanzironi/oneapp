import 'package:ainapp/widgets/notifications/android_permissions_dialog.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('Android permissions must be explicitly granted', () {
    expect(androidAlertsReady({}), isFalse);
    const granted = {'notifications': true, 'exact': true, 'fullscreen': true};
    expect(androidAlertsReady(granted), isTrue);
    expect(androidAlertsReady({...granted, 'exact': false}), isFalse);
    expect(androidAlertsReady({...granted, 'fullscreen': false}), isFalse);
    expect(androidAlertsReady({...granted, 'ordinaryChannel': false}), isFalse);
    expect(androidAlertsReady({...granted, 'alarmChannel': false}), isFalse);
    expect(androidAlertsReady({'notifications': true}, needsAlarm: false), isFalse);
    expect(androidAlertsReady({'notifications': true, 'exact': true}, needsAlarm: false), isTrue);
    expect(androidAlertsReady({...granted, 'ordinaryVibration': false}), isFalse);
  });
}
