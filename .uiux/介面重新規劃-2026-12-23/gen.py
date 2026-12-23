# -*- coding: utf-8 -*-
# 介面重新規劃 2026-12-23：一個世界（牠的家），牆、木頭、紙三種材質。
# 用法：python gen.py   → 畫板輸出到 canvas/project/，本機預覽輸出到 preview/index.html
import json, os, shutil

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.join(HERE, "canvas", "project")
PREV = os.path.join(HERE, "preview")
ASSETS = "E:/習慣地瓜/shuji/Shuji/Assets.xcassets/"
os.makedirs(ROOT, exist_ok=True)
os.makedirs(os.path.join(PREV, "img"), exist_ok=True)

FONT = "-apple-system, 'PingFang TC', 'Noto Sans TC', 'Microsoft JhengHei', sans-serif"
WALL, PAPER, LINE, SUNK = "#F2E7DC", "#FFFAF3", "#E6D8C6", "#EFE3D3"
INK, SUB, FAINT = "#2A211C", "#6A5A4E", "#7D6E61"
PLUM, PLUMD, SOFT = "#8B5A71", "#74485D", "#F3E6EB"
CREAM = "#FFF3E2"
JELLY = "#DCCFF8"

IMG = {
    "frame": ("/_blob/2538e892d0fd23c6ff6ba2bd47661760", "Home/Home-Frame.imageset/Home-Frame-day.png"),
    "front": ("/_blob/00c20f7731b2cf1c8be41cb749ba2e7b", "Home/Home-Front.imageset/Home-Front-day.jpg"),
    "sill": ("/_blob/982d5107ed2fe3ebc75e0a82b5bf8eee", "Home/Home-Sill.imageset/Home-Sill-day.png"),
    "cloth": ("/_blob/941599f0a67d56de78c63c94f9b8d03a", "Home/Home-Cloth.imageset/Home-Cloth-day.png"),
    "candle": ("/_blob/99b8d61afa88bbcebfe42c8483c6c69e", "Home/Home-Candle.imageset/Home-Candle-day.png"),
    "jar": ("/_blob/49c365fef153ba4a304c1784f1b03abf", "Home/Home-Jar.imageset/Home-Jar-day.png"),
    "bell": ("/_blob/d4fd1e8baee9db3056b99fe330e75fb1", "Home/Home-Bell.imageset/Home-Bell-day.png"),
    "view1": ("/_blob/b21a1d390933af121e669a6969ae0796", "Home/View-Baobing.imageset/View-Baobing-day.jpg"),
    "view2": ("/_blob/489778d56f6b67fda21aea60851547e4", "Home/View-Yinghua.imageset/View-Yinghua-day.jpg"),
    "view3": ("/_blob/5e0af37cbd0716f92e42f7ebb798bb7d", "Home/View-Haibian.imageset/View-Haibian-day.jpg"),
    "taro": ("/_blob/5fc046a9fc4a9fc1280c3514d135a029", "Slime-taro.imageset/taro.png"),
    "mint": ("/_blob/0c958afc2c34322995e281739032ada8", "Slime-mint.imageset/mint.png"),
    "buding": ("/_blob/13d36e08f4968c942c3e1fd86b24d8f2", "Slime-buding.imageset/buding.png"),
    "honey": ("/_blob/37d3843445ed3ffbe7d62cf658a62c7d", "Slime-honey.imageset/honey.png"),
    "diedou": ("/_blob/dbf17bae92bb243113d9cd255ad1ee52", "Slime-diedou.imageset/diedou.png"),
    "sticker7": ("/_blob/12ef74512e28c63c55f1a937ddb7abd4", "Sticker-node7.imageset/Sticker-node7.png"),
}

SLIMES = {
    "taro":   dict(w=473, h=385, l=(33.5, 52.8), r=(57.3, 51.6), ew=5.97, eh=10.5, c="#2E2350", name="芋圓"),
    "mint":   dict(w=476, h=386, l=(29.7, 52.9), r=(54.6, 49.1), ew=6.41, eh=11.3, c="#173F33", name="薄荷"),
    "buding": dict(w=468, h=395, l=(35.9, 46.4), r=(59.4, 47.8), ew=7.53, eh=12.75, c="#4A2E12", name="布丁"),
    "honey":  dict(w=452, h=402, l=(37.3, 51.5), r=(62.2, 51.5), ew=7.11, eh=11.4, c="#3A2614", name="蜜蜜"),
    "diedou": dict(w=470, h=402, l=(44.9, 51.0), r=(69.4, 52.7), ew=6.15, eh=10.3, c="#1A2456", name="蝶豆"),
}

ICONS = {
    "chevR": "M9 5l7 7-7 7", "chevD": "M5 9l7 7 7-7", "chevL": "M15 5l-7 7 7 7",
    "check": "M5 12.5l4.5 4.5L19 7.5", "x": "M6 6l12 12M18 6L6 18",
    "pencil": "M4 20h4L19 9l-4-4L4 16v4z",
    "lock": "M7 11V8a5 5 0 0110 0v3M5 11h14v9H5z",
    "gear": "M12 8.5a3.5 3.5 0 100 7 3.5 3.5 0 000-7zM19.4 13.5a7.6 7.6 0 000-3l2-1.5-2-3.4-2.3.9a7.5 7.5 0 00-2.6-1.5L14 2.5h-4l-.5 2.5a7.5 7.5 0 00-2.6 1.5l-2.3-.9-2 3.4 2 1.5a7.6 7.6 0 000 3l-2 1.5 2 3.4 2.3-.9a7.5 7.5 0 002.6 1.5l.5 2.5h4l.5-2.5a7.5 7.5 0 002.6-1.5l2.3.9 2-3.4-2-1.5z",
}


