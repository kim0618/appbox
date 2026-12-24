import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../core/geometry.dart';
import '../core/imaging.dart';
import '../core/store.dart';
import '../theme.dart';
import 'guide_page.dart';
import 'save_page.dart';
import 'widgets.dart';

class CheckPage extends StatefulWidget {
  const CheckPage({super.key, required this.shot, this.image});
  final Shot shot;

  /// 시험용: 미리 디코딩한 이미지
  final ui.Image? image;
  @override
  State<CheckPage> createState() => _CheckPageState();
}

class _CheckPageState extends State<CheckPage> {
  late Rect _auto, _crop;
  late bool _fits;
  ui.Image? _img;
  double _imgScale = 1;
  late List<CheckItem> _checks;
  Rect? _gStart;
  Offset _gFocal = Offset.zero;
  bool _making = false;

  Shot get s => widget.shot;

  @override
  void initState() {
    super.initState();
    final r = autoCrop(s.spec, s.face, s.n.size);
    _auto = r.rect;
    _crop = r.rect;
    _fits = r.fits;
    _recheck();
    if (widget.image != null) {
      _img = widget.image;
      _imgScale = widget.image!.height / s.n.h;
    } else {
      _decode();
    }
  }

  Future<void> _decode() async {
    final k = math.min(1.0, 2000 / s.n.h);
    final codec = await ui.instantiateImageCodec(s.n.jpg, targetHeight: (s.n.h * k).round());
    final f = await codec.getNextFrame();
    if (!mounted) return;
    setState(() {
      _img = f.image;
      _imgScale = f.image.height / s.n.h;
    });
  }

  void _recheck() {
    final inside = _crop.left >= -0.5 && _crop.top >= -0.5 && _crop.right <= s.n.w + 0.5 && _crop.bottom <= s.n.h + 0.5;
    final stats = measureStats(s.n, s.face, _crop);
    _checks = runChecks(s.spec, s.face, _crop, stats, fits: _fits && inside, fromCamera: s.fromCamera, img: s.n.size);
  }

  void _onStart(ScaleStartDetails d) {
    _gStart = _crop;
    _gFocal = d.focalPoint;
  }

  void _onUpdate(ScaleUpdateDetails d, Rect photo) {
    final start = _gStart;
    if (start == null) return;
    final k = start.width / photo.width; // 화면 1dp = 원본 몇 px
    setState(() {
      _crop = adjustCrop(start, s.n.size, move: -(d.focalPoint - _gFocal) * k, scale: 1 / d.scale.clamp(.5, 2.0));
      // 손으로 맞추면 "여백 부족"은 다시 판단(틀이 사진 안에 있으면 됨)
      _fits = true;
      _recheck();
    });
  }

  void _reset() => setState(() {
        final r = autoCrop(s.spec, s.face, s.n.size);
        _crop = r.rect;
        _fits = r.fits;
        _recheck();
      });

