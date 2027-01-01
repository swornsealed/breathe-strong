"""Puts each raw screen under a short caption.
   python3 docs/store/screenshots/frame.py         App Store size (iPhone 6.9-inch, 1320 x 2868), from raw/
   python3 docs/store/screenshots/frame.py play    Google Play size (1080 x 1920, 9:16), from raw-play/ into play/"""
import os, sys
from PIL import Image, ImageDraw, ImageFont

HERE = os.path.dirname(os.path.abspath(__file__))
FONT = os.path.join(HERE, '../../../phone-app/assets/fonts/BarlowCondensed-ExtraBold.ttf')
PLAY = sys.argv[1:] == ['play']
W, H = (1080, 1920) if PLAY else (1320, 2868)
SHOTS = [('home', 'DO SOMETHING ABOUT|YOUR SNORING'), ('train', 'ABOUT 20 MINUTES|A DAY'), ('airway', 'AIRWAY EXERCISES,|STEP BY STEP'),
         ('night', 'WAKE UP TO YOUR|SNORE SCORE'), ('trend', 'SEE HOW YOUR|NIGHTS CHANGE'), ('progress', 'TRACK IT AGAINST|YOUR BASELINE')]
if PLAY: SHOTS[3:3] = [('bedcheck', 'A QUICK CHECK|BEFORE YOU SLEEP')]; SHOTS.append(('rank', 'SIX RANKS,|IRON TO DIAMOND'))
SIZE, Y, STEP, SW, Y0, R = (108, 84, 116, 700, 356, 46) if PLAY else (138, 150, 150, 1020, 540, 66)  # the whole screen fits, bottom menu included
TOP, BOTTOM, GOLD, INK = (255, 255, 255), (217, 233, 252), (11, 79, 217), (10, 23, 51)  # white to pale blue; second line in the app's blue

def background():
    im = Image.new('RGB', (W, H)); d = ImageDraw.Draw(im)
    for y in range(H):
        t = y / (H - 1); d.line([(0, y), (W, y)], fill=tuple(round(a + (b - a) * t) for a, b in zip(TOP, BOTTOM)))
    return im

for n, (name, caption) in enumerate(SHOTS, 1):
    canvas = background(); d = ImageDraw.Draw(canvas)
    font = ImageFont.truetype(FONT, SIZE)
    y = Y
    for k, line in enumerate(caption.split('|')):
        w = d.textlength(line, font=font)
        d.text(((W - w) / 2, y), line, font=font, fill=INK if k == 0 else GOLD)
        y += STEP
    shot = Image.open(os.path.join(HERE, 'raw-play' if PLAY else 'raw', name + '.png')).convert('RGB')
    sw = SW; sh = round(shot.height * sw / shot.width); shot = shot.resize((sw, sh), Image.LANCZOS)
    x0, y0, r = (W - sw) // 2, Y0, R
    mask = Image.new('L', (sw, sh), 0); ImageDraw.Draw(mask).rounded_rectangle([0, 0, sw - 1, sh - 1], r, fill=255)
    # a soft edge so the screen sits on the background like a phone
    ImageDraw.Draw(canvas).rounded_rectangle([x0 - 10, y0 - 10, x0 + sw + 9, y0 + sh + 9], r + 10, fill=(196, 214, 240))
    canvas.paste(shot, (x0, y0), mask)
    out = os.path.join(HERE, 'play' if PLAY else '', '%02d-%s.png' % (n, name)); canvas.save(out, optimize=True)
    print(out.split('/')[-1], canvas.size)