def ico(name, size=20, color=INK, sw=2):
    return ('<svg aria-hidden="true" viewBox="0 0 24 24" style="flex: none; width: %dpx; height: %dpx">'
            '<path d="%s" fill="none" stroke="%s" stroke-width="%s" stroke-linecap="round" stroke-linejoin="round"/></svg>') % (size, size, ICONS[name], color, sw)


def im(key, style, alt=""):
    return '<img src="%s" alt="%s" style="display: block; %s">' % (IMG[key][0], alt, style)


def slime_h(kind, W):
    s = SLIMES[kind]
    return round(W * s["h"] / s["w"])


def slime(kind, W, style="", mood="open", hat=False, label=None):
    s = SLIMES[kind]
    H = slime_h(kind, W)
    out = ['<div role="img" aria-label="%s" style="position: relative; width: %dpx; height: %dpx; flex: none; %s">' % (label or s["name"], W, H, style)]
    out.append('<img src="%s" alt="" style="display: block; width: 100%%; height: 100%%">' % IMG[kind][0])
    for i, (x, y) in enumerate((s["l"], s["r"])):
        left, top = x - s["ew"] / 2, y - s["eh"] / 2
        if mood == "happy":
            out.append('<div style="position: absolute; left: %.2f%%; top: %.2f%%; width: %.2f%%; height: %.2f%%; box-sizing: border-box; border-top: 3px solid %s; border-radius: 50%% 50%% 0 0 / 100%% 100%% 0 0"></div>'
                       % (left - 0.6, y - s["eh"] * 0.25, s["ew"] + 1.2, s["eh"] * 0.5, s["c"]))
        elif mood == "squeeze":
            d = "M5 4l12 8-12 8" if i == 0 else "M19 4L7 12l12 8"
            out.append('<svg aria-hidden="true" viewBox="0 0 24 24" style="position: absolute; left: %.2f%%; top: %.2f%%; width: %.2f%%; height: %.2f%%"><path d="%s" fill="none" stroke="%s" stroke-width="4.5" stroke-linecap="round" stroke-linejoin="round"/></svg>'
                       % (left - 1.5, top, s["ew"] + 3, s["eh"], d, s["c"]))
        else:
            out.append('<div style="position: absolute; left: %.2f%%; top: %.2f%%; width: %.2f%%; height: %.2f%%; border-radius: 50%%; background: %s"><div style="position: absolute; left: 14%%; top: 12%%; width: 34%%; height: 26%%; border-radius: 50%%; background: #FFFFFF"></div></div>'
                       % (left, top, s["ew"], s["eh"], s["c"]))
    if hat:
        out.append('<svg aria-hidden="true" viewBox="0 0 120 60" style="position: absolute; left: 21%; top: -24%; width: 60%"><ellipse cx="60" cy="46" rx="58" ry="12" fill="#E2B96A"/><path d="M28 46 C28 14 92 14 92 46 Z" fill="#D9A94F"/><path d="M29 40 C40 34 80 34 91 40 L92 46 C80 40 40 40 28 46 Z" fill="#8B5A71"/></svg>')
    out.append('</div>')
    return "".join(out)


def egg(W, style=""):
    H = round(W * 1.24)
    return ('<div role="img" aria-label="還沒孵出來的蛋" style="position: relative; flex: none; width: %dpx; height: %dpx; border-radius: 50%% 50%% 50%% 50%% / 60%% 60%% 40%% 40%%; background: #D8C9FB; box-shadow: inset -6px -8px 0 rgba(120,96,180,.22), inset 5px 6px 0 rgba(255,255,255,.45); %s">'
            '<div style="position: absolute; left: 22%%; top: 30%%; width: 18%%; height: 14%%; border-radius: 50%%; background: #B9A4EE"></div>'
            '<div style="position: absolute; left: 58%%; top: 46%%; width: 22%%; height: 17%%; border-radius: 50%%; background: #B9A4EE"></div>'
            '<div style="position: absolute; left: 34%%; top: 66%%; width: 14%%; height: 11%%; border-radius: 50%%; background: #B9A4EE"></div>'
            '</div>') % (W, H, style)


def drop(size, color=JELLY, style=""):
    return ('<span aria-hidden="true" style="position: relative; display: block; flex: none; width: %dpx; height: %dpx; border-radius: 58%% 42%% 55%% 45%% / 62%% 56%% 44%% 38%%; background: %s; box-shadow: inset -2px -3px 0 rgba(90,60,150,.25); %s">'
            '<span style="position: absolute; left: 22%%; top: 18%%; width: 26%%; height: 20%%; border-radius: 50%%; background: rgba(255,255,255,.8)"></span></span>') % (size, round(size * 0.9), color, style)


