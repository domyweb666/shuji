# 帶東西出門：史萊姆撿回來的十樣小東西和熱氣球，寫進 Assets.xcassets/Trip，另外排一張總覽圖。
# 用法：python tools/slime/trip_assets.py（來源都只讀；重跑結果一樣）
# 每張只有一版，深色也用同一張。圖一律當 2x：1 px = 0.5 點。
import json, math, os
import numpy as np
from PIL import Image, ImageDraw, ImageFilter
ROOT = 'E:/習慣地瓜/shuji'
WIN = 'E:/捏捏史萊姆/_wt-好玩/ios/NieNie/Resources/win/win-{}.webp'
DEMO = ROOT + '/.uiux/出門與回來-試玩稿-2026-12-23/a/{}.png'
OUT = ROOT + '/Shuji/Assets.xcassets/Trip'
SHEET = ROOT + '/.uiux/帶東西出門-2026-12-23/圖總覽.png'
S = 8                         # 先放大 8 倍再縮回來，邊緣才順

def trim(im):
    return im.crop(im.getchannel('A').point(lambda v: 255 * (v > 24)).getbbox())

def fit(im, long=240):        # 裁到內容邊緣，長邊縮到 long
    im = trim(im); k = long / max(im.size)
    return im.resize((round(im.width * k), round(im.height * k)), Image.BOX if k < .5 else Image.LANCZOS)

def flat(path, colors, soft=.8):       # 原圖很小：放大後每一點歸到最近的色塊，邊緣重新變利，也順便去掉原圖的淺色邊
    im = Image.open(path).convert('RGBA')
    pad = Image.new('RGBA', (im.width + 8, im.height + 8)); pad.paste(im, (4, 4))
    big = pad.resize((pad.width * S, pad.height * S), Image.BICUBIC).convert('RGBa').filter(ImageFilter.GaussianBlur(S * soft)).convert('RGBA')
    a = np.asarray(big).astype(int); pal = np.array([hexa(c) for c in colors])
    near = ((a[..., None, :3] - pal) ** 2).sum(-1).argmin(-1)
    return Image.fromarray(np.dstack([pal[near], np.where(a[..., 3] > 127, 255, 0)]).astype('uint8'), 'RGBA')

hexa = lambda c: tuple(int(c[i:i + 2], 16) for i in (1, 3, 5))

class Pen:                    # 240×240 的座標，實際畫在 S 倍大的紙上
    def __init__(self): self.im = Image.new('RGBA', (240 * S, 240 * S))
    def mask(self, pts):
        m = Image.new('L', self.im.size); ImageDraw.Draw(m).polygon([(x * S, y * S) for x, y in pts], fill=255); return m
    def fill(self, pts, color, inside=None):
        m = self.mask(pts)
        if inside is not None: m = Image.fromarray(np.minimum(np.asarray(m), np.asarray(inside)))
        self.im.paste(hexa(color) + (255,), (0, 0), m); return m
    def line(self, pts, color, w0, w1=None):   # 一路畫圓點，兩頭是圓的，粗細可以變
        d = ImageDraw.Draw(self.im); w1 = w0 if w1 is None else w1
        for i, (x, y) in enumerate(pts):
            r = (w0 + (w1 - w0) * i / (len(pts) - 1)) / 2
            d.ellipse([(x - r) * S, (y - r) * S, (x + r) * S, (y + r) * S], fill=hexa(color) + (255,))

def curve(*p, n=240):         # 貝茲曲線，三點或四點
    k = len(p) - 1
    return [tuple(sum(math.comb(k, j) * (1 - t) ** (k - j) * t ** j * q[c] for j, q in enumerate(p)) for c in (0, 1)) for t in (i / n for i in range(n + 1))]

def oval(cx, cy, rx, ry, n=360, lump=lambda t: 1):
    return [(cx + rx * lump(t) * math.cos(t), cy + ry * lump(t) * math.sin(t)) for t in (2 * math.pi * i / n for i in range(n))]

def petal():                  # 花瓣：頂端一個小缺口、底部收尖，斜斜躺著
    p = Pen()
    def shape(k=1, dx=0, dy=0):
        half = curve((120, 232), (58, 196), (22, 92), (70, 34)) + curve((70, 34), (88, 12), (104, 14), (120, 40))
        return [(120 + (x - 120) * k + dx, 130 + (y - 130) * k + dy) for x, y in half + [(240 - x, y) for x, y in half[::-1]]]
    m = p.fill(shape(), '#F29DB6')
    m = p.fill(shape(.93, -5, -5), '#F9C3D2', m)
    for x, y, w in ((92, 96, 4), (120, 84, 5), (148, 96, 4)):      # 從底部散開的三條淡脈
        p.line(curve((120, 206), ((120 + x) / 2 + (x - 120) * .35, 150), (x, y)), '#F29DB6', w + 2, 2)
    p.line(curve((80, 62), (64, 84), (66, 116)), '#FEE6EC', 9, 9)
    return p.im.rotate(-32, Image.BICUBIC, expand=True)

