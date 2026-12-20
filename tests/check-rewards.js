// Rewards: counted days, rank, missions, bests, Score and the clean-night avg. snore score (docs/rewards/README.md).
//   node tests/check-rewards.js            add --shots to save screenshots into tests/shots/
const assert = require('assert'), fs = require('fs'), path = require('path');
const { open, START } = require('./harness');
const SHOTS = process.argv.includes('--shots') ? path.join(__dirname, 'shots') : null;
if (SHOTS) fs.mkdirSync(SHOTS, { recursive: true });
const ok = m => console.log('  ok  ' + m);
const text = async app => (await app.page.innerText('#view')).replace(/\s+/g, ' ');
const has = (t, s) => assert.ok(t.toLowerCase().includes(s.toLowerCase()), 'expected text: "' + s + '"');
const hasnt = (t, s) => assert.ok(!t.toLowerCase().includes(s.toLowerCase()), 'unexpected text: "' + s + '"');
const shot = async (app, name) => { if (SHOTS) await app.page.screenshot({ path: path.join(SHOTS, name + '.png'), fullPage: true }); };
const FORBIDDEN = /you (can|could|may|should) (now )?(stop|reduce|come off|cut)|no longer need|safe to stop|stop using your cpap|reduce your (cpap|treatment)/i;
const tabs = app => app.page.$$eval('#nav button', bs => bs.filter(b => getComputedStyle(b).display !== 'none').map(b => b.textContent.trim()));

// In-page helpers, run inside the app's own scope. _d(n) is n days after the program start.
const HELP = `window._d=n=>addD(S.profile.start,n);
window._tick=(a,b,o)=>{for(let n=a;n<=b;n++)S.done[_d(n)]=Object.assign({imt:true,routine:true},o||{})};
window._night=(n,v,tags)=>{S.nights[_d(n)]={src:'snorelab',snore:v,tags:tags||[]}};1`;
const fresh = `S.done={};S.nights={};S.rw=null;S.checks={};S.imtLevel=4;S.screen=null;`;

