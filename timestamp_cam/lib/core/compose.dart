import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:image/image.dart' as img;

import 'stamp.dart';

/// 사진 정보(EXIF)에서 읽은 것.
class PhotoMeta {
  const PhotoMeta({required this.width, required this.height, this.taken, this.lat, this.lon});
  final int width, height; // 회전 정보를 반영한 크기
  final DateTime? taken;
  final double? lat, lon;
}

/// 사진을 다 풀지 않고 크기·촬영 시각·GPS만 읽는다.
PhotoMeta readMeta(Uint8List jpg) {
  final info = img.JpegDecoder().startDecode(jpg);
  var w = info?.width ?? 0, h = info?.height ?? 0;
  DateTime? taken;
  double? lat, lon;
  try {
    final exif = img.decodeJpgExif(jpg);
    if (exif != null) {
      final o = exif.imageIfd.orientation ?? 1;
      if (o >= 5 && o <= 8) (w, h) = (h, w);
      final raw = exif.exifIfd.data[0x9003]?.toString() ?? exif.imageIfd.data[0x0132]?.toString();
      taken = parseExifTime(raw);
      final g = exif.gpsIfd;
      final la = g.data[0x2], lo = g.data[0x4];
      if (la != null && lo != null) {
        double dms(img.IfdValue v) => v.toDouble(0) + v.toDouble(1) / 60 + v.toDouble(2) / 3600;
        lat = dms(la) * ((g.data[0x1]?.toString().trim() ?? 'N') == 'S' ? -1 : 1);
        lon = dms(lo) * ((g.data[0x3]?.toString().trim() ?? 'E') == 'W' ? -1 : 1);
        if (lat == 0 && lon == 0) lat = lon = null;
      }
    }
  } catch (_) {}
  return PhotoMeta(width: w, height: h, taken: taken, lat: lat, lon: lon);
}

/// "2026:12:23 15:04:05" → DateTime
DateTime? parseExifTime(String? s) {
  if (s == null) return null;
  final m = RegExp(r'(\d{4}):(\d{2}):(\d{2})[ T](\d{2}):(\d{2}):(\d{2})').firstMatch(s);
  if (m == null) return null;
  final v = [for (var i = 1; i <= 6; i++) int.parse(m.group(i)!)];
  if (v[0] < 1990) return null;
  return DateTime(v[0], v[1], v[2], v[3], v[4], v[5]);
}

/// 사진 위에 얹을 스탬프 조각(투명 배경 RGBA)과 그 위치.
class StampLayer {
  const StampLayer(this.x, this.y, this.w, this.h, this.rgba);
  final int x, y, w, h;
  final Uint8List rgba;
}

/// 사진 크기에 맞춰 스탬프 칸만 글자를 그려 픽셀로 만든다(한글은 플러터 글꼴로 그려야 해서 화면 쪽에서).
Future<StampLayer> renderStampLayer(StampPainter p, int width, int height) async {
  final size = ui.Size(width.toDouble(), height.toDouble());
  final r = p.measure(size);
  final x = r.left.floor().clamp(0, width - 1), y = r.top.floor().clamp(0, height - 1);
  final w = (r.right.ceil() - x).clamp(1, width - x), h = (r.bottom.ceil() - y).clamp(1, height - y);
  final rec = ui.PictureRecorder();
  final c = ui.Canvas(rec);
  c.translate(-x.toDouble(), -y.toDouble());
  p.paint(c, size);
  final pic = rec.endRecording();
  final im = await pic.toImage(w, h);
  final data = await im.toByteData(format: ui.ImageByteFormat.rawStraightRgba);
  im.dispose();
  pic.dispose();
  return StampLayer(x, y, w, h, data!.buffer.asUint8List());
}

class ComposeJob {
  ComposeJob(this.jpg, this.layer, {this.quality = 92});
  final Uint8List jpg;
  final StampLayer layer;
  final int quality;
}

/// 다른 스레드에서: 사진 풀기 → 회전 바로잡기 → 스탬프 얹기 → JPG.
Uint8List composeJob(ComposeJob j) {
  final src = img.decodeJpg(j.jpg);
  if (src == null) throw const FormatException('사진을 읽지 못했어요');
  final photo = img.bakeOrientation(src);
  final l = j.layer;
  final stamp = img.Image.fromBytes(width: l.w, height: l.h, bytes: l.rgba.buffer, numChannels: 4, order: img.ChannelOrder.rgba);
  img.compositeImage(photo, stamp, dstX: l.x, dstY: l.y);
  return img.encodeJpg(photo, quality: j.quality);
}

/// 한 번에: 메타 읽기 → 스탬프 그리기 → 다른 스레드에서 합성.
Future<Uint8List> stampPhoto(Uint8List jpg, StampContent content, StampOptions options, {PhotoMeta? meta}) async {
  final m = meta ?? readMeta(jpg);
  final layer = await renderStampLayer(StampPainter(content, options), m.width, m.height);
  return compute(composeJob, ComposeJob(jpg, layer));
}
