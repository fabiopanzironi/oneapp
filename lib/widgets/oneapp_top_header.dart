import 'package:flutter/material.dart';
import '../main.dart';
import '../screens/sync_lan_screen.dart';
import '../services/unofficial_features_service.dart';

class _SqlCylinderIcon extends StatelessWidget {
  final Color color;
  final double size;

  const _SqlCylinderIcon({
    required this.color,
    this.size = 22,
  });

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: Size(size, size),
      painter: _SqlCylinderPainter(color: color),
    );
  }
}

class _SqlCylinderPainter extends CustomPainter {
  final Color color;

  const _SqlCylinderPainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final strokeW = (w * 0.085).clamp(1.6, 2.4).toDouble();

    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeW
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final left = w * 0.20;
    final right = w * 0.80;
    final cx = w * 0.50;
    final rx = (right - left) / 2;
    final ry = h * 0.10;

    final topY = h * 0.24;
    final midY = h * 0.50;
    final botY = h * 0.76;

    canvas.drawOval(
      Rect.fromCenter(center: Offset(cx, topY), width: rx * 2, height: ry * 2),
      paint,
    );

    canvas.drawLine(Offset(left, topY), Offset(left, botY), paint);
    canvas.drawLine(Offset(right, topY), Offset(right, botY), paint);

    final midArc = Path()
      ..moveTo(left, midY)
      ..quadraticBezierTo(cx, midY + ry * 1.35, right, midY);
    canvas.drawPath(midArc, paint);

    final botArc = Path()
      ..moveTo(left, botY)
      ..quadraticBezierTo(cx, botY + ry * 1.35, right, botY);
    canvas.drawPath(botArc, paint);
  }

  @override
  bool shouldRepaint(covariant _SqlCylinderPainter oldDelegate) =>
      oldDelegate.color != color;
}

class _OneAppBrandLogo extends StatelessWidget {
  const _OneAppBrandLogo();

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(6),
      child: Image.asset(
        'assets/logo.png',
        width: 28,
        height: 28,
        fit: BoxFit.contain,
        errorBuilder: (_, __, ___) => Image.asset(
          'assets/logo',
          width: 28,
          height: 28,
          fit: BoxFit.contain,
          errorBuilder: (_, __, ___) => const Icon(
            Icons.apps,
            color: kAppPrimary,
            size: 24,
          ),
        ),
      ),
    );
  }
}

class OneAppTopHeader extends StatefulWidget implements PreferredSizeWidget {
  final String subtitle;
  final List<Widget>? actions;
  final VoidCallback? onOpenDatabase;
  final VoidCallback? onSecretTrigger;

  const OneAppTopHeader({
    super.key,
    this.subtitle = 'Dashboard',
    this.actions,
    this.onOpenDatabase,
    this.onSecretTrigger,
  });

  @override
  Size get preferredSize => const Size.fromHeight(kToolbarHeight);

  @override
  State<OneAppTopHeader> createState() => _OneAppTopHeaderState();
}

class _OneAppBrandTrigger {
  static bool _dialogOpen = false;

  static Future<void> handleDefaultSecretTrigger(BuildContext context) async {
    if (_dialogOpen) return;
    _dialogOpen = true;
    try {
      await UnofficialFeaturesService.instance.load();
      if (!context.mounted) return;
      final currentlyEnabled = UnofficialFeaturesService.instance.isEnabled;

      if (!currentlyEnabled) {
        final confirmEnable = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('Funzionalità OneApp non ufficiali'),
            content: const Text(
              'È stato richiesto di attivare tutte le funzionalità di OneApp non ufficiali (inclusa la sezione Card). Vuoi attivarle da ora in poi?',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(false),
                child: const Text('Annulla'),
              ),
              ElevatedButton(
                onPressed: () => Navigator.of(ctx).pop(true),
                child: const Text('Attiva'),
              ),
            ],
          ),
        );
        if (confirmEnable == true) {
          await UnofficialFeaturesService.instance.setEnabled(true);
          if (!context.mounted) return;
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Funzionalità OneApp non ufficiali attivate.'),
            ),
          );
        }
      } else {
        final confirmHide = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('Nascondi funzionalità non ufficiali'),
            content: const Text(
              'Vuoi nascondere le funzionalità non ufficiali di OneApp (inclusa la sezione Card)?',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(false),
                child: const Text('Mantieni attive'),
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.red,
                  foregroundColor: Colors.white,
                ),
                onPressed: () => Navigator.of(ctx).pop(true),
                child: const Text('Nascondi'),
              ),
            ],
          ),
        );
        if (confirmHide == true) {
          await UnofficialFeaturesService.instance.setEnabled(false);
          if (!context.mounted) return;
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Funzionalità OneApp non ufficiali nascoste.'),
            ),
          );
        }
      }
    } finally {
      _dialogOpen = false;
    }
  }
}

class _OneAppTopHeaderState extends State<OneAppTopHeader> {
  int _tapCount = 0;
  DateTime? _lastTapAt;

  void _onBrandTap() {
    final now = DateTime.now();
    if (_lastTapAt != null && now.difference(_lastTapAt!).inSeconds > 10) {
      _tapCount = 0;
    }
    _lastTapAt = now;
    _tapCount += 1;

    final remaining = UnofficialFeaturesService.requiredTapCount - _tapCount;
    if (remaining > 0 && remaining <= 3 && mounted) {
      ScaffoldMessenger.of(context)
        ..clearSnackBars()
        ..showSnackBar(
          SnackBar(
            duration: const Duration(milliseconds: 900),
            content: Text(
              'Ancora $remaining ${remaining == 1 ? 'tocco' : 'tocchi'}...',
            ),
          ),
        );
    }

    if (_tapCount >= UnofficialFeaturesService.requiredTapCount) {
      _tapCount = 0;
      _lastTapAt = null;
      if (widget.onSecretTrigger != null) {
        widget.onSecretTrigger!();
      } else {
        _OneAppBrandTrigger.handleDefaultSecretTrigger(context);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final customActions = widget.actions ?? const <Widget>[];
    final hasCustomAction = customActions.isNotEmpty;

    return AppBar(
      backgroundColor: Colors.white,
      foregroundColor: kAppPrimary,
      surfaceTintColor: Colors.white,
      elevation: 0,
      titleSpacing: 8,
      title: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: _onBrandTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: const [
                  _OneAppBrandLogo(),
                  SizedBox(width: 6),
                  Text(
                    'OneApp',
                    maxLines: 1,
                    softWrap: false,
                    overflow: TextOverflow.clip,
                    style: TextStyle(
                      color: kAppPrimary,
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 6),
          Flexible(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: Colors.grey.shade300),
              ),
              child: Text(
                widget.subtitle,
                maxLines: 1,
                softWrap: false,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: Colors.black87,
                  fontSize: 11,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ),
        ],
      ),
      actions: [
        if (!hasCustomAction)
          IconButton(
            icon: const _SqlCylinderIcon(color: kAppPrimary, size: 22),
            tooltip: 'Database',
            onPressed: widget.onOpenDatabase ??
                () async {
                  await Navigator.of(context).push<bool>(
                    MaterialPageRoute(
                      builder: (_) => const SyncLanScreen(),
                    ),
                  );
                },
          ),
        ...customActions,
      ],
    );
  }
}
