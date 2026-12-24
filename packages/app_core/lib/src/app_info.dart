import 'package:package_info_plus/package_info_plus.dart';
import 'package:url_launcher/url_launcher.dart';

/// 앱마다 한 번 채우는 정보.
class AppInfo {
  AppInfo._();

  static late String appName;
  static late String privacyUrl;
  static late String contactEmail;
  static String version = '';

  static Future<void> init({
    required String appName,
    required String privacyUrl,
    required String contactEmail,
  }) async {
    AppInfo.appName = appName;
    AppInfo.privacyUrl = privacyUrl;
    AppInfo.contactEmail = contactEmail;
    final p = await PackageInfo.fromPlatform();
    version = p.version;
  }

  static Future<void> openPrivacy() =>
      launchUrl(Uri.parse(privacyUrl), mode: LaunchMode.externalApplication);

  /// 의견 보내기: 폰의 메일 앱을 연다(서버 없음).
  static Future<void> sendFeedback() => launchUrl(Uri(
        scheme: 'mailto',
        path: contactEmail,
        query: _q({
          'subject': '[$appName] 의견',
          'body': '\n\n---\n앱 버전 $version',
        }),
      ));

  static String _q(Map<String, String> m) => m.entries
      .map((e) => '${Uri.encodeComponent(e.key)}=${Uri.encodeComponent(e.value)}')
      .join('&');
}
