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
import 'package:share_plus/share_plus.dart';
import '../main.dart';
import '../models/scadenza.dart';
import '../services/alarm_service.dart';
import '../services/allegato_attivita_helper.dart';
import '../services/attivita_actions_helper.dart';
import '../services/category_service.dart';
import '../services/database_helper.dart';
import '../services/registration_service.dart';
import '../widgets/registration_unlock_dialog.dart';
import '../widgets/oneapp_top_header.dart';

class _AnticipoOption {
  final int minuti;
  final String label;

  const _AnticipoOption({required this.minuti, required this.label});
}

class ModificaScadenzaScreen extends StatefulWidget {
  final Scadenza scadenza;
  const ModificaScadenzaScreen({super.key, required this.scadenza});

  @override
  State<ModificaScadenzaScreen> createState() => _ModificaScadenzaScreenState();
}

class _ModificaScadenzaScreenState extends State<ModificaScadenzaScreen> {
  final _formKey = GlobalKey<FormState>();
  final ImagePicker _picker = ImagePicker();
  late TextEditingController _titoloCtrl;
  late TextEditingController _importoCtrl;
  late TextEditingController _noteCtrl;
  String? _imagePath;
  bool _iconaPersonalizzataUtente = false;
  List<String> _allegatiPaths = [];
  Map<String, bool> _allegatiEsistentiSuDisco = {};

  List<String> _categorie = [];
  late String _categoria;
  late String _periodicita;
  late bool _isEntrata;
  late DateTime _dataScadenza;
  late bool _svegliaAnticipoAttiva;
  late int _minutiAnticipoSveglia;
  late bool _svegliaAttiva;
  late TimeOfDay _oraSveglia;
  late bool _eseguita;
  late bool _attiva;

