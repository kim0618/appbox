import 'package:app_core/app_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'core/store.dart';
import 'theme.dart';
import 'ui/camera_page.dart';

/// 출시 때 애드몹 실제 광고 단위 ID로 바꾼다(지금은 테스트).
const releaseAdIds = AdIds.test;

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  await AppInfo.init(
    appName: '타임스탬프 카메라',
    privacyUrl: 'https://intelligent-microwave-619.notion.site/4407bad770ff80e98fc5e604f5ccf5d1',
    contactEmail: 'tjd6189@gmail.com',
  );
  await Store.init();
  runApp(const TimestampApp());
  AppAds.init(releaseAdIds);
}

class TimestampApp extends StatelessWidget {
  const TimestampApp({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
        title: '타임스탬프 카메라',
        debugShowCheckedModeBanner: false,
        theme: buildTheme(),
        home: const CameraPage(),
      );
}
