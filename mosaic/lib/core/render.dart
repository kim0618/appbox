import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';

import 'mask.dart';

/// 사진 전체에 효과를 입힌 그림(가릴 곳만 이 그림에서 오려 쓴다).
/// 모자이크: 작게 줄였다가(평균) 계단식으로 키운다. 블러: 1/4로 줄여 흐린 뒤 키운다(큰 사진도 빠름).
Future<ui.Image?> effectImage(ui.Image src, Effect effect, int level) async {
  final w = src.width, h = src.height;
  final short = math.min(w, h).toDouble();
  final full = Rect.fromLTWH(0, 0, w.toDouble(), h.toDouble());
  if (effect == Effect.fill) return null;
  if (effect == Effect.mosaic) {
    final block = math.max(3.0, short * blockFraction(level));
    final sw = math.max(1, (w / block).round()), sh = math.max(1, (h / block).round());
    final small = await _draw(sw, sh, (c) => c.drawImageRect(src, full, Rect.fromLTWH(0, 0, sw.toDouble(), sh.toDouble()), Paint()..filterQuality = FilterQuality.medium));
    final out = await _draw(w, h, (c) => c.drawImageRect(small, Rect.fromLTWH(0, 0, sw.toDouble(), sh.toDouble()), full, Paint()..filterQuality = FilterQuality.none));
    small.dispose();
    return out;
  }
  const down = 4;
  final sw = math.max(1, w ~/ down), sh = math.max(1, h ~/ down);
  final sigma = math.max(1.0, short * blurFraction(level) / down);
  final smallRect = Rect.fromLTWH(0, 0, sw.toDouble(), sh.toDouble());
  final small = await _draw(sw, sh, (c) {
    c.saveLayer(smallRect, Paint()..imageFilter = ui.ImageFilter.blur(sigmaX: sigma, sigmaY: sigma, tileMode: TileMode.clamp));
    c.drawImageRect(src, full, smallRect, Paint()..filterQuality = FilterQuality.medium);
    c.restore();
  });
  final out = await _draw(w, h, (c) => c.drawImageRect(small, smallRect, full, Paint()..filterQuality = FilterQuality.high));
  small.dispose();
  return out;
}

Future<ui.Image> _draw(int w, int h, void Function(Canvas) f) {
  final rec = ui.PictureRecorder();
  f(Canvas(rec));
  final pic = rec.endRecording();
  return pic.toImage(w, h).whenComplete(pic.dispose);
}

/// 원본 위에 가릴 곳만 효과를 덮는다. 미리보기(축소판)와 저장(원본 크기)이 같은 함수를 쓴다.
/// [scale]은 편집 좌표(원본 사진 크기) → 그리는 그림 크기 비율.
void paintComposite(Canvas c, {required ui.Image src, required ui.Image? fx, required Edit edit, required double scale}) {
  final full = Rect.fromLTWH(0, 0, src.width.toDouble(), src.height.toDouble());
  c.drawImage(src, Offset.zero, Paint()..filterQuality = FilterQuality.medium);
  if (edit.isEmpty) return;
  c.saveLayer(full, Paint());
  c.save();
  c.scale(scale);
  final solid = Paint()..color = const Color(0xFFFFFFFF);
  for (final f in edit.faces) {
    if (f.on) c.drawOval(f.cover, solid);
  }
  for (final s in edit.strokes) {
    c.drawPath(
      s.path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..strokeWidth = s.width
        ..color = const Color(0xFFFFFFFF)
        ..blendMode = s.erase ? BlendMode.clear : BlendMode.srcOver,
    );
  }
  c.restore();
  if (fx != null) {
    c.drawImageRect(fx, Rect.fromLTWH(0, 0, fx.width.toDouble(), fx.height.toDouble()), full, Paint()..blendMode = BlendMode.srcIn);
  } else {
    c.drawRect(full, Paint()
      ..color = edit.fillColor
      ..blendMode = BlendMode.srcIn);
  }
  c.restore();
}

/// 저장용: 원본 크기로 합성한 그림.
Future<ui.Image> renderFull(ui.Image src, Edit edit) async {
  final fx = await effectImage(src, edit.effect, edit.level);
  final scale = src.width / edit.size.width;
  final out = await _draw(src.width, src.height, (c) => paintComposite(c, src: src, fx: fx, edit: edit, scale: scale));
  fx?.dispose();
  return out;
}

/// 긴 변이 [maxSide]를 넘지 않게 줄인 사본(넘지 않으면 null).
Future<ui.Image?> shrink(ui.Image src, int maxSide) async {
  final long = math.max(src.width, src.height);
  if (long <= maxSide) return null;
  final k = maxSide / long;
  final w = (src.width * k).round(), h = (src.height * k).round();
  return _draw(w, h, (c) => c.drawImageRect(src, Rect.fromLTWH(0, 0, src.width.toDouble(), src.height.toDouble()), Rect.fromLTWH(0, 0, w.toDouble(), h.toDouble()), Paint()..filterQuality = FilterQuality.medium));
}
