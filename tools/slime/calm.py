# 身體圖收斂成沉穩色（2026-12-27 畫風 1「同一隻，收斂可愛」）：先把烤在圖裡的腮紅算回去，再降彩、壓暗。
# 讀「重拍的原圖」（鮮豔、含腮紅，備份在 D:/shuji-art-tmp/body-vivid/），輸出 app 的大圖和小工具的小圖。
#
#   python tools/slime/calm.py                       照預設路徑整批重做（app 與小工具的圖都會被蓋掉）
#   python tools/slime/calm.py <原圖資料夾> <輸出資料夾>   只輸出到一個資料夾試看，不動 app
#
# 要改顏色：改 TONE 那張表再跑一次。要改回鮮豔：把 body-vivid 的圖放回去（腮紅也會回來）。
# 原圖一定要是「今天這一拍」：BLUSH_AT 的眼睛位置是這一拍量到的，換了姿勢腮紅會算錯位置。
# 之後重拍請用不畫腮紅的 capture.py，這裡的 unblush 那一步就可以拿掉（把 BLUSH_AT 清空）。
import sys, os, math, io
import numpy as np
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.normpath(os.path.join(HERE, '..', '..'))
SRC = 'D:/shuji-art-tmp/body-vivid'
APP = os.path.join(ROOT, 'Shuji', 'Assets.xcassets')
WIDGET = os.path.join(ROOT, 'ShujiWidget', 'Assets.xcassets')
WIDGET_W = 450
LIMIT_KB = 400

IDS = ['honey', 'mint', 'taro', 'peach', 'xiancao', 'tangyuan', 'diedou', 'qishui', 'buding', 'zhennai']

# ---- 腮紅 ----
# 捏捏史萊姆的 drawBlush：兩眼外下方各一個橢圓漸層，顏色 (255,132,150)，透明度 中心 .72 → 55% 處 .42 → 邊 0。
# 眼睛位置（圖寬高的比例）、身體半徑（圖寬的比例）、眼睛大小是重拍那一格量到的
BLUSH_RGB = np.array([255.0, 132.0, 150.0])
BLUSH_AT = {
    'honey': dict(eyes=[(0.37257, 0.51475), (0.62174, 0.51469)], r=0.46951, eye=1),
    'mint': dict(eyes=[(0.29797, 0.52602), (0.54736, 0.49428)], r=0.44491, eye=0.95),
    'taro': dict(eyes=[(0.33354, 0.52948), (0.57289, 0.51596)], r=0.44678, eye=0.88),
    'peach': dict(eyes=[(0.36711, 0.49879), (0.60403, 0.50627)], r=0.43577, eye=1.1),
    'xiancao': dict(eyes=[(0.40895, 0.49428), (0.65828, 0.48151)], r=0.45639, eye=0.8),
    'tangyuan': dict(eyes=[(0.36058, 0.52880), (0.60302, 0.56378)], r=0.48899, eye=1.15),
    'diedou': dict(eyes=[(0.45334, 0.51485), (0.69391, 0.52905)], r=0.44584, eye=0.9),
    'qishui': dict(eyes=[(0.44357, 0.50191), (0.68623, 0.50343)], r=0.43938, eye=1),
    'buding': dict(eyes=[(0.35914, 0.46197), (0.59591, 0.47881)], r=0.45346, eye=1.1),
    'zhennai': dict(eyes=[(0.33985, 0.52210), (0.59138, 0.52117)], r=0.47905, eye=1),
}
# 大理石身上有細網點，反推完不抹；其他抹掉 8 位元誤差放大出來的雜點
BLUSH_SMOOTH = {'tangyuan': 0}


def blush_alpha(W, H, eyes, R, eye_size):
    """每一點腮紅蓋了多少（0～.72）"""
    (lx, ly), (rx, ry) = (eyes[0][0] * W, eyes[0][1] * H), (eyes[1][0] * W, eyes[1][1] * H)
    ang = math.atan2(ry - ly, rx - lx)
    S = R * eye_size
    yy, xx = np.mgrid[0:H, 0:W].astype(float) + 0.5
    a = np.zeros((H, W))
    for x0, y0, sd in ((lx, ly, -1), (rx, ry, 1)):
        cx = x0 + math.cos(ang) * sd * S * .23
        cy = y0 + math.sin(ang) * sd * S * .23 + S * .11
        t = np.hypot((xx - cx) / (S * .13), (yy - cy) / (S * .08))
        g = np.interp(t, [0, .55, 1.0], [.72, .42, 0])
        a = a + g - a * g
    return a


