import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

class RegistrationException implements Exception {
  const RegistrationException(this.message);
  final String message;
  @override
  String toString() => message;
}

class RegistrationService {
  RegistrationService._();
  static final RegistrationService instance = RegistrationService._();

  static const int maxFreeCompletedTasks = 2;
  static const int threeMonthsDays = 90;
  static const String _projectId = String.fromEnvironment(
    'AINAPP_FIREBASE_PROJECT_ID',
    defaultValue: 'ainapp-6ebde',
  );
  static const String _keyFirstLaunchAt = 'ainapp_first_launch_at';
  static const String _keyThreeMonthPopupDismissed = 'ainapp_3m_popup_shown';
  static const String _keyInviteShown = 'ainapp_registration_invite_2_shown';
  static const String _keyRegistered = 'ainapp_email_verified_v2';
  static const String _keyNome = 'ainapp_reg_nome';
  static const String _keyCognome = 'ainapp_reg_cognome';
  static const String _keyEmail = 'ainapp_reg_email';
  static const String _keyChallenge = 'ainapp_reg_pending_challenge';
  static const String _keyRegisteredAt = 'ainapp_reg_verified_at';
  static const String _keyHistoryJson = 'ainapp_reg_verified_history_json';

  bool _loaded = false;
  bool _isRegistered = false;
  bool _inviteShown = false;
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
  List<Map<String, String>> get history => List.unmodifiable(_history);

  Future<void> load() async {
    if (_loaded) return;
    final prefs = await SharedPreferences.getInstance();
    _firstLaunchAt = DateTime.tryParse(prefs.getString(_keyFirstLaunchAt) ?? '');
    if (_firstLaunchAt == null) {
      _firstLaunchAt = DateTime.now();
      await prefs.setString(_keyFirstLaunchAt, _firstLaunchAt!.toIso8601String());
    }
    _threeMonthPopupShown = prefs.getBool(_keyThreeMonthPopupDismissed) ?? false;
    _inviteShown = prefs.getBool(_keyInviteShown) ?? false;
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

  Future<bool> claimRegistrationInvitation(int completedCount) async {
    await load();
    if (_isRegistered || _inviteShown || completedCount < maxFreeCompletedTasks) {
      return false;
    }
    _inviteShown = true;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_keyInviteShown, true);
    return true;
  }

  Future<bool> shouldShowThreeMonthPostSplashPopup() async {
    await load();
    if (_threeMonthPopupShown || _firstLaunchAt == null) return false;
    return DateTime.now().difference(_firstLaunchAt!).inDays >= threeMonthsDays;
  }

  Future<void> markThreeMonthPopupShown() async {
    await load();
    final prefs = await SharedPreferences.getInstance();
    _threeMonthPopupShown = true;
    await prefs.setBool(_keyThreeMonthPopupDismissed, true);
  }

  Future<Map<String, dynamic>> _call(
    String function,
    Map<String, dynamic> data,
  ) async {
    if (!RegExp(r'^[a-z][a-z0-9-]{4,29}$').hasMatch(_projectId)) {
      throw const RegistrationException(
        'Il servizio email non è ancora configurato. Riprova più tardi.',
      );
    }

    const emulatorHost = String.fromEnvironment(
      'AINAPP_EMULATOR_HOST',
      defaultValue: '10.0.2.2',
    );
    const useEmulator = bool.fromEnvironment(
      'AINAPP_USE_EMULATOR',
      defaultValue: false,
    );
    final uri = (kDebugMode && useEmulator)
        ? Uri.parse('http://$emulatorHost:5001/$_projectId/europe-west1/$function')
        : Uri.https('europe-west1-$_projectId.cloudfunctions.net', '/$function');

    try {
      final response = await http
          .post(
            uri,
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({'data': data}),
          )
          .timeout(const Duration(seconds: 45));
      final body = jsonDecode(response.body);
      if (body is! Map) {
        throw const RegistrationException('Risposta del servizio non valida.');
      }
      final error = body['error'];
      if (error is Map) {
        throw RegistrationException(
          error['message']?.toString() ?? 'Operazione non riuscita. Riprova.',
        );
      }
      if (response.statusCode != 200 || body['result'] is! Map) {
        throw const RegistrationException('Servizio email non disponibile.');
      }
      return Map<String, dynamic>.from(body['result'] as Map);
    } on RegistrationException {
      rethrow;
    } catch (_) {
      throw const RegistrationException(
        'Connessione al servizio email non riuscita. Controlla Internet e riprova.',
      );
    }
  }

  Future<void> requestVerificationCode({
    required String nome,
    required String cognome,
    required String email,
  }) async {
    await load();
    final cleanNome = nome.trim();
    final cleanCognome = cognome.trim();
    final cleanEmail = email.trim().toLowerCase();
    final result = await _call('sendRegistrationCodeEmail', {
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
    await load();
    final cleanCode = inputCode.trim();
    if (!hasPendingChallenge || !RegExp(r'^\d{5}$').hasMatch(cleanCode)) {
      throw const RegistrationException('Richiedi e inserisci un codice a 5 cifre.');
    }
    final result = await _call('verifyRegistrationCode', {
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
