# -*- coding: utf-8 -*-
import json, os, sys

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "canvas", "project")
os.makedirs(ROOT, exist_ok=True)

FONT = "-apple-system, 'PingFang TC', 'Noto Sans TC', 'Microsoft JhengHei', sans-serif"
INK, SUB = "#1D1D1F", "#66666D"
PLUM, PLUM_STRONG, SOFT = "#8B5A71", "#74485D", "#F3E6EB"
SOIL, SOIL_DEEP, RING, LOOSE = "#B88A63", "#94673F", "#7A5232", "#E3C6A2"

SLIMES = {
    "taro":   dict(url="/_blob/c65418c15fe5ff5d15502e492910bc8c", w=473, h=385, l=(33.5, 52.8), r=(57.3, 51.6), ew=5.97, eh=10.5, c="#2E2350", name="芋圓"),
    "mint":   dict(url="/_blob/2cccd868d9f7912231bac3b68641f5fd", w=476, h=386, l=(29.7, 52.9), r=(54.6, 49.1), ew=6.41, eh=11.3, c="#173F33", name="薄荷"),
    "buding": dict(url="/_blob/4606d994529520d80caff589000531d1", w=468, h=395, l=(35.9, 46.4), r=(59.4, 47.8), ew=7.53, eh=12.75, c="#4A2E12", name="布丁"),
    "honey":  dict(url="/_blob/cc7bcf9140b6dc137c64345aaf4b4df7", w=452, h=402, l=(37.3, 51.5), r=(62.2, 51.5), ew=7.11, eh=11.4, c="#3A2614", name="蜜蜜"),
    "diedou": dict(url="/_blob/ec38fd99751ac886f52b0b5d0c26c259", w=470, h=402, l=(44.9, 51.0), r=(69.4, 52.7), ew=6.15, eh=10.3, c="#1A2456", name="蝶豆"),
}


def slime(kind, W, style="", asleep=False, hat=False, flower=False, mouth=False, label=None):
    s = SLIMES[kind]
    H = round(W * s["h"] / s["w"])
    out = ['<div role="img" aria-label="%s" style="position: relative; width: %dpx; height: %dpx; flex: none; %s">' % (label or s["name"], W, H, style)]
    out.append('<img src="%s" alt="" style="display: block; width: 100%%; height: 100%%">' % s["url"])
    for (x, y) in (s["l"], s["r"]):
        left, top = x - s["ew"] / 2, y - s["eh"] / 2
        if asleep:
            out.append('<div style="position: absolute; left: %.2f%%; top: %.2f%%; width: %.2f%%; height: %.2f%%; box-sizing: border-box; border-bottom: 3px solid %s; border-radius: 0 0 50%% 50%% / 0 0 100%% 100%%"></div>'
                       % (left - 0.6, y - s["eh"] * 0.25, s["ew"] + 1.2, s["eh"] * 0.5, s["c"]))
        else:
            out.append('<div style="position: absolute; left: %.2f%%; top: %.2f%%; width: %.2f%%; height: %.2f%%; border-radius: 50%%; background: %s"><div style="position: absolute; left: 14%%; top: 12%%; width: 34%%; height: 26%%; border-radius: 50%%; background: #FFFFFF"></div></div>'
                       % (left, top, s["ew"], s["eh"], s["c"]))
    if mouth:
        mx = (s["l"][0] + s["r"][0]) / 2
        my = (s["l"][1] + s["r"][1]) / 2 + s["eh"] * 0.75
        out.append('<div style="position: absolute; left: %.2f%%; top: %.2f%%; width: 5%%; height: 6.5%%; border-radius: 50%%; background: %s"></div>' % (mx - 2.5, my, s["c"]))
    if hat:
        out.append('<svg aria-hidden="true" viewBox="0 0 120 60" style="position: absolute; left: 19%; top: -15%; width: 62%"><ellipse cx="60" cy="46" rx="58" ry="12" fill="#E2B96A"/><path d="M28 46 C28 14 92 14 92 46 Z" fill="#D9A94F"/><path d="M29 40 C40 34 80 34 91 40 L92 46 C80 40 40 40 28 46 Z" fill="#8B5A71"/></svg>')
    if flower:
        out.append(flower_svg("position: absolute; left: 58%; top: -6%; width: 15%"))
    out.append('</div>')
    return "".join(out)


