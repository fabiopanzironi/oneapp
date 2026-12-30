import 'package:flutter/material.dart';
import 'package:intl/intl.dart' show DateFormat;

import '../../app/app_colors.dart';
import '../../models/measurement.dart';
import '../../models/measurement_goal.dart';

Color measurementTrendColor(MeasurementTrend trend) => switch (trend) {
  MeasurementTrend.improving => const Color(0xFF2E7D32),
  MeasurementTrend.worsening => const Color(0xFFED8A24),
  MeasurementTrend.neutral => Colors.blueGrey,
};

String measurementTrendLabel(MeasurementTrend trend) => switch (trend) {
  MeasurementTrend.improving => 'Più vicino all’obiettivo',
  MeasurementTrend.worsening => 'Più lontano dall’obiettivo',
  MeasurementTrend.neutral => 'Invariato o nessun confronto',
};

class MeasurementChart extends StatelessWidget {
  final List<Measurement> items;
  final MeasurementGoal? goal;

  /// Previous reading before visible period, when available.
  final Measurement? previous;
  const MeasurementChart({
    super.key,
    required this.items,
    this.goal,
    this.previous,
  });

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty)
      return const SizedBox(
        height: 110,
        child: Center(child: Text('Nessuna misurazione registrata')),
      );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 12),
        Semantics(
          label:
              'Grafico di ${items.length} misurazioni, ultimo valore ${items.first.displayValue}',
          child: SizedBox(
            height: 156,
            child: CustomPaint(
              painter: _MeasurementPainter(items, goal, previous),
            ),
          ),
        ),
        if (items.first.kind.dual)
          const Wrap(
            spacing: 16,
            children: [
              Text('— Sistolica', style: TextStyle(color: kAppPrimary)),
              Text('— Diastolica', style: TextStyle(color: Color(0xFF00796B))),
            ],
          ),
        Wrap(
          spacing: 12,
          runSpacing: 4,
          children: [
            for (final pair in const [
              (MeasurementTrend.improving, 'Migliora'),
              (MeasurementTrend.worsening, 'Peggiora'),
              (MeasurementTrend.neutral, 'Neutro'),
            ])
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.circle,
                    size: 10,
                    color: measurementTrendColor(pair.$1),
                  ),
                  const SizedBox(width: 4),
                  Text(pair.$2, style: const TextStyle(fontSize: 11)),
                ],
              ),
          ],
        ),
      ],
    );
  }
}

class _MeasurementPainter extends CustomPainter {
  final List<Measurement> items;
  final MeasurementGoal? goal;
  final Measurement? previous;
  _MeasurementPainter(this.items, this.goal, this.previous);

  @override
  void paint(Canvas canvas, Size size) {
    const left = 52.0, top = 12.0, bottomMargin = 25.0;
    final right = size.width - 10, bottom = size.height - bottomMargin;
    if (right <= left || bottom <= top) return;
    final ordered = [...items]
      ..sort((a, b) {
        final time = a.recordedAt.compareTo(b.recordedAt);
        return time != 0 ? time : (a.id ?? 0).compareTo(b.id ?? 0);
      });
    final numbers = [
      for (final m in ordered) ...[
        m.value,
        if (m.secondValue != null) m.secondValue!,
      ],
      if (goal != null) goal!.value,
      if (goal?.secondValue != null) goal!.secondValue!,
    ];
    final minValue = numbers.reduce((a, b) => a < b ? a : b);
    final maxValue = numbers.reduce((a, b) => a > b ? a : b);
    final range = maxValue - minValue;
    if (!range.isFinite) return;
    final singleMargin = maxValue.abs() * 0.02;
    final margin = range == 0
        ? (singleMargin < 0.1 ? 0.1 : singleMargin)
        : range * 0.12;
    final low = minValue - margin, high = maxValue + margin;
    final first = ordered.first.recordedAt.millisecondsSinceEpoch;
    final last = ordered.last.recordedAt.millisecondsSinceEpoch;
    double x(Measurement value) => first == last
        ? (left + right) / 2
        : left +
              (value.recordedAt.millisecondsSinceEpoch - first) /
                  (last - first) *
                  (right - left);
    double y(double value) =>
        bottom - (value - low) / (high - low) * (bottom - top);

    void label(
      String text,
      double x,
      double y, {
      bool rightAligned = false,
      Color color = Colors.blueGrey,
    }) {
      final p = TextPainter(
        text: TextSpan(
          text: text,
          style: TextStyle(color: color, fontSize: 10),
        ),
        textDirection: TextDirection.ltr,
        maxLines: 1,
      )..layout(maxWidth: size.width);
      p.paint(canvas, Offset(rightAligned ? x - p.width : x, y));
    }

    final grid = Paint()
      ..color = const Color(0xFFDCE5ED)
      ..strokeWidth = 1;
    for (var i = 0; i <= 2; i++) {
      final gy = top + (bottom - top) * i / 2;
      canvas.drawLine(Offset(left, gy), Offset(right, gy), grid);
      label(
        Measurement.formatNumber(
          double.parse((high - (high - low) * i / 2).toStringAsFixed(2)),
        ),
        left - 5,
        gy - 6,
        rightAligned: true,
      );
    }
    void goalLine(double value, Color color) {
      final gy = y(value);
      final paint = Paint()
        ..color = color
        ..strokeWidth = 1.2;
      for (double dx = left; dx < right; dx += 8) {
        canvas.drawLine(
          Offset(dx, gy),
          Offset((dx + 4).clamp(left, right).toDouble(), gy),
          paint,
        );
      }
      label(
        'Obiettivo ${Measurement.formatNumber(value)}',
        right,
        (gy + 3).clamp(top, bottom - 12).toDouble(),
        rightAligned: true,
        color: color,
      );
    }

    if (goal != null) goalLine(goal!.value, Colors.blueGrey);
    if (goal?.secondValue != null)
      goalLine(goal!.secondValue!, const Color(0xFF00796B));

    void drawSeries(Color color, double? Function(Measurement) value) {
      final path = Path();
      var started = false;
      for (final m in ordered) {
        final v = value(m);
        if (v == null) continue;
        final p = Offset(x(m), y(v));
        if (!started) {
          path.moveTo(p.dx, p.dy);
          started = true;
        } else {
          path.lineTo(p.dx, p.dy);
        }
      }
      if (!started) return;
      canvas.drawPath(
        path,
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.2,
      );
      for (var i = 0; i < ordered.length; i++) {
        final m = ordered[i];
        final v = value(m);
        if (v == null) continue;
        final trend = MeasurementGoal.trend(
          m,
          i == 0 ? previous : ordered[i - 1],
          goal,
        );
        final p = Offset(x(m), y(v));
        canvas.drawCircle(p, 5, Paint()..color = Colors.white);
        canvas.drawCircle(p, 4, Paint()..color = measurementTrendColor(trend));
      }
    }

    drawSeries(kAppPrimary, (m) => m.value);
    if (ordered.first.kind.dual)
      drawSeries(const Color(0xFF00796B), (m) => m.secondValue);
    final date = DateFormat('dd/MM');
    label(date.format(ordered.first.recordedAt), left, bottom + 7);
    if (first != last)
      label(
        date.format(ordered.last.recordedAt),
        right,
        bottom + 7,
        rightAligned: true,
      );
  }

  @override
  bool shouldRepaint(covariant _MeasurementPainter oldDelegate) =>
      oldDelegate.items != items ||
      oldDelegate.goal != goal ||
      oldDelegate.previous != previous;
}
