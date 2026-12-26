const list = await (await fetch('http://127.0.0.1:9333/json/list')).json();
const page = list.find(t => t.type === 'page' && !t.url.startsWith('chrome'));
const ws = new WebSocket(page.webSocketDebuggerUrl); let id=0; const p={};
ws.onmessage=e=>{const m=JSON.parse(e.data); p[m.id]?.(m)}; await new Promise(r=>ws.onopen=r);
const r = await new Promise(res=>{p[++id]=res; ws.send(JSON.stringify({id,method:'Runtime.evaluate',params:{expression:`JSON.stringify([...document.querySelectorAll('a[href]')].map(a=>a.innerText.trim().slice(0,40)+' | '+a.href).filter(s=>s.includes('console')))`,returnByValue:true}}))});
console.log(r.result.result.value); ws.close(); setTimeout(()=>process.exit(0),100);