def leaf():                   # 大葉子：一整片帶柄，可以舉起來當傘。檳榔樹那叢單獨拿出來像草，只用它的綠
    p = Pen()
    half = curve((120, 186), (62, 190), (22, 142), (34, 88)) + curve((34, 88), (46, 44), (92, 24), (120, 6))
    def shape(k=1, dx=0, dy=0):
        return [(120 + (x - 120) * k + dx, 104 + (y - 104) * k + dy) for x, y in half + [(240 - x, y) for x, y in half[::-1]]]
    p.line(curve((120, 176), (120, 206), (130, 234)), '#326645', 9, 11)
    m = p.fill(shape(), '#326645')
    m = p.fill(shape(.94, -3, -4), '#3F7D54', m)
    for y, r in ((66, 40), (100, 58), (134, 58)):
        for d in (-1, 1):
            p.line(curve((120, y + 26), (120 + d * r * .6, y + 8), (120 + d * r, y - 12)), '#6FA57F', 4, 2)
    p.line(curve((120, 184), (120, 100), (120, 26)), '#6FA57F', 6, 2.5)
    return p.im.rotate(-18, Image.BICUBIC, expand=True)

def ginkgo():                 # 銀杏葉：扇形、中間一道缺口、長柄
    p = Pen(); cx, cy = 120, 160
    def rim(t):               # t：0 左端到 1 右端
        a = math.radians(198 + 144 * t)
        r = 128 + 5 * math.sin(t * math.pi * 9) - 50 * math.exp(-((t - .5) / .035) ** 2) - 16 * math.exp(-(min(t, 1 - t) / .03) ** 2)
        return cx + r * math.cos(a), cy + r * math.sin(a) * .98
    arc = [rim(i / 500) for i in range(501)]
    m = p.fill(arc + curve(arc[-1], (170, 134), (128, 150), (124, 172)) + curve((116, 172), (112, 150), (70, 134), arc[0]), '#F8CB47')
    for t in (.1, .21, .32, .42, .58, .68, .79, .9):
        x, y = rim(t); tip = (cx + (x - cx) * .8, cy + (y - cy) * .8)
        p.line(curve((120, 164), ((120 + tip[0]) / 2, (164 + tip[1]) / 2 + 4), tip), '#E5A62B', 3.4, 1.8)
    p.line(curve((120, 160), (120, 196), (134, 230)), '#A8752E', 6, 8)
    return p.im

def snowball():               # 雪球：白的，靠右下的藍影子在淺色牆前看得見
    p = Pen(); lump = lambda t: 1 + .006 * math.sin(3 * t + .6) + .004 * math.sin(7 * t)
    m = p.fill(oval(120, 120, 112, 110, lump=lump), '#A9BEDD')
    p.fill(oval(116, 115, 109, 107, lump=lump), '#D3E0F1', m)
    p.fill(oval(103, 101, 95, 92, lump=lump), '#FFFFFF', m)
    for x, y, r in ((72, 128, 9), (112, 150, 6), (128, 84, 7)): p.fill(oval(x, y, r * 1.35, r), '#E3EBF7')
    for x, y, r in ((196, 158, 6), (156, 202, 6)): p.fill(oval(x, y, r * 1.35, r), '#F6F9FE')
    return p.im

def flag():                   # 冰旗：左邊補一根短桿
    f = trim(flat(WIN.format('Baobing-day-9'), ['#FFFFFF', '#50A8D9', '#D8382E'], .45))
    f = f.crop((2 * S, 0, f.width - 2 * S, f.height))     # 白浪兩頭凸出旗面一點點，切齊
    im = Image.new('RGBA', (f.width + 9 * S, f.height + 34 * S)); d = ImageDraw.Draw(im)
    im.paste(f, (8 * S, 11 * S), f)
    d.rounded_rectangle([2 * S, 4 * S, 8 * S, im.height - 1], 3 * S, fill=hexa('#8A5A3A') + (255,))
    d.ellipse([0, 0, 10 * S, 10 * S], fill=hexa('#B9784A') + (255,))
    return im

