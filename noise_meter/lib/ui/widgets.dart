import 'package:flutter/material.dart';

import '../theme.dart';

class AppHeader extends StatelessWidget {
  const AppHeader({super.key, required this.title, this.leading, this.trailing, this.subtitle});
  final String title;
  final String? subtitle;
  final Widget? leading;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 56,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: C.line))),
      child: Row(children: [
        if (leading != null) ...[leading!, const SizedBox(width: 10)],
        Expanded(
          child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w700, letterSpacing: -.8)),
            if (subtitle != null) Text(subtitle!, style: const TextStyle(fontSize: 12, color: C.muted, fontFeatures: tabular)),
          ]),
        ),
        ?trailing,
      ]),
    );
  }
}

class HeaderIcon extends StatelessWidget {
  const HeaderIcon({super.key, required this.icon, required this.onTap});
  final IconData icon;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) =>
      IconButton(onPressed: onTap, icon: Icon(icon, color: C.sub, size: 22), splashRadius: 20);
}

/// 큰 카드(측정 계기판처럼 위가 살짝 밝은 판).
class HeroCard extends StatelessWidget {
  const HeroCard({super.key, required this.child, this.padding = const EdgeInsets.fromLTRB(14, 12, 14, 12)});
  final Widget child;
  final EdgeInsets padding;
  @override
  Widget build(BuildContext context) => Container(
        padding: padding,
        decoration: BoxDecoration(
          gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [C.heroTop, C.heroBottom], stops: [0, .72]),
          border: Border.all(color: C.cardBorder),
          borderRadius: BorderRadius.circular(20),
        ),
        child: child,
      );
}

class PlainCard extends StatelessWidget {
  const PlainCard({super.key, required this.child, this.padding = const EdgeInsets.fromLTRB(14, 12, 14, 10), this.onTap});
  final Widget child;
  final EdgeInsets padding;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) => Material(
        color: C.card,
        shape: RoundedRectangleBorder(side: const BorderSide(color: C.cardBorder), borderRadius: BorderRadius.circular(20)),
        clipBehavior: Clip.antiAlias,
        child: InkWell(onTap: onTap, child: Padding(padding: padding, child: child)),
      );
}

class CardTitle extends StatelessWidget {
  const CardTitle(this.title, {super.key, this.trailing, this.icon});
  final String title;
  final Widget? trailing;
  final IconData? icon;
  @override
  Widget build(BuildContext context) => Row(children: [
        if (icon != null) ...[Icon(icon, size: 15, color: C.amber), const SizedBox(width: 6)],
        Text(title, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, letterSpacing: -.7)),
        const Spacer(),
        ?trailing,
      ]);
}

class SmallNote extends StatelessWidget {
  const SmallNote(this.text, {super.key});
  final String text;
  @override
  Widget build(BuildContext context) => Text(text, style: const TextStyle(fontSize: 11, color: C.muted));
}

class LiveDot extends StatelessWidget {
  const LiveDot({super.key});
  @override
  Widget build(BuildContext context) => Row(mainAxisSize: MainAxisSize.min, children: [
        Container(width: 6, height: 6, decoration: const BoxDecoration(color: C.teal, shape: BoxShape.circle)),
        const SizedBox(width: 6),
        const Text('실시간', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: C.teal)),
      ]);
}

class StatItem {
  const StatItem(this.label, this.value, this.unit, this.icon, this.color);
  final String label, value, unit;
  final IconData icon;
  final Color color;
}

/// 최소·평균·최대 같은 숫자 3칸.
class StatRow extends StatelessWidget {
  const StatRow(this.items, {super.key, this.big = 22});
  final List<StatItem> items;
  final double big;
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(vertical: 8),
        decoration: BoxDecoration(color: C.inset, borderRadius: BorderRadius.circular(12), border: Border.all(color: C.insetBorder)),
        child: IntrinsicHeight(
          child: Row(children: [
            for (var k = 0; k < items.length; k++) ...[
              if (k > 0) const VerticalDivider(width: 1, color: C.divider),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [
                      Icon(items[k].icon, size: 13, color: items[k].color),
                      const SizedBox(width: 4),
                      Text(items[k].label, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: C.sub)),
                    ]),
                    Row(crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
                      Text(items[k].value,
                          style: TextStyle(fontSize: big, fontWeight: FontWeight.w700, letterSpacing: -1.2, fontFeatures: tabular)),
                      const SizedBox(width: 3),
                      Text(items[k].unit, style: const TextStyle(fontSize: 11, color: C.muted)),
                    ]),
                  ]),
                ),
              ),
            ],
          ]),
        ),
      );
}

