import 'package:app_core/app_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'core/store.dart';
import 'theme.dart';
import 'ui/home_page.dart';

/// 출시 때 애드몹 실제 광고 단위 ID로 바꾼다(지금은 테스트).
const releaseAdIds = AdIds.test;

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(statusBarColor: Colors.transparent, statusBarIconBrightness: Brightness.light, systemNavigationBarColor: C.bg));
  await AppInfo.init(
    appName: '모자이크',
    privacyUrl: '', // TODO 출시 준비 때 노션 개인정보처리방침 주소
    contactEmail: 'tjd6189@gmail.com',
  );
  await Store.init();
  runApp(const MosaicApp());
  AppAds.init(releaseAdIds);
}

class MosaicApp extends StatelessWidget {
  const MosaicApp({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
        title: '모자이크',
        debugShowCheckedModeBanner: false,
        theme: buildTheme(),
        home: const HomePage(),
      );
}