  Future<void> _make() async {
    final bad = _checks.where((c) => c.state == CheckState.fail).toList();
    if (bad.isNotEmpty) {
      final go = await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          title: const Text('통과하지 못한 항목이 있어요'),
          content: Text('${bad.map((e) => e.title).join(', ')}\n\n접수 기관에서 반려될 수 있어요. 다시 찍는 것을 권해요.'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('다시 찍기')),
            TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('그래도 만들기')),
          ],
        ),
      );
      if (go != true) {
        if (go == false && mounted) Navigator.of(context).pop();
        return;
      }
    }
    setState(() => _making = true);
    try {
      final online = await compute(exportOnlineJob, ExportJob(s.n.jpg, _crop, s.spec.id));
      final saved = await Store.i.add(s.spec.id, online);
      if (!mounted) return;
      await Navigator.of(context).push(MaterialPageRoute(builder: (_) => SavePage(spec: s.spec, online: online, saved: saved, fresh: true)));
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('사진을 만들지 못했어요')));
    } finally {
      if (mounted) setState(() => _making = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final head = headMm(s.spec, s.face, _crop);
    final headOk = head >= s.spec.headMin - .05 && head <= s.spec.headMax + .05;
    final auto = _checks.where((c) => c.state != CheckState.manual).toList();
    final manual = _checks.where((c) => c.state == CheckState.manual).toList();
    final pass = auto.where((c) => c.state == CheckState.pass).length;
    final fail = auto.where((c) => c.state == CheckState.fail).length;
    final need = auto.length - pass - fail;
    final drawCrop = Rect.fromLTRB(_crop.left * _imgScale, _crop.top * _imgScale, _crop.right * _imgScale, _crop.bottom * _imgScale);
    return Scaffold(
      body: SafeArea(
        child: Column(children: [
          Bar(
            title: '점검 결과',
            trailing: SmallLink(label: '규격 안내', onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => GuidePage(spec: s.spec)))),
          ),
          Expanded(
            child: ListView(padding: const EdgeInsets.fromLTRB(20, 20, 20, 16), children: [
              Board(
                label: '재단 미리보기',
                unit: '단위 mm',
                height: 308,
                child: LayoutBuilder(builder: (context, box) {
                  final size = Size(box.maxWidth, box.maxHeight);
                  final photo = MeasuredPhotoPainter.photoRect(size, s.spec, 216);
                  return GestureDetector(
                    onScaleStart: _onStart,
                    onScaleUpdate: (d) => _onUpdate(d, photo),
                    onScaleEnd: (_) => _gStart = null,
                    child: CustomPaint(
                      size: size,
                      painter: MeasuredPhotoPainter(
                        spec: s.spec,
                        image: _img,
                        crop: _img == null ? null : drawCrop,
                        face: _scaledFace(),
                        headTitle: '머리 길이',
                        headText: '${(head / 10).toStringAsFixed(1)} cm',
                        ok: headOk,
                      ),
                    ),
                  );
                }),
              ),
              const SizedBox(height: 10),
              Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                const Icon(Icons.open_with_rounded, size: 17, color: C.muted),
                const SizedBox(width: 6),
                const Text('사진을 움직이거나 벌려서 위치·크기만 맞출 수 있어요', style: TextStyle(fontSize: 13, color: C.muted)),
                if (_crop != _auto) ...[
                  const SizedBox(width: 6),
                  GestureDetector(onTap: _reset, child: const Text('원래대로', style: TextStyle(fontSize: 13, color: C.blue, fontWeight: FontWeight.w700))),
                ],
              ]),
              const SizedBox(height: 24),
              Text('${auto.length}개 중 $pass개 통과',
                  style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, letterSpacing: -.6, color: C.green)),
              if (fail + need > 0) ...[
                const SizedBox(height: 4),
                Text.rich(TextSpan(children: [
                  if (fail > 0) TextSpan(text: '다시 찍어야 할 항목 $fail개', style: const TextStyle(color: C.red)),
                  if (fail > 0 && need > 0) const TextSpan(text: '  ·  ', style: TextStyle(color: C.muted)),
                  if (need > 0) TextSpan(text: '확인할 항목 $need개', style: const TextStyle(color: C.amber)),
                ]), style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600)),
              ],
              const SizedBox(height: 10),
              const Divider(height: 1, color: C.line),
              for (final c in auto) CheckRow(c),
              const SizedBox(height: 20),
              const Text('직접 확인해 주세요', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
              const SizedBox(height: 2),
              for (final c in manual) CheckRow(c),
              const SizedBox(height: 14),
              Text('${s.spec.source} 기준 · 최종 판단은 접수 기관', style: const TextStyle(fontSize: 12, color: C.muted, height: 1.5)),
            ]),
          ),
          Container(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 14),
            decoration: const BoxDecoration(color: C.paper, border: Border(top: BorderSide(color: C.line))),
            child: Row(children: [
              Expanded(flex: 4, child: SecondaryButton(label: '다시 찍기', onTap: () => Navigator.of(context).pop())),
              const SizedBox(width: 12),
              Expanded(flex: 7, child: PrimaryButton(label: '이 사진으로 만들기', trailingIcon: Icons.arrow_forward_rounded, busy: _making, onTap: _make)),
            ]),
          ),
        ]),
      ),
    );
  }

  /// 그리기용으로 줄인 이미지 좌표의 얼굴 값.
  FaceMeasure _scaledFace() {
    final f = s.face, k = _imgScale;
    return FaceMeasure(eyeX: f.eyeX * k, eyeY: f.eyeY * k, chinY: f.chinY * k, box: Rect.fromLTRB(f.box.left * k, f.box.top * k, f.box.right * k, f.box.bottom * k));
  }
}
