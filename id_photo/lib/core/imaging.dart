import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' show Rect, Size;

import 'package:image/image.dart' as img;

import 'geometry.dart';
import 'specs.dart';

/// 찍은 사진을 바로 세운(회전 정보 반영) JPEG와, 밝기 계산용 작은 사본으로 만든다.
/// compute()로 다른 isolate에서 돌린다.
class Normalized {
  Normalized(this.jpg, this.w, this.h, this.small, this.sw, this.sh);
  final Uint8List jpg;
  final int w, h;

  /// RGB 바이트(sw*sh*3)
  final Uint8List small;
  final int sw, sh;
  Size get size => Size(w.toDouble(), h.toDouble());
}

const _maxSide = 4000;
const _smallSide = 640;

Normalized normalizeJob(Uint8List bytes) {
  var im = img.decodeImage(bytes);
  if (im == null) throw const FormatException('사진을 읽을 수 없어요');
  im = img.bakeOrientation(im);
  final long = math.max(im.width, im.height);
  if (long > _maxSide) {
    im = im.width >= im.height ? img.copyResize(im, width: _maxSide, interpolation: img.Interpolation.average) : img.copyResize(im, height: _maxSide, interpolation: img.Interpolation.average);
  }
  final jpg = img.encodeJpg(im, quality: 95);
  final k = _smallSide / math.max(im.width, im.height);
  final sm = img.copyResize(im, width: math.max(1, (im.width * k).round()), height: math.max(1, (im.height * k).round()), interpolation: img.Interpolation.average);
  return Normalized(jpg, im.width, im.height, sm.getBytes(order: img.ChannelOrder.rgb), sm.width, sm.height);
}

