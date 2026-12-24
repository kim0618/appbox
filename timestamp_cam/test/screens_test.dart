// 화면 캡처용 테스트: flutter test --update-goldens test/screens_test.dart
// 결과는 test/goldens/*.png (412x915, 2배율). 에뮬레이터 없이 화면 확인.
import 'dart:io';

import 'package:app_core/app_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:timestampcam/core/compose.dart';
import 'package:timestampcam/core/location.dart';
import 'package:timestampcam/core/stamp.dart';
import 'package:timestampcam/core/store.dart';
import 'package:timestampcam/theme.dart';
import 'package:timestampcam/ui/camera_page.dart';
import 'package:timestampcam/ui/gallery_page.dart';
import 'package:timestampcam/ui/import_page.dart';
import 'package:timestampcam/ui/photo_page.dart';
import 'package:timestampcam/ui/settings_page.dart';
import 'package:timestampcam/ui/stamp_page.dart';

Future<void> _font(String family, List<String> paths) async {
  final l = FontLoader(family);
  for (final p in paths) {
    l.addFont(Future.value(ByteData.sublistView(File(p).readAsBytesSync())));
  }
  await l.load();
}

Widget app(Widget child) => MaterialApp(debugShowCheckedModeBanner: false, theme: buildTheme(), home: child);

Future<void> shot(WidgetTester t, Widget w, String name, {bool waitFiles = false, bool short = false}) async {
  t.view.physicalSize = short ? const Size(720, 1440) : const Size(824, 1830);
  t.view.devicePixelRatio = 2;
  await t.pumpWidget(app(w));
  await t.pump(const Duration(milliseconds: 100));
  if (waitFiles) {
    for (var i = 0; i < 8; i++) {
      await t.runAsync(() => Future.delayed(const Duration(milliseconds: 250)));
      await t.pump(const Duration(milliseconds: 50));
    }
  }
  await t.pump(const Duration(milliseconds: 300));
  await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/$name.png'));
  await t.pumpWidget(const SizedBox());
  await t.pump(const Duration(seconds: 1));
}

const addr = '대한민국 서울특별시 마포구 월드컵북로 396';
final now = DateTime(2026, 12, 23, 12, 40, 15);
final meal = FileImage(File('test/fixtures/meal.jpg'));
final site = FileImage(File('test/fixtures/site.jpg'));
late Directory dir;

void main() {
  setUpAll(() async {
    final home = Platform.environment['HOME'];
    final fonts = '$home/.local/share/fonts';
    await _font('Roboto', ['$fonts/NotoSansKR-Regular.ttf', '$fonts/gfonts/NotoSansKR-Bold.ttf']);
    await _font('MaterialIcons', ['$home/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf']);
    AppInfo.appName = '타임스탬프 카메라';
    AppInfo.version = '1.0.0';
    Loc.instance.debugSet(LocState.ready, address: addr, accuracy: 8, lat: 37.56664, lon: 126.89780);
    dir = Directory.systemTemp.createTempSync('tscam');
    Directory('${dir.path}/photos').createSync();
    Directory('${dir.path}/raw').createSync();
    Store.debugSet(dir.path, []);
  });

  setUp(() {
    Store.prefs.options = const StampOptions();
    Store.prefs.memo = '';
  });

  // 기록 화면용: 실제 합성 순서로 스탬프 사진을 만든다
  testWidgets('00 준비', (t) async {
    final jobs = [
      ('meal', DateTime(2026, 12, 23, 12, 40), '점심 식단', const StampOptions()),
      ('site', DateTime(2026, 12, 23, 10, 12), '거실 미장 끝', const StampOptions(style: StampStyle.table)),
      ('site', DateTime(2026, 12, 22, 17, 5), '101동 1203호', const StampOptions(style: StampStyle.band)),
      ('meal', DateTime(2026, 12, 22, 7, 58), '아침', const StampOptions()),
    ];
    final list = <Shot>[];
    for (var i = 0; i < jobs.length; i++) {
      final j = jobs[i];
      final bytes = File('test/fixtures/${j.$1}.jpg').readAsBytesSync();
      final out = await t.runAsync(() => stampPhoto(bytes, StampContent(time: j.$2, address: addr, memo: j.$3), j.$4));
      final s = Shot(id: 's$i', time: j.$2, address: addr, memo: j.$3, done: true, inGallery: i != 1);
      File('${dir.path}/photos/s$i.jpg').writeAsBytesSync(out!);
      list.add(s);
    }
    Store.debugSet(dir.path, list);
    File('${dir.path}/stamped_meal.jpg').writeAsBytesSync(File('${dir.path}/photos/s0.jpg').readAsBytesSync());
  });

  testWidgets('01 camera 기본', (t) async {
    Store.prefs.memo = '점심 식단';
    await shot(t, CameraPage(debugBackground: meal, debugNow: now), '01_camera', waitFiles: true);
  });

  testWidgets('01 camera 띠', (t) async {
    Store.prefs.options = const StampOptions(style: StampStyle.band, seconds: true);
    Store.prefs.memo = '거실 미장 끝';
    await shot(t, CameraPage(debugBackground: site, debugNow: now), '01_camera_band', waitFiles: true);
  });

  testWidgets('01 camera 기록표', (t) async {
    Store.prefs.options = const StampOptions(style: StampStyle.table, coords: true);
    Store.prefs.memo = '101동 1203호 미장 완료';
    await shot(t, CameraPage(debugBackground: site, debugNow: now), '01_camera_table', waitFiles: true);
  });

  testWidgets('01 camera 짧은 화면(360x720)', (t) async {
    Store.prefs.memo = '점심 식단';
    await shot(t, CameraPage(debugBackground: meal, debugNow: now), '01_camera_short', waitFiles: true, short: true);
  });

  testWidgets('02 stamp', (t) async {
    Store.prefs.memo = '점심 식단';
    await shot(t, StampPage(debugBackground: meal, debugNow: now), '02_stamp', waitFiles: true);
  });

  testWidgets('02 stamp 처음 설치(찍은 사진 없음)', (t) async {
    final saved = Store.shots.value;
    Store.debugSet(dir.path, []);
    await shot(t, StampPage(debugNow: now), '02_stamp_first', waitFiles: true);
    Store.debugSet(dir.path, saved);
  });

  testWidgets('03 gallery', (t) async {
    await shot(t, const GalleryPage(), '03_gallery', waitFiles: true);
  });

  testWidgets('04 photo', (t) async {
    await shot(t, const PhotoPage(start: 0), '04_photo', waitFiles: true);
  });

  testWidgets('05 import', (t) async {
    Store.prefs.memo = '';
    await shot(
      t,
      ImportPage(
        path: 'test/fixtures/meal.jpg',
        debugMeta: PhotoMeta(width: 1086, height: 1448, taken: DateTime(2026, 12, 20, 18, 22)),
        debugAddress: addr,
      ),
      '05_import',
      waitFiles: true,
    );
  });

  testWidgets('06 settings', (t) async {
    await shot(t, const SettingsPage(), '06_settings');
  });
}
