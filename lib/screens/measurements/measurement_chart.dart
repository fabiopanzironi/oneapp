import 'package:flutter/material.dart';
import 'package:intl/intl.dart' show DateFormat;
import '../../app/app_colors.dart';
import '../../models/measurement.dart';

class MeasurementChart extends StatelessWidget {
  final List<Measurement> items;
  const MeasurementChart({super.key, required this.items});

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) return const SizedBox(height: 110, child: Center(child: Text('Nessuna misurazione registrata')));
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      const SizedBox(height: 12),
      Semantics(
        label: 'Grafico di ${items.length} misurazioni, ultimo valore ${items.first.displayValue}',
        child: SizedBox(height: 140, child: CustomPaint(painter: _MeasurementPainter(items))),
      ),
      if (items.first.kind.dual)
        const Wrap(spacing: 16, children: [
          Text('● Sistolica', style: TextStyle(color: kAppPrimary)),
          Text('● Diastolica', style: TextStyle(color: Color(0xFF00796B))),
        ]),
    ]);
  }
}

class _MeasurementPainter extends CustomPainter {
  final List<Measurement> items;
  _MeasurementPainter(this.items);

  @override
  void paint(Canvas canvas, Size size) {
    const left = 52.0, top = 10.0, bottomMargin = 25.0;
    final right = size.width - 10, bottom = size.height - bottomMargin;
    if (right <= left || bottom <= top) return;
    final ordered = [...items]..sort((a,b) => a.recordedAt.compareTo(b.recordedAt));
    final numbers = [for (final m in ordered) ...[m.value, if (m.secondValue != null) m.secondValue!]];
    final minValue = numbers.reduce((a,b) => a < b ? a : b);
    final maxValue = numbers.reduce((a,b) => a > b ? a : b);
    final range = maxValue - minValue;
    if (!range.isFinite) return;
    final singleMargin = maxValue.abs() * 0.02;
    final margin = range == 0 ? (singleMargin < 0.1 ? 0.1 : singleMargin) : range * 0.1;
    final low = minValue - margin, high = maxValue + margin;
    final first = ordered.first.recordedAt.millisecondsSinceEpoch;
    final last = ordered.last.recordedAt.millisecondsSinceEpoch;
    double x(Measurement value) => first == last ? (left + right) / 2 :
      left + (value.recordedAt.millisecondsSinceEpoch - first)/(last-first)*(right-left);
    double y(double value) => bottom - (value-low)/(high-low)*(bottom-top);

    void label(String text, double x, double y, {bool rightAligned = false}) {
      final p = TextPainter(text: TextSpan(text: text, style: const TextStyle(color: Colors.blueGrey, fontSize: 10)),
        textDirection: TextDirection.ltr, maxLines: 1)..layout(maxWidth: size.width);
      p.paint(canvas, Offset(rightAligned ? x-p.width : x, y));
    }

    final grid = Paint()..color = const Color(0xFFDCE5ED)..strokeWidth = 1;
    for (var i = 0; i <= 2; i++) {
      final gy = top + (bottom-top)*i/2;
      canvas.drawLine(Offset(left,gy), Offset(right,gy), grid);
      label(Measurement.formatNumber(double.parse((high-(high-low)*i/2).toStringAsFixed(2))), left-5, gy-6, rightAligned: true);
    }
    void drawSeries(Color color, double? Function(Measurement) value) {
      final points = [for (final m in ordered) if (value(m) != null) Offset(x(m), y(value(m)!))];
      if (points.isEmpty) return;
      final path = Path()..moveTo(points.first.dx,points.first.dy);
      for (final p in points.skip(1)) { path.lineTo(p.dx,p.dy); }
      canvas.drawPath(path, Paint()..color=color..style=PaintingStyle.stroke..strokeWidth=2.2);
      for (final p in points) { canvas.drawCircle(p, 3, Paint()..color=color); }
    }
    drawSeries(kAppPrimary, (m) => m.value);
    if (ordered.first.kind.dual) drawSeries(const Color(0xFF00796B), (m) => m.secondValue);
    final date = DateFormat('dd/MM');
    label(date.format(ordered.first.recordedAt), left, bottom+7);
    if (first != last) label(date.format(ordered.last.recordedAt), right, bottom+7, rightAligned: true);
  }

  @override
  bool shouldRepaint(covariant _MeasurementPainter oldDelegate) => oldDelegate.items != items;
}
