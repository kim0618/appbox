import gplay from 'google-play-scraper';
import fs from 'fs';
const K=['stamp identifier','coin identifier','rock identifier','plant identifier','mushroom identifier','insect identifier','bird identifier','antique identifier','banknote identifier','card value scanner','wine scanner','fish identifier','shell identifier','vinyl record scanner','book value scanner','식물 이름 찾기','동전 가치','버섯 판별','곤충 판별'];
const sleep=ms=>new Promise(r=>setTimeout(r,ms));const out=[];
for(const kw of K){const ko=/[가-힣]/.test(kw);let r=[];try{r=await gplay.search({term:kw,lang:ko?'ko':'en',country:ko?'kr':'us',num:6})}catch(e){}
for(const [i,a] of r.entries()){try{const d=await gplay.app({appId:a.appId,lang:ko?'ko':'en',country:ko?'kr':'us'});out.push({kw,rank:i+1,title:d.title,dev:d.developer,max:d.maxInstalls,rel:d.released,ad:d.adSupported,iap:d.offersIAP,iapRange:d.IAPRange,score:d.score,ratings:d.ratings})}catch(e){}await sleep(150)}}
fs.writeFileSync('id.json',JSON.stringify(out));
