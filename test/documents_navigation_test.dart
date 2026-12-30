import 'dart:convert';
import 'package:ainapp/services/settings/navigation_settings.dart';
import 'package:ainapp/services/attachments/card_file_actions.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('Documenti resta nascosta nelle configurazioni precedenti e si può attivare', () async {
    SharedPreferences.setMockInitialValues({
      'ainapp_navigation_config_v1': jsonEncode({
        'order': ['dashboard', 'tasklist', 'card'],
        'enabled': ['dashboard', 'card'],
      }),
    });
    final settings = NavigationSettings.instance;
    await settings.load();
    expect(settings.config.value.visible, [AppSection.dashboard, AppSection.card]);
    expect(settings.config.value.order, contains(AppSection.documenti));
    await settings.save(NavigationConfig(settings.config.value.order,
        {...settings.config.value.enabled, AppSection.documenti}));
    await settings.load();
    expect(settings.config.value.visible, [AppSection.dashboard, AppSection.card, AppSection.documenti]);
    await settings.save(NavigationConfig(settings.config.value.order,
        settings.config.value.enabled.where((s) => s != AppSection.documenti)));
    await settings.load();
    expect(settings.config.value.visible, [AppSection.dashboard, AppSection.card]);
    expect(settings.config.value.order, contains(AppSection.documenti));
  });

  test('I file condivisi mantengono estensione e tipo', () {
    expect(CardFileActions.isPdf('/file/CERTIFICATO.PDF'), isTrue);
    expect(CardFileActions.mimeType('/file/CERTIFICATO.PDF'), 'application/pdf');
    expect(CardFileActions.mimeType('/file/photo.jpg'), 'image/jpeg');
    expect(CardFileActions.exportName('Patente di guida', '/a/doc.pdf'), 'Patente di guida.pdf');
    expect(CardFileActions.exportName('A/B', '/a/doc.png'), 'A_B.png');
  });
}
