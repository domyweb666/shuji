# -*- coding: utf-8 -*-
# 「不無聊」五樣的畫板：牠會講話、不在時做了事、每 5 顆學新動作、取名字、小工具。
# 用法：python gen_fun.py [預覽輸出資料夾]。會先跑 gen_canvas（前六張），再加第三排。
import json, os, sys, base64

_argv = sys.argv
sys.argv = [_argv[0]]
import gen_canvas as g
sys.argv = _argv

INK, SUB, PLUM, PLUM_STRONG, SOFT = g.INK, g.SUB, g.PLUM, g.PLUM_STRONG, g.SOFT
SOIL, SOIL_DEEP, RING, LOOSE = g.SOIL, g.SOIL_DEEP, g.RING, g.LOOSE
DOTS = ["#C9B7A6", "#FFFFFF", "#C9B7A6"]


def bubble(text, left, top, width, tail=120):
    return ('<div style="position: absolute; left: %dpx; top: %dpx; width: %dpx; box-sizing: border-box; padding: 12px 20px; border-radius: 20px; background: #FFFFFF; font-size: 17px; line-height: 24px; color: %s; box-shadow: 0 2px 10px rgba(0,0,0,0.08)">%s'
            '<div aria-hidden="true" style="position: absolute; left: %dpx; bottom: -8px; width: 18px; height: 18px; background: #FFFFFF; transform: rotate(45deg); border-radius: 3px"></div></div>') % (left, top, width, INK, text, tail)


def growth5(filled, total=20):
    ds = ""
    for i in range(total):
        big = (i + 1) % 5 == 0
        size = 13 if big else 9
        col = "#FFFFFF" if i < filled else RING
        ring = "box-shadow: 0 0 0 2px %s;" % LOOSE if big and i >= filled else ""
        ds += '<div style="width: %dpx; height: %dpx; border-radius: 50%%; background: %s; %s"></div>' % (size, size, col, ring)
    return '<div role="img" aria-label="長大進度 %d／%d，每 5 顆一個大點" style="display: flex; justify-content: center; align-items: center; gap: 5px">%s</div>' % (filled, total, ds)


def stage(dots_html, button_html):
    return g.soil(500, '<div style="display: flex; flex-direction: column; align-items: center; gap: 12px; padding-top: 20px">%s<div style="height: 8px"></div>%s</div>' % (dots_html, button_html))


def zz(left=290, top=296):
    return '<div aria-hidden="true" style="position: absolute; left: %dpx; top: %dpx; font-size: 22px; line-height: 28px; font-weight: 700; color: %s">z<span style="font-size: 15px">z</span></div>' % (left, top, PLUM)


# ---------- 1 牠會講話 ----------
T = g.header("起床喝完水之後", "讀一頁書")
T += stage(g.growth(13), g.feed_button("明天見", eaten=True, sunk=True))
T += g.slime("taro", 240, "position: absolute; left: 75px; top: 322px", asleep=True, label="芋圓，吃飽了")
T += bubble("今天這顆烤得剛好。", 96, 232, 198, tail=92)
T += g.page_dots(DOTS)

# ---------- 2 你不在的時候 ----------
AW = g.header("起床喝完水之後", "讀一頁書")
AW += stage(g.growth(12), g.feed_button("按住餵牠"))
AW += ('<svg aria-hidden="true" viewBox="0 0 120 40" style="position: absolute; left: 22px; top: 500px; width: 84px"><ellipse cx="60" cy="18" rx="50" ry="14" fill="%s"/><ellipse cx="60" cy="16" rx="36" ry="8" fill="#5E3D22"/>'
       '<circle cx="12" cy="10" r="5" fill="%s"/><circle cx="106" cy="12" r="4" fill="%s"/><circle cx="96" cy="4" r="3" fill="%s"/></svg>') % (RING, SOIL, SOIL, SOIL)
