# 拍捏捏史萊姆十隻的透明底身體（不含眼睛），輸出 PNG 與眼睛位置。只讀對方專案，不改任何檔。
# 2026-12-27 起不畫腮紅（原本這裡有呼叫 drawBlush）。拍出來是鮮豔的原色，要再過 tools/slime/calm.py 降彩；
# 用這支重拍的圖沒有腮紅，calm.py 的 BLUSH_AT 要清空，不然會多扣一次。
import sys, os, json, threading, functools, http.server, socketserver, base64, io
sys.stdout.reconfigure(encoding='utf-8')
import numpy as np
from PIL import Image
WEB, OUT = sys.argv[1], sys.argv[2]
class Q(http.server.SimpleHTTPRequestHandler):
    def log_message(self, *a): pass
class SV(socketserver.ThreadingTCPServer):
    allow_reuse_address = True; daemon_threads = True
JS = r"""
(id) => {
  const seeded=(s)=>{let a=s>>>0;return()=>{a=(a+0x6D2B79F5)>>>0;let q=a;q=Math.imul(q^(q>>>15),q|1);q^=q+Math.imul(q^(q>>>7),q|61);return((q^(q>>>14))>>>0)/4294967296}};
  Math.random=seeded(5000);
  const k=SLIMES.findIndex(s=>s.id===id); chooseSlime(k,false,false);
  for(let i=0;i<240;i++)update(1/60);
  const css=getComputedStyle(document.documentElement),col=n=>css.getPropertyValue(n).trim();
  const P=boundaryPts();
  const shot=(bg)=>{ctx.setTransform(1,0,0,1,0,0);ctx.globalAlpha=1;ctx.fillStyle=bg;ctx.fillRect(0,0,cv.width,cv.height);
    const v=viewV();ctx.setTransform(DPR*CAM.z,0,0,DPR*CAM.z,DPR*(v.x-CAM.z*CAM.x),DPR*(v.y-CAM.z*CAM.y));
    if(!jelReady())return null;
    jelRender(P,ctx.getTransform(),col);ctx.save();ctx.setTransform(1,0,0,1,0,0);ctx.drawImage(JEL.c,0,0);ctx.restore();
    const inBody=()=>{drawBubbles(P);drawFx(P)};if(SKIN.used)skinLayer(inBody);else inBody();
    return cv.toDataURL('image/png')};
  if(!EYE.pose)eyePose(1/60);
  const v=viewV(),S=(x,y)=>[DPR*((x-CAM.x)*CAM.z+v.x),DPR*((y-CAM.y)*CAM.z+v.y)];
  const z=EYE.pose,o=P.map(p=>S(p[0],p[1]));
  return {white:shot('#ffffff'),black:shot('#000000'),eyes:[S(z[0],z[1]),S(z[2],z[3])],R:R*CAM.z*DPR,eyeSize:mat.eyeSize||1,
    box:[Math.min(...o.map(p=>p[0])),Math.min(...o.map(p=>p[1])),Math.max(...o.map(p=>p[0])),Math.max(...o.map(p=>p[1]))],ink:col('--eye'),name:SLIMES[SLIME].name};
}
"""
def img(u): return np.asarray(Image.open(io.BytesIO(base64.b64decode(u.split(',',1)[1]))).convert('RGB')).astype(float)
srv = SV(('127.0.0.1', 8991), functools.partial(Q, directory=WEB)); threading.Thread(target=srv.serve_forever, daemon=True).start()
from playwright.sync_api import sync_playwright
meta = {}
with sync_playwright() as p:
    b = p.chromium.launch(executable_path='C:/Program Files/Google/Chrome/Application/chrome.exe', headless=True, args=['--mute-audio'])
    try:
        pg = b.new_context(viewport={'width':393,'height':852}, device_scale_factor=4).new_page()
        pg.on('pageerror', lambda e: print('ERR', str(e)[:200]))
        pg.goto('http://127.0.0.1:8991/index.html?all=1', wait_until='load'); pg.wait_for_timeout(2500)
        ids = pg.evaluate('SLIMES.map(s=>s.id)'); print(ids)
        for i in ids:
            r = pg.evaluate(JS, i)
            w, k = img(r['white']), img(r['black'])
            a = np.clip(1 - (w - k).mean(axis=2) / 255, 0, 1)
            rgb = np.where(a[..., None] > .004, k / np.maximum(a[..., None], .004), 0)
            im = np.dstack([np.clip(rgb, 0, 255), a * 255]).round().astype('uint8')
            x0, y0, x1, y1 = r['box']; pad = 12
            c = (int(x0)-pad, int(y0)-pad, int(x1)+pad, int(y1)+pad)
            out = Image.fromarray(im, 'RGBA').crop(c); out.save(f'{OUT}/{i}.png')
            W, H = out.size
            meta[i] = dict(name=r['name'], w=W, h=H, R=r['R'], eyeSize=r['eyeSize'], ink=r['ink'], eyes=[[(e[0]-c[0])/W, (e[1]-c[1])/H] for e in r['eyes']], body=[(x0-c[0])/W,(y0-c[1])/H,(x1-c[0])/W,(y1-c[1])/H])
            print(i, meta[i])
    finally:
        b.close(); srv.shutdown()
json.dump(meta, open(f'{OUT}/meta.json','w',encoding='utf-8'), ensure_ascii=False, indent=1)
# 對照表：奶油底與深底
t = Image.new('RGB', (5*300, 4*280), '#F5F5F7')
for n, i in enumerate(meta):
    im = Image.open(f'{OUT}/{i}.png'); im.thumbnail((280, 260))
    for q in (0, 1):
        bg = Image.new('RGB', (300, 280), '#F5F5F7' if q == 0 else '#1C1C1E'); bg.paste(im, ((300-im.width)//2, (280-im.height)//2), im)
        t.paste(bg, ((n % 5)*300, (n//5 + 2*q)*280))
t.save(f'{OUT}/sheet.png')