/// 앰버 주 버튼(디자인의 빗금 장식 포함).
class PrimaryButton extends StatelessWidget {
  const PrimaryButton({super.key, required this.label, required this.icon, required this.onTap, this.dim = false, this.height = 50});
  final String label;
  final IconData icon;
  final VoidCallback? onTap;
  final bool dim;
  final double height;

  @override
  Widget build(BuildContext context) {
    final fg = dim ? C.amber : C.onAmber;
    final small = height < 46; // 상세 화면처럼 보조 위치에 쓸 때
    return SizedBox(
      width: double.infinity,
      height: height,
      child: Material(
        shape: RoundedRectangleBorder(
          side: BorderSide(color: dim ? C.chipBorder : C.amberBorder),
          borderRadius: BorderRadius.circular(height < 46 ? 12 : 14),
        ),
        clipBehavior: Clip.antiAlias,
        child: Ink(
          decoration: BoxDecoration(
            gradient: dim ? null : const LinearGradient(colors: [C.amberHi, C.amberLo]),
            color: dim ? C.chipBg : null,
          ),
          child: InkWell(
            onTap: onTap,
            child: Stack(alignment: Alignment.center, children: [
              if (!small) Positioned(left: 16, child: _Hatch(color: fg)),
              if (!small) Positioned(right: 16, child: _Hatch(color: fg)),
              Row(mainAxisSize: MainAxisSize.min, children: [
                Icon(icon, color: fg, size: small ? 18 : 20),
                SizedBox(width: small ? 7 : 9),
                Text(label, style: TextStyle(color: fg, fontSize: small ? 15 : 17, fontWeight: FontWeight.w700, letterSpacing: small ? -.5 : -.8)),
              ]),
            ]),
          ),
        ),
      ),
    );
  }
}

class _Hatch extends StatelessWidget {
  const _Hatch({required this.color});
  final Color color;
  @override
  Widget build(BuildContext context) => CustomPaint(size: const Size(23, 14), painter: _HatchPainter(color.withValues(alpha: .18)));
}

class _HatchPainter extends CustomPainter {
  _HatchPainter(this.c);
  final Color c;
  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = c
      ..strokeWidth = 2;
    for (var x = 0.0; x < size.width; x += 5) {
      canvas.drawLine(Offset(x, size.height), Offset(x + 5, 0), p);
    }
  }

  @override
  bool shouldRepaint(_HatchPainter o) => false;
}

/// 청록 테두리 보조 버튼.
class SecondaryButton extends StatelessWidget {
  const SecondaryButton({super.key, required this.label, required this.icon, required this.onTap, this.height = 50});
  final String label;
  final IconData icon;
  final VoidCallback? onTap;
  final double height;
  @override
  Widget build(BuildContext context) => SizedBox(
        height: height,
        child: OutlinedButton.icon(
          onPressed: onTap,
          icon: Icon(icon, size: height < 46 ? 17 : 19, color: C.teal),
          label: Text(label, style: TextStyle(color: C.teal, fontSize: height < 46 ? 15 : 17, fontWeight: FontWeight.w700)),
          style: OutlinedButton.styleFrom(
            backgroundColor: C.tealBg,
            side: const BorderSide(color: Color(0xFF2E5C57)),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(height < 46 ? 12 : 14)),
            padding: const EdgeInsets.symmetric(horizontal: 18),
          ),
        ),
      );
}

String two(int n) => n.toString().padLeft(2, '0');
String hm(DateTime t) => '${two(t.hour)}:${two(t.minute)}';
const _wd = ['월', '화', '수', '목', '금', '토', '일'];
String dateLabel(DateTime t) => '${t.month}월 ${t.day}일 (${_wd[t.weekday - 1]})';
String durationLabel(Duration d) {
  final h = d.inHours, m = d.inMinutes % 60;
  if (h == 0) return m == 0 ? '${d.inSeconds}초' : '$m분';
  return m == 0 ? '$h시간' : '$h시간 $m분';
}
