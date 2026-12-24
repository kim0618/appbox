import 'dart:async';
import 'dart:math' as math;

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';
import 'package:image_picker/image_picker.dart';

import '../core/face.dart';
import '../core/geometry.dart';
import '../core/specs.dart';
import '../core/store.dart';
import '../theme.dart';
import 'check_page.dart';
import 'widgets.dart';

/// 실시간 점검 한 칸.
class LiveCheck {
  const LiveCheck(this.label, this.ok, [this.hint]);
  final String label;
  final bool ok;
  final String? hint;
}

/// 미리보기 한 장면에서 잰 결과(세운 영상 좌표).
class LiveFrame {
  LiveFrame({required this.size, this.face, this.crop, this.fits = false, this.faceLuma = 0, this.bgLuma = 0, this.bgStd = 0});
  final Size size;
  final FaceMeasure? face;
  final Rect? crop;
  final bool fits;
  final double faceLuma, bgLuma, bgStd;

  /// 점검 칸과 가장 먼저 고칠 안내.
  (List<LiveCheck>, String) evaluate(PhotoSpec spec) {
    final f = face, c = crop;
    if (f == null || c == null) return (const [], '얼굴이 화면 가운데 오게 해 주세요');
    final headFrac = f.headPx / size.height;
    final cropFrac = c.height / size.height;
    final offCenter = (f.eyeX / size.width - .5).abs() > .22;
    String? dist;
    if (headFrac > .42 || (!fits && !offCenter)) {
      dist = '조금 뒤로';
    } else if (cropFrac < .28) {
      dist = '조금 더 가까이';
    } else if (offCenter) {
      dist = '가운데로';
    }
    final front = f.yaw.abs() <= 8 && f.pitch.abs() <= 10;
    final level = f.roll.abs() <= 4;
    final light = faceLuma >= 85 && faceLuma <= 230;
    final bg = bgLuma >= 160 && bgStd <= 25;
    final checks = [
      LiveCheck('정면', front),
      LiveCheck('기울기', level),
      LiveCheck('밝기', light),
      LiveCheck('배경', bg),
      LiveCheck('거리', dist == null, dist),
    ];
    final msg = dist == '조금 뒤로'
        ? '조금 뒤로 물러나 주세요'
        : dist == '조금 더 가까이'
            ? '조금 더 가까이 와 주세요'
            : dist == '가운데로'
                ? '얼굴을 화면 가운데로 옮겨 주세요'
                : !front
                    ? '얼굴과 어깨를 정면으로 향해 주세요'
                    : !level
                        ? '고개를 똑바로 세워 주세요'
                        : !light
                            ? (faceLuma < 85 ? '얼굴이 어두워요 · 조명을 마주 보세요' : '얼굴이 너무 밝아요')
                            : !bg
                                ? '흰 벽 앞에 서 주세요'
                                : '좋아요, 그대로 찍으세요';
    return (checks, msg);
  }
}

class CameraPage extends StatefulWidget {
  const CameraPage({super.key, required this.spec, this.debugLive, this.debugBackground});
  final PhotoSpec spec;

  /// 화면 캡처 시험용 카메라 장면(debugLive와 같은 좌표계의 세로 사진)
  final ImageProvider? debugBackground;

  /// 화면 캡처 시험용: 카메라 없이 이 인식 결과로 그린다.
  final LiveFrame? debugLive;
  @override
  State<CameraPage> createState() => _CameraPageState();
}

class _CameraPageState extends State<CameraPage> with WidgetsBindingObserver {
  List<CameraDescription> _cams = [];
  int _idx = 0;
  CameraController? _c;
  FaceFinder? _finder;
  bool _frameBusy = false;
  DateTime _last = DateTime(0);
  LiveFrame? _live;
  Rect? _shown; // 화면에 그리는 틀(부드럽게 따라감)
  bool _timer = false;
  int? _count;
  bool _working = false;
  String? _error;
  bool _starting = false;

