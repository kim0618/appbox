import 'package:flutter/material.dart';

import '../core/specs.dart';
import '../theme.dart';
import 'widgets.dart';

/// 규격 안내(근거 문서 원문에서 옮긴 것만).
class GuidePage extends StatelessWidget {
  const GuidePage({super.key, required this.spec});
  final PhotoSpec spec;

  @override
  Widget build(BuildContext context) => Scaffold(
        body: SafeArea(
          child: Column(children: [
            Bar(title: '${spec.name} 사진 규격'),
            Expanded(
              child: ListView(padding: const EdgeInsets.fromLTRB(16, 16, 16, 24), children: [
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(color: C.white, borderRadius: BorderRadius.circular(16)),
                  child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    SamplePhoto(spec: spec, height: 190, lines: true),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        _Spec('크기', spec.sizeLabel),
                        _Spec('머리 길이', spec.headLabel, note: '정수리~턱, 파란 점선'),
                        _Spec('정수리 위', '약 ${spec.crownTopMm.round()} mm'),
                        _Spec('온라인 파일', '${spec.outW}×${spec.outH} px'),
                      ]),
                    ),
                  ]),
                ),
                const SizedBox(height: 6),
                const Text('예시 사진은 실제 인물이 아닌 가상 인물이에요', style: TextStyle(fontSize: 11.5, color: C.muted)),
                const SizedBox(height: 24),
                const SectionHead('꼭 지킬 것'),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  decoration: BoxDecoration(color: C.white, borderRadius: BorderRadius.circular(14)),
                  child: Column(children: [
                    for (var i = 0; i < spec.rules.length; i++) _Rule(spec.rules[i], last: i == spec.rules.length - 1),
                  ]),
                ),
                if (spec.banned.isNotEmpty) ...[
                  const SizedBox(height: 20),
                  const SectionHead('안 되는 사진'),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    decoration: BoxDecoration(color: C.white, borderRadius: BorderRadius.circular(14)),
                    child: Column(children: [
                      for (var i = 0; i < spec.banned.length; i++) _Rule(spec.banned[i], bad: true, last: i == spec.banned.length - 1),
                    ]),
                  ),
                ],
                const SizedBox(height: 20),
                const Divider(color: C.line, height: 1),
                const SizedBox(height: 12),
                Text('출처: ${spec.source}', style: const TextStyle(fontSize: 12.5, color: C.muted, height: 1.5)),
                const SizedBox(height: 4),
                const Text('이 앱은 촬영과 자르기만 돕고, 배경을 지우거나 얼굴을 보정하지 않아요. 최종 판단은 접수 기관이 해요.',
                    style: TextStyle(fontSize: 12.5, color: C.muted, height: 1.5)),
              ]),
            ),
          ]),
        ),
      );
}

class _Rule extends StatelessWidget {
  const _Rule(this.text, {this.bad = false, this.last = false});
  final String text;
  final bool bad, last;
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: BoxDecoration(border: last ? null : const Border(bottom: BorderSide(color: C.rowLine))),
        child: Row(children: [
          Icon(bad ? Icons.close_rounded : Icons.check_rounded, size: 18, color: bad ? C.red : C.green),
          const SizedBox(width: 12),
          Expanded(child: Text(text, style: const TextStyle(fontSize: 14.5, letterSpacing: -.3))),
        ]),
      );
}

class _Spec extends StatelessWidget {
  const _Spec(this.k, this.v, {this.note});
  final String k, v;
  final String? note;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(k, style: const TextStyle(fontSize: 12, color: C.muted)),
          const SizedBox(height: 1),
          Text(v, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600, height: 1.35, fontFeatures: tabular)),
          if (note != null) Text(note!, style: const TextStyle(fontSize: 11.5, color: C.blue)),
        ]),
      );
}
