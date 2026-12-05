// Google and Apple sign-in inside the installed phone app. Neither shows its sign-in page in the app's web view, so
// the app signs in natively and hands the ID token to window.bsAuth.google or window.bsAuth.apple. In a browser
// nothing changes, and the Apple button only shows in an app build that offers it.
//   node tests/check-appauth.js
const assert = require('assert');
const { open } = require('./harness');
const ok = m => console.log('  ok  ' + m);
// a stand-in for Firebase that records what it was asked to do
const FAKE = `FB={auth:{id:'auth'},Au:{OAuthProvider:function(id){this.credential=o=>({provider:id,idToken:o.idToken,rawNonce:o.rawNonce})},GoogleAuthProvider:Object.assign(function(){},{credential:t=>({provider:'google.com',idToken:t})}),
  signInWithCredential:(a,c)=>{window.__calls.push(c.rawNonce?['credential',a.id,c.provider,c.idToken,c.rawNonce]:['credential',a.id,c.provider,c.idToken]);return window.__reject?Promise.reject({code:'auth/invalid-credential'}):Promise.resolve()},
  signInWithPopup:()=>{window.__calls.push(['popup']);return Promise.resolve()},signInWithRedirect:()=>{window.__calls.push(['redirect'])}}};0`;
const loginScreen = app => app.ev("LOCAL=false;USER=null;render();document.querySelector('[data-act=glogin]')?1:0");
const toastText = app => app.page.evaluate(() => document.querySelector('#toast').textContent);

(async () => {
  const app = await open({ equip: 'gym' });
  await app.page.evaluate(() => { window.__calls = []; });
  assert.strictEqual(await app.page.evaluate(() => window.bsAuth.v), 2);
  assert.strictEqual(await app.page.evaluate(() => window.bsAuth.apple('token', 'nonce')), 'no');
  assert.strictEqual(await app.page.evaluate(() => window.bsAuth.google('token')), 'no'); ok('with no cloud connection the hand-over is refused');

  await app.ev(FAKE);
  if (!(await loginScreen(app))) throw new Error('the sign-in screen did not open');
  await app.page.click('[data-act=glogin]');
  assert.deepStrictEqual(await app.page.evaluate(() => window.__calls), []); ok('the consent box is still required first');
  await app.page.check('#consent'); await app.page.click('[data-act=glogin]');
  assert.deepStrictEqual(await app.page.evaluate(() => window.__calls), [['popup']]); ok('in a browser, sign-in uses the Google pop-up as before');

  await app.page.evaluate(() => { window.__calls = []; window.__msgs = []; window.BSNativeAuth = { postMessage: m => window.__msgs.push(m) }; });
  await app.page.click('[data-act=glogin]');
  assert.deepStrictEqual(await app.page.evaluate(() => [window.__calls, window.__msgs]), [[], ['google']]);
  ok('inside the phone app, the button asks the app to sign in and opens no pop-up');

  assert.strictEqual(await app.page.evaluate(() => window.bsAuth.google('abc.def.ghi')), 'ok');
  assert.deepStrictEqual(await app.page.evaluate(() => window.__calls), [['credential', 'auth', 'google.com', 'abc.def.ghi']]);
  ok('the token from the app signs in to the same account system');

  for (const bad of ['', null, 42, {}]) assert.strictEqual(await app.page.evaluate(b => window.bsAuth.google(b), bad), 'no');
  assert.strictEqual((await app.page.evaluate(() => window.__calls)).length, 1); ok('an empty or malformed token is refused');

  await app.page.evaluate(() => { window.__reject = true; window.bsAuth.google('bad.token'); });
  await app.page.waitForTimeout(100); assert.ok((await toastText(app)).includes('auth/invalid-credential'));
  await app.page.evaluate(() => window.bsAuth.fail('Google sign-in didn’t finish (unknownError).'));
  assert.ok((await toastText(app)).includes('unknownError')); ok('a failed sign-in tells the user, with the reason');

  // Sign in with Apple
  await app.page.evaluate(() => { window.__reject = false; window.__calls = []; window.__msgs = []; });
  await app.ev("USER=null;render();0");
  assert.strictEqual(await app.page.evaluate(() => !!document.querySelector('[data-act=alogin]')), false);
  assert.ok((await app.page.evaluate(() => document.querySelector('#consent').parentNode.textContent)).includes('linked to my Google account'));
  ok('without an app build that offers it, there is no Apple button and the wording is unchanged');

  await app.page.evaluate(() => { window.BSNativeAuthApple = { postMessage: m => window.__msgs.push('apple:' + m) }; });
  await app.ev("render();0");
  const order = await app.page.evaluate(() => [...document.querySelectorAll('[data-act=alogin],[data-act=glogin]')].map(b => b.dataset.act));
  assert.deepStrictEqual(order, ['alogin', 'glogin']);
  assert.ok((await app.page.evaluate(() => document.querySelector('[data-act=alogin]').textContent)).includes('Continue with Apple'));
  assert.ok((await app.page.evaluate(() => document.querySelector('#consent').parentNode.textContent)).includes('linked to my Apple or Google account'));
  ok('in an app build that offers it, Continue with Apple shows above Google and the consent names both');
  const box = async sel => app.page.evaluate(s => { const r = document.querySelector(s).getBoundingClientRect(); return [Math.round(r.width), Math.round(r.height)]; }, sel);
  assert.deepStrictEqual(await box('[data-act=alogin]'), await box('[data-act=glogin]')); ok('the two buttons are the same size');

  await app.page.click('[data-act=alogin]');
  assert.deepStrictEqual(await app.page.evaluate(() => window.__msgs), []); ok('Apple sign-in also needs the consent box first');
  await app.page.check('#consent'); await app.page.click('[data-act=alogin]');
  assert.deepStrictEqual(await app.page.evaluate(() => [window.__calls, window.__msgs]), [[], ['apple:apple']]);
  ok('the button asks the app to sign in with Apple');

  assert.strictEqual(await app.page.evaluate(() => window.bsAuth.apple('aaa.bbb.ccc', 'raw-nonce')), 'ok');
  assert.deepStrictEqual(await app.page.evaluate(() => window.__calls), [['credential', 'auth', 'apple.com', 'aaa.bbb.ccc', 'raw-nonce']]);
  ok('Apple’s token and nonce sign in to the same account system');
  for (const [t, n] of [['', 'n'], ['t', ''], [null, 'n'], ['t', null], [42, {}]]) assert.strictEqual(await app.page.evaluate(([t, n]) => window.bsAuth.apple(t, n), [t, n]), 'no');
  assert.strictEqual((await app.page.evaluate(() => window.__calls)).length, 1); ok('a missing token or nonce is refused');
  await app.page.evaluate(() => { window.__reject = true; window.bsAuth.apple('bad.token', 'n'); });
  await app.page.waitForTimeout(100); assert.ok((await toastText(app)).includes('auth/invalid-credential')); ok('a failed Apple sign-in tells the user, with the reason');
  if (process.argv.includes('--shots')) { require('fs').mkdirSync('tests/shots', { recursive: true }); await app.page.screenshot({ path: 'tests/shots/appauth-apple.png' }); }

  assert.deepStrictEqual(app.errors, []);
  await app.close();
  console.log('PASS: phone app sign-in');
})().catch(e => { console.error('FAIL:', e.message); process.exit(1); });
