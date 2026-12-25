# 12 件穿戴：Python 拼 SVG，本機 Chrome（playwright）算成透明底 PNG，寫進 app 與小工具的 Assets。
# 用法：python 穿戴.py          不用參數，不連網，不花點數
# 出的東西：
#   Shuji/Assets.xcassets/Outfit/Outfit-<id>.imageset        @2x 480、@3x 720
#   ShujiWidget/Assets.xcassets/Outfit/…                      同一份，小工具編不到 app 的圖
#   這個資料夾的 穿戴-總覽.png（十隻各戴每一件）、穿戴-小圖範圍.txt（換裝頁小格子要裁哪一塊）
#
# 畫布 80×80 個單位（單位＝身體寬的 1/100），原點在正中間。原點對到哪：
#   帽子  → 帽緣中心（跟畢業的草帽同一個位置：頭頂往下 3.6、轉 -4 度）
#   頭上  → 頭頂（SlimeShape.head 往下 1.2）
#   臉上  → 兩眼中點，照兩眼連線轉；圖是照眼距 24.5 畫的，app 照實際眼距縮放
# 擺法要跟 Shuji/Views/SlimeArt.swift 的 SlimeDraw.details() 一樣，改了一邊另一邊要跟著改。
import base64, json, math, os
from PIL import Image
from playwright.sync_api import sync_playwright

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.join(HERE, '..', '..')
APP = os.path.join(ROOT, 'Shuji', 'Assets.xcassets')
WIDGET = os.path.join(ROOT, 'ShujiWidget', 'Assets.xcassets')
BOX = 80          # 畫布幾個單位
GAP = 24.5        # 臉上的圖照這個眼距畫
DARK, LIGHT = '#5A3B2E', '#FFF3E2'
HI = lambda x, y, rx, ry, t, o=.45: f'<ellipse cx="{x}" cy="{y}" rx="{rx}" ry="{ry}" fill="#fff" opacity="{o}" transform="rotate({t} {x} {y})"/>'

def star_path(r, r2, n=5):
    pts = []
    for i in range(n * 2):
        a = -math.pi / 2 + i * math.pi / n; q = r if i % 2 == 0 else r2
        pts.append(f'{q * math.cos(a):.2f} {q * math.sin(a):.2f}')
    return 'M' + 'L'.join(pts) + 'Z'

