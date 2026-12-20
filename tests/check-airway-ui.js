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
assert.deepStrictEqual(app.errors,[]);console.log('PASS: airway routine choices, skipped and off-timer saves, night and bedtime answers');await app.close()})().catch(e=>{console.error(e);process.exit(1)})
