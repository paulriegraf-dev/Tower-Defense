"""Baut aus den PixelLab-Bildern die Zeilen der dritten Turmformen und die Stufe-2-Aufsätze.

Hängt an frost_v2, funk_v2, heil_v2, lanze_v2, gef_stufen und gef_stufen_schuss (samt Lichtmasken) neue Zeilen an
und schreibt tuerme/aufsaetze.png. Alles wird auf assets/neu/palette.png reduziert. Mehrfach ausführbar: Die neuen
Zeilen werden jedes Mal ab der festen Höhe des alten Blatts geschrieben.
Aufruf im Projektordner: python werkzeuge/turm_blaetter.py
"""
import math
from PIL import Image

K = "Claude outputs/tuerme-u-2012/kandidaten/"
T = "assets/neu/tuerme/"
PAL = sorted({p[:3] for p in Image.open("assets/neu/palette.png").convert("RGB").get_flattened_data()})
_nah = {}


def hexe(h):
    return tuple(int(h[i:i + 2], 16) for i in (0, 2, 4))


def naechste(c):
    if c not in _nah:
        _nah[c] = min(PAL, key=lambda p: 0.3 * (p[0] - c[0]) ** 2 + 0.59 * (p[1] - c[1]) ** 2 + 0.11 * (p[2] - c[2]) ** 2
                      + 0.5 * ((p[0] - p[1]) - (c[0] - c[1])) ** 2 * 0.3)
    return _nah[c]


GRUEN = [hexe(h) for h in ("257c4e", "6b8441", "8fa858", "e5e8e7")]


def lade(name, gruen=False):
    """Bild auf die Palette reduziert; `gruen`: leuchtendes Grün bleibt grün statt ins Cyan zu kippen."""
    b = Image.open(K + name + ".png").convert("RGBA")
    aus = Image.new("RGBA", b.size)
    for x in range(b.width):
        for y in range(b.height):
            p = b.getpixel((x, y))
            if p[3] > 127:
                f = naechste(p[:3])
                if gruen and p[1] > p[0] + 25 and p[1] > p[2] + 8:
                    l = 0.299 * p[0] + 0.587 * p[1] + 0.114 * p[2]
                    f = GRUEN[0 if l < 105 else (1 if l < 150 else (2 if l < 205 else 3))]
                aus.putpixel((x, y), f + (255,))
    return aus


# ------------------------------------------------------------------ Ruhe und Puls der vier Türme ohne Richtung
HELLER = {hexe(a): hexe(b) for a, b in {
    "3f7c86": "70d0da", "74b3bb": "e5e8e7", "70d0da": "e5e8e7", "869cb4": "e5e8e7",
    "257c4e": "8fa858", "566a31": "8fa858", "6b8441": "e3d4b6", "8fa858": "e5e8e7",
    "7a4a2f": "e8945a", "d0503a": "e8945a", "c87743": "eed7d1", "e8945a": "eed7d1", "c8322e": "e8945a",
    "f0c040": "ffffff", "eed7d1": "ffffff", "e5e8e7": "ffffff", "b4905c": "e3d4b6", "d2a866": "e3d4b6"}.items()}


def heller(b):
    aus = b.copy()
    for x in range(b.width):
        for y in range(b.height):
            p = b.getpixel((x, y))
            if p[3] and p[:3] in HELLER:
                aus.putpixel((x, y), HELLER[p[:3]] + (255,))
    return aus


# Blatt, alte Höhe, dann je neue Zeile: Animation, 4 Ruhebilder, Pulsbilder (Bild, wie oft aufgehellt), ab hier bleibt der Sockel stehen
ZEILEN = {
    "frost_v2": (256, [("frost_l2", [0, 4, 5, 6], [(4, 1), (3, 1), (4, 1), (0, 0)], 64),
                       ("frost_s1", [0, 3, 5, 6], [(3, 1), (5, 1), (6, 1), (0, 0)], 44)]),
    "funk_v2": (256, [("funk_e2", [0, 2, 3, 4], [(2, 1), (2, 2), (3, 1), (0, 0)], 28),
                      ("funk_n1", [0, 2, 4, 6], [(0, 1), (2, 2), (4, 1), (6, 0)], 44)]),
    "heil_v2": (320, [("heil_p2", [0, 2, 4, 6], [(2, 1), (4, 2), (4, 1), (0, 0)], 28),
                      ("heil_m1", [0, 2, 4, 6], [(0, 1), (2, 2), (4, 1), (6, 0)], 40)]),
    "lanze_v2": (256, [("lanze_t1", [0, 2, 4, 6], [(2, 1), (4, 2), (6, 1), (0, 0)], 44),
                       ("lanze_f1", [0, 2, 4, 5], [(5, 1), (5, 2), (4, 1), (0, 0)], 44)]),
}
CYAN = {hexe("70d0da"), hexe("74b3bb"), hexe("3f7c86")}


