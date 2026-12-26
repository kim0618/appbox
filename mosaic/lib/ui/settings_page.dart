import 'package:app_core/app_core.dart';
import 'package:flutter/material.dart';

import '../core/mask.dart';
import '../core/store.dart';
import '../theme.dart';

class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key});
  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  void _set(VoidCallback f) {
    setState(f);
    Store.savePrefs();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: ListView(padding: const EdgeInsets.fromLTRB(4, 0, 4, 24), children: [
          SizedBox(
            height: 56,
            child: Row(children: [
              IconButton(onPressed: () => Navigator.of(context).pop(), icon: const Icon(Icons.arrow_back_rounded, color: C.text)),
              const Text('설정', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
            ]),
          ),
          const _Head('처음 열 때'),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 2),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('기본 효과', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
              const SizedBox(height: 10),
              Segments<Effect>(
                items: [for (final e in Effect.values) (e, e.label, null)],
                value: Store.effect,
                onChanged: (e) => _set(() => Store.effect = e),
              ),
            ]),
          ),
          _Switch('얼굴 자동 찾기', '사진을 열면 얼굴을 찾아 바로 가려 둬요. 폰 안에서만 처리해요.', Store.autoFaces, (v) => _set(() => Store.autoFaces = v)),
          const _Head('저장'),
          _Switch('사진첩에도 저장', '"${Store.album}" 앨범에 들어가요. 끄면 앱 안에만 남아요.', Store.saveToGallery, (v) => _set(() => Store.saveToGallery = v)),
          const _Head('정보'),
          ValueListenableBuilder<bool>(
            valueListenable: AppAds.privacyOptionsRequired,
            builder: (_, need, _) => need ? _Row('광고 개인정보 설정', onTap: AppAds.showPrivacyOptions) : const SizedBox.shrink(),
          ),
          _Row('개인정보처리방침', onTap: AppInfo.openPrivacy),
          _Row('의견 보내기', onTap: AppInfo.sendFeedback),
          _Row('버전', trailing: AppInfo.version),
          const Padding(
            padding: EdgeInsets.fromLTRB(16, 20, 16, 0),
            child: Text(
              '사진은 서버로 보내지 않아요. 얼굴 찾기와 가리기 모두 이 폰 안에서 처리하고, 저장할 때 위치·촬영 정보(EXIF)를 지워요.',
              style: TextStyle(fontSize: 12.5, color: C.faint, height: 1.5),
            ),
          ),
        ]),
      ),
    );
  }
}

class _Head extends StatelessWidget {
  const _Head(this.text);
  final String text;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 22, 16, 8),
        child: Text(text, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: C.accent, letterSpacing: 0.2)),
      );
}

class _Switch extends StatelessWidget {
  const _Switch(this.title, this.sub, this.value, this.onChanged);
  final String title, sub;
  final bool value;
  final ValueChanged<bool> onChanged;
  @override
  Widget build(BuildContext context) => InkWell(
        onTap: () => onChanged(!value),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 10, 12),
          child: Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(title, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
                const SizedBox(height: 3),
                Text(sub, style: const TextStyle(fontSize: 12.5, color: C.muted, height: 1.4)),
              ]),
            ),
            Transform.scale(scale: .85, child: Switch(value: value, onChanged: onChanged)),
          ]),
        ),
      );
}

class _Row extends StatelessWidget {
  const _Row(this.label, {this.onTap, this.trailing});
  final String label;
  final VoidCallback? onTap;
  final String? trailing;
  @override
  Widget build(BuildContext context) => InkWell(
        onTap: onTap,
        child: SizedBox(
          height: 50,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(children: [
              Expanded(child: Text(label, style: const TextStyle(fontSize: 15))),
              if (trailing != null) Text(trailing!, style: const TextStyle(fontSize: 14, color: C.muted)),
              if (onTap != null) const Icon(Icons.chevron_right_rounded, color: C.faint, size: 20),
            ]),
          ),
        ),
      );
}