def unblush(px, spec, smooth):
    """px：RGBA uint8。身體是半透明的，連 alpha 一起反推：蓋之後（預乘）K' = K(1-a) + P·a，alpha' = 1-(1-alpha)(1-a)"""
    H, W = px.shape[:2]
    a = blush_alpha(W, H, spec['eyes'], spec['r'] * W, spec['eye'])
    al = px[..., 3].astype(float) / 255
    pre = px[..., :3].astype(float) * al[..., None]
    al0 = np.clip(1 - (1 - al) / (1 - a), 0, 1)
    pre0 = (pre - BLUSH_RGB * a[..., None]) / (1 - a[..., None])
    rgb = np.clip(np.where(al0[..., None] > .004, pre0 / np.maximum(al0[..., None], .004), 0), 0, 255)
    if smooth:
        from scipy.ndimage import gaussian_filter
        w = np.clip(a / .15, 0, 1)
        for c in range(3):
            rgb[..., c] = rgb[..., c] * (1 - w) + gaussian_filter(rgb[..., c], smooth) * w
        al0 = al0 * (1 - w) + gaussian_filter(al0, smooth) * w
    hit = a > 0
    out = px.copy()
    out[..., :3] = np.where(hit[..., None], rgb.round(), px[..., :3]).astype('uint8')
    out[..., 3] = np.where(hit, (al0 * 255).round(), px[..., 3]).astype('uint8')
    return out


# ---- 降彩 ----
# sat：飽和度乘多少；val：明度乘多少；hue：色相轉幾度；curve：飽和度的次方（<1 會把特別濃的地方多壓一點，砂岩頭上那片深色用）
# keep：亮面留多少（1＝最亮的地方完全不壓暗）。十隻的明暗刻意錯開，轉成灰階也分得出來：
# 大理石最亮 → 砂岩 → 月光石 → 琥珀 → 花崗岩 → 玉 → 紅玉髓 → 紫水晶 → 青金石 → 黑曜石最暗
TONE = {
    'honey':    dict(sat=0.75, val=0.74, hue=-2, curve=1.0, keep=0.7),   # 芥末黃
    'mint':     dict(sat=0.52, val=0.66, hue=-4, curve=1.0, keep=0.7),   # 鼠尾草綠
    'taro':     dict(sat=0.88, val=0.535, hue=0, curve=1.0, keep=0.7),    # 灰紫
    'peach':    dict(sat=1.08, val=0.62, hue=10, curve=1.0, keep=0.7),   # 乾燥玫瑰
    'xiancao':  dict(sat=0.40, val=1.30, hue=6, curve=1.0, keep=0.0),    # 炭灰（比深木亮一階、不偏棕）
    'tangyuan': dict(sat=0.75, val=0.96, hue=0, curve=1.0, keep=0.5),    # 米白
    'diedou':   dict(sat=1.05, val=0.55, hue=0, curve=1.0, keep=0.7),    # 灰藍（示意稿 #5f7096 那一階）
    'qishui':   dict(sat=0.60, val=0.82, hue=0, curve=1.0, keep=0.7),    # 淡灰藍
    'buding':   dict(sat=0.80, val=0.82, hue=-2, curve=0.5, keep=0.7),   # 卡士達＋暗焦糖
    'zhennai':  dict(sat=1.15, val=0.655, hue=-2, curve=1.0, keep=0.7),   # 奶茶棕
}


def rgb_to_hsv(rgb):
    r, g, b = rgb[..., 0], rgb[..., 1], rgb[..., 2]
    mx = rgb.max(-1)
    mn = rgb.min(-1)
    d = mx - mn
    s = np.where(mx > 0, d / np.maximum(mx, 1e-9), 0)
    dd = np.maximum(d, 1e-9)
    h = np.where(mx == r, ((g - b) / dd) % 6, np.where(mx == g, (b - r) / dd + 2, (r - g) / dd + 4))
    h = np.where(d == 0, 0, h) / 6
    return h, s, mx


