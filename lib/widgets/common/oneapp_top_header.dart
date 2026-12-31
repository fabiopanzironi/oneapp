import 'package:flutter/material.dart';

import '../../app/app_colors.dart';
import '../../services/settings/unofficial_features_service.dart';
import '../../screens/messages/message_admin_screen.dart';
import '../../screens/settings/main_menu.dart';

class OneAppTopHeader extends StatelessWidget implements PreferredSizeWidget {
  final String? subtitle;
  final List<Widget>? actions;
  final VoidCallback? onOpenDatabase;
  final bool enableCardToggle;
  final bool enableAdminAccess;
  final VoidCallback? onAdminAccess;
  final bool showSettings;
  final String titleText;

  const OneAppTopHeader({
    super.key,
    this.subtitle,
    this.actions,
    this.onOpenDatabase,
    this.enableCardToggle = false,
    this.enableAdminAccess = false,
    this.onAdminAccess,
    this.showSettings = true,
    this.titleText = 'Ainapp',
  });

  @override
  Size get preferredSize => const Size.fromHeight(kToolbarHeight + 8);

  @override
  Widget build(BuildContext context) {
    final canPop = Navigator.of(context).canPop();
    final scheme = Theme.of(context).colorScheme;
    final dark = scheme.brightness == Brightness.dark;
    final brandColor = dark ? scheme.primary : kAppPrimary;

    final title = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        // Il logo sorgente ha il disegno concentrato in 554 px su 1024.
        // Il ritaglio visivo toglie SOLO il margine trasparente, senza
        // alterare il triangolo, la stella o l'icona dell'app.
        const SizedBox(
          width: 26,
          height: 26,
          child: ClipRect(
            child: OverflowBox(
              minWidth: 48.0,
              maxWidth: 48.0,
              minHeight: 48.0,
              maxHeight: 48.0,
              child: _HeaderLogo(),
            ),
          ),
        ),
        const SizedBox(width: 8),
        Flexible(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                titleText,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: brandColor,
                  fontSize: titleText.length > 18 ? 18 : 23,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.4,
                  height: 1.05,
                ),
              ),
            ],
          ),
        ),
      ],
    );

    return AppBar(
      backgroundColor: scheme.surface,
      foregroundColor: brandColor,
      surfaceTintColor: scheme.surface,
      elevation: 0,
      scrolledUnderElevation: 0,
      toolbarHeight: kToolbarHeight + 8,
      titleSpacing: canPop ? 4 : 16,
      leading: canPop
          ? IconButton(
              icon: Icon(Icons.arrow_back, color: brandColor),
              onPressed: () {
                if (onOpenDatabase != null) {
                  onOpenDatabase!();
                } else {
                  Navigator.of(context).maybePop();
                }
              },
            )
          : null,
      title: enableAdminAccess
          ? _AdminTapGate(onAccess: onAdminAccess, child: title)
          : enableCardToggle
              ? _DashboardCardToggle(child: title)
              : title,
      actions: [
        ...?actions,
        if (showSettings)
          IconButton(
            tooltip: 'Menu Ainapp',
            icon: const Icon(Icons.menu),
            onPressed: () => showAinappMenu(context),
          ),
      ],
    );
  }
}

class _HeaderLogo extends StatelessWidget {
  const _HeaderLogo();

  @override
  Widget build(BuildContext context) {
    return Image.asset(
      'assets/ainapp_header_logo.png',
      width: 48,
      height: 48,
      fit: BoxFit.contain,
      errorBuilder: (_, __, ___) => const Center(
        child: Icon(Icons.change_history, color: kAppPrimary, size: 23),
      ),
    );
  }
}

/// Solo la Dashboard attiva questo gesto. Le altre intestazioni non contano
/// tocchi. Lo stato Card resta gestito dal servizio e da HomeShell.
class _DashboardCardToggle extends StatefulWidget {
  final Widget child;

  const _DashboardCardToggle({required this.child});

  @override
  State<_DashboardCardToggle> createState() => _DashboardCardToggleState();
}

class _DashboardCardToggleState extends State<_DashboardCardToggle> {
  int _tapCount = 0;
  DateTime? _lastTap;
  bool _toggling = false;

  Future<void> _onTap() async {
    if (_toggling) return;
    final now = DateTime.now();
    if (_lastTap != null &&
        now.difference(_lastTap!) > const Duration(seconds: 10)) {
      _tapCount = 0;
    }
    _lastTap = now;
    _tapCount++;
    if (_tapCount < UnofficialFeaturesService.requiredTapCount) return;

    _tapCount = 0;
    _lastTap = null;
    _toggling = true;
    try {
      final service = UnofficialFeaturesService.instance;
      await service.load();
      if (!mounted) return;
      final enabled = !service.isEnabled;
      await service.setEnabled(enabled);
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..clearSnackBars()
        ..showSnackBar(
          SnackBar(
            content: Text(
              enabled ? 'Sezione Card attivata.' : 'Sezione Card nascosta.',
            ),
            duration: const Duration(seconds: 2),
          ),
        );
    } finally {
      _toggling = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      key: const ValueKey('ainapp-dashboard-brand'),
      behavior: HitTestBehavior.opaque,
      excludeFromSemantics: true,
      onTap: _onTap,
      child: widget.child,
    );
  }
}

/// On the real Dashboard ten logo/brand taps only reveal the password dialog;
/// the remote role check, not the gesture, authorizes administration.
class _AdminTapGate extends StatefulWidget {
  final Widget child;
  final VoidCallback? onAccess;
  const _AdminTapGate({required this.child, this.onAccess});
  @override
  State<_AdminTapGate> createState() => _AdminTapGateState();
}

class _AdminTapGateState extends State<_AdminTapGate> {
  int _taps = 0;
  DateTime? _last;
  bool _opening = false;
  Future<void> _tap() async {
    if (_opening) return;
    final now = DateTime.now();
    if (_last != null && now.difference(_last!) > const Duration(seconds: 10))
      _taps = 0;
    _last = now;
    if (++_taps < 10) return;
    _taps = 0;
    _last = null;
    _opening = true;
    try {
      if (widget.onAccess != null) {
        widget.onAccess!();
      } else {
        await showMessageAdminAccess(context);
      }
    } finally {
      _opening = false;
    }
  }

  @override
  Widget build(BuildContext context) => GestureDetector(
        key: const ValueKey('ainapp-admin-brand'),
        behavior: HitTestBehavior.opaque,
        excludeFromSemantics: true,
        onTap: _tap,
        child: widget.child,
      );
}
