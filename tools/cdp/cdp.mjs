// usage: node cdp.mjs goto <url> | text | url
const [cmd, arg] = process.argv.slice(2);
const list = await (await fetch('http://127.0.0.1:9333/json/list')).json();
const page = list.find(t => t.type === 'page' && !t.url.startsWith('chrome'));
const ws = new WebSocket(page.webSocketDebuggerUrl);
let id = 0; const pending = {};
ws.onmessage = e => { const m = JSON.parse(e.data); if (pending[m.id]) { pending[m.id](m); delete pending[m.id]; } };
await new Promise(r => ws.onopen = r);
const send = (method, params = {}) => new Promise(r => { pending[++id] = r; ws.send(JSON.stringify({ id, method, params })); });
const ev = async expr => (await send('Runtime.evaluate', { expression: expr, returnByValue: true, awaitPromise: true })).result?.result?.value;
if (cmd === 'goto') { await send('Page.navigate', { url: arg }); await new Promise(r => setTimeout(r, +(process.argv[4] || 9000))); }
console.log('URL:', await ev('location.href'));
console.log(await ev('document.body.innerText'));
ws.close(); process.exit(0);
