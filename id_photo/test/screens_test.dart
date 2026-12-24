// 화면 캡처용 테스트: flutter test --update-goldens test/screens_test.dart
// 결과는 test/goldens/*.png (412x915, 2배율). 에뮬레이터 없이 화면 확인.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:app_core/app_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:idphoto/core/geometry.dart';
import 'package:idphoto/core/imaging.dart';
import 'package:idphoto/core/specs.dart';
import 'package:idphoto/core/store.dart';
import 'package:idphoto/theme.dart';
import 'package:idphoto/ui/camera_page.dart';
import 'package:idphoto/ui/check_page.dart';
import 'package:idphoto/ui/guide_page.dart';
import 'package:idphoto/ui/home_page.dart';
import 'package:idphoto/ui/save_page.dart';
import 'package:idphoto/ui/settings_page.dart';


/// 시안용 예시 인물(가상 인물, test/fixtures/sample_portrait.jpg): 정수리 217, 턱 1245
const sampleFace = FaceMeasure(eyeX: 553, eyeY: 731, chinY: 1245, box: Rect.fromLTRB(270, 280, 840, 1250), smiling: .02, leftEyeOpen: .95, rightEyeOpen: .95);

Future<void> _font(String family, List<String> paths) async {
  final l = FontLoader(family);
  for (final p in paths) {
    l.addFont(Future.value(ByteData.sublistView(File(p).readAsBytesSync())));
  }
  await l.load();
}

Widget app(Widget child) => MaterialApp(debugShowCheckedModeBanner: false, theme: buildTheme(), home: child);

Future<void> shot(WidgetTester t, Widget w, String name, {bool waitFiles = false}) async {
  t.view.physicalSize = const Size(824, 1830);
  t.view.devicePixelRatio = 2;
  await t.pumpWidget(app(w));
  await t.pump(const Duration(milliseconds: 100));
  if (waitFiles) {
    // 파일 그림은 실제 시간이 흘러야 읽힌다
    for (var i = 0; i < 6; i++) {
      await t.runAsync(() => Future.delayed(const Duration(milliseconds: 250)));
      await t.pump(const Duration(milliseconds: 50));
    }
  }
  await t.pump(const Duration(milliseconds: 300));
  await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/$name.png'));
  await t.pumpWidget(const SizedBox());
  await t.pump(const Duration(seconds: 1));
}

late Normalized n;
late Uint8List online, sheet;
late List<Saved> recents;

void main() {
  setUpAll(() async {
    final home = Platform.environment['HOME'];
    final fonts = '$home/.local/share/fonts';
    await _font('Roboto', ['$fonts/NotoSansKR-Regular.ttf', '$fonts/gfonts/NotoSansKR-Bold.ttf']);
    await _font('MaterialIcons', ['$home/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf']);
    AppInfo.appName = '증명사진';
    AppInfo.version = '1.0.0';
    n = normalizeJob(File('test/fixtures/sample_portrait.jpg').readAsBytesSync());
    final r = autoCrop(passport, sampleFace, n.size);
    online = exportOnlineJob(ExportJob(n.jpg, r.rect, passport.id));
    sheet = printSheetJob(online);
    final dir = Directory.systemTemp.createTempSync('idphoto');
    final f1 = File('${dir.path}/a.jpg')..writeAsBytesSync(online);
    final rr = autoCrop(resume, sampleFace, n.size);
    final f2 = File('${dir.path}/b.jpg')..writeAsBytesSync(exportOnlineJob(ExportJob(n.jpg, rr.rect, resume.id)));
    recents = [Saved('1', 'passport', DateTime(2026, 12, 22), f1), Saved('2', 'resume', DateTime(2026, 12, 18), f2)];
  });

  testWidgets('01 home', (t) async {
    await shot(t, HomePage(preview: recents), '01_home', waitFiles: true);
  });

  for (final sp in [idCard, license, resume]) {
    testWidgets('01 home ${sp.id}', (t) async {
      await shot(t, HomePage(preview: recents, initialSpec: sp), '01_home_${sp.id}', waitFiles: true);
    });
  }

  testWidgets('02 camera', (t) async {
    // 1080×1920 미리보기(test/fixtures/camera_frame.jpg): 예시 인물이 알맞은 거리에 선 장면
    const f = FaceMeasure(eyeX: 540, eyeY: 789.5, chinY: 1052, box: Rect.fromLTRB(415, 600, 665, 1060), smiling: .02, leftEyeOpen: .95, rightEyeOpen: .95);
    final cr = autoCrop(passport, f, const Size(1080, 1920));
    final live = LiveFrame(size: const Size(1080, 1920), face: f, crop: cr.rect, fits: cr.fits, faceLuma: 160, bgLuma: 240, bgStd: 4);
    await shot(t, CameraPage(spec: passport, debugLive: live, debugBackground: FileImage(File('test/fixtures/camera_frame.jpg'))), '02_camera', waitFiles: true);
  });

  testWidgets('03 check', (t) async {
    final image = (await t.runAsync(() async {
      final c = await ui.instantiateImageCodec(n.jpg, targetHeight: 1000);
      return (await c.getNextFrame()).image;
    }))!;
    final s = Shot(spec: passport, n: n, face: sampleFace, fromCamera: true);
    await shot(t, CheckPage(shot: s, image: image), '03_check');
  });

  testWidgets('04 save', (t) async {
    await shot(t, SavePage(spec: passport, online: online, sheet: sheet), '04_save', waitFiles: true);
  });

  testWidgets('05 guide', (t) async {
    await shot(t, const GuidePage(spec: passport), '05_guide');
  });

  testWidgets('06 settings', (t) async {
    await shot(t, const SettingsPage(), '06_settings');
  });
}
