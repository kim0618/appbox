import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

import 'premium.dart';

/// 광고 단위 ID 묶음. 디버그 빌드는 항상 구글 테스트 광고.
class AdIds {
  const AdIds({required this.banner, required this.interstitial});
  final String banner;
  final String interstitial;

  static const test = AdIds(
    banner: 'ca-app-pub-3940256099942544/6300978111',
    interstitial: 'ca-app-pub-3940256099942544/1033173712',
  );
}

class AppAds {
  AppAds._();

  static AdIds _ids = AdIds.test;
  static final ValueNotifier<bool> ready = ValueNotifier(false);
  static bool get _ready => ready.value;

  /// 전면 광고 최소 간격(과다 광고는 경쟁 앱 1점 리뷰의 첫째 이유).
  static Duration interstitialGap = const Duration(minutes: 3);
  static DateTime? _lastInterstitial;
  static InterstitialAd? _interstitial;

  /// 광고 동의를 다시 고를 수 있는 메뉴가 필요한 사용자인지(구글 정책: 필요하면 설정에 버튼을 둬야 함).
  static final ValueNotifier<bool> privacyOptionsRequired = ValueNotifier(false);

  static AdIds get ids => kReleaseMode ? _ids : AdIds.test;
  static bool get enabled => !Premium.isActive;

  /// 앱 시작 때 한 번: 광고 동의(필요한 나라만) → SDK 시작.
  static Future<void> init(AdIds releaseIds) async {
    _ids = releaseIds;
    if (!enabled) return;
    await _gatherConsent();
    privacyOptionsRequired.value = await ConsentInformation.instance.getPrivacyOptionsRequirementStatus() ==
        PrivacyOptionsRequirementStatus.required;
    if (await ConsentInformation.instance.canRequestAds()) {
      await MobileAds.instance.initialize();
      ready.value = true;
      _loadInterstitial();
    }
  }

  static Future<void> _gatherConsent() {
    final done = Completer<void>();
    ConsentInformation.instance.requestConsentInfoUpdate(
      ConsentRequestParameters(),
      () => ConsentForm.loadAndShowConsentFormIfRequired((_) {
        if (!done.isCompleted) done.complete();
      }),
      (_) {
        if (!done.isCompleted) done.complete();
      },
    );
    return done.future.timeout(const Duration(seconds: 8), onTimeout: () {});
  }

  /// 설정 화면의 "광고 개인정보 설정" 버튼에서 부른다.
  static void showPrivacyOptions() => ConsentForm.showPrivacyOptionsForm((_) {});

  static void _loadInterstitial() {
    if (!_ready) return;
    InterstitialAd.load(
      adUnitId: ids.interstitial,
      request: const AdRequest(),
      adLoadCallback: InterstitialAdLoadCallback(
        onAdLoaded: (ad) => _interstitial = ad,
        onAdFailedToLoad: (_) => _interstitial = null,
      ),
    );
  }

  /// "저장·완료" 순간에만 부른다. 간격이 안 됐거나 준비 안 됐으면 조용히 넘어간다.
  static void showInterstitialAtMilestone() {
    final ad = _interstitial;
    if (!_ready || !enabled) return;
    if (ad == null) {
      _loadInterstitial(); // 앞서 못 받아왔으면 다음 기회를 위해 다시 받아 둔다
      return;
    }
    final now = DateTime.now();
    if (_lastInterstitial != null && now.difference(_lastInterstitial!) < interstitialGap) return;
    _lastInterstitial = now;
    _interstitial = null;
    ad.fullScreenContentCallback = FullScreenContentCallback(
      onAdDismissedFullScreenContent: (a) {
        a.dispose();
        _loadInterstitial();
      },
      onAdFailedToShowFullScreenContent: (a, _) {
        a.dispose();
        _loadInterstitial();
      },
    );
    ad.show();
  }
}

/// 320x50 배너 자리. 광고가 안 오면 같은 크기의 빈 상자로 남아 화면이 흔들리지 않는다.
class BannerAdBox extends StatefulWidget {
  const BannerAdBox({super.key, this.background, this.border});
  final Color? background;
  final Color? border;

  @override
  State<BannerAdBox> createState() => _BannerAdBoxState();
}

class _BannerAdBoxState extends State<BannerAdBox> {
  BannerAd? _ad;
  bool _loaded = false;
  Timer? _retry;

  @override
  void initState() {
    super.initState();
    if (AppAds._ready) {
      _load();
    } else {
      AppAds.ready.addListener(_onReady);
    }
  }

  void _onReady() {
    if (!AppAds._ready) return;
    AppAds.ready.removeListener(_onReady);
    if (mounted) _load();
  }

  void _load() {
    if (AppAds.enabled && _ad == null) {
      _ad = BannerAd(
        adUnitId: AppAds.ids.banner,
        size: AdSize.banner,
        request: const AdRequest(),
        listener: BannerAdListener(
          onAdLoaded: (_) => mounted ? setState(() => _loaded = true) : null,
          onAdFailedToLoad: (ad, _) {
            ad.dispose();
            _ad = null;
            // 인터넷이 잠깐 끊겼던 경우를 위해 30초 뒤 한 번 더
            _retry ??= Timer(const Duration(seconds: 30), () {
              if (mounted) _load();
            });
          },
        ),
      )..load();
    }
  }

  @override
  void dispose() {
    AppAds.ready.removeListener(_onReady);
    _retry?.cancel();
    _ad?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!AppAds.enabled) return const SizedBox.shrink();
    return Container(
      width: 320,
      height: 50,
      decoration: BoxDecoration(
        color: widget.background,
        border: widget.border == null ? null : Border.all(color: widget.border!),
        borderRadius: BorderRadius.circular(6),
      ),
      clipBehavior: Clip.antiAlias,
      child: _loaded && _ad != null ? AdWidget(ad: _ad!) : null,
    );
  }
}
