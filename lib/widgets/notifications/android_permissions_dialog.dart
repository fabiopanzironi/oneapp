import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../app/app_colors.dart';
import '../../services/notifications/alarm_service.dart';

bool _permissionDialogVisible = false;
const _permissionAcknowledgedKey = 'ainapp_permissions_prompt_ack_v1';
Future<bool> permissionsPromptAcknowledged() async => (await SharedPreferences.getInstance()).getBool(_permissionAcknowledgedKey) ?? false;
Future<void> acknowledgePermissionsPrompt() async { await (await SharedPreferences.getInstance()).setBool(_permissionAcknowledgedKey,true); }

bool get androidPermissionsDialogVisible => _permissionDialogVisible;

/// True only if the requested Android capabilities are available.
bool androidAlertsReady(Map<String, bool> status, {bool needsAlarm = true}) {
  return status['notifications'] == true &&
      status['ordinaryChannel'] != false &&
      status['ordinaryVibration'] != false &&
      status['exact'] == true &&
      (!needsAlarm ||
          (status['fullscreen'] == true &&
              status['alarmChannel'] != false));
}

Future<bool> showAndroidAlertPermissionsDialog(
  BuildContext context, {
  Map<String, bool>? initialStatus,
}) async {
  final service = AlarmService.instance;
  if (!service.isAndroid) return true;
  if (_permissionDialogVisible) return false;
  final status = initialStatus ?? await service.androidStatus();
  if (!context.mounted) return false;
  if (androidAlertsReady(status)) return true;
  if (_permissionDialogVisible) return false;
  _permissionDialogVisible = true;
  try {
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _AndroidPermissionsDialog(initialStatus: status),
    );
    return androidAlertsReady(await service.androidStatus());
  } finally {
    _permissionDialogVisible = false;
  }
}

/// An activity can still be saved by explicit choice if permissions are not
/// granted. The normal scheduler and database logic are left unchanged.
Future<bool> confirmAndroidAlertPermissions(
  BuildContext context, {
  required bool needsAlarm,
}) async {
  final service = AlarmService.instance;
  if (!service.isAndroid) return true;
  final status = await service.androidStatus();
  if (!context.mounted) return false;
  if (androidAlertsReady(status, needsAlarm: needsAlarm)) return true;
  if(await permissionsPromptAcknowledged()) return true;
  if(!context.mounted)return false;

  final choice = await showDialog<String>(
    context: context,
    builder: (ctx) => AlertDialog(
      icon: const Icon(Icons.notifications_off_outlined, color: kAppAccentGold),
      title: const Text('Permessi degli avvisi mancanti'),
      content: const Text(
        'Android potrebbe non mostrare la notifica o non attivare la sveglia. '
        'Configura i permessi prima di salvare.',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(ctx).pop('save'),
          child: const Text('Salva comunque'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(ctx).pop('settings'),
          child: const Text('Configura'),
        ),
      ],
    ),
  );
  if (choice == 'save') { await acknowledgePermissionsPrompt(); return true; }
  if (choice != 'settings' || !context.mounted) return false;
  await showAndroidAlertPermissionsDialog(context, initialStatus: status);
  if (!context.mounted) return false;
  return androidAlertsReady(await service.androidStatus(), needsAlarm: needsAlarm);
}

class _AndroidPermissionsDialog extends StatefulWidget {
  final Map<String, bool> initialStatus;
  const _AndroidPermissionsDialog({required this.initialStatus});

  @override
  State<_AndroidPermissionsDialog> createState() => _AndroidPermissionsDialogState();
}