AW += '<svg aria-hidden="true" viewBox="0 0 40 30" style="position: absolute; left: 322px; top: 492px; width: 34px"><path d="M4 22 C2 10 14 2 24 4 C36 6 40 18 34 24 C26 30 8 30 4 22 Z" fill="#B9B4C4"/><path d="M12 12 C16 8 22 7 26 9" fill="none" stroke="#FFFFFF" stroke-width="3" stroke-linecap="round"/></svg>'
AW += g.slime("taro", 240, "position: absolute; left: 75px; top: 322px", mouth=True, label="芋圓，身上沾了土")
AW += '<div aria-hidden="true" style="position: absolute; left: 118px; top: 438px; width: 16px; height: 10px; border-radius: 50%%; background: %s; opacity: 0.8"></div><div aria-hidden="true" style="position: absolute; left: 252px; top: 452px; width: 12px; height: 8px; border-radius: 50%%; background: %s; opacity: 0.8"></div>' % (SOIL_DEEP, SOIL_DEEP)
AW += ('<div style="position: absolute; left: 20px; right: 20px; top: 240px; display: flex; justify-content: center">'
       '<div style="padding: 8px 20px; border-radius: 999px; background: #FFFFFF; font-size: 15px; line-height: 20px; color: %s">你不在的時候，牠挖了一個洞。</div></div>') % SUB
AW += g.page_dots(DOTS)

# ---------- 3 學會新動作 ----------
L = g.header("起床喝完水之後", "讀一頁書")
L += stage(growth5(15), g.feed_button("明天見", eaten=True, sunk=True))
L += ('<svg aria-hidden="true" viewBox="0 0 390 300" style="position: absolute; left: 0; top: 290px; width: 390px; height: 300px">'
      '<path d="M70 250 C40 200 60 120 130 96" fill="none" stroke="%s" stroke-width="4" stroke-linecap="round" stroke-dasharray="2 12"/>'
      '<path d="M320 250 C350 200 330 120 262 96" fill="none" stroke="%s" stroke-width="4" stroke-linecap="round" stroke-dasharray="2 12"/></svg>') % (PLUM, PLUM)
L += g.slime("taro", 220, "position: absolute; left: 85px; top: 318px; transform: rotate(160deg)", label="芋圓，滾了一圈肚子朝上")
L += ('<div style="position: absolute; left: 20px; right: 20px; top: 196px; display: flex; flex-direction: column; align-items: center; gap: 8px; padding: 12px 20px; border-radius: 20px; background: #FFFFFF; box-shadow: 0 2px 10px rgba(0,0,0,0.08)">'
      '<div style="font-size: 13px; line-height: 18px; color: %s">第 15 顆</div>'
      '<div style="font-size: 20px; line-height: 25px; font-weight: 700">芋圓學會打滾了</div>'
      '<div style="font-size: 15px; line-height: 20px; color: %s">捏牠的時候，牠會滾給你看。</div></div>') % (SUB, SUB)
L += g.page_dots(DOTS)

# ---------- 4 點牠的卡：會的動作 ----------
def bar(label, value, part):
    return ('<div style="display: flex; flex-direction: column; gap: 8px"><div style="display: flex; justify-content: space-between; font-size: 17px; line-height: 22px"><span>%s</span><span style="color: %s">%s</span></div>'
            '<div style="height: 10px; border-radius: 5px; background: %s"><div style="width: %d%%; height: 10px; border-radius: 5px; background: %s"></div></div></div>') % (label, SUB, value, SOFT, part, PLUM)


def move(t, on=True):
    if on:
        return '<div style="padding: 8px 12px; border-radius: 999px; background: %s; font-size: 15px; line-height: 20px; color: %s">%s</div>' % (SOFT, PLUM_STRONG, t)
    return '<div style="padding: 7px 12px; border-radius: 999px; border: 1px dashed #C7C7CC; font-size: 15px; line-height: 20px; color: %s">%s</div>' % (SUB, t)


