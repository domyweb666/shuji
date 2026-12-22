# 今天頁的家：從捏捏史萊姆（只讀）切出窗框、窗台、擺飾、櫃面木紋、窗景，寫進 Assets.xcassets/Home。
# 用法：python tools/slime/home_assets.py <捏捏史萊姆 prototype/web> <窗景 png 資料夾（<id>-day.png、<id>-night.png，1020×1242）>
# 每張都有淺色（白天）和深色（夜晚）兩版，系統切深色就換夜晚，程式不用判斷。圖一律當 2x：1 px = 0.5 點。
import sys, os, json
import numpy as np
from PIL import Image, ImageDraw, ImageFilter
WEB, WIN = sys.argv[1:3]
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..', 'Shuji', 'Assets.xcassets', 'Home')
NIGHT = (38, 42, 92)          # 跟捏捏史萊姆的夜晚疊色一樣
VIEWS = ['Shancheng', 'Dingceng', 'Daotian', 'Yinghua', 'Haibian', 'Yinxing', 'Xueye', 'Jingyu', 'Yundao', 'Baobing']

def tint(im, k=.62):
    a = np.asarray(im.convert('RGBA')).astype(float)
    a[..., :3] = a[..., :3] * (1 - k) + np.array(NIGHT) * k
    return Image.fromarray(a.round().astype('uint8'), 'RGBA')

def put(name, day, night, jpg=False):
    d = os.path.join(OUT, f'{name}.imageset'); os.makedirs(d, exist_ok=True)
    ext = 'jpg' if jpg else 'png'; images = []
    for im, key in ((day, 'day'), (night, 'night')):
        f = f'{name}-{key}.{ext}'
        im.convert('RGB').save(os.path.join(d, f), quality=84) if jpg else im.save(os.path.join(d, f), optimize=True)
        one = dict(filename=f, idiom='universal', scale='2x')
        if key == 'night': one['appearances'] = [dict(appearance='luminosity', value='dark')]
        images.append(one)
    json.dump(dict(images=images, info=dict(author='xcode', version=1)), open(os.path.join(d, 'Contents.json'), 'w'), indent=2)

os.makedirs(OUT, exist_ok=True)
json.dump(dict(info=dict(author='xcode', version=1)), open(os.path.join(OUT, 'Contents.json'), 'w'), indent=2)
art = lambda n: Image.open(f'{WEB}/scene/{n}.webp').convert('RGBA')

plate = art('plate')
frame = plate.crop((114, 258, 879, 1184))          # 窗框，中間是洞
put('Home-Frame', frame, tint(frame))
sill = plate.crop((112, 1184, 880, 1290))          # 窗台：上面 64 px 是台面，下面 42 px 是前緣
# 台面後緣兩角斜出去的地方是牆，用同一列中間的木頭補滿，兩邊才切得齊
s = np.asarray(sill).copy(); mid = s[:, 300:468]
for y in range(s.shape[0]):
    wall = np.abs(s[y, :, :3].astype(int) - np.array([241, 231, 221])).sum(axis=1) < 24
    for x in np.where(wall)[0]:
        if x < 90 or x > 678: s[y, x] = mid[y, x % 168]
sill = Image.fromarray(s, 'RGBA')
put('Home-Sill', sill, tint(sill))

# 櫃面：窗框左右兩根直木條拼成一塊一塊的直木板，壓深，上面白字才讀得到
W, H, N = 880, 900, 8
w = W // N; front = Image.new('RGB', (W, H))
strips = [plate.crop((116, 320, 150, 1120)), plate.crop((843, 320, 877, 1120))]
for i in range(N):
    p = strips[i % 2].convert('RGB')
    if i % 4 > 1: p = p.transpose(Image.FLIP_TOP_BOTTOM)
    a = np.asarray(p.resize((w, H), Image.BICUBIC)).astype(float)
    a = a * np.array([.60, .52, .50]) * (1 + [.0, -.05, .03, -.02, .04, -.04, .01, -.03][i])
    front.paste(Image.fromarray(a.clip(0, 255).astype('uint8')), (i * w, 0))
d = ImageDraw.Draw(front)
for i in range(1, N):
    d.line([(i * w, 0), (i * w, H)], fill=(84, 48, 28), width=3)
    d.line([(i * w + 3, 0), (i * w + 3, H)], fill=(176, 116, 72), width=1)
a = np.asarray(front.filter(ImageFilter.GaussianBlur(.6))).astype(float)
y = np.arange(H)[:, None, None]
a *= (1 - .42 * np.exp(-y / 34.)) * (1 - .16 * y / H)   # 窗台底下的影子、往下慢慢暗
front = Image.fromarray(a.clip(0, 255).astype('uint8'), 'RGB')
put('Home-Front', front, tint(front, .58), jpg=True)

for name, day, night in (('Cloth', 'cloth', None), ('Candle', 'candle', 'candleLit'), ('Jar', 'jar', None), ('Bell', 'bell', None), ('Books', 'books', None)):
    im = art('deco/' + day)
    put('Home-' + name, im, art('deco/' + night) if night else tint(im, .5))
for v in VIEWS:
    put('View-' + v, *[Image.open(f'{WIN}/{v}-{k}.png').convert('RGB').resize((816, 994), Image.LANCZOS) for k in ('day', 'night')], jpg=True)
