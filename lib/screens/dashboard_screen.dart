import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../main.dart';
import '../models/scadenza.dart';
import '../services/alarm_service.dart';
import '../services/category_service.dart';
import '../services/database_helper.dart';
import '../widgets/oneapp_top_header.dart';
import 'modifica_scadenza_screen.dart';
import 'nuova_scadenza_screen.dart';

class DashboardScreen extends StatefulWidget {
  final VoidCallback onOpenSync;
  const DashboardScreen({super.key, required this.onOpenSync});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  static const Color _rossoScadutaNonConfermata = Color(0xFF990A2C);
  static const Color _bluNonScaduta = Color(0xFF1565C0);

  List<Scadenza> _scadenze = [];
  List<String> _categorie = [];
  String _filtroCategoria = 'Tutte';
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  bool _isScaduta(Scadenza s) {
    final now = DateTime.now();
    final oggi = DateTime(now.year, now.month, now.day);
    final dataScad = DateTime(
      s.dataScadenza.year,
      s.dataScadenza.month,
      s.dataScadenza.day,
    );
    return dataScad.isBefore(oggi);
  }

  Color _coloreIconaScadenza(Scadenza s) {
    if (_isScaduta(s)) {
      return s.eseguita ? Colors.grey : _rossoScadutaNonConfermata;
    }
    return s.attiva ? _bluNonScaduta : Colors.grey.shade400;
  }

  bool _isAssetPath(String path) {
    final normalized = path.replaceAll(r'\', '/').trim();
    return normalized.startsWith('assets/');
  }

  String _normalizePath(String path) => path.replaceAll(r'\', '/').trim();

  Future<void> _loadData() async {
    setState(() => _loading = true);
    try {
      final results = await Future.wait([
        DatabaseHelper.instance
            .getAllScadenze()
            .timeout(const Duration(seconds: 4), onTimeout: () => <Scadenza>[]),
        CategoryService.instance
            .getCategories()
            .timeout(const Duration(seconds: 4), onTimeout: () => <String>[]),
      ]);
      if (!mounted) return;
      final scadenze = results[0] as List<Scadenza>;
      final cats = results[1] as List<String>;
      setState(() {
        _scadenze = scadenze;
        _categorie = cats;
        if (_filtroCategoria != 'Tutte' && !_categorie.contains(_filtroCategoria)) {
          _filtroCategoria = 'Tutte';
        }
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _scadenze = [];
        _categorie = [];
        _filtroCategoria = 'Tutte';
        _loading = false;
      });
    }
  }

  Future<void> _aggiungiCategoria() async {
    await CategoryService.instance.showAddCategoryDialog(
      context,
      onCreated: (created) async {
        await _loadData();
        if (!mounted) return;
        setState(() => _filtroCategoria = created);
      },
    );
  }

  Future<void> _gestisciCategorie() async {
    await CategoryService.instance.showManageCategoriesDialog(
      context,
      onChanged: () async {
        await _loadData();
      },
    );
  }

  Future<void> _eliminaCategoriaChip(String cat) async {
    final count = await CategoryService.instance.countAssociatedActivities(cat);
    if (count > 0) {
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Eliminazione non consentita'),
          content: Text(
            'La categoria "$cat" ha $count attività associate e non può essere eliminata.',
          ),
          actions: [
            ElevatedButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('OK'),
            ),
          ],
        ),
      );
      return;
    }

