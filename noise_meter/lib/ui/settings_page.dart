import 'package:app_core/app_core.dart';
import 'package:flutter/material.dart';

import '../core/settings.dart';
import '../theme.dart';
import 'widgets.dart';

class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final st = Settings.i;
    return Scaffold(
      body: SafeArea(
        child: ListenableBuilder(
          listenable: st,
          builder: (context, _) => Column(children: [
            AppHeader(title: '설정', leading: HeaderIcon(icon: Icons.arrow_back_ios_new_rounded, onTap: () => Navigator.pop(context))),
            Expanded(
              child: ListView(padding: const EdgeInsets.fromLTRB(16, 14, 16, 16), children: [
                _Group(title: '측정', icon: Icons.tune_rounded, children: [
                  _Stepper(
                    title: '보정',
                    help: '다른 측정기와 값이 다를 때 맞춰요',
                    value: '${st.calibration >= 0 ? '+' : ''}${st.calibration.toStringAsFixed(1)}',
                    onMinus: () => st.setCalibration(st.calibration - .5),
                    onPlus: () => st.setCalibration(st.calibration + .5),
                  ),
                  _Stepper(
                    title: '큰 소리 기준',
                    help: '이 값 이상을 큰 소리로 세요',
                    value: '${st.loudThreshold}',
                    onMinus: () => st.setLoudThreshold(st.loudThreshold - 1),
                    onPlus: () => st.setLoudThreshold(st.loudThreshold + 1),
                  ),
                ]),
                const SizedBox(height: 12),
                _Group(title: '기록', icon: Icons.radio_button_checked, children: [
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Row(children: [
                      const Expanded(child: Text('기록 중 화면 켜 두기', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700))),
                      Switch(value: st.keepScreenOn, onChanged: st.setKeepScreenOn),
                    ]),
                  ),
                ]),
                const SizedBox(height: 12),
                _Group(title: '정보', icon: Icons.info_outline_rounded, children: [
                  _Link(icon: Icons.shield_outlined, title: '개인정보처리방침', onTap: AppInfo.openPrivacy),
                  _Link(icon: Icons.mail_outline_rounded, title: '문의하기', onTap: AppInfo.sendFeedback),
                  if (AppAds.privacyOptionsRequired.value)
                    _Link(icon: Icons.tune_rounded, title: '광고 개인정보 설정', onTap: AppAds.showPrivacyOptions),
                  _Link(
                    icon: Icons.code_rounded,
                    title: '오픈소스 라이선스',
                    onTap: () => showLicensePage(context: context, applicationName: AppInfo.appName, applicationVersion: AppInfo.version),
                  ),
                  _Link(icon: Icons.info_outline_rounded, title: '버전', trailing: AppInfo.version),
                ]),
                const SizedBox(height: 28),
                const Text(
                  '휴대폰 마이크로 재는 참고용 값이에요.\n공인 측정 결과로 쓸 수 없어요.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 12, color: C.muted, height: 1.6),
                ),
              ]),
            ),
          ]),
        ),
      ),
    );
  }
}

class _Group extends StatelessWidget {
  const _Group({required this.title, required this.icon, required this.children});
  final String title;
  final IconData icon;
  final List<Widget> children;
  @override
  Widget build(BuildContext context) => HeroCard(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          CardTitle(title, icon: icon),
          const Divider(color: C.line, height: 20),
          for (var k = 0; k < children.length; k++) ...[
            if (k > 0) const Divider(color: C.line, height: 12),
            children[k],
          ],
        ]),
      );
}

class _Stepper extends StatelessWidget {
  const _Stepper({required this.title, required this.help, required this.value, required this.onMinus, required this.onPlus});
  final String title, help, value;
  final VoidCallback onMinus, onPlus;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
              const SizedBox(height: 2),
              Text(help, style: const TextStyle(fontSize: 12, color: C.muted)),
            ]),
          ),
          Container(
            decoration: BoxDecoration(color: C.inset, borderRadius: BorderRadius.circular(10), border: Border.all(color: C.insetBorder)),
            child: Row(children: [
              _btn(Icons.remove_rounded, onMinus, C.sub),
              SizedBox(
                width: 76,
                child: Row(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
                  Text(value, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: C.amber, fontFeatures: tabular)),
                  const Text(' dB', style: TextStyle(fontSize: 11, color: C.muted)),
                ]),
              ),
              _btn(Icons.add_rounded, onPlus, C.amber),
            ]),
          ),
        ]),
      );

  Widget _btn(IconData i, VoidCallback f, Color c) => InkWell(
        onTap: f,
        borderRadius: BorderRadius.circular(8),
        child: SizedBox(width: 38, height: 38, child: Icon(i, size: 20, color: c)),
      );
}

class _Link extends StatelessWidget {
  const _Link({required this.icon, required this.title, this.onTap, this.trailing});
  final IconData icon;
  final String title;
  final VoidCallback? onTap;
  final String? trailing;
  @override
  Widget build(BuildContext context) => InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 9),
          child: Row(children: [
            Icon(icon, size: 19, color: C.sub),
            const SizedBox(width: 12),
            Expanded(child: Text(title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700))),
            if (trailing != null)
              Text(trailing!, style: const TextStyle(fontSize: 14, color: C.muted))
            else
              const Icon(Icons.chevron_right_rounded, color: C.muted),
          ]),
        ),
      );
}
