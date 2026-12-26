# 별도 프로필 크롬 읽기 도구 (Aside 없는 PC용)

평소 크롬은 끄지 않고, 디버그 포트를 연 **별도 프로필 크롬 창**을 하나 더 띄워 읽는다. 자세한 배경은 docs/07-new-pc.md 5절.

1. 이 폴더의 .mjs를 윈도우 쪽 폴더(예: `C:\Users\<사용자>\appbox-cdp\`)로 복사(윈도우 node로 돌려야 127.0.0.1:9333에 붙음).
2. 크롬 띄우기(처음 한 번은 그 창에서 사용자가 구글 로그인):
   `powershell.exe -NoProfile -Command "Start-Process 'C:\Program Files\Google\Chrome\Application\chrome.exe' -ArgumentList '--user-data-dir=C:\Users\<사용자>\appbox-chrome','--remote-debugging-port=9333','--no-first-run','https://play.google.com/console/'"`
3. 쓰기(모두 읽기 위주):
   - `node cdp.mjs text` 지금 탭 글자 / `node cdp.mjs goto <주소> [대기ms]` 이동 후 글자
   - `node links.mjs` 지금 탭의 콘솔 링크 목록
   - `node click.mjs "<글자>" [대기ms]` 그 글자 버튼 누르기(계정 선택 같은 이동용. 저장·제출 버튼에 쓰지 말 것)
   - `node tab.mjs <주소 일부> <js파일> [대기ms]` 주소에 그 글자가 든 탭에서 js 실행(키워드사운드 대량 조회에 사용)
- 콘솔 출력에 개발자·앱 ID가 나온다. 문서·커밋에 옮기지 말 것(`[비공개:…]` 규칙).
