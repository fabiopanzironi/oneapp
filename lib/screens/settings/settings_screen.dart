import 'package:flutter/material.dart';

import '../../app/app_colors.dart';
import '../../models/attivita_form_options.dart';
import '../../services/database/database_helper.dart';
import '../../services/notifications/alarm_service.dart';
import '../../services/settings/advance_notification_settings.dart';
import '../../services/voice/voice_input_settings.dart';
import '../../widgets/common/oneapp_top_header.dart';
import '../../widgets/account/account_settings_dialog.dart';
import '../../widgets/notifications/android_permissions_dialog.dart';
import '../backup/sync_lan_screen.dart';
import 'features_screen.dart';

part 'voice_settings_page.dart';
part 'alarm_settings_page.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});
  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

typedef _SettingsItem = ({
  String name,
  String description,
  IconData icon,
  Future<void> Function() open,
});

class _SettingsScreenState extends State<SettingsScreen>
    with _VoiceSettingsPage, _AlarmSettingsPage {
  final _query = TextEditingController();
  bool _opening = false;

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  Future<void> _page(Widget child) async {
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => child));
  }

  Future<void> _open(Future<void> Function() callback) async {
    if (_opening) return;
    FocusScope.of(context).unfocus();
    setState(() => _opening = true);
    try {
      await callback();
    } catch (e) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Impossibile aprire o salvare le impostazioni.'),
          ),
        );
    } finally {
      DatabaseHelper.instance.dbChangeNotifier.value++;
      if (mounted) setState(() => _opening = false);
    }
  }

  List<_SettingsItem> get _preferences => [
        (
          name: 'Sveglie e avvisi',
          description: 'Notifiche, durata e promemoria',
          icon: Icons.alarm,
          open: _apriDialogImpostazioniAvvisi,
        ),
        (
          name: 'Impostazioni vocali',
          description: 'Guida, voce e tempi di ascolto',
          icon: Icons.mic_none,
          open: _apriImpostazioniVocali,
        ),
        (
          name: 'Funzionalità',
          description: 'Nome, visibilità e ordine delle sezioni',
          icon: Icons.tune,
          open: () => _page(const FeaturesScreen()),
        ),
      ];

  List<_SettingsItem> get _data => [
        (
          name: 'Account Ainapp',
          description:
              'Profilo e registrazione facoltativa, accesso e password',
          icon: Icons.manage_accounts_outlined,
          open: () async {
            await showAccountSettingsPage(context);
          },
        ),
        (
          name: 'Backup e ripristino',
          description: 'Esportazione, importazione e sincronizzazione',
          icon: Icons.storage_outlined,
          open: () => _page(const SyncLanScreen()),
        ),
      ];

  List<_SettingsItem> _filter(List<_SettingsItem> list) => list.where((item) {
        final q = _query.text.trim().toLowerCase();
        return '${item.name} ${item.description}'.toLowerCase().contains(q);
      }).toList();

  Widget _group(String name, List<_SettingsItem> items) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(2, 20, 2, 8),
            child: Text(
              name,
              style: const TextStyle(
                color: kAppPrimary,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          Material(
            color: const Color(0xFFF1F6FC),
            borderRadius: BorderRadius.circular(16),
            clipBehavior: Clip.antiAlias,
            child: Column(
              children: [
                for (var i = 0; i < items.length; i++) ...[
                  if (i > 0)
                    const Divider(height: 1, indent: 12, endIndent: 12),
                  ListTile(
                    enabled: !_opening,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),
                    leading: Container(
                      width: 42,
                      height: 42,
                      decoration: BoxDecoration(
                        color: kAppAccentSoft,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Icon(items[i].icon, color: kAppPrimary),
                    ),
                    title: Text(
                      items[i].name,
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    subtitle: Text(items[i].description),
                    trailing: const Icon(
                      Icons.chevron_right,
                      color: Colors.blueGrey,
                    ),
                    onTap: () => _open(items[i].open),
                  ),
                ],
              ],
            ),
          ),
        ],
      );

  @override
  Widget build(BuildContext context) {
    final preferences = _filter(_preferences);
    final data = _filter(_data);
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: const OneAppTopHeader(
        titleText: 'Impostazioni',
        showSettings: false,
      ),
      body: SafeArea(
        top: false,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            TextField(
              controller: _query,
              onChanged: (_) => setState(() {}),
              textInputAction: TextInputAction.search,
              decoration: InputDecoration(
                hintText: 'Cerca nelle impostazioni',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: _query.text.isEmpty
                    ? null
                    : IconButton(
                        tooltip: 'Azzera ricerca',
                        onPressed: () => setState(_query.clear),
                        icon: const Icon(Icons.close),
                      ),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
            if (preferences.isNotEmpty) _group('Preferenze', preferences),
            if (data.isNotEmpty) _group('Dati personali', data),
            if (preferences.isEmpty && data.isEmpty)
              const Padding(
                padding: EdgeInsets.all(28),
                child: Center(child: Text('Nessuna impostazione trovata')),
              ),
          ],
        ),
      ),
    );
  }
}

/// Preserves existing settings controls while presenting a full screen.
class SettingsEditorFrame extends StatelessWidget {
  final Widget title;
  final Widget content;
  final List<Widget> actions;
  const SettingsEditorFrame({
    super.key,
    required this.title,
    required this.content,
    required this.actions,
  });

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: const OneAppTopHeader(showSettings: false),
        body: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                DefaultTextStyle.merge(
                  style: const TextStyle(
                    fontSize: 23,
                    fontWeight: FontWeight.w700,
                    color: kAppPrimary,
                  ),
                  child: title,
                ),
                const SizedBox(height: 16),
                Expanded(child: content),
                const SizedBox(height: 8),
                if (actions.isNotEmpty)
                  SizedBox(
                    height: 46,
                    child: FilledButtonTheme(
                      data: FilledButtonThemeData(
                        style: FilledButton.styleFrom(
                          backgroundColor: const Color(0xFF1565C0),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                      ),
                      child: actions.last,
                    ),
                  ),
              ],
            ),
          ),
        ),
      );
}
