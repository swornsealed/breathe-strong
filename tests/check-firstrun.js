// The first run: a short set-up, and in the phone app "Record tonight" as the first thing to do.
//   node tests/check-firstrun.js
const assert = require('assert');
const { open } = require('./harness');
const ok = m => console.log('  ok  ' + m);
const text = async app => (await app.page.innerText('#view')).replace(/\s+/g, ' ');
const inc = (t, s) => t.toLowerCase().includes(s.toLowerCase()); // headings are drawn in capitals
const inApp = app => app.page.evaluate(() => { window.__msgs = []; window.BSNative = { postMessage: m => window.__msgs.push(m) }; });

(async () => {
  // ----- in a browser: four choices, the score source still asked, no start date -----
  let app = await open(null, null, { rawState: '', rows: true });
  let t = await text(app);
  assert.ok(inc(t, 'Four quick choices') && inc(t, '4 · Snore score') && inc(t, 'SnoreLab app'));
  assert.ok(!/Start date|Tip: log your snore score/i.test(t) && !(await app.page.$('#start')));
  await app.page.click('[data-act=setup][data-v=go]');
  assert.deepStrictEqual(await app.ev('[S.profile.scoreSrc,S.profile.start]'), ['snorelab', await app.ev('TODAY()')]);
  await app.page.check('#ackok'); await app.page.click('[data-act=ack]');
  t = await text(app);
  assert.ok(inc(t, 'Log last night') && !inc(t, 'Record your first night'));
  ok('in a browser set-up asks four things, starts the program today and Home still says Log last night');
  assert.deepStrictEqual(app.errors, []); await app.close();

  // ----- in the phone app: three choices, the recorder is the source -----
  app = await open(null, null, { rawState: '', rows: true });
  await inApp(app); await app.ev('render()');
  t = await text(app);
  assert.ok(inc(t, 'Three quick choices') && inc(t, '1 · Your path') && inc(t, '2 · Where you’ll train') && inc(t, '3 · Breathing trainer'));
  assert.ok(inc(t, 'Where you are') && inc(t, 'Has anyone seen you stop breathing'), 'the region and the safety question stay');
  assert.ok(!/Snore score|SnoreLab|Start date/i.test(t.replace('recorder scores your snoring', '')) && !(await app.page.$('[name=src]')) && !(await app.page.$('#start')));
  await app.page.click('[data-act=setup][data-v=go]');
  assert.deepStrictEqual(await app.ev('[S.profile.scoreSrc,S.profile.start,S.profile.path,S.profile.equip,S.profile.imt,S.profile.quickFlag]'), ['app', await app.ev('TODAY()'), 'snorer', 'gym', 'no', null]);
  ok('in the phone app set-up asks three things; the recorder is the score source and the program starts today');

  await app.page.check('#ackok'); await app.page.click('[data-act=ack]');
  t = await text(app);
  assert.ok(inc(t, 'Tonight Record your first night') && inc(t, 'Record tonight') && !inc(t, 'Log last night'), t.slice(0, 300));
  assert.ok((await app.page.$eval('#firstrec', e => e.getBoundingClientRect().top)) < 300, 'the card is near the top of Home');
  await app.page.click('#firstrec [data-act=nativerec]');
  assert.deepStrictEqual(await app.page.evaluate(() => window.__msgs), ['recorder']);
  ok('Home opens with "Record your first night", and its button opens the recorder');

  await app.ev("go('day')"); t = await text(app);
  assert.ok(!inc(t, 'Log last night') && !inc(t, 'Log it') && /Next up · \d+ min/i.test(t), t.slice(0, 300));
  ok('Train goes straight to the next session: there is no night to log yet');
  await app.ev("V={s:'hsleep'};render()"); t = await text(app);
  assert.ok(/‹ Home SLEEP Record tonight/i.test(t));
  ok('the Sleep row says Record tonight');

  // ----- once a night exists, everything is as before -----
  await app.page.evaluate(d => window.bsRecorder.score(d, 27), await app.ev('TODAY()'));
  await app.ev("V={s:'today'};render()"); t = await text(app);
  assert.ok(!inc(t, 'Record your first night') && !(await app.page.$('#firstrec')));
  await app.setDay(1); await app.ev("V={s:'today'};render()"); t = await text(app);
  assert.ok(inc(t, 'Last night 27') && !inc(t, 'Record your first night'));
  await app.setDay(2); await app.ev("go('day')"); t = await text(app);
  assert.ok(inc(t, 'Log last night') && inc(t, 'Log it'));
  ok('after the first recorded night the card goes, and a night that was not logged is asked for as before');

  // ----- a man whose score comes from another app is never told to record -----
  await app.ev("S.nights={};S.profile.scoreSrc='snorelab';save();V={s:'today'};render()"); t = await text(app);
  assert.ok(inc(t, 'Log last night') && !inc(t, 'Record your first night'));
  ok('with SnoreLab as the score source Home is unchanged');
  assert.deepStrictEqual(app.errors, []); await app.close();
  console.log('first run: all checks passed');
})().catch(e => { console.error(e); process.exit(1); });
