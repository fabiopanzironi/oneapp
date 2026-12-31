import 'package:flutter/material.dart';

import '../../app/app_colors.dart';
import '../../services/settings/navigation_settings.dart';
import '../../widgets/common/oneapp_top_header.dart';
import '../../widgets/common/section_icon.dart';

/// The same selection rule is used in the live bar and the settings preview.
class SectionNavigation extends StatelessWidget {
  final NavigationConfig config;
  final AppSection selected;
  final ValueChanged<AppSection>? onSelected;
  const SectionNavigation({
    super.key,
    required this.config,
    required this.selected,
    this.onSelected,
  });

  Future<void> _select(BuildContext context, int index) async {
    if (onSelected == null) return;
    final direct = config.primary;
    if (index < direct.length) {
      onSelected!(direct[index]);
      return;
    }
    final result = await Navigator.of(context).push<AppSection>(
      MaterialPageRoute(
        builder: (_) => _MoreSections(config: config, current: selected),
      ),
    );
    if (context.mounted &&
        result != null &&
        NavigationSettings.instance.config.value.enabled.contains(result))
      onSelected!(result);
  }

  @override
  Widget build(BuildContext context) {
    final primary = config.primary, overflow = config.overflow;
    final scheme = Theme.of(context).colorScheme;
    final dark = scheme.brightness == Brightness.dark;
    final index = primary.indexOf(selected);
    if (primary.length == 1) {
      return Material(
        color: dark ? scheme.surface : Colors.white,
        child: SafeArea(
          top: false,
          child: SizedBox(
            height: 66,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: kAppAccentSoft,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: SectionIcon(
                    section: primary.single,
                    assetPath: config.iconFor(primary.single),
                    color: kAppPrimary,
                  ),
                ),
                Text(
                  config.labelFor(primary.single),
                  style: const TextStyle(fontSize: 12),
                ),
              ],
            ),
          ),
        ),
      );
    }
    return NavigationBar(
      height: 68,
      backgroundColor: dark ? scheme.surface : Colors.white,
      indicatorColor: dark ? scheme.primaryContainer : kAppAccentSoft,
      labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
      selectedIndex:
          index < 0 ? (overflow.isEmpty ? 0 : primary.length) : index,
      onDestinationSelected: (index) => _select(context, index),
      destinations: [
        for (final section in primary)
          NavigationDestination(
            icon: SectionIcon(
              section: section,
              assetPath: config.iconFor(section),
            ),
            label: config.labelFor(section),
          ),
        if (overflow.isNotEmpty)
          const NavigationDestination(
            icon: Icon(Icons.more_horiz),
            label: 'Altro',
          ),
      ],
    );
  }
}

class _MoreSections extends StatelessWidget {
  final NavigationConfig config;
  final AppSection current;
  const _MoreSections({required this.config, required this.current});

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: const OneAppTopHeader(titleText: 'Altro', showSettings: false),
        body: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            for (final section in config.overflow)
              Card(
                color: current == section ? kAppAccentSoft : Colors.white,
                child: ListTile(
                  leading: SectionIcon(
                    section: section,
                    assetPath: config.iconFor(section),
                    size: 32,
                    color: kAppPrimary,
                  ),
                  title: Text(config.labelFor(section)),
                  trailing: Icon(
                    current == section ? Icons.check : Icons.chevron_right,
                  ),
                  onTap: () => Navigator.pop(context, section),
                ),
              ),
          ],
        ),
      );
}