/// 작은 사본에서 배경(틀의 위쪽 양 모서리)과 얼굴 좌우 밝기를 잰다.
ImageStats measureStats(Normalized n, FaceMeasure f, Rect crop) {
  final k = n.sw / n.w;
  double luma(int x, int y) {
    final i = (y * n.sw + x) * 3;
    return 0.299 * n.small[i] + 0.587 * n.small[i + 1] + 0.114 * n.small[i + 2];
  }

  double sat(int x, int y) {
    final i = (y * n.sw + x) * 3;
    final r = n.small[i], g = n.small[i + 1], b = n.small[i + 2];
    final mx = math.max(r, math.max(g, b)), mn = math.min(r, math.min(g, b));
    return mx == 0 ? 0 : (mx - mn) / mx;
  }

  ({double mean, double std, double sat}) region(Rect r) {
    final x0 = (r.left * k).floor().clamp(0, n.sw - 1), x1 = (r.right * k).ceil().clamp(1, n.sw);
    final y0 = (r.top * k).floor().clamp(0, n.sh - 1), y1 = (r.bottom * k).ceil().clamp(1, n.sh);
    var sum = 0.0, sq = 0.0, st = 0.0, c = 0;
    for (var y = y0; y < y1; y++) {
      for (var x = x0; x < x1; x++) {
        final l = luma(x, y);
        sum += l;
        sq += l * l;
        st += sat(x, y);
        c++;
      }
    }
    if (c == 0) return (mean: 0, std: 0, sat: 0);
    final m = sum / c;
    return (mean: m, std: math.sqrt(math.max(0, sq / c - m * m)), sat: st / c);
  }

  /// 배경 칸 전용: 정수리는 눈·턱 비율로 추정한 값이라 칸에 머리카락이 섞일 수 있다.
  /// 칸에서 가장 밝은 쪽(상위 10%) 기준 55 안쪽 픽셀만 배경으로 보고 잰다.
  /// 벽 전체가 회색이면 기준도 회색이라 그대로 회색으로 잡힌다.
  ({double mean, double std, double sat})? bgRegion(Rect r) {
    final x0 = (r.left * k).floor().clamp(0, n.sw - 1), x1 = (r.right * k).ceil().clamp(1, n.sw);
    final y0 = (r.top * k).floor().clamp(0, n.sh - 1), y1 = (r.bottom * k).ceil().clamp(1, n.sh);
    final ls = <double>[];
    for (var y = y0; y < y1; y++) {
      for (var x = x0; x < x1; x++) {
        ls.add(luma(x, y));
      }
    }
    if (ls.isEmpty) return null;
    final sorted = [...ls]..sort();
    final ref = sorted[(sorted.length * 0.9).floor().clamp(0, sorted.length - 1)];
    var sum = 0.0, sq = 0.0, st = 0.0, c = 0, i = 0;
    for (var y = y0; y < y1; y++) {
      for (var x = x0; x < x1; x++) {
        final l = ls[i++];
        if (l < ref - 55) continue;
        sum += l;
        sq += l * l;
        st += sat(x, y);
        c++;
      }
    }
    if (c == 0) return null;
    final m = sum / c;
    return (mean: m, std: math.sqrt(math.max(0, sq / c - m * m)), sat: st / c);
  }

  // 배경: 머리 위 띠(정수리 위 여백) + 틀 바깥쪽 위 모서리.
  // 긴 머리는 얼굴 상자 옆으로 내려오므로 옆은 바깥 12%만, 높이는 정수리 조금 아래까지만 본다.
  final head = f.chinY - f.crownY;
  final topBand = Rect.fromLTRB(crop.left + crop.width * .12, crop.top, crop.right - crop.width * .12, f.crownY - head * .03);
  final cw = crop.width * 0.12;
  final bottom = math.min(f.crownY + head * .2, crop.top + crop.height * .3);
  final left = Rect.fromLTRB(crop.left, crop.top, crop.left + cw, bottom);
  final right = Rect.fromLTRB(crop.right - cw, crop.top, crop.right, bottom);
  final t = topBand.width > 2 && topBand.height > 2 ? bgRegion(topBand) : null;
  final l = left.width > 2 && left.height > 2 ? bgRegion(left) : null;
  final r = right.width > 2 && right.height > 2 ? bgRegion(right) : null;
  final parts = [?t, ?l, ?r];
  final bgMean = parts.isEmpty ? 0.0 : parts.map((e) => e.mean).reduce((a, b) => a + b) / parts.length;
  final bgStd = parts.isEmpty ? 99.0 : parts.map((e) => e.std).reduce(math.max);
  final bgSat = parts.isEmpty ? 1.0 : parts.map((e) => e.sat).reduce(math.max);

  // 얼굴: 상자 안쪽 가운데 띠의 왼쪽 절반과 오른쪽 절반.
  final fb = f.box;
  final inner = Rect.fromLTRB(fb.left + fb.width * 0.15, fb.top + fb.height * 0.3, fb.right - fb.width * 0.15, fb.top + fb.height * 0.75);
  final fl = region(Rect.fromLTRB(inner.left, inner.top, inner.center.dx, inner.bottom));
  final fr = region(Rect.fromLTRB(inner.center.dx, inner.top, inner.right, inner.bottom));
  return ImageStats(
    bgMean: bgMean,
    bgStd: bgStd,
    bgSat: bgSat,
    bgLeft: l?.mean ?? bgMean,
    bgRight: r?.mean ?? bgMean,
    faceMean: (fl.mean + fr.mean) / 2,
    faceLeft: fl.mean,
    faceRight: fr.mean,
  );
}

class ExportJob {
  ExportJob(this.jpg, this.rect, this.specId);
  final Uint8List jpg;
  final Rect rect;
  final String specId;
}

/// 온라인 제출 파일: 규격 픽셀(예 413×531) JPEG, 200KB 이하가 될 때까지 품질을 낮춘다.
Uint8List exportOnlineJob(ExportJob j) {
  final spec = specById(j.specId);
  final src = img.decodeJpg(j.jpg)!;
  final c = img.copyCrop(src, x: j.rect.left.round(), y: j.rect.top.round(), width: j.rect.width.round(), height: j.rect.height.round());
  final out = img.copyResize(c, width: spec.outW, height: spec.outH, interpolation: img.Interpolation.cubic);
  return withDpi(encodeUnder(out, maxFileKb * 1024), 300);
}

