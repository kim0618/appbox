import 'package:flutter/material.dart';

/// 색. 카메라 화면은 어두운 바탕, 나머지는 밝은 바탕. 포인트는 주홍 하나.
class C {
  static const cam = Color(0xFF0E0F11);
  static const camBar = Color(0xFF16181B);
  static const camLine = Color(0xFF2A2D31);
  static const camText = Color(0xFFF2F2F2);
  static const camMuted = Color(0xFF9A9EA4);

  static const bg = Color(0xFFF6F6F4);
  static const card = Colors.white;
  static const ink = Color(0xFF17181A);
  static const muted = Color(0xFF6F7378);
  static const line = Color(0xFFE4E4E0);

  static const accent = Color(0xFFF26B3A);
  static const accentDark = Color(0xFFD9541F);
  static const accentPale = Color(0xFFFDEDE6);
  static const ok = Color(0xFF2F9E5B);
  static const warn = Color(0xFFC77A12);
}

ThemeData buildTheme() {
  final base = ThemeData(
    useMaterial3: true,
    colorScheme: ColorScheme.fromSeed(seedColor: C.accent, primary: C.accent, surface: C.bg),
    scaffoldBackgroundColor: C.bg,
    fontFamily: 'Roboto',
  );
  return base.copyWith(
    textTheme: base.textTheme.apply(bodyColor: C.ink, displayColor: C.ink),
    dividerColor: C.line,
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith((s) => Colors.white),
      trackColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? C.accent : const Color(0xFFD5D5D1)),
      trackOutlineColor: WidgetStateProperty.all(Colors.transparent),
    ),
    snackBarTheme: const SnackBarThemeData(behavior: SnackBarBehavior.floating, backgroundColor: Color(0xFF26282B)),
    dialogTheme: const DialogThemeData(backgroundColor: Colors.white, surfaceTintColor: Colors.transparent),
    bottomSheetTheme: const BottomSheetThemeData(backgroundColor: Colors.white, surfaceTintColor: Colors.transparent),
  );
}

/// 밝은 화면 공통 제목줄.
class TopBar extends StatelessWidget implements PreferredSizeWidget {
  const TopBar(this.title, {super.key, this.actions = const []});
  final String title;
  final List<Widget> actions;
  @override
  Size get preferredSize => const Size.fromHeight(54);
  @override
  Widget build(BuildContext context) => AppBar(
        toolbarHeight: 54,
        backgroundColor: C.bg,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        titleSpacing: 0,
        title: Text(title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: C.ink)),
        actions: [...actions, const SizedBox(width: 6)],
      );
}

/// 흰 카드 묶음.
class Group extends StatelessWidget {
  const Group({super.key, required this.children, this.title});
  final String? title;
  final List<Widget> children;
  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        if (title != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 18, 4, 8),
            child: Text(title!, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: C.muted)),
          ),
        Container(
          decoration: BoxDecoration(color: C.card, borderRadius: BorderRadius.circular(14), border: Border.all(color: C.line)),
          child: Column(children: [
            for (var i = 0; i < children.length; i++) ...[
              if (i > 0) const Divider(height: 1, thickness: 1, indent: 16, color: C.line),
              children[i],
            ],
          ]),
        ),
      ]);
}

/// 주홍 큰 버튼.
class MainButton extends StatelessWidget {
  const MainButton(this.label, {super.key, required this.onTap, this.icon});
  final String label;
  final IconData? icon;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) => SizedBox(
        height: 50,
        width: double.infinity,
        child: FilledButton.icon(
          onPressed: onTap,
          icon: icon == null ? const SizedBox.shrink() : Icon(icon, size: 20),
          label: Text(label, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
          style: FilledButton.styleFrom(backgroundColor: C.accent, foregroundColor: Colors.white, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
        ),
      );
}

void toast(BuildContext context, String msg) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(msg, style: const TextStyle(fontSize: 14)), duration: const Duration(seconds: 2)));
}