# ---------- 帽子（原點：帽緣中心，往上是負的。最高不超過 -25.5，SlimeView.headroom 才夠） ----------
KNIT = f'''<path d="M-20 1C-20 -13 -12 -19 0 -19C12 -19 20 -13 20 1Q0 5 -20 1Z" fill="#E8674F"/>
<path d="M-8 -17Q-10.5 -8 -9.5 0M0 -19L0 1M8 -17Q10.5 -8 9.5 0" stroke="#D2543E" stroke-width="1.1" fill="none" stroke-linecap="round"/>
<path d="M-22 -3Q0 3 22 -3L22 3.5Q0 9.5 -22 3.5Z" fill="#FFF3E2"/>
<path d="M-22 1.2Q0 7.2 22 1.2L22 3.5Q0 9.5 -22 3.5Z" fill="#EAD9C2"/>
<circle cx="0" cy="-20.5" r="4.7" fill="#FFF3E2"/><path d="M-3.9 -18.2A4.7 4.7 0 0 0 3.9 -18.2A6 6 0 0 1 -3.9 -18.2Z" fill="#EAD9C2"/>
{HI(-10, -12.5, 3.2, 1.3, -32)}'''
BERET = f'''<path d="M3 -17.5L5.2 -22" stroke="#2F5360" stroke-width="2.4" stroke-linecap="round"/>
<ellipse cx="1.5" cy="-8" rx="23.5" ry="10.2" fill="#3F6C7A" transform="rotate(-9 1.5 -8)"/>
<ellipse cx="-2" cy="-11.4" rx="15" ry="4.6" fill="#5A8FA3" opacity=".75" transform="rotate(-11 -2 -11.4)"/>
<path d="M-17 -1.4Q0 4 17 -1.4L17 2Q0 7.4 -17 2Z" fill="#2F5360"/>
{HI(-10, -13.4, 3.4, 1.3, -24, .4)}'''
PARTY = f'''<clipPath id="cone"><path d="M-11 0Q0 4 11 0L1.6 -21Q0 -23.4 -1.6 -21Z"/></clipPath>
<path d="M-11 0Q0 4 11 0L1.6 -21Q0 -23.4 -1.6 -21Z" fill="#FFD35C"/>
<g clip-path="url(#cone)"><path d="M-14 -3.6L14 -11L14 -15L-14 -7.6Z" fill="#F28CA8"/><path d="M-14 -12.4L14 -18L14 -21L-14 -15.4Z" fill="#7CC5E8"/>
<path d="M-12 -1Q0 3.4 12 -1L12 4L-12 4Z" fill="#F2A93B"/></g>
<circle cx="0" cy="-21.8" r="3.5" fill="#FFF3E2"/>{HI(-3.6, -8.6, 1.1, 2.6, 24, .4)}'''
CHEF = f'''<g fill="#DCCBB4"><circle cx="-9" cy="-12.2" r="8"/><circle cx="0" cy="-15.2" r="9"/><circle cx="9" cy="-12.2" r="8"/><path d="M-12.6 -9L12.6 -9L13.1 1.8Q0 5.8 -13.1 1.8Z"/></g>
<g fill="#FFFBF2"><circle cx="-9" cy="-13" r="7.6"/><circle cx="0" cy="-16" r="8.6"/><circle cx="9" cy="-13" r="7.6"/><path d="M-12 -9.6L12 -9.6L12.5 1Q0 5 -12.5 1Z"/></g>
<path d="M-12.2 -4Q0 0 12.2 -4" stroke="#DCCBB4" stroke-width="1.2" fill="none"/>
<path d="M-4.2 -9.4Q-5.4 -13.6 -3.6 -17M4.2 -9.4Q5.4 -13.6 3.6 -17" stroke="#E6D8C4" stroke-width="1.1" fill="none" stroke-linecap="round"/>'''

# ---------- 頭上的小東西（原點：頭頂） ----------
BOW = f'''<g transform="translate(0 2) rotate(-8) scale(.8)"><path d="M0 -4C-6 -12 -16 -13 -17 -5C-18 3 -8 3 0 -3Z" fill="#F28CA8"/>
<path d="M0 -4C6 -12 16 -13 17 -5C18 3 8 3 0 -3Z" fill="#E8749A"/><ellipse cx="0" cy="-4" rx="3.6" ry="4.2" fill="#D95C86"/>{HI(-10, -8, 2.6, 1.1, -25, .5)}</g>'''
CROWN = f'''<g transform="translate(0 2.6) rotate(-6)"><path d="M-9 0L-10.6 -9L-5 -5.2L0 -12L5 -5.2L10.6 -9L9 0Q0 2.6 -9 0Z" fill="#F7C948"/>
<path d="M-9 0Q0 2.6 9 0L8.5 -2.8Q0 -.2 -8.5 -2.8Z" fill="#E2A52E"/>
<circle cx="-10.6" cy="-9.6" r="1.7" fill="#FFE38A"/><circle cx="0" cy="-12.7" r="1.9" fill="#FFE38A"/><circle cx="10.6" cy="-9.6" r="1.7" fill="#FFE38A"/>
<circle cx="0" cy="-5" r="1.8" fill="#E8674F"/>{HI(-5.6, -3.4, 1.6, .7, -20, .5)}</g>'''
CHERRY = f'''<g transform="translate(0 1.4)"><path d="M-5.2 -5Q-3.4 -13 2 -17M5.6 -4.4Q5.2 -12 2 -17" stroke="#5E9A3C" stroke-width="1.5" fill="none" stroke-linecap="round"/>
<path d="M2 -17C5.4 -21.4 10.6 -20.8 13 -17.4C9.4 -14 5 -14.2 2 -17Z" fill="#7CC25A"/>
<circle cx="-5.6" cy="-3.6" r="5.1" fill="#E0483E"/><circle cx="5.9" cy="-2.7" r="5.1" fill="#C93A36"/>
{HI(-7.4, -5.6, 1.5, .8, -30, .6)}{HI(4.1, -4.7, 1.5, .8, -30, .5)}</g>'''
STAR = f'''<g transform="translate(0 -5.6) rotate(-12)"><path d="{star_path(8.6, 4.3)}" fill="#F2B63C" stroke="#F2B63C" stroke-width="3" stroke-linejoin="round" transform="translate(0 .9)"/>
<path d="{star_path(8.6, 4.3)}" fill="#FFD35C" stroke="#FFD35C" stroke-width="3" stroke-linejoin="round"/>{HI(-2.6, -2.8, 1.9, .9, -30, .6)}</g>'''

