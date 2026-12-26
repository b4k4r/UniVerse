// Screenshots every page of the legacy web app (device-only demo mode) at the
// emulator's viewport (Pixel 7 AVD: 1080x2400 at 420 dpi = 411x914 dp, dpr
// 2.625), for side-by-side parity checks with the Flutter app.
//   node tools/parity/legacy_shots.mjs <outDir>
import { spawn } from 'node:child_process';
import { mkdirSync, writeFileSync, mkdtempSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join, resolve } from 'node:path';

const out = resolve(process.argv[2] ?? 'parity/legacy');
mkdirSync(out, { recursive: true });
const pages = ['home','study','planner','campus','more','subjects','timetable','tasks','exams','doubts','notes',
  'marks','timer','calculator','budget','games','bucket','memories','profile','events','groups','polls','lost',
  'friends','shared','notices','suggestions'];
const url = 'file://' + resolve('legacy/dist/index.html');
const port = 9333;
const chrome = spawn('google-chrome', ['--headless=new', `--remote-debugging-port=${port}`, '--no-first-run',
  `--user-data-dir=${mkdtempSync(join(tmpdir(), 'uvchrome'))}`, '--allow-file-access-from-files', 'about:blank'],
  { stdio: 'ignore' });
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));
let target;
for (let i = 0; i < 50 && !target; i++) {
  await sleep(200);
  try { target = (await (await fetch(`http://127.0.0.1:${port}/json`)).json()).find((t) => t.type === 'page'); } catch {}
}
const ws = new WebSocket(target.webSocketDebuggerUrl);
await new Promise((r) => ws.addEventListener('open', r));
let n = 0; const waiting = new Map();
ws.addEventListener('message', (e) => { const m = JSON.parse(e.data); waiting.get(m.id)?.(m); waiting.delete(m.id); });
const send = (method, params = {}) => new Promise((r) => { const id = ++n; waiting.set(id, r); ws.send(JSON.stringify({ id, method, params })); });

await send('Emulation.setDeviceMetricsOverride', { width: 411, height: 914, deviceScaleFactor: 2.625, mobile: true });
await send('Page.enable');
await send('Page.navigate', { url });
await sleep(1500);
for (const p of pages) {
  await send('Runtime.evaluate', { expression: `go(${JSON.stringify(p)}); window.scrollTo(0,0);` });
  await sleep(350);
  const shot = await send('Page.captureScreenshot', { format: 'png' });
  writeFileSync(join(out, `${p}.png`), Buffer.from(shot.result.data, 'base64'));
}
ws.close(); chrome.kill();
console.log(`legacy screenshots → ${out}`);