Uint8List encodeUnder(img.Image im, int maxBytes) {
  for (var q = 95; q >= 60; q -= 5) {
    final b = img.encodeJpg(im, quality: q);
    if (b.length <= maxBytes) return b;
  }
  return img.encodeJpg(im, quality: 55);
}

/// 인화용: 4×6인치(300dpi 1800×1200) 종이에 같은 사진 8장(4열 2행) + 재단선.
const sheetW = 1800, sheetH = 1200;
const sheetCols = 4, sheetRows = 2;

({int x0, int y0, int gap}) sheetLayout(int w, int h) {
  const gap = 24; // 약 2mm
  final tw = sheetCols * w + (sheetCols - 1) * gap, th = sheetRows * h + (sheetRows - 1) * gap;
  return (x0: (sheetW - tw) ~/ 2, y0: (sheetH - th) ~/ 2, gap: gap);
}

Uint8List printSheetJob(Uint8List onlineJpg) {
  final p = img.decodeJpg(onlineJpg)!;
  final sheet = img.Image(width: sheetW, height: sheetH);
  img.fill(sheet, color: img.ColorRgb8(255, 255, 255));
  final l = sheetLayout(p.width, p.height);
  final mark = img.ColorRgb8(150, 150, 150);
  for (var r = 0; r < sheetRows; r++) {
    for (var c = 0; c < sheetCols; c++) {
      final x = l.x0 + c * (p.width + l.gap), y = l.y0 + r * (p.height + l.gap);
      img.compositeImage(sheet, p, dstX: x, dstY: y);
    }
  }
  // 재단선: 사진 모서리 바깥쪽 짧은 선(사진 위에는 긋지 않음)
  final xs = <int>[], ys = <int>[];
  for (var c = 0; c < sheetCols; c++) {
    xs..add(l.x0 + c * (p.width + l.gap))..add(l.x0 + c * (p.width + l.gap) + p.width - 1);
  }
  for (var r = 0; r < sheetRows; r++) {
    ys..add(l.y0 + r * (p.height + l.gap))..add(l.y0 + r * (p.height + l.gap) + p.height - 1);
  }
  final top = l.y0, bottom = l.y0 + sheetRows * p.height + (sheetRows - 1) * l.gap;
  final left = l.x0, right = l.x0 + sheetCols * p.width + (sheetCols - 1) * l.gap;
  for (final x in xs) {
    img.drawLine(sheet, x1: x, y1: math.max(0, top - 40), x2: x, y2: top - 8, color: mark);
    img.drawLine(sheet, x1: x, y1: bottom + 8, x2: x, y2: math.min(sheetH - 1, bottom + 40), color: mark);
  }
  for (final y in ys) {
    img.drawLine(sheet, x1: math.max(0, left - 40), y1: y, x2: left - 8, y2: y, color: mark);
    img.drawLine(sheet, x1: right + 8, y1: y, x2: math.min(sheetW - 1, right + 40), y2: y, color: mark);
  }
  return withDpi(img.encodeJpg(sheet, quality: 92), 300);
}

/// JFIF 머리에 해상도(dpi)를 적는다. 인화기·인쇄 프로그램이 실제 크기(mm)를 바로 잡게.
Uint8List withDpi(Uint8List jpg, int dpi) {
  final ok = jpg.length > 18 && jpg[0] == 0xFF && jpg[1] == 0xD8 && jpg[2] == 0xFF && jpg[3] == 0xE0 &&
      jpg[6] == 0x4A && jpg[7] == 0x46 && jpg[8] == 0x49 && jpg[9] == 0x46 && jpg[10] == 0;
  if (!ok) return jpg;
  final out = Uint8List.fromList(jpg);
  out[13] = 1; // 단위: 인치
  out[14] = dpi >> 8;
  out[15] = dpi & 0xFF;
  out[16] = dpi >> 8;
  out[17] = dpi & 0xFF;
  return out;
}