# ---------- 臉上的小東西（原點：兩眼中點；ink 是鏡框、鬍子的顏色，深色身體換淺的） ----------
def glasses(ink):
    h = GAP / 2; r = 8
    return f'''<g fill="#fff" fill-opacity=".22" stroke="{ink}" stroke-width="1.7"><circle cx="{-h}" cy="0" r="{r}"/><circle cx="{h}" cy="0" r="{r}"/>
<path d="M{-h + r} -1Q0 -4.4 {h - r} -1" fill="none" stroke-linecap="round"/></g>'''
def shades(ink):
    h = GAP / 2
    lens = lambda x: f'<path d="M{x - 8.6} -4.6Q{x} -7 {x + 8.6} -4.6Q{x + 9.2} 6.4 {x} 7Q{x - 9.2} 6.4 {x - 8.6} -4.6Z"/>'
    rim = f'stroke="{LIGHT}" stroke-width="1.3" stroke-linejoin="round"' if ink == LIGHT else ''
    return f'''<path d="M{-h + 8} -3.4Q0 -5.6 {h - 8} -3.4" stroke="{'#FFF3E2' if ink == LIGHT else '#2A211C'}" stroke-width="2.2" fill="none"/>
<g fill="#2A211C" {rim}>{lens(-h)}{lens(h)}</g>
<path d="M{-h - 5} -1.6L{-h - 1.4} -3.6M{h - 5} -1.6L{h - 1.4} -3.6" stroke="#fff" stroke-width="1.3" stroke-linecap="round" opacity=".42"/>'''
def bandage(_):
    return '''<g transform="translate(11.5 -17.5) rotate(-22)"><rect x="-7.4" y="-3" width="14.8" height="6" rx="3" fill="#F3C9A0"/>
<rect x="-2.6" y="-3" width="5.2" height="6" fill="#E3AD80"/><g fill="#D99C6E"><circle cx="-5" cy="-1" r=".55"/><circle cx="-5" cy="1" r=".55"/><circle cx="5" cy="-1" r=".55"/><circle cx="5" cy="1" r=".55"/></g></g>'''
def mustache(ink):
    return f'''<path d="M0 8.2C-3 6.4 -7 6.8 -9.6 9.4C-11 10.9 -13 10.8 -14.2 9.2C-13.4 13.4 -9.2 14.6 -6 13.2C-3.6 12.2 -1.6 10.8 0 10.8C1.6 10.8 3.6 12.2 6 13.2C9.2 14.6 13.4 13.4 14.2 9.2C13 10.8 11 10.9 9.6 9.4C7 6.8 3 6.4 0 8.2Z" fill="{ink}"/>'''

# id、名字、哪一格、SVG。臉上有淺色版的多一張 Outfit-<id>-light
ITEMS = [
    ('hat-knit', '毛線帽', 'hat', KNIT), ('hat-beret', '貝雷帽', 'hat', BERET), ('hat-party', '派對帽', 'hat', PARTY), ('hat-chef', '廚師帽', 'hat', CHEF),
    ('head-bow', '蝴蝶結', 'head', BOW), ('head-crown', '小皇冠', 'head', CROWN), ('head-cherry', '櫻桃', 'head', CHERRY), ('head-star', '星星髮夾', 'head', STAR),
    ('face-glasses', '圓眼鏡', 'face', glasses), ('face-shades', '墨鏡', 'face', shades), ('face-bandage', 'OK 繃', 'face', bandage), ('face-mustache', '小鬍子', 'face', mustache),
]
LIGHT_ONES = ('face-glasses', 'face-shades', 'face-mustache')