  bool _savingActivity = false;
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
    _applicaScadenza(widget.scadenza);
    _ricaricaScadenzaFrescaDaDb();
    _loadCategories();
  }

  void _applicaScadenza(Scadenza s) {
    _titoloCtrl = TextEditingController(text: s.titolo);
    _importoCtrl = TextEditingController(
      text: s.importo != null ? s.importo!.toStringAsFixed(2) : '',
    );
    _noteCtrl = TextEditingController(text: s.note ?? '');
    _categoria = s.categoria;
    _periodicita =
        _periodicitaList.contains(s.periodicita) ? s.periodicita : _periodicitaList.first;
    _isEntrata = s.isEntrata;
    _dataScadenza = s.dataScadenza;
    _svegliaAnticipoAttiva = s.svegliaAnticipoAttiva;
    _minutiAnticipoSveglia = _anticipoOptions.any((o) => o.minuti == s.minutiAnticipoSveglia)
        ? s.minutiAnticipoSveglia
        : 1440;
    _svegliaAttiva = s.svegliaAttiva;
    _eseguita = s.eseguita;
    _attiva = s.attiva;
    _imagePath = s.imagePath;
    _allegatiPaths = AllegatoAttivitaHelper.decodeAllegati(s.allegatoPath);

    _allegatiAperti = _allegatiPaths.isNotEmpty;
    _importoAperto = (s.importo != null || s.isEntrata);
    _noteAperte = ((s.note ?? '').trim().isNotEmpty);

    final parts = s.oraSveglia.split(':');
    final h = parts.isNotEmpty ? (int.tryParse(parts[0]) ?? 9) : 9;
    final m = parts.length > 1 ? (int.tryParse(parts[1]) ?? 0) : 0;
    _oraSveglia = TimeOfDay(hour: h, minute: m);
    _verificaAllegatoSuDisco();
  }

  Future<void> _ricaricaScadenzaFrescaDaDb() async {
    if (widget.scadenza.id == null) return;
    final fresh = await DatabaseHelper.instance.getScadenzaById(widget.scadenza.id!);
    if (fresh == null || !mounted) return;
    setState(() {
      _allegatiPaths = AllegatoAttivitaHelper.decodeAllegati(fresh.allegatoPath);
      _imagePath = fresh.imagePath;
      if (_allegatiPaths.isNotEmpty) {
        _allegatiAperti = true;
      }
    });
    await _verificaAllegatoSuDisco();
  }

  Future<void> _verificaAllegatoSuDisco() async {
    final updatedPaths = <String>[];
    final existsMap = <String, bool>{};
    for (final raw in _allegatiPaths) {
      final resolved = await AllegatoAttivitaHelper.risolviPercorsoAllegato(raw);
      if (resolved != null) {
        if (!updatedPaths.contains(resolved)) {
          updatedPaths.add(resolved);
        }
        existsMap[resolved] = true;
      } else {
        if (!updatedPaths.contains(raw)) {
          updatedPaths.add(raw);
        }
        existsMap[raw] = false;
      }
    }
    if (!mounted) return;
    setState(() {
      _allegatiPaths = updatedPaths.take(AllegatoAttivitaHelper.maxAllegati).toList();
      _allegatiEsistentiSuDisco = existsMap;
    });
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
    final merged = List<String>.from(cats);
    if (_categoria.trim().isNotEmpty && !merged.contains(_categoria)) {
      merged.insert(0, _categoria);
    }
    setState(() {
      _categorie = merged;
      if (_categoria.isEmpty && merged.isNotEmpty) {
        _categoria = merged.first;
      }
    });
  }

  Future<void> _selezionaImmagine(ImageSource source) async {
    try {
      final img = await _picker.pickImage(
        source: source,
        maxWidth: 512,
        maxHeight: 512,
        imageQuality: 85,
      );
      if (img == null) return;

      String savedPath = img.path;
      if (!kIsWeb) {
        final docsDir = await getApplicationDocumentsDirectory();
        final imgDir = Directory(p.join(docsDir.path, 'scadenze_imgs'));
        if (!await imgDir.exists()) {
          await imgDir.create(recursive: true);
        }
        final ext = p.extension(img.path).isNotEmpty ? p.extension(img.path) : '.jpg';
        final dest = p.join(imgDir.path, 'scad_${DateTime.now().millisecondsSinceEpoch}$ext');
        await File(img.path).copy(dest);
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
            if (_imagePath != null)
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
          _allegatiEsistentiSuDisco[saved] = true;
        });
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('$e')),
      );
    }
  }

  Future<void> _apriOCondividiAllegato(String rawPath, int index) async {
    if (rawPath.trim().isEmpty) return;

    final resolved = await AllegatoAttivitaHelper.risolviPercorsoAllegato(rawPath);
    if (!mounted) return;

    if (resolved == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('File allegato non trovato sul dispositivo.')),
      );
      return;
    }

    final nomeFile = p.basename(resolved);
    final azione = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 4),
                child: Text(
                  nomeFile,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
                ),
              ),
              const Padding(
                padding: EdgeInsets.fromLTRB(20, 0, 20, 8),
                child: Text(
                  'Cosa vuoi fare con questo allegato?',
                  style: TextStyle(fontSize: 12, color: Colors.black54),
                ),
              ),
              const Divider(height: 1),
              ListTile(
                leading: const Icon(Icons.open_in_new, color: Color(0xFF1565C0)),
                title: const Text('Apri file'),
                subtitle: const Text('Apre con app esterna o anteprima interna'),
                onTap: () => Navigator.pop(ctx, 'apri'),
              ),
              ListTile(
                leading: const Icon(Icons.share_outlined, color: Color(0xFF1565C0)),
                title: const Text('Invia / Condividi ad altra app'),
                subtitle: const Text('Apre il menu di condivisione del dispositivo'),
                onTap: () => Navigator.pop(ctx, 'invia'),
              ),
              ListTile(
                leading: const Icon(Icons.attach_file, color: Color(0xFF1565C0)),
                title: const Text('Riallega / Sostituisci file'),
                subtitle: const Text('Sceglie un nuovo file o immagine'),
                onTap: () => Navigator.pop(ctx, 'riallega'),
              ),
            ],
          ),
        ),
      ),
    );

    if (!mounted || azione == null) return;

    if (azione == 'apri') {
      await AllegatoAttivitaHelper.apriAllegatoConProgramma(context, resolved);
    } else if (azione == 'invia') {
      await Share.shareXFiles(
        [XFile(resolved)],
        text: nomeFile,
      );
    } else if (azione == 'riallega') {
      await _scegliAllegato(replaceIndex: index);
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
          if (!_iconaPersonalizzataUtente && catIcon != null && catIcon.isNotEmpty) {
            _imagePath = catIcon;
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
          if (_categoria.isEmpty && cats.isNotEmpty) {
            _categoria = cats.first;
          }
        });
      },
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

  Scadenza _costruisciScadenzaAggiornata() {
    final importo = _parseImportoNullable();
    final notePulite = _noteCtrl.text.trim();
    final dataConOra = DateTime(
      _dataScadenza.year,
      _dataScadenza.month,
      _dataScadenza.day,
      _oraSveglia.hour,
      _oraSveglia.minute,
    );

    return widget.scadenza.copyWith(
      titolo: _titoloCtrl.text.trim().isEmpty
          ? widget.scadenza.titolo
          : _titoloCtrl.text.trim(),
      categoria: _categoria.trim().isEmpty
          ? widget.scadenza.categoria
          : _categoria.trim(),
      importo: importo,
      clearImporto: importo == null,
      isEntrata: _isEntrata,
      periodicita: _periodicita,
      dataScadenza: dataConOra,
      svegliaAnticipoAttiva: _svegliaAnticipoAttiva,
      minutiAnticipoSveglia: _minutiAnticipoSveglia,
      svegliaAttiva: _svegliaAttiva,
      oraSveglia: _formatTime(_oraSveglia),
      eseguita: _eseguita,
      attiva: _attiva,
      synced: false,
      imagePath: _imagePath,
      clearImage: _imagePath == null,
      allegatoPath: AllegatoAttivitaHelper.encodeAllegati(_allegatiPaths),
      clearAllegato: _allegatiPaths.isEmpty,
      note: notePulite.isEmpty ? null : notePulite,
      clearNote: notePulite.isEmpty,
    );
  }

  Future<void> _salvaERientra(Scadenza aggiornata) async {
    if (_savingActivity) return;
    _savingActivity = true;
    try {
      final db = DatabaseHelper.instance;
      final precedente = aggiornata.id == null
          ? null : await db.getScadenzaById(aggiornata.id!);
      final aggiornate = await db.updateScadenza(aggiornata);
      await AlarmService.instance.scheduleAlarmForScadenza(aggiornata);
      if (!mounted) return;
      if (aggiornate > 0 && precedente != null &&
          !precedente.eseguita && aggiornata.eseguita) {
        try {
          final completate = (await db.getAllScadenze())
              .where((s) => s.eseguita).length;
          if (!mounted) return;
          final mostra = await RegistrationService.instance
              .claimRegistrationInvitation(completate);
          if (!mounted) return;
          if (mostra) {
            final registrato = await showRegistrationUnlockDialog(
              context, milestone: true,
            );
            if (!mounted) return;
            if (registrato) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Registrazione completata. Account Ainapp attivo!')),
              );
            }
          }
        } catch (e) {
          debugPrint('Errore invito registrazione: $e');
        }
      }
      if (mounted) Navigator.of(context).pop(true);
    } finally {
      _savingActivity = false;
    }
  }

  Future<void> _toggleEseguitaERientra() async {
    if (_savingActivity) return;
    final nuovoStato = !_eseguita;
    setState(() => _eseguita = nuovoStato);
    await _salvaERientra(_costruisciScadenzaAggiornata().copyWith(
      eseguita: nuovoStato, synced: false,
    ));
  }

  Future<void> _salva() async {
    if (_savingActivity || !_formKey.currentState!.validate()) return;
    if (_categoria.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Seleziona o crea una categoria.')),
      );
      return;
    }
    await _salvaERientra(_costruisciScadenzaAggiornata());
  }

  Future<void> _copiaAttivita() async {
    final origine = _costruisciScadenzaAggiornata().copyWith(
      allegatoPath: null,
      clearAllegato: true,
    );
    final copiada = await AttivitaActionsHelper.duplicaAttivitaConConferma(
      context,
      origine,
    );
    if (copiada != null && mounted) {
      Navigator.of(context).pop(true);
    }
  }

  Future<void> _elimina() async {
    if (widget.scadenza.id == null) return;
    final conferma = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Conferma eliminazione'),
        content: Text(
          "Vuoi davvero eliminare l'attività \"${widget.scadenza.titolo}\"?",
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Annulla'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: kAppDanger,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Elimina'),
          ),
        ],
      ),
    );
    if (conferma != true) return;

    await DatabaseHelper.instance.deleteScadenza(widget.scadenza.id!);
    await AlarmService.instance.cancelAlarmForScadenza(widget.scadenza.id!);
    if (!mounted) return;
    Navigator.of(context).pop(true);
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
    final hasAllegato = _allegatiPaths.isNotEmpty;

    final catItems = <String>{
      ..._categorie,
      if (_categoria.trim().isNotEmpty) _categoria.trim(),
    }.toList();

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: OneAppTopHeader(
        subtitle: 'Modifica scadenza',
        actions: [
          if (widget.scadenza.id != null)
            PopupMenuButton<String>(
              icon: const Icon(Icons.more_vert),
              tooltip: 'Azioni attività',
              onSelected: (value) async {
                if (value == 'eseguita') {
                  await _toggleEseguitaERientra();
                } else if (value == 'elimina') {
                  await _elimina();
                } else if (value == 'copia') {
                  await _copiaAttivita();
                }
              },
              itemBuilder: (ctx) => [
                PopupMenuItem<String>(
                  value: 'eseguita',
                  child: Row(
                    children: [
                      Icon(
                        _eseguita ? Icons.undo_rounded : Icons.check_circle_outline,
                        color: const Color(0xFF2E7D32),
                        size: 20,
                      ),
                      const SizedBox(width: 10),
                      Text(
                        _eseguita ? 'Segna da eseguire' : 'Eseguita',
                        style: const TextStyle(color: Color(0xFF1B5E20)),
                      ),
                    ],
                  ),
                ),
                const PopupMenuItem<String>(
                  value: 'copia',
                  child: Row(
                    children: [
                      Icon(Icons.copy_rounded, color: Color(0xFF1565C0), size: 20),
                      SizedBox(width: 10),
                      Text('Copia'),
                    ],
                  ),
                ),
                const PopupMenuItem<String>(
                  value: 'elimina',
                  child: Row(
                    children: [
                      Icon(Icons.delete_outline, color: kAppDanger, size: 20),
                      SizedBox(width: 10),
                      Text('Elimina', style: TextStyle(color: kAppDanger)),
                    ],
                  ),
                ),
              ],
            ),
        ],
      ),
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
              onChanged: (val) async {
                if (val == null) return;
                final catIcon = await CategoryService.instance.getCategoryIcon(val);
                if (!mounted) return;
                setState(() {
                  _categoria = val;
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
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Segnata come eseguita'),
                    activeThumbColor: kAppPrimary,
                    value: _eseguita,
                    onChanged: (v) => setState(() => _eseguita = v),
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Scadenza attiva'),
                    activeThumbColor: kAppPrimary,
                    value: _attiva,
                    onChanged: (v) => setState(() => _attiva = v),
                  ),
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
                    InkWell(
                      onTap: () => _scegliAllegato(),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        child: Text(
                          'Tocca per allegare fino a 3 file (PDF, Word, Excel, PNG, JPG, TXT, HTML)',
                          style: TextStyle(fontSize: 13, color: Colors.grey.shade700),
                        ),
                      ),
                    )
                  else
                    ...List.generate(_allegatiPaths.length, (index) {
                      final pathItem = _allegatiPaths[index];
                      final nomeItem = pathItem.split(RegExp(r'[/\\]')).last;
                      final esiste = _allegatiEsistentiSuDisco[pathItem] ?? true;
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Row(
                          children: [
                            Expanded(
                              child: InkWell(
                                onTap: () => _apriOCondividiAllegato(pathItem, index),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      '${index + 1}. $nomeItem',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w600,
                                        color: Color(0xFF1565C0),
                                      ),
                                    ),
                                    Text(
                                      esiste
                                          ? 'Tocca per aprire, inviare o riallegare'
                                          : 'File non trovato sul disco (selezionalo di nuovo)',
                                      style: TextStyle(
                                        fontSize: 11,
                                        color: esiste ? Colors.black54 : kAppDanger,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            TextButton(
                              onPressed: () => _scegliAllegato(replaceIndex: index),
                              child: const Text('Cambia'),
                            ),
                            IconButton(
                              icon: const Icon(Icons.close, color: kAppDanger, size: 20),
                              onPressed: () => setState(() {
                                _allegatiPaths.removeAt(index);
                              }),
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
                        icon: const Icon(Icons.add, size: 18),
                        label: Text(_allegatiPaths.isEmpty ? 'Allega file' : 'Aggiungi allegato'),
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
                      labelText: 'Importo (€) - lascia vuoto se non noto',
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
            const SizedBox(height: 12),
            SafeArea(
              top: false,
              child: SizedBox(
                width: double.infinity,
                height: 52,
                child: ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF1565C0),
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(26),
                    ),
                  ),
                  onPressed: _salva,
                  icon: const Icon(Icons.check_circle_outline),
                  label: const Text(
                    'Salva e chiudi',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.bold,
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
