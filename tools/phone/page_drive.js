// The REAL phone controller page in a headless phone-sized Chromium, joined to a
// test game and played with taps the way a thumb would. Finds JavaScript errors in
// the page, checks each screen draws, saves a screenshot per screen and (with
// --video) a recording of the phone for the record-and-critique loop.
//
//   node tools/phone/page_drive.js --url http://127.0.0.1:8080/?k=1234 --out DIR
//        [--job poker] [--secs 120] [--video] [--name phone]
//
// The game must run with --phonetest (scripts/phone_test.gd); tools/phone/audit.py
// starts this for you with --page. Prints one JSON line at the end:
// {"ok": bool, "p": n, "screens": [...], "errors": [...], "checks": [[ok, id, what, detail]], ...}
// Needs Playwright (pre-installed in cloud sessions: require('playwright')).
const path = require('path');
const fs = require('fs');

function arg(name, def) {
  const i = process.argv.indexOf('--' + name);
  if (i < 0) return def;
  const v = process.argv[i + 1];
  return v === undefined || v.startsWith('--') ? true : v;
}

const url = arg('url', 'http://127.0.0.1:8080/');
const out = arg('out', '/tmp/phone-page');
const job = arg('job', '');
const secs = parseFloat(arg('secs', '90'));
const video = !!arg('video', false);
const name = arg('name', 'phone');
fs.mkdirSync(out, { recursive: true });

const checks = [];
function check(ok, id, what, detail) { checks.push([!!ok, id, what, detail === undefined ? '' : String(detail)]); }
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));

