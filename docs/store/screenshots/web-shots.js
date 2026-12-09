// Takes the program's screens for the store listing, at iPhone 6.9-inch size (1320 x 2868), with sample data.
//   node docs/store/screenshots/web-shots.js
const fs = require('fs'), path = require('path');
const { open } = require('../../../tests/harness');
const out = path.join(__dirname, 'raw');
const fonts = path.join(__dirname, '../../../phone-app/assets/fonts');
const face = (family, file, weight) => `@font-face{font-family:'${family}';font-weight:${weight};src:url(data:font/ttf;base64,${fs.readFileSync(path.join(fonts, file)).toString('base64')})}`;
const FONTS = [['Barlow', 'Barlow-Regular.ttf', 400], ['Barlow', 'Barlow-Medium.ttf', 500], ['Barlow', 'Barlow-SemiBold.ttf', 600], ['Barlow', 'Barlow-Bold.ttf', 700],
  ['Barlow Condensed', 'BarlowCondensed-SemiBold.ttf', 600], ['Barlow Condensed', 'BarlowCondensed-ExtraBold.ttf', 800]].map(f => face(...f)).join('');

(async () => {
  const app = await open({ equip: 'gym', level: { s: 'S', c: 'S' } }, null, { rows: true, viewport: { width: 440, height: 956 }, scale: 3 });
  await app.setDay(9 * 7 + 1);
  // sample data: ten weeks in, snoring easing from the low 30s to the high teens, every day done
  await app.ev(`(()=>{S.profile.scoreSrc='app';
    for(let i=1;i<=78;i++){const d=addD(TODAY(),-i),v=Math.round(18+15*i/78+((i*7)%5)-2);S.nights[d]={snore:v,src:'app',tags:i%9===0?['Blocked nose']:[]};
      S.done[d]={imt:1,routine:1,main:1,evening:1}}
    S.done[TODAY()]={imt:1};S.ack=S.ack||{v:1,date:TODAY()};save()})()`);
  await app.page.evaluate(() => { window.BSNative = { postMessage() {} }; });
  await app.page.addStyleTag({ content: FONTS });
  await app.page.evaluate(() => document.fonts.ready);
  const snap = async (name, js) => {
    await app.ev(js); await app.page.evaluate(() => scrollTo(0, 0)); await app.page.waitForTimeout(250);
    await app.page.screenshot({ path: path.join(out, name + '.png') });
    console.log(name, (await app.page.innerText('#view')).replace(/\s+/g, ' ').slice(0, 90));
  };
  await snap('home', "V={s:'today'};render()");
  await snap('train', "go('day')");
  await snap('airway', "go('routine')");
  await snap('progress', "V={s:'progress'};render()");
  await snap('sleep', "V={s:'hsleep'};render()");
  console.log(app.errors);
  await app.close();
})();