  PhotoSpec get spec => widget.spec;
  bool get _front => _cams.isNotEmpty && _cams[_idx].lensDirection == CameraLensDirection.front;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    if (widget.debugLive != null) {
      _live = widget.debugLive;
      return;
    }
    _boot();
  }

  Future<void> _boot() async {
    try {
      _cams = await availableCameras();
      if (_cams.isEmpty) {
        setState(() => _error = '이 기기에서 카메라를 찾지 못했어요');
        return;
      }
      // 혼자 찍는 경우가 많아 앞 카메라부터
      final f = _cams.indexWhere((c) => c.lensDirection == CameraLensDirection.front);
      _idx = f >= 0 ? f : 0;
      await _start();
    } catch (e) {
      if (mounted) setState(() => _error = '카메라를 열 수 없어요');
    }
  }

  Future<void> _start() async {
    if (_starting) return;
    _starting = true;
    try {
      await _openCamera();
    } finally {
      _starting = false;
    }
  }

  Future<void> _openCamera() async {
    final cam = _cams[_idx];
    final c = CameraController(cam, ResolutionPreset.veryHigh, enableAudio: false, imageFormatGroup: ImageFormatGroup.nv21);
    _c = c;
    _finder ??= FaceFinder(accurate: false);
    try {
      await c.initialize();
      await c.lockCaptureOrientation(DeviceOrientation.portraitUp);
      // 뒤 카메라는 2배로 당겨서 1m쯤 떨어져도 얼굴이 크게(가까이 찍으면 얼굴이 실물과 달라 보임)
      final maxZ = await c.getMaxZoomLevel();
      if (!_front) await c.setZoomLevel(math.min(2.0, maxZ));
      await c.startImageStream(_onFrame);
      if (mounted) setState(() => _error = null);
    } on CameraException catch (e) {
      // 여는 도중 닫힌 카메라(권한 창·화면 전환)의 오류는 무시한다
      if (!mounted || _c != c) return;
      setState(() => _error = e.code.contains('Denied') || e.code.contains('denied') ? '카메라 권한이 필요해요\n설정 > 애플리케이션 > 증명사진 > 권한에서 카메라를 허용해 주세요' : '카메라를 열 수 없어요');
    }
  }

  Future<void> _stop() async {
    final c = _c;
    _c = null;
    if (c == null) return;
    try {
      if (c.value.isStreamingImages) await c.stopImageStream();
    } catch (_) {}
    await c.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState s) {
    // 권한 창이 뜨면 inactive가 오므로, 카메라는 화면에서 완전히 사라질 때(paused)만 닫는다
    if (s == AppLifecycleState.paused) {
      _stop();
      if (mounted) setState(() {});
    } else if (s == AppLifecycleState.resumed && _c == null && _cams.isNotEmpty && !_working && !_starting) {
      _start();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _stop();
    _finder?.close();
    super.dispose();
  }

  Future<void> _onFrame(CameraImage im) async {
    if (_frameBusy || _working) return;
    final now = DateTime.now();
    if (now.difference(_last).inMilliseconds < 220) return;
    _frameBusy = true;
    _last = now;
    try {
      final cam = _cams[_idx];
      final rot = InputImageRotationValue.fromRawValue(cam.sensorOrientation) ?? InputImageRotation.rotation0deg;
      final plane = im.planes.first;
      final input = InputImage.fromBytes(
        bytes: plane.bytes,
        metadata: InputImageMetadata(size: Size(im.width.toDouble(), im.height.toDouble()), rotation: rot, format: InputImageFormat.nv21, bytesPerRow: plane.bytesPerRow),
      );
      final faces = await _finder!.detect(input);
      final turned = rot == InputImageRotation.rotation90deg || rot == InputImageRotation.rotation270deg;
      final size = turned ? Size(im.height.toDouble(), im.width.toDouble()) : Size(im.width.toDouble(), im.height.toDouble());
      final face = FaceFinder.biggest(faces);
      final m = face == null ? null : FaceFinder.measure(face);
      LiveFrame lf;
      if (m == null) {
        lf = LiveFrame(size: size);
      } else {
        final cr = autoCrop(spec, m, size);
        final y = _YReader(plane.bytes, im.width, im.height, plane.bytesPerRow, rot);
        final fb = m.box;
        final faceL = y.mean(Rect.fromLTRB(fb.left + fb.width * .2, fb.top + fb.height * .3, fb.right - fb.width * .2, fb.top + fb.height * .75));
        final cw = cr.rect.width * .18;
        final top = cr.rect.top, bottom = math.min(m.eyeY, cr.rect.top + cr.rect.height * .35);
        final l = y.stats(Rect.fromLTRB(cr.rect.left, top, math.min(cr.rect.left + cw, fb.left - 4), bottom));
        final r = y.stats(Rect.fromLTRB(math.max(cr.rect.right - cw, fb.right + 4), top, cr.rect.right, bottom));
        lf = LiveFrame(
          size: size,
          face: m,
          crop: cr.rect,
          fits: cr.fits,
          faceLuma: faceL,
          bgLuma: (l.$1 + r.$1) / 2,
          bgStd: math.max(l.$2, r.$2),
        );
      }
      if (mounted) setState(() => _live = lf);
    } catch (_) {
      // 한 장면 실패는 무시
    } finally {
      _frameBusy = false;
    }
  }

  Future<void> _switch() async {
    if (_cams.length < 2 || _working) return;
    await _stop();
    _idx = (_idx + 1) % _cams.length;
    _live = null;
    _shown = null;
    setState(() {});
    await _start();
  }

  Future<void> _shoot() async {
    if (_working || _c == null || _count != null) return;
    if (_timer) {
      for (var n = 3; n > 0; n--) {
        if (!mounted) return;
        setState(() => _count = n);
        await Future.delayed(const Duration(seconds: 1));
      }
      if (mounted) setState(() => _count = null);
    }
    final c = _c;
    if (c == null || !mounted) return;
    setState(() => _working = true);
    try {
      if (c.value.isStreamingImages) await c.stopImageStream();
      final x = await c.takePicture();
      final bytes = await x.readAsBytes();
      await _process(bytes, fromCamera: true);
    } catch (e) {
      _toast('사진을 찍지 못했어요');
    } finally {
      if (mounted) {
        setState(() => _working = false);
        if (_c != null && !_c!.value.isStreamingImages) {
          try {
            await _c!.startImageStream(_onFrame);
          } catch (_) {}
        }
      }
    }
  }

  Future<void> _pick() async {
    if (_working) return;
    final x = await ImagePicker().pickImage(source: ImageSource.gallery);
    if (x == null) return;
    setState(() => _working = true);
    try {
      await _process(await x.readAsBytes(), fromCamera: false);
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }

  Future<void> _process(List<int> bytes, {required bool fromCamera}) async {
    try {
      final shot = await prepareShot(Uint8List.fromList(bytes), spec, fromCamera: fromCamera);
      if (!mounted) return;
      await Navigator.of(context).push(MaterialPageRoute(builder: (_) => CheckPage(shot: shot)));
    } on NoFaceException {
      _toast('얼굴을 찾지 못했어요 · 정면 얼굴이 잘 보이게 다시 찍어 주세요');
    } catch (e) {
      _toast('사진을 읽지 못했어요');
    }
  }

  void _toast(String m) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));
  }

  @override
  Widget build(BuildContext context) {
    final (checks, msg) = _live?.evaluate(spec) ?? (const <LiveCheck>[], '얼굴이 화면 가운데 오게 해 주세요');
    final good = checks.isNotEmpty && checks.every((c) => c.ok);
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: C.cam,
        body: SafeArea(
          child: Column(children: [
            SizedBox(
              height: 56,
              child: Row(children: [
                IconButton(onPressed: () => Navigator.of(context).maybePop(), icon: const Icon(Icons.chevron_left_rounded, color: Colors.white, size: 28), tooltip: '뒤로'),
                Expanded(
                  child: Text.rich(
                    TextSpan(children: [
                      TextSpan(text: spec.name),
                      const TextSpan(text: '  ·  ', style: TextStyle(color: Color(0xFF7D8B97))),
                      TextSpan(text: spec.sizeLabel),
                    ]),
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w700, fontFeatures: tabular, letterSpacing: -.3),
                  ),
                ),
                IconButton(onPressed: _cams.length > 1 ? _switch : null, icon: const Icon(Icons.cameraswitch_outlined, color: Colors.white, size: 23), tooltip: '카메라 전환'),
              ]),
            ),
            Expanded(child: _preview()),
            Container(
              width: double.infinity,
              color: C.camPanel,
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Icon(good ? Icons.check_circle_outline_rounded : Icons.warning_amber_rounded, color: good ? C.camOkText : C.camWarnText, size: 21),
                  const SizedBox(width: 8),
                  Expanded(child: Text(msg, style: const TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.w700, letterSpacing: -.5))),
                ]),
                const SizedBox(height: 10),
                SizedBox(
                  height: 30,
                  child: checks.isEmpty
                      ? const Text('흰 벽 앞에서, 조명을 마주 보고', style: TextStyle(color: Color(0xFF9AA8B4), fontSize: 14))
                      : Row(children: [for (final c in checks) Expanded(child: Padding(padding: const EdgeInsets.only(right: 6), child: _Chip(c)))]),
                ),
              ]),
            ),
            Container(
              height: 112,
              color: C.cam,
              child: Row(children: [
                Expanded(
                  child: _CamButton(
                    icon: Icons.timer_outlined,
                    label: '3초 타이머',
                    active: _timer,
                    onTap: () => setState(() => _timer = !_timer),
                  ),
                ),
                GestureDetector(
                  onTap: _shoot,
                  child: Container(
                    width: 80,
                    height: 80,
                    decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: Colors.white, width: 4)),
                    padding: const EdgeInsets.all(5),
                    child: Container(
                      decoration: const BoxDecoration(shape: BoxShape.circle, color: Color(0xFFF7F9FC)),
                      child: _working ? const Padding(padding: EdgeInsets.all(22), child: CircularProgressIndicator(strokeWidth: 3, color: C.blue)) : null,
                    ),
                  ),
                ),
                Expanded(child: _CamButton(icon: Icons.photo_library_outlined, label: '사진첩', onTap: _pick)),
              ]),
            ),
          ]),
        ),
      ),
    );
  }

  Widget _preview() {
    final c = _c;
    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Icon(Icons.no_photography_outlined, color: Colors.white54, size: 48),
            const SizedBox(height: 16),
            Text(_error!, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white, fontSize: 16, height: 1.5)),
            const SizedBox(height: 20),
            OutlinedButton(
              onPressed: () {
                setState(() => _error = null);
                _cams.isEmpty ? _boot() : _start();
              },
              style: OutlinedButton.styleFrom(foregroundColor: Colors.white, side: const BorderSide(color: Colors.white54)),
              child: const Text('다시 시도'),
            ),
            const SizedBox(height: 8),
            TextButton(onPressed: _pick, child: const Text('사진첩에서 고르기', style: TextStyle(color: Color(0xFFA7C7FF)))),
          ]),
        ),
      );
    }
    return LayoutBuilder(builder: (context, box) {
      final bs = Size(box.maxWidth, box.maxHeight);
      Widget cam = widget.debugBackground != null
          ? Image(image: widget.debugBackground!, fit: BoxFit.cover)
          : const ColoredBox(color: Color(0xFF4F5962));
      if (c != null && c.value.isInitialized && c.value.previewSize != null) {
        final ps = c.value.previewSize!;
        cam = ClipRect(
          child: FittedBox(
            fit: BoxFit.cover,
            child: SizedBox(width: ps.height, height: ps.width, child: CameraPreview(c)),
          ),
        );
      }
      final target = _targetFrame(bs);
      _shown = _shown == null ? target : Rect.lerp(_shown, target, .55);
      return Stack(children: [
        Positioned.fill(child: cam),
        Positioned.fill(child: CustomPaint(painter: _OverlayPainter(frame: _shown!, spec: spec))),
        if (_count != null)
          Center(child: Text('$_count', style: const TextStyle(color: Colors.white, fontSize: 96, fontWeight: FontWeight.w900, shadows: [Shadow(blurRadius: 12, color: Colors.black54)]))),
        if (_working)
          const Positioned.fill(
            child: ColoredBox(
              color: Color(0x99101D29),
              child: Center(child: Text('사진을 점검하고 있어요', style: TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.w700))),
            ),
          ),
      ]);
    });
  }

  /// 얼굴이 있으면 잘릴 자리, 없으면 가운데 기본 틀.
  Rect _targetFrame(Size bs) {
    final def = () {
      final h = math.min(bs.height * .78, bs.width * .72 * spec.hMm / spec.wMm);
      final w = h * spec.wMm / spec.hMm;
      return Rect.fromCenter(center: bs.center(Offset.zero), width: w, height: h);
    }();
    final lf = _live;
    if (lf == null || lf.crop == null) return def;
    final s = math.max(bs.width / lf.size.width, bs.height / lf.size.height);
    final dx = (bs.width - lf.size.width * s) / 2, dy = (bs.height - lf.size.height * s) / 2;
    var r = lf.crop!;
    if (_front) r = Rect.fromLTRB(lf.size.width - r.right, r.top, lf.size.width - r.left, r.bottom);
    return Rect.fromLTRB(dx + r.left * s, dy + r.top * s, dx + r.right * s, dy + r.bottom * s);
  }
}

