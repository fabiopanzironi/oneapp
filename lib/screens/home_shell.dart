import 'package:flutter/material.dart';
import '../main.dart';
import 'calendario_screen.dart';
import 'cards_screen.dart';
import 'dashboard_screen.dart';
import 'sync_lan_screen.dart';

class _SqlCylinderIcon extends StatelessWidget {
  final Color color;
  final double size;

  const _SqlCylinderIcon({
    required this.color,
    this.size = 24,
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
    final strokeW = (w * 0.085).clamp(1.6, 2.5);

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

    // Cilindro superiore e inferiore (forma classica database / SQL)
    canvas.drawOval(
      Rect.fromCenter(center: Offset(cx, topY), width: rx * 2, height: ry * 2),
      paint,
    );

    canvas.drawLine(Offset(left, topY), Offset(left, botY), paint);
    canvas.drawLine(Offset(right, topY), Offset(right, botY), paint);

    // Fascia centrale curva
    final midArc = Path()
      ..moveTo(left, midY)
      ..quadraticBezierTo(cx, midY + ry * 1.35, right, midY);
    canvas.drawPath(midArc, paint);

    // Base inferiore curva
    final botArc = Path()
      ..moveTo(left, botY)
      ..quadraticBezierTo(cx, botY + ry * 1.35, right, botY);
    canvas.drawPath(botArc, paint);
  }

  @override
  bool shouldRepaint(covariant _SqlCylinderPainter oldDelegate) =>
      oldDelegate.color != color;
}

class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _index = 0;

  void _openDatabase() {
    setState(() => _index = 3);
  }

  @override
  Widget build(BuildContext context) {
    final pages = [
      DashboardScreen(onOpenSync: _openDatabase),
      CalendarioScreen(onOpenDatabase: _openDatabase),
      const CardsScreen(),
      const SyncLanScreen(),
    ];

    return Scaffold(
      body: pages[_index],
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        indicatorColor: kAppAccentSoft,
        backgroundColor: Colors.white,
        onDestinationSelected: (idx) => setState(() => _index = idx),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.dashboard_outlined),
            selectedIcon: Icon(Icons.dashboard),
            label: 'Dashboard',
          ),
          NavigationDestination(
            icon: Icon(Icons.calendar_month_outlined),
            selectedIcon: Icon(Icons.calendar_month),
            label: 'Calendario',
          ),
          NavigationDestination(
            icon: Icon(Icons.credit_card_outlined),
            selectedIcon: Icon(Icons.credit_card),
            label: 'Card',
          ),
          NavigationDestination(
            icon: _SqlCylinderIcon(color: Colors.black87, size: 24),
            selectedIcon: _SqlCylinderIcon(color: kAppPrimary, size: 25),
            label: 'Database',
          ),
        ],
      ),
    );
  }
}
