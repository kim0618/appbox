// usage: node click.mjs "<exact text>" [waitms]
const [txt, wait='9000'] = process.argv.slice(2);
const list = await (await fetch('http://127.0.0.1:9333/json/list')).json();
const page = list.find(t => t.type === 'page' && !t.url.startsWith('chrome'));
const ws = new WebSocket(page.webSocketDebuggerUrl); let id=0; const p={};
ws.onmessage=e=>{const m=JSON.parse(e.data); p[m.id]?.(m)}; await new Promise(r=>ws.onopen=r);
const ev = expr => new Promise(res=>{p[++id]=m=>res(m.result?.result?.value); ws.send(JSON.stringify({id,method:'Runtime.evaluate',params:{expression:expr,returnByValue:true}}))});
const ok = await ev(`(()=>{const t=${JSON.stringify(txt)};const els=[...document.querySelectorAll('*')].filter(e=>e.children.length===0&&e.textContent.trim()===t);if(!els.length)return 'NOTFOUND';let e=els[0];while(e&&!(e.tagName==='A'||e.tagName==='BUTTON'||e.getAttribute('role')))e=e.parentElement;(e||els[0]).click();return 'clicked '+(e||els[0]).tagName})()`);
console.log(ok);
await new Promise(r=>setTimeout(r,+wait));
console.log('URL:', await ev('location.href'));
console.log(await ev('document.body.innerText'));
ws.close(); setTimeout(()=>process.exit(0),100);
