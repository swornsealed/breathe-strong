// The run, the proof, personal bests, and the promotion overlay that marks a new rank.
//   node tests/check-moments.js
const assert = require('assert');
const { open } = require('./harness');
const ok = m => console.log('  ok  ' + m);

(async () => {
  const app = await open({}, null, { rows: true, moments: true });
  const count = days => app.ev(`(${JSON.stringify(days)}).forEach(n=>{const k=addD(S.profile.start,n);S.done[k]=Object.assign(S.done[k]||{},{routine:true,imt:true})});save();render()`);
  const night = (n, v) => app.ev(`S.nights[addD(S.profile.start,${n})]={snore:${v},src:'snorelab'}`);

  // ---- the first look settles quietly: no overlay for what he already had
  await app.ev("S.done[S.profile.start]={routine:true,imt:true};delete S.rw;save()");
  await app.setDay(1); await app.ev('render()');
  await app.page.waitForTimeout(100);
  assert.strictEqual(await app.page.locator('#promo,#bnr').count(), 0);
  assert.deepStrictEqual(await app.ev('S.rw.seen'), { i: 0, b: 1, s: 0, f: 0 });
  ok('the first look records where he is and shows nothing');

  // ---- a step inside a rank is a banner, not the overlay
  await app.setDay(3); await count([1, 2]);
  await app.page.waitForSelector('#bnr.show');
  assert.ok((await app.page.textContent('#bnr')).includes('Iron 4'), await app.page.textContent('#bnr'));
  assert.strictEqual(await app.page.locator('#promo').count(), 0);
  ok('a step inside a rank shows a banner');
  await app.page.evaluate(() => { const b = document.querySelector('#bnr'); if (b) b.remove(); });

  // ---- five counted days: Iron is done, Bronze is earned
  await app.setDay(5); await count([3, 4]);
  await app.page.waitForSelector('#promo');
  let txt = (await app.page.textContent('#promo')).replace(/\s+/g, ' ');
  assert.ok(txt.includes('Promotion') && txt.includes('Bronze') && txt.includes('Rank 2 of 6'), txt);
  assert.ok(txt.includes('Unlocked: Personal bests'), txt);
  assert.ok(txt.includes('Carry on'));
  assert.deepStrictEqual(await app.ev('[S.rw.promo.from,S.rw.promo.to]'), [0, 1]);
  ok('a new rank shows the promotion overlay, with what it opened and a Carry on button');

  // it stays: a re-draw or a reload does not lose it, and there is only ever one
  await app.ev('render()'); await app.ev('render()');
  assert.strictEqual(await app.page.locator('#promo').count(), 1);
  await app.page.reload(); await app.page.waitForFunction(() => typeof window.__bsEval === 'function');
  await app.page.waitForSelector('#promo');
  await app.setDay(5); await app.ev('render()'); // a reload puts the test clock back
  ok('it waits for him: it survives a re-draw and closing the app');

  await app.page.click('#promo [data-act=promook]', { force: true });
  assert.strictEqual(await app.page.locator('#promo').count(), 0);
  assert.strictEqual(await app.ev('S.rw.promo'), undefined);
  await app.ev('render()');
  assert.strictEqual(await app.page.locator('#promo').count(), 0);
  ok('Carry on closes it, and it does not come back');

  // ---- not in the middle of a session
  await app.ev("S.rw.promo={from:0,to:1,s:0,d:TODAY()};V={s:'routine'};rwShow()");
  assert.strictEqual(await app.page.locator('#promo').count(), 0);
  await app.ev("delete S.rw.promo;go('today')");
  ok('it never interrupts a session in progress');

  // ---- what rank opens
  await app.ev("go('pbs')");
  assert.ok(!(await app.page.textContent('#view')).includes('Opens at'));
  await app.ev("go('proof')");
  assert.ok((await app.page.textContent('#view')).includes('Opens at Silver'));
  await app.ev("go('hprog')");
  txt = (await app.page.textContent('#view')).replace(/\s+/g, ' ');
  assert.ok(txt.includes('Your run') && txt.includes('Personal bests') && txt.includes('Your proof'));
  ok('Bronze opens Personal bests; Your proof says it opens at Silver');

  // ---- the run: weeks with five counted days
  // week 1 (days 0-6) has 5. Week 2 (7-13): 5 days. Week 3 (14-20): only 3. Week 4 (21-27): 5.
  await count([7, 8, 10, 11, 13, 14, 15, 16, 21, 22, 23, 24, 25]);
  await app.setDay(28 + 2); await count([28, 29]);
  let ri = await app.ev('(()=>{const r=runInfo();return{run:r.run,best:r.best,c:r.c,need:r.need,can:r.can,rest:r.rest,won:r.won}})()');
  assert.deepStrictEqual(ri, { run: 1, best: 2, c: 2, need: 3, can: true, rest: 2, won: false });
  ok('a week with a missed day or two still counts; a week of three days ends the run; the best run is kept');
  await app.setDay(28 + 5); await app.ev('render()'); // Sat: Mon, Tue counted; Wed-Fri missed
  ri = await app.ev('(()=>{const r=runInfo();return{can:r.can,run:r.run}})()');
  assert.deepStrictEqual(ri, { can: false, run: 1 });
  await app.ev("go('run')");
  txt = (await app.page.textContent('#view')).replace(/\s+/g, ' ');
  assert.ok(txt.includes('A new run starts on Monday') && txt.includes('Your best run: 2 weeks'), txt);
  ok('when five days are out of reach it says so plainly, and keeps the best run');
  await app.setDay(28 + 2); await count([30, 31, 32]);
  await app.setDay(28 + 5); await app.ev("go('run')");
  assert.strictEqual(await app.page.textContent('#runn'), '2');
  assert.strictEqual(await app.ev('S.rw.run'), 2);
  ok('the fifth day of the week adds the week to the run straight away');
  await app.page.evaluate(() => document.querySelectorAll('#promo,#bnr').forEach(e => e.remove()));
  await app.ev('delete S.rw.promo');

  // ---- the proof: needs five nights on each side
  for (const [n, v] of [[0, 10], [1, 12], [2, 14], [3, 16], [5, 30], [6, 34]]) await night(n, v);
  await app.ev("go('proof')");
  txt = (await app.page.textContent('#view')).replace(/\s+/g, ' ');
  assert.ok(txt.includes('Not enough nights yet') && txt.includes('4 of 5') && txt.includes('2 of 5'), txt);
  for (const [n, v] of [[4, 18], [9, 26], [12, 28], [17, 32]]) await night(n, v);
  await app.ev("go('proof')");
  assert.strictEqual(await app.page.textContent('#pfv'), '14');
  assert.strictEqual(await app.page.textContent('#pov'), '30');
  assert.ok((await app.page.textContent('#psay')).includes('About half as loud after a counted day'));
  txt = (await app.page.textContent('#view')).replace(/\s+/g, ' ');
  assert.ok(txt.includes('not a promise') && txt.includes('keep using it as prescribed'));
  ok('the proof shows both typical scores, the gap, and its limits');
  // the other way round: both numbers stay, but no percentage is given
  await app.ev("Object.keys(S.nights).forEach(k=>{S.nights[k].snore=40-S.nights[k].snore});go('proof')");
  assert.ok((await app.page.textContent('#psay')).includes('No clear gap'));
  assert.strictEqual(await app.page.textContent('#pov'), '10');
  ok('when counted days are not quieter it says there is no clear gap, and hides nothing');
  await app.ev("Object.keys(S.nights).forEach(k=>{S.nights[k].snore=40-S.nights[k].snore})");

  // ---- personal bests
  await app.ev("S.sessions.push({date:TODAY(),type:'WA',ex:[{n:'Farmer\\'s carry',wt:'Weight carried, each hand',ws:'each hand',kg:'22.5'}]});render();go('pbs')");
  txt = (await app.page.textContent('#view')).replace(/\s+/g, ' ');
  assert.ok(txt.includes('Quietest night') && txt.includes('Longest run') && txt.includes('2 wk') && txt.includes('22.5 kg'), txt);
  assert.ok(txt.includes('NEW'));
  await app.page.evaluate(() => document.querySelectorAll('#bnr').forEach(e => e.remove()));
  await night(33, 3); await app.ev('render()');
  await app.page.waitForSelector('#bnr.show');
  assert.ok((await app.page.textContent('#bnr')).includes('Quietest night: 3'), await app.page.textContent('#bnr'));
  ok('personal bests list his records; a new one is marked NEW and gets a banner');

  // ---- rewards off: none of it
  await app.ev("localStorage.setItem('bs-rewards','0')");
  await app.page.reload(); await app.page.waitForFunction(() => typeof window.__bsEval === 'function');
  await app.ev("S.rw.promo={from:0,to:1,s:0,d:TODAY()};go('run')");
  assert.strictEqual(await app.ev('V.s'), 'today');
  assert.strictEqual(await app.page.locator('#promo').count(), 0);
  ok('with rewards switched off there is no overlay and no new screens');

  assert.deepStrictEqual(app.errors, []);
  await app.close();
})().catch(e => { console.error(e); process.exit(1); });