CD = g.header("起床喝完水之後", "讀一頁書")
CD += stage(growth5(15), g.feed_button("明天見", eaten=True, sunk=True))
CD += g.slime("taro", 240, "position: absolute; left: 75px; top: 322px", asleep=True)
CD += '<div aria-hidden="true" style="position: absolute; inset: 0; background: rgba(0,0,0,0.28)"></div>'
CD += ('<div style="position: absolute; left: 8px; right: 8px; bottom: 8px; padding: 20px; border-radius: 32px; background: #F5F5F7; display: flex; flex-direction: column; gap: 20px">'
       '<div style="display: flex; align-items: flex-start; justify-content: space-between; gap: 12px">'
       '<div style="display: flex; flex-direction: column; gap: 4px"><div style="font-size: 22px; line-height: 28px; font-weight: 700">阿圓</div>'
       '<div style="font-size: 15px; line-height: 20px; color: %s">芋圓・讀一頁書</div></div>'
       '<button style="height: 44px; padding: 0 12px; border: 0; border-radius: 999px; background: #FFFFFF; color: %s; font-size: 15px; font-weight: 600">改名字</button></div>'
       '<div style="padding: 20px; border-radius: 20px; background: #FFFFFF; display: flex; flex-direction: column; gap: 20px">%s%s</div>'
       '<div style="display: flex; flex-direction: column; gap: 12px"><div style="font-size: 15px; line-height: 20px; color: %s">牠會的</div>'
       '<div style="display: flex; flex-wrap: wrap; gap: 8px">%s%s%s%s</div></div>'
       '<button style="height: 52px; border: 0; border-radius: 16px; background: #EFECE4; font-size: 17px; font-weight: 600">看家譜</button></div>') % (
          SUB, PLUM_STRONG, bar("長大", "吃了 15 顆", 33), bar("變自動", "還要提醒自己", 30), SUB,
          move("吐泡泡"), move("變扁"), move("打滾"), move("再 5 顆學下一個", on=False))

# ---------- 5 取名字 ----------
N = g.header("起床喝完水之後", "讀一頁書")
N += stage(g.growth(1), g.feed_button("明天見", eaten=True, sunk=True))
N += g.slime("taro", 240, "position: absolute; left: 75px; top: 322px", label="芋圓，剛孵出來")
N += '<div aria-hidden="true" style="position: absolute; inset: 0; background: rgba(0,0,0,0.28)"></div>'
N += ('<div style="position: absolute; left: 8px; right: 8px; bottom: 8px; padding: 20px; border-radius: 32px; background: #F5F5F7; display: flex; flex-direction: column; gap: 20px">'
      '<div style="display: flex; justify-content: center; padding-top: 8px">%s</div>'
      '<div style="display: flex; flex-direction: column; gap: 8px; text-align: center"><div style="font-size: 22px; line-height: 28px; font-weight: 700">牠孵出來了，是一隻芋圓</div>'
      '<div style="font-size: 15px; line-height: 20px; color: %s">要叫牠什麼？之後隨時可以改。</div></div>'
      '<label style="display: flex; flex-direction: column; gap: 8px"><span style="font-size: 13px; line-height: 18px; color: %s">名字</span>'
      '<div style="height: 52px; box-sizing: border-box; padding: 0 20px; border-radius: 16px; background: #FFFFFF; border: 2px solid %s; display: flex; align-items: center; font-size: 17px">阿圓<span aria-hidden="true" style="width: 2px; height: 22px; margin-left: 2px; background: %s"></span></div></label>'
      '<div style="display: flex; flex-direction: column; gap: 8px">'
      '<button style="height: 52px; border: 0; border-radius: 16px; background: %s; color: #FFFFFF; font-size: 17px; font-weight: 600">就叫阿圓</button>'
      '<button style="height: 48px; border: 0; background: transparent; color: %s; font-size: 17px; font-weight: 500">先叫芋圓就好</button></div></div>') % (
          g.slime("taro", 120), SUB, SUB, PLUM, PLUM, PLUM, PLUM_STRONG)

