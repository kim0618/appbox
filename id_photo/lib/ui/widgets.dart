import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../core/geometry.dart';
import '../core/specs.dart';
import '../theme.dart';

/// 화면 위 막대: 뒤로 가기 + 제목 (+ 오른쪽 링크)
class Bar extends StatelessWidget {
  const Bar({super.key, required this.title, this.trailing, this.onBack});
  final String title;
  final Widget? trailing;
  final VoidCallback? onBack;
  @override
  Widget build(BuildContext context) => Container(
        height: 56,
        padding: const EdgeInsets.only(left: 4, right: 16),
        decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: C.line))),
        child: Row(children: [
          IconButton(
            onPressed: onBack ?? () => Navigator.of(context).maybePop(),
            icon: const Icon(Icons.chevron_left_rounded, size: 28, color: C.ink),
            tooltip: '뒤로',
          ),
          Expanded(child: Text(title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, letterSpacing: -.7))),
          ?trailing,
        ]),
      );
}

class SmallLink extends StatelessWidget {
  const SmallLink({super.key, required this.label, required this.onTap, this.icon = Icons.description_outlined});
  final String label;
  final VoidCallback onTap;
  final IconData icon;
  @override
  Widget build(BuildContext context) => InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(6),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(icon, size: 15, color: C.blue),
            const SizedBox(width: 4),
            Text(label, style: const TextStyle(fontSize: 12.5, color: C.blue, fontWeight: FontWeight.w700)),
          ]),
        ),
      );
}

class PrimaryButton extends StatelessWidget {
  const PrimaryButton({super.key, required this.label, this.icon, this.trailingIcon, required this.onTap, this.busy = false});
  final String label;
  final IconData? icon, trailingIcon;
  final VoidCallback? onTap;
  final bool busy;
  @override
  Widget build(BuildContext context) => SizedBox(
        height: 48,
        width: double.infinity,
        child: FilledButton(
          onPressed: busy ? null : onTap,
          style: FilledButton.styleFrom(
            backgroundColor: C.blue,
            disabledBackgroundColor: C.blue.withValues(alpha: .55),
            foregroundColor: Colors.white,
            disabledForegroundColor: Colors.white,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            textStyle: const TextStyle(fontFamily: kFont, fontSize: 16, fontWeight: FontWeight.w700, letterSpacing: -.4),
          ),
          child: busy
              ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.4, color: Colors.white))
              : Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  if (icon != null) ...[Icon(icon, size: 19), const SizedBox(width: 7)],
                  Flexible(child: Text(label, overflow: TextOverflow.ellipsis)),
                  if (trailingIcon != null) ...[const SizedBox(width: 6), Icon(trailingIcon, size: 19)],
                ]),
        ),
      );
}

class SecondaryButton extends StatelessWidget {
  const SecondaryButton({super.key, required this.label, this.icon, required this.onTap});
  final String label;
  final IconData? icon;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) => SizedBox(
        height: 48,
        width: double.infinity,
        child: OutlinedButton(
          onPressed: onTap,
          style: OutlinedButton.styleFrom(
            backgroundColor: C.white,
            foregroundColor: C.ink,
            side: const BorderSide(color: C.line, width: 1.2),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            textStyle: const TextStyle(fontFamily: kFont, fontSize: 16, fontWeight: FontWeight.w700, letterSpacing: -.4),
          ),
          child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            if (icon != null) ...[Icon(icon, size: 19), const SizedBox(width: 7)],
            Flexible(child: Text(label, overflow: TextOverflow.ellipsis)),
          ]),
        ),
      );
}

class SectionHead extends StatelessWidget {
  const SectionHead(this.title, {super.key, this.trailing});
  final String title;
  final Widget? trailing;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Row(children: [
          Expanded(child: Text(title, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800, letterSpacing: -.5))),
          ?trailing,
        ]),
      );
}

/// 사진 미리보기 판: 연한 회색 바탕(모눈 없음).
class Board extends StatelessWidget {
  const Board({super.key, required this.child, this.label, this.unit, this.height});
  final Widget child;
  final String? label, unit;
  final double? height;
  @override
  Widget build(BuildContext context) => Container(
        height: height,
        decoration: BoxDecoration(color: C.board, borderRadius: BorderRadius.circular(16)),
        clipBehavior: Clip.antiAlias,
        child: CustomPaint(
          child: Stack(fit: StackFit.passthrough, children: [
            child,
            if (label != null)
              Positioned(
                left: 12,
                top: 12,
                child: Text(label!, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: C.muted)),
              ),
            if (unit != null)
              Positioned(right: 12, top: 12, child: Text(unit!, style: const TextStyle(fontSize: 12, color: C.muted, fontWeight: FontWeight.w600))),
          ]),
        ),
      );
}

