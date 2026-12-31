import 'package:shared_preferences/shared_preferences.dart';
import '../firebase/firebase_runtime.dart';
import '../../utils/in_flight.dart';
import 'registration_client.dart';

export 'registration_client.dart'
    show AccountProfile, AccountClient, RegistrationException;

/// Optional Firebase account. No activities, files, tasks or settings are
/// uploaded; nothing in the activity/database path depends on this service.
class RegistrationService {
  RegistrationService({required AccountClient client}) : _client = client;
  static final instance =
      RegistrationService(client: FirebaseRegistrationClient());

  static bool get enabled => FirebaseRuntime.supported;
  final AccountClient _client;
  final _loading = InFlight<void>();
  AccountProfile? get profile => _client.profile;
  bool get isRegistered => profile?.verified == true;

  // There is no activity milestone or limit of any kind.
  Future<bool> claimRegistrationInvitation(int completedCount) async => false;
  Future<bool> shouldShowThreeMonthPostSplashPopup() async => false;
  Future<void> markThreeMonthPopupShown() async {}

  Future<void> load() => _loading.run(() async {
        await _client.initialize();
        // Legacy OTP data does not represent an authenticated Firebase identity.
        // Remove the obsolete local registration record, never activity data.
        try {
          final prefs = await SharedPreferences.getInstance();
          for (final key in prefs.getKeys().toList()) {
            if (key.startsWith('ainapp_reg_') ||
                key == 'ainapp_email_verified_v2') {
              await prefs.remove(key);
            }
          }
        } catch (_) {
          // Local storage is not needed to authenticate.
        }
      });

  static bool validEmail(String value) =>
      RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(value.trim()) &&
      value.trim().length <= 254;

  static String _email(String email) {
    if (!validEmail(email)) {
      throw const RegistrationException('Inserisci un indirizzo email valido.');
    }
    return email.trim();
  }

  static String _name(String name) {
    final clean = name.trim();
    if (clean.isEmpty || clean.length > 161) {
      throw const RegistrationException('Inserisci nome e cognome validi.');
    }
    return clean;
  }

  Future<void> create({
    required String nome,
    required String cognome,
    required String email,
    required String password,
  }) async {
    if (nome.trim().isEmpty ||
        cognome.trim().isEmpty ||
        nome.trim().length > 80 ||
        cognome.trim().length > 80) {
      throw const RegistrationException('Inserisci nome e cognome validi.');
    }
    if (password.length < 6) {
      throw const RegistrationException(
          'La password deve avere almeno 6 caratteri.');
    }
    await _client.create(
        _name('${nome.trim()} ${cognome.trim()}'), _email(email), password);
  }

  Future<void> signIn(String email, String password) async {
    if (password.isEmpty) {
      throw const RegistrationException('Inserisci la password.');
    }
    await _client.signIn(_email(email), password);
  }

  Future<void> refresh() => _client.refresh();
  Future<void> updateName(String name) => _client.updateName(_name(name));
  Future<void> signOut() => _client.signOut();
  Future<void> delete(String password) => _client.delete(password);

  static const mailCooldown = Duration(seconds: 60);
  static const _mailPrefix = 'ainapp_auth_mail_last_';
  final Map<String, DateTime> _attempts = {};
  final Set<String> _sending = {};

  Future<void> _mail(String purpose, Future<void> Function() send) async {
    if (!_sending.add(purpose)) {
      throw const RegistrationException('Invio già in corso.');
    }
    try {
      final now = DateTime.now();
      DateTime? last = _attempts[purpose];
      SharedPreferences? prefs;
      try {
        prefs = await SharedPreferences.getInstance();
        final millis = prefs.getInt('$_mailPrefix$purpose');
        if (millis != null) {
          final saved = DateTime.fromMillisecondsSinceEpoch(millis);
          if (last == null || saved.isAfter(last)) last = saved;
        }
      } catch (_) {
        // Rate limiting also remains enforced by Firebase itself.
      }
      if (last != null &&
          !now.isBefore(last) &&
          now.difference(last) < mailCooldown) {
        final seconds = (mailCooldown - now.difference(last)).inSeconds + 1;
        throw RegistrationException(
            'Attendi $seconds secondi prima di richiedere un altro link.');
      }
      _attempts[purpose] = now;
      try {
        await prefs?.setInt('$_mailPrefix$purpose', now.millisecondsSinceEpoch);
      } catch (_) {}
      // Reserve the cooldown even when the network response is lost.
      await send();
    } finally {
      _sending.remove(purpose);
    }
  }

  Future<void> sendVerification() async {
    if (profile == null) {
      throw const RegistrationException('Accedi prima al tuo account.');
    }
    if (isRegistered) return;
    await _mail('verify', _client.sendVerification);
  }

  Future<void> resetPassword(String email) async {
    final value = _email(email);
    await _mail('reset', () => _client.resetPassword(value));
  }

  Future<void> changeEmail(String email, String password) async {
    final value = _email(email);
    if (profile?.email.toLowerCase() == value.toLowerCase()) {
      throw const RegistrationException(
          'Inserisci un indirizzo diverso da quello attuale.');
    }
    if (password.isEmpty) {
      throw const RegistrationException('Inserisci la password attuale.');
    }
    await _mail('change', () => _client.changeEmail(value, password));
  }
}
