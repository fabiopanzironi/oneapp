import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../app/app_colors.dart';
import '../../models/scadenza.dart';
import '../../services/categories/category_service.dart';
import '../../services/database/database_helper.dart';
import '../../services/notifications/alarm_service.dart';
import '../../widgets/common/oneapp_top_header.dart';

part 'backup_export.dart';
part 'backup_import.dart';
part 'backup_reset.dart';
part 'backup_layout.dart';

class SyncLanScreen extends StatefulWidget {
  const SyncLanScreen({super.key});

  @override
  State<SyncLanScreen> createState() => _SyncLanScreenState();
}

abstract class _DatabaseScreenStateBase extends State<SyncLanScreen> {
  bool _importing = false;
  bool _backingUp = false;
  bool _importedOk = false;
  String? _statusMessage;
  int _numeroAttivita = 0;
  int _numeroCategorie = 0;

  @override
  void initState() {
    super.initState();
    _aggiornaConteggi();
  }

  Future<({List<Scadenza> scadenze, int attivitaCount, int categorieCount})>
  _aggiornaConteggi() async {
    final results = await Future.wait([
      DatabaseHelper.instance.getAllScadenze(includeTrash: true),
      CategoryService.instance.getCategories(),
    ]);
    final lista = results[0] as List<Scadenza>;
    final cats = results[1] as List<String>;
    if (!mounted) {
      return (
        scadenze: lista,
        attivitaCount: lista.length,
        categorieCount: cats.length,
      );
    }
    setState(() {
      _numeroAttivita = lista.length;
      _numeroCategorie = cats.length;
    });
    return (
      scadenze: lista,
      attivitaCount: lista.length,
      categorieCount: cats.length,
    );
  }

  Future<void> _eseguiBackup();

  Future<bool?> _chiediAvvisoBackupPrimaDiImport();

  List<dynamic> _estraiListaScadenze(dynamic decoded);

  dynamic _parseDataScadenza(dynamic rawVal);

  double? _parseImporto(dynamic rawVal);

  int _parseBoolInt(dynamic rawVal, {int fallback = 0});

  Map<String, dynamic> _normalizzaRecord(Map<String, dynamic> raw);

  Future<int> _salvaRecordNelDb(Map<String, dynamic> rawMap);

  Future<void> _avviaImport();

  Future<void> _apriDialogResetTotale();

  Widget _buildEsitoIcona();
}

class _SyncLanScreenState extends _DatabaseScreenStateBase
    with _BackupExport, _BackupImport, _BackupReset, _BackupLayout {}
