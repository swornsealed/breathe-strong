// Takes the app's screens for the store listing, at iPhone 6.9-inch size (1320 x 2868), in the light look, with sample data.
// Nothing on a screen is edited afterwards: every word and number is what the app shows for this sample data.
//   node docs/store/screenshots/web-shots.js          App Store set, into raw/
//   node docs/store/screenshots/web-shots.js play     Google Play set (an Android-shaped screen, Health Connect), into raw-play/
const fs = require('fs'), path = require('path');
const { open } = require('../../../tests/harness');
const PLAY = process.argv[2] === 'play';
const out = path.join(__dirname, PLAY ? 'raw-play' : 'raw');
const fonts = path.join(__dirname, '../../../phone-app/assets/fonts');
const face = (family, file, weight) => `@font-face{font-family:'${family}';font-weight:${weight};src:url(data:font/ttf;base64,${fs.readFileSync(path.join(fonts, file)).toString('base64')})}`;
const FONTS = [['Barlow', 'Barlow-Regular.ttf', 400], ['Barlow', 'Barlow-Medium.ttf', 500], ['Barlow', 'Barlow-SemiBold.ttf', 600], ['Barlow', 'Barlow-Bold.ttf', 700],
  ['Barlow Condensed', 'BarlowCondensed-SemiBold.ttf', 600], ['Barlow Condensed', 'BarlowCondensed-ExtraBold.ttf', 800]].map(f => face(...f)).join('');

(async () => {
  const app = await open({ equip: 'gym', level: { s: 'S', c: 'F' }, airMode: 'core', health: 'on' }, null, { rows: true, moments: false, light: true, viewport: PLAY ? { width: 412, height: 870 } : { width: 440, height: 956 }, scale: 3 });
  const root = path.join(__dirname, '../../..');
  await app.page.route('**/media/**', r => { const f = path.join(root, new URL(r.request().url()).pathname); fs.existsSync(f) ? r.fulfill({ path: f }) : r.abort(); });
  await app.setDay(9 * 7 + 1);
  // sample data: ten weeks in, snoring easing from the low 30s to the high teens, every day done
  await app.ev(`(()=>{S.profile.scoreSrc='app';
    for(let i=1;i<=78;i++){const d=addD(TODAY(),-i),v=Math.round(18+15*i/78+((i*7)%5)-2);S.nights[d]={snore:v,src:'app',tags:i%9===0?['Blocked nose']:[]};
      S.done[d]={imt:1,routine:1,main:1,evening:1}}
    S.done[TODAY()]={imt:1};S.reviews.base={date:addD(TODAY(),-64)};S.ack=S.ack||{v:1,date:TODAY()};save()})()`);
  // sample watch data for the Sleep screen: time asleep, heart rate and oxygen for the last 16 nights
  { const nights = {}, days = {};
    for (let i = 1; i <= 16; i++) { const d = await app.ev(`addD(TODAY(),-${i})`), at = '22:' + String(35 + i % 10).padStart(2, '0');
      nights[d] = { src: PLAY ? 'Health Connect' : 'Apple Watch', asleep: 465, bed: 490, start: at, end: '06:1' + (i % 10), awake: 25, deep: 80, rem: 105, light: 280, oxAvg: 95.2, oxMin: 93 + (i % 3), oxMax: 98, oxN: 38, br: 14.5, hrSleep: 55, rhr: 56 + (i % 5), hrAt: at };
      days[d] = { steps: 6000 + ((i * 1371) % 4000), kcal: 300, exMin: 20 + (i * 7) % 30 }; }
    await app.page.evaluate(p => window.bsHealth.put(p), { v: 1, src: PLAY ? 'Health Connect' : 'Apple Health', nights, days }); }
  await app.page.evaluate(() => { window.BSNative = { postMessage() {} }; });
  await app.page.addStyleTag({ content: FONTS });
  await app.page.evaluate(() => document.fonts.ready);
  const snap = async (name, js) => {
    await app.ev(js); await app.page.evaluate(() => scrollTo(0, 0)); await app.page.waitForTimeout(900);
    await app.page.screenshot({ path: path.join(out, name + '.png') });
    console.log(name, (await app.page.innerText('#view')).replace(/\s+/g, ' ').slice(0, 90));
  };
  await snap('home', "V={s:'today'};render()");
  await snap('train', "go('day')");
  await snap('airway', "go('routine')");
  await snap('night', "V={s:'hsleep'};render()");
  await snap('trend', "go('hprog')");
  await snap('progress', "go('progress')");
  if (PLAY) { await snap('bedcheck', "go('tonight')"); await snap('rank', "go('rank')"); }
  console.log(app.errors);
  await app.close();
})();