# ---------- 6 小工具 ----------
def widget(w, kind, asleep, line1, line2, wide=False):
    sl = g.slime(kind, 96 if not wide else 110, asleep=asleep, mouth=not asleep)
    z = '<div aria-hidden="true" style="position: absolute; right: 14px; top: 10px; font-size: 17px; font-weight: 700; color: %s">z<span style="font-size: 12px">z</span></div>' % PLUM if asleep else ""
    if wide:
        inner = ('<div style="display: flex; align-items: center; gap: 20px; height: 100%%; padding: 0 20px">%s'
                 '<div style="display: flex; flex-direction: column; gap: 4px; min-width: 0"><div style="font-size: 13px; line-height: 18px; color: %s">%s</div>'
                 '<div style="font-size: 17px; line-height: 22px; font-weight: 600">%s</div></div></div>') % (sl, SUB, line1, line2)
    else:
        inner = ('<div style="display: flex; flex-direction: column; align-items: center; justify-content: center; gap: 8px; height: 100%%">%s'
                 '<div style="display: flex; flex-direction: column; align-items: center; gap: 2px"><div style="font-size: 15px; line-height: 20px; font-weight: 600">%s</div>'
                 '<div style="font-size: 12px; line-height: 16px; color: %s">%s</div></div></div>') % (sl, line1, SUB, line2)
    return '<div style="position: relative; width: %dpx; height: 170px; border-radius: 26px; background: #FFFFFF; box-shadow: 0 4px 16px rgba(0,0,0,0.10); overflow: hidden">%s%s</div>' % (w, z, inner)


WG = ('<div style="position: absolute; inset: 0; background: linear-gradient(180deg, #D9C7D0 0%%, #B9A1AE 100%%)"></div>'
      '<div style="position: absolute; left: 16px; right: 16px; top: 72px; display: flex; flex-direction: column; gap: 20px">'
      '<div style="font-size: 13px; line-height: 18px; color: #FFFFFF; font-weight: 600">還沒餵</div>'
      '<div style="display: flex; gap: 18px">%s%s</div>'
      '<div style="font-size: 13px; line-height: 18px; color: #FFFFFF; font-weight: 600">餵過了</div>'
      '<div style="display: flex; gap: 18px">%s%s</div>'
      '<div style="font-size: 13px; line-height: 18px; color: #FFFFFF; font-weight: 600">長的那種</div>'
      '%s</div>') % (
        widget(170, "taro", False, "阿圓在等你", "讀一頁書"),
        widget(170, "mint", False, "薄荷在等你", "每天走路"),
        widget(170, "taro", True, "阿圓吃飽了", "第 15 顆"),
        widget(170, "mint", True, "薄荷吃飽了", "第 32 顆"),
        widget(358, "taro", False, "起床喝完水之後", "讀一頁書", wide=True))

files = {
    "Fun-Talk.dc.html": ("牠會講話", T),
    "Fun-Away.dc.html": ("你不在的時候", AW),
    "Fun-Learn.dc.html": ("學會新動作", L),
    "Fun-Card.dc.html": ("點牠的卡：牠會的", CD),
    "Fun-Name.dc.html": ("取名字", N),
    "Fun-Widget.dc.html": ("主畫面小工具", WG),
}
for name, (title, body) in files.items():
    with open(os.path.join(g.ROOT, name), "w", encoding="utf-8", newline="\n") as f:
        f.write(g.doc(title, body))

W, H, GAP = 390, 844, 80
row3 = 3900
titles = ["1 餵完牠講一句", "2 你不在的時候牠做了事", "3 每 5 顆學會一個新動作", "3 點牠的卡多一排「牠會的」", "4 孵出來的時候取名字", "5 主畫面小工具"]
cj = json.load(open(os.path.join(g.ROOT, "canvas.json"), encoding="utf-8"))
for i, (name, t) in enumerate(zip(files.keys(), titles)):
    cj["boards"][name] = dict(x=(W + GAP) * i, y=row3, w=W, h=H, title=t)
