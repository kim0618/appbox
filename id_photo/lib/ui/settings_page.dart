import 'package:app_core/app_core.dart';
import 'package:flutter/material.dart';

import '../core/specs.dart';
import '../theme.dart';
import 'guide_page.dart';
import 'widgets.dart';

class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
        body: SafeArea(
          child: Column(children: [
            const Bar(title: '설정'),
            Expanded(
              child: ListView(padding: const EdgeInsets.fromLTRB(16, 16, 16, 24), children: [
                const _Head('규격 안내'),
                _Group([
                  for (final s in allSpecs)
                    _Row(
                      icon: Icons.crop_portrait_rounded,
                      title: s.name,
                      trailing: s.sizeLabel,
                      onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => GuidePage(spec: s))),
                    ),
                ]),
                const SizedBox(height: 20),
                const _Head('정보'),
                _Group([
                _Row(icon: Icons.shield_outlined, title: '개인정보처리방침', onTap: AppInfo.openPrivacy),
                _Row(icon: Icons.mail_outline_rounded, title: '문의하기', onTap: AppInfo.sendFeedback),
                if (AppAds.privacyOptionsRequired.value) _Row(icon: Icons.tune_rounded, title: '광고 개인정보 설정', onTap: AppAds.showPrivacyOptions),
                _Row(
                  icon: Icons.code_rounded,
                  title: '오픈소스 라이선스',
                  onTap: () => showLicensePage(context: context, applicationName: AppInfo.appName, applicationVersion: AppInfo.version),
                ),
                _Row(icon: Icons.info_outline_rounded, title: '버전', trailing: AppInfo.version),
                ]),
                const SizedBox(height: 20),
                const Text(
                  '사진은 폰 안에서만 처리하고 어디로도 보내지 않아요. 점검 결과는 참고용이며 최종 판단은 접수 기관이 해요.',
                  style: TextStyle(fontSize: 12.5, color: C.muted, height: 1.6),
                ),
              ]),
            ),
          ]),
        ),
      );
}

class _Head extends StatelessWidget {
  const _Head(this.t);
  final String t;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(left: 4, bottom: 8),
        child: Text(t, style: const TextStyle(fontSize: 13, color: C.muted, fontWeight: FontWeight.w700)),
      );
}

class _Group extends StatelessWidget {
  const _Group(this.rows);
  final List<Widget> rows;
  @override
  Widget build(BuildContext context) => Container(
        decoration: BoxDecoration(color: C.white, borderRadius: BorderRadius.circular(14)),
        clipBehavior: Clip.antiAlias,
        child: Column(children: [
          for (var i = 0; i < rows.length; i++) ...[
            if (i > 0) const Divider(height: 1, indent: 48, color: C.rowLine),
            rows[i],
          ],
        ]),
      );
}

class _Row extends StatelessWidget {
  const _Row({required this.icon, required this.title, this.onTap, this.trailing});
  final IconData icon;
  final String title;
  final VoidCallback? onTap;
  final String? trailing;
  @override
  Widget build(BuildContext context) => InkWell(
        onTap: onTap,
        child: Container(
          height: 50,
          padding: const EdgeInsets.only(left: 14, right: 8),
          child: Row(children: [
            Icon(icon, size: 20, color: C.muted),
            const SizedBox(width: 14),
            Expanded(child: Text(title, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w500))),
            if (trailing != null) Padding(padding: EdgeInsets.only(right: onTap == null ? 8 : 0), child: Text(trailing!, style: const TextStyle(fontSize: 13.5, color: C.muted, fontFeatures: tabular))),
            if (onTap != null) const Icon(Icons.chevron_right_rounded, color: Color(0xFF73808B)),
          ]),
        ),
      );
}