def flower_svg(style, petal="#B97895"):
    petals = "".join('<ellipse cx="20" cy="9" rx="5.5" ry="8.5" fill="%s" transform="rotate(%d 20 20)"/>' % (petal, k * 72) for k in range(5))
    return '<svg aria-hidden="true" viewBox="0 0 40 40" style="%s">%s<circle cx="20" cy="20" r="5" fill="#8B5A71"/></svg>' % (style, petals)


def potato(style, eaten=False):
    if eaten:
        return ('<svg aria-hidden="true" viewBox="0 0 120 80" style="%s"><path d="M14 48 C22 30 44 26 60 40 C76 26 98 30 106 48 C92 62 28 62 14 48 Z" fill="#8B5A71"/>'
                '<path d="M24 47 C36 38 50 38 60 46 C70 38 84 38 96 47 C84 54 36 54 24 47 Z" fill="#FFECD6"/></svg>') % style
    return ('<svg aria-hidden="true" viewBox="0 0 120 80" style="%s">'
            '<path d="M8 46 C10 26 34 16 62 18 C90 20 112 30 112 46 C112 62 88 70 60 68 C32 66 8 62 8 46 Z" fill="#8B5A71"/>'
            '<path d="M24 40 C34 28 58 24 80 28 C94 31 100 38 96 44 C84 54 44 54 28 48 C23 46 22 43 24 40 Z" fill="#F0A23A" stroke="#FFECD6" stroke-width="3"/>'
            '<path d="M40 40 C50 34 68 33 80 37" fill="none" stroke="#FFD27A" stroke-width="5" stroke-linecap="round"/>'
            '</svg>') % style


def steam(style):
    return ('<svg aria-hidden="true" viewBox="0 0 60 30" style="%s"><path d="M14 28 C8 20 20 14 14 4 M30 28 C24 20 36 14 30 4 M46 28 C40 20 52 14 46 4" fill="none" stroke="#FFECD6" stroke-width="3" stroke-linecap="round"/></svg>') % style


def page_dots(active):
    ds = "".join('<div style="width: 8px; height: 8px; border-radius: 50%%; background: %s"></div>' % (c,) for c in active)
    return '<div aria-hidden="true" style="position: absolute; left: 0; right: 0; bottom: 30px; display: flex; justify-content: center; gap: 8px">%s</div>' % ds


def growth(filled, total=20, light="#FFFFFF", dim="#7A5232"):
    ds = "".join('<div style="width: 9px; height: 9px; border-radius: 50%%; background: %s"></div>' % (light if i < filled else dim) for i in range(total))
    return '<div role="img" aria-label="長大進度 %d／%d" style="display: flex; justify-content: center; gap: 6px">%s</div>' % (filled, total, ds)


def header(sub, title):
    return ('<div style="padding: 64px 20px 0 20px; display: flex; align-items: flex-start; justify-content: space-between; gap: 12px">'
            '<div style="display: flex; flex-direction: column; gap: 8px; min-width: 0">'
            '<div style="font-size: 15px; line-height: 20px; color: %s">%s</div>'
            '<h1 style="margin: 0; font-size: 34px; line-height: 41px; font-weight: 700; color: %s">%s</h1></div>'
            '<button aria-label="更多" style="flex: none; width: 44px; height: 44px; border: 0; border-radius: 50%%; background: #FFFFFF; display: flex; align-items: center; justify-content: center; padding: 0">'
            '<svg aria-hidden="true" viewBox="0 0 24 24" style="width: 24px; height: 24px"><circle cx="5" cy="12" r="2" fill="%s"/><circle cx="12" cy="12" r="2" fill="%s"/><circle cx="19" cy="12" r="2" fill="%s"/></svg>'
            '</button></div>') % (SUB, sub, INK, title, PLUM, PLUM, PLUM)


