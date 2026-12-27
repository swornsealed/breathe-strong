// Region (Australia or the United States) and the closed browser version.
//   node tests/check-region.js
const assert = require('assert');
const { open } = require('./harness');
const ok = m => console.log('  ok  ' + m);

(async () => {
  const text = async app => (await app.page.textContent('#view')).replace(/\s+/g, ' ');

  // ----- Australia is unchanged, and a profile saved before the question counts as Australia -----
  let app = await open({ equip: 'db' }, null, { rows: true });
  assert.strictEqual(await app.ev('REG()'), 'au');
  await app.setDay(9 * 7); await app.ev("W=null;go('workout',{x:'A'})");
  let t = await text(app);
  assert.ok(/×\s*\d+ m\b/.test(t) && t.includes('kg') && !/\blb\b/.test(t) && !/\d yd\b/.test(t));
  await app.ev("go('settings')");
  t = await text(app);
  assert.ok(t.includes('Units') && t.includes('Kilograms, centimetres and metres.'));
  assert.ok(t.includes('owned and operated by Palladium Labs Pty Ltd') && t.includes('ACN 704 792 656') && t.includes('ABN 18 704 792 656'), 'ownership details in Settings');
  assert.strictEqual(await app.page.getAttribute('[data-act=region][data-v=au]', 'aria-pressed'), 'true');
  ok('Australia: kilograms and metres, as before, with the region shown in Settings');

  // ----- log a workout and measurements in metric, then switch to the United States -----
  await app.ev("W=null;go('workout',{x:'A'})");
  const fi = await app.ev(`W.ex.findIndex(e=>e.n==="Dumbbell farmer's carry")`);
  const li = await app.ev('W.ex.findIndex(e=>e.log&&e.sets.length)');
  await app.page.fill(`[data-wkg="${fi}"]`, '20');
  await app.page.fill(`[data-set="${li}:0:kg"]`, '50');
  await app.page.fill(`[data-set="${li}:0:reps"]`, '8');
  await app.page.click('[data-act=finish]');
  await app.ev("S.checks.body=[{date:TODAY(),a:{h:'180',w:'90',neck:'42',waist:'100'}}];S.pm={[TODAY()]:41};S.nights[TODAY()]={snore:20,neckAM:42};S.weekly.w9={neck:42,waist:100};save()");
  const bmiAu = await app.ev('pers().bmi');
  await app.ev("go('settings')");
  await app.page.locator('[data-act=region][data-v=us]').evaluate(e => e.click()); // the Settings section is folded until tapped
  assert.strictEqual(await app.ev('S.profile.region'), 'us');
  const last = 'S.sessions[S.sessions.length-1]';
  assert.strictEqual(await app.ev(`${last}.ex[${fi}].kg`), '44');
  assert.strictEqual(await app.ev(`${last}.ex[${li}].sets[0].kg`), '110');
  assert.strictEqual(await app.ev(`${last}.ex[${li}].sets[0].reps`), '8');
  assert.deepStrictEqual(await app.ev('S.checks.body[0].a'), { h: '70.9', w: '198.5', neck: '16.5', waist: '39.4' });
  assert.strictEqual(await app.ev('S.pm[TODAY()]'), 16.1);
  assert.strictEqual(await app.ev('S.nights[TODAY()].neckAM'), 16.5);
  assert.deepStrictEqual(await app.ev('[S.weekly.w9.neck,S.weekly.w9.waist]'), [16.5, 39.4]);
  assert.ok(Math.abs(await app.ev('pers().bmi') - bmiAu) < 0.2, 'BMI is the same person in either units');
  ok('switching to the United States converts logged weights to pounds and measurements to inches; BMI holds');

  t = await text(app);
  assert.ok(t.includes('Pounds, inches and yards.'));
  assert.strictEqual(await app.page.getAttribute('[data-act=region][data-v=us]', 'aria-pressed'), 'true');
  await app.setDay(9 * 7 + 2); await app.ev("W=null;go('workout',{x:'A'})");
  t = await text(app);
  assert.ok(t.includes('Last time: 44 lb each hand'), 'last carry weight in pounds');
  assert.ok(/×\s*\d+ yd\b/.test(t) && !/×\s*\d+ m\b/.test(t), 'carries in yards');
  assert.ok(!/\bkg\b/.test(t) && /\blb\b/.test(t), 'no kilograms on the workout');
  assert.ok(/×\s*\d+ m\b/.test(await app.ev(`W.ex[${fi}].sc`)), 'the plan itself is untouched');
  ok('United States workout: pounds and yards on screen, plan text unchanged underneath');

  // wording: doctor, spelling; no emergency number in either region (owner, Dec 2026)
  await app.ev("go('report')");
  t = await text(app);
  assert.ok(!/\bGP\b/.test(t) && /[Dd]octor/.test(t), 'doctor for GP');
  assert.ok(!/apnoea/i.test(t));
  assert.ok(/16\.5 in\b/.test(t) && /198\.5 lb\b/.test(t), 'summary shows inches and pounds');
  assert.strictEqual(await app.ev("usT('stop and call emergency services.')"), 'stop and call emergency services.');
  assert.strictEqual(await app.ev("usT('A physio or your doctor. Sleep apnoea, colour, personalise.')"), 'A physio or your doctor. Sleep apnea, color, personalize.');
  assert.strictEqual(await app.ev("usT(usT('3 × 30 m/side with 5–10 kg'))"), '3 × 30 yd/side with 10–20 lb');
  for (const scr of ['today', 'safety', 'settings', 'progress', 'log', 'plan', 'checks']) {
    await app.ev(`go('${scr}')`);
    t = await text(app);
    assert.ok(!/\bGP\b|apnoea|\bkg\b|\bcm\b|services \(000/.test(t), 'Australian wording left on ' + scr + ': ' + (t.match(/.{30}(\bGP\b|apnoea|\bkg\b|\bcm\b|services \(000).{30}/) || [''])[0]);
  }
  ok('United States wording: doctor, American spelling, no kg or cm on the main screens');

  // ----- and back again -----
  await app.ev("go('settings')");
  await app.page.locator('[data-act=region][data-v=au]').evaluate(e => e.click()); // the Settings section is folded until tapped
  assert.strictEqual(await app.ev(`${last}.ex[${fi}].kg`), '20');
  assert.strictEqual(await app.ev(`${last}.ex[${li}].sets[0].kg`), '50');
  assert.deepStrictEqual(await app.ev('[S.checks.body[0].a.w,S.checks.body[0].a.neck]'), ['90', '41.9']);
  await app.ev("go('report')");
  t = await text(app);
  assert.ok(/doctor/i.test(t) && !/\bGP\b/.test(t) && /\bkg\b/.test(t));
  ok('switching back to Australia restores kilograms and the Australian wording');
  assert.deepStrictEqual(app.errors, []);
  await app.close();

  // ----- set-up asks the region -----
  app = await open(null, null, { rawState: '', rows: true });
  await app.ev('OBON=false;render()'); // the earlier one-page set-up form; the intake has its own check
  t = await text(app);
  assert.ok(t.includes('Where you are') && t.includes('United States') && t.includes('Six quick choices'));
  await app.page.check('[name=region][value=us]');
  await app.page.click('[data-act=setup][data-v=go]');
  assert.strictEqual(await app.ev('S.profile.region'), 'us');
  ok('set-up asks where you are and saves it');
  assert.deepStrictEqual(app.errors, []);
  await app.close();

  // ----- the browser version is closed -----
  app = await open({ equip: 'db' }, null, { rows: true });
  assert.strictEqual(await app.ev('CLOSED()'), false); // local addresses stay open for the tests
  await app.page.evaluate(() => localStorage.setItem('bs-gate', '1'));
  await app.page.reload();
  await app.page.waitForFunction(() => typeof window.__bsEval === 'function');
  t = await text(app);
  assert.ok(t.includes('Breathe Strong is now a phone app') && t.includes('Become a tester') && t.includes('Google Play'));
  assert.ok(t.includes('Your records are still on this device'));
  assert.strictEqual(await app.page.getAttribute('#view a.btn', 'href'), 'mailto:hello@breathestrong.com.au?subject=Breathe%20Strong%20tester');
  assert.strictEqual(await app.page.locator('#nav').isVisible(), false);
  await app.ev("go('workout')");
  assert.ok((await text(app)).includes('Breathe Strong is now a phone app'), 'no screen opens behind the closed page');
  ok('in a browser the program is closed: tester page, backup offered, nothing else opens');

  // inside the phone app it opens as normal
  await app.page.evaluate(() => { window.BSNative = { postMessage() {} }; });
  await app.ev("go('today')");
  t = await text(app);
  assert.ok(!t.includes('Breathe Strong is now a phone app'));
  ok('inside the phone app the program opens as normal');
  assert.deepStrictEqual(app.errors, []);
  await app.close();
  console.log('PASS check-region');
})().catch(e => { console.error('FAIL', e); process.exit(1); });
