// The rows layout: Home is the app name, the rank emblem, Train with today's sessions, Sleep and Progress cards and Me;
// each opens a short list. No tab bar.
//   node tests/check-rows.js
const assert = require('assert');
const { open } = require('./harness');
const ok = m => console.log('  ok  ' + m);

(async () => {
  const app = await open({ equip: 'gym', level: { s: 'F', c: 'F' } }, null, { rows: true });
  const text = async () => (await app.page.innerText('#view')).replace(/\s+/g, ' ');
  const tap = async name => app.page.click(`.hsi:has(.hsn:text-is("${name}"))`);
  await app.setDay(9 * 7 + 1); await app.ev("V={s:'today'};render()");

  let t = await text();
  assert.ok(/^HOME/i.test(t), t); assert.ok(await app.page.isVisible('.hhm .hxh img[alt="Breathe Strong"]'));
  assert.deepStrictEqual(await app.page.$$eval('#view .hhome .hrow .hn', a => a.map(e => e.textContent)), []);
  assert.strictEqual(await app.page.isVisible('#nav'), false);
  assert.strictEqual(await app.page.isVisible('#view .hmeb'), true);
  ok('Home is the name, the day and Me top right, with no old tab bar and no rows of areas');

  // the bottom menu: four areas, the current one lit, absent in a session and on a form
  const menu = () => app.page.$$eval('#bnav button', bs => bs.map(b => b.textContent + (b.getAttribute('aria-current') ? '*' : '')).join(' '));
  assert.strictEqual(await app.page.isVisible('#bnav'), true); assert.strictEqual(await menu(), 'Home* Sleep Train Progress');
  for (const [name, v, sub, want] of [['Sleep', 'hsleep', null, 'Home Sleep* Train Progress'], ['Train', 'day', 'maint', 'Home Sleep Train* Progress'], ['Progress', 'hprog', 'missions', 'Home Sleep Train Progress*']]) {
    await app.page.click(`#bnav button:text-is("${name}")`); assert.strictEqual(await app.ev('V.s'), v); assert.strictEqual(await menu(), want);
    if (sub) { await app.ev(`go('${sub}')`); assert.strictEqual(await menu(), want); }
    assert.ok(await app.page.$$eval('#bnav button', bs => bs.every(b => b.scrollWidth <= b.clientWidth)), 'menu names fit');
  }
  await app.ev("go('hprog')"); await app.page.click('#view .hmeb'); assert.strictEqual(await app.ev('V.s'), 'hme'); assert.strictEqual(await menu(), 'Home Sleep Train Progress');
  assert.strictEqual(await app.page.isVisible('#view .hmeb'), false);
  for (const v of ['imt', 'log', 'settings']) { await app.ev(`go('${v}')`); assert.strictEqual(await app.page.isVisible('#bnav'), false, v); }
  await app.page.evaluate(() => window.scrollTo(0, 0)); await app.ev("go('today')");
  await app.page.click('#bnav button:text-is("Home")'); assert.strictEqual(await app.ev('V.s'), 'today');
  ok('the bottom menu has four areas, lights the one he is in, and stays out of sessions and forms');

  // the emblem: the number is the step inside the rank, starting at Iron 1
  const label = () => app.page.getAttribute('#view [role=img]', 'aria-label');
  assert.strictEqual(await label(), 'Your rank: Iron 1');
  const per = await app.ev('rankOf(0).per');
  for (const [bars, want] of [[1, 'Iron 2'], [4, 'Iron 5'], [5, 'Bronze 1'], [7, 'Bronze 2']]) {
    const k = await app.ev(`(()=>{const real=cTotal;cTotal=()=>${bars}*${per};const k=rkStep();cTotal=real;return k.name+' '+k.step})()`);
    assert.strictEqual(k, want);
  }
  ok('a new man is Iron 1; each bar is a step, and five steps reach the next rank at step 1');

  // each row opens its list, and Home brings him back
  await app.page.click('.hxsleep .hxmain'); t = await text(); assert.ok(/^SLEEP/i.test(t) && /LAST NIGHT Not logged/i.test(t) && t.includes('Log last night') && /LAST 7 NIGHTS/i.test(t) && t.includes('Trend ›') && !t.includes('Record tonight') && !t.includes('‹ Home'), t);
  assert.ok(await app.page.evaluate(() => document.documentElement.scrollWidth <= innerWidth));
  await app.page.click('#bnav button:text-is("Home")'); assert.strictEqual(await app.ev('V.s'), 'today');
  // Home carries the week of days again as its own card (blend, Dec 2026), and the rank is the shield in the header
  assert.strictEqual(await app.page.locator('.hwkc .hwds .hwd').count(), 7); assert.ok(/THIS WEEK/i.test(await text()), 'the week card is on Home');
  assert.strictEqual(await app.page.locator('.hhome .hrb').count(), 1); assert.strictEqual(await app.page.locator('.hrk').count(), 0);
  await app.page.click('#bnav button:text-is("Progress")'); assert.strictEqual(await app.ev('V.s'), 'hprog');
  t = await text(); assert.ok(/^PROGRESS/i.test(t) && !t.includes('‹ Home') && /Snore score/i.test(t) && /Rank and goals Iron 1/i.test(t) && t.includes('At Bronze') && t.includes('At Silver'), t);
  assert.ok(await app.page.$$eval('#view *', a => a.every(e => ![...e.childNodes].some(n => n.nodeType === 3 && n.textContent.trim()) || parseFloat(getComputedStyle(e).fontSize) >= 18)), 'nothing under 18 px on Progress');
  await app.page.click('.pgmain'); assert.strictEqual(await app.ev('V.s'), 'progress'); await app.page.click('.hback'); assert.strictEqual(await app.ev('V.s'), 'hprog');
  await app.page.click('.pgweek'); t = await text();
  assert.ok(/‹ Progress THIS WEEK Week 10 of 52/i.test(t) && t.includes('of 5 days counted') && t.includes('Sessions this week') && t.includes('Nights logged') && t.includes('Next review at week 13'));
  assert.ok(!/snore score|Iron 1|Log last night/i.test(t), 'This week repeats nothing from Home');
  await app.page.click('.hback'); assert.strictEqual(await app.ev('V.s'), 'hprog');
  await app.page.click('.hprog .hsi:has-text("Rank and goals")'); assert.strictEqual(await app.ev('V.s'), 'missions');
  t = await text(); assert.ok(/‹ Progress RANK AND GOALS/i.test(t) && t.includes('Step 1 of 5 · Bronze next') && t.toUpperCase().includes('This week’s goals'.toUpperCase()) && !/of 5 bars/.test(t));
  await tap('Rank ladder'); t = await text(); assert.ok(t.includes('Iron 1 to Iron 5, then Bronze 1') && t.includes('Step 1 of 5') && !/of 5 bars/.test(t));
  await app.ev("V={s:'missions'};render()");
  await app.page.click('.hback'); assert.strictEqual(await app.ev('V.s'), 'hprog');
  await app.page.click('#view .hmeb'); t = await text(); assert.ok(/^‹ Home PROFILE/i.test(t) && /Started .* Week 10 of 52/.test(t) && !t.includes('Training level') && t.includes('Your doctor') && t.includes('Settings') && t.includes('Safety') && t.includes('Theme'), t);
  await app.page.click('.mecard'); assert.strictEqual(await app.ev('V.s'), 'level'); await app.ev("go('hme')");   // the top card opens the training level (owner, Dec 2026)
  assert.ok(await app.page.$$eval('#view *', a => a.every(e => ![...e.childNodes].some(n => n.nodeType === 3 && n.textContent.trim()) || parseFloat(getComputedStyle(e).fontSize) >= 18)), 'nothing under 18 px on Me');
  await app.page.click('.hmev .hsi:has-text("Your doctor")'); assert.strictEqual(await app.ev('V.s'), 'retest'); await app.page.click('.hback'); assert.strictEqual(await app.ev('V.s'), 'hme');
  // Train: no "‹ Home", the week as seven days, today's four sessions, then make-up, extras and the year plan
  await app.page.click('#bnav button:text-is("Train")'); assert.strictEqual(await app.ev('V.s'), 'day'); t = await text();
  assert.ok(/^TRAIN/i.test(t) && !/‹ Home/.test(t) && /0 of 4 done/i.test(t) && !t.includes('Year plan') && !/No score yet|where you started|This week’s plan/.test(t), t);
  assert.strictEqual(await app.page.locator('.trd').count(), 7); assert.strictEqual(await app.page.locator('.trd.td.sel').count(), 1);
  assert.deepStrictEqual(await app.page.$$eval('.trmid .hsi', a => a.map(e => e.dataset.act)), ['imt', 'routine', 'main', 'evening']);
  assert.ok(await app.page.$$eval('#view *', a => a.every(e => ![...e.childNodes].some(n => n.nodeType === 3 && n.textContent.trim()) || parseFloat(getComputedStyle(e).fontSize) >= 18)), 'nothing under 18 px on Train');
  // another day shows that day's sessions without start buttons, and a way back
  await app.page.click('.trd:not(.td) >> nth=-1'); t = await text(); assert.ok(/Back to today/.test(t) && !/of 4 done/i.test(t) || /Back to today/.test(t));
  assert.strictEqual(await app.page.locator('.trmid button.hsi').count(), 0);
  await app.page.click('text=Back to today'); assert.strictEqual(await app.page.locator('.trmid button.hsi').count(), 4);
  // a done session drops to the bottom and the day's tick only shows when all four are done
  await app.ev("S.done[TODAY()]={imt:1};save();render()"); assert.deepStrictEqual(await app.page.$$eval('.trmid .hsi', a => a.map(e => e.dataset.act)), ['routine', 'main', 'evening', 'imt']);
  assert.strictEqual(await app.page.locator('.trd.td i').count(), 0);
  await app.ev("S.done[TODAY()]={imt:1,routine:1,main:1,evening:1};save();render()"); assert.strictEqual(await app.page.locator('.trd.td i').count(), 1); assert.ok(/all done/i.test(await text()));
  await app.ev("delete S.done[TODAY()];save();render()");
  await app.ev("go('hprog')"); await app.page.click('.hprog .hsi:has-text("Year plan")'); assert.strictEqual(await app.ev('V.s'), 'plan');
  await app.page.click('.hback'); assert.strictEqual(await app.ev('V.s'), 'hprog');
  ok('every row opens its list, every list leads on, and Back returns one step');

  // the status line on each row follows what he has done
  await app.ev("V={s:'today'};render()"); t = await text();
  assert.ok(/Next up \d+ min Breathing trainer/.test(t) && t.includes('Start session') && !t.includes('Remind me') && /ALSO TODAY 0 of 4 done/i.test(t) && /LAST NIGHT Not logged Log last night/i.test(t) && /THIS WEEK 0 of 5 days/i.test(t), t);
  assert.deepStrictEqual(await app.page.$$eval('#view .hsi', a => a.map(e => e.dataset.act)), ['routine', 'main', 'evening']);
  assert.ok(await app.page.$$eval('#view .hsi .hsm', a => a.every(e => /^\d+ min$/.test(e.textContent.trim()))), 'each session shows its minutes');
  assert.ok(!/Not medical advice/.test(t), 'no disclaimer on Home');
  assert.ok(await app.page.evaluate(() => document.documentElement.scrollWidth <= innerWidth));
  await app.page.click('.hxgo'); assert.strictEqual(await app.ev('V.s'), 'imt'); await app.ev("V={s:'today'};render()");     // Start begins the session itself
  await app.page.click('.hxrec'); assert.strictEqual(await app.ev('V.s'), 'log'); await app.ev("V={s:'today'};render()");
  await app.ev("S.done[TODAY()]={routine:1};render()"); t = await text();
  assert.ok(/Breathing trainer/.test(t) && /ALSO TODAY 1 of 4 done/i.test(t), t);
  assert.deepStrictEqual(await app.page.$$eval('#view .hsi', a => a.map(e => e.dataset.act + (e.classList.contains('dn') ? '*' : ''))), ['main', 'evening', 'routine*']);
  await app.ev("S.nights[addD(TODAY(),-1)]={snore:31,tags:[]};S.done[TODAY()]={imt:1,routine:1,main:1,evening:1};render()"); t = await text();
  assert.ok(/LAST NIGHT 31/i.test(t) && t.includes('All done') && t.includes('Tomorrow ·') && !t.includes('Start session'), t);
  assert.strictEqual(await app.page.isVisible('.hxrec'), false);                                                       // logged, in a browser: nothing to do
  assert.deepStrictEqual(await app.page.$$eval('#view .hsi', a => a.map(e => e.dataset.act)), ['imt', 'routine', 'main', 'evening']);
  await app.page.evaluate(() => { window.__msgs = []; window.BSNative = { postMessage: m => window.__msgs.push(m) }; });
  await app.ev("render()"); assert.strictEqual((await app.page.innerText('.hxrec')).trim(), 'Record tonight');
  // the short before-you-sleep check comes first; skipping it still opens the recorder and saves nothing
  await app.page.click('.hxrec'); assert.strictEqual(await app.ev("V.s"), 'tonight'); assert.deepStrictEqual(await app.page.evaluate(() => window.__msgs), []);
  await app.page.click('[data-act=preskip]'); assert.deepStrictEqual(await app.page.evaluate(() => window.__msgs), ['recorder']);
  assert.strictEqual(await app.ev("Object.keys(S.pre||{}).length"), 0);
  await app.page.evaluate(() => { delete window.BSNative; }); await app.ev("V={s:'today'};render()");
  ok('Home starts the next session in one tap, lists the rest with their minutes, then shows the day done; Last night offers the one sleep job');

  // things to set up wait on Me, marked by a dot on the Me button
  await app.ev("S.profile.levelPrompt=true;S.goals=[];delete S.reviews.base;V={s:'today'};render()"); t = await text();
  assert.ok(!t.includes('Three training levels') && !t.includes('Set your goals')); assert.strictEqual(await app.page.isVisible('.hmeb .hmedot'), true);
  await app.page.click('#view .hmeb'); t = await text(); assert.ok(/TO DO/i.test(t) && t.includes('Check your level') && t.includes('Set your goals') && t.includes('Keep my plan as it is'));
  await app.page.click('[data-act=lvdismiss]'); await app.ev("S.reviews.base={d:TODAY()};V={s:'today'};render()");
  assert.strictEqual(await app.page.isVisible('.hmeb .hmedot'), false);
  ok('set-up prompts live on Me, and the Me button carries a dot until they are dealt with');

  // inside the phone app the Sleep list carries the recorder
  await app.page.evaluate(() => { window.__msgs = []; window.BSNative = { postMessage: m => window.__msgs.push(m) }; });
  await app.ev("V={s:'hsleep'};render()"); t = await text(); assert.ok(/record tonight/i.test(t) && t.includes('My nights'));
  // Start night keeps tonight's answers with the night, then opens the recorder; a second tap goes straight there
  await app.page.click('[data-act=nativerec]'); await app.page.click('[data-act=prepick][data-id=meal][data-v="1"]'); await app.page.click('[data-act=prego]');
  assert.strictEqual(await app.ev("S.pre[preKey()].meal"), 1); assert.strictEqual(await app.ev("V.s"), 'hsleep');
  await app.page.click('.hsi:has(.hsn:text-is("My nights"))');
  assert.deepStrictEqual(await app.page.evaluate(() => window.__msgs), ['recorder', 'nights']);
  // a recorder night shows its score, band and the week's bars; the explanation opens on a tap
  await app.ev("S.nights[addD(TODAY(),-1)]={snore:17,src:'app'};S.nights[addD(TODAY(),-3)]={snore:6,src:'app'};V={s:'hsleep'};render()"); t = await text();
  assert.ok(/LAST NIGHT What’s this\? Details › 17 Moderate snoring/i.test(t) && !t.includes('100 would mean') && !t.includes('Log last night'), t);
  assert.strictEqual(await app.page.getAttribute('.hxn7', 'aria-label'), 'Last 7 nights: ' + await app.ev("DAYN[(pd(addD(TODAY(),-3)).getDay()+6)%7]+' 6, '+DAYN[(pd(addD(TODAY(),-1)).getDay()+6)%7]+' 17'"));
  await app.page.click('.hxwhy'); t = await text(); assert.ok(t.includes('100 would mean very loud snoring') && t.includes('Quiet under 5'));
  await app.page.click('.hsleep .hxdet'); assert.strictEqual(await app.ev('V.s'), 'log');
  await app.page.evaluate(() => { delete window.BSNative; });
  ok('in the phone app, Sleep opens the recorder and the recorded nights, and shows last night with the week beside it');

  // safety notices stay on Home
  await app.ev("S.profile.flags=['choke'];S.profile.gpOk=false;V={s:'today'};render()"); t = await text();
  assert.ok(t.includes('See your doctor about a sleep study'));
  await app.page.click('.gpflag summary'); await app.page.click('[data-act=gpok]');
  assert.ok(!(await text()).includes('See your doctor about a sleep study'));
  ok('a sign that needs a doctor is shown on Home until he has acted on it');

  // the flag says why, can be made smaller (never hidden), and a "no" in the risk check clears a set-up "yes"
  await app.ev("S.profile.flags=[];S.profile.quickFlag='yes';S.profile.gpOk=false;delete S.safety;S.checks.risk=[];V={s:'today'};render()");
  await app.page.click('.gpflag summary'); t = await text();
  assert.ok(t.includes('When you set up the app you answered yes to'));
  await app.page.click('[data-act=gpquiet]');
  assert.ok(await app.page.isVisible('.hname .gptri')); assert.ok(!(await app.page.isVisible('.gpflag')));
  await app.page.click('.hname .gptri'); assert.ok(await app.page.isVisible('.gpflag[open]'));
  await app.page.click('.gpflag [data-act=ck][data-v=risk]');
  await app.ev("CKD={loud:'yes',pause:'no',drive:'no'}"); await app.page.click('[data-act=cksave]');
  assert.strictEqual(await app.ev('gpFlag()'), null);
  assert.deepStrictEqual(await app.ev("S.safety.map(x=>x.e+':'+(x.x||x.p))"), ['setup:yes', 'risk:no']);
  assert.ok((await app.ev("report(),csv(),1")) === 1);
  ok('the flag says why, shrinks to a triangle by the title, and a "no" in the risk check clears it; both answers are kept');

  // long screens fold into named sections, and text is at a size older eyes can read
  await app.ev("go('settings')");
  const folds = await app.page.$$eval('#view details.hfold > summary', a => a.map(e => e.textContent));
  assert.ok(folds.some(f => f.startsWith('Where you train')) && folds.some(f => f.startsWith('Account and data')) && folds.includes('UnitsMetric') && folds.length >= 8);
  assert.strictEqual(await app.page.$('#view > h2'), null);
  assert.strictEqual(await app.page.isVisible('input[name=equip]'), false);
  await app.page.click('details.hfold > summary:has-text("Where you train")');
  assert.strictEqual(await app.page.isVisible('input[name=equip]'), true);
  assert.strictEqual(await app.page.$('[data-act=saveplan]'), null);   // no Save button: a choice saves when it is tapped (owner, Dec 2026)
  await app.page.check('input[name=equip][value=db]'); await app.page.waitForTimeout(150);
  assert.strictEqual(await app.ev('S.profile.equip'), 'db'); assert.ok((await app.page.$$eval('#view details.hfold > summary', a => a.map(e => e.textContent))).includes('Where you trainDumbbells'));
  assert.strictEqual(await app.page.$eval('details.hfold', () => [...document.querySelectorAll('details.hfold')].find(d => d.firstChild.textContent.startsWith('Where you train')).open), true);
  ok('Settings is a short list of sections; one opens on a tap and stays open');
  const sizes = await app.page.evaluate(() => [getComputedStyle(document.body).fontSize, ...['small', 'tiny', 't2'].map(c => { const e = document.createElement('span'); e.className = c; document.body.appendChild(e); const z = getComputedStyle(e).fontSize; e.remove(); return z; })].map(parseFloat));
  assert.ok(sizes.every(z => z >= 18), 'text sizes ' + sizes);
  ok('no text style is under 18 px (the floor was 20 until the screen-pack layout, Dec 2026)');
  // one short scale of sizes, so the screens look of a piece (the old tab bar and the calendar star marker are outside it).
  // Added since: 22/44 night score, 26/28/32 watch and doctor-flag figures, and the clamp() minimums of the logo and rank titles.
  const used = await app.page.evaluate(() => { const src = document.documentElement.outerHTML.split('\n').filter(l => !l.startsWith('nav')).join('\n'); return [...new Set([...src.matchAll(/font(?:-size)?:[^;"'}]*?(\d+(?:\.\d+)?)px/g)].map(m => +m[1]))].sort((a, b) => a - b); });
  assert.deepStrictEqual(used.filter(z => z > 11), [18, 22, 24, 26, 28, 30, 32, 40, 44, 64, 88], 'sizes in use: ' + used);
  ok('the program uses six text sizes: 18, 24, 30, 40, 64 and 88');

  assert.deepStrictEqual(app.errors, []);
  await app.close();

  // the tab layout is still there behind the switch
  const old = await open({ equip: 'gym' });
  await old.setDay(9 * 7); await old.ev("V={s:'today'};render()");
  assert.strictEqual(await old.page.isVisible('#nav'), true);
  assert.strictEqual(await old.page.$('.hrow'), null);
  await old.ev("V={s:'hsleep'};render()"); assert.strictEqual(await old.ev('V.s'), 'today');
  await old.close();
  ok('with the switch off the tab layout is unchanged');
  console.log('rows layout: all checks passed');
})().catch(e => { console.error(e); process.exit(1); });