/// NV21 밝기면(Y)을 세운 좌표로 읽는다.
class _YReader {
  _YReader(this.b, this.w, this.h, this.stride, this.rot);
  final Uint8List b;
  final int w, h, stride;
  final InputImageRotation rot;

  int at(double xu, double yu) {
    int xs, ys;
    switch (rot) {
      case InputImageRotation.rotation90deg:
        xs = yu.round();
        ys = h - 1 - xu.round();
      case InputImageRotation.rotation270deg:
        xs = w - 1 - yu.round();
        ys = xu.round();
      case InputImageRotation.rotation180deg:
        xs = w - 1 - xu.round();
        ys = h - 1 - yu.round();
      case InputImageRotation.rotation0deg:
        xs = xu.round();
        ys = yu.round();
    }
    xs = xs.clamp(0, w - 1);
    ys = ys.clamp(0, h - 1);
    return b[ys * stride + xs];
  }

  double mean(Rect r) => stats(r).$1;

  (double, double) stats(Rect r) {
    if (r.width < 2 || r.height < 2) return (0, 99);
    final step = math.max(2.0, math.min(r.width, r.height) / 24);
    var s = 0.0, q = 0.0, n = 0;
    for (var y = r.top; y < r.bottom; y += step) {
      for (var x = r.left; x < r.right; x += step) {
        final v = at(x, y).toDouble();
        s += v;
        q += v * v;
        n++;
      }
    }
    if (n == 0) return (0, 99);
    final m = s / n;
    return (m, math.sqrt(math.max(0, q / n - m * m)));
  }
}

