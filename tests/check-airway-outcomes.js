// Run from the repository with node tests/check-airway-outcomes.js.
// Executes the real session callbacks and dispatchers without a network, DOM or clock delays.
const vm=require('node:vm'), fs=require('node:fs'), assert=require('node:assert/strict');
const html=fs.readFileSync(require('node:path').join(__dirname,'../index.html'),'utf8');
const source=html.split('<script>').pop().split('</script>')[0];
const end=source.lastIndexOf('render();try{if(US())');
assert.ok(end>0);
const noop=()=>{},clicks=[],fields={};
const document={addEventListener:(k,h)=>{if(k==='click')clicks.push(h)},querySelector:k=>fields[k]||null,querySelectorAll:()=>[],documentElement:{dataset:{}}};
const sandbox={window:{addEventListener:noop,scrollTo:noop},document,location:{hostname:'localhost',search:''},navigator:{},localStorage:{getItem:()=>null,setItem:noop},setInterval:noop,setTimeout:noop,clearTimeout:noop,clearInterval:noop,console,URLSearchParams,clicks,fields,assert,noop};
function checks(){
 render=beep=buzz=toast=unlock=noop;
 const click=(act,v)=>clicks.forEach(fn=>fn({target:{closest:()=>({dataset:{act,v}})}}));
 const today=TODAY(),ago=i=>addD(today,-i);
 const reset=(wk=6)=>{
  S=blank();S.profile={start:ago(7*(wk-1)),scoreSrc:'app',path:'snorer',level:{s:'A',c:'A'},imt:'yes',equip:'gym',airMode:'full'};
  R=G=T=null;V={s:'routine'};airStart();for(const f in fields)delete fields[f];
 };
 const tick=()=>{const cb=T.cb;T=null;cb()};
 function finish(){
  let n=0,seconds=0;
  while(R.ph!=='done'){
   if(++n>1200)throw Error('timer loop');
   if(R.ph==='ready')click('rgo');
   else{seconds+=T.tot;tick()}
  }
  assert.equal(R.seconds,seconds);return seconds;
 }
 for(const wk of [1,2,3,5,6,13,14,26,27,39,40,52,53]){
  for(const mode of ['core','full']){
   reset(wk);click('airmode',mode);
   const total=mode==="core"?(wk<6?436:806):wk<3?910:wk<6?1000:1535;   // +1 s rest per Tongue slide rep, and per Cheek press pull (owner, Dec 2026)
   assert.ok(routine().includes('<span class="airt">'+mmss(total)+'</span>'));
   assert.equal(sesList(today).find(x=>x.k==='routine').m,Math.ceil(total/60));
   assert.equal(finish(),total);
   click('rdone');assert.equal(S.done[today].airLog[0].status,'complete');
   assert.equal(effort()[0].s,1);
  }
 }
 console.log('PASS 26 complete plans, all stages, exact timer and tile estimates');
 reset();S.checks={mouth:[{a:{jaw:'yes',palate:'yes'}}]};
 assert.equal(airDuration(rMoves()),1535);assert.equal(silentReady(),false);
 S.checks.mouth=[{a:{lift:'yes'}}];click('airsilent');assert.ok(rMoves().find(m=>m.k==='ahh').silent);
 assert.equal(watchMoves().length,0);
 reset(4);S.checks={mouth:[{a:{lift:'yes'}}]};click('airsilent');assert.equal(airSilent(),false);
 reset();S.checkins=[{date:today,sore:{neck:2}}];
 assert.equal(rMoves().length,8);assert.equal(watchMoves().length,0);finish();click('rdone');
 assert.equal(S.done[today].airLog[0].status,'adapted');
 reset();assert.equal(wlPlan('routine').m.split(';').length,10);
 for(let i=0;i<10;i++)click('rnext');click('rdone');
 assert.equal(!!S.done[today].routine,false);assert.equal(S.done[today].airLog[0].status,'skipped');
 reset();click('rgo');tick();for(let i=0;i<10;i++)click('rnext');
 fields['#airfeel']={value:'hard'};click('rdone');
 assert.equal(S.done[today].airLog[0].status,'partial');assert.ok(airHold());assert.equal(airDuration(rMoves()),910);
 reset();for(let i=0;i<10;i++)click('rnext');fields['#airmanual']={checked:true};click('rdone');
 assert.equal(S.done[today].airLog[0].status,'manual');assert.ok(S.done[today].routine);
 reset();click('airmode','vowels');assert.match(routine(),/EEE.*AWW.*OOO/s);assert.equal(finish(),177);
 click('rdone');assert.ok(S.done[today].vowels);assert.ok(!S.done[today].routine);
 reset();click('sing');sing();for(const drill of SING)click('snext');click('sdone');assert.ok(!S.done[today].routine);
 click('sing');sing();for(const drill of SING){click('sgo');tick()}click('sdone');
 assert.ok(S.done[today].sing);assert.equal(airDay(S.done[today]),false);
 reset();R.i=9;click('rgo');assert.equal(T.tot,4);assert.equal(R.ph,'in');tick();assert.equal(T.tot,6);
 assert.match(routine(),/Breathe out through pursed lips/);tick();assert.equal(R.ph,'in');
 console.log('PASS technique gates, sore neck, Garmin guard, manual, partial, skipped, vowel, singing and paced breathing');
 reset();for(let i=1;i<=6;i++)S.nights[ago(i)]={src:'app',snore:i<=3?10:0,tags:i<=3?['Slept on back']:[]};
 assert.equal(posInsight(),null);
 for(let i=1;i<=6;i++)S.nights[ago(i)].position=i<=3?'back':'side';
 assert.match(posInsight(),/on your side 0/);assert.doesNotMatch(posInsight(),/Infinity/);
 assert.equal(weekly()[0].v,5);
 reset();const rec={minutes:240,loud:30,very:18,version:4};
 assert.equal(window.bsRecorder.score(ago(1),30,{auto:true,rec}),'ok');
 assert.equal(window.bsRecorder.score(ago(2),0,{auto:true,rec:{minutes:240,loud:0,very:0}}),'ok');
 S.nights[ago(3)]={src:'snorelab',snore:90,woke:'yes'};
 S.nights[ago(2)].woke='no';
 assert.equal(window.bsRecorder.score(ago(3),10,{auto:true,rec}),'kept');
 assert.equal(recCounts({minutes:40,loud:50,very:0}),null);
 const out=nightOutcome(airDates(ago(14),14));
 assert.equal(out.loud,10);assert.equal(out.woke,1);assert.equal(out.observed,2);assert.equal(out.score,15);
 assert.equal(window.bsRecorder.score(ago(1),30,{auto:true,rec:{...rec,loud:6}}),'ok');
 assert.equal(S.nights[ago(1)].rec.loud,6);
 assert.ok(log().indexOf('id="woke"')<log().indexOf('id="snore"'));
 fields['#woke']={value:'no'};fields['#position']={value:'side'};fields['#noseState']={value:'part'};fields['#sideSetup']={checked:true};fields['#conditions']={checked:false};
 const n={snore:30,src:'app',tags:[]};saveObservations(S.nights[ago(1)],n);
 assert.equal(n.rec.loud,6);assert.ok(n.tags.includes('Blocked nose'));assert.equal(n.sideSetup,true);
 reset();changeTrial('side');assert.match(airTrialCard(),/as usual/);
 S.airTrials[0].start=ago(7);assert.match(airTrialCard(),/Try your side/);
 S.airTrials[0].start=ago(14);assert.match(airTrialCard(),/Too few/);
 for(let i=1;i<=14;i++)S.nights[ago(i)]={src:'app',snore:i>7?10:0,tags:[],sideSetup:i<=7};
 assert.match(airTrialCard(),/difference -10/);
 changeTrial('routine');assert.ok(airTrial().active);S.airTrials[1].start=ago(84);assert.ok(!airTrial().active);
 assert.match(airTrialCard(),/Too few/);
 for(let i=85;i<=98;i++)S.nights[ago(i)]={src:'app',snore:30,tags:[]};
 assert.match(airTrialCard(),/difference -25/);
 finish();click('rdone');const rows=csv().split('\n');assert.ok(rows.every(row=>row.split(',').length===rows[0].split(',').length));
 for(const fn of [progress,log,report,evening,hubHome,hubProg,hubTrain,hubSleep,airOutcomes]){
  const s=fn();assert.ok(!/NaN|Infinity|undefined/.test(s.replace(/data:image[^"]+/g,'')),fn.name);
 }
 console.log('PASS nightly measures, zero comparators, scales, trials, CSV alignment and screen templates');
}
vm.runInNewContext(source.slice(0,end)+'\n('+checks.toString()+')();\n}',sandbox,{timeout:10000});
