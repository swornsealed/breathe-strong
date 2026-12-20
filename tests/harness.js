// Test harness for the single-file app. It never edits index.html on disk:
// the page is served from memory with two test-only injections,
//   1. an eval hook placed inside the app's closed block, so tests can read its internals
//   2. a controllable clock, so any program day can be inspected without waiting
// Run from the repository root:  node tests/check-plan.js
const http = require('http'), fs = require('fs'), path = require('path');
const { chromium } = require('playwright');

const ROOT = path.join(__dirname, '..');
const ANCHOR = '/* ---------- helpers ---------- */';
const START = '2026-01-05'; // a Monday, so program weeks line up with calendar weeks

function appHtml() {
  const html = fs.readFileSync(path.join(ROOT, 'index.html'), 'utf8');
  if (html.split(ANCHOR).length !== 2) throw new Error('Harness anchor not found exactly once in index.html');
  return html.replace(ANCHOR, 'window.__bsEval=s=>eval(s);\n' + ANCHOR);
}

// opts.rawState: exact string to place in saved data (for upgrade tests). opts.year52:false gives the original 24-week behaviour.
// opts.ack:false shows the one-time safety notice instead of accepting it.
// opts.moments:true lets the promotion overlay and banners show; without it they stay off, so tests that jump stages are not interrupted.
// opts.rows:true gives the rows layout (the default in the app); without it tests run on the tab layout they were written for.
async function open(profile, checks, opts) {
  opts = opts || {};
  const html = appHtml();
  const server = http.createServer((q, r) => { r.writeHead(200, { 'content-type': 'text/html; charset=utf-8' }); r.end(html); });
  await new Promise(ok => server.listen(0, '127.0.0.1', ok));
  const browser = await chromium.launch();
  // opts.viewport and opts.scale are for pictures (store screenshots); tests use the defaults
  // The dark version is what the suites describe; a suite asks for the white one with { light: true }.
  const ctx = await browser.newContext({ viewport: opts.viewport || { width: 390, height: 780 }, deviceScaleFactor: opts.scale || 1, colorScheme: opts.light ? 'light' : 'dark' });
  await ctx.route(u => !u.href.startsWith('http://127.0.0.1'), route => route.abort()); // no network: fonts, sign-in
  const state = { v: 1, at: 1, ack: { v: 1, date: START }, health: null, nights: {}, done: {}, sessions: [], weekly: {}, imtLevel: 4, imtEasy: 0,
    checks: checks || {}, profile: Object.assign({ start: START, scoreSrc: 'snorelab', path: 'snorer', equip: 'gym', imt: 'yes', quickFlag: null, gpOk: false, airMode: 'full' /* the plan snapshots are of the full routine; check-airway-ui covers the default */ }, profile || {}) };
  await ctx.addInitScript(([st, raw, y52, now, rows, moments]) => {
    const D = Date; window.__bsNow = now;
    class F extends D { constructor(...a) { a.length ? super(...a) : super(window.__bsNow); } static now() { return window.__bsNow; } }
    window.Date = F;
    try {
      if (!localStorage.getItem('bs-local')) { // first load only, so reloads keep whatever the app saved
        localStorage.setItem('bs-local', '1');
        if (raw !== '') localStorage.setItem('bs-state', raw == null ? JSON.stringify(st) : raw);
        if (y52 === false) localStorage.setItem('bs-year52', '0'); // original 24-week behaviour
        if (!moments) localStorage.setItem('bs-moments', '0');
        if (!rows) localStorage.setItem('bs-rows', '0');           // the tab layout, unless a test asks for the rows layout
      }
    } catch (e) {}
  }, [state, opts.rawState === undefined ? null : opts.rawState, opts.year52 === false ? false : true, new Date(2026, 0, 5, 12).getTime() + (opts.day || 0) * 864e5, opts.rows === true, opts.moments === true]);
  const page = await ctx.newPage();
  const errors = []; page.on('pageerror', e => errors.push(e.message));
  await page.goto('http://127.0.0.1:' + server.address().port + '/');
  await page.waitForFunction(() => typeof window.__bsEval === 'function');
  // the one-time safety notice (S.ack) is accepted up front so tests start on the app itself; opts.ack:false keeps the notice
  if (opts.ack !== false) await page.evaluate(() => window.__bsEval("if(S&&S.profile&&(!S.ack||S.ack.v<ACKV)){S.ack={v:ACKV,date:TODAY()};save();render()}"));
  const day0 = new Date(2026, 0, 5, 12).getTime();
  return {
    page, errors,
    ev: code => page.evaluate(c => window.__bsEval(c), code),
    setDay: n => page.evaluate(ms => { window.__bsNow = ms; }, day0 + n * 864e5), // n = days since program start
    close: async () => { await browser.close(); server.close(); },
  };
}
module.exports = { open, START };