void dashLine(Canvas c, Offset a, Offset b, Paint p, {double dash = 5, double gap = 4}) {
  final d = (b - a).distance;
  if (d == 0) return;
  final dir = (b - a) / d;
  for (double t = 0; t < d; t += dash + gap) {
    c.drawLine(a + dir * t, a + dir * math.min(t + dash, d), p);
  }
}

/// 사진 네 모서리 바깥의 재단선.
void drawCropMarks(Canvas c, Rect r, Color color, {double len = 14, double off = 6, double w = 2.2}) {
  final p = Paint()
    ..color = color
    ..strokeWidth = w
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.square;
  final l = r.left - off, t = r.top - off, rr = r.right + off, b = r.bottom + off;
  c.drawPath(Path()..moveTo(l, t + len)..lineTo(l, t)..lineTo(l + len, t), p);
  c.drawPath(Path()..moveTo(rr - len, t)..lineTo(rr, t)..lineTo(rr, t + len), p);
  c.drawPath(Path()..moveTo(l, b - len)..lineTo(l, b)..lineTo(l + len, b), p);
  c.drawPath(Path()..moveTo(rr - len, b)..lineTo(rr, b)..lineTo(rr, b - len), p);
}

TextPainter _tp(String s, double size, Color color, {FontWeight w = FontWeight.w600}) =>
    TextPainter(text: TextSpan(text: s, style: TextStyle(fontFamily: kFont, fontSize: size, color: color, fontWeight: w, fontFeatures: tabular)), textDirection: TextDirection.ltr)..layout();

/// 세로 mm 자: 사진 높이에 맞춰 1mm 눈금, 5mm 중간 눈금, 15mm(또는 10mm)마다 숫자.
void drawRuler(Canvas c, double x, double top, double bottom, double totalMm, Color color) {
  final p = Paint()
    ..color = color
    ..strokeWidth = 1;
  final per = (bottom - top) / totalMm;
  final labelEvery = totalMm % 15 == 0 ? 15 : 10;
  c.drawLine(Offset(x, top), Offset(x, bottom), p);
  for (var m = 0; m <= totalMm.round(); m += 5) {
    final y = top + m * per;
    final major = m % labelEvery == 0;
    c.drawLine(Offset(x, y), Offset(x + (major ? 8 : 5), y), p);
    if (major) {
      final t = _tp('$m', 10.5, color);
      t.paint(c, Offset(x + 12, y - t.height / 2));
    }
  }
}

/// 가로 치수선 "35 mm"
void drawWidthDim(Canvas c, double left, double right, double y, String label, Color color) {
  final p = Paint()
    ..color = color
    ..strokeWidth = 1;
  final t = _tp(label, 12.5, color, w: FontWeight.w800);
  final mid = (left + right) / 2;
  c.drawLine(Offset(left, y), Offset(mid - t.width / 2 - 8, y), p);
  c.drawLine(Offset(mid + t.width / 2 + 8, y), Offset(right, y), p);
  c.drawLine(Offset(left, y - 4), Offset(left, y + 4), p);
  c.drawLine(Offset(right, y - 4), Offset(right, y + 4), p);
  t.paint(c, Offset(mid - t.width / 2, y - t.height / 2));
}

/// 머리 길이 괄호(왼쪽) + 이름표.
void drawHeadBracket(Canvas c, double x, double top, double bottom, String title, String value, Color color, {double? maxRight}) {
  final p = Paint()
    ..color = color
    ..strokeWidth = 1.4
    ..style = PaintingStyle.stroke;
  final t1 = _tp(title, 12, color, w: FontWeight.w700), t2 = _tp(value, value.length > 7 ? 15 : 18, color, w: FontWeight.w800);
  final mid = (top + bottom) / 2;
  final gapTop = mid - t1.height - 2, gapBottom = mid + t2.height + 2;
  c.drawPath(Path()..moveTo(x + 8, top)..lineTo(x, top)..lineTo(x, gapTop), p);
  c.drawPath(Path()..moveTo(x, gapBottom)..lineTo(x, bottom)..lineTo(x + 8, bottom), p);
  // 글자가 길면 사진 쪽으로 넘어가지 않게 왼쪽으로 민다
  double left(TextPainter t) => maxRight == null ? x - t.width / 2 - 2 : math.min(x - t.width / 2 - 2, maxRight - t.width);
  t1.paint(c, Offset(left(t1), mid - t1.height - 1));
  t2.paint(c, Offset(left(t2), mid + 1));
}

