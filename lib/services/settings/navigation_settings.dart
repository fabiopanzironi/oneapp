import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

enum AppSection {
  dashboard('Dashboard', Icons.dashboard_outlined),
  calendario('Calendario', Icons.calendar_month_outlined),
  tasklist('Tasklist', Icons.checklist),
  card('Card', Icons.credit_card_outlined),
  documenti('Documenti', Icons.folder_outlined),
  misurazioni('Misurazioni', Icons.monitor_weight_outlined);

  const AppSection(this.label, this.icon);
  final String label;
  final IconData icon;
  List<String> get alternativeIcons => switch (this) {
    AppSection.dashboard => const [
      '011_casa.png',
      '031_computer.png',
      '148_puzzle.png',
    ],
    AppSection.calendario => const [
      '005_calendario.png',
      '23_agenda.webp',
      '044_orologio.png',
    ],
    AppSection.tasklist => const [
      '043_checklist.png',
      '185_matita.png',
      '191_quaderno.png',
    ],
    AppSection.card => const [
      '002_carta_di_credito.png',
      '003_portafoglio.png',
      '001_bancomat.png',
    ],
    AppSection.documenti => const [
      '042_cartella.png',
      '041_documento.png',
      '006_contratto.png',
    ],
    AppSection.misurazioni => const [
      '151_battito_cardiaco.png',
      '182_metro_a_nastro.png',
      '154_termometro.png',
    ],
  };
  String? assetFor(int choice) =>
      choice >= 1 && choice <= alternativeIcons.length
      ? 'assets/images/${alternativeIcons[choice - 1]}'
      : null;
}

class NavigationConfig {
  static const maxLabelLength = 24;

  NavigationConfig(
    Iterable<AppSection> order,
    Iterable<AppSection> enabled, {
    Map<AppSection, String> labels = const {},
    Map<AppSection, String> icons = const {},
  }) : order = List.unmodifiable(<AppSection>{
         AppSection.dashboard,
         ...order,
         ...AppSection.values,
       }),
       enabled = Set.unmodifiable(<AppSection>{
         AppSection.dashboard,
         ...enabled,
       }),
       labels = Map.unmodifiable({
         for (final entry in labels.entries)
           if (entry.value.trim().isNotEmpty &&
               entry.value.trim() != entry.key.label)
             entry.key: entry.value.trim(),
       }),
       icons = Map.unmodifiable({
         for (final entry in icons.entries)
           if (isSystemIcon(entry.value)) entry.key: entry.value,
       });

  static const defaultEnabled = <AppSection>[
    AppSection.dashboard,
    AppSection.calendario,
  ];

  factory NavigationConfig.defaults() =>
      NavigationConfig(AppSection.values, defaultEnabled);

  final List<AppSection> order;
  final Set<AppSection> enabled;
  // Section identity is always the enum; labels are presentation only.
  final Map<AppSection, String> labels;
  final Map<AppSection, String> icons;
  String? iconFor(AppSection section) => icons[section];

  /// Never accepts file paths, URLs or content URIs. The picker supplies
  /// paths directly from Flutter’s bundled asset manifest.
  static bool isSystemIcon(String value) =>
      RegExp(
        r'^assets/images/[^/\\]+\.(png|webp|jpg|jpeg|gif)$',
        caseSensitive: false,
      ).hasMatch(value) &&
      !value.contains('..');
  String labelFor(AppSection section) => labels[section] ?? section.label;
  List<AppSection> get visible => order.where(enabled.contains).toList();

  /// Con più di quattro funzioni, tre accessi diretti e il menu Altro.
  /// L’ordine scelto vale anche per le sezioni in Altro.
  List<AppSection> get primary {
    final sections = visible;
    if (sections.length <= 4) return sections;
    return sections.take(3).toList();
  }

  List<AppSection> get overflow =>
      visible.where((section) => !primary.contains(section)).toList();
}

class NavigationSettings {
  NavigationSettings._();
  static final instance = NavigationSettings._();
  final config = ValueNotifier<NavigationConfig>(NavigationConfig.defaults());
  static const _key = 'ainapp_navigation_config_v1';

  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_key);
    if (raw == null) {
      config.value = NavigationConfig.defaults();
      return;
    }
    try {
      config.value = decode(raw);
    } catch (_) {
      config.value = NavigationConfig.defaults();
    }
  }

  static NavigationConfig decode(String raw) {
    final decoded = jsonDecode(raw) as Map<String, dynamic>;
    final order = (decoded['order'] as List?)?.whereType<String>().toList();
    final enabled = (decoded['enabled'] as List?)?.whereType<String>().toList();
    List<AppSection> parse(List<String> values) => values
        .expand((name) => AppSection.values.where((s) => s.name == name))
        .toList();
    // Keep an explicit saved choice. Newly introduced optional sections
    // stay hidden until enabled in Settings, including in older configs.
    final enabledSections = enabled == null
        ? NavigationConfig.defaultEnabled
        : parse(enabled);
    final labels = <AppSection, String>{};
    final rawLabels = decoded['labels'];
    if (rawLabels is Map) {
      for (final section in AppSection.values) {
        final value = rawLabels[section.name];
        if (value is String) labels[section] = value;
      }
    }
    final icons = <AppSection, String>{};
    final rawIcons = decoded['icons'];
    if (rawIcons is Map) {
      for (final section in AppSection.values) {
        final value = rawIcons[section.name];
        if (value is String && NavigationConfig.isSystemIcon(value))
          icons[section] = value;
        if (value is int) {
          final asset = section.assetFor(value);
          if (asset != null) icons[section] = asset;
        }
      }
    }
    return NavigationConfig(
      order == null ? AppSection.values : parse(order),
      enabledSections,
      labels: labels,
      icons: icons,
    );
  }

  Future<void> save(NavigationConfig value) async {
    final prefs = await SharedPreferences.getInstance();
    if (!await prefs.setString(
      _key,
      jsonEncode({
        'order': value.order.map((s) => s.name).toList(),
        'enabled': value.enabled.map((s) => s.name).toList(),
        'labels': {
          for (final entry in value.labels.entries) entry.key.name: entry.value,
        },
        'icons': {
          for (final entry in value.icons.entries) entry.key.name: entry.value,
        },
      }),
    )) {
      throw StateError('Impossibile salvare la configurazione');
    }
    config.value = value;
  }
}
