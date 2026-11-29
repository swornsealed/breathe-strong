// World rankings: the opt-in posting screen in the app, and the public rankings.html page.
// Nothing here talks to the real database: the app's database calls and the page's request are both stood in for.
//   node tests/check-rankings.js            add --shots to save screenshots into tests/shots/
const assert = require('assert'), fs = require('fs'), path = require('path'), http = require('http');
const { chromium } = require('playwright');
const { open } = require('./harness');
const SHOTS = process.argv.includes('--shots') ? path.join(__dirname, 'shots') : null;
if (SHOTS) fs.mkdirSync(SHOTS, { recursive: true });
const ok = m => console.log('  ok  ' + m);
const text = async app => (await app.page.innerText('#view')).replace(/\s+/g, ' ');
const has = (t, s) => assert.ok(t.toLowerCase().includes(s.toLowerCase()), 'expected text: "' + s + '"');
const hasnt = (t, s) => assert.ok(!t.toLowerCase().includes(s.toLowerCase()), 'unexpected text: "' + s + '"');
const toast = app => app.page.innerText('#toast');
const settle = app => app.page.waitForTimeout(60);

// A stand-in for the cloud database, signed in as account u1. window.__db records every write and delete.
const SIGNIN = `window.__db={set:[],del:[],fail:null};LOCAL=false;USER={uid:'u1'};
FB={db:{},auth:{},Au:{signOut(){}},F:{doc:(db,c,id)=>c+'/'+id,serverTimestamp:()=>'SERVER_TIME',
 setDoc:async(ref,body)=>{if(__db.fail){const e=new Error('x');e.code=__db.fail;throw e}__db.set.push([ref,body])},
 deleteDoc:async ref=>{if(__db.fail){const e=new Error('x');e.code=__db.fail;throw e}__db.del.push(ref)}}};1`;
const DATA = `for(let n=0;n<=43;n++)S.done[addD(S.profile.start,n)]={imt:true,routine:true};S.checks={tongue:[{date:S.profile.start,a:{secs:31}}]};1`;