/// 점검 화면의 사진 + 치수 그림. image가 없으면 도식 인물을 그린다(규격 안내용).
class MeasuredPhotoPainter extends CustomPainter {
  MeasuredPhotoPainter({
    required this.spec,
    this.image,
    this.crop,
    this.face,
    required this.headText,
    required this.headTitle,
    this.ok = true,
    this.photoHeight = 216,
  });
  final PhotoSpec spec;
  final ui.Image? image;
  final Rect? crop;
  final FaceMeasure? face;
  final String headText, headTitle;
  final bool ok;
  final double photoHeight;

  /// 사진이 그려지는 자리(제스처 계산용).
  static Rect photoRect(Size size, PhotoSpec spec, double photoHeight) {
    final h = photoHeight, w = h * spec.wMm / spec.hMm;
    final cx = size.width / 2 - 4;
    final top = 40 + (size.height - 40 - h) / 2 + 8;
    return Rect.fromLTWH(cx - w / 2, top, w, h);
  }

  @override
  void paint(Canvas canvas, Size size) {
    final r = photoRect(size, spec, photoHeight);
    final color = ok ? C.green : C.amber;
    canvas.drawRRect(RRect.fromRectAndRadius(r.shift(const Offset(0, 2)), const Radius.circular(2)), Paint()
      ..color = const Color(0x22000000)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6));
    canvas.drawRect(r, Paint()..color = Colors.white);
    double crownY, chinY;
    if (image != null && crop != null) {
      canvas.save();
      canvas.clipRect(r);
      canvas.drawImageRect(image!, crop!, r, Paint()..filterQuality = FilterQuality.medium);
      canvas.restore();
      final k = r.height / crop!.height;
      crownY = r.top + (face!.crownY - crop!.top) * k;
      chinY = r.top + (face!.chinY - crop!.top) * k;
    } else {
      final mm = r.height / spec.hMm;
      crownY = r.top + spec.crownTopMm * mm;
      chinY = crownY + spec.headTarget * mm;
      _drawFigure(canvas, r, crownY, chinY);
    }
    final dash = Paint()
      ..color = color
      ..strokeWidth = 1.2;
    for (final y in [crownY, chinY]) {
      if (y >= r.top && y <= r.bottom) dashLine(canvas, Offset(r.left, y), Offset(r.right, y), dash);
    }
    drawRuler(canvas, r.right + 14, r.top, r.bottom, spec.hMm, const Color(0xFFA3AAB3));
    drawHeadBracket(canvas, r.left - 34, crownY.clamp(r.top, r.bottom), chinY.clamp(r.top, r.bottom), headTitle, headText, color, maxRight: r.left - 8);
  }

  /// 도식 인물(규격 안내용, 사진 아님).
  void _drawFigure(Canvas c, Rect r, double crownY, double chinY) {
    c.save();
    c.clipRect(r);
    final head = chinY - crownY;
    final cx = r.center.dx;
    final body = Paint()..color = const Color(0xFF2A3947);
    c.drawPath(
        Path()
          ..moveTo(r.left + r.width * .08, r.bottom)
          ..quadraticBezierTo(r.left + r.width * .12, chinY + head * .18, cx - head * .2, chinY + head * .08)
          ..lineTo(cx + head * .2, chinY + head * .08)
          ..quadraticBezierTo(r.right - r.width * .12, chinY + head * .18, r.right - r.width * .08, r.bottom)
          ..close(),
        body);
    c.drawRect(Rect.fromLTRB(cx - head * .13, chinY - head * .1, cx + head * .13, chinY + head * .12), Paint()..color = const Color(0xFFD9B49A));
    final hair = Paint()..color = const Color(0xFF26292D);
    c.drawOval(Rect.fromLTRB(cx - head * .4, crownY - head * .06, cx + head * .4, crownY + head * .72), hair);
    c.drawOval(Rect.fromLTRB(cx - head * .33, crownY + head * .12, cx + head * .33, chinY), Paint()..color = const Color(0xFFE6C3A8));
    final eye = Paint()..color = const Color(0xFF3B3F44);
    final ey = crownY + head * .5;
    c.drawCircle(Offset(cx - head * .13, ey), head * .028, eye);
    c.drawCircle(Offset(cx + head * .13, ey), head * .028, eye);
    c.drawLine(Offset(cx - head * .07, chinY - head * .2), Offset(cx + head * .07, chinY - head * .2), Paint()
      ..color = const Color(0xFFB0796A)
      ..strokeWidth = head * .02);
    c.restore();
  }

  @override
  bool shouldRepaint(covariant MeasuredPhotoPainter o) => o.crop != crop || o.image != image || o.headText != headText || o.ok != ok;
}

