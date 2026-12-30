import 'dart:convert';

import 'package:ainapp/services/settings/navigation_settings.dart';
import 'package:ainapp/screens/settings/features_screen.dart';
import 'package:ainapp/screens/dashboard/dashboard_category_filter.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'Nomi personalizzati: persistenza, identità, ordine e visibilità',
    () async {
      SharedPreferences.setMockInitialValues({});
      final settings = NavigationSettings.instance;
      await settings.save(
        NavigationConfig(
          [AppSection.documenti, AppSection.card],
          [AppSection.documenti],
          labels: {
            AppSection.dashboard: 'Attività',
            AppSection.documenti: 'Archivio',
            AppSection.card: 'Tessere',
          },
        ),
      );
      settings.config.value = NavigationConfig.defaults();
      await settings.load();
      final restored = settings.config.value;
      expect(restored.visible, [AppSection.dashboard, AppSection.documenti]);
      expect(restored.labelFor(AppSection.dashboard), 'Attività');
      expect(restored.labelFor(AppSection.documenti), 'Archivio');
      expect(restored.labelFor(AppSection.card), 'Tessere');
      expect(restored.labelFor(AppSection.calendario), 'Calendario');
      await settings.save(
        NavigationConfig(
          restored.order,
          restored.enabled,
          labels: {...restored.labels}..remove(AppSection.documenti),
        ),
      );
      await settings.load();
      expect(settings.config.value.labelFor(AppSection.documenti), 'Documenti');
    },
  );

  test(
    'Configurazione precedente: nomi originali senza perdere la visibilità',
    () async {
      SharedPreferences.setMockInitialValues({
        'ainapp_navigation_config_v1': jsonEncode({
          'order': AppSection.values.map((s) => s.name).toList(),
          'enabled': ['dashboard', 'tasklist'],
        }),
      });
      final settings = NavigationSettings.instance;
      await settings.load();
      expect(settings.config.value.labels, isEmpty);
      expect(settings.config.value.visible, [
        AppSection.dashboard,
        AppSection.tasklist,
      ]);
      expect(settings.config.value.labelFor(AppSection.tasklist), 'Tasklist');
    },
  );

  testWidgets('Il tocco sul nome rinomina e aggiorna anteprima', (
    tester,
  ) async {
    NavigationSettings.instance.config.value = NavigationConfig(
      AppSection.values,
      AppSection.values,
    );
    tester.view.physicalSize = const Size(800, 1100);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(const MaterialApp(home: FeaturesScreen()));
    final tile = find.byKey(const ValueKey('tile-documenti'));
    final name = find.descendant(of: tile, matching: find.text('Documenti'));
    expect(find.byIcon(Icons.edit_outlined), findsWidgets);
    await tester.tap(name);
    await tester.pumpAndSettle();
    expect(find.text('Rinomina funzionalità'), findsOneWidget);
    await tester.enterText(find.byType(TextFormField), 'Archivio');
    await tester.tap(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.widgetWithText(FilledButton, 'Conferma'),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Archivio'), findsNWidgets(2)); // tile and preview
    expect(find.text('Nome originale: Documenti'), findsOneWidget);
    await tester.tap(
      find.descendant(of: tile, matching: find.text('Archivio')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ripristina nome'));
    await tester.pumpAndSettle();
    expect(find.text('Archivio'), findsNothing);
    expect(find.text('Documenti'), findsNWidgets(2));
  });

  test(
    'Categorie multiple in OR, confronto senza maiuscole, azzera = tutte',
    () {
      final options = dashboardCategoryOptions([
        ' Gas ',
        'Luce',
        'GAS',
        '',
        'Tutte',
      ]);
      expect(options.keys, containsAll(['gas', 'luce', '', 'tutte']));
      expect(options.length, 4);
      expect(options[''], 'Senza categoria');
      expect(matchesDashboardCategory('Gas', {'gas', 'luce'}), isTrue);
      expect(matchesDashboardCategory(' LUCE ', {'gas', 'luce'}), isTrue);
      expect(matchesDashboardCategory('Affitto', {'gas', 'luce'}), isFalse);
      expect(matchesDashboardCategory('Affitto', {}), isTrue);
      expect(matchesDashboardCategory('', {''}), isTrue);
      expect(matchesDashboardCategory('Gas', {'tutte'}), isFalse);
    },
  );

  testWidgets('Pannello nascosto, selezione multipla, Azzera e annulla', (
    tester,
  ) async {
    Set<String> selected = {};
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (ctx) {
              return TextButton(
                onPressed: () async {
                  final result = await showDashboardCategoryFilter(
                    ctx,
                    categories: dashboardCategoryOptions([
                      'Gas',
                      'Luce',
                      'Affitto',
                    ]),
                    selected: selected,
                  );
                  if (result != null) selected = result;
                },
                child: const Text('Apri filtro'),
              );
            },
          ),
        ),
      ),
    );
    expect(find.text('Filtra per categoria'), findsNothing);
    await tester.tap(find.text('Apri filtro'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Gas'));
    await tester.tap(find.text('Luce'));
    await tester.pumpAndSettle();
    expect(find.text('2 selezionate'), findsOneWidget);
    await tester.tap(find.text('Applica'));
    await tester.pumpAndSettle();
    expect(selected, {'gas', 'luce'});
    await tester.tap(find.text('Apri filtro'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Azzera'));
    await tester.pumpAndSettle();
    expect(find.text('Tutte le categorie'), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(selected, {'gas', 'luce'});
    await tester.tap(find.text('Apri filtro'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Azzera'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Applica'));
    await tester.pumpAndSettle();
    expect(selected, isEmpty);
  });
}
