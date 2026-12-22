# 農場頁的插畫：天空遠山（Farm-Sky）和五種地（Plot-*），畫風照捏捏史萊姆的「稻田」窗景。向量寫在這裡，用 Chrome 算成圖。
# 用法：python tools/slime/farm_assets.py <chrome.exe> [輸出資料夾，預設 Shuji/Assets.xcassets/Farm]
# 每張白天、夜晚各一版，系統切深色就換，程式不用判斷。圖一律 3x。
import sys, os, json, subprocess, tempfile
import numpy as np
from PIL import Image
CHROME = sys.argv[1]
HERE = os.path.dirname(os.path.abspath(__file__))
OUT = sys.argv[2] if len(sys.argv) > 2 else os.path.join(HERE, '..', '..', 'Shuji', 'Assets.xcassets', 'Farm')
NIGHT = np.array([0x58, 0x64, 0xB4]) / 255     # 跟窗景的夜晚一樣，用乘的

def render(inner, w, h, defs=''):
    svg = f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {w} {h}" width="{w}" height="{h}" style="display:block"><defs>{defs}</defs>{inner}</svg>'
    with tempfile.TemporaryDirectory() as d:
        p, o = os.path.join(d, 'a.html'), os.path.join(d, 'a.png')
        open(p, 'w', encoding='utf8').write(f'<body style="margin:0;background:transparent">{svg}</body>')
        # 視窗開大一點再切，Chrome 視窗太小會自己撐寬
        subprocess.run([CHROME, '--headless=new', '--disable-gpu', '--hide-scrollbars', '--force-device-scale-factor=3',
                        '--default-background-color=00000000', f'--user-data-dir={d}/u', f'--window-size={max(w, 600)},{max(h, 500)}',
                        f'--screenshot={o}', 'file:///' + p.replace('\\', '/')], check=True, capture_output=True, timeout=60)
        return Image.open(o).convert('RGBA').crop((0, 0, w * 3, h * 3))

def night(im, k=1.0):
    a = np.asarray(im).astype(float); a[..., :3] *= 1 - k + k * NIGHT
    return Image.fromarray(a.round().astype('uint8'), 'RGBA')

def put(name, day, dark, jpg=False):
    d = os.path.join(OUT, name + '.imageset'); os.makedirs(d, exist_ok=True); images = []; ext = 'jpg' if jpg else 'png'
    for im, key in ((day, 'day'), (dark, 'night')):
        f = f'{name}-{key}.{ext}'
        im.convert('RGB').save(os.path.join(d, f), quality=88) if jpg else im.save(os.path.join(d, f), optimize=True)
        one = dict(filename=f, idiom='universal', scale='3x')
        if key == 'night': one['appearances'] = [dict(appearance='luminosity', value='dark')]
        images.append(one)
    json.dump(dict(images=images, info=dict(author='xcode', version=1)), open(os.path.join(d, 'Contents.json'), 'w'), indent=2)

os.makedirs(OUT, exist_ok=True)
json.dump(dict(info=dict(author='xcode', version=1)), open(os.path.join(OUT, 'Contents.json'), 'w'), indent=2)

# ---- 天空、遠山、小屋。440 寬，底邊接第一階田
W, H = 440, 250
grad = lambda i, a, b: f'<linearGradient id="{i}" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="{a}"/><stop offset="1" stop-color="{b}"/></linearGradient>'
defs = grad('s', '#8FCDEA', '#DDF1F2') + grad('m1', '#86B4C6', '#B9D7D6') + grad('m2', '#5E97A0', '#9CC6BA') + \
    '<radialGradient id="g"><stop offset="0" stop-color="#FFE9A8" stop-opacity=".8"/><stop offset="1" stop-color="#FFE9A8" stop-opacity="0"/></radialGradient>'