def doc(title, body, w=390, h=844):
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
</style>
</helmet>
<div style="width: %dpx; height: %dpx; box-sizing: border-box; position: relative; overflow: hidden; background: #F5F5F7; color: %s; font-family: %s">
%s
</div>
</x-dc>
<script type="text/x-dc" data-dc-script data-props='{"$preview":{"width":%d,"height":%d}}'>
class Component extends DCLogic {
renderVals() { return {}; }
}
</script>
</body>
</html>
""" % (title, w, h, INK, FONT, body, w, h)


def soil(top, inner):
    return ('<div style="position: absolute; left: 0; right: 0; top: %dpx; bottom: 0; background: %s">'
            '<div style="height: 36px; background: %s"></div>%s</div>') % (top, SOIL_DEEP, SOIL, inner)


def feed_button(label, eaten=False, sunk=False):
    bg = RING if sunk else LOOSE
    inner = potato("width: 92px", eaten=eaten)
    st = "" if sunk else steam("position: absolute; left: 44px; top: -6px; width: 44px")
    return ('<button aria-label="%s" style="position: relative; width: 132px; height: 132px; border-radius: 50%%; border: 3px solid %s; background: %s; display: flex; align-items: center; justify-content: center; padding: 0">%s%s</button>'
            '<div style="font-size: 17px; line-height: 22px; font-weight: 600; color: #FFFFFF">%s</div>') % (label, RING, bg, st, inner, label)


# ---------- 今天頁 A：按住下面的地瓜 ----------
A = header("起床喝完水之後", "讀一頁書")
A += soil(500, '<div style="display: flex; flex-direction: column; align-items: center; gap: 12px; padding-top: 20px">%s<div style="height: 8px"></div>%s</div>'
          % (growth(12), feed_button("按住餵牠")))
A += slime("taro", 240, "position: absolute; left: 75px; top: 322px", mouth=True, label="芋圓，幼體，看著地瓜")
A += page_dots(["#C9B7A6", "#FFFFFF", "#C9B7A6"])

# ---------- 今天頁 A 餵完 ----------
A2 = header("起床喝完水之後", "讀一頁書")
A2 += soil(500, '<div style="display: flex; flex-direction: column; align-items: center; gap: 12px; padding-top: 20px">%s<div style="height: 8px"></div>%s</div>'
           % (growth(13), feed_button("明天見", eaten=True, sunk=True)))
A2 += slime("taro", 240, "position: absolute; left: 75px; top: 322px", asleep=True, label="芋圓，幼體，吃飽睡著了")
A2 += '<div aria-hidden="true" style="position: absolute; left: 290px; top: 296px; font-size: 22px; line-height: 28px; font-weight: 700; color: %s">z<span style="font-size: 15px">z</span></div>' % PLUM
A2 += page_dots(["#C9B7A6", "#FFFFFF", "#C9B7A6"])

# ---------- 今天頁 B：按住牠本身 ----------
B = header("起床喝完水之後", "讀一頁書")
B += soil(560, '<div style="display: flex; flex-direction: column; align-items: center; gap: 20px; padding-top: 20px">%s<div style="font-size: 17px; line-height: 22px; font-weight: 600; color: #FFFFFF">按住牠</div></div>' % growth(12))
B += ('<svg aria-hidden="true" viewBox="0 0 300 300" style="position: absolute; left: 45px; top: 296px; width: 300px; height: 300px">'
      '<circle cx="150" cy="150" r="140" fill="none" stroke="#E5DCE0" stroke-width="8"/>'
      '<circle cx="150" cy="150" r="140" fill="none" stroke="%s" stroke-width="8" stroke-linecap="round" stroke-dasharray="528 880" transform="rotate(-90 150 150)"/></svg>') % PLUM
B += slime("taro", 230, "position: absolute; left: 80px; top: 394px", mouth=True, label="芋圓，幼體，正被按著")
B += potato("position: absolute; left: 270px; top: 318px; width: 64px; transform: rotate(-18deg)")
B += page_dots(["#C9B7A6", "#FFFFFF", "#C9B7A6"])

# ---------- 今天頁 C：把地瓜拖給牠 ----------
C = header("起床喝完水之後", "讀一頁書")
C += soil(500, '<div style="display: flex; flex-direction: column; align-items: center; gap: 12px; padding-top: 20px">%s<div style="height: 8px"></div>%s</div>'
          % (growth(12), feed_button("拖給牠")))
C += slime("taro", 240, "position: absolute; left: 75px; top: 322px", mouth=True, label="芋圓，幼體，張嘴等著")
C += ('<svg aria-hidden="true" viewBox="0 0 390 844" style="position: absolute; left: 0; top: 0; width: 390px; height: 844px; pointer-events: none">'
      '<path d="M276 636 C352 590 340 486 262 462" fill="none" stroke="#FFFFFF" stroke-width="4" stroke-linecap="round" stroke-dasharray="2 12"/>'
      '<path d="M276 450 L258 461 L273 476" fill="none" stroke="#FFFFFF" stroke-width="4" stroke-linecap="round" stroke-linejoin="round"/></svg>')
C += page_dots(["#C9B7A6", "#FFFFFF", "#C9B7A6"])

# ---------- 畢業頁 ----------
def chip(t):
    return '<div style="padding: 8px 12px; border-radius: 999px; background: #FFFFFF; font-size: 15px; line-height: 20px; color: %s">%s</div>' % (PLUM_STRONG, t)

G = ('<div style="padding: 64px 20px 0 20px; display: flex; flex-direction: column; gap: 8px">'
     '<div style="font-size: 15px; line-height: 20px; color: %s">讀一頁書・養了 71 天</div>'
     '<h1 style="margin: 0; font-size: 34px; line-height: 41px; font-weight: 700">芋圓長大了</h1></div>') % SUB
G += ('<div style="position: absolute; left: 20px; right: 20px; top: 178px; height: 330px; border-radius: 28px; overflow: hidden; background: %s">'
      '<div style="position: absolute; left: 0; right: 0; bottom: 0; height: 64px; background: %s"></div>%s%s%s%s</div>') % (
        SOFT, SOIL,
        flower_svg("position: absolute; left: 34px; bottom: 44px; width: 30px"),
        flower_svg("position: absolute; right: 40px; bottom: 50px; width: 26px"),
        flower_svg("position: absolute; right: 84px; bottom: 38px; width: 22px"),
        slime("taro", 220, "position: absolute; left: 65px; bottom: 44px", hat=True, label="芋圓，戴著草帽"))
G += ('<div style="position: absolute; left: 20px; right: 20px; top: 528px; display: flex; flex-direction: column; gap: 12px">'
      '<div style="font-size: 15px; line-height: 20px; color: %s">牠留給下一顆蛋的</div>'
      '<div style="display: flex; flex-wrap: wrap; gap: 8px">%s%s%s</div></div>') % (SUB, chip("月光色"), chip("花紋 3 朵"), chip("小芽"))
G += ('<div style="position: absolute; left: 20px; right: 20px; bottom: 48px; display: flex; flex-direction: column; gap: 8px">'
      '<button style="height: 52px; border: 0; border-radius: 16px; background: %s; color: #FFFFFF; font-size: 17px; font-weight: 600">送牠去農場</button>'
      '<button style="height: 48px; border: 0; background: transparent; color: %s; font-size: 17px; font-weight: 500">再養一陣子</button></div>') % (PLUM, PLUM_STRONG)

# ---------- 農場 ----------
def resident(kind, habit, since, ground, ask=False):
    dot = '<div role="img" aria-label="可以問" style="width: 10px; height: 10px; border-radius: 50%%; background: %s"></div>' % PLUM if ask else ""
    return ('<div style="display: flex; flex-direction: column; align-items: center; gap: 8px; min-width: 0">'
            '<div style="position: relative; width: 132px; height: 92px">'
            '<div style="position: absolute; left: 0; right: 0; bottom: 0; height: 34px; border-radius: 50%%; background: %s"></div>%s</div>'
            '<div style="display: flex; flex-direction: column; align-items: center; gap: 2px">'
            '<div style="display: flex; align-items: center; gap: 8px; font-size: 15px; line-height: 20px; font-weight: 600">%s%s</div>'
            '<div style="font-size: 13px; line-height: 18px; color: %s">%s</div>'
            '<div style="font-size: 13px; line-height: 18px; color: %s">%s</div></div></div>') % (
        ground, slime(kind, 92, "position: absolute; left: 20px; bottom: 14px"), SLIMES[kind]["name"], dot, SUB, habit, SUB, since)

F = ('<div style="padding: 64px 20px 0 20px; display: flex; align-items: center; justify-content: space-between">'
     '<h1 style="margin: 0; font-size: 34px; line-height: 41px; font-weight: 700">農場</h1>'
     '<button style="height: 44px; padding: 0 8px; border: 0; background: transparent; color: %s; font-size: 17px; font-weight: 500">家譜</button></div>') % PLUM_STRONG
F += ('<div style="position: absolute; left: 20px; right: 20px; top: 128px; display: flex; flex-direction: column; gap: 20px">'
      '<div style="display: flex; align-items: center; gap: 12px; padding: 12px 20px; border-radius: 20px; background: #FFFFFF">%s'
      '<div style="display: flex; flex-direction: column; gap: 2px; flex: 1; min-width: 0">'
      '<div style="font-size: 13px; line-height: 18px; color: %s">正在養</div>'
      '<div style="font-size: 17px; line-height: 22px; font-weight: 600">芋圓</div>'
      '<div style="font-size: 15px; line-height: 20px; color: %s">讀一頁書</div></div>'
      '<svg aria-hidden="true" viewBox="0 0 12 20" style="width: 8px; height: 14px; flex: none"><path d="M2 2 L10 10 L2 18" fill="none" stroke="#8E8E93" stroke-width="2.5" stroke-linecap="round" stroke-linejoin="round"/></svg></div>'
      '<div style="display: flex; flex-direction: column; gap: 20px; padding: 20px 12px; border-radius: 28px; background: %s">'
      '<div style="display: grid; grid-template-columns: repeat(2, minmax(0, 1fr)); gap: 20px 12px">%s%s%s%s</div>'
      '<div role="img" aria-label="花 7 朵" style="display: flex; justify-content: center; align-items: flex-end; gap: 8px; height: 26px">%s</div>'
      '</div>'
      '<button style="display: flex; align-items: center; justify-content: space-between; height: 52px; padding: 0 20px; border: 0; border-radius: 20px; background: #FFFFFF; font-size: 17px; text-align: left"><span>收起來的</span><span style="color: #66666D">2 個</span></button>'
      '</div>') % (
        slime("taro", 72), SUB, SUB, SOFT,
        resident("mint", "每天走路", "住了 4 個月", "#9DB58A"),
        resident("buding", "十一點前睡", "住了 2 個月", "#5B6388", ask=True),
        resident("honey", "喝一杯水", "住了 3 週", "#8FB2C4"),
        resident("diedou", "背五個單字", "剛搬來", "#6F8F76"),
        "".join(flower_svg("width: 18px; transform: translateY(%dpx) rotate(%ddeg)" % (dy, rot)) for dy, rot in [(-3, 12), (2, -18), (-1, 28), (3, 6), (-2, -24), (1, 18), (-3, -8)]))
F += page_dots([PLUM, "#C7C7CC", "#C7C7CC"])

files = {
    "Main.dc.html": ("今天頁 A：按住下面的地瓜", A),
    "TodayA-done.dc.html": ("今天頁 A：餵完之後", A2),
    "TodayB.dc.html": ("今天頁 B：按住牠本身", B),
    "TodayC.dc.html": ("今天頁 C：把地瓜拖給牠", C),
    "Graduate.dc.html": ("畢業頁", G),
    "Farm.dc.html": ("農場", F),
}
for name, (title, body) in files.items():
    with open(os.path.join(ROOT, name), "w", encoding="utf-8", newline="\n") as f:
        f.write(doc(title, body))

W, H, GAP = 390, 844, 80
row2 = 1800
boards = {
    "Main.dc.html": dict(x=0, y=0, w=W, h=H, title="A 按住下面的地瓜（建議）"),
    "TodayA-done.dc.html": dict(x=(W + GAP), y=0, w=W, h=H, title="A 餵完之後"),
    "TodayB.dc.html": dict(x=(W + GAP) * 2, y=0, w=W, h=H, title="B 按住牠本身"),
    "TodayC.dc.html": dict(x=(W + GAP) * 3, y=0, w=W, h=H, title="C 把地瓜拖給牠"),
    "Graduate.dc.html": dict(x=0, y=row2, w=W, h=H, title="畢業頁"),
    "Farm.dc.html": dict(x=(W + GAP), y=row2, w=W, h=H, title="農場（今天頁往左滑）"),
}
notes = {
    "t1": dict(x=0, y=-300, text="今天頁：三種餵法", kind="title1", maxW=W * 4 + GAP * 3),
    "t2": dict(x=0, y=row2 - 300, text="畢業頁與農場", kind="title1", maxW=W * 2 + GAP),
    "sA": dict(x=0, y=H + 40, w=W, text="A（建議）\n地瓜在大拇指搆得到的地方，按住它越烤越黃，按滿飛進牠嘴裡。\n現在的按住手感、三段震動、烤黃特效都留得住。牠身上還能捏一捏。", fill="green"),
    "sA2": dict(x=(W + GAP), y=H + 40, w=W, text="餵完\n牠閉眼打盹，腳下多亮一格，按鈕沉下去變「明天見」。\n沒餵的日子牠照樣站著，不餓不瘦。", fill="gray"),
    "sB": dict(x=(W + GAP) * 2, y=H + 40, w=W, text="B\n畫面最乾淨，整頁只有牠。\n缺點：跟捏一捏是同一個手勢，捏一捏要拿掉或搬去農場。手指會蓋住牠，看不到牠吃。", fill="orange"),
    "sC": dict(x=(W + GAP) * 3, y=H + 40, w=W, text="C\n最像真的在餵。\n缺點：要拖一段路，單手不好做；跟左右滑換頁搶手勢，容易滑到農場去。", fill="orange"),
    "sG": dict(x=(W + GAP) * 2, y=row2, w=W, text="畢業頁\n三個訊號到了，app 問「牠長大了嗎」，你說是，就到這一頁。\n取代原本的往上拔地瓜。「再養一陣子」等於原本的「還沒」。", fill="gray"),
    "sF": dict(x=(W + GAP) * 2, y=row2 + 420, w=W, text="農場\n原本的竹籃（全部習慣）收進這裡。上面是正在養的，下面是畢業的。\n名字旁的小圓點是這個月可以問牠「還在嗎」。最下面那排花是你停了又回來的次數。\n三頁變成 農場｜今天｜紀錄，設定收到右上角。", fill="gray"),
}
canvas = {
    "v": 3,
    "createdOnFiles": {"v": 1, "at": "2026-12-22T00:00:00Z"},
    "title": "薯記：史萊姆為主，今天頁、畢業頁、農場",
    "launch": {"view": "canvas"},
    "pages": [],
    "boards": boards,
    "order": list(boards.keys()),
    "notes": notes,
    "designSystems": [],
}
with open(os.path.join(ROOT, "canvas.json"), "w", encoding="utf-8", newline="\n") as f:
    json.dump(canvas, f, ensure_ascii=False, indent=1)
print("ok", ROOT)

# ---------- 本機預覽（自己檢查用） ----------
if len(sys.argv) > 1:
    out = sys.argv[1]
    os.makedirs(out, exist_ok=True)
    frames = ""
    for name, (title, body) in files.items():
        for k, s in SLIMES.items():
            import base64; body = body.replace(s["url"], "data:image/png;base64," + base64.b64encode(open("E:/習慣地瓜/shuji/Shuji/Assets.xcassets/Slime-%s.imageset/%s.png" % (k, k), "rb").read()).decode())
        frames += '<div style="flex: none; width: 390px; height: 844px; position: relative; overflow: hidden; background: #F5F5F7; color: %s; font-family: %s">%s</div>' % (INK, FONT, body)
    with open(os.path.join(out, "preview.html"), "w", encoding="utf-8", newline="\n") as f:
        f.write('<!doctype html><html lang="zh-Hant"><head><meta charset="utf-8"><title>preview</title><style>body{margin:0;background:#ddd}button{font:inherit;color:inherit}</style></head><body><div style="display:flex;gap:20px;padding:20px;width:max-content">%s</div></body></html>' % frames)
    print("preview", out)
