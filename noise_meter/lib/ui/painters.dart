import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme.dart';

/// 조각 한 칸의 색. 꺼진 칸은 회색, 켜진 칸은 앰버이고 85 dB 넘는 칸만 빨강.
Color segColor(double mid, bool on) => !on ? C.segOff : (mid >= 85 ? C.rec : C.amber);

/// 반원 막대 조각 레벨 미터(20~100 dB, 20칸). 지금 값까지 앰버로 켜지고, 85 dB 넘는 칸은 빨강(앱 아이콘과 같은 위험 구간).
class SegmentGaugePainter extends CustomPainter {
  SegmentGaugePainter(this.db);
  final double db;
  static const lo = 20.0, hi = 100.0, n = 20;

  @override
  void paint(Canvas canvas, Size size) {
    final c = Offset(size.width / 2, size.height * 0.80);
    final r = math.min(size.width * 0.40, size.height * 0.72);
    final lit = ((db - lo) / (hi - lo) * n).clamp(0, n).ceil();
    final paint = Paint()
      ..strokeCap = StrokeCap.round
      ..strokeWidth = r * 0.075;
    for (var k = 0; k < n; k++) {
      final t = (k + 0.5) / n;
      final a = math.pi + t * math.pi; // 왼쪽(180°) → 오른쪽(360°)
      final dir = Offset(math.cos(a), math.sin(a));
      paint.color = segColor(lo + (k + 0.5) * (hi - lo) / n, k < lit);
      canvas.drawLine(c + dir * (r * 0.83), c + dir * (r * 0.98), paint);
    }
    final tp = TextPainter(textDirection: TextDirection.ltr);
    for (var v = 20; v <= 100; v += 10) {
      final t = (v - lo) / (hi - lo);
      final a = math.pi + t * math.pi;
      final p = c + Offset(math.cos(a), math.sin(a)) * (r * 1.12);
      tp.text = TextSpan(
        text: '$v',
        style: const TextStyle(fontFamily: kFont, color: C.sub, fontSize: 11, fontWeight: FontWeight.w700, fontFeatures: tabular),
      );
      tp.layout();
      tp.paint(canvas, p - Offset(tp.width / 2, tp.height / 2));
    }
  }

  @override
  bool shouldRepaint(SegmentGaugePainter old) => old.db != db;
}

/// 가로 막대 조각 미터(기록 중 화면).
class BarMeterPainter extends CustomPainter {
  BarMeterPainter(this.db);
  final double db;

  @override
  void paint(Canvas canvas, Size size) {
    const n = 30;
    final gap = 3.0;
    final w = (size.width - gap * (n - 1)) / n;
    final lit = ((db - 20) / 80 * n).clamp(0, n).ceil();
    final p = Paint();
    for (var k = 0; k < n; k++) {
      p.color = segColor(20 + (k + 0.5) * 80 / n, k < lit);
      canvas.drawRRect(
        RRect.fromRectAndRadius(Rect.fromLTWH(k * (w + gap), 0, w, size.height), const Radius.circular(1.5)),
        p,
      );
    }
  }

  @override
  bool shouldRepaint(BarMeterPainter old) => old.db != db;
}

/// 영역 그래프. 가장 큰 값에 이름표, 선택적으로 기준선(청록 점선)과 큰 소리 점.
class AreaChartPainter extends CustomPainter {
  AreaChartPainter({
    required this.values,
    this.minY = 30,
    this.maxY = 75,
    this.ticks = const [40, 50, 60],
    this.threshold,
    this.markLoud = false,
    this.showNowDot = true,
    this.compact = false,
  });

  final List<double> values;
  final double minY, maxY;
  final List<int> ticks;
  final int? threshold;
  final bool markLoud, showNowDot, compact;