def scene(wt, wh, inner="", view="view1", cloth=True):
    """窗框、窗景、窗台與擺飾。窗台上緣 = wt + wh - 16。"""
    st = wt + wh - 16
    out = ['<div style="position: absolute; left: 16px; top: %dpx; width: 358px; height: %dpx">' % (wt, wh)]
    out.append('<div style="position: absolute; left: 21px; top: 21px; right: 21px; bottom: 21px; overflow: hidden">%s</div>'
               % im(view, "width: 100%; height: 100%; object-fit: cover; object-position: 50% 62%"))
    out.append(im("frame", "position: absolute; left: 0; top: 0; width: 100%; height: 100%"))
    out.append(im("bell", "position: absolute; left: 273px; top: 6px; width: 44px; height: 110px", "風鈴"))
    out.append('</div>')
    out.append(im("sill", "position: absolute; left: 0; top: %dpx; width: 390px; height: 53px" % st))
    out.append(im("candle", "position: absolute; left: 22px; top: %dpx; width: 50px; height: 52px" % (st + 8 - 52), "蠟燭"))
    out.append(im("jar", "position: absolute; left: 316px; top: %dpx; width: 52px; height: 63px" % (st + 8 - 63), "玻璃罐"))
    if cloth:
        out.append(im("cloth", "position: absolute; left: 90px; top: %dpx; width: 210px; height: 92px" % (st + 20 - 92)))
    out.append(inner)
    return "".join(out), st


def on_sill(html_w_h, st, dy=0):
    html, W, H = html_w_h
    return '<div style="position: absolute; left: %dpx; top: %dpx">%s</div>' % (round((390 - W) / 2), st - 6 - H + dy, html)


def counter(top, inner):
    return ('<div style="position: absolute; left: 0; right: 0; top: %dpx; bottom: 0; overflow: hidden">%s</div>%s'
            % (top, im("front", "width: 390px; height: 100%; object-fit: cover"), inner))


def bubble(text, top):
    return ('<div style="position: absolute; left: 0; right: 0; top: %dpx; display: flex; justify-content: center">'
            '<div style="padding: 8px 16px; border-radius: 18px; background: %s; font-size: 15px; line-height: 20px; color: %s; box-shadow: 0 2px 6px rgba(60,40,20,.14)">%s</div></div>') % (top, PAPER, INK, text)


def growth(filled, total=20):
    ds = []
    for i in range(total):
        big = (i + 1) % 5 == 0
        d = 12 if big else 8
        ds.append('<span style="display: block; width: %dpx; height: %dpx; border-radius: 50%%; background: %s"></span>' % (d, d, CREAM if i < filled else "rgba(30,14,4,.38)"))
    return '<div role="img" aria-label="養了 %d 天，滿 %d 天長大" style="display: flex; align-items: center; justify-content: center; gap: 6px; height: 12px">%s</div>' % (filled, total, "".join(ds))


PAGES = [("all", "大家", "Everyone.dc.html"), ("today", "今天", "Main.dc.html"), ("rec", "紀錄", "Record.dc.html")]


def pill(active):
    items = []
    for key, name, href in PAGES:
        if key == active:
            items.append('<a href="%s" aria-current="page" style="height: 44px; padding: 0 4px; display: flex; align-items: center"><span style="padding: 7px 16px; border-radius: 999px; background: %s; color: #FFFFFF; font-size: 15px; line-height: 20px; font-weight: 600">%s</span></a>' % (href, PLUM, name))
        else:
            items.append('<a href="%s" style="height: 44px; padding: 0 16px; display: flex; align-items: center; color: %s; font-size: 15px; line-height: 20px; font-weight: 600">%s</a>' % (href, PLUMD, name))
    return ('<nav aria-label="頁面" style="position: absolute; left: 0; right: 0; top: 758px; display: flex; justify-content: center">'
            '<div style="display: flex; align-items: center; height: 44px; border-radius: 22px; background: %s; box-shadow: 0 2px 8px rgba(60,40,20,.18)">%s</div></nav>') % (PAPER, "".join(items))


def gear():
    return ('<a href="Settings.dc.html" aria-label="設定" style="position: absolute; right: 20px; top: 59px; width: 44px; height: 44px; border-radius: 50%%; background: %s; display: flex; align-items: center; justify-content: center">%s</a>'
            % (PAPER, ico("gear", 22, PLUMD, 1.6)))


def title(h, sub, top=87):
    return ('<div style="position: absolute; left: 20px; right: 20px; top: %dpx; display: flex; flex-direction: column; gap: 4px">'
            '<h1 style="margin: 0; font-size: 34px; line-height: 41px; font-weight: 700; color: %s">%s</h1>'
            '<div style="font-size: 15px; line-height: 20px; color: %s">%s</div></div>') % (top, INK, h, SUB, sub)


def card(inner, style=""):
    return '<div style="border-radius: 20px; background: %s; overflow: hidden; %s">%s</div>' % (PAPER, style, inner)


def row(label, value="", first=False, tail="chev", href=None):
    if tail == "chev":
        t = ico("chevR", 16, FAINT)
    elif tail == "on":
        t = ('<span role="img" aria-label="開著" style="position: relative; display: block; flex: none; width: 51px; height: 31px; border-radius: 16px; background: %s">'
             '<span style="position: absolute; right: 2px; top: 2px; width: 27px; height: 27px; border-radius: 50%%; background: #FFFFFF"></span></span>') % PLUM
    else:
        t = ""
    tag, attr = ("a", ' href="%s"' % href) if href else ("button", "")
    return ('<%s%s style="box-sizing: border-box; width: 100%%; min-height: 52px; padding: 0 16px; border: 0; %s background: none; display: flex; align-items: center; gap: 12px; text-align: left">'
            '<span style="flex: 1; font-size: 17px; line-height: 22px; color: %s">%s</span>'
            '<span style="font-size: 15px; line-height: 20px; color: %s">%s</span>%s</%s>') % (
        tag, attr, "" if first else "border-top: 1px solid %s;" % LINE, INK, label, SUB, value, t, tag)


