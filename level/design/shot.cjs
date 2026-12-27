// 사용: node shot.cjs <html> <png> [w=412] [h=915]
// playwright-core와 크로미움을 이 PC(집, scratchpad)·원래 PC(~/tools/uidriver) 순서로 찾는다.
const fs = require('fs'), os = require('os'), path = require('path');
const mods = [os.homedir() + '/tools/uidriver/node_modules/playwright-core', '/tmp/claude-1000/s/148365321004/scratchpad/research/node_modules/playwright-core'];
const { chromium } = require(mods.find(m => fs.existsSync(m)) || 'playwright-core');
const exe = fs.readdirSync(os.homedir() + '/.cache/ms-playwright').filter(d => /^chromium-\d+$/.test(d)).sort().map(d => os.homedir() + `/.cache/ms-playwright/${d}/chrome-linux64/chrome`).reverse().find(p => fs.existsSync(p));
(async () => {
  const [, , inp, out, w = 412, h = 915] = process.argv;
  const b = await chromium.launch({ executablePath: exe, env: { ...process.env, LD_LIBRARY_PATH: os.homedir() + '/.local/emulib' } });
  const p = await b.newPage({ viewport: { width: +w, height: +h }, deviceScaleFactor: 2 });
  await p.goto('file://' + path.resolve(inp)); await p.waitForTimeout(800);
  await p.screenshot({ path: out }); await b.close(); console.log('saved', out);
})();
