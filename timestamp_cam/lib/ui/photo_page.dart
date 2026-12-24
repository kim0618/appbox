import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';

import '../core/stamp.dart';
import '../core/store.dart';
import '../theme.dart';

/// 사진 크게 보기: 좌우로 넘기기, 공유, 지우기.
class PhotoPage extends StatefulWidget {
  const PhotoPage({super.key, required this.start});
  final int start;
  @override
  State<PhotoPage> createState() => _PhotoPageState();
}

class _PhotoPageState extends State<PhotoPage> {
  late final _pc = PageController(initialPage: widget.start);
  late int _i = widget.start;

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: ValueListenableBuilder<List<Shot>>(
        valueListenable: Store.shots,
        builder: (context, all, _) {
          if (all.isEmpty) return const Scaffold(backgroundColor: C.cam);
          _i = _i.clamp(0, all.length - 1);
          final s = all[_i];
          return Scaffold(
            backgroundColor: C.cam,
            appBar: AppBar(
              backgroundColor: C.cam,
              foregroundColor: C.camText,
              surfaceTintColor: Colors.transparent,
              toolbarHeight: 52,
              titleSpacing: 0,
              title: Text('${fmtDate(s.time)} ${fmtTime(s.time)}', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: C.camText)),
            ),
            body: Column(children: [
              Expanded(
                child: PageView.builder(
                  controller: _pc,
                  itemCount: all.length,
                  onPageChanged: (i) => setState(() => _i = i),
                  itemBuilder: (_, i) => InteractiveViewer(
                    maxScale: 5,
                    child: Center(child: Image.file(all[i].done ? all[i].file : all[i].raw, gaplessPlayback: true)),
                  ),
                ),
              ),
              Container(
                color: C.camBar,
                padding: const EdgeInsets.fromLTRB(16, 10, 8, 10),
                child: SafeArea(
                  top: false,
                  child: Row(children: [
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Row(children: [
                          Icon(s.inGallery ? Icons.check_circle : Icons.schedule, size: 16, color: s.inGallery ? C.ok : C.warn),
                          const SizedBox(width: 6),
                          Text(
                            s.inGallery ? '사진첩 "${Store.album}" 앨범에 저장됨' : (s.done ? '앱에 저장됨' : '스탬프 넣는 중'),
                            style: const TextStyle(fontSize: 13.5, color: C.camText, fontWeight: FontWeight.w600),
                          ),
                        ]),
                        if ((s.address ?? '').isNotEmpty) ...[
                          const SizedBox(height: 3),
                          Text(tidyAddress(s.address!, AddressMode.full), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12.5, color: C.camMuted)),
                        ],
                      ]),
                    ),
                    IconButton(
                      onPressed: s.done ? () => SharePlus.instance.share(ShareParams(files: [XFile(s.file.path, mimeType: 'image/jpeg')])) : null,
                      icon: const Icon(Icons.share_outlined, color: C.camText),
                      tooltip: '공유',
                    ),
                    IconButton(onPressed: () => _delete(s), icon: const Icon(Icons.delete_outline, color: C.camText), tooltip: '지우기'),
                  ]),
                ),
              ),
            ]),
          );
        },
      ),
    );
  }

  Future<void> _delete(Shot s) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('이 사진을 지울까요?', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
        content: const Text('앱 기록에서만 지워요. 폰 사진첩에 저장된 사진은 그대로 남아요.', style: TextStyle(fontSize: 14.5, height: 1.45)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('취소', style: TextStyle(color: C.muted))),
          TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('지우기', style: TextStyle(color: Color(0xFFD0453B), fontWeight: FontWeight.w700))),
        ],
      ),
    );
    if (ok != true) return;
    await Store.remove([s.id]);
    if (Store.shots.value.isEmpty && mounted) Navigator.pop(context);
  }
}
