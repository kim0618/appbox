# 다른 PC에서 이어 하기

이 저장소를 다른 PC에서 받았을 때 바로 이어 가기 위한 준비물과 순서. 지금 진행 상황은 README "지금 상태"와 [06-roadmap.md](06-roadmap.md)가 정본이다.

## 1. git에 없는 것 (직접 옮긴다)
문서의 `[비공개:이름]` 값은 구글 드라이브 `내 드라이브/appbox/private.md`에 있다.

| 무엇 | 원래 자리 | 왜 git에 없나 |
|---|---|---|
| 업로드 서명 키 `keys/noise_meter-upload.jks`, `keys/noise_meter.properties` | `appbox/keys/` | 비밀번호가 들어 있다. **사본: 구글 드라이브 `내 드라이브/appbox/keys/`(12/24 복사, 해시 일치 확인)** → 새 PC의 `appbox/keys/`로 복사. **잃어버리면** 플레이 콘솔 > 앱 무결성 > 업로드 키 재설정 요청으로 새 키 등록(며칠 걸림) |
| 빌드 산출물(AAB·APK) | 각 앱 `build/` | 다시 빌드하면 된다 |
| 리뷰용 그림·시안 | Windows `Downloads/appbox_icons/` | 확정본은 각 앱 `assets/`, `store/`에 이미 있다 |

키 경로는 appbox 기준 상대 경로(`noise_meter/android/app/build.gradle.kts`의 `keyDir = file("../../../keys")`, properties의 `storeFile=noise_meter-upload.jks`)라 폴더 위치가 달라도 된다. 키가 없으면 릴리스 빌드는 디버그 키로 서명되니 **스토어에 올릴 AAB는 키를 옮긴 뒤 빌드**.

## 2. 개발 환경
- WSL2(우분투) + Flutter 3.44 이상(`~/flutter`), Android SDK(`~/Android/Sdk`), Java 17. 경로가 다르면 각 앱 `android/local.properties`가 처음 빌드 때 새로 생긴다.
- 각 앱 폴더에서 `flutter pub get` → `flutter test` → `flutter build appbundle --release`.
- 화면 골든·스토어 그림용 폰트: `~/.local/share/fonts/`에 Noto Sans KR(Regular·Bold, Bold는 `gfonts/` 아래)이 있어야 한다. 경로는 홈 폴더 기준이라 사용자 이름이 달라도 된다. 화면 시안 캡처 `tools/shot.cjs`는 `~/tools/uidriver`의 playwright-core와 `~/.cache/ms-playwright` 크로미움을 쓴다.
- 스토어 스크린샷 다시 만들기: `STORE=1 flutter test --update-goldens test/screens_test.dart` 뒤 `python3 store/make_store_images.py`(Pillow 필요).
- 아이콘: `python3 tools/make_icon_assets.py <원본.png> <앱폴더> [비율]` 뒤 `dart run flutter_launcher_icons`.
- 실기기: 윈도우 scrcpy에 딸린 adb로 무선 디버깅(`adb pair ip:port 코드` → `adb connect ip:port`). 포트는 매번 바뀐다.
- 에뮬레이터 `Tester_Play` 실행법은 [04-release-pipeline.md](04-release-pipeline.md) 3절.

## 3. 브라우저 자동화
- **Aside**(플레이 콘솔·구글 그룹스·애드몹 = 폼다 프로필, 카페 = 제이퍼 프로필): 실행법은 [04-release-pipeline.md](04-release-pipeline.md) 5절. 새 PC에 Aside를 깔고 같은 구글 계정으로 로그인한 프로필 ID를 그 표에 맞춰 고친다.
- **윈도우 크롬 자동화** `tools/chrome_job.sh <영어 프롬프트 파일>`: 새 창을 열어 그 창만 쓰고 닫는다. 윈도우 사용자 폴더가 다르면 스크립트의 `WINUSER`만 바꾼다. 한글 값은 UTF-8(BOM) 파일로 만들어 프롬프트에서 Read하게 한다.
- Aside로 안 되는 콘솔 화면(데이터 보안 4단계, 트랙 국가 체크, 포그라운드 서비스 선언, 유튜브 스튜디오 입력)은 크롬 자동화로 한다. 파일 업로드(AAB·이미지·영상)는 Aside(스크립트에 base64로 넣어 `fs.writeFile` → filechooser `setFiles`).

## 4. 콘솔·외부 주소 (소음 측정기)
- 플레이 콘솔 개발자 ID [비공개:플레이 개발자 계정 ID], 앱 ID [비공개:플레이 콘솔 소음 측정기 앱 ID], 비공개 테스트 Alpha 트랙 ID [비공개:소음 측정기 비공개 테스트 Alpha 트랙 ID]
- 개인정보처리방침(노션): https://intelligent-microwave-619.notion.site/4407bad770ff80d9a8a6d81f96458ad4
- 포그라운드 서비스 시연 영상(러브타로 유튜브, 일부공개): [비공개:소음 측정기 FGS 시연 영상(러브타로 유튜브 일부공개)]
- 버전 코드 1은 이미 콘솔에 올라갔다. 다음 AAB는 `pubspec.yaml`의 `version: 1.0.x+2`부터.

## 5. 집 PC에서 한 것 (2026-12-26)
- Flutter는 프로젝트를 만든 버전(3.44.7, 커밋 84fc5cb)에 맞춘다. 최신(3.50)은 Gradle 9.3.1 이상을 요구해 빌드가 깨진다. `git clone --depth 1 -b stable https://github.com/flutter/flutter.git ~/flutter` 뒤 `git fetch --depth 1 origin 84fc5cbb223bc12f83d65b647ff8a56caf779ffd && git checkout 84fc5cb…`.
- sudo가 없어 `unzip`이 없으면 Flutter가 멈춘다 → `apt-get download unzip && dpkg -x` 로 꺼내 `~/.local/bin/unzip`에 둠.
- 폰트: 구글 폰트 CSS(`fonts.googleapis.com/css2?family=Noto+Sans+KR:wght@400;700`)의 ttf 두 개를 `~/.local/share/fonts/NotoSansKR-Regular.ttf`, `gfonts/NotoSansKR-Bold.ttf`로 받으면 기존 골든과 그대로 맞는다.
- Aside가 없으면 콘솔·키워드사운드는 **별도 프로필 윈도우 크롬**으로: `chrome.exe --user-data-dir=C:\Users\<사용자>\appbox-chrome --remote-debugging-port=9333` 으로 새 창을 띄우고(평소 크롬은 끄지 않음), 그 창에서 사용자가 한 번 로그인. 윈도우 쪽 `node`로 `http://127.0.0.1:9333`(CDP)에 붙어 읽는다(WSL에서는 윈도우 127.0.0.1에 못 붙음). 스크립트는 `C:\Users\<사용자>\appbox-cdp\`(git 밖).
