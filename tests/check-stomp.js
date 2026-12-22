const assert=require('assert');
const {open}=require('./harness');
(async()=>{
 // The missing-picture case runs in a browser of its own: once the sheet has loaded, the browser keeps it in memory
 // and a blocked request no longer fails.
 for(const offline of [false,true]){
 const app=await open({},null,{rows:true,moments:true,light:true});
 const page=app.page;
 try {
  await app.setDay(84);
  // Diamond plays its own film, so both pictures are served
  await page.route('**/media/rewards/*-v1.webp',route=>offline?route.abort():route.fulfill({
   path:require('path').join(__dirname,'../media/rewards',new URL(route.request().url()).pathname.split('/').pop()),contentType:'image/webp'
  }));
  for(const [n,name] of offline?[[5,'Bronze']]:[[30,'Gold'],[5,'Bronze'],[15,'Silver'],[45,'Platinum'],[60,'Diamond']]){
   await page.setViewportSize({width:n===30?390:320,height:n===30?844:640});
   await page.emulateMedia({reducedMotion:n===30?'no-preference':'reduce'});
   await app.ev(`S.done={};delete S.rw;for(let j=0;j<${n-1};j++)S.done[addD(S.profile.start,j)]={routine:true,imt:true};go('today')`);
   await app.ev(`S.done[addD(S.profile.start,${n-1})]={routine:true,imt:true};render()`);
   await page.waitForSelector('#promo.stomp',{timeout:2500});
   assert((await page.textContent('#promo strong')).includes(name));
   if(offline)await page.waitForSelector('.stArt svg');
   else await page.waitForSelector('.stArt canvas:visible',{timeout:2500});
   if(n===30){
    await page.waitForTimeout(4400);
    await app.ev('render()');
    await page.waitForSelector('.stArt canvas:visible');
   }
   if(process.env.STOMP_SHOTS)await page.screenshot({path:process.env.STOMP_SHOTS+'/'+name+(offline?'Fallback':'')+'.png'});
   assert(await page.evaluate(()=>document.querySelector('#promo button').scrollWidth<=document.querySelector('#promo').clientWidth+1));
   await page.click('#promo strong');
   await page.waitForSelector('#promo',{state:'detached',timeout:1500});
   assert.strictEqual(await app.ev('S.rw.promo'),undefined);
   await page.waitForSelector('.hhm .hwkc');
   console.log('ok',name,offline?'fallback':n===30?'animation':'reduced motion');
  }
  assert.deepStrictEqual(app.errors,[]);
 }finally{await app.close()}
 }
})().catch(e=>{console.error(e);process.exit(1)});
