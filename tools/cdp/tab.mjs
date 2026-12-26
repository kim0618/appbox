// usage: node tab.mjs <urlSubstring> <js-expression-file|-> [waitms]
import fs from 'fs';
const [sub, file, wait='0'] = process.argv.slice(2);
const list = await (await fetch('http://127.0.0.1:9333/json/list')).json();
const page = list.find(t => t.type === 'page' && t.url.includes(sub));
if (!page) { console.log('NOTAB'); process.exit(0); }
const ws = new WebSocket(page.webSocketDebuggerUrl); let id=0; const p={};
ws.onmessage=e=>{const m=JSON.parse(e.data); p[m.id]?.(m)}; await new Promise(r=>ws.onopen=r);
const ev = expr => new Promise(res=>{p[++id]=m=>res(m.result?.result?.value ?? m.result?.exceptionDetails?.exception?.description); ws.send(JSON.stringify({id,method:'Runtime.evaluate',params:{expression:expr,returnByValue:true,awaitPromise:true}}))});
await new Promise(r=>setTimeout(r,+wait));
console.log(await ev(fs.readFileSync(file,'utf8')));
ws.close(); setTimeout(()=>process.exit(0),100);
