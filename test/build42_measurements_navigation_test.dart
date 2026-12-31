import 'package:ainapp/models/measurement.dart';
import 'package:ainapp/screens/home/section_navigation.dart';
import 'package:ainapp/screens/measurements/measurement_export.dart';
import 'package:ainapp/screens/settings/settings_screen.dart';
import 'package:ainapp/services/settings/navigation_settings.dart';
import 'package:ainapp/widgets/common/oneapp_top_header.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test(
      'Misurazioni: disattivata per default; Altro conserva tutte le funzioni abilitate',
      () {
    final defaults = NavigationConfig.defaults();
    expect(defaults.visible, [AppSection.dashboard, AppSection.calendario]);
    final three = NavigationConfig(AppSection.values, [
      ...defaults.enabled,
      AppSection.misurazioni,
    ]);
    expect(three.primary, [
      AppSection.dashboard,
      AppSection.calendario,
      AppSection.misurazioni,
    ]);
    expect(three.overflow, isEmpty);
    final all = NavigationConfig(AppSection.values, AppSection.values);
    expect(all.primary, [
      AppSection.dashboard,
      AppSection.calendario,
      AppSection.tasklist,
    ]);
    expect(all.overflow, [
      AppSection.card,
      AppSection.documenti,
      AppSection.misurazioni,
    ]);
    expect({...all.primary, ...all.overflow}, AppSection.values.toSet());
  });

  test('Configurazione precedente: Misurazioni rimane nascosta', () async {
    SharedPreferences.setMockInitialValues({
      'ainapp_navigation_config_v1':
          '{"order":["dashboard","calendario","documenti"],"enabled":["dashboard","calendario","documenti"]}',
    });
    final settings = NavigationSettings.instance;
    await settings.load();
    expect(
      settings.config.value.enabled,
      isNot(contains(AppSection.misurazioni)),
    );
    expect(settings.config.value.order, contains(AppSection.misurazioni));
    await settings.save(
      NavigationConfig(settings.config.value.order, {
        ...settings.config.value.enabled,
        AppSection.misurazioni,
      }),
    );
    await settings.load();
    expect(settings.config.value.enabled, contains(AppSection.misurazioni));
  });

  test(
    'Misurazione: note multilinea, tre allegati, valore e secondo valore',
    () {
      final item = Measurement(
        id: 8,
        kind: MeasurementKind.pressure,
        name: 'Pressione arteriosa',
        unit: 'mmHg',
        value: 120,
        secondValue: 80,
        recordedAt: DateTime(2026, 12, 30, 8, 15),
        notes: 'Prima riga\nSeconda riga\nTerza riga\nQuarta riga',
        attachments: ['a.pdf', 'b.jpg', 'c.png'],
      );
      final loaded = Measurement.fromMap(item.toMap());
      expect(loaded.displayValue, '120/80 mmHg');
      expect(loaded.notes, item.notes);
      expect(loaded.attachments, item.attachments);
      expect(loaded.recordedAt, item.recordedAt);
      expect(Measurement.parseValue('78,5234'), 78.5234);
      expect(Measurement.parseValue('NaN'), isNull);
      expect(Measurement.parseValue('-2'), isNull);
      expect(Measurement.parseValue('-2', positive: false), -2);
      expect(Measurement.formatNumber(78.5234), '78,5234');
      expect(MeasurementExport.csv([item]), contains('"120";"80";"mmHg"'));
    },
  );

  testWidgets('Altro apre la lista delle sezioni e ne consente la selezione', (
    tester,
  ) async {
    final config = NavigationConfig(AppSection.values, AppSection.values);
    NavigationSettings.instance.config.value = config;
    AppSection selected = AppSection.dashboard;
    await tester.pumpWidget(
      MaterialApp(
        home: StatefulBuilder(
          builder: (context, update) => Scaffold(
            body: Text(selected.label),
            bottomNavigationBar: SectionNavigation(
              config: config,
              selected: selected,
              onSelected: (s) => update(() => selected = s),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Altro'));
    await tester.pumpAndSettle();
    expect(find.text('Documenti'), findsOneWidget);
    await tester.tap(find.text('Documenti'));
    await tester.pumpAndSettle();
    expect(selected, AppSection.documenti);
    expect(find.text('Documenti'), findsOneWidget);
  });

  testWidgets(
    'Menu apre Impostazioni come pagina; ricerca filtra la lista',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          routes: {'/settings': (_) => const SettingsScreen()},
          home: const Scaffold(appBar: OneAppTopHeader()),
        ),
      );
      await tester.tap(find.byTooltip('Menu Ainapp'));
      await tester.pumpAndSettle();
      expect(find.text('Categorie'), findsOneWidget);
      expect(find.text('Comunicazioni ricevute'), findsOneWidget);
      await tester.tap(find.text('Impostazioni'));
      await tester.pumpAndSettle();
      expect(find.byType(SettingsScreen), findsOneWidget);
      expect(find.byType(AlertDialog), findsNothing);
      expect(find.text('Impostazioni vocali'), findsOneWidget);
      await tester.enterText(find.byType(TextField), 'vocali');
      await tester.pump();
      expect(find.text('Impostazioni vocali'), findsOneWidget);
      expect(find.text('Categorie'), findsNothing);
      await tester.tap(find.byTooltip('Azzera ricerca'));
      await tester.pump();
      expect(find.text('Backup e ripristino'), findsOneWidget);
    },
  );
}
