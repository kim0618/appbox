import 'dart:io';

import 'package:app_core/app_core.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../core/store.dart';
import '../theme.dart';
import 'done_page.dart';
import 'editor_page.dart';
import 'settings_page.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key});
  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  bool _busy = false;

  Future<void> _pick(ImageSource src) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final x = await ImagePicker().pickImage(source: src);
      if (x == null || !mounted) return;
      await Navigator.of(context).push(MaterialPageRoute(builder: (_) => EditorPage(path: x.path)));
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('사진을 열지 못했어요. 다시 골라 주세요.')));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _open(File f) async {
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => DonePage(file: f, fromHistory: true)));
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final recent = Store.recent;
    return Scaffold(
      body: SafeArea(
        child: Column(children: [
          Expanded(
            child: CustomScrollView(slivers: [
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 14, 8, 0),
                  child: Row(children: [
                    const _Logo(),
                    const SizedBox(width: 10),
                    const Expanded(child: Text('모자이크', style: TextStyle(fontSize: 21, fontWeight: FontWeight.w800, letterSpacing: -0.3))),
                    IconButton(
                      onPressed: () async {
                        await Navigator.of(context).push(MaterialPageRoute(builder: (_) => const SettingsPage()));
                        if (mounted) setState(() {});
                      },
                      icon: const Icon(Icons.tune_rounded, color: C.muted),
                    ),
                  ]),
                ),
              ),
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 18, 20, 0),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    const Text('얼굴은 알아서 찾고,\n나머지는 손으로 칠해 가려요', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700, height: 1.35, letterSpacing: -0.4)),
                    const SizedBox(height: 18),
                    _PickCard(busy: _busy, onGallery: () => _pick(ImageSource.gallery), onCamera: () => _pick(ImageSource.camera)),
                    const SizedBox(height: 14),
                    const Wrap(spacing: 8, runSpacing: 8, children: [
                      _Tag(Icons.face_retouching_natural, '얼굴 자동 찾기'),
                      _Tag(Icons.high_quality_outlined, '원본 화질 그대로'),
                      _Tag(Icons.location_off_outlined, '위치정보 자동 삭제'),
                      _Tag(Icons.phonelink_lock_outlined, '폰 안에서만 처리'),
                    ]),
                  ]),
                ),
              ),
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 28, 20, 10),
                  child: Row(children: [
                    const Text('최근 저장', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
                    const SizedBox(width: 6),
                    if (recent.isNotEmpty) Text('${recent.length}', style: const TextStyle(fontSize: 14, color: C.muted)),
                  ]),
                ),
              ),
              if (recent.isEmpty)
                const SliverToBoxAdapter(
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(20, 4, 20, 20),
                    child: Text('가린 사진을 저장하면 여기에 모여요.', style: TextStyle(fontSize: 13.5, color: C.faint)),
                  ),
                )
              else
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
                  sliver: SliverGrid.count(
                    crossAxisCount: 3,
                    mainAxisSpacing: 6,
                    crossAxisSpacing: 6,
                    children: [
                      for (final f in recent)
                        GestureDetector(
                          onTap: () => _open(f),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(8),
                            child: Image.file(f, fit: BoxFit.cover, cacheWidth: 360, gaplessPlayback: true),
                          ),
                        ),
                    ],
                  ),
                ),
            ]),
          ),
          const BannerAdBox(background: C.bg),
        ]),
      ),
    );
  }
}

/// 로고: 2x2 픽셀 블록.
class _Logo extends StatelessWidget {
  const _Logo();
  @override
  Widget build(BuildContext context) => SizedBox(
        width: 26,
        height: 26,
        child: GridView.count(
          crossAxisCount: 2,
          mainAxisSpacing: 2,
          crossAxisSpacing: 2,
          physics: const NeverScrollableScrollPhysics(),
          children: [
            for (final c in const [C.accent, Color(0xFF5B4FC4), Color(0xFF3D3586), C.accent])
              DecoratedBox(decoration: BoxDecoration(color: c, borderRadius: BorderRadius.circular(2.5))),
          ],
        ),
      );
}

class _PickCard extends StatelessWidget {
  const _PickCard({required this.busy, required this.onGallery, required this.onCamera});
  final bool busy;
  final VoidCallback onGallery, onCamera;
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(color: C.panel, borderRadius: BorderRadius.circular(18), border: Border.all(color: C.line)),
        child: Column(children: [
          const _Preview(),
          const SizedBox(height: 16),
          PillButton(busy ? '여는 중…' : '앨범에서 사진 고르기', icon: Icons.photo_library_outlined, onTap: busy ? null : onGallery),
          const SizedBox(height: 8),
          PillButton('카메라로 찍기', icon: Icons.photo_camera_outlined, filled: false, height: 46, onTap: busy ? null : onCamera),
        ]),
      );
}

/// 전·후 예시: 가상 인물 사진(실존 인물 아님) 원본과 얼굴 모자이크.
class _Preview extends StatelessWidget {
  const _Preview();
  @override
  Widget build(BuildContext context) => Row(children: [
        const Expanded(child: _Photo('assets/hero_before.jpg', '원본')),
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: 8),
          child: Icon(Icons.arrow_forward_rounded, color: C.accent, size: 22),
        ),
        const Expanded(child: _Photo('assets/hero_after.jpg', '얼굴 자동 가림', accent: true)),
      ]);
}

class _Photo extends StatelessWidget {
  const _Photo(this.asset, this.label, {this.accent = false});
  final String asset, label;
  final bool accent;
  @override
  Widget build(BuildContext context) => AspectRatio(
        aspectRatio: 1,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: Stack(fit: StackFit.expand, children: [
            Image.asset(asset, fit: BoxFit.cover),
            Positioned(
              left: 8,
              bottom: 8,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(color: accent ? C.accent : const Color(0xCC111215), borderRadius: BorderRadius.circular(10)),
                child: Text(label, style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: Colors.white)),
              ),
            ),
          ]),
        ),
      );
}

class _Tag extends StatelessWidget {
  const _Tag(this.icon, this.label);
  final IconData icon;
  final String label;
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(color: C.card, borderRadius: BorderRadius.circular(20)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, size: 14, color: C.accent),
          const SizedBox(width: 5),
          Text(label, style: const TextStyle(fontSize: 12.5, color: C.muted)),
        ]),
      );
}
