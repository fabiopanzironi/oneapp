import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import '../models/scadenza.dart';
import 'database_helper.dart';

class SyncService {
  SyncService._();
  static final SyncService instance = SyncService._();

  static const _keyEndpoint = 'lan_sync_endpoint';
  static const _keyLastSync = 'lan_last_sync';

  Future<String> getEndpoint() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_keyEndpoint) ?? 'http://192.168.1.100:8080/api/sync';
  }

  Future<void> setEndpoint(String url) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyEndpoint, url.trim());
  }

  Future<String?> getLastSync() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_keyLastSync);
  }

  Future<String> syncScadenze() async {
    final endpoint = await getEndpoint();
    final scadenze = await DatabaseHelper.instance.getAllScadenze();

    final payload = {
      'device': 'OneApp',
      'timestamp': DateTime.now().toIso8601String(),
      'count': scadenze.length,
      'scadenze': scadenze.map((s) => s.toMap()).toList(),
    };

    try {
      final res = await http
          .post(
            Uri.parse(endpoint),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode(payload),
          )
          .timeout(const Duration(seconds: 6));

      if (res.statusCode >= 200 && res.statusCode < 300) {
        final nowStr = DateTime.now().toIso8601String();
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString(_keyLastSync, nowStr);
        for (final s in scadenze) {
          if (!s.synced) {
            await DatabaseHelper.instance.updateScadenza(s.copyWith(synced: true));
          }
        }
        return 'Sincronizzazione completata (${scadenze.length} scadenze).';
      }
      return 'Endpoint ha risposto con codice ${res.statusCode}.';
    } catch (e) {
      return 'Impossibile raggiungere $endpoint ($e). Verifica che il server LAN sia attivo.';
    }
  }
}
