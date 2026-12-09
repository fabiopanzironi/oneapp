import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import '../main.dart';
import '../models/scadenza.dart';
import '../services/alarm_service.dart';
import '../services/allegato_attivita_helper.dart';
import '../services/category_service.dart';
import '../services/database_helper.dart';
import '../widgets/oneapp_top_header.dart';

class _OccorrenzaOption {
  final String id;
  final String label;
  final int? mesiOrizzonte;
  final int? numeroFisso;

  const _OccorrenzaOption({
    required this.id,
    required this.label,
    this.mesiOrizzonte,
    this.numeroFisso,
  });
}

class _AnticipoOption {
  final int minuti;
  final String label;

  const _AnticipoOption({required this.minuti, required this.label});
}

class NuovaScadenzaScreen extends StatefulWidget {
  const NuovaScadenzaScreen({super.key});

  @override
  State<NuovaScadenzaScreen> createState() => _NuovaScadenzaScreenState();
}

class _NuovaScadenzaScreenState extends State<NuovaScadenzaScreen> {
  final _formKey = GlobalKey<FormState>();
  final _titoloCtrl = TextEditingController();
  final _importoCtrl = TextEditingController();
  final ImagePicker _picker = ImagePicker();

  List<String> _categorie = [];
  String? _categoria;
  String _periodicita = 'Una tantum';
  bool _isEntrata = false;
  DateTime _dataScadenza = DateTime.now().add(const Duration(days: 7));

  bool _svegliaAnticipoAttiva = true;
  int _minutiAnticipoSveglia = 1440;

  bool _svegliaAttiva = true;
  TimeOfDay _oraSveglia = const TimeOfDay(hour: 9, minute: 0);

  String? _imagePath;
  String? _allegatoPath;
  String _selectedOccorrenzaId = '6_mesi';

  final List<String> _periodicitaList = [
    'Una tantum',
    'Mensile',
    'Bimestrale',
    'Trimestrale',
    'Quadrimestrale',
    'Annuale',
  ];

  static const List<_OccorrenzaOption> _occorrenzaOptions = [
    _OccorrenzaOption(id: '2', label: '2 occorrenze', numeroFisso: 2),
    _OccorrenzaOption(id: '3', label: '3 occorrenze', numeroFisso: 3),
    _OccorrenzaOption(id: '4', label: '4 occorrenze', numeroFisso: 4),
    _OccorrenzaOption(id: '6_mesi', label: '6 mesi', mesiOrizzonte: 6),
    _OccorrenzaOption(id: '1_anno', label: '1 anno', mesiOrizzonte: 12),
    _OccorrenzaOption(id: '5_anni', label: '5 anni', mesiOrizzonte: 60),
  ];

  static const List<_AnticipoOption> _anticipoOptions = [
    _AnticipoOption(minuti: 15, label: '15 minuti prima'),
    _AnticipoOption(minuti: 30, label: '30 minuti prima'),
    _AnticipoOption(minuti: 60, label: '1 ora prima'),
    _AnticipoOption(minuti: 180, label: '3 ore prima'),
    _AnticipoOption(minuti: 1440, label: '1 giorno prima'),
    _AnticipoOption(minuti: 2880, label: '2 giorni prima'),
    _AnticipoOption(minuti: 10080, label: '1 settimana prima'),
  ];

  @override
  void initState() {
    super.initState();
    _loadCategories();
  }

  bool _isAssetPath(String? path) {
    if (path == null || path.isEmpty) return false;
    final normalized = path.replaceAll('\\', '/').trim();
    return normalized.startsWith('assets/');
  }

  String _normalizePath(String path) => path.replaceAll('\\', '/').trim();

