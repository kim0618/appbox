import 'package:app_core/app_core.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:share_plus/share_plus.dart';

import '../core/stamp.dart';
import '../core/store.dart';
import '../theme.dart';
import 'import_page.dart';
import 'photo_page.dart';

/// 앱 안 기록: 날짜별 묶음, 길게 눌러 여러 장 고르기 → 공유·지우기.
class GalleryPage extends StatefulWidget {
  const GalleryPage({super.key});
  @override
  State<GalleryPage> createState() => _GalleryPageState();
}

class _GalleryPageState extends State<GalleryPage> {
  final Set<String> _sel = {};
  bool get _selecting => _sel.isNotEmpty;

  @override
  void dispose() {
    // 기록을 보고 나가는 순간(촬영 중에는 광고를 띄우지 않는다)
    AppAds.showInterstitialAtMilestone();
    super.dispose();
  }

  Future<void> _import() async {
    final x = await ImagePicker().pickImage(source: ImageSource.gallery, requestFullMetadata: true);
    if (x == null || !mounted) return;
    await Navigator.push(context, MaterialPageRoute(builder: (_) => ImportPage(path: x.path)));
  }

  Future<void> _delete() async {
    final n = _sel.length;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('$n장 지울까요?', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
        content: const Text('앱 기록에서만 지워요. 폰 사진첩에 저장된 사진은 그대로 남아요.', style: TextStyle(fontSize: 14.5, height: 1.45)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('취소', style: TextStyle(color: C.muted))),
          TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('지우기', style: TextStyle(color: Color(0xFFD0453B), fontWeight: FontWeight.w700))),
        ],
      ),
    );
    if (ok != true) return;
    await Store.remove(_sel);
    setState(_sel.clear);
  }

  Future<void> _share(List<Shot> all) async {
    final files = [for (final s in all.where((s) => _sel.contains(s.id) && s.done)) XFile(s.file.path, mimeType: 'image/jpeg')];
    if (files.isEmpty) return;
    await SharePlus.instance.share(ShareParams(files: files));
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<List<Shot>>(
      valueListenable: Store.shots,
      builder: (context, all, _) {
        _sel.removeWhere((id) => !all.any((s) => s.id == id));
        final groups = <DateTime, List<Shot>>{};
        for (final s in all) {
          groups.putIfAbsent(DateTime(s.time.year, s.time.month, s.time.day), () => []).add(s);
        }
        return PopScope(
          canPop: !_selecting,
          onPopInvokedWithResult: (did, _) {
            if (!did) setState(_sel.clear);
          },
          child: Scaffold(
            appBar: _selecting
                ? AppBar(
                    toolbarHeight: 54,
                    backgroundColor: C.bg,
                    surfaceTintColor: Colors.transparent,
                    leading: IconButton(onPressed: () => setState(_sel.clear), icon: const Icon(Icons.close)),
                    titleSpacing: 0,
                    title: Text('${_sel.length}장 선택', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
                    actions: [
                      TextButton(
                        onPressed: () => setState(() => _sel.length == all.length ? _sel.clear() : _sel.addAll(all.map((s) => s.id))),
                        style: TextButton.styleFrom(foregroundColor: C.ink),
                        child: Text(_sel.length == all.length ? '선택 해제' : '전체 선택'),
                      ),
                      IconButton(onPressed: () => _share(all), icon: const Icon(Icons.share_outlined), tooltip: '공유'),
                      IconButton(onPressed: _delete, icon: const Icon(Icons.delete_outline), tooltip: '지우기'),
                      const SizedBox(width: 4),
                    ],
                  )
                : TopBar('찍은 사진', actions: [
                    TextButton.icon(
                      onPressed: _import,
                      icon: const Icon(Icons.add_photo_alternate_outlined, size: 20),
                      label: const Text('불러오기'),
                      style: TextButton.styleFrom(foregroundColor: C.accentDark, textStyle: const TextStyle(fontFamily: 'Roboto', fontSize: 14, fontWeight: FontWeight.w700)),
                    ),
                  ]),
            body: Column(children: [
              Expanded(
                child: all.isEmpty
                    ? const Center(
                        child: Text('아직 찍은 사진이 없어요', style: TextStyle(fontSize: 15, color: C.muted)),
                      )
                    : CustomScrollView(slivers: [
                        for (final e in groups.entries) ...[
                          SliverToBoxAdapter(
                            child: Padding(
                              padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
                              child: Row(children: [
                                Text('${e.key.month}월 ${e.key.day}일 (${fmtWeekday(e.key)})', style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
                                const SizedBox(width: 6),
                                Text('${e.value.length}장', style: const TextStyle(fontSize: 13, color: C.muted)),
                              ]),
                            ),
                          ),
                          SliverPadding(
                            padding: const EdgeInsets.symmetric(horizontal: 14),
                            sliver: SliverGrid.count(
                              crossAxisCount: 3,
                              mainAxisSpacing: 4,
                              crossAxisSpacing: 4,
                              childAspectRatio: 3 / 4,
                              children: [for (final s in e.value) _tile(s, all)],
                            ),
                          ),
                        ],
                        const SliverToBoxAdapter(child: SizedBox(height: 16)),
                      ]),
              ),
              const SafeArea(top: false, child: Padding(padding: EdgeInsets.only(top: 6, bottom: 6), child: BannerAdBox())),
            ]),
          ),
        );
      },
    );
  }

  Widget _tile(Shot s, List<Shot> all) {
    final on = _sel.contains(s.id);
    return GestureDetector(
      onTap: () {
        if (_selecting) {
          setState(() => on ? _sel.remove(s.id) : _sel.add(s.id));
        } else {
          Navigator.push(context, MaterialPageRoute(builder: (_) => PhotoPage(start: all.indexOf(s))));
        }
      },
      onLongPress: () => setState(() => _sel.add(s.id)),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(6),
        child: Stack(fit: StackFit.expand, children: [
          Image.file(s.done ? s.file : s.raw, fit: BoxFit.cover, cacheWidth: 300, gaplessPlayback: true, errorBuilder: (_, _, _) => const ColoredBox(color: C.line)),
          if (!s.done)
            const ColoredBox(
              color: Color(0x55000000),
              child: Center(child: SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))),
            ),
          if (_selecting)
            Positioned(
              top: 6,
              right: 6,
              child: Container(
                width: 22,
                height: 22,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: on ? C.accent : const Color(0x55000000),
                  border: Border.all(color: Colors.white, width: 2),
                ),
                child: on ? const Icon(Icons.check, size: 14, color: Colors.white) : null,
              ),
            ),
          if (on) DecoratedBox(decoration: BoxDecoration(border: Border.all(color: C.accent, width: 3), borderRadius: BorderRadius.circular(6))),
        ]),
      ),
    );
  }
}
