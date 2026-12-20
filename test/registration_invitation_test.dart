import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:ainapp/services/registration/registration_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('Invito solo dalla seconda attività e una sola volta', () async {
    SharedPreferences.setMockInitialValues({});
    final registration = RegistrationService.instance;
    await registration.load();

    expect(await registration.claimRegistrationInvitation(0), isFalse);
    expect(await registration.claimRegistrationInvitation(1), isFalse);
    expect(await registration.claimRegistrationInvitation(2), isTrue);
    expect(await registration.claimRegistrationInvitation(3), isFalse);
    expect(registration.isRegistered, isFalse);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getBool('ainapp_registration_invite_2_shown'), isTrue);
    expect(prefs.getBool('ainapp_email_verified_v2'), isNot(true));
  });
}