  @override
  void paint(Canvas canvas, Size size) {
    final right = compact ? 0.0 : 30.0;
    final top = compact ? 2.0 : 22.0;
    final plot = Rect.fromLTRB(0, top, size.width - right, size.height - 2);
    double y(double v) => plot.bottom - ((v - minY) / (maxY - minY)).clamp(0, 1) * plot.height;
    final tp = TextPainter(textDirection: TextDirection.ltr);

    if (!compact) {
      final grid = Paint()
        ..color = const Color(0x7565716C)
        ..strokeWidth = 1;
      double? lastY;
      for (final t in ticks) {
        _dash(canvas, Offset(plot.left, y(t.toDouble())), Offset(plot.right, y(t.toDouble())), grid);
        // 그래프가 낮아 눈금끼리 붙으면 숫자는 건너뛴다(선만 남김)
        if (lastY != null && (lastY - y(t.toDouble())).abs() < 14) continue;
        lastY = y(t.toDouble());
        tp.text = TextSpan(text: '$t', style: const TextStyle(fontFamily: kFont, color: C.muted, fontSize: 11, fontFeatures: tabular));
        tp.layout();
        tp.paint(canvas, Offset(size.width - tp.width, y(t.toDouble()) - tp.height / 2));
      }
    }
    if (threshold != null) {
      final ty = y(threshold!.toDouble());
      _dash(canvas, Offset(plot.left, ty), Offset(plot.right, ty), Paint()
        ..color = C.teal
        ..strokeWidth = 1.2);
    }
    if (values.length < 2) return;

    final dx = plot.width / (values.length - 1);
    final path = Path()..moveTo(plot.left, y(values[0]));
    for (var k = 1; k < values.length; k++) {
      final x0 = plot.left + (k - 1) * dx, x1 = plot.left + k * dx;
      final mx = (x0 + x1) / 2;
      path.cubicTo(mx, y(values[k - 1]), mx, y(values[k]), x1, y(values[k]));
    }
    final area = Path.from(path)
      ..lineTo(plot.right, plot.bottom)
      ..lineTo(plot.left, plot.bottom)
      ..close();
    canvas.drawPath(
      area,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [C.amber.withValues(alpha: 0.32), C.amber.withValues(alpha: 0.02)],
        ).createShader(plot),
    );
    canvas.drawPath(
      path,
      Paint()
        ..color = C.amber
        ..style = PaintingStyle.stroke
        ..strokeWidth = compact ? 1.6 : 2.4
        ..strokeCap = StrokeCap.round,
    );
    if (compact) return;

    if (threshold != null) {
      // 기준 이름표는 선 위에 바탕을 깔아 그려서 큰 소리 선에 가리지 않게 한다.
      final ty = y(threshold!.toDouble());
      tp.text = TextSpan(text: '기준 $threshold', style: const TextStyle(fontFamily: kFont, color: C.teal, fontSize: 10, fontWeight: FontWeight.w700));
      tp.layout();
      final box = RRect.fromRectAndRadius(Rect.fromLTWH(plot.left, ty - tp.height - 3, tp.width + 8, tp.height + 2), const Radius.circular(3));
      canvas.drawRRect(box, Paint()..color = C.card.withValues(alpha: 0.9));
      tp.paint(canvas, Offset(box.left + 4, box.top + 1));
    }

    if (markLoud && threshold != null) {
      final dot = Paint()..color = C.amber;
      for (var k = 1; k < values.length - 1; k++) {
        final v = values[k];
        if (v >= threshold! && v >= values[k - 1] && v >= values[k + 1]) {
          canvas.drawCircle(Offset(plot.left + k * dx, y(v)), 2.6, dot);
        }
      }
    }
    var mi = 0;
    for (var k = 1; k < values.length; k++) {
      if (values[k] > values[mi]) mi = k;
    }
    final px = plot.left + mi * dx, py = y(values[mi]);
    canvas.drawCircle(Offset(px, py), 3.2, Paint()..color = C.amber);
    tp.text = TextSpan(
      text: values[mi].round().toString(),
      style: const TextStyle(fontFamily: kFont, color: C.onAmber, fontSize: 11, fontWeight: FontWeight.w700, fontFeatures: tabular),
    );
    tp.layout();
    final lx = (px - 17).clamp(0.0, plot.right - 34);
    final label = RRect.fromRectAndRadius(Rect.fromLTWH(lx, math.max(0, py - 23), 34, 17), const Radius.circular(4));
    canvas.drawRRect(label, Paint()..color = C.amber);
    tp.paint(canvas, Offset(label.left + (34 - tp.width) / 2, label.top + (17 - tp.height) / 2));

    if (showNowDot) {
      final ly = y(values.last);
      canvas.drawCircle(Offset(plot.right, ly), 4.2, Paint()..color = C.card);
      canvas.drawCircle(Offset(plot.right, ly), 3.2, Paint()..color = C.amber);
    }
  }

  void _dash(Canvas c, Offset a, Offset b, Paint p) {
    const on = 3.0, off = 4.0;
    final len = (b - a).distance;
    final dir = (b - a) / len;
    for (var d = 0.0; d < len; d += on + off) {
      c.drawLine(a + dir * d, a + dir * math.min(d + on, len), p);
    }
  }

  @override
  bool shouldRepaint(AreaChartPainter old) => true;
}