    if (!mounted) return;
    final conferma = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Conferma eliminazione'),
        content: Text('Vuoi davvero eliminare la categoria "$cat"?'),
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
            child: const Text('Elimina'),
          ),
        ],
      ),
    );
    if (conferma != true) return;

    final deleted = await CategoryService.instance.deleteCategory(cat);
    await _loadData();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          deleted
              ? 'Categoria "$cat" eliminata.'
              : 'Impossibile eliminare "$cat": ha attività associate.',
        ),
      ),
    );
  }

  Future<void> _eliminaAttivitaConConferma(Scadenza s) async {
    if (s.id == null) return;
    final conferma = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Conferma eliminazione'),
        content: Text('Vuoi davvero eliminare l\'attività "${s.titolo}"?'),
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
            child: const Text('Elimina'),
          ),
        ],
      ),
    );
    if (conferma != true) return;

    await DatabaseHelper.instance.deleteScadenza(s.id!);
    await AlarmService.instance.cancelAlarmForScadenza(s.id!);
    await _loadData();
  }

  Future<void> _modificaScadenza(Scadenza s) async {
    final updated = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => ModificaScadenzaScreen(scadenza: s)),
    );
    if (updated == true) {
      await _loadData();
    }
  }

  Future<void> _toggleEseguito(Scadenza s) async {
    final updated = s.copyWith(eseguita: !s.eseguita);
    await DatabaseHelper.instance.updateScadenza(updated);
    await AlarmService.instance.scheduleAlarmForScadenza(updated);
    await _loadData();
  }

  String _testoImportoChiaro(Scadenza s) {
    final raw = s.importoFormattato.trim();
    if (raw.isEmpty || raw.toLowerCase().contains('da definire')) {
      return 'Importo non indicato';
    }
    return raw;
  }

  @override
  Widget build(BuildContext context) {
    final aperteAttive = _scadenze.where((s) => !s.eseguita && s.attiva).toList();
    final now = DateTime.now();
    final inAllerta = aperteAttive
        .where((s) => s.dataScadenza.difference(now).inDays <= 7)
        .length;

    final filtrate = _filtroCategoria == 'Tutte'
        ? _scadenze
        : _scadenze.where((s) => s.categoria == _filtroCategoria).toList();

    final filterItems = ['Tutte', ..._categorie];

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: OneAppTopHeader(
        actions: [
          IconButton(
            icon: const Icon(Icons.folder_open),
            tooltip: 'Gestisci Categorie',
            onPressed: _gestisciCategorie,
          ),
          IconButton(
            icon: const Icon(Icons.sync),
            tooltip: 'Sincronizzazione / Invio DB',
            onPressed: widget.onOpenSync,
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _loadData,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            _summaryCard(
              'In allerta (entro 7 giorni)',
              '$inAllerta',
              const Color(0xFFE3F2FD),
              kAppPrimary,
              extraInfo: _loading
                  ? 'Caricamento...'
                  : 'Categorie: ${_categorie.length} • Attività: ${_scadenze.length} • Aperte: ${aperteAttive.length}',
            ),
            const SizedBox(height: 14),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text('Categorie', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                TextButton.icon(
                  onPressed: _aggiungiCategoria,
                  icon: const Icon(Icons.add, size: 18),
                  label: const Text('Nuova'),
                ),
              ],
            ),
            const SizedBox(height: 6),
            SizedBox(
              height: 40,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: filterItems.length,
                separatorBuilder: (_, __) => const SizedBox(width: 8),
                itemBuilder: (context, index) {
                  final cat = filterItems[index];
                  final selected = _filtroCategoria == cat;
                  final canDelete = cat != 'Tutte' &&
                      !_scadenze.any((s) => s.categoria.trim().toLowerCase() == cat.toLowerCase());
                  return InputChip(
                    label: Text(cat),
                    selected: selected,
                    selectedColor: const Color(0xFF37474F),
                    backgroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(20),
                      side: BorderSide(color: Colors.grey.shade300),
                    ),
                    labelStyle: TextStyle(
                      color: selected ? Colors.white : Colors.black87,
                      fontWeight: FontWeight.w600,
                    ),
                    onPressed: () => setState(() => _filtroCategoria = cat),
                    onDeleted: canDelete ? () => _eliminaCategoriaChip(cat) : null,
                    deleteIconColor: selected ? Colors.white70 : kAppDanger,
                  );
                },
              ),
            ),
            const SizedBox(height: 16),
            if (filtrate.isEmpty)
              Container(
                padding: const EdgeInsets.symmetric(vertical: 48, horizontal: 20),
                decoration: BoxDecoration(
                  color: Colors.grey.shade50,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: Colors.grey.shade200),
                ),
                child: Column(
                  children: [
                    const Icon(Icons.inbox_outlined, size: 48, color: kAppPrimary),
                    const SizedBox(height: 12),
                    const Text(
                      'Nessuna attività presente',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: kAppPrimary,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      _categorie.isEmpty
                          ? 'Crea prima una categoria con "Nuova" oppure tocca "Nuova Scadenza".'
                          : 'Tocca "Nuova Scadenza" in basso per inserire la prima.',
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: Colors.black54),
                    ),
                  ],
                ),
              )
            else
              ...filtrate.map((s) => _scadenzaTile(s)),
            const SizedBox(height: 80),
          ],
        ),
      ),
      floatingActionButton: Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewPadding.bottom + 8),
        child: FloatingActionButton.extended(
          onPressed: () async {
            final created = await Navigator.of(context).push<bool>(
              MaterialPageRoute(builder: (_) => const NuovaScadenzaScreen()),
            );
            if (created == true) {
              await _loadData();
            }
          },
          icon: const Icon(Icons.add),
          label: const Text(
            'Nuova Scadenza',
            style: TextStyle(fontWeight: FontWeight.bold),
          ),
        ),
      ),
    );
  }

  Widget _summaryCard(
    String title,
    String value,
    Color bg,
    Color accent, {
    String? extraInfo,
  }) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: TextStyle(color: accent, fontSize: 13, fontWeight: FontWeight.w600)),
          const SizedBox(height: 6),
          Text(value, style: TextStyle(color: accent, fontSize: 24, fontWeight: FontWeight.bold)),
          if (extraInfo != null) ...[
            const SizedBox(height: 6),
            Text(
              extraInfo,
              style: TextStyle(color: accent.withOpacity(0.85), fontSize: 12, fontWeight: FontWeight.w500),
            ),
          ],
        ],
      ),
    );
  }

  Widget _leadingScadenza(Scadenza s) {
    final tint = _coloreIconaScadenza(s);
    final fallbackIcon = Icon(
      ((s.svegliaAttiva || s.svegliaAnticipoAttiva) && s.attiva)
          ? Icons.alarm
          : (s.isEntrata ? Icons.arrow_downward : Icons.credit_card),
      color: tint,
      size: 36,
    );

    final path = s.imagePath;
    if (path == null || path.trim().isEmpty) {
      return SizedBox(width: 44, height: 44, child: Center(child: fallbackIcon));
    }

    final isAsset = _isAssetPath(path);
    Widget imgWidget;
    if (isAsset) {
      imgWidget = Image.asset(
        _normalizePath(path),
        width: 44,
        height: 44,
        fit: BoxFit.contain,
        errorBuilder: (_, __, ___) => Center(child: fallbackIcon),
      );
    } else if (kIsWeb) {
      imgWidget = Image.network(
        path,
        width: 44,
        height: 44,
        fit: BoxFit.contain,
        errorBuilder: (_, __, ___) => Center(child: fallbackIcon),
      );
    } else {
      imgWidget = Image.file(
        File(path),
        width: 44,
        height: 44,
        fit: BoxFit.contain,
        errorBuilder: (_, __, ___) => Center(child: fallbackIcon),
      );
    }

    return SizedBox(width: 44, height: 44, child: Center(child: imgWidget));
  }

  Widget _scadenzaTile(Scadenza s) {
    final df = DateFormat('dd/MM/yyyy');
    final statoTag = !s.attiva ? ' • Disattivata' : '';
    final importoTesto = _testoImportoChiaro(s);
    final infoEstesa =
        '${s.categoria} • Scade ${df.format(s.dataScadenza)} • $importoTesto • ${s.periodicita}$statoTag';

    return Card(
      color: Colors.white,
      elevation: 0,
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: Colors.grey.shade300),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: () => _modificaScadenza(s),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  _leadingScadenza(s),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          s.titolo,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                            color: Colors.black87,
                            decoration: (s.eseguita || !s.attiva) ? TextDecoration.lineThrough : null,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          infoEstesa,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 12.5, color: Colors.grey.shade700),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Divider(height: 1, thickness: 1, color: Colors.grey.shade200),
              const SizedBox(height: 10),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  if (s.id != null)
                    IconButton(
                      icon: const Icon(Icons.delete_outline, color: kAppDanger, size: 22),
                      tooltip: 'Elimina attività',
                      visualDensity: VisualDensity.compact,
                      onPressed: () => _eliminaAttivitaConConferma(s),
                    ),
                  const SizedBox(width: 8),
                  FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: s.eseguita ? Colors.grey.shade300 : _bluNonScaduta,
                      foregroundColor: s.eseguita ? Colors.black87 : Colors.white,
                      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    onPressed: () => _toggleEseguito(s),
                    child: Text(
                      s.eseguita ? 'Riapri' : 'Esegui',
                      maxLines: 1,
                      softWrap: false,
                      style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