def art(item, light=False):
    body = item[3]
    return body(LIGHT if light else DARK) if callable(body) else body

def pictures():
    """每一張圖：名字 → SVG 內容（原點在 0,0）"""
    out = {}
    for it in ITEMS:
        out['Outfit-' + it[0]] = art(it)
        if it[0] in LIGHT_ONES: out['Outfit-' + it[0] + '-light'] = art(it, True)
    return out

# ---------- 十隻的表（照抄 SlimeArt.swift 的 SlimeShape） ----------
S = {'honey': (402/452, [(.373, .515), (.622, .515)], 1, .470, .971, (.60, .035), 0, '#3A2614'), 'mint': (386/476, [(.297, .529), (.546, .491)], .95, .446, .970, (.44, .035), 0, '#173F33'),
     'taro': (385/473, [(.335, .528), (.573, .516)], .88, .449, .970, (.40, .035), 0, '#2E2350'), 'peach': (394/488, [(.365, .503), (.601, .504)], 1.1, .435, .971, (.41, .04), 0, '#4A1C28'),
     'xiancao': (420/456, [(.407, .495), (.660, .482)], .8, .465, .973, (.46, .135), -3, '#F6EBD8'), 'tangyuan': (458/432, [(.359, .531), (.602, .563)], 1.15, .491, .975, (.33, .04), 4, '#2A2422'),
     'diedou': (402/470, [(.449, .510), (.694, .527)], .9, .452, .971, (.60, .035), 0, '#1A2456'), 'qishui': (380/484, [(.443, .503), (.688, .505)], 1, .438, .970, (.42, .035), 0, '#123E57'),
     'buding': (395/468, [(.359, .464), (.594, .478)], 1.1, .453, .971, (.50, .035), 0, '#4A2E12'), 'zhennai': (415/441, [(.338, .514), (.590, .519)], 1, .481, .972, (.36, .04), 4, '#3A2412')}
NAMES = dict(honey='蜜蜜', mint='薄荷', taro='芋圓', peach='桃桃', xiancao='仙草', tangyuan='湯圓', diedou='蝶豆', qishui='汽水', buding='布丁', zhennai='珍奶')
STRAW = '''<ellipse cx="0" cy="4.2" rx="27" ry="5" fill="#46281C" opacity=".16"/><ellipse cx="0" cy="1.5" rx="33" ry="7.6" fill="#C9903F"/><ellipse cx="0" cy="0" rx="33" ry="7.2" fill="#EBC073"/>
<path d="M-19 -1.6C-18.6 -12 -14 -19.6 -2 -19.8C12 -20 18.4 -12.6 19 -1.6Q0 4.6 -19 -1.6Z" fill="#F3CF85"/><path d="M-18.6 -5.4Q0 0.8 18.6 -5.4" fill="none" stroke="#8B5A71" stroke-width="5"/>'''
SPROUT = '''<path d="M0 1Q-.6 -5 .4 -9" stroke="#5E9A3C" stroke-width="2.2" fill="none" stroke-linecap="round"/>
<path d="M.3 -8.6C-1.2 -15.6 -7.7 -18.6 -12.7 -16C-12.7 -10.1 -5.7 -6.2 .3 -8.6Z" fill="#7CC25A"/><path d="M.3 -8.6C1.8 -15.6 8.3 -18.6 13.3 -16C13.3 -10.1 6.3 -6.2 .3 -8.6Z" fill="#5FAE45"/>'''
FLAG = '''<path d="M0 1L0 -20" stroke="#B58456" stroke-width="2.2" stroke-linecap="round"/><path d="M1 -19.6C5 -21.6 8 -17.6 14.4 -18.4Q16 -18.2 15 -16.8C13 -14.6 13.4 -13 14.6 -10.8Q15 -9.4 13.4 -9.6C8.6 -9.6 5.4 -12.4 1 -10.4Z" fill="#F2805F"/><circle cx="0" cy="-21" r="2" fill="#FFD36A"/>'''
BODY = os.path.join(APP, 'Slime-%s.imageset', '%s.png')
ART = {it[0]: it for it in ITEMS}

