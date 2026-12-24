import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:app_core/app_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:gal/gal.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../core/records.dart';
import '../core/settings.dart';
import '../theme.dart';
import 'painters.dart';
import 'widgets.dart';

class DetailPage extends StatefulWidget {
  const DetailPage({super.key, required this.session, this.justSaved = false});
  final Session session;
  final bool justSaved;
  @override
  State<DetailPage> createState() => _DetailPageState();
}

class _DetailPageState extends State<DetailPage> {
  final _shot = GlobalKey();
  bool _busy = false;
  Session get s => widget.session;

  @override
  void initState() {
    super.initState();
    if (widget.justSaved) {
      WidgetsBinding.instance.addPostFrameCallback((_) => AppAds.showInterstitialAtMilestone());
    }
  }

  Future<Uint8List?> _png() async {
    final b = _shot.currentContext?.findRenderObject() as RenderRepaintBoundary?;
    if (b == null) return null;
    const ratio = 3.0;
    final body = await b.toImage(pixelRatio: ratio);
    const pad = 16.0 * ratio, head = 64.0 * ratio, foot = 40.0 * ratio;
    final w = body.width + pad * 2, h = body.height + head + foot;
    final rec = ui.PictureRecorder();
    final c = Canvas(rec);
    c.drawRect(Rect.fromLTWH(0, 0, w, h), Paint()..color = C.bg);
    TextPainter t(String text, double size, Color color, FontWeight fw) => TextPainter(
          text: TextSpan(text: text, style: TextStyle(fontFamily: kFont, fontSize: size * ratio, color: color, fontWeight: fw, fontFeatures: tabular)),
          textDirection: TextDirection.ltr,
        )..layout();
    t('${dateLabel(s.start)}  ${hm(s.start)} ~ ${hm(s.endOrLast)}', 19, C.text, FontWeight.w700).paint(c, Offset(pad, 18 * ratio));
    t('소음 기록', 12, C.amber, FontWeight.w700).paint(c, Offset(pad, 44 * ratio));
    c.drawImage(body, Offset(pad, head), Paint());
    t('휴대폰 마이크로 잰 참고용 값  ·  소음 측정기 앱', 11, C.muted, FontWeight.w400).paint(c, Offset(pad, head + body.height + 12 * ratio));
    final img = await rec.endRecording().toImage(w.round(), h.round());
    final data = await img.toByteData(format: ui.ImageByteFormat.png);
    return data?.buffer.asUint8List();
  }

  String get _fileName => 'noise_${s.start.year}${two(s.start.month)}${two(s.start.day)}_${two(s.start.hour)}${two(s.start.minute)}';

