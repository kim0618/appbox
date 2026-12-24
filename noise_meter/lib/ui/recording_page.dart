import 'dart:async';

import 'package:flutter/material.dart';

import '../core/recorder.dart';
import '../core/settings.dart';
import '../theme.dart';
import 'detail_page.dart';
import 'painters.dart';
import 'widgets.dart';

class RecordingPage extends StatefulWidget {
  const RecordingPage({super.key});
  @override
  State<RecordingPage> createState() => _RecordingPageState();
}

class _RecordingPageState extends State<RecordingPage> {
  Timer? _t;

  @override
  void initState() {
    super.initState();
    var n = 0;
    _t = Timer.periodic(const Duration(milliseconds: 500), (_) async {
      if (++n % 10 == 0) {
        final gone = await Recorder.i.checkAlive();
        if (gone != null && mounted) {
          await Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => DetailPage(session: gone)));
          return;
        }
      }
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _t?.cancel();
    super.dispose();
  }

  Future<void> _finish() async {
    final s = await Recorder.i.stop();
    if (!mounted || s == null) return;
    await Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => DetailPage(session: s, justSaved: true)));
  }

  @override
  Widget build(BuildContext context) {
    final s = Recorder.i.session;
    if (s == null) return const Scaffold(backgroundColor: Color(0xFF0B0E11));
    final el = DateTime.now().difference(s.start);
    final th = Settings.i.loudThreshold;
    final loud = s.loudEvents(th);
    final recent = loud.reversed.take(3).toList();
    return PopScope(
      canPop: false,
      child: Scaffold(
        backgroundColor: const Color(0xFF0B0E11),
        body: SafeArea(
          child: Column(children: [
            AppHeader(
              title: '기록 중',
              leading: Container(
                width: 14,
                height: 14,
                decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: C.rec, width: 2)),
                alignment: Alignment.center,
                child: Container(width: 6, height: 6, decoration: const BoxDecoration(color: C.rec, shape: BoxShape.circle)),
              ),
            ),
            Expanded(
              child: ListView(padding: const EdgeInsets.fromLTRB(16, 14, 16, 12), children: [
                HeroCard(
                  child: Column(children: [
                    const SizedBox(height: 6),
                    Text('${two(el.inHours)}:${two(el.inMinutes % 60)}:${two(el.inSeconds % 60)}',
                        style: const TextStyle(fontSize: 50, fontWeight: FontWeight.w700, letterSpacing: -2, height: 1.1, fontFeatures: tabular)),
                    const SizedBox(height: 4),
                    Text('${hm(s.start)} 시작', style: const TextStyle(fontSize: 13, color: C.muted, fontFeatures: tabular)),
                    const Divider(color: C.line, height: 28),
                    Row(children: [
                      const Text('현재 소음', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
                      const Spacer(),
                      const LiveDot(),
                    ]),
                    const SizedBox(height: 10),
                    Row(children: [
                      Expanded(child: SizedBox(height: 20, child: CustomPaint(painter: BarMeterPainter(Recorder.i.current)))),
                      const SizedBox(width: 18),
                      Text(Recorder.i.current.round().toString(),
                          style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w700, fontFeatures: tabular)),
                      const SizedBox(width: 3),
                      const Text('dB', style: TextStyle(fontSize: 13, color: C.muted)),
                    ]),
                  ]),
                ),
                const SizedBox(height: 12),
                PlainCard(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    const CardTitle('이번 기록', trailing: SmallNote('단위 dB')),
                    const SizedBox(height: 6),
                    SizedBox(
                      height: 120,
                      child: CustomPaint(
                        size: Size.infinite,
                        painter: AreaChartPainter(
                          values: s.downsample(90),
                          minY: 30,
                          maxY: 80,
                          ticks: const [40, 55, 70],
                          threshold: th,
                          markLoud: true,
                        ),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Row(children: [SmallNote(hm(s.start)), const Spacer(), const SmallNote('현재'), const SizedBox(width: 30)]),
                    const SizedBox(height: 10),
                    StatRow([
                      StatItem('평균', s.avg.isEmpty ? '--' : '${s.meanDb}', 'dB', Icons.drag_handle_rounded, C.avgIcon),
                      StatItem('최대', s.peak.isEmpty ? '--' : '${s.maxDb}', 'dB', Icons.north_rounded, C.maxIcon),
                      StatItem('큰 소리', '${loud.length}', '회', Icons.graphic_eq_rounded, C.amber),
                    ]),
                  ]),
                ),
                const SizedBox(height: 12),
                PlainCard(
                  child: Column(children: [
                    CardTitle('큰 소리', trailing: SmallNote(recent.isEmpty ? '기준 $th dB' : '최근 ${recent.length}개')),
                    const SizedBox(height: 6),
                    if (recent.isEmpty)
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 10),
                        child: Text('아직 없어요', style: TextStyle(color: C.muted, fontSize: 14)),
                      ),
                    for (final e in recent)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 7),
                        child: Row(children: [
                          const Icon(Icons.graphic_eq_rounded, size: 17, color: C.amber),
                          const SizedBox(width: 12),
                          Text(hm(e.at), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, fontFeatures: tabular)),
                          const Spacer(),
                          Text('${e.db}', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, fontFeatures: tabular)),
                          const Text(' dB', style: TextStyle(fontSize: 12, color: C.muted)),
                        ]),
                      ),
                  ]),
                ),
              ]),
            ),
            const Padding(
              padding: EdgeInsets.only(bottom: 8),
              child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                Icon(Icons.dark_mode_outlined, size: 15, color: C.muted),
                SizedBox(width: 6),
                Text('화면을 꺼도 계속 기록돼요', style: TextStyle(fontSize: 13, color: C.muted)),
              ]),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
              child: PrimaryButton(label: '기록 끝내기', icon: Icons.stop_circle_outlined, dim: true, onTap: _finish),
            ),
          ]),
        ),
      ),
    );
  }
}

