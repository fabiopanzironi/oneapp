import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:in_app_update/in_app_update.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:url_launcher/url_launcher.dart';

/// Controlla la disponibilità effettiva per il dispositivo/account in Google
/// Play. Non si basa su un manifest remoto o su una versione hard-coded.
class UpdatePromptService {
  UpdatePromptService._();
  static final UpdatePromptService instance = UpdatePromptService._();

  bool _checking = false;
  DateTime? _lastCheck;
  final Set<int?> _shownVersions = <int?>{};

  bool get _inForeground =>
      WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed;

  Future<void> checkAndShowIfAvailable(BuildContext context) async {
    if (kDebugMode || kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
    if (_checking || !context.mounted || !_inForeground) return;
    final now = DateTime.now();
    // Evita richieste duplicate all'avvio o al rientro dal Play Store.
    if (_lastCheck != null &&
        now.difference(_lastCheck!) < const Duration(seconds: 30)) {
      return;
    }

    _checking = true;
    _lastCheck = now;
    try {
      final info = await InAppUpdate.checkForUpdate()
          .timeout(const Duration(seconds: 10));
      if (info.updateAvailability != UpdateAvailability.updateAvailable) return;
      final versionCode = info.availableVersionCode;
      if (_shownVersions.contains(versionCode)) return;

      final package = await PackageInfo.fromPlatform();
      if (!context.mounted || !_inForeground) return;

      // Dai precedenza a eventuali finestre già aperte (sveglie,
      // registrazione, modifica). Attendi brevemente il ritorno alla Home.
      final deadline = DateTime.now().add(const Duration(seconds: 30));
      while (context.mounted &&
          _inForeground &&
          ModalRoute.of(context)?.isCurrent != true &&
          DateTime.now().isBefore(deadline)) {
        await Future<void>.delayed(const Duration(milliseconds: 500));
      }
      if (!context.mounted || !_inForeground) return;
      if (ModalRoute.of(context)?.isCurrent != true) return;
      final install = await _showUpdateDialog(context);
      _shownVersions.add(versionCode);
      if (install != true || !context.mounted) return;

      final opened = await _openGooglePlay(package.packageName);
      if (!opened && context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Impossibile aprire Google Play. '
              'Cerca Ainapp nello Store e riprova.',
            ),
          ),
        );
      }
    } catch (_) {
      // App offline, installata da APK o Play Store non disponibile:
      // Ainapp continua a funzionare normalmente, senza falsi avvisi.
    } finally {
      _checking = false;
    }
  }

  Future<bool?> _showUpdateDialog(BuildContext context) {
    return showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
        ),
        icon: Icon(
          Icons.system_update_alt_rounded,
          color: Theme.of(dialogContext).colorScheme.primary,
          size: 38,
        ),
        title: const Text(
          'Aggiornamento disponibile',
          textAlign: TextAlign.center,
        ),
        content: const Text(
          'È disponibile una nuova versione di Ainapp su Google Play. '
          'Aggiorna l’app per ricevere le ultime novità e i miglioramenti.',
          textAlign: TextAlign.center,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Più tardi'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Aggiorna ora'),
          ),
        ],
      ),
    );
  }

  Future<bool> _openGooglePlay(String packageName) async {
    final market = Uri(
      scheme: 'market',
      host: 'details',
      queryParameters: {'id': packageName},
    );
    // URI standard Android: market://details?id=<package>.
    try {
      if (await launchUrl(market, mode: LaunchMode.externalApplication)) {
        return true;
      }
    } catch (_) {
      // Se il client Play Store non è disponibile, usa l'indirizzo HTTPS.
    }
    try {
      return await launchUrl(
        Uri.https('play.google.com', '/store/apps/details', {'id': packageName}),
        mode: LaunchMode.externalApplication,
      );
    } catch (_) {
      return false;
    }
  }
}
