import 'package:app_core/app_core.dart';
import 'package:flutter/material.dart';

import '../core/store.dart';
import '../theme.dart';

class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key});
  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  final p = Store.prefs;

  void _save(VoidCallback f) {
    setState(f);
    Store.savePrefs();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: const TopBar('설정'),
      body: ListView(padding: const EdgeInsets.fromLTRB(16, 0, 16, 24), children: [
        Group(title: '저장', children: [
          _Toggle('폰 사진첩에도 저장', '"${Store.album}" 앨범에 들어가요. 끄면 앱 안에만 남아요.', p.saveToGallery, (v) => _save(() => p.saveToGallery = v)),
          _Toggle('높은 화질', '폰 카메라 최대 해상도로 찍어요. 끄면 파일이 작아져요.', p.highQuality, (v) => _save(() => p.highQuality = v)),
        ]),
        Group(title: '정보', children: [
          ValueListenableBuilder<bool>(
            valueListenable: AppAds.privacyOptionsRequired,
            builder: (_, need, _) => need ? _Link('광고 개인정보 설정', AppAds.showPrivacyOptions) : const SizedBox.shrink(),
          ),
          _Link('개인정보처리방침', AppInfo.openPrivacy),
          _Link('의견 보내기', AppInfo.sendFeedback),
          SizedBox(
            height: 50,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(children: [
                const Expanded(child: Text('버전', style: TextStyle(fontSize: 15))),
                Text(AppInfo.version, style: const TextStyle(fontSize: 14, color: C.muted)),
              ]),
            ),
          ),
        ]),
        const Padding(
          padding: EdgeInsets.fromLTRB(4, 14, 4, 0),
          child: Text(
            '사진과 위치는 이 폰 안에만 저장돼요. 주소는 폰의 주소 찾기 기능으로 받아요.',
            style: TextStyle(fontSize: 12.5, color: C.muted, height: 1.45),
          ),
        ),
      ]),
    );
  }
}

class _Toggle extends StatelessWidget {
  const _Toggle(this.title, this.sub, this.value, this.onChanged);
  final String title, sub;
  final bool value;
  final ValueChanged<bool> onChanged;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 10, 8, 10),
        child: Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
              const SizedBox(height: 2),
              Text(sub, style: const TextStyle(fontSize: 12.5, color: C.muted, height: 1.35)),
            ]),
          ),
          Transform.scale(scale: .85, child: Switch(value: value, onChanged: onChanged)),
        ]),
      );
}

class _Link extends StatelessWidget {
  const _Link(this.label, this.onTap);
  final String label;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => InkWell(
        onTap: onTap,
        child: SizedBox(
          height: 50,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(children: [
              Expanded(child: Text(label, style: const TextStyle(fontSize: 15))),
              const Icon(Icons.chevron_right, color: C.muted, size: 20),
            ]),
          ),
        ),
      );
}
