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
}

class NavigationConfig {
  static const maxLabelLength = 24;

  NavigationConfig(Iterable<AppSection> order, Iterable<AppSection> enabled,
      {Map<AppSection, String> labels = const {}})
      : order = List.unmodifiable(<AppSection>{AppSection.dashboard, ...order, ...AppSection.values}),
        enabled = Set.unmodifiable(<AppSection>{AppSection.dashboard, ...enabled}),
        labels = Map.unmodifiable({
          for (final entry in labels.entries)
            if (entry.value.trim().isNotEmpty && entry.value.trim() != entry.key.label)
              entry.key: entry.value.trim(),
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
  String labelFor(AppSection section) => labels[section] ?? section.label;
  List<AppSection> get visible => order.where(enabled.contains).toList();

  /// Con più di quattro funzioni, tre accessi diretti e il menu Altro.
  /// Misurazioni rimane raggiungibile senza passare dal menu, se attiva.
  List<AppSection> get primary {
    final sections = visible;
    if (sections.length <= 4) return sections;
    final direct = sections.take(3).toList();
    if (sections.contains(AppSection.misurazioni) &&
        !direct.contains(AppSection.misurazioni)) {
      direct[2] = AppSection.misurazioni;
    }
    return direct;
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
    if (raw == null) { config.value = NavigationConfig.defaults(); return; }
    final decoded = jsonDecode(raw) as Map<String, dynamic>;
    final order = (decoded['order'] as List?)?.whereType<String>().toList();
    final enabled = (decoded['enabled'] as List?)?.whereType<String>().toList();
    List<AppSection> parse(List<String> values) => values.expand((name) => AppSection.values.where((s) => s.name == name)).toList();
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
    config.value = NavigationConfig(
      order == null ? AppSection.values : parse(order),
      enabledSections,
      labels: labels,
    );
  }

  Future<void> save(NavigationConfig value) async {
    final prefs = await SharedPreferences.getInstance();
    if (!await prefs.setString(_key, jsonEncode({
      'order': value.order.map((s) => s.name).toList(),
      'enabled': value.enabled.map((s) => s.name).toList(),
      'labels': {for (final entry in value.labels.entries) entry.key.name: entry.value},
    }))) {
      throw StateError('Impossibile salvare la configurazione');
    }
    config.value = value;
  }
}
