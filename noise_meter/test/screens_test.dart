// 화면 캡처용 테스트: flutter test --update-goldens test/screens_test.dart
// 결과는 test/goldens/*.png (412x915, 2배율). 에뮬레이터 없이 화면 확인.
import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:app_core/app_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:noisemeter/core/recorder.dart';
import 'package:noisemeter/core/records.dart';
import 'package:noisemeter/core/settings.dart';
import 'package:noisemeter/theme.dart';
import 'package:noisemeter/ui/detail_page.dart';
import 'package:noisemeter/ui/list_page.dart';
import 'package:noisemeter/ui/measure_page.dart';
import 'package:noisemeter/ui/recording_page.dart';
import 'package:noisemeter/ui/settings_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> _font(String family, List<String> paths) async {
  final l = FontLoader(family);
  for (final p in paths) {
    l.addFont(Future.value(ByteData.sublistView(File(p).readAsBytesSync())));
  }
  await l.load();
}

Session sample(DateTime start, Duration len, int base, List<(int, int, int)> spikes, {String memo = '', int seed = 7}) {
  final r = math.Random(seed);
  final n = len.inSeconds;
  final avg = <int>[], peak = <int>[];
  for (var i = 0; i < n; i++) {
    final v = base + (r.nextDouble() - .5) * 6 + 2 * math.sin(i / 900);
    avg.add(v.round());
    peak.add((v + r.nextDouble() * 3).round());
  }
  for (final (minute, db, sec) in spikes) {
    for (var k = 0; k < sec; k++) {
      final i = minute * 60 + k;
      if (i < n) {
        peak[i] = db - (k % 2);
        avg[i] = db - 6;
      }
    }
  }
  return Session(id: '${start.millisecondsSinceEpoch}', start: start, end: start.add(len), avg: avg, peak: peak, memo: memo);
}

final s1 = sample(DateTime(2026, 12, 22, 23, 10), const Duration(hours: 7, minutes: 32), 37,
    [(10, 56, 1), (81, 60, 1), (120, 56, 2), (168, 63, 4), (183, 66, 2), (184, 68, 3), (210, 59, 2), (232, 57, 2), (270, 58, 2), (295, 57, 1), (338, 58, 1), (370, 61, 1)],
    memo: '위층 쿵쿵, 새벽 2시쯤 심함');
final lists = [
  s1,
  sample(DateTime(2026, 12, 21, 22, 40), const Duration(hours: 7, minutes: 35), 35, [(40, 61, 2), (145, 57, 1), (230, 58, 2), (320, 56, 1), (390, 57, 1)], seed: 3),
  sample(DateTime(2026, 12, 19, 20, 5), const Duration(minutes: 30), 48,
      [(5, 74, 5), (7, 70, 3), (10, 66, 2), (13, 68, 4), (15, 62, 2), (17, 60, 1), (20, 65, 3), (23, 63, 2), (26, 61, 1)],
      memo: '윗집 청소기', seed: 5),
  sample(DateTime(2026, 12, 18, 23, 30), const Duration(hours: 6, minutes: 20), 33, [(90, 55, 1), (225, 56, 1)], seed: 9),
];

Widget app(Widget child) => MaterialApp(debugShowCheckedModeBanner: false, theme: buildTheme(), home: child);

/// [timeDependent]: 실제 시각이 찍히는 화면은 평소엔 그림 비교를 건너뛰고(--update-goldens 때만 캡처) 그리기 오류만 본다.
/// STORE=1이면 스토어 스크린샷용(1080×1920, 9:16)으로 store/raw/에 그린다.
final store = Platform.environment['STORE'] == '1';

Future<void> shot(WidgetTester t, Widget w, String name, {Future<void> Function()? drive, bool timeDependent = false}) async {
  t.view.physicalSize = store ? const Size(1080, 1920) : const Size(824, 1830);
  t.view.devicePixelRatio = store ? 2.625 : 2;
  await t.pumpWidget(app(w));
  await t.pump(const Duration(milliseconds: 100));
  if (drive != null) await drive();
  await t.pump(const Duration(milliseconds: 300));
  if (!timeDependent || autoUpdateGoldenFiles || store) {
    await expectLater(find.byType(MaterialApp), matchesGoldenFile(store ? '../store/raw/$name.png' : 'goldens/$name.png'));
  }
  await t.pumpWidget(const SizedBox());
  await t.pump(const Duration(seconds: 1));
}

void main() {
  setUpAll(() async {
    final home = Platform.environment['HOME'];
    final fonts = '$home/.local/share/fonts';
    await _font('Roboto', ['$fonts/NotoSansKR-Regular.ttf', '$fonts/gfonts/NotoSansKR-Bold.ttf']);
    await _font('MaterialIcons', ['$home/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf']);
    SharedPreferences.setMockInitialValues({'calibration': 2.0, 'loudThreshold': 55});
    await Settings.i.load();
    AppInfo.appName = '소음 측정기';
    AppInfo.version = '1.0.0';
  });

  testWidgets('01 measure', (t) async {
    final c = StreamController<double>();
    final r = math.Random(1);
    await shot(t, Scaffold(body: SafeArea(child: MeasurePage(source: c.stream))), '01_measure', drive: () async {
      for (var k = 0; k < 120; k++) {
        final spike = k > 70 && k < 76 ? 12.0 : 0.0;
        for (var j = 0; j < 3; j++) {
          c.add(46 + (r.nextDouble() - .5) * 8 + spike + (k > 110 ? 5 : 0) + (k < 3 ? -8 : 0));
        }
        await t.pump(const Duration(milliseconds: 250));
      }
    });
    unawaited(c.close());
  });

  testWidgets('02 recording', (t) async {
    final now = DateTime.now();
    final st = now.subtract(const Duration(hours: 2, minutes: 44, seconds: 37));
    Recorder.i.session = sample(st, const Duration(hours: 2, minutes: 44), 37,
        [(20, 60, 1), (55, 57, 2), (80, 58, 1), (100, 59, 2), (120, 61, 1), (140, 63, 2), (158, 68, 3)]);
    Recorder.i.current = 48;
    await shot(t, const RecordingPage(), '02_recording', timeDependent: true);
    Recorder.i.session = null;
  });

  testWidgets('03 list', (t) async {
    await shot(t, Scaffold(body: SafeArea(child: ListPage(preview: lists))), '03_list');
  });

  testWidgets('04 detail', (t) async {
    await shot(t, DetailPage(session: s1), '04_detail');
  });

  testWidgets('05 settings', (t) async {
    await shot(t, const SettingsPage(), '05_settings');
  });
}
