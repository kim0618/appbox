# app_core

appbox 앱들이 같이 쓰는 코드. 서버 없음.

- `AppAds.init(AdIds(...))`: 광고 동의(UMP) → 애드몹 시작. 디버그 빌드는 항상 테스트 광고.
- `BannerAdBox()`: 320x50 배너 자리.
- `AppAds.showInterstitialAtMilestone()`: 저장·완료 순간에만, 최소 3분 간격.
- `AppInfo.init(...)`, `openPrivacy()`, `sendFeedback()`(메일 앱).
- `Premium.isActive`: 사업자 등록 전까지 항상 false.
