"""Makes the two Google Play graphics.
   python3 docs/store/graphics/make.py
   icon-512.png       the app icon, 512 x 512, from the app's own icon
   feature-1024.png   the feature graphic, 1024 x 500: name, one line, Cliff and the Home screen (sample data)"""
import os
from PIL import Image, ImageDraw, ImageFont

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.join(HERE, '../../..')
FONTS = os.path.join(ROOT, 'phone-app/assets/fonts')
INK, BLUE, PALE = (10, 23, 51), (11, 79, 217), (217, 233, 252)

icon = Image.open(os.path.join(ROOT, 'phone-app/ios/Runner/Assets.xcassets/AppIcon.appiconset/Icon-App-1024x1024@1x.png')).convert('RGBA')
icon.resize((512, 512), Image.LANCZOS).save(os.path.join(HERE, 'icon-512.png'), optimize=True)

W, H, K = 1024, 500, 2  # drawn at twice the size, then reduced, for clean edges
im = Image.new('RGB', (W * K, H * K)); d = ImageDraw.Draw(im)
for x in range(W * K):
    t = x / (W * K - 1); d.line([(x, 0), (x, H * K)], fill=tuple(round(255 + (b - 255) * t) for b in PALE))

# the Home screen, in a simple phone outline, running off the bottom edge
shot = Image.open(os.path.join(HERE, '../screenshots/raw-play/home.png')).convert('RGB')
sw = 250 * K; sh = round(shot.height * sw / shot.width); shot = shot.resize((sw, sh), Image.LANCZOS)
x0, y0, r = 742 * K, 44 * K, 26 * K
d.rounded_rectangle([x0 - 7 * K, y0 - 7 * K, x0 + sw + 7 * K, y0 + sh + 7 * K], r + 7 * K, fill=(196, 214, 240))
mask = Image.new('L', (sw, sh), 0); ImageDraw.Draw(mask).rounded_rectangle([0, 0, sw - 1, sh - 1], r, fill=255)
im.paste(shot, (x0, y0), mask)

# Cliff, standing beside it
cliff = Image.open(os.path.join(ROOT, 'media/mascot/hello-v1.webp')).convert('RGBA')
ch = 360 * K; cw = round(cliff.width * ch / cliff.height); cliff = cliff.resize((cw, ch), Image.LANCZOS)
im.paste(cliff, (530 * K, (H - 36) * K - ch), cliff)

# the lungs mark, the name and one line
mark = icon.resize((64 * K, 64 * K), Image.LANCZOS); mm = Image.new('L', mark.size, 0); ImageDraw.Draw(mm).rounded_rectangle([0, 0, mark.width - 1, mark.height - 1], 14 * K, fill=255)
im.paste(mark, (56 * K, 96 * K), mm)
big = ImageFont.truetype(os.path.join(FONTS, 'BarlowCondensed-ExtraBold.ttf'), 92 * K)
d.text((54 * K, 176 * K), 'BREATHE', font=big, fill=INK); d.text((54 * K, 262 * K), 'STRONG', font=big, fill=BLUE)
small = ImageFont.truetype(os.path.join(FONTS, 'Barlow-SemiBold.ttf'), 27 * K)
d.text((56 * K, 376 * K), 'Airway and breathing exercises', font=small, fill=INK); d.text((56 * K, 410 * K), 'for men who snore.', font=small, fill=INK)
im.resize((W, H), Image.LANCZOS).save(os.path.join(HERE, 'feature-1024.png'), optimize=True)
for f in ('icon-512.png', 'feature-1024.png'):
    p = os.path.join(HERE, f); print(f, Image.open(p).size, Image.open(p).mode, os.path.getsize(p) // 1024, 'KB')