def doc(name, body, bg=WALL):
    return """<!doctype html>
<html lang="zh-Hant">
<head>
<meta charset="utf-8">
<title>%s</title>
<script src="./support.js"></script>
</head>
<body>
<x-dc>
<helmet>
<link rel="stylesheet" href="https://fonts.googleapis.com/css2?family=Noto+Sans+TC:wght@400;500;700&display=swap">
<style>
body{margin:0}
button{font:inherit;color:inherit;cursor:pointer}
a{color:#74485D;text-decoration:none}
a:hover{color:#5C3649}
</style>
</helmet>
<div style="width: 390px; height: 844px; box-sizing: border-box; position: relative; overflow: hidden; background: %s; color: %s; font-family: %s">
%s
</div>
</x-dc>
<script type="text/x-dc" data-dc-script data-props='{"$preview":{"width":390,"height":844}}'>
class Component extends DCLogic {
renderVals() { return {}; }
}
</script>
</body>
</html>
""" % (name, bg, INK, FONT, body)


BOARDS = []


def board(path, name, body, bg=WALL, interactive=False):
    with open(os.path.join(ROOT, path), "w", encoding="utf-8", newline="\n") as f:
        f.write(doc(name, body, bg))
    BOARDS.append((path, name, body, bg, interactive))


# ───────── 1 今天：還沒做 ─────────
sc, st = scene(219, 355)
body = (
    '<div style="position: absolute; left: 20px; right: 20px; top: 59px; display: flex; align-items: center; justify-content: space-between">'
    '<button aria-haspopup="menu" style="min-height: 44px; padding: 0; border: 0; background: none; display: flex; align-items: center; gap: 4px; font-size: 17px; line-height: 22px; font-weight: 600; color: %s">每天寫作%s</button>'
    '<button style="min-height: 44px; padding: 0 16px; border: 0; border-radius: 22px; background: %s; font-size: 15px; font-weight: 600; color: %s">跳過</button></div>'
    '<div style="position: absolute; left: 20px; right: 20px; top: 107px; display: flex; flex-direction: column; gap: 8px">'
    '<div style="font-size: 15px; line-height: 20px; color: %s">12月23日 星期三 · 第 13 天</div>'
    '<h1 style="margin: 0; font-size: 22px; line-height: 30px; font-weight: 400; color: %s">如果<strong style="font-weight: 700; color: %s">咖啡端上桌</strong>，<br>我就<strong style="font-weight: 700; color: %s">打開檔案寫一句</strong>。</h1></div>'
    % (PLUMD, ico("chevD", 16, PLUMD), PAPER, PLUMD, SUB, SUB, INK, INK)
    + sc + on_sill((slime("taro", 150), 150, slime_h("taro", 150)), st)
    + counter(st + 53,
        '<div style="position: absolute; left: 20px; right: 20px; top: %dpx; display: flex; flex-direction: column; align-items: center; gap: 24px">%s'
        '<button style="width: 280px; height: 60px; border: 0; border-radius: 30px; background: %s; display: flex; align-items: center; justify-content: center; gap: 12px; font-size: 17px; line-height: 22px; font-weight: 600; color: %s; box-shadow: 0 3px 0 rgba(30,14,4,.3)">%s按住，今天做了</button></div>'
        % (st + 53 + 16, growth(12), PAPER, INK, drop(28)))
    + pill("today")
)
board("Main.dc.html", "今天：還沒做", body, interactive=True)

# ───────── 2 今天：做完之後 ─────────
sc, st = scene(123, 451)
sq = slime("taro", 150, style="transform: scale(1.16, 0.76); transform-origin: 50% 100%", mood="squeeze", label="被捏扁的芋圓")
body = (
    '<div style="position: absolute; left: 20px; right: 20px; top: 59px; display: flex; align-items: center; justify-content: space-between">'
    '<div style="font-size: 15px; line-height: 20px; color: %s">12月23日 星期三 · 第 13 天</div>'
    '<button style="min-height: 44px; padding: 0 16px; border: 0; border-radius: 22px; background: %s; font-size: 15px; font-weight: 600; color: %s">復原</button></div>'
    % (SUB, PAPER, PLUMD)
    + sc + bubble("今天也有來。", st - 196) + on_sill((sq, 150, slime_h("taro", 150)), st)
    + counter(st + 53,
        '<div style="position: absolute; left: 20px; right: 20px; top: %dpx; display: flex; flex-direction: column; align-items: center; gap: 24px">%s'
        '<div style="display: flex; gap: 12px; width: 318px">'
        '<div style="flex: 1; height: 60px; box-sizing: border-box; border-radius: 30px; border: 1.5px solid rgba(255,243,226,.6); display: flex; align-items: center; justify-content: center; gap: 8px; font-size: 17px; line-height: 22px; font-weight: 600; color: %s">%s今天做了</div>'
        '<button style="height: 60px; padding: 0 24px; border: 0; border-radius: 30px; background: %s; font-size: 17px; line-height: 22px; font-weight: 600; color: %s; box-shadow: 0 3px 0 rgba(30,14,4,.3)">出去玩</button></div></div>'
        % (st + 53 + 16, growth(13), CREAM, ico("check", 20, CREAM, 2.4), PAPER, PLUMD))
    + pill("today")
)
board("Today-Done.dc.html", "今天：做完之後", body)

# ───────── 3 牠的卡 ─────────
thumbs = "".join(
    '<div style="flex: none; width: 100px; height: 76px; box-sizing: border-box; border: 4px solid #FFFFFF; border-radius: 8px; overflow: hidden; box-shadow: 0 2px 6px rgba(60,40,20,.16); transform: rotate(%sdeg)">%s</div>'
    % (r, im(v, "width: 100%; height: 100%; object-fit: cover; object-position: 50% 55%", alt))
    for v, r, alt in (("view2", "-2", "櫻花橋的明信片"), ("view3", "1.5", "海邊的明信片"), ("view1", "-1", "刨冰山的明信片")))
