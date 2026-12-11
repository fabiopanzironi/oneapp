import 'dart:io';
import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;
import '../main.dart';
import '../services/database_helper.dart';
import '../services/database_share_helper.dart';
import '../widgets/oneapp_top_header.dart';

class SyncLanScreen extends StatefulWidget {
  const SyncLanScreen({super.key});

  @override
  State<SyncLanScreen> createState() => _SyncLanScreenState();
}

class _SyncLanScreenState extends State<SyncLanScreen> {
  String _status = '';
  bool _importing = false;

  Future<void> _avviaFlussoImportazione() async {
    setState(() {
      _importing = true;
      _status = '';
    });

    try {
      final confermaBackup = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Backup obbligatorio prima di importare'),
          content: const Text(
            'Prima di importare un file database esterno, il sistema invierà/condividerà via email una copia di sicurezza del database attuale.\n\nVuoi procedere con l\'invio del backup attuale?',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Annulla'),
            ),
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: kAppPrimary,
                foregroundColor: Colors.white,
              ),
              onPressed: () => Navigator.pop(ctx, true),
              icon: const Icon(Icons.email_outlined),
              label: const Text('Invia DB attuale'),
            ),
          ],
        ),
      );

      if (confermaBackup != true || !mounted) {
        setState(() => _importing = false);
        return;
      }

      final backupFile = await DatabaseShareHelper.instance.inviaDatabasePrimaDiImportare(context);
      if (!mounted) return;

      final proseguiDopoInvio = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Conferma invio backup'),
          content: Text(
            'Backup salvato in:\n${backupFile.path}\n\nHai completato l\'invio via email del database attuale e vuoi selezionare il file .db da importare?',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Interrompi'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Scegli file .db'),
            ),
          ],
        ),
      );

      if (proseguiDopoInvio != true || !mounted) {
        setState(() => _importing = false);
        return;
      }

      final File? fileScelto = await DatabaseShareHelper.instance.selezionaFileDatabase(context);
      if (fileScelto == null || !mounted) {
        setState(() => _importing = false);
        return;
      }

      final check = await DatabaseHelper.instance.inspectExternalDatabase(fileScelto.path);
      if (!mounted) return;

      bool replaceExisting = true;
      final confermaImport = await showDialog<bool>(
        context: context,
        builder: (ctx) => StatefulBuilder(
          builder: (ctx, setDlgState) => AlertDialog(
            title: Row(
              children: [
                Icon(
                  check.structureMatches ? Icons.check_circle_outline : Icons.warning_amber_rounded,
                  color: check.structureMatches ? Colors.green : Colors.orange,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    check.structureMatches
                        ? 'Struttura database compatibile'
                        : 'Struttura database differente',
                  ),
                ),
              ],
            ),
            content: SizedBox(
              width: 440,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'File: ${p.basename(fileScelto.path)}\n'
                      'Contenuto rilevato: ${check.externalScadenzeCount} scadenze, '
                      '${check.externalCardsCount} card, ${check.externalCategorieCount} categorie.',
                      style: const TextStyle(fontSize: 13),
                    ),
                    const SizedBox(height: 10),
                    if (!check.structureMatches) ...[
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: Colors.orange.shade50,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: Colors.orange.shade300),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Attenzione: la struttura non è identica a quella attuale. I dati compatibili verranno comunque importati adattando le colonne:',
                              style: TextStyle(fontWeight: FontWeight.w600, fontSize: 12.5),
                            ),
                            const SizedBox(height: 6),
                            ...check.differences.map(
                              (d) => Padding(
                                padding: const EdgeInsets.only(bottom: 3),
                                child: Text('• $d', style: const TextStyle(fontSize: 12)),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 10),
                    ],
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Sostituisci dati locali esistenti'),
                      subtitle: const Text('Disattiva per aggiungere i record senza cancellare quelli attuali'),
                      value: replaceExisting,
                      onChanged: (v) => setDlgState(() => replaceExisting = v),
                    ),
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Annulla'),
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: kAppPrimary,
                  foregroundColor: Colors.white,
                ),
                onPressed: () => Navigator.pop(ctx, true),
                child: Text(
                  check.structureMatches ? 'Importa ora' : 'Importa comunque',
                ),
              ),
            ],
          ),
        ),
      );

      if (confermaImport != true || !mounted) {
        setState(() => _importing = false);
        return;
      }

      final res = await DatabaseHelper.instance.importFromExternalDatabase(
        fileScelto.path,
        replaceExisting: replaceExisting,
      );

      if (!mounted) return;
      setState(() {
        _importing = false;
        _status =
            'Importazione completata da ${p.basename(fileScelto.path)}:\n'
            '• Scadenze importate: ${res.scadenzeImported}\n'
            '• Card importate: ${res.cardsImported}\n'
            '• Categorie importate: ${res.categorieImported}';
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _importing = false;
        _status = 'Errore durante l\'importazione del database: $e';
      });
    }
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
      appBar: const OneAppTopHeader(subtitle: 'Database'),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: const Color(0xFFE3F2FD),
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.storage, color: kAppPrimary, size: 26),
                SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'Gestisci il database locale SQLite: puoi esportare e inviare il file .db oppure importare un database lavorato su PC (con backup automatico preventivo via email e verifica della struttura).',
                    style: TextStyle(fontSize: 13, color: Colors.black87),
                  ),
                ),
              ],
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
              onPressed: _importing ? null : _avviaFlussoImportazione,
              icon: _importing
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                    )
                  : const Icon(Icons.file_upload_outlined),
              label: Text(_importing ? 'Importazione in corso...' : 'Importa database (.db)'),
            ),
          ),
          const SizedBox(height: 10),
          SizedBox(
            height: 48,
            child: OutlinedButton.icon(
              onPressed: () => DatabaseShareHelper.instance.mostraOpzioniInvioDatabase(context),
              icon: const Icon(Icons.share_outlined),
              label: const Text('Esporta / Invia database (Email / WhatsApp)'),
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
