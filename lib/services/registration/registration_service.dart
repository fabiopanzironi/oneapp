import 'dart:convert';
import '../../utils/in_flight.dart';
import 'registration_client.dart';
import 'package:shared_preferences/shared_preferences.dart';

export 'registration_client.dart' show RegistrationException;

class RegistrationService {
  RegistrationService._();
  static final RegistrationService instance = RegistrationService._();

  static bool get enabled => RegistrationClient.enabled;
  static const int threeMonthsDays = 90;
  static const String _keyFirstLaunchAt = 'ainapp_first_launch_at';
  static const String _keyThreeMonthPopupDismissed = 'ainapp_3m_popup_shown';
  static const String _keyRegistered = 'ainapp_email_verified_v2';
  static const String _keyNome = 'ainapp_reg_nome';
  static const String _keyCognome = 'ainapp_reg_cognome';
  static const String _keyEmail = 'ainapp_reg_email';
  static const String _keyChallenge = 'ainapp_reg_pending_challenge';
  static const String _keyRegisteredAt = 'ainapp_reg_verified_at';
  static const String _keyHistoryJson = 'ainapp_reg_verified_history_json';

  final _loading = InFlight<void>();
  static const _client = RegistrationClient();
  bool _loaded = false;
  bool _isRegistered = false;
  bool _threeMonthPopupShown = false;
  String _nome = '';
  String _cognome = '';
  String _email = '';
  String? _pendingChallenge;
  String? _registeredAt;
  DateTime? _firstLaunchAt;
  List<Map<String, String>> _history = [];

  bool get isRegistered => _isRegistered;
  String get nome => _nome;
  String get cognome => _cognome;
  String get email => _email;
  bool get hasPendingChallenge => (_pendingChallenge ?? '').isNotEmpty;
  String? get registeredAt => _registeredAt;
  DateTime? get firstLaunchAt => _firstLaunchAt;
  List<Map<String, String>> get history => List.unmodifiable(
      _history.map((item) => Map<String, String>.unmodifiable(item)));

