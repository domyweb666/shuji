import sys
from PIL import Image, ImageDraw, ImageFilter
body_path, out = sys.argv[1], sys.argv[2]
S=2; N=1024*S
# 墨藍底，上亮下暗（多米 2026-12-28 從六版選 C；2026-12-28 多米嫌太黯淡，底、芽、身體都調亮調飽和）
bg=Image.new("RGB",(N,N))
top=(0x24,0x30,0x44); bot=(0x12,0x18,0x26)
px=bg.load()
for y in range(N):
    t=y/(N-1); c=tuple(int(top[i]+(bot[i]-top[i])*t) for i in range(3))
    for x in range(N): px[x,y]=c
bg=bg.convert("RGBA")
d=ImageDraw.Draw(bg)
# 芽：鮮一點的綠
stem=(0x5E,0xA2,0x4C,255); l1=(0x92,0xD0,0x62,255); l2=(0x6C,0xB4,0x4E,255)
cx=512*S
d.rounded_rectangle([cx-17*S,185*S,cx+17*S,340*S],radius=17*S,fill=stem)
from PIL import ImageChops, ImageEnhance
def leaf(box,col,rot,pivot):
    x0,y0,x1,y1=box; w=x1-x0; h=y1-y0; R=(w*w/4+h*h)/(2*h)
    a=Image.new("L",(N,N),0); ImageDraw.Draw(a).ellipse([(x0+x1)/2-R,y0,(x0+x1)/2+R,y0+2*R],fill=255)
    b2=Image.new("L",(N,N),0); ImageDraw.Draw(b2).ellipse([(x0+x1)/2-R,y1-2*R,(x0+x1)/2+R,y1],fill=255)
    m=ImageChops.multiply(a,b2)
    L=Image.new("RGBA",(N,N),col); L.putalpha(m)
    return L.rotate(rot,center=pivot,resample=Image.BICUBIC)
bg.alpha_composite(leaf([cx-240*S,80*S,cx,240*S],l1,-16,(cx,205*S)))
bg.alpha_composite(leaf([cx,65*S,cx+265*S,235*S],l2,18,(cx,205*S)))
# 身體：現有的翠玉身體圖放大，超出邊
b=Image.open(body_path).convert("RGBA")
w=int(1330*S); h=int(b.height*w/b.width)
b=b.resize((w,h),Image.LANCZOS)
al=b.getchannel("A"); rgb=ImageEnhance.Brightness(ImageEnhance.Color(b.convert("RGB")).enhance(2.3)).enhance(1.16); b=rgb.convert("RGBA"); b.putalpha(al)
bg.alpha_composite(b,(int((N-w)/2+30*S),int(250*S)))
# 圖下緣不夠長就用身體色補滿
d=ImageDraw.Draw(bg)
# 眼睛：小、單一亮點
ink=(0x14,0x16,0x1C,255)
for ex in (352,672):
    d.ellipse([(ex-46)*S,(610-58)*S,(ex+46)*S,(610+58)*S],fill=ink)
    d.ellipse([(ex-24)*S,(610-38)*S,(ex-2)*S,(610-16)*S],fill=(255,255,255,235))
bg.convert("RGB").resize((1024,1024),Image.LANCZOS).save(out)