chips = (
    '<span style="height: 32px; padding: 0 14px; border-radius: 16px; background: %s; display: flex; align-items: center; font-size: 15px; color: %s">打滾</span>'
    '<span style="height: 32px; padding: 0 14px; border-radius: 16px; background: %s; display: flex; align-items: center; font-size: 15px; color: %s">彈跳</span>'
    '<span style="height: 32px; padding: 0 14px; border-radius: 16px; background: %s; display: flex; align-items: center; gap: 6px; font-size: 15px; color: %s">%s再 2 天</span>'
    % (SOFT, PLUMD, SOFT, PLUMD, SUNK, SUB, ico("lock", 14, SUB, 1.8)))
body = (
    '<div style="position: absolute; left: 20px; top: 59px; height: 44px; display: flex; align-items: center; font-size: 15px; color: %s; opacity: .55">12月23日 星期三 · 第 13 天</div>' % SUB
    + '<div style="position: absolute; left: 0; right: 0; top: 104px; bottom: 0; box-sizing: border-box; padding: 8px 20px 0; border-radius: 28px 28px 0 0; background: %s; box-shadow: 0 -6px 20px rgba(60,40,20,.14); display: flex; flex-direction: column; align-items: center">' % PAPER
    + '<div aria-hidden="true" style="width: 36px; height: 5px; border-radius: 3px; background: %s"></div>' % LINE
    + slime("taro", 132, style="margin-top: 20px")
    + '<div style="margin-top: 8px; display: flex; align-items: center; gap: 4px; padding-left: 44px"><h1 style="margin: 0; font-size: 28px; line-height: 34px; font-weight: 700">芋圓</h1>'
      '<button aria-label="改名字" style="width: 44px; height: 44px; border: 0; background: none; display: flex; align-items: center; justify-content: center">%s</button></div>' % ico("pencil", 18, PLUMD, 1.8)
    + '<div style="font-size: 15px; line-height: 20px; color: %s">每天寫作 · 第 13 天</div>' % SUB
    + '<div style="align-self: stretch; margin-top: 24px; display: flex; flex-direction: column; gap: 8px">'
      '<div style="display: flex; justify-content: space-between; font-size: 13px; line-height: 18px; color: %s"><span>少年</span><span>再 8 天長大</span></div>'
      '<div role="img" aria-label="長大進度 13／21" style="height: 8px; border-radius: 4px; background: %s; overflow: hidden"><div style="width: 62%%; height: 100%%; border-radius: 4px; background: %s"></div></div></div>' % (SUB, SUNK, PLUM)
    + '<div style="align-self: stretch; margin-top: 24px; display: flex; flex-direction: column; gap: 8px">'
      '<h2 style="margin: 0; font-size: 13px; line-height: 18px; font-weight: 600; color: %s">牠會的</h2><div style="display: flex; gap: 8px">%s</div></div>' % (SUB, chips)
    + '<div style="align-self: stretch; margin-top: 24px; display: flex; flex-direction: column; gap: 4px">'
      '<div style="display: flex; align-items: center; justify-content: space-between"><h2 style="margin: 0; font-size: 13px; line-height: 18px; font-weight: 600; color: %s">去過的地方</h2>'
      '<a href="#all" style="min-height: 44px; display: flex; align-items: center; gap: 2px; font-size: 15px; font-weight: 600">全部 12 張%s</a></div>'
      '<div style="display: flex; gap: 12px; padding: 0 4px">%s</div></div>' % (SUB, ico("chevR", 14, PLUMD), thumbs)
    + '<button style="align-self: stretch; margin-top: 24px; height: 52px; border: 0; border-radius: 16px; background: %s; font-size: 17px; font-weight: 600; color: %s">看牠的家譜</button>' % (SUNK, PLUMD)
    + '</div>'
)
board("SlimeCard.dc.html", "點牠：牠的卡", body)

# ───────── 4 大家 ─────────
def shelf(label, cols):
    n = len(cols)
    top = "".join('<a href="%s" style="display: flex; justify-content: center; align-items: flex-end">%s</a>' % (c[3], c[0]) for c in cols)
    tags = "".join('<div style="text-align: center"><div style="font-size: 15px; line-height: 20px; font-weight: 600; color: %s">%s</div><div style="font-size: 13px; line-height: 18px; color: %s">%s</div></div>' % (INK, c[1], SUB, c[2]) for c in cols)
    grid = "display: grid; grid-template-columns: repeat(%d, minmax(0, 1fr)); gap: 8px" % n
    return ('<section style="display: flex; flex-direction: column; gap: 8px">'
            '<h2 style="margin: 0; font-size: 13px; line-height: 18px; font-weight: 600; color: %s">%s</h2>'
            '<div><div style="%s; height: 100px; align-items: end; padding: 0 8px">%s</div>%s'
            '<div style="%s; padding: 8px 8px 0">%s</div></div></section>') % (
        SUB, label, grid, top, im("sill", "width: 100%; height: 16px; border-radius: 3px; box-shadow: 0 3px 4px rgba(60,40,20,.18)"), grid, tags)

