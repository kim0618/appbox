import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:mosaic/core/mask.dart';
import 'package:mosaic/core/photo.dart';
import 'package:mosaic/core/render.dart';

Future<ui.Image> _solid(int w, int h, void Function(Canvas, Size) f) async {
  final rec = ui.PictureRecorder();
  f(Canvas(rec), Size(w.toDouble(), h.toDouble()));
  return rec.endRecording().toImage(w, h);
}

Future<List<int>> _px(ui.Image im, int x, int y) async {
  final d = (await im.toByteData(format: ui.ImageByteFormat.rawRgba))!;
  final i = (y * im.width + x) * 4;
  return [d.getUint8(i), d.getUint8(i + 1), d.getUint8(i + 2)];
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('편집 상태', () {
    test('되돌리기: 얼굴 켜고 끄기와 선 추가를 순서대로 되돌린다', () {
      final e = Edit(size: const Size(1000, 800), faces: [FaceRegion(const Rect.fromLTWH(100, 100, 100, 120))]);
      expect(e.isEmpty, isFalse);
      e.checkpoint();
      e.faces[0].on = false;
      expect(e.isEmpty, isTrue);
      e.checkpoint();
      e.strokes.add(Stroke(width: 20, points: [const Offset(10, 10)]));
      expect(e.isEmpty, isFalse);
      e.undo();
      expect(e.strokes, isEmpty);
      expect(e.faces[0].on, isFalse);
      e.undo();
      expect(e.faces[0].on, isTrue);
      expect(e.canUndo, isFalse);
    });

    test('지우개 선만 있으면 가린 곳이 없는 것으로 본다', () {
      final e = Edit(size: const Size(100, 100));
      e.strokes.add(Stroke(width: 10, erase: true, points: [const Offset(5, 5)]));
      expect(e.isEmpty, isTrue);
    });

    test('얼굴 누르기: 겹치면 작은 얼굴, 밖이면 없음', () {
      final e = Edit(size: const Size(1000, 1000), faces: [
        FaceRegion(const Rect.fromLTWH(100, 100, 400, 400)),
        FaceRegion(const Rect.fromLTWH(250, 250, 60, 60)),
      ]);
      expect(e.faceAt(const Offset(280, 280)), 1);
      expect(e.faceAt(const Offset(150, 300)), 0);
      expect(e.faceAt(const Offset(900, 900)), isNull);
    });

    test('가리는 모양은 얼굴보다 넓다(머리·턱까지)', () {
      final f = FaceRegion(const Rect.fromLTWH(0, 0, 100, 100));
      expect(f.cover.width, greaterThan(100));
      expect(f.cover.height, greaterThan(f.cover.width));
    });

    test('세기 단계가 오를수록 블록·흐림이 커진다', () {
      for (var i = 1; i < 5; i++) {
        expect(blockFraction(i + 1), greaterThan(blockFraction(i)));
        expect(blurFraction(i + 1), greaterThan(blurFraction(i)));
      }
      expect(blockFraction(0), blockFraction(1));
      expect(blockFraction(9), blockFraction(5));
    });
  });

  group('그리기', () {
    test('모자이크: 한 블록 안은 같은 색', () async {
      // 가로 그라데이션 400x400, 세기 5 → 블록 26px
      final src = await _solid(400, 400, (c, s) {
        c.drawRect(Offset.zero & s, Paint()..shader = const LinearGradient(colors: [Color(0xFF000000), Color(0xFFFFFFFF)]).createShader(Offset.zero & s));
      });
      final fx = (await effectImage(src, Effect.mosaic, 5))!;
      expect(fx.width, 400);
      final a = await _px(fx, 2, 2), b = await _px(fx, 18, 18);
      expect(a, b);
      final far = await _px(fx, 300, 2);
      expect(far[0], greaterThan(a[0] + 100));
    });

    test('가린 곳만 바뀌고 나머지는 원본 그대로', () async {
      final src = await _solid(200, 100, (c, s) {
        c.drawRect(const Rect.fromLTWH(0, 0, 100, 100), Paint()..color = const Color(0xFFFF0000));
        c.drawRect(const Rect.fromLTWH(100, 0, 100, 100), Paint()..color = const Color(0xFF0000FF));
      });
      final e = Edit(size: const Size(200, 100))..effect = Effect.fill;
      e.strokes.add(Stroke(width: 30, points: [const Offset(150, 20), const Offset(150, 80)]));
      final out = await renderFull(src, e);
      expect(await _px(out, 150, 50), [17, 17, 17]); // 칠한 곳 = 검정(0x11)
      expect(await _px(out, 50, 50), [255, 0, 0]); // 안 칠한 곳 = 원본
      expect(await _px(out, 190, 50), [0, 0, 255]);
    });

    test('지우개는 칠한 곳을 다시 원본으로', () async {
      final src = await _solid(100, 100, (c, s) => c.drawRect(Offset.zero & s, Paint()..color = const Color(0xFF00FF00)));
      final e = Edit(size: const Size(100, 100))..effect = Effect.fill;
      e.strokes
        ..add(Stroke(width: 80, points: [const Offset(10, 50), const Offset(90, 50)]))
        ..add(Stroke(width: 20, erase: true, points: [const Offset(50, 30), const Offset(50, 70)]));
      final out = await renderFull(src, e);
      expect(await _px(out, 20, 50), [17, 17, 17]);
      expect(await _px(out, 50, 50), [0, 255, 0]);
    });

    test('편집 좌표는 원본 기준: 축소판 미리보기와 원본 저장이 같은 자리를 가린다', () async {
      final src = await _solid(800, 400, (c, s) => c.drawRect(Offset.zero & s, Paint()..color = const Color(0xFFFFFFFF)));
      final e = Edit(size: const Size(800, 400), faces: [FaceRegion(const Rect.fromLTWH(600, 150, 100, 100))])..effect = Effect.fill;
      final small = (await shrink(src, 200))!;
      expect(small.width, 200);
      final rec = ui.PictureRecorder();
      paintComposite(Canvas(rec), src: small, fx: null, edit: e, scale: small.width / e.size.width);
      final prev = await rec.endRecording().toImage(200, 100);
      final full = await renderFull(src, e);
      expect(await _px(prev, 162, 50), [17, 17, 17]);
      expect(await _px(full, 650, 200), [17, 17, 17]);
      expect(await _px(prev, 50, 50), [255, 255, 255]);
    });
  });

  group('저장 파일', () {
    test('원본 크기 JPG, 위치·촬영 정보(EXIF) 없음', () async {
      // EXIF(GPS 포함)가 있는 원본을 만든다
      final base = img.Image(width: 320, height: 240);
      img.fill(base, color: img.ColorRgb8(120, 160, 200));
      base.exif.gpsIfd['GPSLatitude'] = img.IfdValueRational(37, 1);
      base.exif.imageIfd['Make'] = img.IfdValueAscii('TestPhone');
      final withExif = img.encodeJpg(base);
      expect(hasExif(withExif), isTrue);

      final out = await (() async {
        final p = await Photo.load(withExif);
        final e = Edit(size: p.size, faces: [FaceRegion(const Rect.fromLTWH(100, 60, 80, 90))]);
        return exportJpg(p, e);
      })();
      final dec = img.decodeJpg(out)!;
      expect(dec.width, 320);
      expect(dec.height, 240);
      expect(hasExif(out), isFalse);
    });

    test('4096px 넘는 사진은 긴 변 4096으로 줄이고, 얼굴 좌표 기준 크기는 원본으로 남긴다', () async {
      final big = img.Image(width: 5000, height: 2000);
      final p = await Photo.load(Uint8List.fromList(img.encodeJpg(big, quality: 50)));
      expect(p.full.width, 4096);
      expect(p.source.width, 5000);
      expect(p.preview.width, 1600);
    });

    test('시험 사진 읽기', () async {
      final p = await Photo.load(File('test/fixtures/group.jpg').readAsBytesSync());
      expect(p.size, const Size(1536, 1024));
    });
  });
}