  Future<List<String>> _caricaAssetsImages() async {
    try {
      final manifest = await AssetManifest.loadFromAssetBundle(rootBundle);
      final paths = manifest
          .listAssets()
          .map((e) => e.replaceAll('\\', '/').trim())
          .where((e) => e.startsWith('assets/images/'))
          .toSet()
          .toList()
        ..sort();
      return paths;
    } catch (_) {
      try {
        final raw = await rootBundle.loadString('AssetManifest.json');
        final Map<String, dynamic> decoded = json.decode(raw);
        final paths = decoded.keys
            .map((e) => e.replaceAll('\\', '/').trim())
            .where((e) => e.startsWith('assets/images/'))
            .toSet()
            .toList()
          ..sort();
        return paths;
      } catch (_) {
        return [];
      }
    }
  }

  Future<void> _loadCategories() async {
    final cats = await CategoryService.instance.getCategories();
    if (!mounted) return;
    setState(() {
      _categorie = cats;
      if (_categoria == null && cats.isNotEmpty) {
        _categoria = cats.first;
      } else if (_categoria != null && !cats.contains(_categoria)) {
        _categoria = cats.isNotEmpty ? cats.first : null;
      }
    });
  }

  Future<void> _aggiungiCategoria() async {
    await CategoryService.instance.showAddCategoryDialog(
      context,
      onCreated: (created) async {
        final cats = await CategoryService.instance.getCategories();
        if (!mounted) return;
        setState(() {
          _categorie = cats;
          _categoria = created;
        });
      },
    );
  }

  Future<void> _selezionaImmagine(ImageSource source) async {
    final picked = await _picker.pickImage(
      source: source,
      maxWidth: 600,
      maxHeight: 600,
      imageQuality: 80,
    );
    if (picked == null || !mounted) return;
    setState(() => _imagePath = picked.path);
  }

