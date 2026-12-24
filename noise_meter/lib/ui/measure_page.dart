import 'dart:async';
import 'dart:math' as math;

import 'package:app_core/app_core.dart';
import 'package:flutter/material.dart';

import '../core/levels.dart';
import '../core/meter.dart';
import '../core/recorder.dart';
import '../theme.dart';
import 'painters.dart';
import 'recording_page.dart';
import 'settings_page.dart';
import 'widgets.dart';

class MeasurePage extends StatefulWidget {
  const MeasurePage({super.key, this.source});

  /// 테스트·미리보기용. 주면 마이크 대신 이 값을 쓴다.
  final Stream<double>? source;
  @override
  State<MeasurePage> createState() => _MeasurePageState();
}

class _MeasurePageState extends State<MeasurePage> with WidgetsBindingObserver {
  StreamSubscription<double>? _sub;
  bool _denied = false;
  bool _blocked = false;
  double _now = 0, _shown = 0;
  double? _min, _max;
  final _all = <double>[];
  final _trace = <double>[]; // 최근 30초(0.25초 간격)
  final _tick = <double>[];
  Timer? _ui;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    Recorder.i.addListener(_onRecorder);
    _start();
  }

  // 기록이 끝나면(다른 화면에서 끝냈어도) 측정을 다시 켠다.
  bool _wasRecording = Recorder.i.active;
  void _onRecorder() {
    if (_wasRecording && !Recorder.i.active) _start();
    _wasRecording = Recorder.i.active;
  }

  Future<void> _start() async {
    if (_sub != null || Recorder.i.active) return; // 기록 중에는 기록 서비스가 마이크를 쓴다
    final ok = widget.source != null || await MicMeter.i.acquire();
    if (!mounted) return;
    if (!ok) {
      _blocked = await MicMeter.i.blocked();
      if (mounted) setState(() => _denied = true);
      return;
    }
    _denied = false;
    _sub = (widget.source ?? MicMeter.i.stream).listen((db) {
      _now = db;
      _tick.add(db);
      _all.add(db);
      if (_all.length > 6000) _all.removeRange(0, 1000);
      _min = _min == null ? db : math.min(_min!, db);
      _max = _max == null ? db : math.max(_max!, db);
    });
    _ui = Timer.periodic(const Duration(milliseconds: 250), (_) {
      if (_tick.isEmpty) return;
      _trace.add(_tick.reduce(math.max));
      _tick.clear();
      if (_trace.length > 120) _trace.removeAt(0);
      setState(() => _shown = _shown == 0 ? _now : _shown * .4 + _now * .6);
    });
  }

  Future<void> _stop() async {
    _ui?.cancel();
    _ui = null;
    final had = _sub != null;
    await _sub?.cancel();
    _sub = null;
    if (had && widget.source == null) await MicMeter.i.release();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState s) {
    // 기록 중이 아니면 화면을 떠날 때 마이크를 끈다.
    if (s == AppLifecycleState.paused) _stop();
    if (s == AppLifecycleState.resumed) _start();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    Recorder.i.removeListener(_onRecorder);
    _stop();
    super.dispose();
  }

  void _reset() => setState(() {
        _min = _max = null;
        _all.clear();
        _trace.clear();
      });

  Future<void> _record() async {
    await _stop();
    final err = await Recorder.i.start();
    if (!mounted) return;
    if (err != null) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(err)));
      _start();
      return;
    }
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => const RecordingPage()));
    if (!mounted) return;
    _reset();
    _start();
  }

  @override
  Widget build(BuildContext context) {
    return Column(children: [
      AppHeader(
        title: '소음 측정기',
        trailing: HeaderIcon(
          icon: Icons.settings_outlined,
          onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const SettingsPage())),
        ),
      ),
      Expanded(
        child: _denied
            ? _Denied(blocked: _blocked, onRetry: () => _blocked ? MicMeter.i.openSettings() : _start())
            : Column(children: [
                Expanded(
                  child: LayoutBuilder(builder: (context, box) {
                    final h = box.maxHeight;
                    // 계기판·그래프를 뺀 나머지(제목, 칩, 숫자 3칸, 여백)가 약 260.
                    // 계기판 크기를 먼저 정하고 그래프 카드가 남는 높이를 채운다. 버튼은 아래에 고정.
                    final room = h - 260;
                    final gauge = math.min(room * .62, room - 70).clamp(90.0, 230.0);
                    if (room - gauge >= 60) {
                      return Padding(
                        padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                        child: Column(children: [
                          _hero(gauge),
                          const SizedBox(height: 10),
                          Expanded(child: _graph(null)),
                        ]),
                      );
                    }
                    // 아주 짧은 화면: 최소 크기로 두고 스크롤
                    return SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                      child: Column(children: [_hero(gauge), const SizedBox(height: 10), _graph(60)]),
                    );
                  }),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                  child: PrimaryButton(label: '기록 시작', icon: Icons.radio_button_checked, onTap: _record),
                ),
              ]),
      ),
      const Padding(padding: EdgeInsets.symmetric(vertical: 10), child: BannerAdBox(background: C.heroBottom, border: C.insetBorder)),
    ]);
  }

  Widget _hero(double gaugeH) {
    final shown = _shown;
    return HeroCard(
      child: Column(children: [
        Row(children: [
          const Text('현재 소음', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, letterSpacing: -.6)),
          const Spacer(),
          GestureDetector(onTap: _reset, child: const LiveDot()),
        ]),
        SizedBox(
          height: gaugeH,
          child: Stack(alignment: Alignment.center, children: [
            Positioned.fill(child: CustomPaint(painter: SegmentGaugePainter(shown))),
            Positioned(
              bottom: gaugeH * .1,
              child: Row(crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
                Text(shown == 0 ? '--' : shown.round().toString(),
                    style: TextStyle(fontSize: math.min(gaugeH * .42, 86), fontWeight: FontWeight.w700, height: 1, letterSpacing: -4, fontFeatures: tabular)),
                const SizedBox(width: 6),
                const Text('dB', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700, color: C.sub)),
              ]),
            ),
          ]),
        ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          decoration: BoxDecoration(color: C.chipBg, border: Border.all(color: C.chipBorder), borderRadius: BorderRadius.circular(8)),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            const Icon(Icons.chat_bubble_outline_rounded, size: 14, color: C.amber),
            const SizedBox(width: 7),
            Text(shown == 0 ? '측정 준비 중' : levelLabel(shown),
                style: const TextStyle(color: C.amber, fontSize: 14, fontWeight: FontWeight.w700, letterSpacing: -.5)),
          ]),
        ),
        const SizedBox(height: 12),
        StatRow([
          StatItem('최소', _min == null ? '--' : _min!.round().toString(), 'dB', Icons.south_rounded, C.minIcon),
          StatItem('평균', _all.isEmpty ? '--' : energyMean(_all).round().toString(), 'dB', Icons.drag_handle_rounded, C.avgIcon),
          StatItem('최대', _max == null ? '--' : _max!.round().toString(), 'dB', Icons.north_rounded, C.maxIcon),
        ]),
      ]),
    );
  }

  Widget _graph(double? graphH) {
    final chart = CustomPaint(
      size: Size.infinite,
      painter: AreaChartPainter(values: List.of(_trace), minY: 30, maxY: 75, ticks: const [40, 50, 60]),
    );
    return PlainCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const CardTitle('최근 30초', trailing: SmallNote('단위 dB')),
          const SizedBox(height: 6),
          if (graphH == null) Expanded(child: chart) else SizedBox(height: graphH, child: chart),
          const SizedBox(height: 4),
          const Row(children: [SmallNote('30초 전'), Spacer(), SmallNote('15초 전'), Spacer(), SmallNote('현재'), SizedBox(width: 30)]),
        ]),
      );
  }
}

class _Denied extends StatelessWidget {
  const _Denied({required this.onRetry, required this.blocked});
  final VoidCallback onRetry;
  final bool blocked;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.all(24),
        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          const Icon(Icons.mic_off_outlined, size: 40, color: C.muted),
          const SizedBox(height: 12),
          const Text('소리를 재려면 마이크 권한이 필요해요.', style: TextStyle(fontSize: 16, color: C.sub)),
          const SizedBox(height: 4),
          const Text('녹음 파일은 만들지 않고, 소리 크기만 폰 안에서 계산해요.', style: TextStyle(fontSize: 13, color: C.muted)),
          const SizedBox(height: 20),
          PrimaryButton(label: blocked ? '설정에서 허용하기' : '권한 허용하기', icon: Icons.mic_none_rounded, onTap: onRetry),
        ]),
      );
}
