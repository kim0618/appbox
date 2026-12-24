import gplay from 'google-play-scraper';
import fs from 'fs';
const K={증명사진:'증명사진',소음측정:'소음 측정기',줄자:'줄자',모자이크:'모자이크',타임스탬프:'타임스탬프 카메라'};
const sleep=ms=>new Promise(r=>setTimeout(r,ms));const out={};
for(const [k,kw] of Object.entries(K)){
  const r=await gplay.search({term:kw,lang:'ko',country:'kr',num:4});out[k]=[];
  for(const a of r){
    try{const d=await gplay.app({appId:a.appId,lang:'ko',country:'kr'});
    const rv=await gplay.reviews({appId:a.appId,lang:'ko',country:'kr',sort:gplay.sort.NEWEST,num:150});
    const L=rv.data||[];const low=L.filter(x=>x.score<=2).map(x=>x.text.replace(/\s+/g,' ').slice(0,110));
    out[k].push({title:d.title,dev:d.developer,max:d.maxInstalls,score:d.score,ratings:d.ratings,ad:d.adSupported,iap:d.IAPRange,n:L.length,lowN:low.length,low:low.slice(0,10)});}catch(e){console.error(e.message)}
    await sleep(300)}
}
fs.writeFileSync('rv.json',JSON.stringify(out,null,1));
