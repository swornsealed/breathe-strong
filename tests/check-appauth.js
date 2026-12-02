// Google sign-in inside the installed phone app. Google will not show its sign-in page in the app's web view, so
// the app signs in natively and hands the ID token to window.bsAuth.google. In a browser nothing changes.
//   node tests/check-appauth.js
const assert = require('assert');
const { open } = require('./harness');
const ok = m => console.log('  ok  ' + m);
// a stand-in for Firebase that records what it was asked to do
const FAKE = `FB={auth:{id:'auth'},Au:{GoogleAuthProvider:Object.assign(function(){},{credential:t=>({provider:'google.com',idToken:t})}),
  signInWithCredential:(a,c)=>{window.__calls.push(['credential',a.id,c.provider,c.idToken]);return window.__reject?Promise.reject({code:'auth/invalid-credential'}):Promise.resolve()},
  signInWithPopup:()=>{window.__calls.push(['popup']);return Promise.resolve()},signInWithRedirect:()=>{window.__calls.push(['redirect'])}}};0`;
const loginScreen = app => app.ev("LOCAL=false;USER=null;render();document.querySelector('[data-act=glogin]')?1:0");
const toastText = app => app.page.evaluate(() => document.querySelector('#toast').textContent);

(async () => {
  const app = await open({ equip: 'gym' });
  await app.page.evaluate(() => { window.__calls = []; });
  assert.strictEqual(await app.page.evaluate(() => window.bsAuth.v), 1);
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
  assert.deepStrictEqual(app.errors, []);
  await app.close();
  console.log('PASS: phone app sign-in');
})().catch(e => { console.error('FAIL:', e.message); process.exit(1); });
