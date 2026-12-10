import 'package:flutter/material.dart';
import '../main.dart';
import '../services/database_helper.dart';
import '../services/database_share_helper.dart';
import '../services/sync_service.dart';
import '../widgets/oneapp_top_header.dart';

class SyncLanScreen extends StatefulWidget {
  const SyncLanScreen({super.key});

  @override
  State<SyncLanScreen> createState() => _SyncLanScreenState();
}

class _SyncLanScreenState extends State<SyncLanScreen> {
  final _urlCtrl = TextEditingController();
  String _status = '';
  String? _lastSync;
  bool _syncing = false;

  @override
  void initState() {
    super.initState();
    _init();
  }

  Future<void> _init() async {
    final ep = await SyncService.instance.getEndpoint();
    final last = await SyncService.instance.getLastSync();
    if (!mounted) return;
    setState(() {
      _urlCtrl.text = ep;
      _lastSync = last;
    });
  }

  @override
  void dispose() {
    _urlCtrl.dispose();
    super.dispose();
  }

  Future<void> _runSync() async {
    setState(() {
      _syncing = true;
      _status = '';
    });
    await SyncService.instance.setEndpoint(_urlCtrl.text);
    final res = await SyncService.instance.syncScadenze();
    final last = await SyncService.instance.getLastSync();
    if (!mounted) return;
    setState(() {
      _syncing = false;
      _status = res;
      _lastSync = last;
    });
  }

  Future<void> _ricreaDatabase() async {
    final conferma = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Ricrea database locale'),
        content: const Text(
          'Verranno eliminati i dati locali salvati sul dispositivo e ricreato un database pulito. Vuoi procedere?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Annulla'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: kAppDanger,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Ricrea DB'),
          ),
        ],
      ),
    );
    if (conferma != true) return;

    try {
      await DatabaseHelper.instance.resetDatabase();
      if (!mounted) return;
      setState(() {
        _status = 'Database locale ricreato da zero correttamente.';
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Database ricreato da zero.')),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _status = 'Errore durante la ricreazione del database: $e';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: const OneAppTopHeader(subtitle: 'Sync LAN'),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          TextField(
            controller: _urlCtrl,
            decoration: const InputDecoration(
              labelText: 'URL endpoint LAN',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 16),
          SizedBox(
            height: 48,
            child: ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: kAppPrimary,
                foregroundColor: Colors.white,
              ),
              onPressed: _syncing ? null : _runSync,
              icon: _syncing
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                    )
                  : const Icon(Icons.sync),
              label: Text(_syncing ? 'Sincronizzazione...' : 'Sincronizza ora'),
            ),
          ),
          const SizedBox(height: 10),
          SizedBox(
            height: 48,
            child: OutlinedButton.icon(
              onPressed: () => DatabaseShareHelper.instance.mostraOpzioniInvioDatabase(context),
              icon: const Icon(Icons.share_outlined),
              label: const Text('Invia database (Email / WhatsApp)'),
            ),
          ),
          const SizedBox(height: 10),
          SizedBox(
            height: 48,
            child: OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                foregroundColor: kAppDanger,
                side: const BorderSide(color: kAppDanger),
              ),
              onPressed: _ricreaDatabase,
              icon: const Icon(Icons.restore),
              label: const Text('Ricrea database da zero'),
            ),
          ),
          if (_lastSync != null) ...[
            const SizedBox(height: 14),
            Text('Ultima sincronizzazione: $_lastSync', style: const TextStyle(color: Colors.black54)),
          ],
          if (_status.isNotEmpty) ...[
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: kAppAccentSoft,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(_status),
            ),
          ],
        ],
      ),
    );
  }
}
