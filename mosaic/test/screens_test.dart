// 화면 캡처용 테스트: flutter test --update-goldens test/screens_test.dart
// 결과는 test/goldens/*.png (412x915, 2배율). 에뮬레이터 없이 화면 확인.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:app_core/app_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mosaic/core/mask.dart';
import 'package:mosaic/core/photo.dart';
import 'package:mosaic/core/store.dart';
import 'package:mosaic/theme.dart';
import 'package:mosaic/ui/done_page.dart';
import 'package:mosaic/ui/editor_page.dart';
import 'package:mosaic/ui/home_page.dart';
import 'package:mosaic/ui/settings_page.dart';

Future<void> _font(String family, List<String> paths) async {
  final l = FontLoader(family);
  for (final p in paths) {
    l.addFont(Future.value(ByteData.sublistView(File(p).readAsBytesSync())));
  }
  await l.load();
}

Widget app(Widget child) => MaterialApp(debugShowCheckedModeBanner: false, theme: buildTheme(), home: child);

Future<void> shot(WidgetTester t, Widget w, String name, {int settle = 4, bool short = false}) async {
  t.view.physicalSize = short ? const Size(720, 1440) : const Size(824, 1830);
  t.view.devicePixelRatio = 2;
  await t.pumpWidget(app(w));
  for (var i = 0; i < settle; i++) {
    await t.runAsync(() => Future.delayed(const Duration(milliseconds: 200)));
    await t.pump(const Duration(milliseconds: 50));
  }
  await t.pump(const Duration(milliseconds: 300));
  await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/$name.png'));
  await t.pumpWidget(const SizedBox());
  await t.pump(const Duration(seconds: 1));
}

// 시험 사진(코덱스로 만든 가상 인물, 실존 인물 아님) 얼굴 자리
// group.jpg 1536x1024: 카페 친구 4명
const groupFaces = [
  Rect.fromLTRB(118, 215, 440, 560),
  Rect.fromLTRB(545, 290, 735, 490),
  Rect.fromLTRB(862, 245, 1058, 440),
  Rect.fromLTRB(1165, 375, 1440, 650),
];
// street.jpg 1086x1448: 셀카 찍는 사람 + 뒤에 지나가는 3명
const streetFaces = [
  Rect.fromLTRB(300, 260, 720, 690),
  Rect.fromLTRB(60, 100, 175, 215),
  Rect.fromLTRB(735, 175, 815, 265),
  Rect.fromLTRB(950, 110, 1050, 220),
];

late Directory dir;
late Photo group;
late Photo street;

void main() {
  setUpAll(() async {
    final home = Platform.environment['HOME'];
    final fonts = '$home/.local/share/fonts';
    await _font('Roboto', ['$fonts/NotoSansKR-Regular.ttf', '$fonts/gfonts/NotoSansKR-Bold.ttf']);
    await _font('MaterialIcons', ['$home/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf']);
    AppInfo.appName = '모자이크';
    AppInfo.version = '1.0.0';
    dir = Directory.systemTemp.createTempSync('mosaic');
    Store.debugSet('${dir.path}/saved');
  });

  testWidgets('00 준비', (t) async {
    await t.runAsync(() async {
      group = await Photo.load(File('test/fixtures/group.jpg').readAsBytesSync());
      street = await Photo.load(File('test/fixtures/street.jpg').readAsBytesSync());
    });
  });

  testWidgets('01 home 비어 있음', (t) async {
    await shot(t, const HomePage(), '01_home_empty');
  });

  testWidgets('02 editor 얼굴', (t) async {
    await shot(
      t,
      EditorPage(path: '', debugPhoto: street, debugFaces: streetFaces, debugSetup: (s) => s.edit!.faces[0].on = false), // 내 얼굴은 남기고 뒤 사람만
      '02_editor_faces',
      settle: 8,
    );
  });

  testWidgets('03 editor 칠하기·블러', (t) async {
    await shot(
      t,
      EditorPage(
        path: '',
        debugPhoto: group,
        debugFaces: groupFaces,
        debugSetup: (s) {
          final e = s.edit!;
          e.effect = Effect.blur;
          e.level = 4;
          for (final f in e.faces) {
            f.on = false;
          }
          e.faces[0].on = true;
          // 셋째 사람 눈을 손으로 칠한 선
          e.strokes.add(Stroke(width: 75, points: [for (var x = 870.0; x <= 1050; x += 15) Offset(x, 300 + (x - 870) * 0.01)]));
          s.tool = Tool.brush;
        },
      ),
      '03_editor_brush',
      settle: 10,
    );
  });

  testWidgets('04 저장(실제 합성) → 완료 화면', (t) async {
    late File f;
    await t.runAsync(() async {
      final e = Edit(size: group.size, faces: [for (final r in groupFaces) FaceRegion(r)]);
      final jpg = await exportJpg(group, e);
      (f, _) = await Store.save(jpg);
    });
    await shot(t, DonePage(file: f), '04_done', settle: 6);
  });

  testWidgets('05 home 최근 저장', (t) async {
    await t.runAsync(() async {
      final e = Edit(size: group.size, faces: [for (final r in groupFaces) FaceRegion(r)])..effect = Effect.blur;
      await Store.save(await exportJpg(group, e));
      final e2 = Edit(size: street.size, faces: [for (final r in streetFaces.skip(1)) FaceRegion(r)]);
      await Future.delayed(const Duration(milliseconds: 5));
      await Store.save(await exportJpg(street, e2));
      final e3 = Edit(size: group.size, faces: [for (final r in groupFaces.take(2)) FaceRegion(r)])..effect = Effect.fill;
      await Future.delayed(const Duration(milliseconds: 5));
      await Store.save(await exportJpg(group, e3));
    });
    await shot(t, const HomePage(), '05_home_recent', settle: 6);
  });

  testWidgets('06 settings', (t) async {
    await shot(t, const SettingsPage(), '06_settings');
  });

  testWidgets('07 editor 짧은 화면(360x720)', (t) async {
    await shot(t, EditorPage(path: '', debugPhoto: street, debugFaces: streetFaces), '07_editor_short', settle: 8, short: true);
  });

  tearDownAll(() {
    ui.PlatformDispatcher.instance.onError = null;
  });
}