body = (
    gear() + title("大家", "在養 2 隻 · 畢業 3 隻")
    + '<div style="position: absolute; left: 20px; right: 20px; top: 176px; display: flex; flex-direction: column; gap: 24px">'
    + shelf("在養的", [(slime("taro", 104), "芋圓", "每天寫作 · 第 13 天", "Main.dc.html"),
                    (egg(58), "還沒孵", "睡前伸展 · 第 2 天", "Main.dc.html")])
    + shelf("畢業的", [(slime("diedou", 84, hat=True), "蝶豆", "讀一頁書", "SlimeCard.dc.html"),
                    (slime("mint", 84, hat=True), "薄荷", "散步", "SlimeCard.dc.html"),
                    (slime("honey", 84, hat=True), "蜜蜜", "早睡", "SlimeCard.dc.html")])
    + card(row("明信片", "12 張", first=True) + row("之後想養的", "3 個"))
    + '</div>' + pill("all")
)
board("Everyone.dc.html", "大家：牆上的架子", body, interactive=True)

# ───────── 5 紀錄 ─────────
DONE, SKIP, TODAY = {9, 10, 11, 12, 13, 14, 15, 16, 18, 19, 20, 21, 22}, {17}, 23
cells = []
for i in range(35):
    d = i - 1  # 12/1 是星期二
    if d < 1 or d > 31:
        cells.append('<div></div>')
        continue
    if d in DONE:
        inner = '<span role="img" aria-label="%d 日，做了" style="width: 34px; height: 30px; border-radius: 58%% 42%% 55%% 45%% / 62%% 56%% 44%% 38%%; background: %s; display: flex; align-items: center; justify-content: center; font-weight: 600; color: %s">%d</span>' % (d, JELLY, INK, d)
    elif d in SKIP:
        inner = '<span role="img" aria-label="%d 日，跳過" style="box-sizing: border-box; width: 32px; height: 32px; border-radius: 50%%; border: 1.5px dashed %s; display: flex; align-items: center; justify-content: center; color: %s">%d</span>' % (d, FAINT, SUB, d)
    elif d == TODAY:
        inner = '<span role="img" aria-label="%d 日，今天" style="box-sizing: border-box; width: 32px; height: 32px; border-radius: 50%%; border: 2px solid %s; display: flex; align-items: center; justify-content: center; font-weight: 700; color: %s">%d</span>' % (d, PLUM, PLUMD, d)
    else:
        inner = '<span style="color: %s">%d</span>' % (FAINT if d > TODAY else SUB, d)
    cells.append('<div style="height: 40px; display: flex; align-items: center; justify-content: center; font-size: 15px">%s</div>' % inner)
week = "".join('<div style="text-align: center; font-size: 12px; line-height: 16px; color: %s">%s</div>' % (SUB, w) for w in "日一二三四五六")
g7 = "display: grid; grid-template-columns: repeat(7, minmax(0, 1fr))"
def stat(n, unit, label):
    return ('<div style="display: flex; flex-direction: column; gap: 4px"><div style="display: flex; align-items: baseline; gap: 4px"><span style="font-size: 28px; line-height: 34px; font-weight: 700; color: %s">%s</span><span style="font-size: 13px; color: %s">%s</span></div>'
            '<div style="font-size: 13px; line-height: 18px; color: %s">%s</div></div>') % (INK, n, SUB, unit, SUB, label)
body = (
    gear() + title("紀錄", "照這個步調，2 月中養成。")
    + '<div style="position: absolute; left: 20px; right: 20px; top: 176px; display: flex; flex-direction: column; gap: 12px">'
    + '<div role="group" aria-label="看法" style="display: flex; height: 36px; padding: 2px; box-sizing: border-box; border-radius: 10px; background: %s">'
      '<button aria-pressed="true" style="flex: 1; border: 0; border-radius: 8px; background: %s; font-size: 15px; font-weight: 600; color: %s; box-shadow: 0 1px 2px rgba(60,40,20,.16)">月曆</button>'
      '<button aria-pressed="false" style="flex: 1; border: 0; border-radius: 8px; background: none; font-size: 15px; font-weight: 600; color: %s">分析</button></div>' % (LINE, PAPER, INK, SUB)
    + card(
        '<div style="display: flex; align-items: center; justify-content: space-between; height: 44px"><h2 style="margin: 0; font-size: 17px; line-height: 22px; font-weight: 600">12 月</h2>'
        '<div style="display: flex"><button aria-label="上個月" style="width: 44px; height: 44px; border: 0; background: none; display: flex; align-items: center; justify-content: center">%s</button>'
        '<button aria-label="下個月" style="width: 44px; height: 44px; border: 0; background: none; display: flex; align-items: center; justify-content: flex-end">%s</button></div></div>'
        '<div style="%s; margin-top: 8px">%s</div><div style="%s; margin-top: 8px">%s</div>'
        % (ico("chevL", 18, PLUMD), ico("chevR", 18, FAINT), g7, week, g7, "".join(cells)), "padding: 8px 16px 16px")
    + card('<div style="display: grid; grid-template-columns: repeat(3, minmax(0, 1fr)); gap: 12px">%s%s%s</div>' % (stat(13, "天", "做了"), stat(1, "天", "跳過"), stat(0, "天", "漏掉")), "padding: 16px")
    + card(row("每週回顧", "星期日", first=True))
    + '</div>' + pill("rec")
)
board("Record.dc.html", "紀錄：牆上的月曆", body, interactive=True)

