"""Backt die Effektblätter der Bosse (assets/neu/fx/boss/) aus pixelfx-Sheets.
  python werkzeuge/boss_fx_backen.py <pixelfx/records> [nur diese Namen …]
"flamme" vorher umgefärbt rendern: node tools/render.mjs shadow/shadow-flames --sheet --opts
  '{"palette":["#3a0f14","#7a1f1c","#c8322e","#ff7a2a","#ffd27a","#fff4d8"]}'
Je Blatt: jedes n-te Bild, auf die gemeinsame Fläche beschnitten, Farben auf assets/neu/palette.png,
Deckkraft in vier festen Stufen. Gibt die Zeilen für NemesisFx.BLAETTER aus."""
import json, math, os, sys
from PIL import Image

REC = sys.argv[1]
NUR = sys.argv[2:]
ZIEL = "assets/neu/fx/boss"
PAL = sorted({c for c in Image.open("assets/neu/palette.png").convert("RGB").getdata()})
STUFEN = (0, 90, 160, 255)
# Name: (Quelle, erstes Bild, letztes Bild, Schritt, Drehung, Farbfilter)
BLAETTER = {
    "tarnen": ("arcane/blink-out", 8, 34, 2, 0),
    "beamen": ("spawn/respawn-beam", 4, 30, 2, 0),
    "krater": ("explosions/dirt-explosion", 0, 56, 3, 0),
    "bodenschlag": ("impacts/ground-slam", 0, 54, 3, 0),
    "landung": ("impacts/heavy-landing", 0, 36, 2, 0),
    "mg_feuer": ("projectiles/muzzle-smg", 0, 29, 2, 0),
    "kugeleinschlag": ("impacts/bullet-impact", 0, 14, 2, -90),
    "explosion": ("explosions/small-explosion", 0, 54, 3, 0),
    "plasmaknall": ("explosions/plasma-explosion", 0, 28, 2, 0),
    "flamme": ("shadow/shadow-flames", 0, 66, 6, 0),
}
_nah = {}


def nah(c):
    k = tuple(v // 6 for v in c)
    if k not in _nah:
        _nah[k] = min(PAL, key=lambda p: 2 * (p[0] - c[0]) ** 2 + 4 * (p[1] - c[1]) ** 2 + 3 * (p[2] - c[2]) ** 2)
    return _nah[k]


os.makedirs(ZIEL, exist_ok=True)
for name, (quelle, von, bis, schritt, dreh) in BLAETTER.items():
    if NUR and name not in NUR:
        continue
    pfad = f"{REC}/{quelle}/{os.path.basename(quelle)}"
    d = json.load(open(pfad + ".json"))
    m = d["meta"]["pixelfx"]
    sheet = Image.open(pfad + ".png").convert("RGBA")
    fr = d["frames"]
    fr = list(fr.values()) if isinstance(fr, dict) else fr
    px, py = m["pivot"]
    bilder = []
    for i in range(von, min(bis + 1, len(fr)), schritt):
        f = fr[i]["frame"]
        im = sheet.crop((f["x"], f["y"], f["x"] + f["w"], f["y"] + f["h"]))
        if dreh == -90:
            im = im.transpose(Image.Transpose.ROTATE_270)
        p = im.load()
        for y in range(im.height):
            for x in range(im.width):
                r, g, b, a = p[x, y]
                a = min(STUFEN, key=lambda s: abs(s - a)) if a >= (200 if name == "flamme" else 50) else 0   # Flamme ohne den Lichthof
                p[x, y] = (*nah((r, g, b)), a) if a else (0, 0, 0, 0)
        bilder.append(im)
    if dreh == -90:
        px, py = bilder[0].width - 1 - py, px
    if name == "flamme":   # ohne die Rauchsäule: nur die Flamme bis 44 Bildpunkte über dem Boden
        bilder = [b.crop((0, py - 44, b.width, b.height)) for b in bilder]
        py = 44
    boxen = [b.getbbox() for b in bilder if b.getbbox()]
    x0, y0 = min(b[0] for b in boxen), min(b[1] for b in boxen)
    x1, y1 = max(b[2] for b in boxen), max(b[3] for b in boxen)
    w, h = x1 - x0, y1 - y0
    sp = max(1, min(len(bilder), math.ceil(math.sqrt(len(bilder) * h / w))))
    ze = math.ceil(len(bilder) / sp)
    aus = Image.new("RGBA", (w * sp, h * ze))
    for i, b in enumerate(bilder):
        aus.paste(b.crop((x0, y0, x1, y1)), ((i % sp) * w, (i // sp) * h))
    aus.save(f"{ZIEL}/{name}.png", optimize=True)
    print(f'\t"{name}": {{"spalten": {sp}, "zeilen": {ze}, "bilder": {len(bilder)}, "fps": {m["fps"] / schritt:.1f}, "fuss": Vector2({px - x0}, {py - y0})}},   # {w}x{h}')

if NUR:
    sys.exit()
# Linsenblitz: vierstrahliger Stern mit langem Querstrich, flackert in vier Bildern (eigene Zeichnung)
W, H = 61, 37
stern = Image.new("RGBA", (W * 4, H))
ROT, HELL, WEISS = (200, 50, 46), (238, 215, 209), (255, 255, 255)
for i, (quer, hoch, kern) in enumerate([(16, 7, 2), (29, 15, 4), (23, 18, 3), (27, 11, 4)]):
    cx, cy = i * W + W // 2, H // 2
    for y in range(-H // 2, H // 2 + 1):
        for x in range(-W // 2, W // 2 + 1):
            ax, ay = abs(x), abs(y)
            arm = (ax <= quer and ay * quer <= (quer - ax) * 1.6) or (ay <= hoch and ax * hoch <= (hoch - ay) * 1.6)
            r = math.hypot(x, y)
            c = (*WEISS, 255) if r <= kern or arm and r <= quer * 0.5 else (*HELL, 255) if arm else (*ROT, 160) if r <= kern + 3 else None
            if c and 0 <= cy + y < H:
                stern.putpixel((cx + x, cy + y), c)
stern.save(f"{ZIEL}/linse.png", optimize=True)
