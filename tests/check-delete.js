// Deleting an account: the logs and any rankings entry go, then the sign-in account itself. The account system only
// deletes an account after a recent sign-in, so when it asks for one the deletion finishes at the next sign-in.
//   node tests/check-delete.js
const assert = require('assert');
const { open } = require('./harness');
const ok = m => console.log('  ok  ' + m);
// A stand-in for the cloud, signed in as account u1. window.__c records what it was asked to do, in order.
const SIGNIN = `window.__c=[];window.__recent=true;LOCAL=false;USER={uid:'u1',email:'a@b.c'};dbRef='users/u1';
FB={db:{},auth:{},Au:{signOut(){__c.push('signout');USER=null;V={s:'today'};render()},
 deleteUser:async u=>{if(!__recent){const e=new Error('x');e.code='auth/requires-recent-login';throw e}__c.push('deleteUser:'+u.uid);USER=null;V={s:'today'};render()}},
 F:{doc:(db,c,id)=>c+'/'+id,setDoc:async()=>{if(window.__wfail){window.__w=(window.__w||0)+1;if(__wfail==='sync')throw new Error('x');await 0;throw new Error('y')}},deleteDoc:async ref=>{__c.push('del:'+ref)}}};1`;
const settle = app => app.page.waitForTimeout(150);
const toastText = app => app.page.evaluate(() => document.querySelector('#toast').textContent);
const pending = app => app.page.evaluate(() => localStorage.getItem('bs-del'));
const press = async app => { await app.ev("go('settings')"); await app.page.click('[data-act=delacct]:not([data-v])'); };

(async () => {
  const app = await open({ equip: 'gym' });
  await app.ev(SIGNIN); await press(app);
  const warn = await app.page.evaluate(() => document.querySelector('[data-act=delacct][data-v=yes]').parentNode.textContent);
  assert.ok(warn.includes('deletes your account and all your logs') && warn.includes('can’t be undone') && warn.includes('accepted the safety terms is kept for 7 years')); ok('the button is "Delete my account" and says what goes');
  await app.page.click('[data-act=delacct][data-v=no]'); await settle(app);
  assert.deepStrictEqual(await app.ev('__c'), []); ok('Cancel deletes nothing');

  await app.ev("S.rw=S.rw||{};S.rw.post=true;0"); await press(app);
  await app.page.click('[data-act=delacct][data-v=yes]'); await settle(app);
  assert.deepStrictEqual(await app.ev('__c'), ['del:rankings/u1', 'del:users/u1', 'deleteUser:u1']);
  assert.strictEqual(await pending(app), null); assert.ok((await toastText(app)).includes('Account deleted'));
  assert.strictEqual(await app.page.evaluate(() => !!document.querySelector('#delnote')), false);
  ok('after a recent sign-in: the rankings entry, the logs and then the account itself are deleted');

  // the account system wants a fresh sign-in first
  await app.ev(SIGNIN); await app.ev("__recent=false;S.rw.post=false;0"); await press(app);
  await app.page.click('[data-act=delacct][data-v=yes]'); await settle(app);
  assert.deepStrictEqual(await app.ev('__c'), ['del:users/u1', 'signout']);
  assert.strictEqual(await pending(app), 'u1');
  assert.ok((await app.page.evaluate(() => (document.querySelector('#delnote') || {}).textContent || '')).includes('sign in once more'));
  ok('after an old sign-in: the logs are deleted, and the sign-in screen asks for one more sign-in to finish');

  // signing in again to the same account finishes it, before anything loads
  await app.ev("__c=[];__recent=true;0");
  assert.strictEqual(await app.ev("delFinish({uid:'u1'},FB.Au,FB.auth)"), true); await settle(app);
  assert.deepStrictEqual(await app.ev('__c'), ['deleteUser:u1']); assert.strictEqual(await pending(app), null);
  assert.ok((await toastText(app)).includes('Account deleted'));
  assert.strictEqual(await app.page.evaluate(() => !!document.querySelector('#delnote')), false);
  ok('the next sign-in to that account deletes it and clears the request');

  await app.page.evaluate(() => localStorage.setItem('bs-del', 'u1')); await app.ev("__c=[];0");
  assert.strictEqual(await app.ev("delFinish({uid:'u2'},FB.Au,FB.auth)"), false);
  assert.deepStrictEqual(await app.ev('__c'), []); assert.strictEqual(await pending(app), null);
  ok('signing in to a different account deletes nothing and drops the request');
  assert.strictEqual(await app.ev("delFinish({uid:'u1'},FB.Au,FB.auth)"), false); ok('with no request waiting, sign-in carries on as usual');

  await app.page.evaluate(() => localStorage.setItem('bs-del', 'u1')); await app.ev("__c=[];__recent=false;0");
  assert.strictEqual(await app.ev("delFinish({uid:'u1'},FB.Au,FB.auth)"), true); await settle(app);
  assert.deepStrictEqual(await app.ev('__c'), ['signout']); assert.strictEqual(await pending(app), 'u1');
  assert.ok((await toastText(app)).includes('Couldn’t delete')); ok('if it still fails, the request stays and the user is told');

  // a save that fails is tried again by its retry timer, not at once: retrying at once never stops
  for (const how of ['sync', 'async']) {
    await app.ev(`clearTimeout(saveT);window.__w=0;window.__wfail='${how}';dbRef='users/u1';dirty=true;flush();0`); await settle(app);
    assert.deepStrictEqual(await app.ev('[__w,dirty,writing]'), [1, true, false]);
  }
  await app.ev("window.__wfail=null;dbRef=null;0"); ok('a failed save is written once and left for the retry, whether it fails at once or later');

  assert.deepStrictEqual(app.errors, []);
  await app.close();
  console.log('PASS: account deletion');
})().catch(e => { console.error('FAIL:', e.message); process.exit(1); });
