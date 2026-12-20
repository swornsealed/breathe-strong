const { open } = require('./harness');const assert=require('assert');
(async()=>{const app=await open({equip:'gym',level:{s:'F',c:'F'}},null,{rows:true,light:true,viewport:{width:375,height:700},scale:1});
await app.setDay(40);await app.ev("go('routine')");
// skip every move
for(let i=0;i<10;i++)await app.page.click('[data-act=rnext]');
let t=await app.page.innerText('#view');assert.ok(/Nothing timed yet/.test(t),t.slice(0,80));
await app.page.click('[data-act=airpick][data-v=hard]');await app.page.click('[data-act=rdone]');
assert.strictEqual(await app.ev('!!(S.done[TODAY()]||{}).routine'),false);assert.strictEqual(await app.ev('S.done[TODAY()].airLog[0].status+S.done[TODAY()].airLog[0].feel+S.profile.airEase'),'skippedhardtrue');
// focused, manual tick gives credit and keeps the choice
await app.ev("go('routine')");await app.page.click('[data-act=airmode][data-v=core]');assert.strictEqual(await app.ev('rMoves().length+S.profile.airMode'),'5core');
for(let i=0;i<5;i++)await app.page.click('[data-act=rnext]');await app.page.check('#airmanual');await app.page.click('[data-act=rdone]');
assert.strictEqual(await app.ev('S.done[TODAY()].routine&&S.done[TODAY()].airway&&S.done[TODAY()].airLog[1].status'),'manual');
// night log: buttons write the answers
await app.ev("go('log')");await app.page.click('[data-act=airpick][data-id=position][data-v=back]');await app.page.click('[data-act=airpick][data-id=woke][data-v=yes]');await app.page.fill('#snore','12');await app.page.click('[data-act=savenight]');
const n=JSON.parse(await app.ev('JSON.stringify(S.nights[addD(TODAY(),-1)])'));assert.strictEqual(n.position+n.woke,'backyes');assert.ok(n.tags.includes('Slept on back'));
await app.ev("go('evening')");await app.page.click('[data-act=airpick][data-id=bednose][data-v=part]');assert.strictEqual(await app.ev('S.done[TODAY()].ev.noseState'),'part');
// no choice made yet: the short routine, unless the watch is linked or he has been keeping up the full one
await app.ev("delete S.profile.airMode;S.done={};1");assert.strictEqual(await app.ev('airMode()'),'core');
await app.ev("S.wl={k:'x',on:true};1");assert.strictEqual(await app.ev('airMode()'),'full');await app.ev("S.wl=null;for(let i=1;i<=14;i++)if(i%3)S.done[addD(TODAY(),-i)]={routine:true,airway:true};1");assert.strictEqual(await app.ev('airMode()'),'full');
await app.ev("S.done={};1");
// the two-minute start: two moves, keeps the day run, never ticks the routine, and can carry on into the rest
await app.ev("go('today')");await app.page.click('[data-act=quick]');assert.deepStrictEqual(JSON.parse(await app.ev('JSON.stringify(rMoves().map(m=>[m.k,m.reps]))')),[['press',10],['ahh',6]]);
await app.ev("R.completed=['press','ahh'];R.seconds=113;R.date=TODAY();R.ph='done';render()");t=await app.page.innerText('#view');assert.ok(/2 minutes done/.test(t)&&/1 of 5 days this week/.test(t),t.slice(0,120));
await app.page.click('[data-act=airmore]');assert.strictEqual(await app.ev("JSON.stringify([!!S.done[TODAY()].quick,!!S.done[TODAY()].routine,rMoves().length,rMoves()[0].reps,weekGoal(),JSON.parse(window.bsWidget.state()).streak])"),'[true,false,5,10,1,1]');
await app.ev("go('today')");assert.strictEqual(await app.page.locator('[data-act=quick]').count(),0);
// a finished move shows the tick, then clears it
await app.ev("go('routine');okFx(document.querySelector('.rtop+div>div'))");assert.strictEqual(await app.page.locator('.okfx .oktick').count(),1);await app.page.waitForTimeout(2200);assert.strictEqual(await app.page.locator('.okfx').count(),0);
// the morning line never claims quieter nights without the nights to show it
await app.ev("S.nights={};for(let i=1;i<=7;i++)S.done[addD(TODAY(),-i)]={routine:true,airway:true};1");assert.strictEqual(await app.ev('payoff()'),'You trained 7 of the last 7 days.');
assert.deepStrictEqual(app.errors,[]);console.log('PASS: airway routine choices, skipped and off-timer saves, night and bedtime answers');await app.close()})().catch(e=>{console.error(e);process.exit(1)})