def hsv_to_rgb(h, s, v):
    i = np.floor(h * 6)
    f = h * 6 - i
    p = v * (1 - s)
    q = v * (1 - f * s)
    t = v * (1 - (1 - f) * s)
    i = i.astype(int) % 6
    r = np.choose(i, [v, q, p, p, t, v])
    g = np.choose(i, [t, v, v, q, p, p])
    b = np.choose(i, [p, p, t, v, v, q])
    return np.stack([r, g, b], -1)


def calm(px, tone):
    """px：RGBA uint8。alpha 不動，只改顏色"""
    rgb = px[..., :3].astype(float) / 255
    body = px[..., 3] > 200
    h, s, v = rgb_to_hsv(rgb)
    # 這一隻的身體色（中位數）當基準
    base = np.median(rgb[body], axis=0)
    _, s0, _ = rgb_to_hsv(base[None, :])
    s0 = float(max(s0[0], 1e-3))
    floor = float(base.min())
    # 亮面：比身體色白多少
    white = np.clip((rgb.min(-1) - floor) / max(1e-3, 1 - floor), 0, 1)
    val = tone['val']
    if val < 1:
        k = val + (1 - val) * tone['keep'] * white
    else:
        k = np.full(v.shape, val)
    s2 = s0 * tone['sat'] * np.power(np.maximum(s, 1e-6) / s0, tone['curve'])
    # 本來就沒顏色的地方（亮面、灰影）不要被次方拉出顏色
    s2 = np.minimum(s2, np.where(tone['curve'] < 1, np.maximum(s, s * tone['sat']), 1))
    out = hsv_to_rgb((h + tone['hue'] / 360.0) % 1, np.clip(s2, 0, 1), np.clip(v * k, 0, 1))
    res = px.copy()
    res[..., :3] = np.clip(out * 255, 0, 255).round().astype('uint8')
    res[res[..., 3] == 0] = 0
    return res


def shrink(px, width):
    """先乘上 alpha 再縮（邊緣不會帶色邊），縮完還原"""
    H, W = px.shape[:2]
    nh = round(H * width / W)
    p = px.astype(float)
    p[..., :3] *= p[..., 3:4] / 255
    q = np.dstack([np.asarray(Image.fromarray(p[..., c].astype('float32'), 'F').resize((width, nh), Image.LANCZOS))
                   for c in range(4)])
    al = np.clip(q[..., 3:4], 0, 255)
    rgb = np.where(al > 1, q[..., :3] * 255 / np.maximum(al, 1), 0)
    out = np.dstack([np.clip(rgb, 0, 255), al]).round().astype('uint8')
    out[out[..., 3] == 0] = 0
    return out


def save(px, path):
    Image.fromarray(px, 'RGBA').save(path, optimize=True)
    return os.path.getsize(path) / 1024


def make(i, src):
    px = np.asarray(Image.open(os.path.join(src, i + '.png')).convert('RGBA'))
    if i in BLUSH_AT:
        px = unblush(px, BLUSH_AT[i], BLUSH_SMOOTH.get(i, 6))
    return calm(px, TONE[i])


def main():
    sys.stdout.reconfigure(encoding='utf-8')
    args = sys.argv[1:]
    src = args[0] if len(args) > 0 else SRC
    preview = args[1] if len(args) > 1 else None
    if preview:
        os.makedirs(preview, exist_ok=True)
    for i in IDS:
        px = make(i, src)
        if preview:
            kb = save(px, os.path.join(preview, i + '.png'))
            print(f'{i:9s} {px.shape[1]}x{px.shape[0]} {kb:.0f}KB')
            continue
        kb = save(px, os.path.join(APP, f'Slime-{i}.imageset', i + '.png'))
        small = shrink(px, WIDGET_W)
        kb2 = save(small, os.path.join(WIDGET, f'Slime-{i}.imageset', i + '.png'))
        flag = '' if kb <= LIMIT_KB else '  ← 超過 %dKB' % LIMIT_KB
        print(f'{i:9s} app {px.shape[1]}x{px.shape[0]} {kb:.0f}KB | 小工具 {small.shape[1]}x{small.shape[0]} {kb2:.0f}KB{flag}')


if __name__ == '__main__':
    main()
