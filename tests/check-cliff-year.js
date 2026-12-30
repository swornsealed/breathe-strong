const {open}=require('./harness'),assert=require('assert'),path=require('path');
(async()=>{
 const app=await open({},null,{rows:true,light:true,day:8}),p=app.page;
 try{
 await p.route('**/media/mascot/*',r=>r.fulfill({path:path.join(__dirname,'../media/mascot',path.basename(r.request().url()))}))
 const results=await app.ev(`(()=>{
 const P=S.profile,rows=Object.values(CLIFF_BANK).flat();
 const log={},unique=new Set(),exchanges=new Set(),miles=new Set();
 let suppress=0;
 for(let d=0;d<366;d++){
 const t=addD(P.start,d),last=d?addD(t,-1):null;
 const choose=(done={},count=0,care=false,rough=false,trend=false)=>cliffChoose(t,done,10,d,count,last,care,rough,trend,d%2?'w':'z2');
 for(const run of [()=>choose(),()=>choose({main:true}),()=>choose({main:true,routine:true,imt:true},d+1)]){const m=run();
 if(!m.auto){suppress++;continue}
 const id=m.key+'-'+m.i;
 if(log[id]&&addD(log[id],30)>t)throw Error('Repeated '+id+' on '+t);
 log[id]=t;unique.add(id);if(m.reply)exchanges.add(id);if(m.key==='milestone')miles.add(id);
 (P.cliffDates||={})[id]=t;(P.cliffSlots||={})[m.slot]=t;
 }
 for(const m of [choose({main:true},0,true),choose({main:true},0,false,true),choose({},0,false,false,true)])
 if(m.banter||m.reply||!['rough','trend','care'].includes(m.key))throw Error('Inappropriate tone');
 for(const hr of [9,15])for(const x of [{}, {main:true}]){const m=cliffChoose(t,x,hr,d,0,last,true,false,false,'w');if(m.pose!=='care')throw Error('Gentle line with pose '+m.pose)}
 }
 delete P.cliffDates;delete P.cliffSlots;
 return [rows.length,new Set(rows.map(r=>r.at(r.length===3?0:-1))).size,exchanges.size,miles.size,unique.size,suppress]
 })()`);
 console.log('total, unique, exchanges, milestones, seen, suppressed',results)
 assert.deepStrictEqual(results.slice(0,4),[294,294,40,40])
 await app.ev("S.done[TODAY()]={main:true};go('today')")
 await p.waitForSelector('.msay span',{timeout:3000})
 for(const width of [320,390]){
 await p.setViewportSize({width,height:780})
 const bad=await app.ev(`(()=>{
 const el=document.querySelector('.msay'),old=el.innerHTML,card=el.closest('.hwm'),bottom=card.offsetHeight,bad=[];
 for(const row of Object.values(CLIFF_BANK).flat()){
 el.textContent=row.length===2?row[1]:row[0];
 if(row.length===3){const s=document.createElement('span');s.style='display:block;margin-top:6px';s.textContent=row[1]+' ›';el.appendChild(s)}
 if(card.offsetHeight!==bottom||card.scrollWidth>card.clientWidth+1)bad.push(row[0]);
 }
 el.innerHTML=old;return bad})()`)
 assert.deepStrictEqual(bad,[])
 }
 await p.setViewportSize({width:390,height:780})
 const snap=async k=>{if(process.env.CLIFF_PREVIEW){await p.waitForTimeout(120);await p.screenshot({path:process.env.CLIFF_PREVIEW+'/'+k+'.png'})}}
 await p.locator('.msc').click({clickCount:3,delay:35})
 assert.strictEqual(await p.innerText('.msay'),'Can I help you?')
 await p.locator('.msc').click({clickCount:2,delay:35})
 assert.strictEqual(await p.innerText('.msay'),'Are we training or poking?')
 await snap('poking')
 await app.ev("go('hme')")
 await p.selectOption('[data-cliff-date=Month]','1');await p.selectOption('[data-cliff-date=Day]','13')
 await app.ev("S.done[addD(TODAY(),-1)]={routine:true};delete S.done[TODAY()];S.profile.cliffSlots={};go('today')")
 await p.waitForSelector('.msay',{timeout:2000})
 assert((await p.innerText('.msay')).includes('birthday'))
 await snap('birthday')
 /* A man whose nights are always heavy is not asked how he is feeling every morning: rough means worse than his own usual. */
 await app.ev("for(let i=1;i<=5;i++)S.nights[addD(TODAY(),-i)]={snore:40};S.profile.cliffSlots={};go('today')")
 assert.notStrictEqual(await app.ev('mascotNow(hubInfo()).key'),'rough')
 assert.strictEqual(await app.ev('mascotNow(hubInfo()).banter'),true)
 await app.ev("S.nights={};for(let i=2;i<=5;i++)S.nights[addD(TODAY(),-i)]={snore:12};S.nights[addD(TODAY(),-1)]={snore:25};S.profile.cliffSlots={};go('today')")
 await p.waitForSelector('.msay',{timeout:2000})
 assert.strictEqual(await app.ev('mascotNow(hubInfo()).key'),'rough')
 await snap('rough')
 await app.ev("S.nights={};S.done[TODAY()]={routine:true,imt:true};go('today')")
 await p.waitForSelector('.msay',{timeout:2000})
 assert.strictEqual(await app.ev('mascotNow(hubInfo()).key'),'milestone')
 await snap('mile')
 /* Season lines only in the southern year, financial-year lines only in Australia, everything else everywhere. */
 assert.deepStrictEqual(await app.ev("['03-01','06-01','06-21','09-01','06-30','07-01','12-25'].map(k=>['au','nz',''].map(p=>+cliffLocalOk(k,p)).join(''))"),['110','110','110','110','100','100','111'])
 /* The party hat is for his birthday, Christmas, New Year and the anniversaries, and nothing else. */
 assert.deepStrictEqual(await app.ev("(()=>{S.profile.cliffTone='cheeky';S.profile.cliffDates={};S.profile.cliffMonth=0;S.profile.cliffDay=0;const f=(t,age)=>cliffChoose(t,{},9,age,0,addD(t,-1),false,false,false,'w').pose==='party';return [f('2027-12-25',40),f('2027-03-10',91),f('2027-10-31',40),f('2027-03-11',40)]})()"),[true,true,false,false])
 assert.deepStrictEqual(app.errors,[])
 }finally{await app.close()}
})().catch(e=>{console.error(e);process.exit(1)})
