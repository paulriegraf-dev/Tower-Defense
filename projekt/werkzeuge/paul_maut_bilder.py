# Erzeugt die Maut-Bilder ohne gemalte Schranke (paul_maut*_rumpf.png) und die bewegliche Schranke (paul_maut_schranke.png).
# Aufruf: python werkzeuge/paul_maut_bilder.py <Repo> <Ausgabeordner>
import sys, math
from PIL import Image
R = sys.argv[1]  # repo
O = sys.argv[2]  # ausgabe
# Arme je Stufe: (Ende außen, Drehpunkt, halbe Breite)
ARME = {
  "paul_maut":   [((3,35),(30,44),3.6)],
  "paul_maut_2": [((3,35),(29,44),3.6), ((62,38),(44,45),3.6)],
  "paul_maut_3": [((3,40),(26,48),3.8)],
}
def abstand(p,a,b):
    ax,ay=a; bx,by=b; px,py=p
    dx,dy=bx-ax,by-ay; t=max(0,min(1,((px-ax)*dx+(py-ay)*dy)/(dx*dx+dy*dy)))
    return math.hypot(px-(ax+t*dx),py-(ay+t*dy))
def arm_farbe(c, gold):
    r,g,b,a=c
    if a<128: return False
    if r>g+45 and r>b+35: return True                # rot bis orange
    if r+g+b>540: return True                          # weiß/hellgrau
    if r>180 and g>120 and b<140: return gold          # beige/orange/gold
    if r+g+b<95: return True                           # Umriss
    if abs(r-g)<20 and abs(g-b)<20 and r>120: return True  # grau
    return False
for name, arme in ARME.items():
    im=Image.open(f"{R}/assets/neu/gebaeude/{name}.png").convert("RGBA")
    px=im.load(); W,H=im.size
    maske=set(); band=set()
    for y in range(H):
        for x in range(W):
            for (a,b,hw) in arme:
                if abstand((x,y),a,b)<=hw+0.6 and math.hypot(x-b[0],y-b[1])>2.3:
                    band.add((x,y))
                    if arm_farbe(px[x,y], True):
                        maske.add((x,y))
    def koerper(x,y):
        o=any((x,y-d) not in band and y-d>=0 and px[x,y-d][3]>128 for d in range(1,10))
        u=any((x,y+d) not in band and y+d<H and px[x,y+d][3]>128 for d in range(1,10))
        return o and u
    for (x,y) in list(band):
        if not koerper(x,y):
            maske.add((x,y))
    out=im.copy(); po=out.load()
    for (x,y) in sorted(maske):
        oben=None; unten=None
        for d in range(1,9):
            if oben is None and y-d>=0 and (x,y-d) not in maske and px[x,y-d][3]>128: oben=(d,px[x,y-d])
            if unten is None and y+d<H and (x,y+d) not in maske and px[x,y+d][3]>128: unten=(d,px[x,y+d])
        if oben and unten:
            po[x,y]=oben[1] if oben[0]<=unten[0] else unten[1]
        else:
            po[x,y]=(0,0,0,0)
    out.save(f"{O}/{name}_rumpf.png")
    print(name, len(maske))

# ---- Schranke
O=sys.argv[2]
UMRISS=(0x15,0x05,0x20,255)
STUFEN=[  # Drehpunkt, Länge, Farben (Streifen a, b), Nabe
  ((30,44),27,[(0xc8,0x32,0x2e),(0xe5,0xe8,0xe7)],[(0x7a,0x54,0x18),(0xc9,0x95,0x2e),(0xff,0xd6,0x6b)]),
  ((29,44),27,[(0xc8,0x32,0x2e),(0xe5,0xe8,0xe7)],[(0x7a,0x54,0x18),(0xc9,0x95,0x2e),(0xff,0xd6,0x6b)]),
  ((28,49),28,[(0xc8,0x32,0x2e),(0xff,0xd6,0x6b)],[(0x7a,0x54,0x18),(0xc9,0x95,0x2e),(0xff,0xd6,0x6b)]),
]
WINKEL=[18,40,62,84]   # Grad über der Waagerechten (0 = zu, 3 = offen)
bogen=Image.new("RGBA",(64*4,64*3),(0,0,0,0))
for s,(p,L,farben,nabe) in enumerate(STUFEN):
    for f,w in enumerate(WINKEL):
        im=Image.new("RGBA",(64,64),(0,0,0,0)); px=im.load()
        d=(-math.cos(math.radians(w)),-math.sin(math.radians(w)))
        for y in range(64):
            for x in range(64):
                vx,vy=x+0.5-p[0]-0.5,y+0.5-p[1]-0.5
                t=vx*d[0]+vy*d[1]
                q=abs(vx*d[1]-vy*d[0])
                if t<-1 or t>L+1.2: continue
                if q<=1.25 and 0<=t<=L:
                    c=farben[int(t//4)%2]
                    if q>0.6 and (vx*d[1]-vy*d[0])<0: c=tuple(int(v*0.72) for v in c)  # Unterseite dunkler
                    px[x,y]=c+(255,)
                elif q<=2.25:
                    px[x,y]=UMRISS
        # Nabe
        for y in range(p[1]-3,p[1]+4):
            for x in range(p[0]-3,p[0]+4):
                r=math.hypot(x-p[0],y-p[1])
                if r<=1.3: px[x,y]=nabe[2]+(255,) if (x<=p[0] and y<=p[1]) else nabe[1]+(255,)
                elif r<=2.2: px[x,y]=nabe[0]+(255,)
                elif r<=3.1 and px[x,y][3]==0: px[x,y]=UMRISS
        bogen.alpha_composite(im,(f*64,s*64))
bogen.save(f"{O}/paul_maut_schranke.png")

# ---- auf die Palette (assets/neu/palette.png) reduzieren; das Paul-Gold ffd66b der Vorlagen bleibt
PAL=[c[:3] for c in Image.open(f"{R}/assets/neu/palette.png").convert("RGBA").getdata() if c[3]>0]
def reduziere(pfad):
    im=Image.open(pfad).convert("RGBA"); px=im.load()
    for y in range(im.height):
        for x in range(im.width):
            c=px[x,y]
            if c[3]==0 or c[:3] in PAL or c[:3]==(0xff,0xd6,0x6b): continue
            n=min(PAL,key=lambda p:(p[0]-c[0])**2+(p[1]-c[1])**2+(p[2]-c[2])**2)
            px[x,y]=n+(c[3],)
    im.save(pfad)
for n in ["paul_maut_rumpf","paul_maut_2_rumpf","paul_maut_3_rumpf","paul_maut_schranke"]:
    reduziere(f"{O}/{n}.png")