  Future<void> load() =>
      !enabled || _loaded ? Future<void>.value() : _loading.run(_load);

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    _firstLaunchAt =
        DateTime.tryParse(prefs.getString(_keyFirstLaunchAt) ?? '');
    if (_firstLaunchAt == null) {
      _firstLaunchAt = DateTime.now();
      await prefs.setString(
          _keyFirstLaunchAt, _firstLaunchAt!.toIso8601String());
    }
    _threeMonthPopupShown =
        prefs.getBool(_keyThreeMonthPopupDismissed) ?? false;
    _isRegistered = prefs.getBool(_keyRegistered) ?? false;
    _nome = prefs.getString(_keyNome) ?? '';
    _cognome = prefs.getString(_keyCognome) ?? '';
    _email = prefs.getString(_keyEmail) ?? '';
    _pendingChallenge = prefs.getString(_keyChallenge);
    _registeredAt = prefs.getString(_keyRegisteredAt);
    await prefs.remove('ainapp_reg_pending_code');
    final rawHistory = prefs.getString(_keyHistoryJson);
    if (rawHistory != null && rawHistory.isNotEmpty) {
      try {
        _history = (jsonDecode(rawHistory) as List)
            .map((e) => Map<String, String>.from(e as Map))
            .toList();
      } catch (_) {
        _history = [];
      }
    }
    _loaded = true;
  }

  // L'uso di Ainapp non dipende più dal numero di attività completate.
  // Mantiene la compatibilità con eventuali chiamanti precedenti.
  Future<bool> claimRegistrationInvitation(int completedCount) async => false;

  Future<bool> shouldShowThreeMonthPostSplashPopup() async {
    if (!enabled) return false;
    await load();
    if (_threeMonthPopupShown || _firstLaunchAt == null) return false;
    return DateTime.now().difference(_firstLaunchAt!).inDays >= threeMonthsDays;
  }

  Future<void> markThreeMonthPopupShown() async {
    if (!enabled) return;
    await load();
    final prefs = await SharedPreferences.getInstance();
    _threeMonthPopupShown = true;
    await prefs.setBool(_keyThreeMonthPopupDismissed, true);
  }

  Future<void> requestVerificationCode({
    required String nome,
    required String cognome,
    required String email,
  }) async {
    RegistrationClient.requireEnabled();
    await load();
    final cleanNome = nome.trim();
    final cleanCognome = cognome.trim();
    final cleanEmail = email.trim().toLowerCase();
    final result = await _client.call('sendRegistrationCodeEmail', {
      'nome': cleanNome,
      'cognome': cleanCognome,
      'email': cleanEmail,
    });
    final challenge = result['challengeId'];
    if (result['ok'] != true || challenge is! String || challenge.isEmpty) {
      throw const RegistrationException('Invio del codice non confermato.');
    }
    final prefs = await SharedPreferences.getInstance();
    _nome = cleanNome;
    _cognome = cleanCognome;
    _email = cleanEmail;
    _pendingChallenge = challenge;
    await prefs.setString(_keyNome, _nome);
    await prefs.setString(_keyCognome, _cognome);
    await prefs.setString(_keyEmail, _email);
    await prefs.setString(_keyChallenge, challenge);
  }

  Future<void> updateProfileOnly({
    required String nome,
    required String cognome,
  }) async {
    RegistrationClient.requireEnabled();
    await load();
    final cleanNome = nome.trim();
    final cleanCognome = cognome.trim();
    final prefs = await SharedPreferences.getInstance();
    _nome = cleanNome;
    _cognome = cleanCognome;
    await prefs.setString(_keyNome, _nome);
    await prefs.setString(_keyCognome, _cognome);
  }

  Future<bool> beginEmailChange({
    required String nome,
    required String cognome,
    required String newEmail,
  }) async {
    RegistrationClient.requireEnabled();
    await load();
    final cleanNome = nome.trim();
    final cleanCognome = cognome.trim();
    final cleanEmail = newEmail.trim().toLowerCase();
    final emailChanged = cleanEmail != _email.trim().toLowerCase();

    if (!emailChanged && _isRegistered) {
      await updateProfileOnly(nome: cleanNome, cognome: cleanCognome);
      return false;
    }

    final prefs = await SharedPreferences.getInstance();
    _isRegistered = false;
    _pendingChallenge = null;
    await prefs.setBool(_keyRegistered, false);
    await prefs.remove(_keyChallenge);

    await requestVerificationCode(
      nome: cleanNome,
      cognome: cleanCognome,
      email: cleanEmail,
    );
    return true;
  }

  Future<void> verifyEmailChange(String inputCode) async {
    RegistrationClient.requireEnabled();
    await load();
    final cleanCode = inputCode.trim();
    if (!hasPendingChallenge || !RegExp(r'^\d{5}$').hasMatch(cleanCode)) {
      throw const RegistrationException(
          'Richiedi e inserisci un codice a 5 cifre.');
    }
    final result = await _client.call('verifyRegistrationCode', {
      'email': _email,
      'challengeId': _pendingChallenge,
      'code': cleanCode,
    });
    if (result['ok'] != true) {
      throw const RegistrationException('Verifica non riuscita.');
    }
    final prefs = await SharedPreferences.getInstance();
    final nowIso = DateTime.now().toIso8601String();
    _registeredAt = nowIso;
    _history.add({
      'nome': _nome,
      'cognome': _cognome,
      'email': _email,
      'registeredAt': nowIso,
    });
    await prefs.setString(_keyRegisteredAt, nowIso);
    await prefs.setString(_keyHistoryJson, jsonEncode(_history));
    await prefs.setBool(_keyRegistered, true);
    _isRegistered = true;
    _pendingChallenge = null;
    await prefs.remove(_keyChallenge);
  }

  Future<void> verifyAndCompleteRegistration(String inputCode) async {
    RegistrationClient.requireEnabled();
    await load();
    if (_isRegistered) return;
    await verifyEmailChange(inputCode);
  }

  Future<String> buildTrackingSummary() async {
    await load();
    if (_history.isEmpty) return 'Nessuna registrazione tracciata.';
    return _history.asMap().entries.map((entry) {
      final item = entry.value;
      return '${entry.key + 1}. ${item['nome'] ?? ''} ${item['cognome'] ?? ''} - ${item['email'] ?? ''} (${item['registeredAt'] ?? ''})';
    }).join('\n');
  }
}