/// 점검 한 줄.
class CheckRow extends StatelessWidget {
  const CheckRow(this.item, {super.key});
  final CheckItem item;
  @override
  Widget build(BuildContext context) {
    final (IconData icon, Color fg, Color bg) = switch (item.state) {
      CheckState.pass => (Icons.check_rounded, Colors.white, C.green),
      CheckState.warn => (Icons.priority_high_rounded, Colors.white, C.amber),
      CheckState.fail => (Icons.close_rounded, Colors.white, C.red),
      CheckState.manual => (Icons.visibility_outlined, C.muted, C.white),
    };
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 11),
      decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: C.rowLine))),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Container(
          width: 22,
          height: 22,
          decoration: BoxDecoration(color: bg, shape: BoxShape.circle, border: item.state == CheckState.manual ? Border.all(color: C.line, width: 1.5) : null),
          child: Icon(icon, size: 14, color: fg),
        ),
        const SizedBox(width: 12),
        SizedBox(width: 92, child: Text(item.title, style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700, letterSpacing: -.4))),
        Expanded(
          child: Text(item.detail,
              textAlign: TextAlign.right,
              style: TextStyle(
                  fontSize: 13.5,
                  height: 1.45,
                  color: item.state == CheckState.pass || item.state == CheckState.manual ? C.muted : (item.state == CheckState.fail ? C.red : C.amber),
                  fontWeight: item.state == CheckState.pass ? FontWeight.w500 : FontWeight.w600)),
        ),
      ]),
    );
  }
}

/// 규격 모양 썸네일: 비율대로 둥근 사각형 + 사람 실루엣.
class RatioIcon extends StatelessWidget {
  const RatioIcon(this.spec, {super.key, this.height = 44, this.bg = C.paleBlue, this.fg = const Color(0xFF9DB3EE)});
  final PhotoSpec spec;
  final double height;
  final Color bg, fg;
  @override
  Widget build(BuildContext context) =>
      SizedBox(width: height * spec.wMm / spec.hMm, height: height, child: CustomPaint(painter: _RatioPainter(bg, fg)));
}

class _RatioPainter extends CustomPainter {
  _RatioPainter(this.bg, this.fg);
  final Color bg, fg;
  @override
  void paint(Canvas canvas, Size size) {
    final r = Offset.zero & size;
    canvas.save();
    canvas.clipRRect(RRect.fromRectAndRadius(r, Radius.circular(size.width * .14)));
    canvas.drawRect(r, Paint()..color = bg);
    final p = Paint()..color = fg;
    final cx = size.width / 2;
    canvas.drawCircle(Offset(cx, size.height * .4), size.width * .2, p);
    canvas.drawOval(Rect.fromCenter(center: Offset(cx, size.height * 1.02), width: size.width * .86, height: size.height * .62), p);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _RatioPainter o) => o.bg != bg || o.fg != fg;
}

String dateLabel(DateTime d) => '${d.month}월 ${d.day}일';

/// 예시 증명사진(assets/sample_<규격 id>.jpg, 규격마다 다른 가상 인물). 규격 비율 틀 안에
/// 정수리·턱이 규격 위치에 오도록 놓고, 원하면 정수리·턱 점선을 그린다.
class SamplePhoto extends StatelessWidget {
  const SamplePhoto({super.key, required this.spec, required this.height, this.lines = false});
  final PhotoSpec spec;
  final double height;
  final bool lines;

  // 자산 사진(700×900, 모두 여권 위치로 자름)에서 정수리·턱 위치(px)
  static const _w = 700.0, _crown = 60.0, _chin = 740.0;

  @override
  Widget build(BuildContext context) {
    final w = height * spec.wMm / spec.hMm;
    final mm = height / spec.hMm;
    final k = spec.headTarget * mm / (_chin - _crown);
    final iw = _w * k, top = spec.crownTopMm * mm - _crown * k;
    return Container(
      width: w,
      height: height,
      decoration: BoxDecoration(color: Colors.white, border: Border.all(color: C.line)),
      clipBehavior: Clip.hardEdge,
      child: Stack(children: [
        Positioned(left: (w - iw) / 2, top: top, width: iw, child: Image.asset('assets/sample_${spec.id}.jpg', fit: BoxFit.fitWidth, gaplessPlayback: true)),
        if (lines) Positioned.fill(child: CustomPaint(painter: _SampleLines(spec))),
      ]),
    );
  }
}

class _SampleLines extends CustomPainter {
  _SampleLines(this.spec);
  final PhotoSpec spec;
  @override
  void paint(Canvas canvas, Size size) {
    final mm = size.height / spec.hMm;
    final p = Paint()
      ..color = C.blue
      ..strokeWidth = 1.2;
    for (final y in [spec.crownTopMm * mm, (spec.crownTopMm + spec.headTarget) * mm]) {
      dashLine(canvas, Offset(0, y), Offset(size.width, y), p);
    }
  }

  @override
  bool shouldRepaint(covariant _SampleLines o) => o.spec != spec;
}