(async () => {
  let chromium;
  try { ({ chromium } = require('playwright')); } catch (e) {
    console.log(JSON.stringify({ ok: false, errors: ['playwright not installed: ' + e.message], checks: [] }));
    process.exit(2);
  }
  const browser = await chromium.launch();
  const ctx = await browser.newContext({
    viewport: { width: 844, height: 390 }, deviceScaleFactor: 2, isMobile: true, hasTouch: true,
    userAgent: 'Mozilla/5.0 (iPhone; CPU iPhone OS 17_0 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.0 Mobile/15E148 Safari/604.1',
    recordVideo: video ? { dir: out, size: { width: 844, height: 390 } } : undefined,
  });
  const page = await ctx.newPage();
  const errors = [];
  page.on('pageerror', (e) => errors.push('pageerror: ' + e.message));
  // (Chrome's "blocked navigator.vibrate before a tap" is the browser, not the page)
  page.on('console', (m) => { if (m.type() === 'error' && !m.text().includes('navigator.vibrate')) errors.push('console: ' + m.text()); });
  page.on('dialog', (d) => { errors.push('dialog: ' + d.message()); d.dismiss().catch(() => {}); });
  // (the page's own messages, both ways, for the report)
  const wsLog = [];
  page.on('websocket', (ws) => {
    ws.on('framesent', (f) => { if (wsLog.length < 3000) wsLog.push(['out', String(f.payload).slice(0, 200)]); });
    ws.on('framereceived', (f) => { const s = String(f.payload); if (!s.startsWith('I ') && wsLog.length < 3000) wsLog.push(['in', s.slice(0, 200)]); });
  });
  const shots = {};
  async function shot(tag) {
    const f = path.join(out, `${name}_${tag}.png`);
    await page.screenshot({ path: f }).catch(() => {});
    shots[tag] = f;
  }
  // A thumb: press the middle of an element, hold, let go
  async function press(sel, ms = 120) {
    // (the first one that's on screen: some buttons are on more than one page)
    let el = null;
    for (const h of await page.$$(sel)) { if (await h.isVisible()) { el = h; break; } }
    if (!el) return false;
    const b = await el.boundingBox();
    if (!b) return false;
    await page.mouse.move(b.x + b.width / 2, b.y + b.height / 2);
    await page.mouse.down();
    await sleep(ms);
    await page.mouse.up();
    return true;
  }

  await page.goto(url, { waitUntil: 'load' });
  await sleep(1000);
  // The gate a real phone taps first (it goes full screen)
  const gated = await press('#gate .go', 100);
  check(gated, 'page.gate', 'the page opens on TAP TO JOIN THE CREW, and the tap goes through');
  await sleep(1000);
  await shot('joined');
  // Joined: the big P badge
  const pnum = await page.evaluate(() => (document.getElementById('jbig') || {}).textContent || '').catch(() => '');
  check(/^P\d$/.test(pnum), 'page.join', 'the page joined the game and showed its P number', pnum);
  await page.waitForSelector('#lobby.on, #play.on', { timeout: 20000 }).catch(() => {});
  await shot('lobby');
  const jobs = await page.$$eval('#ljobs .job', (els) => els.map((e) => [e.dataset.id, e.className])).catch(() => []);
  check(jobs.length >= 6, 'page.lobby_jobs', 'the crew page lists every job as a tile', jobs.length);
  if (job) {
    await press(`#ljobs .job[data-id="${job}"]`);
    await sleep(800);
    const mine = await page.$$eval('#ljobs .job.mine', (els) => els.map((e) => e.dataset.id)).catch(() => []);
    check(mine.includes(job), 'page.pick', `tapping the ${job} tile puts you on it`, mine.join(','));
  }
  // Hold LOCK IN for its 0.8 s
  await press('#lockgo', 1000);
  // (locked in, or already on site when they were the last to lock)
  const locked = await page.waitForSelector('#locked.on, #play.on', { timeout: 5000 }).then(() => true).catch(() => false);
  check(locked, 'page.lock', 'holding LOCK IN locks you in');
  await shot('locked');
  const onPlay = await page.waitForSelector('#play.on', { timeout: 300000 }).then(() => true).catch(() => false);
  check(onPlay, 'page.play', 'the page goes to the play screen when the day starts');
  await sleep(1500);
  await shot('play');
  const ticket = await page.evaluate(() => ({
    name: (document.querySelector('#ticket') || {}).innerText || '',
    steps: document.querySelectorAll('#steps .st').length,
  })).catch(() => ({ name: '', steps: 0 }));
  check(ticket.name.trim().length > 10, 'page.ticket', 'the job ticket shows on the play screen', ticket.name.slice(0, 80).replace(/\n/g, ' / '));
  check(ticket.steps >= 1, 'page.steps', 'the ticket draws its step list', ticket.steps);
  // Play: press what pulses (hold the ones with a fill bar), let go when it says so
  const seen = {};
  let presses = 0, holds = 0;
  const end = Date.now() + secs * 1000;
  let last = '';
  while (Date.now() < end) {
    const s = await page.evaluate(() => {
      const out = [];
      for (const b of ['A', 'B', 'X', 'Y']) {
        const el = document.getElementById(b);
        if (el && el.classList.contains('cue')) out.push([b, el.classList.contains('hold'), (el.querySelector('.verb b') || {}).textContent || '', el.classList.contains('urgent')]);
      }
      return { cues: out, pause: !!document.querySelector('#play.on') && /SMOKO/.test((document.getElementById('tk') || {}).textContent || '') };
    }).catch(() => ({ cues: [] }));
    const tag = s.pause ? 'pause' : (s.cues.length ? 'cue' : 'idle');
    if (tag !== last) { last = tag; if (!shots['play_' + tag]) await shot('play_' + tag); }
    if (s.cues.length) {
      s.cues.sort((a, b) => (b[3] - a[3]));
      const [b, hold, verb] = s.cues[0];
      seen[b + ' ' + verb] = (seen[b + ' ' + verb] || 0) + 1;
      if (/let go|stop/i.test(verb)) { await sleep(150); continue; }
      if (hold) { holds++; await press('#' + b, 1200); } else { presses++; await press('#' + b, 120); }
    }
    await sleep(250);
  }
  // The pause button on the phone opens Smoko, and B gets back to work
  await press('.pausebtn', 100);
  await sleep(1000);
  const tk = await page.evaluate(() => (document.getElementById('tk') || {}).textContent || '').catch(() => '');
  check(/SMOKO/.test(tk), 'page.pause', 'the phone\'s pause button shows Smoko on the phone', tk);
  await shot('pause');
  await press('#B', 120);
  await sleep(1000);
  const tk2 = await page.evaluate(() => (document.getElementById('tk') || {}).textContent || '').catch(() => '');
  check(!/SMOKO/.test(tk2), 'page.unpause', 'B on the phone gets back to work', tk2);
  // The swap list opens from the ticket's head and lists the jobs
  await press('#thead', 100);
  await sleep(600);
  const swapN = await page.$$eval('#jobs .job', (els) => els.length).catch(() => 0);
  check(swapN >= 6, 'page.swaplist', 'tapping the ticket opens the swap list with every job', swapN);
  await shot('swap');
  await press('#swapx', 100);
  // The wallet: the turning ute comes as one set and the page spins it itself
  await press('#walletbtn', 100);
  await sleep(400);
  // (on the Utes tab: "Your ute" is empty till they've bought one)
  await press('#wallet .tabs button[data-tab="utes"]', 100);
  await page.waitForSelector('#wallet canvas.uteimg', { timeout: 10000 }).catch(() => {});
  await sleep(600);
  const px = async () => page.evaluate(() => {
    const cv = document.querySelector('#wallet canvas.uteimg');
    if (!cv) return null;
    const d = cv.getContext('2d').getImageData(cv.width >> 1, cv.height >> 1, 1, 1).data;
    return [d[0], d[1], d[2]];
  }).catch(() => null);
  const p0 = await px();
  await sleep(1500);
  const p1 = await px();
  check(!!p0, 'page.ute_set', 'the wallet shows the turning ute from the game\'s set', p0 ? p0.join(',') : 'no picture');
  check(!!p0 && !!p1 && p0.join() !== p1.join(), 'page.ute_spin', 'and the page spins it by itself', (p0 || []).join(',') + ' -> ' + (p1 || []).join(','));
  const fps = await page.evaluate(() => new Promise((r) => { let n = 0; const t0 = performance.now(); const f = () => { n++; if (performance.now() - t0 < 1000) requestAnimationFrame(f); else r(n); }; requestAnimationFrame(f); })).catch(() => 0);
  check(fps >= 30, 'page.ute_smooth', 'the page keeps up while it spins (frames a second)', fps);
  await shot('wallet');
  await press('#wx', 100);
  await sleep(300);
  check(errors.length === 0, 'page.errors', 'no JavaScript errors in the page', errors.slice(0, 3).join(' | '));
  const vid = page.video();
  await ctx.close();
  let videoPath = '';
  if (vid) { try { videoPath = await vid.path(); const to = path.join(out, `${name}.webm`); fs.renameSync(videoPath, to); videoPath = to; } catch (e) {} }
  await browser.close();
  fs.writeFileSync(path.join(out, `${name}_ws.json`), JSON.stringify(wsLog));
  console.log(JSON.stringify({ ok: checks.every((c) => c[0]), p: pnum, checks, errors, asked: seen, presses, holds, shots, video: videoPath }));
})().catch((e) => { console.log(JSON.stringify({ ok: false, errors: ['driver: ' + e.message], checks })); process.exit(1); });
