import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import '../models/scadenza.dart';

class LanSyncService {
  static const _keyBaseUrl = 'ainapp_lan_sql_api_url';
  static const _keyLastSync = 'ainapp_lan_last_sync_utc';

  Future<String> getBaseUrl() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_keyBaseUrl) ?? 'http://192.168.1.50:5055';
  }

  Future<void> setBaseUrl(String url) async {
    final prefs = await SharedPreferences.getInstance();
    var clean = url.trim();
    if (clean.endsWith('/')) {
      clean = clean.substring(0, clean.length - 1);
    }
    await prefs.setString(_keyBaseUrl, clean);
  }

  Future<String?> getLastSyncLabel() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_keyLastSync);
  }

  Future<bool> testConnessione() async {
    final baseUrl = await getBaseUrl();
    final resp = await http.get(Uri.parse('$baseUrl/api/health')).timeout(const Duration(seconds: 4));
    return resp.statusCode == 200;
  }

  Future<List<Scadenza>> sincronizza(List<Scadenza> locali) async {
    final prefs = await SharedPreferences.getInstance();
    final baseUrl = await getBaseUrl();
    final lastSyncStr = prefs.getString(_keyLastSync);
    final lastSync = lastSyncStr != null ? DateTime.parse(lastSyncStr) : null;

    final daInviare = lastSync == null
        ? locali
        : locali.where((s) => !s.synced || s.updatedAt.isAfter(lastSync)).toList();

    if (daInviare.isNotEmpty) {
      final pushResp = await http
          .post(
            Uri.parse('$baseUrl/api/sync'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode(daInviare.map((e) => e.toJson()).toList()),
          )
          .timeout(const Duration(seconds: 6));
      if (pushResp.statusCode != 200) {
        throw Exception('Errore invio dati a SQL Server (${pushResp.statusCode})');
      }
    }

    final pullUri = Uri.parse('$baseUrl/api/sync').replace(
      queryParameters: lastSync != null ? {'since': lastSync.toUtc().toIso8601String()} : null,
    );
    final pullResp = await http.get(pullUri).timeout(const Duration(seconds: 6));
    if (pullResp.statusCode != 200) {
      throw Exception('Errore lettura dati da SQL Server (${pullResp.statusCode})');
    }

    final decoded = jsonDecode(pullResp.body) as Map<String, dynamic>;
    final serverTime = decoded['serverTime'] as String;
    final remoteList = (decoded['items'] as List)
        .map((e) => Scadenza.fromJson(e as Map<String, dynamic>))
        .toList();

    final mappa = {for (final item in locali) item.id: item};
    for (final rem in remoteList) {
      final loc = mappa[rem.id];
      if (loc == null || rem.updatedAt.isAfter(loc.updatedAt) || rem.updatedAt.isAtSameMomentAs(loc.updatedAt)) {
        mappa[rem.id] = rem;
      }
    }

    await prefs.setString(_keyLastSync, serverTime);
    return mappa.values.toList();
  }
}
