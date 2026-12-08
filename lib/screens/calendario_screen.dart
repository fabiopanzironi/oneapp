import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../main.dart';
import '../models/scadenza.dart';
import '../services/database_helper.dart';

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

  @override
  Widget build(BuildContext context) {
    final df = DateFormat('dd/MM/yyyy');
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(title: const Text('Calendario')),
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
                            leading: CircleAvatar(
                              backgroundColor: s.eseguita ? Colors.grey : kAppPrimary,
                              child: const Icon(Icons.event, color: Colors.white, size: 20),
                            ),
                            title: Text(
                              s.titolo,
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                decoration: s.eseguita ? TextDecoration.lineThrough : null,
                              ),
                            ),
                            subtitle: Text(
                              '${df.format(s.dataScadenza)} • ${s.categoria} • ${s.importoFormattato}',
                            ),
                          ),
                        );
                      },
                    ),
            ),
    );
  }
}