(async () => {
  // ----- phone-only: nothing to post from
  let app = await open({ level: { s: 'S', c: 'S' } });
  await app.ev(DATA); await app.setDay(43); await app.ev("go('missions')");
  let t = await text(app); has(t, 'Post my score');
  await app.page.click('[data-act=go][data-v=post]'); t = await text(app);
  has(t, 'Posting needs a Breathe Strong account'); assert.strictEqual(await app.page.$('#rkok'), null);
  ok('kept on this phone only: the posting screen explains that an account is needed, and offers nothing to post');

  // ----- signed in: the form, the checks and the consent tick
  await app.ev(SIGNIN); await app.ev("V.pf=null;go('post')"); t = await text(app);
  for (const s of ['Post to the world rankings?', 'Exactly what others will see', 'What stays private', 'Your snore scores and nightly log', 'This is separate from signing up', 'not a health measure']) has(t, s);
  has(t, 'come straight from the app'); assert.strictEqual(await app.page.$('input[id*=score i], #rks, #rkr'), null);
  assert.deepStrictEqual(await app.ev("[rkIni('Mike Taylor'),rkIni('Mike van der Taylor'),rkIni('Cher'),rkIni('李 雷'),rkIni(null)]"), ['MT', 'MT', '', '', '']);
  await app.ev("USER.displayName='Mike Taylor';V.pf=null;go('post')"); assert.strictEqual(await app.page.inputValue('#rki'), 'MT');
  await app.ev("USER.displayName=null;V.pf=null;go('post')"); assert.strictEqual(await app.page.inputValue('#rki'), '');
  assert.strictEqual(await app.page.inputValue('#rkc'), ''); assert.strictEqual(await app.ev("/navigator\\.language/.test(post.toString())"), false);   // the country is chosen, never guessed
  const score = await app.ev('rwScore().total'), rank = await app.ev('rankOf(cTotal()).i');
  has(t, String(score)); assert.strictEqual(await app.page.isChecked('#rkok'), false);
  const post = async () => { await app.page.click('[data-act=rkpost]'); await settle(app); };
  await post(); has(await toast(app), 'Initials');
  await app.page.fill('#rki', 'm1'); await post(); has(await toast(app), 'Initials');
  await app.page.fill('#rki', 'mt'); await app.page.selectOption('#rkc', ''); await post(); has(await toast(app), 'country');
  await app.page.selectOption('#rkc', 'GB'); await app.page.fill('#rkt', '<b>Leeds</b>'); await post(); has(await toast(app), 'City');
  await app.page.fill('#rkt', '  Leeds  '); has(await app.page.innerText('#pvwho'), 'MT · Leeds, United Kingdom');
  await post(); has(await toast(app), 'Tick the box');
  assert.deepStrictEqual(await app.ev('__db.set'), []); assert.strictEqual(await app.ev('!!S.rw.post'), false);
  ok('rank and Score come from the app and cannot be typed in; initials are offered from the account name; the country is never guessed; nothing is posted without valid initials, a country, a plain-text city and the consent tick');

  // ----- posting
  await app.page.check('#rkok'); await post(); has(await toast(app), 'Posted to the world rankings');
  assert.deepStrictEqual(await app.ev('__db.set'), [['rankings/u1', { v: 1, i: 'MT', c: 'GB', t: 'Leeds', r: rank, p: 0, s: score, at: 'SERVER_TIME' }]]);
  assert.deepStrictEqual(await app.ev('(p=>[p.i,p.c,p.t,p.r,p.p,p.s])(S.rw.post)'), ['MT', 'GB', 'Leeds', rank, 0, score]);
  t = await text(app); has(t, 'Your rankings entry'); has(t, 'It changes only when you post again'); has(t, 'Remove my entry');
  assert.strictEqual(await app.page.isChecked('#rkok'), false);
  if (SHOTS) await app.page.screenshot({ path: path.join(SHOTS, 'rankings-post.png'), fullPage: true });
  ok('one document goes to rankings/<account>: initials, country, city, rank, stars, Score and the server time, and nothing else');

  await app.ev(`S.done[addD(S.profile.start,44)]={imt:true,routine:true};1`); await app.setDay(44);
  for (const s of ['today', 'missions', 'rank', 'post', 'progress']) await app.ev(`go('${s}')`);
  assert.strictEqual(await app.ev('__db.set.length'), 1); assert.strictEqual(await app.ev('rwScore().total'), score + 10);
  assert.strictEqual(await app.ev('S.rw.post.s'), score);
  ok('the entry changes only when he posts again: a higher Score is not sent by itself');

  await app.ev("go('post')"); await app.page.fill('#rkt', ''); await app.page.check('#rkok'); await post();
  const rank2 = await app.ev('rankOf(cTotal()).i'); assert.strictEqual(rank2, rank + 1);            // the 45th counted day finishes Gold
  assert.deepStrictEqual(await app.ev('__db.set[1]'), ['rankings/u1', { v: 1, i: 'MT', c: 'GB', t: '', r: rank2, p: 0, s: score + 10, at: 'SERVER_TIME' }]);
  ok('posting again replaces the entry, and an empty city shows the country only');

  // ----- refused by the database, and removal
  await app.ev("__db.fail='permission-denied';1"); await app.page.check('#rkok'); await post();
  has(await toast(app), 'aren’t open yet'); assert.strictEqual(await app.ev('__db.set.length'), 2); assert.strictEqual(await app.ev('S.rw.post.t'), '');
  await app.page.click('[data-act=rkdel]'); await settle(app); has(await toast(app), 'Couldn’t remove it'); assert.strictEqual(await app.ev('!!S.rw.post'), true);
  ok('a refusal from the database is reported plainly and changes nothing on the phone');
  await app.ev('__db.fail=null;1'); await app.page.click('[data-act=rkdel]'); await settle(app); has(await toast(app), 'Entry removed');
  assert.deepStrictEqual(await app.ev('__db.del'), ['rankings/u1']); assert.strictEqual(await app.ev('!!S.rw.post'), false);
  t = await text(app); has(t, 'Post to the world rankings?'); hasnt(t, 'Remove my entry');
  ok('he can remove his entry: the document is deleted and the app forgets it');

  // ----- deleting the account takes the entry with it
  assert.strictEqual(await app.page.inputValue('#rkc'), '');                                        // a fresh form: no country until he picks one
  await app.page.fill('#rki', 'MT'); await app.page.selectOption('#rkc', 'AU'); await app.page.check('#rkok'); await post(); assert.strictEqual(await app.ev('!!S.rw.post'), true);
  await app.ev("__db.del=[];dbRef='users/u1';go('settings')"); await app.page.click('[data-act=delacct]:not([data-v])'); await app.page.click('[data-act=delacct][data-v=yes]'); await settle(app);
  assert.deepStrictEqual(await app.ev('__db.del'), ['rankings/u1', 'users/u1']);
  ok('"Delete my account data" removes the public entry as well as the private record');
  assert.deepStrictEqual(app.errors, []); await app.close();

  // ----- rewards switched off: no posting screen
  app = await open({ level: { s: 'S', c: 'S' } });
  await app.page.evaluate(() => localStorage.setItem('bs-rewards', '0')); await app.page.reload();
  await app.page.waitForFunction(() => typeof window.__bsEval === 'function');
  await app.ev(SIGNIN); await app.ev("go('post')"); assert.strictEqual(await app.ev('V.s'), 'today');
  ok('with rewards switched off the posting screen cannot be opened');
  assert.deepStrictEqual(app.errors, []); await app.close();

  // ----- the public page
  const html = fs.readFileSync(path.join(__dirname, '..', 'rankings.html'), 'utf8');
  const server = http.createServer((q, r) => { r.writeHead(200, { 'content-type': 'text/html; charset=utf-8' }); r.end(html); });
  await new Promise(done => server.listen(0, '127.0.0.1', done));
  const browser = await chromium.launch();
  const doc = (i, c, tw, r, p, s) => ({ document: { name: 'x', fields: { v: { integerValue: '1' }, i: { stringValue: i }, c: { stringValue: c }, t: { stringValue: tw }, r: { integerValue: String(r) }, p: { integerValue: String(p) }, s: { integerValue: String(s) } } } });
  const load = async (status, body) => {
    const ctx = await browser.newContext({ viewport: { width: 1280, height: 900 } }), page = await ctx.newPage(), errors = [], sent = [];
    page.on('pageerror', e => errors.push(e.message));
    await ctx.route(u => !u.href.startsWith('http://127.0.0.1'), route => {
      const q = route.request();
      if (/firestore\.googleapis\.com/.test(q.url())) { sent.push([q.method(), q.url(), q.postData()]); return route.fulfill({ status, contentType: 'application/json', headers: { 'access-control-allow-origin': '*' }, body: JSON.stringify(body) }); }
      return route.abort();
    });
    await page.goto('http://127.0.0.1:' + server.address().port + '/'); await page.waitForFunction(() => document.querySelector('#state').textContent.indexOf('Loading') < 0);
    return { page, errors, sent, rows: () => page.$$eval('#rows tr', trs => trs.map(tr => [...tr.children].map(td => td.textContent))), close: () => ctx.close() };
  };
  let pg = await load(200, [doc('KN', 'CA', 'Toronto', 5, 0, 1390), doc('DK', 'AU', 'Perth', 5, 3, 3310), doc('JS', 'CA', '', 5, 2, 3010), doc('MT', 'GB', 'Leeds', 3, 0, 800),
    doc('XX', 'GB', '<img src=x onerror=window.__hit=1>', 1, 0, 50), doc('toolong', 'GB', '', 1, 0, 60), doc('ZZ', 'GB', '', 9, 0, 70), doc('QQ', 'GB', '', 1, 0, -5), { readTime: 'x' }]);
  assert.strictEqual(pg.sent.length, 1); assert.strictEqual(pg.sent[0][0], 'POST'); has(pg.sent[0][1], 'projects/breathe-strong-a0c3a'); has(pg.sent[0][2], '"collectionId":"rankings"');
  assert.deepStrictEqual(await pg.rows(), [['1', 'DK', 'Perth, Australia', 'Prestige 3 ★★★', '3,310'], ['2', 'JS', 'Canada', 'Prestige 2 ★★', '3,010'], ['3', 'KN', 'Toronto, Canada', 'Diamond', '1,390'], ['4', 'MT', 'Leeds, United Kingdom', 'Gold', '800']]);
  assert.strictEqual(await pg.page.evaluate(() => window.__hit), undefined); assert.strictEqual(await pg.page.$('#rows img'), null);
  ok('the page lists valid entries by Score, shows initials, place, rank and Score only, and drops anything malformed');
  await pg.page.selectOption('#fc', 'CA'); assert.deepStrictEqual((await pg.rows()).map(r => r.slice(0, 2)), [['1', 'JS'], ['2', 'KN']]);
  await pg.page.selectOption('#ft', 'Toronto'); assert.deepStrictEqual((await pg.rows()).map(r => r[1]), ['KN']);
  await pg.page.selectOption('#fc', ''); assert.strictEqual((await pg.rows()).length, 4); assert.strictEqual(await pg.page.isHidden('#ftw'), true);
  if (SHOTS) await pg.page.screenshot({ path: path.join(SHOTS, 'rankings-page.png'), fullPage: true });
  assert.deepStrictEqual(pg.errors, []); await pg.close();
  ok('country and city filters narrow the list and renumber the places');
  pg = await load(200, [{ readTime: 'x' }]); has(await pg.page.innerText('#state'), 'No one has posted yet'); assert.deepStrictEqual(pg.errors, []); await pg.close();
  pg = await load(403, [{ error: { code: 403, status: 'PERMISSION_DENIED' } }]); has(await pg.page.innerText('#state'), 'aren’t available right now'); assert.deepStrictEqual(await pg.rows(), []); assert.deepStrictEqual(pg.errors, []); await pg.close();
  ok('an empty collection and a refused request each show a plain message instead of a broken page');
  await browser.close(); server.close();
  console.log('PASS: world rankings');
})().catch(e => { console.error('FAIL:', e.message); process.exit(1); });
