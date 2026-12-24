import 'package:app_core/app_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'theme.dart';
import 'ui/home_page.dart';

/// 출시 때 애드몹 실제 광고 단위 ID로 바꾼다(지금은 테스트).
const releaseAdIds = AdIds.test;

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  await AppInfo.init(
    appName: '증명사진',
    privacyUrl: 'https://intelligent-microwave-619.notion.site/4407bad770ff806985fedc1f7369a477',
    contactEmail: 'tjd6189@gmail.com',
  );
  runApp(const IdPhotoApp());
  AppAds.init(releaseAdIds);
}

class IdPhotoApp extends StatelessWidget {
  const IdPhotoApp({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
        title: '증명사진',
        debugShowCheckedModeBanner: false,
        theme: buildTheme(),
        home: const HomePage(),
      );
}
