import 'package:flutter/material.dart';
import '../services/lan_sync_service.dart';

class LanSyncScreen extends StatefulWidget {
  final LanSyncService syncService;
  final int totaleRecordLocali;
  final Future<void> Function() onEseguiSync;

  const LanSyncScreen({
    super.key,
    required this.syncService,
    required this.totaleRecordLocali,
    required this.onEseguiSync,
  });

  @override
  State<LanSyncScreen> createState() => _LanSyncScreenState();
}

class _LanSyncScreenState extends State<LanSyncScreen> {
  final _urlCtrl = TextEditingController();
  bool _loading = false;
  String? _lastSync;
  String _esitoTest = 'Pronto per la verifica su rete Wi-Fi locale (LAN)';
  bool? _testOk;

  @override
  void initState() {
    super.initState();
    _caricaConfig();
  }

  Future<void> _caricaConfig() async {
    final url = await widget.syncService.getBaseUrl();
    final last = await widget.syncService.getLastSyncLabel();
    if (!mounted) return;
    setState(() {
      _urlCtrl.text = url;
      _lastSync = last;
    });
  }

  Future<void> _salvaETesta() async {
    setState(() {
      _loading = true;
      _esitoTest = 'Connessione al backend SQL Server in corso...';
    });
    await widget.syncService.setBaseUrl(_urlCtrl.text);
    try {
      final ok = await widget.syncService.testConnessione();
      if (!mounted) return;
      setState(() {
        _testOk = ok;
        _esitoTest = ok
            ? 'Connesso correttamente al PC SQL Server!'
            : 'Il server ha risposto con un errore.';
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _testOk = false;
        _esitoTest = 'Server non raggiungibile. Verifica IP, porta 5055 e stessa rete Wi-Fi.';
      });
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _avviaSyncCompleta() async {
    setState(() => _loading = true);
    await widget.syncService.setBaseUrl(_urlCtrl.text);
    await widget.onEseguiSync();
    await _caricaConfig();
    if (mounted) setState(() => _loading = false);
  }

  @override
  void dispose() {
    _urlCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.lan, color: Colors.indigo, size: 28),
                      const SizedBox(width: 10),
                      const Expanded(
                        child: Text(
                          'Sincronizzazione LAN SQL Server',
                          style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                        ),
                      ),
                      Chip(
                        avatar: Icon(
                          _testOk == true ? Icons.check_circle : Icons.storage,
                          size: 16,
                          color: _testOk == true ? Colors.green : Colors.indigo,
                        ),
                        label: Text('SQLite: ${widget.totaleRecordLocali} record'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'OneApp funziona sempre offline con il database SQLite locale del telefono. '
                    'Quando sei connesso al Wi-Fi di casa/ufficio puoi sincronizzare i dati con SQL Server sul PC.',
                    style: TextStyle(color: Colors.black87, fontSize: 13),
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: _urlCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Indirizzo IP Backend SQL Server (LAN)',
                      hintText: 'http://192.168.1.50:5055',
                      prefixIcon: Icon(Icons.computer),
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: _loading ? null : _salvaETesta,
                          icon: const Icon(Icons.network_check),
                          label: const Text('Salva & Testa Connessione'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: FilledButton.icon(
                          onPressed: _loading ? null : _avviaSyncCompleta,
                          icon: _loading
                              ? const SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                                )
                              : const Icon(Icons.sync),
                          label: const Text('Sincronizza Ora'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Card(
            color: _testOk == true
                ? Colors.green.shade50
                : (_testOk == false ? Colors.orange.shade50 : null),
            child: ListTile(
              leading: Icon(
                _testOk == true
                    ? Icons.cloud_done
                    : (_testOk == false ? Icons.wifi_off : Icons.info_outline),
                color: _testOk == true ? Colors.green : (_testOk == false ? Colors.orange : Colors.indigo),
              ),
              title: Text(_esitoTest, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
              subtitle: Text(
                _lastSync != null
                    ? 'Ultima sincronizzazione UTC: $_lastSync'
                    : 'Nessuna sincronizzazione LAN eseguita finora (modalità locale attiva)',
              ),
            ),
          ),
        ],
      ),
    );
  }
}