  Future<void> _save() async {
    setState(() => _busy = true);
    try {
      final png = await _png();
      if (png == null) return;
      if (!await Gal.hasPermission()) await Gal.requestPermission();
      await Gal.putImageBytes(png, name: _fileName);
      _snack('사진첩에 저장했어요');
    } catch (_) {
      _snack('저장하지 못했어요');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _share() async {
    setState(() => _busy = true);
    try {
      final png = await _png();
      if (png == null) return;
      final f = File('${(await getTemporaryDirectory()).path}/$_fileName.png');
      await f.writeAsBytes(png);
      await SharePlus.instance.share(ShareParams(files: [XFile(f.path, mimeType: 'image/png')]));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _snack(String m) {
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));
  }

  Future<void> _editMemo() async {
    final ctl = TextEditingController(text: s.memo);
    final v = await showDialog<String>(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: C.card,
        title: const Text('메모', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
        content: TextField(
          controller: ctl,
          autofocus: true,
          maxLength: 80,
          cursorColor: C.amber,
          decoration: const InputDecoration(hintText: '예: 위층 쿵쿵, 새벽 2시쯤 심함'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('취소', style: TextStyle(color: C.muted))),
          TextButton(onPressed: () => Navigator.pop(context, ctl.text.trim()), child: const Text('저장', style: TextStyle(color: C.amber))),
        ],
      ),
    );
    if (v == null) return;
    setState(() => s.memo = v);
    await Records.i.save(s);
  }

  Future<void> _delete() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: C.card,
        content: const Text('이 기록을 지울까요?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('취소', style: TextStyle(color: C.muted))),
          TextButton(onPressed: () => Navigator.pop(context, true), child: const Text('지우기', style: TextStyle(color: C.maxIcon))),
        ],
      ),
    );
    if (ok != true) return;
    await Records.i.delete(s);
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final th = Settings.i.loudThreshold;
    final loud = s.loudEvents(th).reversed.toList();
    final hours = _hourTicks();
    return Scaffold(
      body: SafeArea(
        child: Column(children: [
          AppHeader(
            title: dateLabel(s.start),
            subtitle: '${hm(s.start)} ~ ${hm(s.endOrLast)}',
            leading: HeaderIcon(icon: Icons.arrow_back_ios_new_rounded, onTap: () => Navigator.pop(context)),
            trailing: HeaderIcon(icon: Icons.delete_outline_rounded, onTap: _delete),
          ),
          Expanded(
            child: ListView(padding: const EdgeInsets.fromLTRB(16, 14, 16, 12), children: [
              RepaintBoundary(
                key: _shot,
                child: Container(
                  color: C.bg,
                  child: Column(children: [
                    HeroCard(
                      child: Column(children: [
                        Row(crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
                          const Icon(Icons.schedule_rounded, size: 16, color: C.amber),
                          const SizedBox(width: 6),
                          const Text('기록 길이', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: C.sub)),
                          const Spacer(),
                          Text(durationLabel(s.length),
                              style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w700, letterSpacing: -1, fontFeatures: tabular)),
                        ]),
                        const SizedBox(height: 10),
                        StatRow([
                          StatItem('평균', '${s.meanDb}', 'dB', Icons.drag_handle_rounded, C.avgIcon),
                          StatItem('최대', '${s.maxDb}', 'dB', Icons.north_rounded, C.maxIcon),
                          StatItem('큰 소리', '${loud.length}', '회', Icons.graphic_eq_rounded, C.amber),
                        ]),
                      ]),
                    ),
                    const SizedBox(height: 12),
                    PlainCard(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        const CardTitle('전체 기록', trailing: SmallNote('단위 dB')),
                        const SizedBox(height: 6),
                        SizedBox(
                          height: 130,
                          child: CustomPaint(
                            size: Size.infinite,
                            painter: AreaChartPainter(
                              values: s.downsample(120),
                              minY: 30,
                              maxY: 80,
                              ticks: const [40, 70],
                              threshold: th,
                              markLoud: true,
                              showNowDot: false,
                            ),
                          ),
                        ),
                        const SizedBox(height: 4),
                        Padding(
                          padding: const EdgeInsets.only(right: 30),
                          child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [for (final h in hours) SmallNote(h)]),
                        ),
                      ]),
                    ),
                    const SizedBox(height: 12),
                    PlainCard(
                      child: Column(children: [
                        CardTitle('큰 소리', trailing: SmallNote(loud.isEmpty ? '기준 $th dB' : '소음 · 길이')),
                        const SizedBox(height: 4),
                        if (loud.isEmpty)
                          const Padding(
                            padding: EdgeInsets.symmetric(vertical: 10),
                            child: Text('기준을 넘은 소리가 없었어요', style: TextStyle(color: C.muted)),
                          ),
                        for (final e in loud.take(30))
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 7),
                            child: Row(children: [
                              const Icon(Icons.graphic_eq_rounded, size: 17, color: C.amber),
                              const SizedBox(width: 12),
                              Text(hm(e.at), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, fontFeatures: tabular)),
                              const Spacer(),
                              Text('${e.db}', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, fontFeatures: tabular)),
                              const Text(' dB', style: TextStyle(fontSize: 12, color: C.muted)),
                              SizedBox(
                                width: 52,
                                child: Text('${e.seconds}초', textAlign: TextAlign.right, style: const TextStyle(fontSize: 13, color: C.sub)),
                              ),
                            ]),
                          ),
                      ]),
                    ),
                    if (s.memo.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      _memoCard(),
                    ],
                  ]),
                ),
              ),
              if (s.memo.isEmpty) ...[const SizedBox(height: 12), _memoCard()],
            ]),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
            child: Row(children: [
              Expanded(
                child: PrimaryButton(label: '이미지로 저장', icon: Icons.download_rounded, height: 42, onTap: _busy ? null : _save),
              ),
              const SizedBox(width: 10),
              SecondaryButton(label: '공유', icon: Icons.share_outlined, height: 42, onTap: _busy ? null : _share),
            ]),
          ),
          const Padding(padding: EdgeInsets.only(bottom: 8), child: BannerAdBox(background: C.heroBottom, border: C.insetBorder)),
        ]),
      ),
    );
  }

  Widget _memoCard() => PlainCard(
        onTap: _editMemo,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const CardTitle('메모', trailing: Icon(Icons.edit_outlined, size: 18, color: C.amber)),
          const SizedBox(height: 6),
          Text(s.memo.isEmpty ? '눌러서 메모 남기기' : s.memo,
              style: TextStyle(fontSize: 15, color: s.memo.isEmpty ? C.muted : C.sub)),
        ]),
      );

  List<String> _hourTicks() {
    final a = s.start, b = s.endOrLast;
    final span = b.difference(a);
    if (span.inMinutes < 3) {
      // 짧은 기록은 분이 겹치므로 초까지 보여 준다.
      String hms(DateTime t) => '${hm(t)}:${two(t.second)}';
      return [hms(a), hms(b)];
    }
    final n = span.inMinutes < 90 ? 3 : 5;
    return List.generate(n, (k) => hm(a.add(span * k ~/ (n - 1))));
  }
}