(async () => {
  let app = await open({ level: { s: 'S', c: 'S' } }); await app.ev(HELP);

  // ----- rank arithmetic
  const R = n => app.ev(`JSON.stringify((r=>[r.i,r.bars,r.into,r.full,r.stars])(rankOf(${n})))`);
  assert.strictEqual(await app.ev('RKALL'), 65);
  for (const [n, want] of [[0, [0, 0, 0, false, 0]], [4, [0, 4, 0, false, 0]], [5, [1, 0, 0, false, 0]], [14, [1, 4, 1, false, 0]], [15, [2, 0, 0, false, 0]],
    [30, [3, 0, 0, false, 0]], [44, [3, 4, 2, false, 0]], [45, [4, 0, 0, false, 0]], [60, [5, 0, 0, false, 0]], [64, [5, 4, 0, false, 0]],
    [65, [5, 0, 0, true, 0]], [78, [5, 1, 0, true, 0]], [129, [5, 4, 12, true, 0]], [130, [5, 0, 0, true, 1]], [325, [5, 0, 0, true, 4]]])
    assert.deepStrictEqual(JSON.parse(await R(n)), want, 'rankOf(' + n + ')');
  ok('six ranks of five bars over 65 counted days, then a Prestige star for every further 65');

  // ----- what counts as a day
  await app.setDay(20);
  await app.ev(fresh + `S.done[_d(1)]={routine:true};S.done[_d(2)]={imt:true,main:true,evening:true};S.done[_d(3)]={routine:true,imt:true};S.done[_d(-2)]={routine:true,imt:true};S.done[_d(4)]={routine:true,sing:true,imt:true};1`);
  assert.deepStrictEqual(await app.ev('cDays().map(k=>dayIdx(k))'), [3, 4]);
  ok('a day counts only with the airway routine and the breathing session both done, and only from the program start');
  await app.ev(`S.screen={date:_d(0),a:{chest:'yes'},yes:['chest'],state:'assess',scope:['s','c','b']};1`);
  assert.strictEqual(await app.ev("held('b')"), true);
  assert.deepStrictEqual(await app.ev('cDays().map(k=>dayIdx(k))'), [1, 3, 4]);
  ok('a breathing session held by the health check is excused, so a hold never costs a counted day');

  // ----- rank is training only
  await app.ev(fresh + `_tick(0,43);1`);
  const lv = await app.ev('JSON.stringify(S.profile.level)');
  await app.setDay(43); await app.ev("go('today')");
  const before = await app.ev('JSON.stringify([cTotal(),rankOf(cTotal()).i])');
  await app.ev(`for(let n=0;n<=43;n++)_night(n,90);go('today');1`);
  assert.strictEqual(await app.ev('JSON.stringify([cTotal(),rankOf(cTotal()).i])'), before);
  await app.ev(`for(let n=0;n<=43;n++)_night(n,5);go('missions');go('rank');go('today');1`);
  assert.strictEqual(await app.ev('JSON.stringify([cTotal(),rankOf(cTotal()).i])'), before);
  assert.strictEqual(await app.ev('JSON.stringify(S.profile.level)'), lv);
  assert.strictEqual(await app.ev('S.levelLog.length'), 0);
  ok('snore scores, good or bad, never move the rank, and rank never touches the training level');

  // ----- missions and the bonus day
  await app.ev(fresh + `_tick(0,4,{main:true});S.done[_d(5)]={main:true};for(let n=0;n<=5;n++)_night(n,40);1`);     // week 1: Mon-Fri counted, six main sessions, six nights
  await app.setDay(9); await app.ev("go('today')");
  assert.deepStrictEqual(await app.ev('wkM(_d(0)).L.map(x=>[x[1],x[2]])'), [[5, 5], [6, 6], [6, 6]]);
  assert.strictEqual(await app.ev('S.rw.wk[_d(0)]'), 1); assert.strictEqual(await app.ev('cTotal()'), 6);
  ok('a week that clears all three missions earns one bonus counted day');
  await app.ev(`S.profile.weekPlan='min';delete S.done[_d(5)];S.nights={};go('today');1`);
  assert.strictEqual(await app.ev('S.rw.wk[_d(0)]'), 1); assert.strictEqual(await app.ev('cTotal()'), 6);
  ok('a finished week is settled once: later changes to the plan or the log never rewrite it');
  await app.ev(fresh + `S.profile.weekPlan='full';S.screen={date:_d(0),a:{joint:'yes'},yes:['joint'],state:'assess',scope:['s']};1`);
  const mains = await app.ev('wkM(_d(7)).L[2][2]');
  assert.strictEqual(mains, 3, 'with strength on hold only the three cardio sessions remain');
  ok('main sessions on hold are left out of the mission, so a hold never counts against him');

  // ----- nothing goes backwards
  await app.ev(fresh + `_tick(0,40);S.checks={tongue:[{date:_d(1),a:{secs:32}}],fitness:[{date:_d(1),a:{plank:46,push:10}}]};S.imtLevel=9;for(let n=-12;n<0;n++)_night(n,40);for(let n=27;n<=40;n++)_night(n,30);1`);
  await app.setDay(41); await app.ev("go('today')");
  const s1 = await app.ev('JSON.stringify([rwScore(),S.rw.marks,bests().map(b=>b.tier)])'), o1 = JSON.parse(s1);
  assert.deepStrictEqual(o1[2], [3, 3, 3]); assert.strictEqual(o1[0].snore, 250); assert.ok(o1[1][10] && o1[1][20] && !o1[1][33]);
  await app.ev(`S.imtLevel=2;S.checks.tongue.push({date:_d(30),a:{secs:8}});for(let n=27;n<=40;n++)_night(n,60);go('today');go('missions');1`);
  const o2 = JSON.parse(await app.ev('JSON.stringify([rwScore(),S.rw.marks,bests().map(b=>b.tier)])'));
  assert.deepStrictEqual(o2[2], [3, 3, 3]); assert.deepStrictEqual(o2[1], o1[1]); assert.ok(o2[0].total >= o1[0].total, 'Score must not fall');
  let t = await text(app); assert.strictEqual(await app.page.innerText('#rwscore'), String(o2[0].total));
  ok('marks, best tiers and Score stay where they were after worse scores, a lower trainer level and a weaker check');
  await app.ev(`for(let n=27;n<=40;n++)_night(n,20);go('progress');1`);
  assert.strictEqual(await app.ev('rwScore().snore'), 330); t = await text(app); has(t, 'Best fortnight yet'); has(t, '33% target');
  ok('the snore part of Score is capped at the 33% target');

  // ----- on hold
  await app.ev(fresh + `_tick(0,20);1`); await app.setDay(34); await app.ev("go('today')");
  assert.strictEqual(await app.ev('rwHold()'), false);
  await app.setDay(36); await app.ev("go('today')");
  assert.strictEqual(await app.ev('rwHold()'), true); const held0 = await app.ev('cTotal()');
  t = await text(app); has(t, 'on hold'); await app.ev("go('rank')"); t = await text(app); has(t, 'Nothing you earned has been removed');
  await app.ev('_tick(36,39);1'); await app.setDay(39); await app.ev("go('today')");
  assert.strictEqual(await app.ev('rwHold()'), true); assert.strictEqual(await app.ev('cTotal()'), held0 + 4);
  await app.ev('_tick(40,40);1'); await app.setDay(40); await app.ev("go('today')");
  assert.strictEqual(await app.ev('rwHold()'), false); t = await text(app); hasnt(t, 'on hold');
  ok('14 days without a counted day puts the rank on hold; five counted days in a week restore it, and nothing is removed');

  // ----- avg. snore score: every night counts, conditions are flagged
  await app.ev(fresh + `_tick(0,30);for(let n=-12;n<0;n++)_night(n,40);for(let n=17;n<=30;n++)_night(n,n%2?30:70,n%2?[]:['Drinks']);1`);
  await app.setDay(31); await app.ev("go('today')");
  let rs = JSON.parse(await app.ev('JSON.stringify(rstats())'));
  assert.deepStrictEqual([rs.base, rs.v, rs.nights, rs.clean, rs.flagged, rs.fv, rs.cv], [40, 50, 14, 7, 7, 70, 30]);
  assert.deepStrictEqual(rs.tally, [['Drinks', 7]]);
  assert.strictEqual(await app.ev('stats().base'), 40); assert.strictEqual(await app.ev('triggers().some(x=>x.g==="Drinks")'), true);
  t = await text(app); has(t, 'Median snore score'); has(t, 'Not down yet'); has(t, 'Now 50 · baseline 40'); assert.ok(!/above|Worse|\+25%/.test(t), 'a rise is never given as a percentage');
  await app.ev(`for(let n=17;n<=30;n++)_night(n,30,n<28?['Slept on back']:[]);go('today');1`);
  rs = JSON.parse(await app.ev('JSON.stringify(rstats())')); assert.strictEqual(rs.v, 30); assert.strictEqual(rs.clean, 3); assert.strictEqual(rs.flagged, 11);
  t = await text(app); has(t, '25% below where you started');
  await app.ev(fresh + `_tick(0,30);for(let n=-12;n<0;n++)_night(n,40);for(let n=27;n<=30;n++)_night(n,30);1`); await app.setDay(31); await app.ev("go('today')");
  rs = JSON.parse(await app.ev('JSON.stringify(rstats())')); assert.strictEqual(rs.v, null); t = await text(app); has(t, '4 of 5 nights');
  ok('every night counts in the avg. snore score; nights with a condition are flagged and tallied; five nights are needed before a figure shows');

  // ----- screens
  await app.ev(fresh + `_tick(0,43,{main:true,evening:true});for(let n=-12;n<=43;n++)_night(n,n<0?42:Math.round(42-n*0.25),n>0&&n%7===5?['Drinks']:[]);S.nights[_d(30)].partner=4;S.checks={tongue:[{date:_d(1),a:{secs:31}}]};1`);
  await app.setDay(44); await app.ev("go('today')"); t = await text(app);
  for (const s of ['Your rank', 'Rank ', 'days counted', 'Median snore score', 'This week’s missions', 'of 5 days counted']) has(t, s);
  hasnt(t, 'day streak'); await shot(app, 'rewards-home');
  assert.deepStrictEqual(await tabs(app), ['Home', 'Plan', 'Log', 'Progress', 'Missions', 'Health']);
  await app.page.click('#nav button[data-v=missions]'); t = await text(app);
  for (const s of ['Missions', 'Score', 'Days counted', 'Count 5 days', 'Log 6 nights', 'Finish your week’s main sessions', 'Your bests', 'Tongue hold', 'held by your health check never counts against you']) has(t, s);
  await shot(app, 'rewards-missions');
  await app.page.click('[data-act=go][data-v=rank]'); t = await text(app);
  for (const s of ['Rank ladder', 'Iron', 'Diamond', 'Prestige', 'never taken away', 'Rank never changes your training level', 'not a health measure']) has(t, s);
  await shot(app, 'rewards-rank');
  await app.ev("go('wsum')"); t = await text(app);
  for (const s of ['summary', 'Days counted', 'Nights logged', 'Partner rating', 'They show trends, not a diagnosis', 'never recommends changing your treatment']) has(t, s);
  await shot(app, 'rewards-week');
  await app.ev("go('progress')"); t = await text(app); has(t, 'every night counts'); has(t, 'flagged'); await shot(app, 'rewards-progress');
  await app.ev("go('log')"); t = await text(app);
  const tl = t.toLowerCase(); assert.ok(tl.includes('that night') && tl.indexOf('that night') < tl.indexOf('score from'), 'tags come before the score');
  assert.strictEqual(await app.page.isVisible('#flagnote'), false);
  await app.page.click('[data-act=tag][data-v="Drinks"]'); assert.strictEqual(await app.page.isVisible('#flagnote'), true);
  await app.page.click('[data-act=tag][data-v="Drinks"]'); await app.page.click('[data-act=tag][data-v="Training day"]'); assert.strictEqual(await app.page.isVisible('#flagnote'), false);
  await shot(app, 'rewards-log');
  for (const s of ['today', 'day', 'missions', 'rank', 'wsum', 'progress', 'log']) {
    await app.ev(`go('${s}')`); const h = await app.page.innerHTML('#view');
    assert.ok(!/undefined|NaN/.test(h.replace(/data:image[^"]+/g, '')), s + ' screen has a broken value');
    assert.ok(!FORBIDDEN.test(await text(app)), s + ' must not suggest reducing or stopping treatment');
  }
  ok('Home, Missions, Rank ladder, Week summary, Progress and Log show the rewards, with six tabs and no treatment advice');

  // ----- before the program starts, and on the treatment path
  await app.setDay(-3); await app.ev("go('today')"); t = await text(app); has(t, 'Baseline time'); hasnt(t, 'Your rank');
  await app.ev("go('missions')"); t = await text(app); has(t, 'Missions'); assert.strictEqual(await app.ev('cTotal()'), 0);
  await app.setDay(44); await app.ev("S.profile.path='retest';go('missions')"); t = await text(app); has(t, 'Keep using your treatment every night');
  await app.ev("go('rank')"); t = await text(app); has(t, 'Keep using your treatment every night');
  ok('nothing is earned before the start date, and the keep-using-your-treatment notice shows on the reward screens');
  assert.deepStrictEqual(app.errors, []); await app.close();

  // ----- switched off
  app = await open({ level: { s: 'S', c: 'S' } }); await app.ev(HELP);
  await app.page.evaluate(() => localStorage.setItem('bs-rewards', '0')); await app.page.reload();
  await app.page.waitForFunction(() => typeof window.__bsEval === 'function'); await app.ev(HELP);
  // the first load above ran with rewards on and noted where he stood; start the switched-off run from a clean record
  await app.ev('delete S.rw;save();1');
  await app.ev(`_tick(0,20);for(let n=0;n<=20;n++)_night(n,40,['Drinks']);1`); await app.setDay(21); await app.ev("go('today')"); t = await text(app);
  has(t, 'day streak'); has(t, 'Snore score'); hasnt(t, 'Your rank'); hasnt(t, 'Median snore score'); hasnt(t, 'missions');
  assert.deepStrictEqual(await tabs(app), ['Home', 'Plan', 'Log', 'Progress', 'Health']);
  await app.ev("go('missions')"); t = await text(app); hasnt(t, 'Your bests'); assert.strictEqual(await app.ev('V.s'), 'today');
  assert.strictEqual(await app.ev('S.rw===undefined'), true); assert.strictEqual(await app.ev('stats().last'), 40);
  ok("with 'bs-rewards' set to '0' the app is as it was: five tabs, the day streak, the original snore score, and no reward data saved");
  assert.deepStrictEqual(app.errors, []); await app.close();
  console.log('PASS: rewards');
})().catch(e => { console.error('FAIL:', e.message); process.exit(1); });
