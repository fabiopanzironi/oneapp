part of 'database_helper.dart';

/// Import and schema inspection kept separate from normal CRUD.
class _DatabaseImport {
  final DatabaseHelper _owner;
  const _DatabaseImport(this._owner);

  Future<DbSchemaCheckResult> inspectExternalDatabase(
    String externalPath,
  ) async {
    _owner._ensureFfiInitialized();
    final localDb = await _owner.database;
    final extDb = await openDatabase(externalPath, readOnly: true);

    try {
      final differences = <String>[];
      const expectedTables = ['scadenze', 'cards', 'categorie', 'tasklists'];
      // Misurazioni è opzionale nei database precedenti alla versione 16.

      for (final table in expectedTables) {
        final localCols = await _owner._getTableColumns(localDb, table);
        final extCols = await _owner._getTableColumns(extDb, table);

        if (extCols.isEmpty) {
          differences.add(
            'Tabella "$table" assente nel database da importare.',
          );
          continue;
        }

        for (final entry in localCols.entries) {
          if (!extCols.containsKey(entry.key)) {
            differences.add(
              'Tabella "$table": colonna locale "${entry.key}" assente nel file esterno.',
            );
          } else if (extCols[entry.key] != entry.value &&
              extCols[entry.key]!.isNotEmpty &&
              entry.value.isNotEmpty) {
            differences.add(
              'Tabella "$table", colonna "${entry.key}": tipo locale ${entry.value}, tipo esterno ${extCols[entry.key]}.',
            );
          }
        }

        for (final extCol in extCols.keys) {
          if (!localCols.containsKey(extCol)) {
            differences.add(
              'Tabella "$table": colonna extra "$extCol" presente nel file esterno (verrà ignorata).',
            );
          }
        }
      }

      Future<int> countRows(String table) async {
        final cols = await _owner._getTableColumns(extDb, table);
        if (cols.isEmpty) return 0;
        final res = await extDb.rawQuery('SELECT COUNT(*) AS cnt FROM $table');
        return Sqflite.firstIntValue(res) ?? 0;
      }

      return DbSchemaCheckResult(
        structureMatches: differences.isEmpty,
        differences: differences,
        externalScadenzeCount: await countRows('scadenze'),
        externalCardsCount: await countRows('cards'),
        externalCategorieCount: await countRows('categorie'),
      );
    } finally {
      await extDb.close();
    }
  }

  Object? _pickAliasedValue(
    Map<String, Object?> row,
    String targetCol,
    List<String> aliases,
  ) {
    if (row.containsKey(targetCol)) return row[targetCol];
    for (final alias in aliases) {
      if (row.containsKey(alias)) return row[alias];
    }
    return null;
  }

