import '../../services/settings/activity_field_order_settings.dart';
import '../../widgets/attivita/activity_reorderable_form.dart';

import 'dart:async';

import '../../services/settings/advance_notification_settings.dart';
import '../../services/activities/activity_maps.dart';
import '../../widgets/attivita/attivita_maps_section.dart';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

import '../../services/voice/voice_activity_parser.dart';
import '../../services/voice/voice_input_settings.dart';
import '../../services/activities/activity_image_selector.dart';
import '../../services/assets/asset_image_catalog.dart';
import '../../services/voice/voice_confirmation.dart';
import '../../services/voice/voice_category_selector.dart';
import '../../widgets/attivita/offline_voice_dialog.dart';
import '../../widgets/attivita/guided_voice_dialog.dart';
import '../../widgets/attivita/attivita_basic_fields.dart';
import '../../widgets/attivita/attivita_alarm_section.dart';
import '../../widgets/attivita/attivita_attachments_section.dart';
import '../../widgets/attivita/attivita_extra_fields.dart';
import '../../utils/attivita_form_utils.dart';
import '../../widgets/attivita/attivita_image_picker.dart';

import 'package:flutter/material.dart';

import '../../app/app_colors.dart';
import '../../models/scadenza.dart';
import '../../models/monthly_weekday_recurrence.dart';
import '../../services/notifications/alarm_service.dart';
import '../../widgets/notifications/android_permissions_dialog.dart';
import '../../services/attachments/allegato_attivita_helper.dart';
import '../../services/categories/category_service.dart';
import '../../services/database/database_helper.dart';
import '../../widgets/common/oneapp_top_header.dart';
import '../../widgets/common/compact_confirmation.dart';
import '../../widgets/attivita/activity_reference.dart';

part 'new_activity_layout.dart';
part 'new_activity_persistence.dart';
part 'new_activity_voice.dart';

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

class NuovaScadenzaScreen extends StatefulWidget {
  final DateTime? initialDate;
  final String? sharedText;
  final List<String> sharedAttachments;
  const NuovaScadenzaScreen({
    super.key,
    this.sharedText,
    this.sharedAttachments = const [],
    this.initialDate,
  });

  @override
  State<NuovaScadenzaScreen> createState() => _NuovaScadenzaScreenState();
}

const List<_OccorrenzaOption> _occorrenzaOptions = [
  _OccorrenzaOption(id: '2', label: '2 occorrenze', numeroFisso: 2),
  _OccorrenzaOption(id: '3', label: '3 occorrenze', numeroFisso: 3),
  _OccorrenzaOption(id: '4', label: '4 occorrenze', numeroFisso: 4),
  _OccorrenzaOption(id: '6_mesi', label: '6 mesi', mesiOrizzonte: 6),
  _OccorrenzaOption(id: '1_anno', label: '1 anno', mesiOrizzonte: 12),
  _OccorrenzaOption(id: '5_anni', label: '5 anni', mesiOrizzonte: 60),
];

abstract class _NewActivityStateBase extends State<NuovaScadenzaScreen> {
  final _formKey = GlobalKey<FormState>();
  final _referenceCtrl = TextEditingController();
  final _titoloCtrl = TextEditingController();
  final _importoCtrl = TextEditingController();
  final _noteCtrl = TextEditingController();
  final _mapsCtrl = TextEditingController();
  bool _mapsOpen = false;
  bool _advanceLoaded = false;

  List<String> _categorie = [];
  String? _categoria;
  bool _categoriaSceltaUtente = false;
  String _periodicita = 'Una tantum';
  bool _isEntrata = false;
  late DateTime _dataScadenza;

  bool _svegliaAnticipoAttiva = true;
  int _minutiAnticipoSveglia = 1440;

  bool _svegliaAttiva = true;
  TimeOfDay _oraSveglia = const TimeOfDay(hour: 8, minute: 30);

  String? _imagePath;
  bool _iconaPersonalizzataUtente = false;
  final List<String> _allegatiPaths = [];
  String _selectedOccorrenzaId = '6_mesi';

