import 'package:flutter/material.dart';

/// 색. 사진 편집기라 앱 전체를 어두운 바탕으로, 포인트는 보라 하나.
class C {
  static const bg = Color(0xFF111215);
  static const panel = Color(0xFF1A1B20);
  static const card = Color(0xFF202228);
  static const line = Color(0xFF2C2E35);
  static const text = Color(0xFFF2F2F4);
  static const muted = Color(0xFF9597A1);
  static const faint = Color(0xFF5F616B);

  static const accent = Color(0xFF8B7BFF);
  static const accentDim = Color(0xFF2E2A52);
  static const ok = Color(0xFF4CC38A);
}

ThemeData buildTheme() {
  final base = ThemeData(
    useMaterial3: true,
    brightness: Brightness.dark,
    colorScheme: ColorScheme.fromSeed(seedColor: C.accent, brightness: Brightness.dark, primary: C.accent, surface: C.bg),
    scaffoldBackgroundColor: C.bg,
    fontFamily: 'Roboto',
  );
  return base.copyWith(
    textTheme: base.textTheme.apply(bodyColor: C.text, displayColor: C.text),
    dividerColor: C.line,
    sliderTheme: const SliderThemeData(
      activeTrackColor: C.accent,
      inactiveTrackColor: C.line,
      thumbColor: Colors.white,
      overlayShape: RoundSliderOverlayShape(overlayRadius: 16),
      thumbShape: RoundSliderThumbShape(enabledThumbRadius: 9),
      trackHeight: 3,
      showValueIndicator: ShowValueIndicator.never,
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.all(Colors.white),
      trackColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? C.accent : C.line),
      trackOutlineColor: WidgetStateProperty.all(Colors.transparent),
    ),
    snackBarTheme: const SnackBarThemeData(behavior: SnackBarBehavior.floating, backgroundColor: Color(0xFF2A2C33), contentTextStyle: TextStyle(color: C.text)),
    dialogTheme: const DialogThemeData(backgroundColor: C.panel, surfaceTintColor: Colors.transparent),
  );
}

/// 보라 알약 버튼(주 동작).
class PillButton extends StatelessWidget {
  const PillButton(this.label, {super.key, required this.onTap, this.icon, this.height = 50, this.filled = true});
  final String label;
  final IconData? icon;
  final VoidCallback? onTap;
  final double height;
  final bool filled;
  @override
  Widget build(BuildContext context) => Material(
        color: filled ? (onTap == null ? C.line : C.accent) : C.card,
        shape: const StadiumBorder(),
        child: InkWell(
          customBorder: const StadiumBorder(),
          onTap: onTap,
          child: SizedBox(
            height: height,
            child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              if (icon != null) ...[Icon(icon, size: 19, color: filled ? Colors.white : C.text), const SizedBox(width: 7)],
              Text(label, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: filled ? Colors.white : C.text)),
            ]),
          ),
        ),
      );
}

/// 여러 개 중 하나 고르기(효과·도구).
class Segments<T> extends StatelessWidget {
  const Segments({super.key, required this.items, required this.value, required this.onChanged, this.height = 38});
  final List<(T, String, IconData?)> items;
  final T value;
  final ValueChanged<T> onChanged;
  final double height;
  @override
  Widget build(BuildContext context) => Container(
        height: height,
        padding: const EdgeInsets.all(3),
        decoration: BoxDecoration(color: C.bg, borderRadius: BorderRadius.circular(height / 2), border: Border.all(color: C.line)),
        child: Row(children: [
          for (final (v, label, icon) in items)
            Expanded(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => onChanged(v),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 150),
                  decoration: BoxDecoration(color: v == value ? C.accent : Colors.transparent, borderRadius: BorderRadius.circular(height / 2)),
                  child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                    if (icon != null) ...[Icon(icon, size: 16, color: v == value ? Colors.white : C.muted), const SizedBox(width: 5)],
                    Text(label, style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, color: v == value ? Colors.white : C.muted)),
                  ]),
                ),
              ),
            ),
        ]),
      );
}
