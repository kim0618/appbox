import 'package:flutter/material.dart';

/// 디자인 값(design/screens/tokens.md).
class C {
  // 12/23 디자인 정리: 베이지 종이 바탕·도면 느낌을 걷고 밝은 회색 바탕 + 흰 카드 + 파랑 하나로.
  static const paper = Color(0xFFF4F5F7); // 바탕
  static const white = Color(0xFFFFFFFF);
  static const ink = Color(0xFF16202C);
  static const muted = Color(0xFF6A737E);
  static const line = Color(0xFFE2E5EA);
  static const rowLine = Color(0xFFEDEFF2);
  static const blue = Color(0xFF2453D6);
  static const paleBlue = Color(0xFFEBF0FD);
  // 상태색은 점검 아이콘·글자에만 쓴다
  static const green = Color(0xFF1F8A5B);
  static const mint = Color(0xFFE7F4ED);
  static const amber = Color(0xFFB4690E);
  static const warm = Color(0xFFFDF3E4);
  static const warmLine = Color(0xFFEBCB9B);
  static const red = Color(0xFFD0453B);
  static const redBg = Color(0xFFFCEDEB);
  static const board = Color(0xFFEFF1F4); // 사진 미리보기 판(모눈 없음)
  static const boardGrid = Color(0xFFE2E5EA);
  static const boardLine = Color(0xFFE2E5EA);
  static const cam = Color(0xFF12181F);
  static const camPanel = Color(0xFF161D26);
  static const camMask = Color(0xB30B1118);
  static const camOkText = Color(0xFFB8EBCD);
  static const camOkBg = Color(0xFF1D3A2E);
  static const camWarnText = Color(0xFFFFD9A8);
  static const camWarnBg = Color(0xFF41321F);
  static const prep = Color(0xFF6A737E);
}

const tabular = [FontFeature.tabularFigures()];

/// 그림(CustomPainter)·버튼 글자에 명시하는 글꼴 이름(기기에선 기본 글꼴과 같고, 한글은 시스템 글꼴로 대체).
const kFont = 'Roboto';

ThemeData buildTheme() {
  final base = ThemeData(
    useMaterial3: true,
    colorScheme: ColorScheme.fromSeed(seedColor: C.blue, primary: C.blue, surface: C.paper, onSurface: C.ink),
    scaffoldBackgroundColor: C.paper,
  );
  return base.copyWith(
    textTheme: base.textTheme.apply(bodyColor: C.ink, displayColor: C.ink),
    splashFactory: InkRipple.splashFactory,
    dialogTheme: const DialogThemeData(
      backgroundColor: C.white,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(16))),
      titleTextStyle: TextStyle(fontFamily: kFont, fontSize: 19, fontWeight: FontWeight.w800, color: C.ink, letterSpacing: -.5),
      contentTextStyle: TextStyle(fontFamily: kFont, fontSize: 15, color: C.ink, height: 1.5),
    ),
    snackBarTheme: const SnackBarThemeData(behavior: SnackBarBehavior.floating, backgroundColor: C.ink),
    checkboxTheme: CheckboxThemeData(
      fillColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? C.blue : C.white),
      side: const BorderSide(color: C.line, width: 1.5),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
    ),
  );
}
