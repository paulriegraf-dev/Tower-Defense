"""Effektblätter der Helden (assets/neu/anfuehrer/held_fx/): Lichtsäule, Beam, Aufstieg, Geldwolke, Holo-Marke, Einschlag,
Münzregen, Funken und der Aura-Atlas. Nur volle Deckung (HD-2D schneidet halbe Durchsicht weg), Weiches über Raster-
Streuung. Weiß gezeichnete Blätter färbt das Spiel über modulate, die übrigen liegen auf assets/neu/palette.png.
Aufruf: python -W ignore werkzeuge/held_fx.py     Maße: scripts/held_fx.gd, BLAETTER."""
import math, os, random
import numpy as np
from PIL import Image

ZIEL = "assets/neu/anfuehrer/held_fx"
os.makedirs(ZIEL, exist_ok=True)
PAL = np.array(Image.open("assets/neu/palette.png").convert("RGB")).reshape(-1, 3).astype(int)
PAL = np.unique(PAL, axis=0)
BAYER = np.array([[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]) / 16.0 + 1 / 32.0


def h(s):
    return tuple(int(s[i:i + 2], 16) for i in (0, 2, 4))


class B:
    def __init__(self, w, hoehe):
        self.w, self.h = w, hoehe
        self.a = np.zeros((hoehe, w, 4), np.uint8)

    def p(self, x, y, c, d=1.0):
        x, y = int(round(x)), int(round(y))
        if 0 <= x < self.w and 0 <= y < self.h and d > BAYER[y % 4, x % 4]:
            self.a[y, x] = (*c, 255)

    def r(self, x, y, w, hh, c, d=1.0):
        for j in range(int(hh)):
            for i in range(int(w)):
                self.p(x + i, y + j, c, d)

    def ell(self, cx, cy, rx, ry, c, d=1.0, dick=None):
        for y in range(self.h):
            for x in range(self.w):
                q = math.hypot((x - cx) / max(rx, .1), (y - cy) / max(ry, .1))
                if q <= 1.0 and (dick is None or math.hypot((x - cx) / max(rx - dick, .1), (y - cy) / max(ry - max(1.0, dick * .7), .1)) > 1.0):
                    self.p(x, y, c, d)


def speichere(name, bilder, palette):
    a = np.concatenate([b.a for b in bilder], axis=1)
    if palette:
        m = a[..., 3] > 0
        px = a[m][:, :3].astype(int)
        for c in np.unique(px, axis=0):
            n = PAL[np.argmin(((PAL - c) ** 2 * [2, 4, 3]).sum(1))]
            a[(a[..., :3] == c).all(-1) & m, :3] = n
    Image.fromarray(a).save(f"{ZIEL}/{name}.png")


W, H2, H3, L1, L2, L3 = h("ffffff"), h("dcdcea"), h("a9a9c4"), h("ead9ff"), h("b58cff"), h("7a49d8")
rnd = random.Random(7)

# Lichtsäule 48×150: heller Kern, lila Mantel mit wandernden Stufen, Bodenring
bl = []
for f in range(8):
    b = B(48, 150)
    m, boden = 23.5, 143
    b.ell(m, boden - 1, 22, 6, L3, .55)
    b.ell(m, boden - 1, 22, 6, L2, 1, 2)
    b.ell(m, boden - 1, 15 + (f % 4), 4, L1, .8, 1.5)
    for y in range(0, boden):
        oben = min(1.0, y / 26.0)
        breit = 10 + 1.6 * math.sin(y * .16 + f * math.pi / 4) + 1.2 * math.sin(y * .05 - f * math.pi / 2)
        for x in range(48):
            q = abs(x - m)
            if q < breit * .34:
                b.p(x, y, W, oben * 1.2)
            elif q < breit * .6:
                b.p(x, y, L1, oben)
            elif q < breit * .85:
                b.p(x, y, L2, oben * .95)
            elif q < breit * 1.25:
                b.p(x, y, L3, oben * .55)
    for i in range(6):      # Ringe, die herablaufen
        y = (i * 26 + f * 26 / 8) % 150
        if y < boden - 4:
            b.ell(m, y, 14, 3, L1, min(1, y / 40), 1.6)
    for i in range(9):      # aufsteigende Teilchen
        x = 4 + (i * 37) % 40
        y = boden - ((i * 29 + f * 9) % 72)
        b.r(x, y, 1, 3, L1 if i % 2 else W)
    bl.append(b)
speichere("saeule", bl, True)

# Beam 40×110 (weiß): Strahl fährt herunter, füllt sich, löst sich nach oben auf
bl = []
for f in range(10):
    b = B(40, 110)
    m, boden = 19.5, 105
    t = f / 9
    breit = [3, 6, 11, 13, 13, 12, 10, 7, 4, 2][f]
    oben = 0 if f < 6 else 0
    unten = boden if f > 1 else [40, 85][f]
    for y in range(oben, unten):
        for x in range(40):
            q = abs(x - m)
            d = min(1, y / 22)
            if f > 5:
                d *= max(0, 1 - (f - 5) / 5 * (y / boden) * 1.2)
            if q < breit * .4:
                b.p(x, y, W, d)
            elif q < breit * .75:
                b.p(x, y, H2, d * .8)
            elif q <= breit:
                b.p(x, y, H3, d * .45)
    if f > 1:
        b.ell(m, boden, min(18, 6 + f * 2), min(5, 2 + f * .6), W, 1 - t * .7, 2)
    for i in range(10):
        x = 5 + (i * 13) % 30
        y = boden - ((i * 17) % 40) - f * 7
        if f > 2 and y > 0:
            b.r(x, y, 1, 2 + i % 3, W)
    bl.append(b)
speichere("beam", bl, False)

# Aufstieg 64×72 (weiß): Ring am Boden, der aufsteigt, dazu Pfeile und Funken
bl = []
for f in range(10):
    b = B(64, 72)
    m, boden = 31.5, 62
    t = f / 9
    b.ell(m, boden, 10 + 20 * min(1, t * 1.6), 3 + 6 * min(1, t * 1.6), W, 1 - t, 2.5)
    y = boden - 44 * t
    b.ell(m, y, 19 - 5 * t, 6 - 2 * t, W, 1.1 - t * .8, 2)
    b.ell(m, min(boden, y + 7), 17 - 4 * t, 5 - 1.5 * t, H2, .8 - t * .7, 1.5)
    for i in range(12):
        a = i * 2.399
        x = m + math.cos(a) * (12 + (i * 5) % 9)
        yy = boden - (i * 7 % 22) - 40 * t
        if 0 < f < 9:
            b.r(x, yy, 1, 3, W if i % 2 else H2)
    if f < 8:
        py = int(boden - 46 - 10 * t)
        for i in range(6):
            b.r(m - i - .5, py + i, 2 * i + 2, 1, W)
        b.r(m - 2, py + 6, 5, 4, H2)
    bl.append(b)
speichere("aufstieg", bl, False)

# Geldwolke 64×40
bl = []
for f in range(8):
    b = B(64, 40)
    dunkel, mittel, hell, licht = h("3b2a52"), h("6a5a8a"), h("a99cc8"), h("e8e0f4")
    w = math.sin(f * math.pi / 4)
    ballen = [(14, 22, 11), (24, 15, 12), (36, 13, 12), (48, 18, 11), (54, 24, 8), (32, 24, 13), (10, 26, 7)]
    for dx, dy, s, c in [(0, 1, 1.0, h("150520")), (0, 0, 0, dunkel), (0, -2, -1.5, mittel), (-1, -4, -4, hell), (-2, -6, -7, licht)]:
        for i, (x, y, r) in enumerate(ballen):
            rr = r + s + .8 * math.sin(f * math.pi / 4 + i)
            if rr > 1:
                b.ell(x + dx, y + dy, rr, rr * .78, c)
    for gx, gy in [(22, 17), (40, 18)]:   # Münzzeichen im Bauch
        b.ell(gx + (w > 0), gy, 4.5, 5, h("7a5418")); b.ell(gx + (w > 0), gy, 3.5, 4, h("ffd66b")); b.r(gx + (w > 0) - .5, gy - 2, 1, 5, h("c9952e"))
    for i in range(5):
        b.r(12 + i * 10, 34 + (f + i * 3) % 6, 2, 2, h("ffd66b") if i % 2 else h("c9952e"))
    bl.append(b)
speichere("wolke", bl, True)

# Holo-Marke 24×30 (weiß): Sockel, schwebendes Schild
bl = []
for f in range(6):
    b = B(24, 30)
    m = 11.5
    b.ell(m, 26, 9, 2.6, W, 1, 1.4); b.ell(m, 26, 5, 1.4, H3, .7)
    for y in range(17, 25):
        b.r(m - 3 + (y - 17) * -.2, y, 7, 1, H3, .3)
    s = round(math.sin(f * math.pi / 3) * 1.4)
    for y, br in enumerate([13, 13, 13, 13, 13, 13, 11, 9, 7, 5, 3]):   # Schild mit Rückkehr-Pfeil
        b.r(12 - (br - 1) // 2, 3 + y + s, br, 1, W)
        if 0 < y < 10 and br > 4:
            b.r(12 - (br - 1) // 2 + 1, 3 + y + s, br - 2, 1, h("55556a"))
    for y, br in enumerate([1, 3, 5, 7]):
        b.r(12 - br // 2, 5 + y + s, br, 1, W)
    b.r(11, 9 + s, 3, 3, W)
    if f % 3 == 1:
        b.r(2, 9 + s, 2, 1, H2); b.r(20, 12 + s, 2, 1, H2)
    bl.append(b)
speichere("marke", bl, False)

# Einschlag 40×40 (weiß)
bl = []
for f in range(7):
    b = B(40, 40)
    m, cy, t = 19.5, 20, f / 6
    if f < 3:
        b.ell(m, cy, 5 + 3 * f, 4 + 2.6 * f, W, 1 if f < 2 else .5)
    b.ell(m, cy + 4, 7 + 12 * t, 4 + 7 * t, W if f < 4 else H2, 1.1 - t, 2.4 - t)
    for i in range(10):
        a = i * 2 * math.pi / 10 + .3
        q = 6 + 13 * t * (1 + .3 * (i % 3) / 2)
        l = max(1, 4 - f // 2)
        for s in range(l):
            b.p(m + math.cos(a) * (q - s), cy + math.sin(a) * (q - s) * .8, W if s == 0 else H2, 1.2 - t * .7)
    bl.append(b)
speichere("einschlag", bl, False)

# Funken 40×44 (weiß): steigen auf
bl = []
for f in range(7):
    b = B(40, 44)
    t = f / 6
    for i in range(14):
        a = i * 2.399
        x = 19.5 + math.cos(a) * (4 + 13 * t * (.5 + (i % 5) / 8))
        y = 36 - (i % 4) * 4 - (8 + (i * 7) % 22) * t
        if t < .5 + (i % 6) / 10:
            b.r(x, y, 2 if t < .4 else 1, 2 if i % 2 else 1, W if i % 3 else H2)
            if f < 4 and i % 3 == 0:
                b.p(x - 1, y, H3); b.p(x + 2, y, H3)
    bl.append(b)
speichere("funken", bl, False)

# Staub 32×22 (Erdtöne): Wölkchen quillt auf, hebt ab und zerfällt
bl = []
for f in range(6):
    b = B(32, 22)
    t = f / 5
    for i, (dx, dy, gr) in enumerate([(-6, 0, 4.0), (0, -1, 5.0), (6, 0, 3.6), (-3, -4, 3.4), (4, -4, 3.0)]):
        x, y = 15.5 + dx * (.55 + .75 * t), 17 + dy * (.6 + 1.1 * t) - 2.5 * t
        r = gr * (.65 + .55 * min(1, t * 1.8)) * (1 - .35 * t)
        d = 1.0 if f < 2 else 1.15 - t * .95
        b.ell(x, y + .8, r, r * .78, h("8a6a45"), d)
        b.ell(x - .4, y, r * .86, r * .62, h("c9a26b"), d)
        b.ell(x - 1, y - .9, r * .5, r * .34, h("e3cfa4"), d)
    bl.append(b)
speichere("staub", bl, True)

# Münzregen 48×78: fallen und springen auf
bl = []
for f in range(8):
    b = B(48, 78)
    boden = 68
    for i in range(11):
        x = 5 + (i * 17) % 38
        start = -(i * 11) % 34 - 18
        y = start + f * 17
        dreh = (f + i) % 4
        br = [5, 3, 1, 3][dreh]
        yb = boden - 6 + (i * 5) % 11
        if y >= yb:
            n = int((y - yb) / 17)
            if n > 2:
                continue
            x += (n + 1) * (1 if i % 2 else -1) * 2
            y = yb - [5, 7, 2][n]
            br = [5, 1, 3][n]
        b.r(x - br // 2 - 1, y, br + 2, 5, h("7a5418")); b.r(x - br // 2, y - 1, br, 7, h("7a5418"))
        b.r(x - br // 2, y, br, 5, h("c9952e")); b.r(x - br // 2, y, max(1, br - 2), 4, h("ffd66b"))
        if y < yb - 14:
            b.r(x, y - 7, 1, 4, h("c9952e"), .6)
    if f > 2:
        b.ell(23.5, boden, 8 + f * 1.8, 2 + f * .5, h("ffd66b"), .8 - f * .08, 1.5)
    bl.append(b)
speichere("muenzen", bl, True)

# Aura-Atlas 256×192 (weiß, halbe Deckung erlaubt: liegt flach auf dem Boden, kein Figurenbild)
a = np.zeros((192, 256, 4), np.float32)
a[..., :3] = 255
yy, xx = np.mgrid[0:192, 0:192]
d = np.hypot(xx - 95.5, yy - 95.5)
wi = np.arctan2(yy - 95.5, xx - 95.5)
ring = np.clip(1 - np.abs(d - 93) / 1.6, 0, 1)
striche = np.clip(1 - np.abs(d - 88.5) / 1.1, 0, 1) * ((np.degrees(wi) % 15) < 7)
saum = np.clip((d - 66) / 27, 0, 1) ** 2 * (d < 93) * .34
a[:192, :192, 3] = np.maximum(np.maximum(ring, striche * .7), saum) * 255 * (d < 95.5)
yy, xx = np.mgrid[0:40, 0:64]
q = np.hypot((xx - 31.5) / 31.5, (yy - 19.5) / 19.5)
a[:40, 192:256, 3] = np.round(np.clip(1 - q, 0, 1) ** 1.3 * 6) / 6 * 235
FUNKE = [["........", "........", "...#....", "..###...", "...#....", "........", "........", "........"],
         ["........", "...#....", "...#....", ".#####..", "...#....", "...#....", "........", "........"],
         ["...#....", "........", "..###...", ".#####..", "..###...", "........", "...#....", "........"],
         ["........", "........", "...#....", "..#.#...", "...#....", "........", "........", "........"]]
for i, f in enumerate(FUNKE):
    for y, z in enumerate(f):
        for x, c in enumerate(z):
            a[48 + y, 192 + i * 8 + x, 3] = 255 if c == "#" else 0
Image.fromarray(a.astype(np.uint8)).save(f"{ZIEL}/aura.png")
