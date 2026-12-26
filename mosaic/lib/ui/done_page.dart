import 'dart:io';

import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';

import '../core/store.dart';
import '../theme.dart';

/// 저장 끝 화면. 최근 저장에서 열었을 때(fromHistory)는 삭제도 보인다.
class DonePage extends StatelessWidget {
  const DonePage({super.key, required this.file, this.galleryOk = true, this.fromHistory = false});
  final File file;
  final bool galleryOk;
  final bool fromHistory;

  Future<void> _share() => SharePlus.instance.share(ShareParams(files: [XFile(file.path, mimeType: 'image/jpeg')]));

  Future<void> _delete(BuildContext context) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('이 사진을 지울까요?', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
        content: const Text('앱의 최근 저장에서만 지워요. 사진첩에 저장된 사진은 그대로예요.', style: TextStyle(fontSize: 14, color: C.muted, height: 1.4)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('취소', style: TextStyle(color: C.muted))),
          TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('지우기', style: TextStyle(color: Color(0xFFFF6B6B), fontWeight: FontWeight.w700))),
        ],
      ),
    );
    if (ok != true) return;
    await Store.delete(file);
    if (context.mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final saved = !fromHistory;
    return Scaffold(
      body: SafeArea(
        child: Column(children: [
          SizedBox(
            height: 56,
            child: Row(children: [
              IconButton(onPressed: () => Navigator.of(context).pop(), icon: const Icon(Icons.arrow_back_rounded, color: C.text)),
              Text(saved ? '저장했어요' : '최근 저장', style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
              const Spacer(),
              if (fromHistory) IconButton(onPressed: () => _delete(context), icon: const Icon(Icons.delete_outline_rounded, color: C.muted)),
            ]),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: InteractiveViewer(
                maxScale: 6,
                child: Center(
                  child: ClipRRect(borderRadius: BorderRadius.circular(10), child: Image.file(file, fit: BoxFit.contain, gaplessPlayback: true)),
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 4),
            child: Column(children: [
              if (saved)
                _Status(
                  ok: galleryOk,
                  text: !Store.saveToGallery
                      ? '앱 안에 저장했어요'
                      : galleryOk
                          ? '사진첩 "${Store.album}" 앨범에 저장했어요'
                          : '사진첩에 넣지 못했어요. 앱 안에는 저장됐어요',
                ),
              const SizedBox(height: 6),
              const _Status(ok: true, icon: Icons.location_off_outlined, text: '위치·촬영 정보는 지우고 저장했어요'),
              const SizedBox(height: 16),
              PillButton('공유하기', icon: Icons.ios_share_rounded, onTap: _share),
              const SizedBox(height: 8),
              PillButton(saved ? '다른 사진 가리기' : '닫기', filled: false, height: 46, onTap: () => Navigator.of(context).pop()),
            ]),
          ),
          const SizedBox(height: 8),
        ]),
      ),
    );
  }
}

class _Status extends StatelessWidget {
  const _Status({required this.ok, required this.text, this.icon});
  final bool ok;
  final String text;
  final IconData? icon;
  @override
  Widget build(BuildContext context) => Row(children: [
        Icon(icon ?? (ok ? Icons.check_circle_rounded : Icons.error_outline_rounded), size: 17, color: ok ? C.ok : const Color(0xFFFFB454)),
        const SizedBox(width: 7),
        Expanded(child: Text(text, style: const TextStyle(fontSize: 13.5, color: C.muted))),
      ]);
}