def erweitert(name, hoehe, breite, zusatz):
    alt = Image.open(T + name).convert("RGBA").crop((0, 0, breite, hoehe))
    neu = Image.new("RGBA", (breite, hoehe + zusatz))
    neu.paste(alt, (0, 0))
    return neu


def licht(blatt, maske, kasten, ab):
    """Lichtmaske der neuen Zeilen: cyan Lichter am Sockel tragen die Kennfarbe der Besatzung."""
    for x in range(kasten[0], kasten[2]):
        for y in range(kasten[1], kasten[3]):
            if (y - kasten[1]) % ab[0] >= ab[1] and blatt.getpixel((x, y))[:3] in CYAN and blatt.getpixel((x, y))[3]:
                maske.putpixel((x, y), (255, 255, 255, 255))


for name, (hoehe, zeilen) in ZEILEN.items():
    blatt = erweitert(name + ".png", hoehe, 512, 64 * len(zeilen))
    for r, (quelle, ruhe, puls, sockel) in enumerate(zeilen):
        b = [lade("anim_%s_%d" % (quelle, i), quelle == "heil_m1") for i in range(9)]
        for i in range(1, 9):
            b[i].paste(b[0].crop((0, sockel, 64, 64)), (0, sockel))
            if quelle == "funk_n1" and i in (2, 6):   # die Kugel bleibt an
                for x in range(64):
                    for y in range(40):
                        if math.hypot(x - 33, y - 19) < 7.5 and b[0].getpixel((x, y))[:3] in CYAN | {hexe("e5e8e7")}:
                            b[i].putpixel((x, y), b[0].getpixel((x, y)))
        bilder = [b[i] for i in ruhe]
        for i, mal in puls:
            p = b[i]
            for _ in range(mal):
                p = heller(p)
            bilder.append(p)
        for s, bild in enumerate(bilder):
            blatt.paste(bild, (s * 64, hoehe + r * 64))
    blatt.save(T + name + ".png")
    if name in ("funk_v2", "lanze_v2"):
        maske = erweitert("masken/" + name + "_licht.png", hoehe, 512, 64 * len(zeilen))
        licht(blatt, maske, (0, hoehe, 512, blatt.height), (64, 40))
        maske.save(T + "masken/" + name + "_licht.png")

# ------------------------------------------------------------------ Gefechtsturm: Bresche und Salvenführer, 8 Richtungen
# Mündungen wie TurmBild.MUENDUNG (S, E, N, W, SE, NE, NW, SW) und Schussrichtung im Bild
MUENDUNG = {
    "bresche": [(36, 36), (62, 24), (35, 12), (7, 24), (54, 36), (57, 13), (12, 13), (16, 36)],
    "salve": [(36, 34), (60, 25), (36, 12), (9, 25), (53, 33), (52, 15), (14, 15), (16, 33)]}
RICHTUNG = [(0, 1), (1, 0), (0, -1), (-1, 0), (1, 1), (1, -1), (-1, -1), (-1, 1)]
BLITZ = {"bresche": ("e8945a", "eed7d1"), "salve": ("70d0da", "e5e8e7")}


def punkt(b, x, y, f):
    if 0 <= x < 68 and 0 <= y < 68:
        b.putpixel((x, y), f + (255,))


def blitz(b, m, r, stufe, farben):
    aussen, innen = hexe(farben[0]), hexe(farben[1])
    mx, my = m[0] + r[0] * 2, m[1] + r[1] * 2
    rad = 4.6 if stufe == 0 else 3.7
    for x in range(68):
        for y in range(68):
            d = math.hypot(x - mx, y - my)
            if d < rad * 0.5:
                punkt(b, x, y, hexe("ffffff"))
            elif d < rad * 0.8:
                punkt(b, x, y, innen)
            elif d < rad:
                punkt(b, x, y, aussen)
    if stufe == 0:
        for w in range(8):
            for l in (5, 6, 7) if w % 2 == 0 else (5,):
                punkt(b, round(mx + math.cos(w * math.pi / 4) * l), round(my + math.sin(w * math.pi / 4) * l), innen)


def rueckstoss(b, r, weite):
    """Der Turmkopf (über dem Sockel) weicht gegen die Schussrichtung zurück; nach unten nicht, dort säße eine Lücke."""
    dx, dy = -r[0] * weite, max(0, -r[1]) * weite
    kopf = b.crop((0, 0, 68, 38))
    aus = b.copy()
    aus.paste(Image.new("RGBA", (68, 36)), (0, 0))
    aus.alpha_composite(kopf.crop((max(0, -dx), 0, 68, 38)), (max(0, dx), dy))
    return aus