def star():                   # 海星：原圖邊緣有鋸齒，磨圓；補幾顆淺色小點，才不像一般的星星
    im = flat(DEMO.format('star'), ['#F69B57'], 2.4); d = ImageDraw.Draw(im)
    cx, cy = 80 * S, 84 * S
    for i in range(5):
        a = math.radians(-90 + 72 * i)
        for far, r in ((18, 3.4), (32, 2.8), (45, 2.1)):
            x, y = cx + far * S * math.cos(a), cy + far * S * math.sin(a)
            d.ellipse([x - r * S, y - r * S, x + r * S, y + r * S], fill=hexa('#FFD3A6') + (255,))
    return im

def cloud_jar():              # 一罐雲：罐子、天藍色、雲，最後把玻璃的反光淡淡蓋回去
    jar = Image.open(DEMO.format('Jar')).convert('RGBA'); jar = jar.resize((jar.width * 3, jar.height * 3), Image.LANCZOS); w, h = jar.size
    room = Image.new('L', jar.size); ImageDraw.Draw(room).rounded_rectangle([w * .1, h * .40, w * .9, h * .93], w * .16, fill=255)
    sky = Image.new('RGBA', jar.size, (96, 184, 232, 255)); c = trim(flat(DEMO.format('cloud'), ['#FFFFFF', '#D5EDF4']))
    cw = round(w * .8); c = c.resize((cw, round(cw * c.height / c.width)), Image.LANCZOS)
    cl = Image.new('RGBA', jar.size); cl.paste(c, (round(w * .06), round(h * .925) - c.height))   # 雲的左邊原圖是切平的，藏到罐壁外
    clip = lambda im, k: im.putalpha(Image.fromarray((np.asarray(im.getchannel('A')) / 255. * np.asarray(room) * k).round().astype('uint8')))
    clip(sky, .72); clip(cl, 1)
    glass = jar.copy(); clip(glass, .16)
    im = jar
    for layer in (sky, cl, glass): im = Image.alpha_composite(im, layer)
    return im

ITEMS = [
    ('leaf', leaf),
    ('petal', petal),
    ('shell', lambda: flat(DEMO.format('shell'), ['#F48FA8', '#C95F80'])),
    ('ginkgo', ginkgo),
    ('sock', lambda: flat(WIN.format('Dingceng-day-4'), ['#F7D56B', '#FFF9EE'])),
    ('cloud', cloud_jar),
    ('snowball', snowball),
    ('flag', flag),
    ('lantern', lambda: flat(DEMO.format('lantern'), ['#C83A32', '#9B2720', '#4B2D1E', '#E2A83F'])),
    ('star', star),
    ('balloon', lambda: flat(WIN.format('Yundao-day-9'), ['#F28F6B', '#FFF2DF', '#AA754B', '#7B5B45'])),
]

def dump(path, **k): json.dump(dict(k, info=dict(author='xcode', version=1)), open(path, 'w'), indent=2)

os.makedirs(OUT, exist_ok=True); os.makedirs(os.path.dirname(SHEET), exist_ok=True)
dump(OUT + '/Contents.json')
done = []
for key, make in ITEMS:
    name = 'Trip-' + key; d = f'{OUT}/{name}.imageset'; os.makedirs(d, exist_ok=True)
    im = fit(make(), 420 if key == 'balloon' else 240)
    im.save(f'{d}/{name}.png', optimize=True)
    dump(d + '/Contents.json', images=[dict(filename=name + '.png', idiom='universal', scale='2x')])
    done.append(im); print(name, im.size)

# 總覽：左半米色、右半深色，各放一次全部
CW, CH = 260, 270
half = Image.new('RGBA', (CW * 4, CH * 2 + 450))
for i, im in enumerate(done[:-1]):
    r, c = divmod(i, 4)
    half.alpha_composite(im, (c * CW + (CW - im.width) // 2, r * CH + (CH - im.height) // 2)) if r < 2 else \
        half.alpha_composite(im, ((i - 8) * CW + (CW - im.width) // 2, 2 * CH + (450 - im.height) // 2))
half.alpha_composite(done[-1], (2 * CW + (2 * CW - done[-1].width) // 2, 2 * CH + 15))
sheet = Image.new('RGBA', (half.width * 2, half.height), '#f1e8dd')
sheet.paste('#2a2430', (half.width, 0, sheet.width, sheet.height))
for x in (0, half.width): sheet.alpha_composite(half, (x, 0))
sheet.convert('RGB').save(SHEET, optimize=True)
