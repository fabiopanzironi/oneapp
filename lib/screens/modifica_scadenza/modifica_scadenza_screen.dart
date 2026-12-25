import '../../services/settings/activity_field_order_settings.dart';
import '../../widgets/attivita/activity_reorderable_form.dart';
import 'package:flutter/foundation.dart';
import '../../services/settings/advance_notification_settings.dart';
import '../../services/activities/activity_maps.dart';
import '../../widgets/attivita/attivita_maps_section.dart';
import '../../widgets/attivita/offline_voice_dialog.dart';
import '../../widgets/attivita/attivita_basic_fields.dart';
import '../../widgets/attivita/attivita_alarm_section.dart';
import '../../widgets/attivita/attivita_attachments_section.dart';
import '../../widgets/attivita/attivita_extra_fields.dart';
import '../../models/attivita_form_options.dart';
import '../../models/monthly_weekday_recurrence.dart';
import '../../utils/attivita_form_utils.dart';
import '../../widgets/attivita/attivita_image_picker.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path/path.dart' as p;
import 'package:share_plus/share_plus.dart';
import '../../app/app_colors.dart';
import '../../models/scadenza.dart';
import '../../services/notifications/alarm_service.dart';
import '../../widgets/notifications/android_permissions_dialog.dart';
import '../../services/attachments/allegato_attivita_helper.dart';
import '../../services/activities/attivita_actions_helper.dart';
import '../../services/categories/category_service.dart';
import '../../services/database/database_helper.dart';
import '../../services/registration/registration_service.dart';
import '../../widgets/account/registration_unlock_dialog.dart';
import '../../widgets/common/oneapp_top_header.dart';

part 'edit_activity_attachments.dart';
part 'edit_activity_persistence.dart';
part 'edit_activity_layout.dart';

class ModificaScadenzaScreen extends StatefulWidget {
  final Scadenza scadenza;
  const ModificaScadenzaScreen({super.key, required this.scadenza});

  @override
  State<ModificaScadenzaScreen> createState() => _ModificaScadenzaScreenState();
}

abstract class _EditActivityStateBase extends State<ModificaScadenzaScreen> {
  final _formKey = GlobalKey<FormState>();
  late TextEditingController _titoloCtrl;
  late TextEditingController _importoCtrl;
  late TextEditingController _noteCtrl;
  late TextEditingController _mapsCtrl;
  bool _mapsOpen = false;
  bool _voiceBusy = false;
  bool _advanceChanged = false;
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
    _mapsCtrl = TextEditingController(text: s.mapsLocation ?? '');
    _mapsOpen = _mapsCtrl.text.trim().isNotEmpty;
    _categoria = s.categoria;
    _periodicita =
        (periodicitaAttivita.contains(s.periodicita) ||
            MonthlyWeekdayRecurrence.fromLabel(s.periodicita) != null)
          ? s.periodicita : periodicitaAttivita.first;
    _isEntrata = s.isEntrata;
    _dataScadenza = s.dataScadenza;
    _svegliaAnticipoAttiva = s.svegliaAnticipoAttiva;
    _minutiAnticipoSveglia = anticipoOptions.any((o) => o.minuti == s.minutiAnticipoSveglia)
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

  Future<void> _dettaNote() async {
    if (_voiceBusy || _savingActivity) return;
    FocusScope.of(context).unfocus();
    setState(() => _voiceBusy = true);
    try {
      final text = await recordOfflineNotes(context);
      if (!mounted || text == null || text.trim().isEmpty) return;
      final old = _noteCtrl.text.trimRight();
      _noteCtrl.text = old.isEmpty ? text.trim() : '$old\n${text.trim()}';
      _noteCtrl.selection = TextSelection.collapsed(offset: _noteCtrl.text.length);
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Dettatura delle note non riuscita.')),
      );
    } finally {
      if (mounted) setState(() => _voiceBusy = false);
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

  void _mostraOpzioniImmagine() {
    AttivitaImagePicker(
      imagePath: _imagePath,
      maxImageSize: 512,
      onChanged: (path) {
        if (!mounted) return;
        setState(() {
          _imagePath = path;
          if (path != null) _iconaPersonalizzataUtente = true;
        });
      },
    ).show(context);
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
    _mapsCtrl.dispose();
    super.dispose();
  }

  Future<void> _verificaAllegatoSuDisco();

  Future<void> _scegliAllegato({int? replaceIndex});

  Future<void> _apriOCondividiAllegato(String rawPath, int index);

  Scadenza _costruisciScadenzaAggiornata();

  Future<void> _salvaERientra(Scadenza aggiornata);

  Future<void> _toggleEseguitaERientra();

  Future<void> _salva();

  Future<void> _copiaAttivita();

  Future<void> _elimina();
}

class _ModificaScadenzaScreenState extends _EditActivityStateBase
    with _EditActivityAttachments,
        _EditActivityPersistence,
        _EditActivityLayout {}
