import 'dart:typed_data';

import 'package:app_core/app_core.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../core/specs.dart';
import '../core/store.dart';
import '../theme.dart';
import 'camera_page.dart';
import 'check_page.dart';
import 'guide_page.dart';
import 'save_page.dart';
import 'settings_page.dart';
import 'widgets.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key, this.preview, this.initialSpec});

  /// 처음 골라 둘 규격(화면 캡처 시험용)
  final PhotoSpec? initialSpec;

  /// 화면 캡처 시험용 최근 사진 목록
  final List<Saved>? preview;
  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  List<Saved> _recent = [];
  late PhotoSpec _spec = widget.initialSpec ?? passport;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    if (widget.preview != null) {
      _recent = widget.preview!;
    } else {
      Store.i.version.addListener(_load);
      _load();
    }
  }

  @override
  void dispose() {
    Store.i.version.removeListener(_load);
    super.dispose();
  }

  Future<void> _load() async {
    final all = await Store.i.all();
    if (mounted) setState(() => _recent = all.take(6).toList());
  }

  void _shoot() => Navigator.of(context).push(MaterialPageRoute(builder: (_) => CameraPage(spec: _spec)));

  Future<void> _pick() async {
    if (_busy) return;
    final x = await ImagePicker().pickImage(source: ImageSource.gallery);
    if (x == null) return;
    setState(() => _busy = true);
    try {
      final shot = await prepareShot(Uint8List.fromList(await x.readAsBytes()), _spec, fromCamera: false);
      if (!mounted) return;
      await Navigator.of(context).push(MaterialPageRoute(builder: (_) => CheckPage(shot: shot)));
    } on NoFaceException {
      _toast('얼굴을 찾지 못했어요 · 정면 얼굴이 잘 보이는 사진을 골라 주세요');
    } catch (_) {
      _toast('사진을 읽지 못했어요');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _toast(String m) {
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));
  }

  @override
  Widget build(BuildContext context) {
    final s = _spec;
    return Scaffold(
      body: SafeArea(
        child: Stack(children: [
          Column(children: [
            SizedBox(
              height: 56,
              child: Padding(
                padding: const EdgeInsets.only(left: 16, right: 4),
                child: Row(children: [
                  const Expanded(child: Text('증명사진', style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800, letterSpacing: -.7))),
                  IconButton(
                    onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const SettingsPage())),
                    icon: const Icon(Icons.settings_outlined, size: 22, color: C.ink),
                    tooltip: '설정',
                  ),
                ]),
              ),
            ),
            Expanded(
              child: ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 16), children: [
                const Text('어떤 사진이 필요하세요?', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, letterSpacing: -1)),
                const SizedBox(height: 12),
                GridView.count(
                  crossAxisCount: 2,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  mainAxisSpacing: 8,
                  crossAxisSpacing: 8,
                  childAspectRatio: 2.9,
                  children: [for (final sp in allSpecs) _Choice(spec: sp, on: sp.id == s.id, onTap: () => setState(() => _spec = sp))],
                ),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(color: C.white, borderRadius: BorderRadius.circular(16)),
                  child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    SamplePhoto(spec: s, height: 168),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        const Text('이렇게 나와요', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, letterSpacing: -.4)),
                        const SizedBox(height: 12),
                        _Fact('크기', s.sizeLabel),
                        _Fact('머리 길이', s.headLabel),
                        _Fact('배경', '흰색'),
                        _Fact('파일', '${s.outW}×${s.outH}'),
                        const SizedBox(height: 6),
                        SmallLink(label: '규격 자세히', onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => GuidePage(spec: s)))),
                      ]),
                    ),
                  ]),
                ),
                const SizedBox(height: 14),
                PrimaryButton(label: '촬영하기', icon: Icons.photo_camera_outlined, onTap: _shoot),
                const SizedBox(height: 8),
                SecondaryButton(label: '앨범에서 고르기', icon: Icons.photo_library_outlined, onTap: _pick),
                const SizedBox(height: 12),
                const Text('흰 벽 앞에서, 조명을 마주 보고, 1m쯤 떨어져 찍으면 잘 나와요',
                    textAlign: TextAlign.center, style: TextStyle(fontSize: 12.5, color: C.muted)),
                if (_recent.isNotEmpty) ...[
                  const SizedBox(height: 24),
                  SectionHead('최근 만든 사진', trailing: Text('${_recent.length}장', style: const TextStyle(fontSize: 12, color: C.muted, fontWeight: FontWeight.w600))),
                  SizedBox(
                    height: 126,
                    child: ListView(scrollDirection: Axis.horizontal, children: [for (final r in _recent) _Recent(r)]),
                  ),
                ],
              ]),
            ),
            const Padding(padding: EdgeInsets.only(bottom: 8, top: 4), child: BannerAdBox(border: C.line)),
          ]),
          if (_busy)
            const Positioned.fill(
              child: ColoredBox(
                color: Color(0x66000000),
                child: Center(child: CircularProgressIndicator(color: Colors.white)),
              ),
            ),
        ]),
      ),
    );
  }
}

class _Choice extends StatelessWidget {
  const _Choice({required this.spec, required this.on, required this.onTap});
  final PhotoSpec spec;
  final bool on;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Material(
        color: on ? C.paleBlue : C.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12), side: BorderSide(color: on ? C.blue : Colors.transparent, width: 1.5)),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Row(children: [
              Expanded(
                child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(spec.name, maxLines: 1, overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, letterSpacing: -.4, color: on ? C.blue : C.ink)),
                  Text(spec.sizeLabel, style: TextStyle(fontSize: 12, color: on ? C.blue : C.muted, fontFeatures: tabular)),
                ]),
              ),
              if (on) const Icon(Icons.check_circle_rounded, size: 20, color: C.blue),
            ]),
          ),
        ),
      );
}

class _Fact extends StatelessWidget {
  const _Fact(this.k, this.v);
  final String k, v;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Row(children: [
          SizedBox(width: 62, child: Text(k, style: const TextStyle(fontSize: 13, color: C.muted))),
          Expanded(child: Text(v, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, fontFeatures: tabular))),
        ]),
      );
}

class _Recent extends StatelessWidget {
  const _Recent(this.s);
  final Saved s;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(right: 10),
        child: GestureDetector(
          onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => SavePage.fromSaved(s))),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Container(
              height: 80,
              width: 80 * s.spec.wMm / s.spec.hMm,
              decoration: BoxDecoration(border: Border.all(color: C.line)),
              child: Image.file(s.file, fit: BoxFit.cover, cacheWidth: 160),
            ),
            const SizedBox(height: 4),
            Text(s.spec.name, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
            Text(dateLabel(s.at), style: const TextStyle(fontSize: 11, color: C.muted)),
          ]),
        ),
      );
}
