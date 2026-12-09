import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../main.dart';
import '../models/scadenza.dart';
import '../services/alarm_service.dart';
import '../services/category_service.dart';
import '../services/database_helper.dart';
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
    final normalized = path.replaceAll('\\', '/').trim();
    return normalized.startsWith('assets/');
  }

  String _normalizePath(String path) => path.replaceAll('\\', '/').trim();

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
    final msg = await CategoryService.instance.deleteCategoryIfUnused(cat);
    await _loadData();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(msg)),
    );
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

  Future<void> _gestisciSerie(Scadenza s) async {
    if (s.serieId == null) return;
    await showModalBottomSheet(
      context: context,
      backgroundColor: Colors.white,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.edit, color: kAppPrimary),
              title: const Text('Modifica descrizione e dettagli'),
              subtitle: const Text('Cambia descrizione/titolo, importo, data, sveglia o stato'),
              onTap: () async {
                Navigator.pop(ctx);
                await _modificaScadenza(s);
              },
            ),
            ListTile(
              leading: const Icon(Icons.notifications_off, color: kAppPrimary),
              title: const Text('Disattiva tutte le scadenze non ancora scadute della serie'),
              subtitle: const Text('Spegne anche la sveglia sulle occorrenze future'),
              onTap: () async {
                Navigator.pop(ctx);
                final n = await DatabaseHelper.instance
                    .disattivaSerieNonScadute(s.serieId!, attiva: false);
                await AlarmService.instance.syncAllAlarmsFromDb();
                await _loadData();
                if (!mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('Disattivate $n scadenze non ancora scadute della serie.')),
                );
              },
            ),
            ListTile(
              leading: const Icon(Icons.delete_sweep, color: kAppDanger),
              title: const Text('Elimina tutte le scadenze non ancora scadute della serie'),
              subtitle: const Text('Mantiene solo le scadenze già passate'),
              onTap: () async {
                Navigator.pop(ctx);
                final n = await DatabaseHelper.instance.eliminaSerieNonScadute(s.serieId!);
                await AlarmService.instance.syncAllAlarmsFromDb();
                await _loadData();
                if (!mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('Eliminate $n scadenze non ancora scadute della serie.')),
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final aperteAttive = _scadenze.where((s) => !s.eseguita && s.attiva).toList();
    final usciteAperte = aperteAttive
        .where((s) => !s.isEntrata)
        .fold<double>(0.0, (sum, item) => sum + item.importoCalcolo);
    final entrateAperte = aperteAttive
        .where((s) => s.isEntrata)
        .fold<double>(0.0, (sum, item) => sum + item.importoCalcolo);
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
      appBar: AppBar(
        title: const Text('OneApp'),
        actions: [
          IconButton(
            icon: const Icon(Icons.create_new_folder_outlined),
            tooltip: 'Nuova Categoria',
            onPressed: _aggiungiCategoria,
          ),
          IconButton(
            icon: const Icon(Icons.folder_open),
            tooltip: 'Gestisci Categorie',
            onPressed: _gestisciCategorie,
          ),
          IconButton(
            icon: const Icon(Icons.sync),
            tooltip: 'Sincronizzazione LAN',
            onPressed: widget.onOpenSync,
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _loadData,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text(
              _loading
                  ? 'Caricamento scadenze...'
                  : 'Categorie: ${_categorie.length} • Scadenze: ${_scadenze.length} • Aperte: ${aperteAttive.length}',
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: Colors.black87,
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: _summaryCard(
                    'Uscite Aperte',
                    '€${usciteAperte.toStringAsFixed(2)}',
                    const Color(0xFFFFEBEE),
                    const Color(0xFFC62828),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _summaryCard(
                    'Entrate Aperte',
                    '€${entrateAperte.toStringAsFixed(2)}',
                    const Color(0xFFE8F5E9),
                    const Color(0xFF2E7D32),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            _summaryCard(
              'In Allerta (entro 7 giorni)',
              '$inAllerta',
              const Color(0xFFE3F2FD),
              kAppPrimary,
            ),
            const SizedBox(height: 14),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text('Categorie', style: TextStyle(fontWeight: FontWeight.bold)),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextButton.icon(
                      onPressed: _gestisciCategorie,
                      icon: const Icon(Icons.delete_outline, size: 18),
                      label: const Text('Elimina'),
                    ),
                    TextButton.icon(
                      onPressed: _aggiungiCategoria,
                      icon: const Icon(Icons.add, size: 18),
                      label: const Text('Nuova'),
                    ),
                  ],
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
                    selectedColor: kAppPrimary,
                    backgroundColor: Colors.grey.shade100,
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
                      'Nessuna scadenza presente',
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

  Widget _summaryCard(String title, String value, Color bg, Color accent) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: accent.withOpacity(0.25)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: TextStyle(color: accent, fontSize: 12, fontWeight: FontWeight.w600)),
          const SizedBox(height: 4),
          Text(value, style: TextStyle(color: accent, fontSize: 20, fontWeight: FontWeight.bold)),
        ],
      ),
    );
  }

  Widget _leadingScadenza(Scadenza s) {
    final bgColor = _coloreIconaScadenza(s);
    final fallbackIcon = Icon(
      ((s.svegliaAttiva || s.svegliaAnticipoAttiva) && s.attiva)
          ? Icons.alarm
          : (s.isEntrata ? Icons.arrow_downward : Icons.receipt_long),
      color: Colors.white,
      size: 20,
    );

    final path = s.imagePath;
    if (path == null || path.trim().isEmpty) {
      return CircleAvatar(
        backgroundColor: bgColor,
        child: fallbackIcon,
      );
    }

    final isAsset = _isAssetPath(path);
    Widget imgWidget;
    if (isAsset) {
      imgWidget = Padding(
        padding: const EdgeInsets.all(5),
        child: Image.asset(
          _normalizePath(path),
          fit: BoxFit.contain,
          errorBuilder: (_, __, ___) => Center(child: fallbackIcon),
        ),
      );
    } else if (kIsWeb) {
      imgWidget = Image.network(
        path,
        width: 40,
        height: 40,
        fit: BoxFit.cover,
        errorBuilder: (_, __, ___) => Center(child: fallbackIcon),
      );
    } else {
      imgWidget = Image.file(
        File(path),
        width: 40,
        height: 40,
        fit: BoxFit.cover,
        errorBuilder: (_, __, ___) => Center(child: fallbackIcon),
      );
    }

    return Container(
      width: 40,
      height: 40,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: isAsset ? Colors.grey.shade100 : bgColor,
        border: Border.all(color: bgColor, width: 2),
      ),
      child: ClipOval(child: imgWidget),
    );
  }

  Widget _scadenzaTile(Scadenza s) {
    final df = DateFormat('dd/MM/yyyy');
    final statoTag = !s.attiva ? ' • DISATTIVATA' : '';
    final svegliaInfo = ((s.svegliaAttiva || s.svegliaAnticipoAttiva) && s.attiva)
        ? ' • Sveglia ${s.oraSveglia}'
        : '';
    return Card(
      color: Colors.white,
      elevation: 1,
      margin: const EdgeInsets.only(bottom: 10),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: Colors.grey.shade200),
      ),
      child: ListTile(
        onTap: () => _modificaScadenza(s),
        onLongPress: s.serieId != null ? () => _gestisciSerie(s) : null,
        leading: _leadingScadenza(s),
        title: Text(
          s.titolo,
          style: TextStyle(
            fontWeight: FontWeight.bold,
            decoration: (s.eseguita || !s.attiva) ? TextDecoration.lineThrough : null,
          ),
        ),
        subtitle: Text(
          '${s.categoria} • Scade: ${df.format(s.dataScadenza)} (${s.periodicita})$svegliaInfo • ${s.importoFormattato}$statoTag',
          style: const TextStyle(fontSize: 12),
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton(
              icon: const Icon(Icons.edit_outlined, color: kAppPrimary),
              tooltip: 'Modifica descrizione e dettagli',
              onPressed: () => _modificaScadenza(s),
            ),
            if (s.serieId != null)
              IconButton(
                icon: const Icon(Icons.more_vert, color: kAppPrimary),
                tooltip: 'Gestisci serie',
                onPressed: () => _gestisciSerie(s),
              ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: s.eseguita ? Colors.grey.shade300 : kAppPrimary,
                foregroundColor: s.eseguita ? Colors.black87 : Colors.white,
                padding: const EdgeInsets.symmetric(horizontal: 10),
              ),
              onPressed: () => _toggleEseguito(s),
              child: Text(s.eseguita ? 'Riapri' : 'Esegui'),
            ),
          ],
        ),
      ),
    );
  }
}