  bool _savingActivity = false;
  bool _voiceBusy = false;
  bool _ripetizioneAperta = false;
  bool _allegatiAperti = false;
  bool _importoAperto = false;
  bool _noteAperte = false;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    // Domani nel calendario locale, anche nei cambi di ora legale e di mese.
    _dataScadenza =
        widget.initialDate ?? DateTime(now.year, now.month, now.day + 1);
    final shared = widget.sharedText?.trim() ?? '';
    if (shared.isNotEmpty) {
      _noteCtrl.text = shared;
      _noteAperte = true;
      final first = shared.split('\n').first.trim();
      _titoloCtrl.text = first.length > 80 ? first.substring(0, 80) : first;
    }
    _allegatiPaths.addAll(
      widget.sharedAttachments.take(AllegatoAttivitaHelper.maxAllegati),
    );
    _allegatiAperti = _allegatiPaths.isNotEmpty;
    _loadCategories();
    unawaited(_loadAdvanceDefault());
  }

  Future<void> _loadAdvanceDefault() async {
    var settings = AdvanceNotificationSettings.defaults;
    try {
      settings = await AdvanceNotificationSettings.load();
    } catch (_) {}
    if (!mounted) return;
    setState(() {
      _svegliaAnticipoAttiva = settings.enabled;
      _minutiAnticipoSveglia = settings.minutes;
      _advanceLoaded = true;
    });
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
      _noteCtrl.selection = TextSelection.collapsed(
        offset: _noteCtrl.text.length,
      );
    } catch (_) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Dettatura delle note non riuscita.')),
        );
    } finally {
      if (mounted) setState(() => _voiceBusy = false);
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
      if (!_iconaPersonalizzataUtente &&
          catIcon != null &&
          catIcon.isNotEmpty) {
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
          _categoriaSceltaUtente = true;
          if (!_iconaPersonalizzataUtente) {
            _imagePath = (catIcon != null && catIcon.isNotEmpty)
                ? catIcon
                : null;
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
          if (_categoria != null && !cats.contains(_categoria))
            _categoria = CategoryService.instance.resolveRenamed(_categoria!);
          if (_categoria != null && !cats.contains(_categoria)) {
            _categoria = cats.isNotEmpty ? cats.first : null;
            _categoriaSceltaUtente = false;
          }
        });
      },
    );
  }

  void _mostraOpzioniImmagine() {
    AttivitaImagePicker(
      imagePath: _imagePath,
      maxImageSize: 600,
      onChanged: (path) {
        if (!mounted) return;
        setState(() {
          _imagePath = path;
          // A manual selection or removal must both be respected.
          _iconaPersonalizzataUtente = true;
        });
      },
    ).show(context);
  }

  Future<List<String>> _loadSystemActivityImages() async {
    try {
      return await AssetImageCatalog.load();
    } catch (_) {
      // If the device catalog is unavailable, retain the current image.
      return const [];
    }
  }

  Future<void> _scegliAllegato({int? replaceIndex}) async {
    if (replaceIndex == null &&
        _allegatiPaths.length >= AllegatoAttivitaHelper.maxAllegati) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Puoi allegare al massimo 3 file per attività.'),
        ),
      );
      return;
    }
    try {
      final saved = await AllegatoAttivitaHelper.scegliESalvaAllegato(
        context: context,
      );
      if (saved != null && mounted) {
        setState(() {
          if (replaceIndex != null &&
              replaceIndex >= 0 &&
              replaceIndex < _allegatiPaths.length) {
            _allegatiPaths[replaceIndex] = saved;
          } else if (_allegatiPaths.length <
              AllegatoAttivitaHelper.maxAllegati) {
            _allegatiPaths.add(saved);
          }
          _allegatiAperti = true;
        });
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
    }
  }

  @override
  void dispose() {
    _titoloCtrl.dispose();
    _importoCtrl.dispose();
    _noteCtrl.dispose();
    _mapsCtrl.dispose();
    _referenceCtrl.dispose();
    super.dispose();
  }

  int _calcolaNumeroOccorrenze();

  Future<void> _salva();
  Future<void> _dettaAttivita();
}

class _NuovaScadenzaScreenState extends _NewActivityStateBase
    with _NewActivityLayout, _NewActivityPersistence, _NewActivityVoice {}
