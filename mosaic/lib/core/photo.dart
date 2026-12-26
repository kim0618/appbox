import 'dart:io';
import 'dart:ui' as ui;
import 'dart:ui' show Size;

import 'package:flutter/foundation.dart';
import 'package:image/image.dart' as img;

import 'mask.dart';
import 'render.dart';

/// 저장 사진의 긴 변 최대(폰 메모리 보호). 대부분 폰 카메라 사진(4000px 안팎)은 그대로 저장된다.
const maxSaveSide = 4096;

/// 편집에 쓰는 사진 한 장: 원본(최대 4096) + 화면용 축소판.
class Photo {
  Photo(this.full, this.preview, {Size? source}) : source = source ?? Size(full.width.toDouble(), full.height.toDouble());
  final ui.Image full;
  final ui.Image preview;

  /// 원래 파일의 크기(얼굴 찾기 좌표가 이 크기 기준). 4096을 넘어 줄였으면 full과 다르다.
  final Size source;
  Size get size => Size(full.width.toDouble(), full.height.toDouble());
  double get previewScale => preview.width / full.width;

  /// 파일을 읽는다. 사진의 회전 정보(EXIF)는 디코더가 반영해 위가 위로 온다.
  static Future<Photo> load(Uint8List bytes) async {
    final codec = await ui.instantiateImageCodec(bytes);
    var full = (await codec.getNextFrame()).image;
    codec.dispose();
    final source = Size(full.width.toDouble(), full.height.toDouble());
    final cut = await shrink(full, maxSaveSide);
    if (cut != null) {
      full.dispose();
      full = cut;
    }
    final preview = await shrink(full, 1600) ?? full.clone();
    return Photo(full, preview, source: source);
  }

  void dispose() {
    full.dispose();
    preview.dispose();
  }
}

/// 합성 → JPG. 다시 그려 만든 파일이라 원본의 위치·촬영 정보(EXIF)는 남지 않는다.
Future<Uint8List> exportJpg(Photo p, Edit edit, {int quality = 92}) async {
  final out = await renderFull(p.full, edit);
  final data = await out.toByteData(format: ui.ImageByteFormat.rawRgba);
  final w = out.width, h = out.height;
  out.dispose();
  return compute(_encode, (data!.buffer.asUint8List(), w, h, quality));
}

Uint8List _encode((Uint8List, int, int, int) a) {
  final im = img.Image.fromBytes(width: a.$2, height: a.$3, bytes: a.$1.buffer, numChannels: 4);
  return img.encodeJpg(im, quality: a.$4);
}

/// 저장 파일에 위치·촬영 정보가 없는지 확인(시험용).
bool hasExif(Uint8List jpg) {
  final d = img.JpegDecoder();
  if (!d.isValidFile(jpg)) return false;
  final im = d.decode(jpg);
  return im != null && !im.exif.isEmpty;
}

Future<Uint8List> readFile(String path) => File(path).readAsBytes();