def cloud(x, y, k, o): return f'<path transform="translate({x} {y}) scale({k})" d="M0 30c0-14 16-21 28-14 5-20 37-22 45-3 13-8 32 0 30 17Z" fill="#fff" opacity="{o}"/>'
def tree(x, y, k, c='#4F8A5C'): return f'<g transform="translate({x} {y}) scale({k})"><path d="M-2 0v-12h4V0Z" fill="#8A6E50"/><circle cx="0" cy="-19" r="11" fill="{c}"/><circle cx="-8" cy="-13" r="7" fill="{c}"/><circle cx="8" cy="-13" r="7" fill="{c}"/></g>'
sky = f'<rect width="{W}" height="{H}" fill="url(#s)"/>'
clouds = cloud(196, 62, .62, .95) + cloud(318, 104, .5, .85) + cloud(28, 116, .5, .8)
land = '''<path d="M0 178C32 150 62 134 92 142 124 150 140 118 172 108 204 98 226 128 252 138 280 148 304 112 338 110 370 108 388 142 412 142 424 142 432 136 440 132V250H0Z" fill="url(#m1)"/>
<path d="M0 208C44 180 78 178 112 188 146 198 170 164 212 160 254 158 276 186 312 188 350 188 376 166 408 166 422 166 432 172 440 178V250H0Z" fill="url(#m2)"/>
<path d="M0 226C56 210 110 214 164 220 228 226 290 212 350 214 392 216 420 222 440 220V250H0Z" fill="#6FA672"/>
<path d="M150 224c3-9 11-10 15-4 3-10 17-12 21-1 8-5 17 0 17 7ZM20 226c3-9 11-10 15-4 3-10 17-12 21-1 8-5 17 0 17 7Z" fill="#4F8A5C"/>
<g><path d="M330 210h50v24h-50z" fill="#F3E9D6"/><path d="M322 212 334 192H378L390 212Z" fill="#B5544A"/><path d="M340 218h10v16h-10z" fill="#8C6A55"/><path d="M360 218h12v9h-12z" fill="WIN"/><path d="M380 216h18v18h-18z" fill="#E2D3BA"/><path d="M377 217 383 205H398L403 217Z" fill="#9C463E"/></g>
''' + tree(306, 236, 1) + tree(418, 236, .85, '#5C9A62')
fence = '<path d="M0 240H440" stroke="#C9A878" stroke-width="3"/>' + ''.join(f'<path d="M{x} 232v18" stroke="#B8935F" stroke-width="4" stroke-linecap="round"/>' for x in range(10, 440, 30))
day = render(sky + clouds + land.replace('WIN', '#8C6A55') + fence, W, H, defs)
back = night(render(sky + clouds + land.replace('WIN', '#8C6A55') + fence, W, H, defs))
import random; random.seed(7)
stars = ''.join(f'<circle cx="{random.randint(6, W - 6)}" cy="{random.randint(4, 120)}" r="{random.choice([.8, 1, 1.4])}" fill="#fff" opacity=".9"/>' for _ in range(26))
glow = stars + '<circle cx="292" cy="58" r="42" fill="url(#g)" opacity=".5"/><circle cx="292" cy="58" r="15" fill="#FBF3D0"/><path d="M360 218h12v9h-12z" fill="#FFE08A"/><circle cx="366" cy="222" r="22" fill="url(#g)" opacity=".55"/>'
back.alpha_composite(render(glow, W, H, defs))
put('Farm-Sky', day, back, jpg=True)