def slime(kind, hat=None, head=None, face=None, place=None, graduate=False):
    """一隻照 SlimeDraw.details() 的順序疊：眼睛 → 臉上 → 地點配件 → 頭上與帽子。回 SVG（原點在身體圖左上角，寬 100）"""
    ratio, eyes, es, rad, _, (hx, hy), turn, ink = S[kind]; h = ratio * 100
    b64 = base64.b64encode(open(BODY % (kind, kind), 'rb').read()).decode()
    s = rad * 100 * es * 1.35 * 1.14; hw = s * .056; hh = s * .08
    o = f'<image href="data:image/png;base64,{b64}" width="100" height="{h:.2f}" preserveAspectRatio="none"/>'
    for ex, ey in eyes:
        o += f'<ellipse cx="{ex * 100:.2f}" cy="{ey * h:.2f}" rx="{hw:.2f}" ry="{hh:.2f}" fill="{ink}"/><circle cx="{ex * 100 - hw * .32:.2f}" cy="{ey * h - hh * .4:.2f}" r="{hw * .34:.2f}" fill="#fff"/>'
    if face:
        (ax, ay), (bx, by) = [(e[0] * 100, e[1] * h) for e in eyes]
        ang = math.degrees(math.atan2(by - ay, bx - ax)); gap = math.hypot(bx - ax, by - ay)
        light = kind == 'xiancao'
        o += f'<g transform="translate({(ax + bx) / 2:.2f} {(ay + by) / 2:.2f}) rotate({ang:.2f}) scale({gap / GAP:.4f})">{art(ART[face], light)}</g>'
    top = f'translate({hx * 100:.2f} {hy * h + 1.2:.2f}) rotate({turn})'
    hatted = hat is not None or graduate
    brim = f'{top} translate(0 2.4) rotate(-4.01)'
    if not hatted:
        if place: o += f'<g transform="{top}">{place}</g>'
        if head:
            # 頭上已經有小芽、小旗、鉛筆：往右讓 12、縮一點
            side = ' translate(12 2.2) rotate(14) scale(.85)' if place else ''
            o += f'<g transform="{top}{side}">{art(ART[head])}</g>'
        return o
    if place: o += f'<g transform="{brim} translate(15 -5) rotate(24.06) scale(.86)">{place}</g>'
    o += f'<g transform="{brim}">{art(ART[hat]) if hat else STRAW}</g>'
    # 戴著帽子：頭上的小東西別在帽子左邊
    if head: o += f'<g transform="{brim} translate(-12.5 -8) rotate(-18) scale(.72)">{art(ART[head])}</g>'
    return o

def render(page, svg_inner, w_units, h_units, px_per_unit, path, bg=None):
    W = round(w_units * px_per_unit); H = round(h_units * px_per_unit)
    rect = f'<rect width="{w_units}" height="{h_units}" fill="{bg}"/>' if bg else ''
    svg = f'<svg xmlns="http://www.w3.org/2000/svg" width="{W}" height="{H}" viewBox="0 0 {w_units} {h_units}">{rect}{svg_inner}</svg>'
    page.set_viewport_size({'width': W, 'height': H})
    page.set_content(f'<body style="margin:0;background:transparent">{svg}</body>'); page.wait_for_timeout(120)
    page.screenshot(path=path, omit_background=bg is None)

