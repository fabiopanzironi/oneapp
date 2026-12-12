import 'package:flutter/material.dart';
import '../main.dart';
import '../screens/sync_lan_screen.dart';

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

class OneAppTopHeader extends StatelessWidget implements PreferredSizeWidget {
  final String subtitle;
  final List<Widget>? actions;
  final VoidCallback? onOpenDatabase;

  const OneAppTopHeader({
    super.key,
    this.subtitle = 'Dashboard',
    this.actions,
    this.onOpenDatabase,
  });

  @override
  Size get preferredSize => const Size.fromHeight(kToolbarHeight);

  @override
  Widget build(BuildContext context) {
    final customActions = actions ?? const <Widget>[];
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
          const _OneAppBrandLogo(),
          const SizedBox(width: 6),
          const Text(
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
                subtitle,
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
            onPressed: onOpenDatabase ??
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
