import 'dart:async';
import 'dart:io';

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/location.dart';
import '../core/stamp.dart';
import '../core/store.dart';
import '../theme.dart';
import 'gallery_page.dart';
import 'settings_page.dart';
import 'stamp_page.dart';

class CameraPage extends StatefulWidget {
  const CameraPage({super.key, this.debugBackground, this.debugNow});

  /// 화면 캡처 시험용: 카메라 대신 이 사진을 깐다.
  final ImageProvider? debugBackground;
  final DateTime? debugNow;
  @override
  State<CameraPage> createState() => _CameraPageState();
}

class _CameraPageState extends State<CameraPage> with WidgetsBindingObserver {
  List<CameraDescription> _cams = [];
  int _idx = 0;
  CameraController? _c;
  FlashMode _flash = FlashMode.off;
  String? _error;
  bool _busy = false;
  bool _blink = false;
  Timer? _tick;
  late DateTime _now = widget.debugNow ?? DateTime.now();

  bool get _debug => widget.debugBackground != null;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    Loc.instance.addListener(_redraw);
    Store.shots.addListener(_redraw);
    if (_debug) return;
    _tick = Timer.periodic(const Duration(milliseconds: 500), (_) {
      final n = DateTime.now();
      if (n.second != _now.second && mounted) setState(() => _now = n);
    });
    _boot();
    Loc.instance.start();
  }

  void _redraw() {
    if (mounted) setState(() {});
  }

  Future<void> _boot() async {
    try {
      _cams = await availableCameras();
      if (_cams.isEmpty) {
        setState(() => _error = '이 기기에서 카메라를 찾지 못했어요');
        return;
      }
      final back = _cams.indexWhere((c) => c.lensDirection == CameraLensDirection.back);
      _idx = back >= 0 ? back : 0;
      await _start();
    } on CameraException catch (e) {
      if (mounted) setState(() => _error = e.code == 'CameraAccessDenied' ? '카메라 권한이 필요해요' : '카메라를 열 수 없어요');
    } catch (_) {
      if (mounted) setState(() => _error = '카메라를 열 수 없어요');
    }
  }

  bool _starting = false;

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
    final old = _c;
    _c = null;
    if (mounted) setState(() {});
    await old?.dispose();
    final c = CameraController(_cams[_idx], Store.prefs.highQuality ? ResolutionPreset.max : ResolutionPreset.veryHigh,
        enableAudio: false, imageFormatGroup: ImageFormatGroup.jpeg);
    try {
      await c.initialize();
      await c.setFlashMode(_flash).catchError((_) {});
      if (!mounted) {
        await c.dispose();
        return;
      }
      setState(() {
        _c = c;
        _error = null;
      });
    } on CameraException catch (e) {
      await c.dispose();
      if (mounted) setState(() => _error = e.code == 'CameraAccessDenied' ? '카메라 권한이 필요해요' : '카메라를 열 수 없어요');
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState s) {
    if (_debug || _cams.isEmpty) return;
    // 권한 창이 뜰 때도 잠깐 inactive가 되므로, 화면에서 완전히 사라질 때(paused)만 카메라를 닫는다
    if (s == AppLifecycleState.paused) {
      final c = _c;
      _c = null;
      c?.dispose();
      Loc.instance.stop();
      if (mounted) setState(() {});
    } else if (s == AppLifecycleState.resumed) {
      if (_c == null && !_starting) _start();
      Loc.instance.start();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    Loc.instance.removeListener(_redraw);
    Store.shots.removeListener(_redraw);
    _tick?.cancel();
    _c?.dispose();
    super.dispose();
  }

  StampContent get _content {
    final l = Loc.instance;
    return StampContent(time: _now, address: l.address, memo: Store.prefs.memo, lat: l.pos?.latitude, lon: l.pos?.longitude);
  }

  Future<void> _shoot() async {
    final c = _c;
    if (c == null || !c.value.isInitialized || _busy) return;
    final l = Loc.instance;
    // 셔터를 누른 순간의 시각·주소·메모·모양으로 고정(저장 중에 탭을 바꿔도 영향 없음)
    final content = StampContent(time: DateTime.now(), address: l.address, memo: Store.prefs.memo, lat: l.pos?.latitude, lon: l.pos?.longitude);
    final options = Store.prefs.options;
    setState(() {
      _busy = true;
      _blink = true;
    });
    HapticFeedback.lightImpact();
    try {
      final x = await c.takePicture();
      final bytes = await x.readAsBytes();
      await Store.add(bytes, content, options);
      File(x.path).delete().catchError((_) => File(x.path));
    } catch (_) {
      if (mounted) toast(context, '사진을 찍지 못했어요. 다시 눌러 주세요');
    } finally {
      if (mounted) {
        setState(() => _busy = false);
        Future.delayed(const Duration(milliseconds: 120), () => mounted ? setState(() => _blink = false) : null);
      }
    }
  }

  Future<void> _switch() async {
    if (_cams.length < 2) return;
    _idx = (_idx + 1) % _cams.length;
    await _start();
  }

  Future<void> _cycleFlash() async {
    const order = [FlashMode.off, FlashMode.auto, FlashMode.always];
    _flash = order[(order.indexOf(_flash) + 1) % order.length];
    await _c?.setFlashMode(_flash).catchError((_) {});
    setState(() {});
  }

  Future<void> _editMemo() async {
    final t = TextEditingController(text: Store.prefs.memo);
    final r = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(18))),
      builder: (ctx) => Padding(
        padding: EdgeInsets.fromLTRB(20, 18, 20, MediaQuery.of(ctx).viewInsets.bottom + 18),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('메모', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
          const SizedBox(height: 4),
          const Text('사진 아래에 함께 찍혀요. 지우기 전까지 다음 사진에도 그대로 들어가요.', style: TextStyle(fontSize: 13, color: C.muted)),
          const SizedBox(height: 12),
          TextField(
            controller: t,
            autofocus: true,
            maxLength: 40,
            maxLines: 2,
            minLines: 1,
            decoration: InputDecoration(
              hintText: '예) 101동 욕실 방수 / 점심 식단',
              filled: true,
              fillColor: C.bg,
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide.none),
            ),
          ),
          Row(children: [
            TextButton(onPressed: () => Navigator.pop(ctx, ''), child: const Text('메모 지우기', style: TextStyle(color: C.muted))),
            const Spacer(),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, t.text.trim()),
              style: FilledButton.styleFrom(backgroundColor: C.accent),
              child: const Text('확인'),
            ),
          ]),
        ]),
      ),
    );
    if (r == null) return;
    setState(() => Store.prefs.memo = r);
    Store.savePrefs();
  }

  Future<void> _open(Widget page) async {
    final hq = Store.prefs.highQuality;
    await Navigator.push(context, MaterialPageRoute(builder: (_) => page));
    if (!mounted) return;
    setState(() {});
    // 설정에서 화질을 바꿨으면 카메라를 그 화질로 다시 연다
    if (hq != Store.prefs.highQuality && !_debug && _cams.isNotEmpty) _start();
  }

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light.copyWith(statusBarColor: Colors.transparent, systemNavigationBarColor: C.cam),
      child: Scaffold(
        backgroundColor: C.cam,
        resizeToAvoidBottomInset: false, // 메모 키보드가 떠도 미리보기 크기 유지
        body: SafeArea(
          child: Column(children: [
            _top(),
            // 미리보기 아래 남는 자리에 메모 줄과 모양 탭을 고르게 나눠 둔다(짧은 화면에선 미리보기가 줄어듦)
            Expanded(
              child: LayoutBuilder(
                builder: (context, box) => Column(children: [
                  ConstrainedBox(constraints: BoxConstraints(maxHeight: box.maxHeight - 100), child: _preview()),
                  Expanded(
                    child: Column(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [_chips(), _styleTabs()]),
                  ),
                ]),
              ),
            ),
            _bottom(),
          ]),
        ),
      ),
    );
  }

  Widget _top() {
    final icon = switch (_flash) { FlashMode.auto => Icons.flash_auto, FlashMode.always => Icons.flash_on, _ => Icons.flash_off };
    return SizedBox(
      height: 52,
      child: Row(children: [
        IconButton(onPressed: _cycleFlash, icon: Icon(icon, color: C.camText, size: 23), tooltip: '플래시'),
        Expanded(child: Center(child: _locChip())),
        IconButton(onPressed: () => _open(const SettingsPage()), icon: const Icon(Icons.settings_outlined, color: C.camText, size: 23), tooltip: '설정'),
      ]),
    );
  }

  Widget _locChip() {
    final l = Loc.instance;
    final manual = Store.prefs.options.addressMode == AddressMode.manual;
    final (Color dot, String text) = manual
        ? (C.ok, '주소 직접 입력')
        : switch (l.state) {
            LocState.ready => (C.ok, '위치 ±${(l.accuracy ?? 0).round()}m'),
            LocState.searching => (C.warn, '위치 찾는 중'),
            LocState.noAddress => (C.warn, '주소 못 받음'),
            LocState.denied => (const Color(0xFFE5484D), '위치 권한 꺼짐'),
            LocState.off => (const Color(0xFFE5484D), '위치 꺼짐'),
          };
    return InkWell(
      borderRadius: BorderRadius.circular(20),
      onTap: () {
        if (!manual && (l.state == LocState.denied || l.state == LocState.off)) {
          l.fix();
        } else {
          _open(const StampPage(focusAddress: true));
        }
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(color: const Color(0x33FFFFFF), borderRadius: BorderRadius.circular(20)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Container(width: 7, height: 7, decoration: BoxDecoration(color: dot, shape: BoxShape.circle)),
          const SizedBox(width: 7),
          Text(text, style: const TextStyle(color: C.camText, fontSize: 13, fontWeight: FontWeight.w600)),
        ]),
      ),
    );
  }

  Widget _preview() {
    final c = _c;
    double ratio = 3 / 4;
    Widget cam;
    if (_debug) {
      cam = Image(image: widget.debugBackground!, fit: BoxFit.cover);
    } else if (c != null && c.value.isInitialized) {
      ratio = 1 / c.value.aspectRatio;
      cam = CameraPreview(c);
    } else {
      cam = Container(
        color: const Color(0xFF1B1D20),
        alignment: Alignment.center,
        child: _error == null
            ? const SizedBox(width: 26, height: 26, child: CircularProgressIndicator(strokeWidth: 2.5, color: C.camMuted))
            : Column(mainAxisSize: MainAxisSize.min, children: [
                Text(_error!, style: const TextStyle(color: C.camText, fontSize: 15)),
                const SizedBox(height: 10),
                OutlinedButton(
                  onPressed: _boot,
                  style: OutlinedButton.styleFrom(foregroundColor: C.camText, side: const BorderSide(color: C.camLine)),
                  child: const Text('다시 시도'),
                ),
              ]),
      );
    }
    return AspectRatio(
      aspectRatio: ratio,
      child: ClipRect(
        child: Stack(fit: StackFit.expand, children: [
          cam,
          IgnorePointer(child: StampOverlay(content: _content, options: Store.prefs.options)),
          IgnorePointer(child: AnimatedOpacity(opacity: _blink ? .55 : 0, duration: const Duration(milliseconds: 90), child: const ColoredBox(color: Colors.white))),
        ]),
      ),
    );
  }

  Widget _chips() {
    final memo = Store.prefs.memo;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
        Flexible(child: _chip(Icons.edit_note, memo.isEmpty ? '메모 추가' : memo, _editMemo, on: memo.isNotEmpty)),
        const SizedBox(width: 8),
        _chip(Icons.tune, '스탬프 설정', () => _open(const StampPage())),
      ]),
    );
  }

  /// 스탬프 모양 바로 바꾸기(폰 카메라의 사진·동영상 줄처럼).
  Widget _styleTabs() {
    final o = Store.prefs.options;
    return SizedBox(
      height: 40,
      child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
        for (final s in StampStyle.values)
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () {
              setState(() => Store.prefs.options = o.copyWith(style: s));
              Store.savePrefs();
            },
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                Text(s.label,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: o.style == s ? FontWeight.w700 : FontWeight.w500,
                      color: o.style == s ? C.camText : C.camMuted,
                    )),
                const SizedBox(height: 5),
                Container(width: 5, height: 5, decoration: BoxDecoration(shape: BoxShape.circle, color: o.style == s ? C.accent : Colors.transparent)),
              ]),
            ),
          ),
      ]),
    );
  }

  Widget _chip(IconData icon, String text, VoidCallback onTap, {bool on = false}) => InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Container(
          height: 32,
          padding: const EdgeInsets.symmetric(horizontal: 11),
          decoration: BoxDecoration(
            color: on ? const Color(0x26F26B3A) : const Color(0x1FFFFFFF),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: on ? C.accent : Colors.transparent),
          ),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(icon, size: 16, color: on ? C.accent : C.camText),
            const SizedBox(width: 6),
            Flexible(child: Text(text, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: C.camText, fontSize: 13, fontWeight: FontWeight.w600))),
          ]),
        ),
      );

  Widget _bottom() {
    final shots = Store.shots.value;
    final last = shots.isEmpty ? null : shots.first;
    return SizedBox(
      height: 96,
      child: Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
        // 마지막 사진 → 기록
        GestureDetector(
          onTap: () => _open(const GalleryPage()),
          child: Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(borderRadius: BorderRadius.circular(9), border: Border.all(color: C.camText, width: 1.5), color: const Color(0xFF26282B)),
            clipBehavior: Clip.antiAlias,
            child: last == null
                ? const Icon(Icons.photo_library_outlined, color: C.camMuted, size: 20)
                : Stack(fit: StackFit.expand, children: [
                    Image.file(last.done ? last.file : last.raw, fit: BoxFit.cover, cacheWidth: 120, gaplessPlayback: true, errorBuilder: (_, _, _) => const SizedBox()),
                    ValueListenableBuilder<int>(
                      valueListenable: Store.pending,
                      builder: (_, n, _) => n == 0
                          ? const SizedBox()
                          : const ColoredBox(
                              color: Color(0x66000000),
                              child: Center(child: SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))),
                            ),
                    ),
                  ]),
          ),
        ),
        // 셔터
        GestureDetector(
          onTap: _shoot,
          child: Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: Colors.white, width: 3.5)),
            padding: const EdgeInsets.all(4),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 90),
              decoration: BoxDecoration(shape: BoxShape.circle, color: _busy ? C.accentDark : C.accent),
            ),
          ),
        ),
        IconButton(
          onPressed: _switch,
          tooltip: '카메라 전환',
          icon: Container(
            width: 42,
            height: 42,
            decoration: const BoxDecoration(shape: BoxShape.circle, color: Color(0x26FFFFFF)),
            child: const Icon(Icons.cameraswitch_outlined, color: C.camText, size: 21),
          ),
        ),
      ]),
    );
  }
}
