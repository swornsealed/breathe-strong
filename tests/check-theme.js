// The white and dark versions, and the Light / Dark / Auto choice on Me.
//   node tests/check-theme.js
const assert = require('assert');
const { open } = require('./harness');
const ok = m => console.log('  ok  ' + m);

(async () => {
  // a phone set to dark: Auto gives the dark version
  let app = await open({}, null, { rows: true });
  const theme = () => app.ev('document.documentElement.dataset.theme');
  const bg = () => app.page.evaluate(() => getComputedStyle(document.body).backgroundColor);
  const pressed = () => app.page.$$eval('.thseg button[data-act=theme]', bs => bs.filter(b => b.getAttribute('aria-pressed') === 'true').map(b => b.textContent).join());
  await app.ev("go('hme')");
  assert.strictEqual(await theme(), 'dark'); assert.strictEqual(await bg(), 'rgb(15, 17, 21)');
  assert.deepStrictEqual(await app.page.$$eval('.thseg button[data-act=theme]', bs => bs.map(b => b.textContent)), ['Light', 'Dark', 'Auto']);
  assert.strictEqual(await pressed(), 'Auto');
  ok('a phone in dark mode gets the dark version, with Auto chosen');

  await app.page.click('.thseg button:text-is("Light")');
  assert.strictEqual(await theme(), 'light'); assert.strictEqual(await bg(), 'rgb(240, 242, 245)'); assert.strictEqual(await pressed(), 'Light');
  assert.strictEqual(await app.ev("localStorage.getItem('bs-theme')"), 'light');
  assert.strictEqual(await app.ev('V.s'), 'hme');
  ok('Light turns the page white at once, stays on Me, and is remembered');

  // text can be read on white: the screen titles and the rank name
  for (const v of ['today', 'hsleep', 'day', 'hprog', 'hme', 'missions']) {
    await app.ev(`go('${v}')`);
    const low = await app.page.evaluate(() => {
      const P = c => c.match(/[\d.]+/g).map(Number), lum = ([r, g, b]) => { const f = x => { x /= 255; return x <= .03928 ? x / 12.92 : ((x + .055) / 1.055) ** 2.4; }; return .2126 * f(r) + .7152 * f(g) + .0722 * f(b); };
      const out = [], w = document.createTreeWalker(document.querySelector('#view'), NodeFilter.SHOW_TEXT);
      for (let n; n = w.nextNode();) {
        const el = n.parentElement; if (!n.textContent.trim() || !el.getClientRects().length || el.closest('svg')) continue;
        let b = [255, 255, 255]; for (let e = el; e; e = e.parentElement) { const cs = getComputedStyle(e); if (cs.backgroundImage !== 'none') { b = null; break; } const c = P(cs.backgroundColor); if (c.length < 4 || c[3] > .5) { b = c; break; } }
        if (!b || b.length < 3 || b[0] < 200) continue; // only text sitting on a pale surface
        const a = lum(P(getComputedStyle(el).color)), z = lum(b), r = (Math.max(a, z) + .05) / (Math.min(a, z) + .05);
        if (r < 3) out.push(n.textContent.trim().slice(0, 30) + ' ' + r.toFixed(1));
      }
      return out;
    });
    assert.deepStrictEqual(low, [], v + ' has pale text on white');
  }
  ok('nothing on the main screens is pale-on-white');

  await app.ev("go('hme')"); await app.page.click('.thseg button:text-is("Dark")');
  assert.strictEqual(await theme(), 'dark'); assert.strictEqual(await app.ev("localStorage.getItem('bs-theme')"), 'dark');
  await app.page.click('.thseg button:text-is("Auto")');
  assert.strictEqual(await theme(), 'dark'); assert.strictEqual(await app.ev("localStorage.getItem('bs-theme')"), null);
  ok('Dark and Auto switch back');
  await app.close();

  // a phone set to light: Auto gives the white version, and Dark overrides it
  app = await open({}, null, { rows: true, light: true });
  await app.ev("go('hme')");
  assert.strictEqual(await theme(), 'light'); assert.strictEqual(await pressed(), 'Auto');
  await app.page.click('.thseg button:text-is("Dark")');
  assert.strictEqual(await theme(), 'dark'); assert.strictEqual(await bg(), 'rgb(15, 17, 21)');
  ok('a phone in light mode gets the white version on Auto, and Dark overrides it');
  await app.close();
  console.log('theme: all passed');
})().catch(e => { console.error(e); process.exit(1); });