def imageset(folder, name, files):
    d = os.path.join(folder, 'Outfit', name + '.imageset'); os.makedirs(d, exist_ok=True)
    images = []
    for scale, src in files:
        f = f'{name}@{scale}.png'; Image.open(src).save(os.path.join(d, f), optimize=True)
        images.append(dict(filename=f, idiom='universal', scale=scale))
    json.dump(dict(images=images, info=dict(author='xcode', version=1)), open(os.path.join(d, 'Contents.json'), 'w'), indent=2)

def main():
    tmp = os.path.join(HERE, '_tmp'); os.makedirs(tmp, exist_ok=True)
    for folder in (APP, WIDGET):
        os.makedirs(os.path.join(folder, 'Outfit'), exist_ok=True)
        json.dump(dict(info=dict(author='xcode', version=1)), open(os.path.join(folder, 'Outfit', 'Contents.json'), 'w'), indent=2)
    boxes = []
    with sync_playwright() as p:
        b = p.chromium.launch(channel='chrome', headless=True); page = b.new_page()
        for name, inner in pictures().items():
            centered = f'<g transform="translate({BOX / 2} {BOX / 2})">{inner}</g>'
            files = []
            for scale, k in (('2x', 6), ('3x', 9)):
                f = os.path.join(tmp, f'{name}@{scale}.png'); render(page, centered, BOX, BOX, k, f); files.append((scale, f))
            for folder in (APP, WIDGET): imageset(folder, name, files)
            # 這一件實際畫在哪（單位，原點在正中間），換裝頁的小格子照這個裁
            x0, y0, x1, y1 = Image.open(files[1][1]).getchannel('A').getbbox()
            boxes.append((name, x0 / 9 - 40, y0 / 9 - 40, x1 / 9 - 40, y1 / 9 - 40))

        # 總覽：十隻 × （12 件各一格 ＋ 四種搭配）
        combos = [dict(hat='hat-knit', head='head-bow', face='face-glasses'), dict(hat='hat-chef', head='head-star', face='face-mustache', place=SPROUT),
                  dict(head='head-crown', face='face-shades', graduate=True, place=FLAG), dict(head='head-cherry', face='face-bandage', place=FLAG)]
        cols = [({it[2]: it[0]}, it[1]) for it in ITEMS] + list(zip(combos, ('帽＋結＋眼鏡', '廚師＋星＋鬍＋芽', '畢業草帽＋冠＋墨鏡', '旗＋櫻桃＋OK繃')))
        CW, CH, TOP, LEFT = 118, 146, 22, 30
        inner = ''
        for ci, (_, label) in enumerate(cols):
            inner += f'<text x="{LEFT + ci * CW + 59}" y="13" font-size="7" text-anchor="middle" fill="#6A5A4E" font-family="Microsoft JhengHei, Arial">{label}</text>'
        for ri, kind in enumerate(S):
            y = TOP + ri * CH
            inner += f'<text x="4" y="{y + 80}" font-size="7" fill="#6A5A4E" font-family="Microsoft JhengHei, Arial">{NAMES[kind]}</text>'
            for ci, (wear, _) in enumerate(cols):
                x = LEFT + ci * CW + 9
                # 位子上緣往上 24 是 headroom 的線，超過就會撞到上一層
                inner += f'<g transform="translate({x} {y + 40})"><path d="M0 -24L100 -24" stroke="#D9C7B0" stroke-width=".5" stroke-dasharray="2 2"/>{slime(kind, **wear)}</g>'
        W = LEFT + len(cols) * CW; H = TOP + len(S) * CH
        render(page, inner, W, H, 2, os.path.join(HERE, '穿戴-總覽.png'), bg='#F2E7DC')
        b.close()
    with open(os.path.join(HERE, '穿戴-小圖範圍.txt'), 'w', encoding='utf-8') as f:
        for name, x0, y0, x1, y1 in boxes: f.write(f'{name}\t{x0:.1f}\t{y0:.1f}\t{x1:.1f}\t{y1:.1f}\n')
    for n in os.listdir(tmp): os.remove(os.path.join(tmp, n))
    os.rmdir(tmp)
    print('好了', len(boxes), '張')

if __name__ == '__main__':
    main()