# ---- 五種地。156×96，牠的腳在 y=76；中間 96 寬會被牠擋住，東西放兩邊
PW, PH = 156, 96
def mound(top, side, line): return f'<ellipse cx="78" cy="79" rx="74" ry="16.5" fill="{side}"/><ellipse cx="78" cy="75" rx="74" ry="16.5" fill="{top}"/><path d="M14 73C34 62 60 60 78 60" stroke="{line}" stroke-width="2.4" stroke-linecap="round" fill="none" opacity=".7"/>'
SH = '<ellipse cx="78" cy="77" rx="43" ry="8" fill="#1E2A2A" opacity=".2"/>'
def tuft(x, y, c, k=1): return f'<path transform="translate({x} {y}) scale({k})" d="M-5 0C-6-6-8-9-11-11M0 0C0-8 0-12 1-16M5 0C6-6 8-9 11-11" stroke="{c}" stroke-width="2.6" stroke-linecap="round" fill="none"/>'
def flower(x, y, c, k=1, stem=12): return f'<g transform="translate({x} {y}) scale({k})"><path d="M0 0V-{stem}" stroke="#5F9A3F" stroke-width="2"/><g transform="translate(0 -{stem})" fill="{c}">' + ''.join(f'<ellipse cx="0" cy="-3.6" rx="2.6" ry="3.6" transform="rotate({a})"/>' for a in range(0, 360, 72)) + '<circle r="2.2" fill="#F6CE5A"/></g></g>'
def pine(x, y, k, c): return f'<g transform="translate({x} {y}) scale({k})"><path d="M-3 0v-8h6v8Z" fill="#7A5B40"/><path d="M-15-6 0-28 15-6ZM-12-20 0-40 12-20ZM-8-33 0-50 8-33Z" fill="{c}"/><path d="M0-50 8-33H4L12-20H7L15-6H0Z" fill="#1F4A3C" opacity=".22"/></g>'
def moonlamp(x, y): return f'<g transform="translate({x} {y})"><path d="M0 0V-30" stroke="#8A7458" stroke-width="3" stroke-linecap="round"/><path d="M5-51A11 11 0 1 0 9-34 9 9 0 0 1 5-51Z" fill="#FFE08A"/></g>'
def star(x, y, k): return f'<path transform="translate({x} {y}) scale({k})" d="M0-6 1.8-1.8 6 0 1.8 1.8 0 6-1.8 1.8-6 0-1.8-1.8Z" fill="#FFF1B8"/>'
def reed(x, y, k=1): return f'<g transform="translate({x} {y}) scale({k})"><path d="M0 0C0-14 1-24 3-34M5 0C6-10 9-18 13-24M-4 0C-5-8-8-14-12-18" stroke="#5F9A3F" stroke-width="2.6" stroke-linecap="round" fill="none"/><path d="M3-33 4-43M13-23 15-32" stroke="#8C5E3C" stroke-width="5" stroke-linecap="round"/></g>'
def stone(x, y, r): return f'<ellipse cx="{x}" cy="{y}" rx="{r}" ry="{r*.62}" fill="#B9B6A8"/><ellipse cx="{x-r*.2}" cy="{y-r*.2}" rx="{r*.55}" ry="{r*.25}" fill="#D9D6C9"/>'
def picket(x): return f'<path d="M{x} 70V46l4-5 4 5v24Z" fill="#FBF6EA"/><path d="M{x+5} 70V42.5L{x+8} 46v24Z" fill="#E3D8C2"/>'
plots = dict(
    Meadow=mound('#7FBF5A', '#5C9A45', '#A9DA78') + SH + tuft(16, 72, '#4C8A3A') + tuft(140, 76, '#4C8A3A', .9) + tuft(126, 66, '#5F9F45', .8) + flower(28, 80, '#FFFFFF', 1, 10) + flower(132, 86, '#FFFFFF', .9, 9) + flower(8, 78, '#F6E27A', .8, 9),
    Forest=pine(20, 72, .95, '#3F7D5E') + pine(138, 72, 1.05, '#3A7257') + mound('#5E9A62', '#447A4E', '#86BC7E') + SH + pine(12, 83, .6, '#4C8F69')
        + '<g transform="translate(130 86)"><path d="M-3 0v-7h6v7Z" fill="#F6EBD8"/><path d="M-9-6C-9-15 9-15 9-6Z" fill="#D8574A"/><circle cx="-3" cy="-9" r="1.6" fill="#fff"/><circle cx="4" cy="-8.5" r="1.3" fill="#fff"/></g>' + tuft(28, 84, '#3F7D4A', .8),
    MoonHill=moonlamp(26, 74) + mound('#8E95CF', '#6A70AE', '#B9BEEA') + SH + flower(138, 78, '#D9CBF7', 1, 14) + flower(144, 85, '#F3EDFF', .85, 10) + flower(128, 86, '#C8B4F0', .8, 9) + star(136, 40, .9) + star(124, 28, .6) + star(38, 86, .6),
    Pond='<ellipse cx="78" cy="77" rx="75" ry="18" fill="#C9B98C"/><ellipse cx="78" cy="75" rx="70" ry="15.5" fill="#5FB3CB"/><ellipse cx="78" cy="72" rx="62" ry="11" fill="#8AD0DE"/><path d="M22 78h18M112 82h20M30 84h10" stroke="#D8F2F4" stroke-width="2.2" stroke-linecap="round"/>'
        + '<ellipse cx="78" cy="80" rx="47" ry="8.5" fill="#4E9A5C"/><ellipse cx="78" cy="78" rx="47" ry="8.5" fill="#79BE6E"/>' + SH
        + reed(138, 70) + reed(14, 74, .8) + stone(10, 84, 7) + stone(144, 85, 8) + stone(130, 90, 5) + '<g transform="translate(28 74)"><ellipse rx="8" ry="3" fill="#5FA862"/><path d="M0-1C-6-3-6-8-4-9-2-8-1-6 0-10 1-6 2-8 4-9 6-8 6-3 0-1Z" fill="#F7B6C8"/></g>',
    Garden=''.join(picket(x) for x in (4, 16, 28, 120, 132, 144)) + '<path d="M2 52H38M118 52H154M2 63H38M118 63H154" stroke="#EFE5D0" stroke-width="3.4"/>' + mound('#86BE5F', '#8A6A48', '#B0DB82') + SH + flower(14, 82, '#F08BA4', 1.05, 12) + flower(26, 87, '#F6B94E', .95, 9) + flower(8, 78, '#FFFFFF', .8, 9) + flower(142, 82, '#F08BA4', 1.05, 12) + flower(130, 88, '#B58AE0', .95, 9) + flower(149, 78, '#F6B94E', .8, 9),
)
for name, s in plots.items():
    im = render(s, PW, PH)
    dark = night(im, .72)       # 地不要壓到跟田一樣黑
    if name == 'MoonHill':      # 晚上燈和星星是亮的
        dark.alpha_composite(render('<circle cx="25" cy="31" r="24" fill="url(#g)" opacity=".6"/><g transform="translate(26 74)"><path d="M5-51A11 11 0 1 0 9-34 9 9 0 0 1 5-51Z" fill="#FFE08A"/></g>' + star(136, 40, .9) + star(124, 28, .6), PW, PH, defs))
    put('Plot-' + name, im, dark)
