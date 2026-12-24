import 'package:flutter/material.dart';

/// 확정 디자인(design/screens/*.html) 값. 앰버 = 주인공, 청록 = 보조 포인트.
class C {
  C._();
  static const bg = Color(0xFF111418);
  static const line = Color(0xFF2F3538);
  static const cardBorder = Color(0xFF3A4044);
  static const heroTop = Color(0xFF292E32);
  static const heroBottom = Color(0xFF1D2125);
  static const card = Color(0xFF1A1E22);
  static const inset = Color(0xFF161A1D);
  static const insetBorder = Color(0xFF343A3D);
  static const divider = Color(0xFF383D3E);
  static const nav = Color(0xFF171B1E);
  static const navBorder = Color(0xFF363C40);

  static const text = Color(0xFFF6F6EE);
  static const sub = Color(0xFFC6C9C3);
  static const muted = Color(0xFF9EA6A6);
  static const faint = Color(0xFF6E7676);

  static const amber = Color(0xFFFFBF52);
  static const amberHi = Color(0xFFFFD06B);
  static const amberLo = Color(0xFFFFB73F);
  static const amberBorder = Color(0xFFF9CC7B);
  static const onAmber = Color(0xFF261E10);
  static const chipBg = Color(0xFF332C22);
  static const chipBorder = Color(0xFF625034);
  static const segOff = Color(0xFF3B4146);

  /// 보조 포인트: 실시간 점, 기준선, 최소값, 켜진 스위치, 보조 버튼.
  static const teal = Color(0xFF56D4C6);
  static const tealBg = Color(0xFF173533);

  static const minIcon = teal;
  static const avgIcon = Color(0xFFE6C577);
  static const maxIcon = Color(0xFFEE9977);
  static const rec = Color(0xFFFF5A4E);
}

ThemeData buildTheme() {
  final base = ThemeData(brightness: Brightness.dark, useMaterial3: true);
  return base.copyWith(
    scaffoldBackgroundColor: C.bg,
    colorScheme: base.colorScheme.copyWith(primary: C.amber, secondary: C.teal, surface: C.bg),
    textTheme: base.textTheme.apply(bodyColor: C.text, displayColor: C.text),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? C.bg : C.sub),
      trackColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? C.teal : C.segOff),
      trackOutlineColor: WidgetStateProperty.all(Colors.transparent),
    ),
    splashFactory: InkSparkle.splashFactory,
  );
}

const tabular = [FontFeature.tabularFigures()];

/// 직접 그리는 글자(CustomPainter)는 테마 글꼴을 못 받으므로 명시한다.
const kFont = 'Roboto';
