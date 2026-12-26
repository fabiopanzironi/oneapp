import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

enum AppSection {
  dashboard('Dashboard', Icons.dashboard_outlined),
  calendario('Calendario', Icons.calendar_month_outlined),
  tasklist('Tasklist', Icons.checklist),
  card('Card', Icons.credit_card_outlined);
  const AppSection(this.label, this.icon);
  final String label;
  final IconData icon;
}

class NavigationConfig {
  NavigationConfig(Iterable<AppSection> order, Iterable<AppSection> enabled)
      : order = List.unmodifiable(<AppSection>{AppSection.dashboard, ...order, ...AppSection.values}),
        enabled = Set.unmodifiable(<AppSection>{AppSection.dashboard, ...enabled});
  factory NavigationConfig.defaults() => NavigationConfig(AppSection.values, AppSection.values);
  final List<AppSection> order;
  final Set<AppSection> enabled;
  List<AppSection> get visible => order.where(enabled.contains).toList();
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
    config.value = NavigationConfig(order == null ? AppSection.values : parse(order), enabled == null ? AppSection.values : parse(enabled));
  }
  Future<void> save(NavigationConfig value) async {
    final prefs = await SharedPreferences.getInstance();
    if (!await prefs.setString(_key, jsonEncode({'order': value.order.map((s) => s.name).toList(), 'enabled': value.enabled.map((s) => s.name).toList()}))) {
      throw StateError('Impossibile salvare la configurazione');
    }
    config.value = value;
  }
}