stand = erweitert("gef_stufen.png", 204, 544, 136)
schuss = erweitert("gef_stufen_schuss.png", 816, 544, 544)
m_stand = erweitert("masken/gef_stufen_licht.png", 204, 544, 136)
m_schuss = erweitert("masken/gef_stufen_schuss_licht.png", 816, 544, 544)
for r, form in enumerate(("bresche", "salve")):
    for d in range(8):
        b = lade("%s_%d" % (form, d))
        stand.paste(b, (d * 68, 204 + r * 68))
        for f in range(4):
            s = rueckstoss(b, RICHTUNG[d], [2, 1, 1, 0][f]) if f < 3 else b.copy()
            ohne = s.copy()
            if f < 2:
                blitz(s, MUENDUNG[form][d], RICHTUNG[d], f, BLITZ[form])
            elif f == 2:   # Rauch
                mx, my = MUENDUNG[form][d][0] + RICHTUNG[d][0] * 4, MUENDUNG[form][d][1] + RICHTUNG[d][1] * 4
                for x in range(68):
                    for y in range(68):
                        if math.hypot(x - mx, y - my) < 2.6:
                            punkt(s, x, y, hexe("8a949f"))
            y0 = 816 + (r * 4 + f) * 68
            schuss.paste(s, (d * 68, y0))
            for x in range(68):
                for y in range(68):
                    p = ohne.getpixel((x, y))
                    if p[3] and p[:3] in CYAN and s.getpixel((x, y)) == p:
                        m_schuss.putpixel((d * 68 + x, y0 + y), (255, 255, 255, 255))
                        if f == 3:
                            m_stand.putpixel((d * 68 + x, 204 + r * 68 + y), (255, 255, 255, 255))
stand.save(T + "gef_stufen.png")
schuss.save(T + "gef_stufen_schuss.png")
m_stand.save(T + "masken/gef_stufen_licht.png")
m_schuss.save(T + "masken/gef_stufen_schuss_licht.png")

# ------------------------------------------------------------------ Stufe-2-Aufsätze (Magenta im Bild = Kennfarbe)
KENN = {"wucht": ("7a4a2f", "c87743", "e8945a"), "takt": ("3f7c86", "74b3bb", "70d0da"),
        "lage": ("644170", "856391", "b08fb0"), "verbund": ("6f8491", "8a949f", "b8c0c6")}
# Reihenfolge der Zeilen wie TurmBild.AUFSATZ_ZEILE, Spalten wie Werte.TURM_STUFE_2_WAHL; Kasten = wo der Aufsatz im Bild steht
AUFSATZ = {
    "geschuetz": [("kurz", "takt", (8, 44, 27, 68)), ("hart", "wucht", (8, 38, 30, 68)), ("rohr", "lage", (6, 34, 25, 68))],
    "lanze": [("dicht", "wucht", (14, 40, 31, 64)), ("schnell", "takt", (0, 42, 28, 64)), ("breit", "lage", (9, 40, 25, 64))],
    "frost": [("tief", "wucht", (10, 42, 28, 64)), ("nachfrost", "takt", (10, 42, 28, 64)), ("weitfrost", "lage", (10, 42, 28, 64))],
    "heil": [("dosis", "wucht", (36, 28, 64, 64)), ("puls", "takt", (36, 44, 64, 64)), ("hilfe", "verbund", (36, 36, 64, 64))],
    "funk": [("sender", "wucht", (6, 45, 29, 64)), ("mast", "lage", (6, 20, 20, 64)), ("boden", "verbund", (6, 30, 26, 64))],
}


def magenta(p):
    return p[3] > 127 and p[0] - p[1] > 70 and p[2] - p[1] > 25 and p[0] > 100


grund = {"geschuetz": Image.open(T + "gef_stufen.png").convert("RGBA").crop((0, 0, 68, 68))}
for art in ("frost", "funk", "heil", "lanze"):
    grund[art] = Image.open(T + art + "_v2.png").convert("RGBA").crop((0, 64, 64, 128))
atlas = Image.new("RGBA", (204, 340))
for r, (art, wahlen) in enumerate(AUFSATZ.items()):
    for s, (wahl, kenn, k) in enumerate(wahlen):
        b = Image.open(K + "a_%s_%s.png" % (art, wahl)).convert("RGBA")
        g = grund[art]
        # zum Aufsatz gehört, was im Kasten vom Grundbild abweicht und mit Magenta zusammenhängt
        anders = set()
        for x in range(k[0], min(k[2], b.width)):
            for y in range(k[1], min(k[3], b.height)):
                p, q = b.getpixel((x, y)), g.getpixel((x, y))
                if p[3] > 127 and (q[3] < 128 or sum(abs(p[i] - q[i]) for i in range(3)) > 40 or magenta(p)):
                    anders.add((x, y))
        offen = [q for q in anders if magenta(b.getpixel(q))]
        dabei = set(offen)
        while offen:
            x, y = offen.pop()
            for n in ((x + i, y + j) for i in (-1, 0, 1) for j in (-1, 0, 1)):
                if n in anders and n not in dabei:
                    dabei.add(n)
                    offen.append(n)
        toene = [hexe(t) for t in KENN[kenn]]
        for x, y in dabei:
            p = b.getpixel((x, y))
            if magenta(p):
                l = max(p[:3])
                f = toene[0 if l < 165 else (1 if l < 235 else 2)]
            else:
                f = naechste(p[:3])
            atlas.putpixel((s * 68 + x, r * 68 + y), f + (255,))
atlas.save(T + "aufsaetze.png")