cj["order"] = list(cj["boards"].keys())
note_text = [
    "餵完牠講一句\n十隻個性不同：芋圓慢吞吞，汽水很吵，仙草話少。\n講什麼看當天：平常、星期一、隔了幾天才來、剛學會新動作、快要長大。\n例：「今天這顆烤得剛好。」「你來了。我在。」「星期一也有地瓜。」\n沒餵的日子牠不講話，也不會抱怨。",
    "你不在的時候\n隔一天以上再打開，牠身邊會多一點東西：一個洞、一顆石頭、身上沾了土、頭上一片葉子。\n上面一行小字講牠做了什麼，餵完就收掉。\n沒來不會少東西，只是來了會看到。每天都來的人大約三四天看到一次。",
    "每 5 顆學會一個\n腳下的小點每第 5 顆是大的，餵到那一顆就學會一個動作。\n5 吐泡泡、10 變扁、15 打滾、20 長成少年、25 彈高、30 轉圈、35 裝睡、40 頂東西、45 長成成體。\n學會之後，捏牠或牠自己閒著的時候會做。\n二十幾天才變一次體型，變成五天就有一件新的事。",
    "牠會的\n點牠彈出來的卡，多一排牠學會的動作，最後一顆虛線的寫還差幾顆。\n名字在最上面，旁邊可以改。",
    "取名字\n第一顆餵完、牠孵出來的那一刻問。可以不取，就用牠原本的名字（芋圓）。\n取了之後今天頁、卡片、農場、小工具、牠講話時都用這個名字。",
    "小工具\n還沒餵：牠醒著，寫「阿圓在等你」。餵過了：牠睡著，寫第幾顆。\n不寫連續幾天，也不寫「你今天還沒做」這種催的話。\n同時養兩個可以各放一個。點了進 app；餵還是要進去按住。",
]
fills = ["green", "green", "green", "gray", "green", "green"]
cj["notes"]["t3"] = dict(x=0, y=row3 - 300, text="讓它不無聊：五樣", kind="title1", maxW=W * 6 + GAP * 5)
for i, (t, f) in enumerate(zip(note_text, fills)):
    cj["notes"]["sFun%d" % i] = dict(x=(W + GAP) * i, y=row3 + H + 40, w=W, text=t, fill=f)
cj["title"] = "薯記：史萊姆為主，今天頁、畢業頁、農場、不無聊五樣"
with open(os.path.join(g.ROOT, "canvas.json"), "w", encoding="utf-8", newline="\n") as f:
    json.dump(cj, f, ensure_ascii=False, indent=1)
print("fun ok")

if len(sys.argv) > 1:
    out = sys.argv[1]
    os.makedirs(out, exist_ok=True)
    frames = ""
    for name, (title, body) in files.items():
        for k, s in g.SLIMES.items():
            body = body.replace(s["url"], "data:image/png;base64," + base64.b64encode(open("E:/習慣地瓜/shuji/Shuji/Assets.xcassets/Slime-%s.imageset/%s.png" % (k, k), "rb").read()).decode())
        frames += '<div style="flex: none; width: 390px; height: 844px; position: relative; overflow: hidden; background: #F5F5F7; color: %s; font-family: %s">%s</div>' % (INK, g.FONT, body)
    with open(os.path.join(out, "preview-fun.html"), "w", encoding="utf-8", newline="\n") as f:
        f.write('<!doctype html><html lang="zh-Hant"><head><meta charset="utf-8"><title>preview</title><style>body{margin:0;background:#ddd}button{font:inherit;color:inherit}</style></head><body><div style="display:flex;gap:20px;padding:20px;width:max-content">%s</div></body></html>' % frames)
    print("preview", out)