  Future<void> _mostraPickerAssetsImages() async {
    final allAssets = await _caricaAssetsImages();
    if (!mounted) return;

    if (allAssets.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Nessuna immagine trovata in assets/images/. Controlla pubspec.yaml.'),
        ),
      );
      return;
    }

    String query = '';
    final selected = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) {
          final q = query.trim().toLowerCase();
          final filtered = q.isEmpty
              ? allAssets
              : allAssets.where((path) => path.toLowerCase().contains(q)).toList();

          return SafeArea(
            child: Padding(
              padding: EdgeInsets.only(
                left: 16,
                right: 16,
                top: 16,
                bottom: MediaQuery.of(ctx).viewInsets.bottom + 16,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Seleziona da assets/images (${filtered.length})',
                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    decoration: const InputDecoration(
                      hintText: 'Cerca nome file...',
                      prefixIcon: Icon(Icons.search),
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                    onChanged: (val) => setModalState(() => query = val),
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    height: 360,
                    child: filtered.isEmpty
                        ? const Center(child: Text('Nessuna icona corrispondente'))
                        : GridView.builder(
                            itemCount: filtered.length,
                            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                              crossAxisCount: 4,
                              crossAxisSpacing: 10,
                              mainAxisSpacing: 10,
                            ),
                            itemBuilder: (_, index) {
                              final assetPath = filtered[index];
                              final isSelected = _isAssetPath(_imagePath) &&
                                  _normalizePath(_imagePath!) == _normalizePath(assetPath);
                              return InkWell(
                                borderRadius: BorderRadius.circular(10),
                                onTap: () => Navigator.pop(ctx, assetPath),
                                child: Container(
                                  decoration: BoxDecoration(
                                    color: isSelected
                                        ? kAppPrimary.withOpacity(0.08)
                                        : Colors.grey.shade50,
                                    borderRadius: BorderRadius.circular(10),
                                    border: Border.all(
                                      color: isSelected ? kAppPrimary : Colors.grey.shade300,
                                      width: isSelected ? 2 : 1,
                                    ),
                                  ),
                                  padding: const EdgeInsets.all(6),
                                  child: Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Expanded(
                                        child: Image.asset(
                                          assetPath,
                                          fit: BoxFit.contain,
                                          errorBuilder: (_, __, ___) => const Icon(
                                            Icons.broken_image,
                                            size: 20,
                                            color: kAppDanger,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        assetPath.split('/').last,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(fontSize: 10),
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            },
                          ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );

    if (selected != null && mounted) {
      setState(() => _imagePath = selected);
    }
  }

  void _mostraOpzioniImmagine() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.white,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (!kIsWeb)
              ListTile(
                leading: const Icon(Icons.camera_alt, color: kAppPrimary),
                title: const Text('Scatta foto'),
                onTap: () {
                  Navigator.pop(ctx);
                  _selezionaImmagine(ImageSource.camera);
                },
              ),
            ListTile(
              leading: const Icon(Icons.photo_library, color: kAppPrimary),
              title: const Text('Scegli da galleria'),
              onTap: () {
                Navigator.pop(ctx);
                _selezionaImmagine(ImageSource.gallery);
              },
            ),
            ListTile(
              leading: const Icon(Icons.collections_outlined, color: kAppPrimary),
              title: const Text('Scegli da assets/images'),
              onTap: () {
                Navigator.pop(ctx);
                _mostraPickerAssetsImages();
              },
            ),
            if (_imagePath != null && _imagePath!.isNotEmpty)
              ListTile(
                leading: const Icon(Icons.delete_outline, color: kAppDanger),
                title: const Text('Rimuovi immagine'),
                onTap: () {
                  Navigator.pop(ctx);
                  setState(() => _imagePath = null);
                },
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _scegliAllegato() async {
    try {
      final saved = await AllegatoAttivitaHelper.scegliESalvaAllegato(context: context);
      if (saved != null && mounted) {
        setState(() => _allegatoPath = saved);
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('$e')),
      );
    }
  }

  Widget _buildAnteprimaMiniatura() {
    final hasImg = _imagePath != null && _imagePath!.isNotEmpty;
    final isAsset = hasImg && _isAssetPath(_imagePath);

    Widget content;
    if (!hasImg) {
      content = const Icon(Icons.alarm, color: Colors.white, size: 22);
    } else if (isAsset) {
      content = Padding(
        padding: const EdgeInsets.all(6),
        child: Image.asset(
          _normalizePath(_imagePath!),
          fit: BoxFit.contain,
          errorBuilder: (_, __, ___) => const Icon(Icons.broken_image, color: kAppPrimary, size: 22),
        ),
      );
    } else if (kIsWeb) {
      content = Image.network(
        _imagePath!,
        width: 46,
        height: 46,
        fit: BoxFit.cover,
        errorBuilder: (_, __, ___) => const Icon(Icons.broken_image, color: kAppPrimary, size: 22),
      );
    } else {
      content = Image.file(
        File(_imagePath!),
        width: 46,
        height: 46,
        fit: BoxFit.cover,
        errorBuilder: (_, __, ___) => const Icon(Icons.broken_image, color: kAppPrimary, size: 22),
      );
    }

    return Container(
      width: 46,
      height: 46,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: hasImg ? Colors.grey.shade100 : kAppPrimary,
        border: Border.all(color: kAppPrimary, width: 2),
      ),
      child: ClipOval(child: content),
    );
  }

  @override
  void dispose() {
    _titoloCtrl.dispose();
    _importoCtrl.dispose();
    super.dispose();
  }

  String _formatTime(TimeOfDay t) {
    final h = t.hour.toString().padLeft(2, '0');
    final m = t.minute.toString().padLeft(2, '0');
    return '$h:$m';
  }

  double? _parseImportoNullable() {
    final raw = _importoCtrl.text.trim().replaceAll(',', '.');
    if (raw.isEmpty) return null;
    return double.tryParse(raw);
  }

  int _mesiPerPeriodicita(String periodicita) {
    switch (periodicita) {
      case 'Mensile':
        return 1;
      case 'Bimestrale':
        return 2;
      case 'Trimestrale':
        return 3;
      case 'Quadrimestrale':
        return 4;
      case 'Annuale':
        return 12;
      default:
        return 1;
    }
  }

  int _calcolaNumeroOccorrenze() {
    final opt = _occorrenzaOptions.firstWhere(
      (o) => o.id == _selectedOccorrenzaId,
      orElse: () => _occorrenzaOptions[3],
    );
    if (opt.numeroFisso != null) {
      return opt.numeroFisso!;
    }
    final mesiTot = opt.mesiOrizzonte ?? 6;
    final stepMesi = _mesiPerPeriodicita(_periodicita);
    final count = mesiTot ~/ stepMesi;
    return count < 1 ? 1 : count;
  }

  DateTime _aggiungiMesiClamped(DateTime base, int mesiDaAggiungere) {
    final totalMonths = base.month + mesiDaAggiungere;
    final targetYear = base.year + ((totalMonths - 1) ~/ 12);
    final targetMonth = ((totalMonths - 1) % 12) + 1;
    final lastDayOfTargetMonth = DateTime(targetYear, targetMonth + 1, 0).day;
    final clampedDay = base.day > lastDayOfTargetMonth ? lastDayOfTargetMonth : base.day;
    return DateTime(targetYear, targetMonth, clampedDay, base.hour, base.minute);
  }

  DateTime _aggiungiPeriodo(DateTime base, String periodicita, int step) {
    if (step == 0) return base;
    switch (periodicita) {
      case 'Mensile':
        return _aggiungiMesiClamped(base, step);
      case 'Bimestrale':
        return _aggiungiMesiClamped(base, step * 2);
      case 'Trimestrale':
        return _aggiungiMesiClamped(base, step * 3);
      case 'Quadrimestrale':
        return _aggiungiMesiClamped(base, step * 4);
      case 'Annuale':
        return _aggiungiMesiClamped(base, step * 12);
      default:
        return base;
    }
  }

  Future<void> _salva() async {
    if (!_formKey.currentState!.validate()) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Controlla i campi obbligatori (es. Descrizione / Titolo).')),
      );
      return;
    }

    String categoriaFinale = (_categoria ?? '').trim();
    if (categoriaFinale.isEmpty) {
      if (_categorie.isNotEmpty) {
        categoriaFinale = _categorie.first.trim();
      } else {
        categoriaFinale = 'Altro';
        await CategoryService.instance.addCategory(categoriaFinale);
      }
    }

    try {
      final importo = _parseImportoNullable();
      final isRicorrente = _periodicita != 'Una tantum';
      final count = isRicorrente ? _calcolaNumeroOccorrenze() : 1;
      final serieId = isRicorrente ? 'serie_${DateTime.now().millisecondsSinceEpoch}' : null;

      final primaData = DateTime(
        _dataScadenza.year,
        _dataScadenza.month,
        _dataScadenza.day,
        _oraSveglia.hour,
        _oraSveglia.minute,
      );

      for (int i = 0; i < count; i++) {
        final dt = _aggiungiPeriodo(primaData, _periodicita, i);
        final s = Scadenza(
          titolo: _titoloCtrl.text.trim(),
          categoria: categoriaFinale,
          importo: importo,
          isEntrata: _isEntrata,
          periodicita: _periodicita,
          dataScadenza: dt,
          svegliaAnticipoAttiva: _svegliaAnticipoAttiva,
          minutiAnticipoSveglia: _minutiAnticipoSveglia,
          svegliaAttiva: _svegliaAttiva,
          oraSveglia: _formatTime(_oraSveglia),
          eseguita: false,
          attiva: true,
          serieId: serieId,
          synced: false,
          imagePath: _imagePath,
          allegatoPath: _allegatoPath,
        );
        final id = await DatabaseHelper.instance.insertScadenza(s);
        await AlarmService.instance.scheduleAlarmForScadenza(s.copyWith(id: id));
      }

      if (!mounted) return;
      Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Errore durante il salvataggio: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final df = DateFormat('dd/MM/yyyy');
    final isRicorrente = _periodicita != 'Una tantum';
    final totOccorrenzeCalcolate = _calcolaNumeroOccorrenze();
    final hasImage = _imagePath != null && _imagePath!.isNotEmpty;
    final hasAllegato = _allegatoPath != null && _allegatoPath!.isNotEmpty;
    final nomeAllegato = hasAllegato ? _allegatoPath!.split(RegExp(r'[/\\]')).last : '';

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: const OneAppTopHeader(subtitle: 'Nuova Scadenza'),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            TextFormField(
              controller: _titoloCtrl,
              decoration: const InputDecoration(
                labelText: 'Descrizione / Titolo',
                border: OutlineInputBorder(),
              ),
              validator: (v) => (v == null || v.trim().isEmpty) ? 'Inserisci un titolo' : null,
            ),
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.grey.shade50,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: Colors.grey.shade300),
              ),
              child: Row(
                children: [
                  _buildAnteprimaMiniatura(),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Immagine attività (opzionale)',
                          style: TextStyle(fontWeight: FontWeight.bold),
                        ),
                        Text(
                          hasImage
                              ? 'Riadattata nella lista al posto della sveglia'
                              : 'Se non scelta, resta la sveglia di default',
                          style: const TextStyle(fontSize: 12, color: Colors.black54),
                        ),
                      ],
                    ),
                  ),
                  TextButton.icon(
                    onPressed: _mostraOpzioniImmagine,
                    icon: const Icon(Icons.image_outlined, size: 18),
                    label: Text(hasImage ? 'Cambia' : 'Allega'),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.grey.shade50,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: Colors.grey.shade300),
              ),
              child: Row(
                children: [
                  const Icon(Icons.attach_file, color: kAppPrimary),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Allegato attività (PDF, PNG, Word, Excel, TXT, HTML)',
                          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                        ),
                        Text(
                          hasAllegato ? nomeAllegato : 'Nessun file allegato (opzionale)',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 12, color: Colors.black54),
                        ),
                      ],
                    ),
                  ),
                  TextButton.icon(
                    onPressed: _scegliAllegato,
                    icon: const Icon(Icons.upload_file, size: 18),
                    label: Text(hasAllegato ? 'Cambia' : 'Allega file'),
                  ),
                  if (hasAllegato)
                    IconButton(
                      icon: const Icon(Icons.close, color: kAppDanger, size: 20),
                      tooltip: 'Rimuovi allegato',
                      onPressed: () => setState(() => _allegatoPath = null),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text('Categoria', style: TextStyle(fontWeight: FontWeight.bold)),
                TextButton.icon(
                  onPressed: _aggiungiCategoria,
                  icon: const Icon(Icons.add, size: 18),
                  label: const Text('Nuova Categoria'),
                ),
              ],
            ),
            const SizedBox(height: 6),
            if (_categorie.isEmpty)
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.grey.shade100,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: Colors.grey.shade300),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Expanded(
                      child: Text(
                        'Nessuna categoria presente.',
                        style: TextStyle(color: Colors.black87),
                      ),
                    ),
                    ElevatedButton(
                      onPressed: _aggiungiCategoria,
                      child: const Text('Crea'),
                    ),
                  ],
                ),
              )
            else
              DropdownButtonFormField<String>(
                value: _categorie.contains(_categoria) ? _categoria : _categorie.first,
                decoration: const InputDecoration(
                  labelText: 'Seleziona categoria',
                  border: OutlineInputBorder(),
                ),
                items: _categorie.map((c) => DropdownMenuItem(value: c, child: Text(c))).toList(),
                validator: (v) => (v == null || v.trim().isEmpty) ? 'Seleziona una categoria' : null,
                onChanged: (val) {
                  if (val == null) return;
                  setState(() => _categoria = val);
                },
              ),
            const SizedBox(height: 14),
            TextFormField(
              controller: _importoCtrl,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(
                labelText: 'Importo (€) - opzionale',
                prefixText: '€ ',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            SwitchListTile(
              title: const Text('È un incasso (Entrata)'),
              activeColor: kAppPrimary,
              value: _isEntrata,
              onChanged: (v) => setState(() => _isEntrata = v),
            ),
            const SizedBox(height: 8),
            const Text('Periodicità', style: TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: _periodicitaList.map((p) {
                final sel = _periodicita == p;
                return ChoiceChip(
                  label: Text(p),
                  selected: sel,
                  selectedColor: kAppPrimary,
                  labelStyle: TextStyle(color: sel ? Colors.white : Colors.black87),
                  onSelected: (_) => setState(() => _periodicita = p),
                );
              }).toList(),
            ),
            if (isRicorrente) ...[
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: kAppAccentSoft,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'Occorrenze da generare:',
                          style: TextStyle(fontWeight: FontWeight.w600),
                        ),
                        DropdownButton<String>(
                          value: _selectedOccorrenzaId,
                          items: _occorrenzaOptions
                              .map(
                                (opt) => DropdownMenuItem(
                                  value: opt.id,
                                  child: Text(opt.label),
                                ),
                              )
                              .toList(),
                          onChanged: (v) {
                            if (v != null) setState(() => _selectedOccorrenzaId = v);
                          },
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Verranno generate $totOccorrenzeCalcolate occorrenze',
                      style: const TextStyle(fontSize: 12, color: Colors.black54),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 16),
            ListTile(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
                side: BorderSide(color: Colors.grey.shade400),
              ),
              leading: const Icon(Icons.calendar_today, color: kAppPrimary),
              title: const Text('Data Scadenza'),
              subtitle: Text(df.format(_dataScadenza)),
              onTap: () async {
                final picked = await showDatePicker(
                  context: context,
                  initialDate: _dataScadenza,
                  firstDate: DateTime(2020),
                  lastDate: DateTime(2040),
                );
                if (picked != null) setState(() => _dataScadenza = picked);
              },
            ),
            const SizedBox(height: 18),
            const Text('Doppia Sveglia / Alert', style: TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(height: 6),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('1. Promemoria anticipato'),
              subtitle: const Text("Avvisa prima della scadenza dell'evento"),
              activeColor: kAppPrimary,
              value: _svegliaAnticipoAttiva,
              onChanged: (v) => setState(() => _svegliaAnticipoAttiva = v),
            ),
            if (_svegliaAnticipoAttiva) ...[
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: Colors.grey.shade400),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Row(
                      children: [
                        Icon(Icons.notifications_active_outlined, color: kAppPrimary),
                        SizedBox(width: 12),
                        Text('Anticipo alert'),
                      ],
                    ),
                    DropdownButton<int>(
                      underline: const SizedBox.shrink(),
                      value: _minutiAnticipoSveglia,
                      items: _anticipoOptions
                          .map((o) => DropdownMenuItem(value: o.minuti, child: Text(o.label)))
                          .toList(),
                      onChanged: (v) {
                        if (v != null) setState(() => _minutiAnticipoSveglia = v);
                      },
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
            ],
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('2. Sveglia alla scadenza'),
              subtitle: const Text("Suona nel giorno e all'orario dell'evento"),
              activeColor: kAppPrimary,
              value: _svegliaAttiva,
              onChanged: (v) => setState(() => _svegliaAttiva = v),
            ),
            if (_svegliaAttiva || _svegliaAnticipoAttiva) ...[
              const SizedBox(height: 4),
              ListTile(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                  side: BorderSide(color: Colors.grey.shade400),
                ),
                leading: const Icon(Icons.alarm, color: kAppPrimary),
                title: const Text('Orario evento / sveglia principale'),
                subtitle: Text(_formatTime(_oraSveglia)),
                onTap: () async {
                  final picked = await showTimePicker(
                    context: context,
                    initialTime: _oraSveglia,
                  );
                  if (picked != null) setState(() => _oraSveglia = picked);
                },
              ),
            ],
            const SizedBox(height: 14),
            SafeArea(
              top: false,
              child: Padding(
                padding: EdgeInsets.only(
                  bottom: MediaQuery.of(context).viewPadding.bottom + 8,
                ),
                child: SizedBox(
                  height: 52,
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: kAppPrimary,
                      foregroundColor: Colors.white,
                    ),
                    onPressed: _salva,
                    icon: const Icon(Icons.check),
                    label: const Text(
                      'Salva Scadenza',
                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
