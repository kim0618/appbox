// 사용: node shot.cjs <html경로> <png경로> [가로=412] [세로=915]
const { chromium } = require(require('os').homedir()+'/tools/uidriver/node_modules/playwright-core');
const path = require('path');
(async () => {
  const [, , inp, out, w = 412, h = 915] = process.argv;
  const b = await chromium.launch({ executablePath: require('os').homedir()+'/.cache/ms-playwright/chromium-1223/chrome-linux64/chrome', env: { ...process.env, LD_LIBRARY_PATH: require('os').homedir()+'/.local/emulib' } });
  const p = await b.newPage({ viewport: { width: +w, height: +h }, deviceScaleFactor: 2 });
  await p.goto('file://' + path.resolve(inp)); await p.waitForTimeout(800);
  await p.screenshot({ path: out }); await b.close(); console.log('saved', out);
})();