class _OverlayPainter extends CustomPainter {
  _OverlayPainter({required this.frame, required this.spec});
  final Rect frame;
  final PhotoSpec spec;
  @override
  void paint(Canvas canvas, Size size) {
    final all = Path()..addRect(Offset.zero & size);
    final hole = Path()..addRect(frame);
    canvas.drawPath(Path.combine(PathOperation.difference, all, hole), Paint()..color = C.camMask);
    final mm = frame.height / spec.hMm;
    final crown = frame.top + spec.crownTopMm * mm;
    final chin = crown + spec.headTarget * mm;
    final line = Paint()
      ..color = const Color(0xFFDCE8F2)
      ..strokeWidth = 1.2;
    dashLine(canvas, Offset(frame.left, crown), Offset(frame.right, crown), line);
    dashLine(canvas, Offset(frame.left, chin), Offset(frame.right, chin), line);
    dashLine(canvas, Offset(frame.center.dx, frame.top), Offset(frame.center.dx, frame.bottom), line..color = const Color(0x88DCE8F2), dash: 4, gap: 5);
    canvas.drawRRect(RRect.fromRectAndRadius(frame, const Radius.circular(6)), Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2);
    _tag(canvas, '정수리', Offset(frame.left, crown));
    _tag(canvas, '턱', Offset(frame.left, chin));
  }

