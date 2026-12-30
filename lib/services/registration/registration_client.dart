import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

class RegistrationException implements Exception {
  const RegistrationException(this.message);
  final String message;
  @override
  String toString() => message;
}

class RegistrationClient {
  const RegistrationClient();

  /// Servizio sospeso: nessuna richiesta HTTP di registrazione o verifica.
  /// Cambiare soltanto quando il backend e il servizio email saranno riattivati.
  static bool get enabled => false;

  static void requireEnabled() {
    if (!enabled) {
      throw const RegistrationException(
          'Il servizio di registrazione è sospeso.');
    }
  }

  static const String _projectId = String.fromEnvironment(
    'AINAPP_FIREBASE_PROJECT_ID',
    defaultValue: 'ainapp-6ebde',
  );

  Future<Map<String, dynamic>> call(
    String function,
    Map<String, dynamic> data,
  ) async {
    requireEnabled();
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
        ? Uri.parse(
            'http://$emulatorHost:5001/$_projectId/europe-west1/$function')
        : Uri.https(
            'europe-west1-$_projectId.cloudfunctions.net', '/$function');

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
}