# ───────── 6 畢業 ─────────
sc, st = scene(176, 300, view="view2")
body = (
    title("蝶豆長大了", "12月23日 星期三")
    + sc + on_sill((slime("diedou", 164, mood="happy", hat=True, label="戴草帽的蝶豆"), 164, slime_h("diedou", 164)), st)
    + counter(st + 53,
        '<div style="position: absolute; left: 20px; right: 20px; top: %dpx; display: flex; flex-direction: column; gap: 24px">%s'
        '<p style="margin: 0; font-size: 15px; line-height: 22px; color: %s">時機、東西擺的位置都留著，只是不用再記了。</p>'
        '<button style="height: 60px; border: 0; border-radius: 30px; background: %s; font-size: 17px; line-height: 22px; font-weight: 600; color: %s; box-shadow: 0 3px 0 rgba(30,14,4,.3)">孵下一顆蛋</button></div>'
        % (st + 53 + 24,
           card('<div style="display: grid; grid-template-columns: repeat(3, minmax(0, 1fr)); gap: 12px">%s%s%s</div>' % (stat(91, "天", "做了"), stat(5, "次", "回來"), stat(96, "天", "養了")), "padding: 16px"),
           CREAM, PAPER, PLUMD))
)
board("Graduate.dc.html", "養成了：畢業那一刻", body)

# ───────── 7 設定 ─────────
locked = ('<span role="img" aria-label="還沒拿到" style="flex: none; width: 64px; height: 64px; border-radius: 50%%; background: %s; display: flex; align-items: center; justify-content: center">%s</span>' % (SUNK, ico("lock", 20, FAINT, 1.8))) * 3
body = (
    '<a href="Everyone.dc.html" aria-label="返回" style="position: absolute; left: 8px; top: 59px; width: 44px; height: 44px; display: flex; align-items: center; justify-content: center">%s</a>' % ico("chevL", 22, PLUMD, 2.2)
    + '<h1 style="position: absolute; left: 60px; right: 60px; top: 59px; margin: 0; height: 44px; display: flex; align-items: center; justify-content: center; font-size: 17px; line-height: 22px; font-weight: 600">設定</h1>'
    + '<div style="position: absolute; left: 20px; right: 20px; top: 115px; display: flex; flex-direction: column; gap: 24px">'
    + card(row("我的習慣", "每天寫作", first=True) + row("窗外風景", "每週一換") + row("跳過的理由", "3 個") + row("每天提醒", "21:30", tail="on"))
    + card(row("貼紙", "6／16", first=True) + '<div style="display: flex; gap: 12px; padding: 0 16px 16px">%s%s</div>' % (im("sticker7", "flex: none; width: 64px; height: 64px", "養了七天的貼紙"), locked))
    + card(row("完整版", "NT$290", first=True) + row("支援對話") + row("匯出備份"))
    + '<div style="margin-top: 24px; text-align: center; font-size: 13px; line-height: 18px; color: %s">習慣史萊姆 1.0（27）</div>' % SUB
    + '</div>'
)
board("Settings.dc.html", "設定", body)

# ───────── 8 第一次打開 ─────────
sc, st = scene(95, 265)
opts = "".join('<button style="height: 52px; padding: 0 16px; border: 0; border-radius: 16px; background: %s; text-align: left; font-size: 17px; line-height: 22px; color: %s">%s</button>' % (PAPER, INK, t)
               for t in ("每天寫幾句", "睡前伸展", "多喝水", "讀一頁書"))
body = (
    '<div role="img" aria-label="第 1 題，共 4 題" style="position: absolute; left: 20px; right: 20px; top: 67px; height: 4px; border-radius: 2px; background: %s"><div style="width: 25%%; height: 100%%; border-radius: 2px; background: %s"></div></div>' % (LINE, PLUM)
    + sc + bubble("先告訴我一件事。", st - 156) + on_sill((egg(72), 72, 89), st, dy=-4)
    + counter(st + 53,
        '<div style="position: absolute; left: 20px; right: 20px; top: %dpx; display: flex; flex-direction: column; gap: 12px">'
        '<h1 style="margin: 0 0 12px; font-size: 22px; line-height: 28px; font-weight: 700; color: %s">你想養成什麼習慣？</h1>%s'
        '<button style="height: 44px; border: 0; background: none; font-size: 17px; font-weight: 600; color: %s">自己填</button></div>'
        % (st + 53 + 24, CREAM, opts, CREAM))
)
board("Onboarding.dc.html", "第一次打開：蛋先問", body)

# ───────── 9 完整版（六句照原文，不放角色）─────────
lines = ["一次買斷，不訂閱。", "餵牠、農場、週報、小工具一直免費。", "同時養到 5 隻（免費 2 隻）。",
         "窗外的風景自己挑，不挑就每週一自動換。", "AI 幫你規劃新習慣，每個月有次數上限。", "季稽核：一季一次，看要維持、加量、換情境或退場。"]
li = "".join('<li style="display: flex; gap: 12px; padding: 14px 16px; %s"><span style="display: flex; height: 24px; align-items: center">%s</span><span style="flex: 1; font-size: 17px; line-height: 24px; text-wrap: pretty; color: %s">%s</span></li>'
             % ("" if i == 0 else "border-top: 1px solid %s;" % LINE, ico("check", 18, PLUM, 2.4), INK, t) for i, t in enumerate(lines))
