import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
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
  final _noteCtrl = TextEditingController();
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
  bool _iconaPersonalizzataUtente = false;
  final List<String> _allegatiPaths = [];
  String _selectedOccorrenzaId = '6_mesi';

  bool _ripetizioneAperta = false;
  bool _allegatiAperti = false;
  bool _importoAperto = false;
  bool _noteAperte = false;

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

  static const List<String> _validImageExtensions = [
    '.png',
    '.jpg',
    '.jpeg',
    '.webp',
  ];

  @override
  void initState() {
    super.initState();
    _loadCategories();
  }

  bool _isAssetPath(String? path) {
    if (path == null || path.isEmpty) return false;
    final normalized = path.replaceAll(r'\', '/').trim();
    return normalized.startsWith('assets/');
  }

  String _normalizePath(String path) => path.replaceAll(r'\', '/').trim();

  bool _hasValidImageExt(String path) {
    final lower = path.toLowerCase();
    return _validImageExtensions.any((ext) => lower.endsWith(ext));
  }

  Future<List<String>> _caricaAssetsImages() async {
    try {
      final manifest = await AssetManifest.loadFromAssetBundle(rootBundle);
      final paths = manifest
          .listAssets()
          .map((e) => e.replaceAll(r'\', '/').trim())
          .where((e) => e.startsWith('assets/images/') && _hasValidImageExt(e))
          .toSet()
          .toList()
        ..sort();
      return paths;
    } catch (_) {
      try {
        final raw = await rootBundle.loadString('AssetManifest.json');
        final Map<String, dynamic> decoded = json.decode(raw);
        final paths = decoded.keys
            .map((e) => e.replaceAll(r'\', '/').trim())
            .where((e) => e.startsWith('assets/images/') && _hasValidImageExt(e))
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
    String? nextCat = _categoria;
    if (nextCat == null && cats.isNotEmpty) {
      nextCat = cats.contains('Altro') ? 'Altro' : cats.first;
    } else if (nextCat != null && !cats.contains(nextCat)) {
      nextCat = cats.isNotEmpty ? cats.first : null;
    }
    String? catIcon;
    if (!_iconaPersonalizzataUtente && nextCat != null) {
      catIcon = await CategoryService.instance.getCategoryIcon(nextCat);
    }
    if (!mounted) return;
    setState(() {
      _categorie = cats;
      _categoria = nextCat;
      if (!_iconaPersonalizzataUtente && catIcon != null && catIcon.isNotEmpty) {
        _imagePath = catIcon;
      }
    });
  }

  Future<void> _aggiungiCategoria() async {
    await CategoryService.instance.showAddCategoryDialog(
      context,
      onCreated: (created) async {
        final cats = await CategoryService.instance.getCategories();
        final catIcon = await CategoryService.instance.getCategoryIcon(created);
        if (!mounted) return;
        setState(() {
          _categorie = cats;
          _categoria = created;
          if (!_iconaPersonalizzataUtente) {
            _imagePath = (catIcon != null && catIcon.isNotEmpty) ? catIcon : null;
          }
        });
      },
    );
  }

  Future<void> _gestisciCategorie() async {
    await CategoryService.instance.showManageCategoriesDialog(
      context,
      onChanged: () async {
        final cats = await CategoryService.instance.getCategories();
        if (!mounted) return;
        setState(() {
          _categorie = cats;
          if (_categoria != null && !cats.contains(_categoria)) {
            _categoria = cats.isNotEmpty ? cats.first : null;
          }
        });
      },
    );
  }

  Future<void> _selezionaImmagine(ImageSource source) async {
    try {
      final picked = await _picker.pickImage(
        source: source,
        maxWidth: 600,
        maxHeight: 600,
        imageQuality: 85,
      );
      if (picked == null) return;

      String savedPath = picked.path;
      if (!kIsWeb) {
        final docsDir = await getApplicationDocumentsDirectory();
        final imgDir = Directory(p.join(docsDir.path, 'scadenze_imgs'));
        if (!await imgDir.exists()) {
          await imgDir.create(recursive: true);
        }
        final ext = p.extension(picked.path).isNotEmpty ? p.extension(picked.path) : '.jpg';
        final dest = p.join(imgDir.path, 'scad_${DateTime.now().millisecondsSinceEpoch}$ext');
        await File(picked.path).copy(dest);
        savedPath = dest;
      }

      if (!mounted) return;
      setState(() {
        _imagePath = savedPath;
        _iconaPersonalizzataUtente = true;
      });
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Impossibile caricare l'immagine: $e")),
      );
    }
  }

  Future<void> _mostraPickerAssetsImages() async {
    try {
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
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
        ),
        builder: (ctx) => StatefulBuilder(
          builder: (ctx, setModalState) {
            final q = query.trim().toLowerCase();
            final filtered = q.isEmpty
                ? allAssets
                : allAssets.where((path) => path.toLowerCase().contains(q)).toList();

            final mq = MediaQuery.of(ctx);
            final availableHeight = mq.size.height - mq.viewInsets.bottom;
            final gridHeight = math.max(160.0, math.min(340.0, availableHeight * 0.45));

            return SafeArea(
              child: Padding(
                padding: EdgeInsets.only(
                  left: 16,
                  right: 16,
                  top: 16,
                  bottom: mq.viewInsets.bottom + 16,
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
                      height: gridHeight,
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
                                          ? kAppPrimary.withValues(alpha: 0.08)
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
                                            cacheWidth: 160,
                                            errorBuilder: (_, __, ___) => const Icon(
                                              Icons.image_not_supported_outlined,
                                              size: 22,
                                              color: Colors.grey,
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
        setState(() {
          _imagePath = selected;
          _iconaPersonalizzataUtente = true;
        });
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Errore caricamento icone: $e')),
      );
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

  Future<void> _scegliAllegato({int? replaceIndex}) async {
    if (replaceIndex == null && _allegatiPaths.length >= AllegatoAttivitaHelper.maxAllegati) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Puoi allegare al massimo 3 file per attività.')),
      );
      return;
    }
    try {
      final saved = await AllegatoAttivitaHelper.scegliESalvaAllegato(context: context);
      if (saved != null && mounted) {
        setState(() {
          if (replaceIndex != null && replaceIndex >= 0 && replaceIndex < _allegatiPaths.length) {
            _allegatiPaths[replaceIndex] = saved;
          } else if (_allegatiPaths.length < AllegatoAttivitaHelper.maxAllegati) {
            _allegatiPaths.add(saved);
          }
          _allegatiAperti = true;
        });
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('$e')),
      );
    }
  }

  Widget _buildHeaderAvatarBadge() {
    final hasImg = _imagePath != null && _imagePath!.isNotEmpty;
    final isAsset = hasImg && _isAssetPath(_imagePath);

    Widget inner;
    if (!hasImg) {
      inner = const Icon(Icons.alarm, color: Colors.white, size: 32);
    } else if (isAsset) {
      inner = Padding(
        padding: const EdgeInsets.all(10),
        child: Image.asset(
          _normalizePath(_imagePath!),
          fit: BoxFit.contain,
          cacheWidth: 160,
          errorBuilder: (_, __, ___) => const Icon(Icons.alarm, color: Colors.white, size: 32),
        ),
      );
    } else if (kIsWeb) {
      inner = Image.network(
        _imagePath!,
        width: 64,
        height: 64,
        fit: BoxFit.cover,
        errorBuilder: (_, __, ___) => const Icon(Icons.alarm, color: Colors.white, size: 32),
      );
    } else {
      final file = File(_imagePath!);
      inner = file.existsSync()
          ? Image.file(
              file,
              width: 64,
              height: 64,
              fit: BoxFit.cover,
              cacheWidth: 256,
              errorBuilder: (_, __, ___) => const Icon(Icons.alarm, color: Colors.white, size: 32),
            )
          : const Icon(Icons.alarm, color: Colors.white, size: 32);
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        GestureDetector(
          onTap: _mostraOpzioniImmagine,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Container(
                width: 64,
                height: 64,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: hasImg && !isAsset ? Colors.grey.shade100 : const Color(0xFF1565C0),
                ),
                child: ClipOval(child: inner),
              ),
              Positioned(
                right: -2,
                bottom: -2,
                child: Container(
                  width: 24,
                  height: 24,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.grey.shade400),
                  ),
                  child: const Icon(Icons.edit, size: 13, color: Colors.black87),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 6),
        InkWell(
          onTap: _mostraOpzioniImmagine,
          child: const Text(
            'Cambia immagine',
            style: TextStyle(
              color: Color(0xFF1565C0),
              fontSize: 13,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
      ],
    );
  }

  @override
  void dispose() {
    _titoloCtrl.dispose();
    _importoCtrl.dispose();
    _noteCtrl.dispose();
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
        const SnackBar(content: Text('Inserisci un titolo per la scadenza.')),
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
      final notePulite = _noteCtrl.text.trim();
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
          allegatoPath: AllegatoAttivitaHelper.encodeAllegati(_allegatiPaths),
          note: notePulite.isEmpty ? null : notePulite,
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

  Widget _buildAccordionSection({
    required IconData icon,
    required String title,
    required bool isOpen,
    required VoidCallback onToggle,
    required Widget child,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey.shade300),
      ),
      child: Column(
        children: [
          InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: onToggle,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
              child: Row(
                children: [
                  Icon(icon, color: const Color(0xFF1565C0), size: 22),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      title,
                      style: const TextStyle(
                        fontSize: 15.5,
                        fontWeight: FontWeight.w700,
                        color: Colors.black87,
                      ),
                    ),
                  ),
                  Icon(
                    isOpen ? Icons.keyboard_arrow_up : Icons.keyboard_arrow_down,
                    color: Colors.black87,
                  ),
                ],
              ),
            ),
          ),
          if (isOpen) ...[
            Divider(height: 1, color: Colors.grey.shade200),
            Padding(
              padding: const EdgeInsets.all(14),
              child: child,
            ),
          ],
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final df = DateFormat('dd/MM/yyyy');
    final isRicorrente = _periodicita != 'Una tantum';
    final totOccorrenzeCalcolate = _calcolaNumeroOccorrenze();
    final hasAllegato = _allegatiPaths.isNotEmpty;

    final catItems = <String>{
      ..._categorie,
      if (_categoria != null && _categoria!.trim().isNotEmpty) _categoria!.trim(),
    }.toList();

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: const OneAppTopHeader(subtitle: 'Nuova scadenza'),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
          children: [
            Center(child: _buildHeaderAvatarBadge()),
            const SizedBox(height: 14),
            const Text(
              'Titolo',
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: Colors.black87),
            ),
            const SizedBox(height: 6),
            TextFormField(
              controller: _titoloCtrl,
              decoration: InputDecoration(
                hintText: 'Es. Bolletta luce',
                contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: BorderSide(color: Colors.grey.shade300),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: BorderSide(color: Colors.grey.shade300),
                ),
              ),
              validator: (v) => (v == null || v.trim().isEmpty) ? 'Inserisci un titolo' : null,
            ),
            const SizedBox(height: 14),
            const Text(
              'Data di scadenza',
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: Colors.black87),
            ),
            const SizedBox(height: 6),
            InkWell(
              borderRadius: BorderRadius.circular(10),
              onTap: () async {
                final picked = await showDatePicker(
                  context: context,
                  initialDate: _dataScadenza,
                  firstDate: DateTime(2020),
                  lastDate: DateTime(2040),
                );
                if (picked != null) setState(() => _dataScadenza = picked);
              },
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: Colors.grey.shade300),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.calendar_today_outlined, color: Color(0xFF1565C0), size: 20),
                    const SizedBox(width: 12),
                    Text(
                      df.format(_dataScadenza),
                      style: const TextStyle(fontSize: 15.5, color: Colors.black87),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'Categoria',
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: Colors.black87),
                  ),
                ),
                InkWell(
                  onTap: _aggiungiCategoria,
                  child: const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    child: Text(
                      '+ Nuova',
                      style: TextStyle(color: Color(0xFF1565C0), fontWeight: FontWeight.w600, fontSize: 13),
                    ),
                  ),
                ),
                InkWell(
                  onTap: _gestisciCategorie,
                  child: const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    child: Text(
                      'Gestisci',
                      style: TextStyle(color: Colors.black54, fontWeight: FontWeight.w500, fontSize: 13),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            DropdownButtonFormField<String>(
              initialValue: catItems.contains(_categoria)
                  ? _categoria
                  : (catItems.isNotEmpty ? catItems.first : null),
              decoration: InputDecoration(
                contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: BorderSide(color: Colors.grey.shade300),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: BorderSide(color: Colors.grey.shade300),
                ),
              ),
              items: catItems.map((c) => DropdownMenuItem(value: c, child: Text(c))).toList(),
              onChanged: (v) async {
                if (v == null) return;
                final catIcon = await CategoryService.instance.getCategoryIcon(v);
                if (!mounted) return;
                setState(() {
                  _categoria = v;
                  if (!_iconaPersonalizzataUtente &&
                      catIcon != null &&
                      catIcon.trim().isNotEmpty) {
                    _imagePath = catIcon.trim();
                  }
                });
              },
            ),
            const SizedBox(height: 16),
            _buildAccordionSection(
              icon: Icons.notifications_none,
              title: 'Allarmi e frequenze',
              isOpen: _ripetizioneAperta,
              onToggle: () => setState(() => _ripetizioneAperta = !_ripetizioneAperta),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: _periodicitaList.map((per) {
                      final sel = _periodicita == per;
                      return ChoiceChip(
                        label: Text(per),
                        selected: sel,
                        selectedColor: kAppPrimary,
                        labelStyle: TextStyle(color: sel ? Colors.white : Colors.black87),
                        onSelected: (_) => setState(() => _periodicita = per),
                      );
                    }).toList(),
                  ),
                  if (isRicorrente) ...[
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: kAppAccentSoft,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text('Occorrenze ($totOccorrenzeCalcolate):'),
                          DropdownButton<String>(
                            value: _selectedOccorrenzaId,
                            items: _occorrenzaOptions
                                .map((o) => DropdownMenuItem(value: o.id, child: Text(o.label)))
                                .toList(),
                            onChanged: (v) {
                              if (v != null) setState(() => _selectedOccorrenzaId = v);
                            },
                          ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 10),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Promemoria anticipato'),
                    activeThumbColor: kAppPrimary,
                    value: _svegliaAnticipoAttiva,
                    onChanged: (v) => setState(() => _svegliaAnticipoAttiva = v),
                  ),
                  if (_svegliaAnticipoAttiva)
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text('Anticipo'),
                        DropdownButton<int>(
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
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Sveglia alla scadenza'),
                    activeThumbColor: kAppPrimary,
                    value: _svegliaAttiva,
                    onChanged: (v) => setState(() => _svegliaAttiva = v),
                  ),
                  if (_svegliaAttiva || _svegliaAnticipoAttiva)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: const Icon(Icons.alarm, color: kAppPrimary),
                      title: const Text('Orario sveglia'),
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
              ),
            ),
            _buildAccordionSection(
              icon: Icons.attach_file,
              title: hasAllegato
                  ? 'Allegati (${_allegatiPaths.length}/${AllegatoAttivitaHelper.maxAllegati})'
                  : 'Allegati (max 3)',
              isOpen: _allegatiAperti,
              onToggle: () => setState(() => _allegatiAperti = !_allegatiAperti),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (_allegatiPaths.isEmpty)
                    Text(
                      'Nessun file allegato (max 3: PDF, PNG, Word, Excel, TXT, HTML)',
                      style: TextStyle(fontSize: 13, color: Colors.grey.shade700),
                    )
                  else
                    ...List.generate(_allegatiPaths.length, (index) {
                      final item = _allegatiPaths[index];
                      final nomeItem = item.split(RegExp(r'[/\\]')).last;
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 6),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                '${index + 1}. $nomeItem',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500),
                              ),
                            ),
                            IconButton(
                              icon: const Icon(Icons.edit_outlined, size: 18),
                              tooltip: 'Sostituisci',
                              onPressed: () => _scegliAllegato(replaceIndex: index),
                            ),
                            IconButton(
                              icon: const Icon(Icons.close, color: kAppDanger, size: 20),
                              onPressed: () => setState(() => _allegatiPaths.removeAt(index)),
                            ),
                          ],
                        ),
                      );
                    }),
                  if (_allegatiPaths.length < AllegatoAttivitaHelper.maxAllegati)
                    Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton.icon(
                        onPressed: () => _scegliAllegato(),
                        icon: const Icon(Icons.upload_file, size: 18),
                        label: Text(hasAllegato ? 'Aggiungi allegato' : 'Allega'),
                      ),
                    ),
                ],
              ),
            ),
            _buildAccordionSection(
              icon: Icons.euro,
              title: 'Importo',
              isOpen: _importoAperto,
              onToggle: () => setState(() => _importoAperto = !_importoAperto),
              child: Column(
                children: [
                  TextFormField(
                    controller: _importoCtrl,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    decoration: const InputDecoration(
                      labelText: 'Importo (€) - opzionale',
                      prefixText: '€ ',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 8),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('È un incasso (Entrata)'),
                    activeThumbColor: kAppPrimary,
                    value: _isEntrata,
                    onChanged: (v) => setState(() => _isEntrata = v),
                  ),
                ],
              ),
            ),
            _buildAccordionSection(
              icon: Icons.description_outlined,
              title: 'Note',
              isOpen: _noteAperte,
              onToggle: () => setState(() => _noteAperte = !_noteAperte),
              child: TextFormField(
                controller: _noteCtrl,
                maxLines: 3,
                decoration: const InputDecoration(
                  hintText: 'Aggiungi note o dettagli aggiuntivi (opzionale)...',
                  border: OutlineInputBorder(),
                ),
              ),
            ),
            const SizedBox(height: 10),
            SafeArea(
              top: false,
              child: SizedBox(
                height: 52,
                child: ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF1565C0),
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(26)),
                  ),
                  onPressed: _salva,
                  icon: const Icon(Icons.check),
                  label: const Text(
                    'Salva scadenza',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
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
