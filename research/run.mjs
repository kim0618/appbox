import gplay from 'google-play-scraper';
import fs from 'fs';
const K = {
 유틸:['손전등','QR코드 스캐너','소음 측정기','서버 시간','LED 전광판','수평계','줄자','나침반','단위 변환기','계산기','리모컨','글자수 세기','맞춤법 검사기','로또 번호 생성기','돋보기'],
 생산성:['시간표 플래너','투두 리스트','교대근무 달력','메모 위젯','습관 체크','공부 타이머','뽀모도로'],
 라이프:['디데이','전역일 계산기','만세력','알람','더치페이','사다리 타기','주차 위치 기록','룰렛 돌리기'],
 건강:['몸무게 기록','생리 주기','물 마시기 알림','만보기','금연','간헐적 단식','혈압 기록','약 알림'],
 금융:['가계부','연봉 실수령액 계산기','대출 이자 계산기','적금 이자 계산기','알바 급여 계산기','퇴직금 계산기'],
 사진:['증명사진','타임스탬프 카메라','모자이크','네컷 프레임'],
 교육:['운전면허 필기','컴활 필기','한국사 능력 검정','영단어 암기','자격증 기출문제'],
 음악:['튜너','메트로놈'],
 운세:['타로','꿈해몽','오늘의 운세','사주'],
};
const sleep=ms=>new Promise(r=>setTimeout(r,ms));
const out=[];
for (const [cat,kws] of Object.entries(K)) for (const kw of kws) {
  let res=[];
  try { res = await gplay.search({term:kw, lang:'ko', country:'kr', num:8}); } catch(e){ console.error('S',kw,e.message); }
  for (const [i,a] of res.entries()) {
    try {
      const d = await gplay.app({appId:a.appId, lang:'ko', country:'kr'});
      out.push({cat,kw,rank:i+1,id:d.appId,title:d.title,dev:d.developer,max:d.maxInstalls,min:d.minInstalls,rel:d.released,upd:d.updated,ad:d.adSupported,iap:d.offersIAP,price:d.price,score:d.score,ratings:d.ratings,genre:d.genre});
    } catch(e){ console.error('A',a.appId,e.message); }
    await sleep(150);
  }
  console.error('done',kw,res.length);
  fs.writeFileSync('out.json',JSON.stringify(out));
}