  void _tag(Canvas c, String s, Offset at) {
    final tp = TextPainter(text: TextSpan(text: s, style: const TextStyle(fontFamily: kFont, color: Colors.white, fontSize: 12, fontWeight: FontWeight.w800)), textDirection: TextDirection.ltr)..layout();
    final r = Rect.fromLTWH(at.dx, at.dy + 2, tp.width + 10, tp.height + 4);
    c.drawRect(r, Paint()..color = const Color(0xFF26445F));
    tp.paint(c, Offset(r.left + 5, r.top + 2));
  }

  @override
  bool shouldRepaint(covariant _OverlayPainter o) => o.frame != frame;
}

class _Chip extends StatelessWidget {
  const _Chip(this.c);
  final LiveCheck c;
  @override
  Widget build(BuildContext context) => Container(
        height: 32,
        decoration: BoxDecoration(
          color: c.ok ? C.camOkBg : C.camWarnBg,
          borderRadius: BorderRadius.circular(5),
          border: Border.all(color: (c.ok ? C.camOkText : C.camWarnText).withValues(alpha: .35)),
        ),
        alignment: Alignment.center,
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6),
            child: Row(children: [
              Icon(c.ok ? Icons.check_rounded : Icons.warning_amber_rounded, size: 15, color: c.ok ? C.camOkText : C.camWarnText),
              const SizedBox(width: 3),
              Text(c.label, style: TextStyle(color: c.ok ? C.camOkText : C.camWarnText, fontSize: 13, fontWeight: FontWeight.w800)),
            ]),
          ),
        ),
      );
}

class _CamButton extends StatelessWidget {
  const _CamButton({required this.icon, required this.label, required this.onTap, this.active = false});
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool active;
  @override
  Widget build(BuildContext context) {
    final color = active ? const Color(0xFFA7C7FF) : Colors.white;
    return InkWell(
      onTap: onTap,
      child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
        Icon(icon, color: color, size: 30),
        const SizedBox(height: 6),
        Text(label, style: TextStyle(color: color, fontSize: 14, fontWeight: active ? FontWeight.w800 : FontWeight.w500)),
      ]),
    );
  }
}