body = (
    '<button aria-label="關閉" style="position: absolute; right: 20px; top: 59px; width: 44px; height: 44px; border: 0; border-radius: 50%%; background: %s; display: flex; align-items: center; justify-content: center">%s</button>' % (PAPER, ico("x", 18, PLUMD, 2.2))
    + '<div style="position: absolute; left: 20px; right: 20px; top: 119px; display: flex; flex-direction: column; gap: 24px">'
    + '<h1 style="margin: 0; font-size: 28px; line-height: 34px; font-weight: 700">習慣史萊姆完整版</h1>'
    + card('<ul style="margin: 0; padding: 0; list-style: none">%s</ul>' % li)
    + '<div style="display: flex; flex-direction: column; gap: 12px">'
      '<button style="height: 60px; border: 0; border-radius: 30px; background: %s; font-size: 17px; line-height: 22px; font-weight: 600; color: #FFFFFF">購買 NT$290</button>'
      '<button style="height: 44px; border: 0; background: none; font-size: 15px; font-weight: 600; color: %s">恢復購買</button></div>' % (PLUM, PLUMD)
    + '</div>'
)
board("Paywall.dc.html", "完整版", body)

# ───────── canvas.json ─────────
ROWS = [
    ("r1", "今天：牠的家", ["Main.dc.html", "Today-Done.dc.html", "SlimeCard.dc.html"]),
    ("r2", "同一個房間：大家、紀錄、畢業、設定", ["Everyone.dc.html", "Record.dc.html", "Graduate.dc.html", "Settings.dc.html"]),
    ("r3", "第一次打開與完整版", ["Onboarding.dc.html", "Paywall.dc.html"]),
]
NOTES = {
    "r1": [
        "現在像拼湊，是因為有五套長相：窗台插畫、冷灰底配梅紫卡、深紫的成就、土色的週報、支援對話。再加上地瓜田和史萊姆的家兩個世界。\n\n新版只留一個世界，就是牠的家。每一頁都用同一面米色牆、同一種木頭、同一種紙卡。梅紫只用在按鈕和選到的那一項。",
        "地瓜整個拿掉。每天那一下改成按住木櫃上的長按鈕，給牠一滴跟牠同色的果凍。\n\n單位從「顆」改成「天」：第 13 天、再 8 天長大。",
        "牠身上的手勢只留給捏，什麼時候都能捏。\n\n彈出去改成做完才出現的「出去玩」按鈕，按了才進拉彈弓。牠玩一下就回窗台，當天還能再捏。",
    ],
    "r2": [
        "農場改叫「大家」，是同一面牆上的架子。在養的點了回今天頁，畢業的點了開牠的卡。\n\n紀錄是牆上的月曆，做過的日子是一滴果凍，葉子和花拿掉。",
        "下面三個字的膠囊可以點，也可以左右滑。現在的三個小點不能點，別人不知道旁邊還有頁。\n\n設定的項目和順序沒動，只換底色和卡。",
    ],
    "r3": [
        "第一次打開照舊是蛋問你問題，選項放在木櫃上。原本那句「餵我一顆地瓜，我就孵出來」要跟著改。",
        "完整版六句照你確認過的原文，只換底色。第二句的「餵牠、農場」如果改名，要你再看一次。\n\n這頁不放史萊姆（準則 3-8）。",
    ],
}
boards, order, notes = {}, [], {}
inter = {b[0]: b[4] for b in BOARDS}
names = {b[0]: b[1] for b in BOARDS}
y = 0
for rid, rtitle, files in ROWS:
    for i, f in enumerate(files):
        e = {"x": i * 470, "y": y, "w": 390, "h": 844, "title": names[f]}
        if inter[f]:
            e["is_interactive"] = True
        boards[f] = e
        order.append(f)
    notes[rid + "t"] = {"x": 0, "y": y - 300, "text": rtitle, "kind": "title1", "maxW": 1800}
    ny = y
    for j, t in enumerate(NOTES[rid]):
        notes["%sn%d" % (rid, j)] = {"x": -520 - j * 480, "y": ny, "w": 440, "text": t, "fill": "orange" if j == 0 else "gray"}
    y += 844 + 420
canvas = {"v": 3, "createdOnFiles": {"v": 1, "at": "2026-12-23T12:00:00Z"}, "title": "習慣史萊姆 介面重新規劃",
          "launch": {"view": "canvas"}, "pages": [], "boards": boards, "order": order, "notes": notes, "designSystems": []}
with open(os.path.join(ROOT, "canvas.json"), "w", encoding="utf-8", newline="\n") as f:
    json.dump(canvas, f, ensure_ascii=False, indent=1)

# ───────── 本機預覽（把圖換成本機檔）─────────
for k, (blob, rel) in IMG.items():
    dst = os.path.join(PREV, "img", k + os.path.splitext(rel)[1])
    if not os.path.exists(dst):
        shutil.copyfile(ASSETS + rel, dst)
frames = []
for path, name, body, bg, _ in BOARDS:
    for k, (blob, rel) in IMG.items():
        body = body.replace(blob, "img/" + k + os.path.splitext(rel)[1])
    frames.append('<figure style="margin: 0"><figcaption style="font: 600 14px sans-serif; padding: 0 0 8px">%s</figcaption>'
                  '<div id="%s" style="width: 390px; height: 844px; box-sizing: border-box; position: relative; overflow: hidden; background: %s; color: %s; font-family: %s">%s</div></figure>'
                  % (name, path.split(".")[0], bg, INK, FONT, body))
with open(os.path.join(PREV, "index.html"), "w", encoding="utf-8", newline="\n") as f:
    f.write('<!doctype html><html lang="zh-Hant"><meta charset="utf-8"><title>預覽</title>'
            '<style>body{margin:24px;background:#888;display:flex;flex-wrap:wrap;gap:32px}button{font:inherit;color:inherit}a{color:#74485D;text-decoration:none}</style>'
            + "".join(frames) + '</html>')
print("ok", len(BOARDS), "boards")
