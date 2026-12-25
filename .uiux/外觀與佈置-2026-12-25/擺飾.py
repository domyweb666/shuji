# 大家頁的擺飾：從捏捏史萊姆（只讀）搬四張進 Shuji/Assets.xcassets/Decor，再用窗框加窗景拼一張相框。
# 用法：python 擺飾.py            不用參數，不連網，不花點數
# 每張都有白天、夜晚兩版（夜晚照 tools/slime/home_assets.py 的 tint 壓色），圖一律當 2x。
# 多肉與石頭碗的盆口有一圈偏藍的灰邊，放在深色牆上看得到，這裡把那一圈改回陶土的米色。
import os, json
import numpy as np
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.join(HERE, '..', '..')
SCENE = 'E:/捏捏史萊姆/nienie-slime/prototype/web/scene'
HOME = os.path.join(ROOT, 'Shuji', 'Assets.xcassets', 'Home')
OUT = os.path.join(ROOT, 'Shuji', 'Assets.xcassets', 'Decor')
NIGHT = (38, 42, 92)

def tint(im, k=.5):
    a = np.asarray(im.convert('RGBA')).astype(float)
    a[..., :3] = a[..., :3] * (1 - k) + np.array(NIGHT) * k
    return Image.fromarray(a.round().astype('uint8'), 'RGBA')

def put(name, day, night):
    d = os.path.join(OUT, f'{name}.imageset'); os.makedirs(d, exist_ok=True)
    images = []
    for im, key in ((day, 'day'), (night, 'night')):
        f = f'{name}-{key}.png'; im.save(os.path.join(d, f), optimize=True)
        one = dict(filename=f, idiom='universal', scale='2x')
        if key == 'night': one['appearances'] = [dict(appearance='luminosity', value='dark')]
        images.append(one)
    json.dump(dict(images=images, info=dict(author='xcode', version=1)), open(os.path.join(d, 'Contents.json'), 'w'), indent=2)

def warm_rim(im):
    """偏藍的灰（藍比紅多）改成同樣明暗的米色。葉子是綠的、石頭是暖灰，都不會被動到"""
    a = np.asarray(im.convert('RGBA')).astype(float)
    r, g, b = a[..., 0], a[..., 1], a[..., 2]
    cool = np.clip((b - r + 2) / 14.0, 0, 1)            # 藍比紅多多少，0 到 1
    cool *= (np.abs(g - (r + b) / 2) < 14)               # 綠色的不算
    lum = (r * .3 + g * .59 + b * .11) / 255.0
    cream = np.array([236, 219, 193.0])                  # 盆子本身的米色
    warm = np.clip(lum[..., None] * 1.16, 0, 1) * cream
    a[..., :3] = a[..., :3] * (1 - cool[..., None]) + warm * cool[..., None]
    return Image.fromarray(a.round().clip(0, 255).astype('uint8'), 'RGBA')

def photo_frame():
    """相框：窗框縮小當框，裡面放海邊那一扇窗景"""
    out = []
    for key in ('day', 'night'):
        frame = Image.open(os.path.join(HOME, 'Home-Frame.imageset', f'Home-Frame-{key}.png')).convert('RGBA')
        view = Image.open(os.path.join(HOME, 'View-Haibian.imageset', f'View-Haibian-{key}.jpg')).convert('RGBA')
        W = 240; H = round(W * frame.height / frame.width)
        f = frame.resize((W, H), Image.LANCZOS)
        hole = np.asarray(f)[..., 3] < 128
        ys, xs = np.where(hole)
        x0, x1, y0, y1 = xs.min(), xs.max() + 1, ys.min(), ys.max() + 1
        # 窗景裁成洞的比例，留中間偏下（海和沙灘）
        vw, vh = view.size; want = (x1 - x0 + 4) / (y1 - y0 + 4)
        ch = round(vw / want); top = max(0, min(vh - ch, round(vh * .30)))
        pic = view.crop((0, top, vw, top + ch)).resize((x1 - x0 + 4, y1 - y0 + 4), Image.LANCZOS)
        card = Image.new('RGBA', (W, H), (0, 0, 0, 0))
        card.paste(pic, (x0 - 2, y0 - 2))
        card.alpha_composite(f)
        out.append(card)
    return out

os.makedirs(OUT, exist_ok=True)
json.dump(dict(info=dict(author='xcode', version=1)), open(os.path.join(OUT, 'Contents.json'), 'w'), indent=2)
art = lambda n: Image.open(f'{SCENE}/{n}.webp').convert('RGBA')
for name, src, fix in (('Decor-Plant', 'succ', True), ('Decor-Pebbles', 'peb', True), ('Decor-Bowl', 'bowl', False), ('Decor-Teru', 'deco/teru', False)):
    im = art(src)
    if fix: im = warm_rim(im)
    put(name, im, tint(im))
put('Decor-Frame', *photo_frame())

# 看一眼：十件排在淺牆、深牆上
def sheet():
    names = [('Home', 'Home-Books'), ('Home', 'Home-Candle'), ('Home', 'Home-Jar'), ('Home', 'Home-Cloth'), ('Home', 'Home-Bell'),
             ('Decor', 'Decor-Plant'), ('Decor', 'Decor-Pebbles'), ('Decor', 'Decor-Bowl'), ('Decor', 'Decor-Teru'), ('Decor', 'Decor-Frame')]
    W = 60 + sum(Image.open(os.path.join(ROOT, 'Shuji', 'Assets.xcassets', g, n + '.imageset', n + '-day.png')).width + 30 for g, n in names)
    big = Image.new('RGBA', (W, 1160), (0, 0, 0, 255))
    for row, (key, wall) in enumerate((('day', (242, 231, 220, 255)), ('night', (59, 57, 74, 255)))):
        band = Image.new('RGBA', (W, 580), wall); x = 30
        for g, n in names:
            im = Image.open(os.path.join(ROOT, 'Shuji', 'Assets.xcassets', g, n + '.imageset', f'{n}-{key}.png')).convert('RGBA')
            band.alpha_composite(im, (x, 560 - im.height)); x += im.width + 30
        big.alpha_composite(band, (0, row * 580))
    big.save(os.path.join(HERE, '擺飾-十件.png'))
sheet()
print('好了')