  Future<DbImportResult> importFromExternalDatabase(
    String externalPath, {
    bool replaceExisting = true,
  }) async {
    _owner._ensureFfiInitialized();
    final localDb = await _owner.database;
    await _owner._ensureScadenzeColumns(localDb);
    final extDb = await openDatabase(externalPath, readOnly: true);

    int importedScadenze = 0;
    int importedCards = 0;
    int importedCategorie = 0;

    try {
      final localScadInfo = await localDb.rawQuery(
        'PRAGMA table_info(scadenze)',
      );
      final extScadCols = await _owner._getTableColumns(extDb, 'scadenze');
      final extCardCols = await _owner._getTableColumns(extDb, 'cards');
      final extCatCols = await _owner._getTableColumns(extDb, 'categorie');
      final extTaskCols = await _owner._getTableColumns(extDb, 'tasklists');
      final extMeasurementCols = await _owner._getTableColumns(
        extDb,
        'measurements',
      );
      final extMeasurements = extMeasurementCols.isEmpty
          ? <Measurement>[]
          : (await extDb.query('measurements'))
              .map(Measurement.fromMap)
              .toList();
      final extTasks = extTaskCols.isEmpty
          ? <Map<String, Object?>>[]
          : await extDb.query(
              'tasklists',
              orderBy: extTaskCols.containsKey('manual_order')
                  ? 'manual_order IS NOT NULL ASC, manual_order ASC, created_at DESC, id DESC'
                  : 'created_at DESC, id DESC',
            );

      final extScadenzeRows = extScadCols.isEmpty
          ? <Map<String, Object?>>[]
          : await extDb.query('scadenze');
      final extCardsRows = extCardCols.isEmpty
          ? <Map<String, Object?>>[]
          : await extDb.query('cards');
      final extCatRows = extCatCols.isEmpty
          ? <Map<String, Object?>>[]
          : await extDb.query('categorie');

      await localDb.transaction((txn) async {
        final previousUsage = <String, int>{
          for (final row in await txn.query('categorie'))
            (row['nome'] as String).trim().toLowerCase():
                row['usage_state'] as int? ?? 2,
        };
        if (replaceExisting) {
          if (extScadCols.isNotEmpty) await txn.delete('scadenze');
          if (extCardCols.isNotEmpty) await txn.delete('cards');
          if (extCatCols.isNotEmpty) await txn.delete('categorie');
          if (extTaskCols.isNotEmpty) await txn.delete('tasklists');
          if (extMeasurementCols.isNotEmpty) await txn.delete('measurements');
        }

        for (final item in extMeasurements) {
          await txn.insert('measurements', item.toMap()..remove('id'));
        }

        // When appending a full database, preserve both groups' relative
        // manual orders; duplicate ranks must not interleave the lists.
        var nextTaskRank = 0;
        if (!replaceExisting && extTasks.isNotEmpty) {
          final current = await txn.query(
            'tasklists',
            columns: ['id'],
            orderBy:
                'manual_order IS NOT NULL ASC, manual_order ASC, created_at DESC, id DESC',
          );
          final batch = txn.batch();
          for (final row in current) {
            batch.update(
              'tasklists',
              {'manual_order': nextTaskRank++},
              where: 'id = ?',
              whereArgs: [row['id']],
            );
          }
          await batch.commit(noResult: true);
        }
        for (final row in extTasks) {
          final mapped = <String, Object?>{
            for (final key in [
              'title',
              'created_at',
              'items',
              'completed',
              'deleted_at',
              'image_path',
              'background_color',
              'foreground_color',
              'manual_order',
            ])
              if (row.containsKey(key)) key: row[key],
          };
          if (!replaceExisting) mapped['manual_order'] = nextTaskRank++;
          await txn.insert('tasklists', mapped);
        }
        for (final row in extCatRows) {
          final nome = (row['nome'] ?? row['name'] ?? '').toString().trim();
          if (nome.isEmpty) continue;
          await txn.insert(
              'categorie',
              {
                'nome': nome,
                if (row.containsKey('descrizione'))
                  'descrizione': row['descrizione'],
                'usage_state': [0, 1, 2].contains(row['usage_state'])
                    ? row['usage_state']
                    : 2,
              },
              conflictAlgorithm: ConflictAlgorithm.ignore);
          final incoming = [0, 1, 2].contains(row['usage_state'])
              ? row['usage_state'] as int
              : 2;
          final prior = previousUsage[nome.toLowerCase()];
          final usage = prior == 1 || incoming == 1
              ? 1
              : prior == 2 || incoming == 2
                  ? 2
                  : 0;
          if (usage != 0)
            await txn.rawUpdate(
              'UPDATE categorie SET usage_state=CASE WHEN usage_state=1 OR ?=1 THEN 1 ELSE 2 END WHERE LOWER(nome)=LOWER(?)',
              [usage, nome],
            );
          importedCategorie++;
        }

        const aliasMap = <String, List<String>>{
          'is_entrata': ['isEntrata', 'entrata'],
          'data_scadenza': ['dataScadenza', 'scadenza', 'data'],
          'sveglia_anticipo_attiva': ['svegliaAnticipoAttiva'],
          'minuti_anticipo_sveglia': [
            'minutiAnticipoSveglia',
            'giorniPreavviso',
          ],
          'sveglia_attiva': ['svegliaAttiva'],
          'ora_sveglia': ['oraSveglia'],
          'serie_id': ['serieId'],
          'image_path': ['imagePath'],
          'allegato_path': ['allegatoPath'],
          'maps_location': ['mapsLocation'],
        };

        for (final row in extScadenzeRows) {
          final mapped = <String, Object?>{};
          for (final col in localScadInfo) {
            final colName = col['name']?.toString() ?? '';
            if (colName.isEmpty || colName == 'id') continue;
            final notNull = (col['notnull'] as int? ?? 0) == 1;
            final val = _pickAliasedValue(
              row,
              colName,
              aliasMap[colName] ?? const [],
            );

            if (val != null) {
              mapped[colName] = val;
            } else if (notNull) {
              if (colName == 'titolo') {
                mapped[colName] = 'Attività importata';
              } else if (colName == 'categoria') {
                mapped[colName] = 'Altro';
              } else if (colName == 'periodicita') {
                mapped[colName] = 'Una tantum';
              } else if (colName == 'data_scadenza') {
                mapped[colName] = DateTime.now().toIso8601String();
              } else if (colName == 'ora_sveglia') {
                mapped[colName] = '09:00';
              } else if (colName == 'minuti_anticipo_sveglia') {
                mapped[colName] = 1440;
              } else if (colName == 'sveglia_anticipo_attiva' ||
                  colName == 'sveglia_attiva' ||
                  colName == 'attiva') {
                mapped[colName] = 1;
              } else {
                mapped[colName] = 0;
              }
            }
          }

          await txn.insert('scadenze', mapped);
          importedScadenze++;

          final cat = (mapped['categoria'] ?? '').toString().trim();
          if (cat.isNotEmpty) {
            await txn.insert(
                'categorie',
                {
                  'nome': cat,
                },
                conflictAlgorithm: ConflictAlgorithm.ignore);
          }
        }

        for (final row in extCardsRows) {
          final nome = (row['nome'] ?? row['name'] ?? '').toString().trim();
          if (nome.isEmpty) continue;
          final codice = (row['codice'] ?? row['code'] ?? '').toString();
          final imagePath = row['imagePath'] ?? row['image_path'];
          final sortOrderRaw =
              row['sortOrder'] ?? row['sort_order'] ?? importedCards;
          final sortOrder = sortOrderRaw is int
              ? sortOrderRaw
              : int.tryParse(sortOrderRaw.toString()) ?? importedCards;

          await txn.insert('cards', {
            'nome': nome,
            'codice': codice,
            'imagePath': imagePath,
            'attachmentPaths': row['attachmentPaths'] is String
                ? row['attachmentPaths']
                : null,
            'sortOrder': sortOrder,
          });
          importedCards++;
        }
      });

      _owner._notifyDbChanged();

      return DbImportResult(
        scadenzeImported: importedScadenze,
        cardsImported: importedCards,
        categorieImported: importedCategorie,
      );
    } finally {
      await extDb.close();
    }
  }
}
