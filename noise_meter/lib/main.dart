import 'package:app_core/app_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_foreground_task/flutter_foreground_task.dart';

import 'core/recorder.dart';
import 'core/settings.dart';
import 'theme.dart';
import 'ui/home.dart';

/// 출시 전에 애드몹 실제 광고 단위 ID로 바꾼다(디버그 빌드는 항상 테스트 광고).
const releaseAdIds = AdIds.test;

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  FlutterForegroundTask.initCommunicationPort();
  SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  await Settings.i.load();
  await AppInfo.init(
    appName: '소음 측정기',
    privacyUrl: 'https://intelligent-microwave-619.notion.site/4407bad770ff80d9a8a6d81f96458ad4',
    contactEmail: 'tjd6189@gmail.com',
  );
  Recorder.initService();
  await Recorder.i.attach();
  runApp(const NoiseApp());
  AppAds.init(releaseAdIds);
}

class NoiseApp extends StatelessWidget {
  const NoiseApp({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
        title: '소음 측정기',
        debugShowCheckedModeBanner: false,
        theme: buildTheme(),
        home: const WithForegroundTask(child: Home()),
      );
}