class _AndroidPermissionsDialogState extends State<_AndroidPermissionsDialog>
    with WidgetsBindingObserver {
  late Map<String, bool> _status = widget.initialStatus;
  bool _refreshing = false;
  bool _busy = false;
  bool _notificationRequested = false;

  bool get _ready => androidAlertsReady(_status);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _refresh();
    }
  }

  Future<void> _refresh() async {
    if (_refreshing) return;
    _refreshing = true;
    try {
      final status = await AlarmService.instance.androidStatus();
      if (!mounted) return;
      final changed = _status.toString() != status.toString();
      setState(() => _status = status);
      if (changed) {
        await AlarmService.instance.syncAllAlarmsFromDb();
      }
    } finally {
      _refreshing = false;
    }
  }

  Future<void> _activate(String kind) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      if (kind == 'notifications' && !_notificationRequested) {
        _notificationRequested = true;
        await AlarmService.instance.requestAndroidNotificationsPermission();
      } else {
        await AlarmService.instance.openAndroidSettings(kind);
      }
      await _refresh();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _row({
    required String kind,
    required IconData icon,
    required String title,
    required String description,
  }) {
    final granted = _status[kind] == true;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 9),
      child: Row(
        children: [
          Container(
            width: 42, height: 42,
            decoration: BoxDecoration(
              color: granted ? const Color(0xFFE7F5EB) : kAppAccentSoft,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(granted ? Icons.check_rounded : icon,
                color: granted ? const Color(0xFF21854B) : kAppPrimary),
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
                const SizedBox(height: 3),
                Text(description, style: const TextStyle(fontSize: 12, color: Colors.black54)),
              ],
            ),
          ),
          const SizedBox(width: 6),
          if (granted)
            const Text('Attivo', style: TextStyle(color: Color(0xFF21854B), fontWeight: FontWeight.w600, fontSize: 12))
          else
            TextButton(
              onPressed: _busy ? null : () => _activate(kind),
              style: TextButton.styleFrom(
                foregroundColor: kAppDanger,
                textStyle: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12),
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
              ),
              child: const Text('Disattivato'),
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    backgroundColor: Colors.white,
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
    title: Column(
      children: [
        Image.asset('assets/logo.png', width: 132, height: 96, fit: BoxFit.contain),
        const Text('Configura i tuoi avvisi', textAlign: TextAlign.center,
          style: TextStyle(fontWeight: FontWeight.w700, color: kAppPrimary, fontSize: 21)),
      ],
    ),
    content: SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            ['notifications', 'exact', 'fullscreen'].any((kind) => _status[kind] != true)
                ? 'Tocca Disattivato per autorizzare notifiche e sveglie.'
                : 'Controlla le impostazioni degli avvisi.',
            textAlign: TextAlign.center,
            style: const TextStyle(color: Colors.black54),
          ),
          const SizedBox(height: 12),
          _row(kind: 'notifications', icon: Icons.notifications_outlined,
            title: 'Notifiche Android', description: 'Avvisi nella barra e vibrazione.'),
          const Divider(height: 1),
          _row(kind: 'exact', icon: Icons.alarm_rounded,
            title: 'Sveglie e allarmi esatti', description: 'Programmazione di notifiche e sveglie.'),
          const Divider(height: 1),
          _row(kind: 'fullscreen', icon: Icons.smartphone_rounded,
            title: 'Avvisi a schermo intero', description: 'Sveglia anche a telefono bloccato.'),
          if (_status['ordinaryChannel'] == false || _status['ordinaryVibration'] == false)
            TextButton(
              onPressed: _busy ? null : () => _activate('channels'),
              child: const Text('Attiva avvisi e vibrazione: Notifiche di scadenza'),
            ),
          if (_status['alarmChannel'] == false)
            TextButton(
              onPressed: _busy ? null : () => _activate('alarmChannel'),
              child: const Text('Controlla il canale Sveglie attività'),
            ),
          TextButton(
            onPressed: _busy ? null : () => _activate('battery'),
            child: const Text('Batteria: verifica che Ainapp non sia limitata'),
          ),
          if (_status.isEmpty)
            TextButton(onPressed: _busy ? null : _refresh,
              child: const Text('Riprova la verifica dei permessi')),
          if (_busy) const LinearProgressIndicator(),
        ],
      ),
    ),
    actions: [
      FilledButton(
        onPressed: _busy ? null : () => Navigator.of(context).pop(),
        child: Text(_ready ? 'Continua' : 'Più tardi'),
      ),
    ],
  );
}
