"""Färbt die Boss-Blätter um (nur Farben der Palette, gleiche Zellen):
  <boss>_klon[_front].png   Klon: Hologramm in Blau, jede dritte Zeile eine Stufe dunkler
  <boss>_sonde[_front].png  Eliten der Sonde 7: Lila und Grün werden Stahl, die Glut Cyan
Aufruf im Projektordner: python werkzeuge/boss_blatt_faerben.py"""
import colorsys, os
from PIL import Image

ORDNER = "assets/neu/truppen/"
hexa = lambda s: tuple(int(s[i:i + 2], 16) for i in (0, 2, 4))
HOLO = [hexa(c) for c in ("150520", "28153e", "333e48", "3f7c86", "70d0da", "e5e8e7", "ffffff")]
STAHL = [hexa(c) for c in ("0c0103", "1b1a28", "333e48", "4e6571", "6f8491", "b8c0c6", "e5e8e7")]
CYAN = [hexa(c) for c in ("3f7c86", "74b3bb", "70d0da", "ffffff")]


def hell(p):
    return (0.3 * p[0] + 0.59 * p[1] + 0.11 * p[2]) / 255.0


def holo(p, y):
    i = 0 if hell(p) < 0.05 else min(6, 2 + int(hell(p) ** 0.7 * 5.0))
    if y % 3 == 2 and i > 1:
        i -= 1
    return HOLO[i]


def sonde(p, _y):
    h, s, v = colorsys.rgb_to_hsv(*[c / 255.0 for c in p[:3]])
    if s > 0.45 and v > 0.6:   # Visier, Glut, Mündung
        return CYAN[min(3, int(hell(p) * 4.0))]
    return STAHL[0 if hell(p) < 0.05 else min(6, 1 + int(hell(p) * 8.0))]


for b in ("sni", "gun", "pla"):
    for seite in ("", "_front"):
        quelle = ORDNER + b + "_boss" + seite + ".png"
        if not os.path.exists(quelle):
            continue
        bild = Image.open(quelle).convert("RGBA")
        for name, f in (("klon", holo), ("sonde", sonde)):
            neu = bild.copy()
            px = neu.load()
            for y in range(neu.height):
                for x in range(neu.width):
                    if px[x, y][3] > 0:
                        px[x, y] = f(px[x, y], y) + (255,)
            neu.save(ORDNER + b + "_" + name + seite + ".png")
