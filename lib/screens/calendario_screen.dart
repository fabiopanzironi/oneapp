import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../main.dart';
import '../models/scadenza.dart';
import '../services/database_helper.dart';
import '../widgets/oneapp_top_header.dart';
import 'modifica_scadenza_screen.dart';

class CalendarioScreen extends StatefulWidget {
  const CalendarioScreen({super.key});

  @override
  State<CalendarioScreen> createState() => _CalendarioScreenState();
}

class _CalendarioScreenState extends State<CalendarioScreen> {
  List<Scadenza> _scadenze = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final list = await DatabaseHelper.instance.getAllScadenze();
    if (!mounted) return;
    setState(() {
      _scadenze = list;
      _loading = false;
    });
  }

  bool _isAssetPath(String path) => path.replaceAll(r'\', '/').trim().startsWith('assets/');

  String _normalizePath(String path) => path.replaceAll(r'\', '/').trim();

  Widget _buildAttivitaIcona(Scadenza s) {
    final fallback = Icon(
      s.isEntrata ? Icons.arrow_downward : Icons.event,
      color: s.eseguita ? Colors.grey : kAppPrimary,
      size: 32,
    );

    final path = s.imagePath;
    if (path == null || path.trim().isEmpty) {
      return SizedBox(width: 40, height: 40, child: Center(child: fallback));
    }

    Widget img;
    if (_isAssetPath(path)) {
      img = Image.asset(
        _normalizePath(path),
        width: 40,
        height: 40,
        fit: BoxFit.contain,
        errorBuilder: (_, __, ___) => Center(child: fallback),
      );
    } else if (kIsWeb) {
      img = Image.network(
        path,
        width: 40,
        height: 40,
        fit: BoxFit.contain,
        errorBuilder: (_, __, ___) => Center(child: fallback),
      );
    } else {
      img = Image.file(
        File(path),
        width: 40,
        height: 40,
        fit: BoxFit.contain,
        errorBuilder: (_, __, ___) => Center(child: fallback),
      );
    }

    return SizedBox(width: 40, height: 40, child: Center(child: img));
  }

  @override
  Widget build(BuildContext context) {
    final df = DateFormat('dd/MM/yyyy');
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: const OneAppTopHeader(subtitle: 'Calendario'),
      body: _loading
          ? const Center(child: CircularProgressIndicator(color: kAppPrimary))
          : RefreshIndicator(
              onRefresh: _load,
              child: _scadenze.isEmpty
                  ? const Center(child: Text('Nessuna scadenza in calendario'))
                  : ListView.builder(
                      padding: const EdgeInsets.all(16),
                      itemCount: _scadenze.length,
                      itemBuilder: (ctx, i) {
                        final s = _scadenze[i];
                        return Card(
                          color: Colors.white,
                          margin: const EdgeInsets.only(bottom: 10),
                          child: ListTile(
                            onTap: () async {
                              final updated = await Navigator.of(context).push<bool>(
                                MaterialPageRoute(
                                  builder: (_) => ModificaScadenzaScreen(scadenza: s),
                                ),
                              );
                              if (updated == true) {
                                await _load();
                              }
                            },
                            leading: _buildAttivitaIcona(s),
                            title: Text(
                              s.titolo,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                decoration: s.eseguita ? TextDecoration.lineThrough : null,
                              ),
                            ),
                            subtitle: Text(
                              '${df.format(s.dataScadenza)} • ${s.categoria} • ${s.importoFormattato}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        );
                      },
                    ),
            ),
    );
  }
}
