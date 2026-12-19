// Remind me on Home: one reminder for the next session, sent by the phone app. In a browser there is no button.
//   node tests/check-remind.js
const assert = require('assert');
const { open } = require('./harness');
const ok = m => console.log('  ok  ' + m);
(async () => {
  const app = await open({ equip: 'gym', level: { s: 'F', c: 'F' } }, null, { rows: true });
  await app.setDay(9 * 7 + 1); await app.ev("V={s:'today'};render()");
  assert.strictEqual(await app.page.locator('.hxrm').count(), 0); ok('in a browser there is no Remind me button');

  await app.page.evaluate(() => { window.__rm = []; window.BSNativeRemind = { postMessage: m => window.__rm.push(m) }; });
  await app.ev('render()');
  assert.strictEqual((await app.page.innerText('.hxrm')).trim(), 'Remind me');
  await app.page.click('.hxrm');
  let t = (await app.page.innerText('.rmsh')).replace(/\s+/g, ' ');
  assert.ok(/Remind me Breathing trainer · \d+ min/.test(t) && t.includes('In 15 minutes') && t.includes('In 1 hour') && t.includes('Choose a time') && t.includes('Cancel'), t);
  await app.page.click('.rmsh .rmc:text-is("Cancel")'); assert.strictEqual(await app.page.locator('.rmsh').count(), 0);
  assert.deepStrictEqual(await app.page.evaluate(() => window.__rm), []); ok('the sheet offers 15 minutes, an hour or a time, and Cancel sets nothing');

  await app.page.click('.hxrm'); const now = await app.page.evaluate(() => Date.now());
  await app.page.click('.rmsh [data-act="remindat"][data-v="15"]');
  const sent = JSON.parse((await app.page.evaluate(() => window.__rm))[0]);
  assert.ok(Math.abs(sent.at - (now + 15 * 60000)) < 5000 && sent.title === 'Breathe Strong' && /^Breathing trainer · \d+ min$/.test(sent.body), JSON.stringify(sent));
  assert.ok(!/snor/i.test(sent.title + sent.body));
  assert.ok(/^\d{1,2}:\d\d (am|pm)$/.test((await app.page.innerText('.hxrm')).trim())); ok('15 minutes asks the phone for one reminder and the button shows its time');

  await app.page.click('.hxrm'); await app.page.click('.rmsh [data-act="remindoff"]');
  assert.strictEqual((await app.page.evaluate(() => window.__rm)).pop(), 'cancel');
  assert.strictEqual((await app.page.innerText('.hxrm')).trim(), 'Remind me'); ok('the reminder can be removed');

  await app.page.click('.hxrm'); await app.page.click('.rmsh [data-act="remindat"][data-v="60"]');
  await app.page.evaluate(() => window.bsRemind.result('denied')); await app.page.waitForTimeout(100);
  assert.strictEqual((await app.page.innerText('.hxrm')).trim(), 'Remind me'); ok('if the phone refuses notifications, nothing is left showing as set');

  assert.deepStrictEqual(app.errors, []);
  await app.close();
  console.log('remind me: all checks passed');
})().catch(e => { console.error(e); process.exit(1); });
