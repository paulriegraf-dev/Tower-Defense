"""Hangar-Bodenkachel (Übungsgelände, brakk_hangar.gd): Sechseckplatten, nahtlos, 64 × 64 = 1 Feld.

Die Platten sitzen auf einem Gitter, das sich nach 64 px wiederholt (Spalten alle 16 px, jede zweite um 8 px
versetzt) – so stoßen die Kacheln ohne Naht aneinander. Farben aus der Neutralrampe der Palette (wie
wand_verbund_bilder.py): Fuge dunkel, Plattenrand oben links hell, unten rechts im Schatten, je Platte leicht
anderer Grundton, auf jeder dritten eine Niete.

  python werkzeuge/hangar_kacheln.py [--ziel <ordner>]
"""
import sys
from pathlib import Path
from PIL import Image


def hx(s):
    return (int(s[0:2], 16), int(s[2:4], 16), int(s[4:6], 16), 255)


N0, N1, N2, N3, N4, N5, N6, N7 = [hx(c) for c in "0b0a10 1b1a28 333e48 4e6571 6f8491 8a949f b8c0c6 e5e8e7".split()]
G = 64
SP = 16                  # Spaltenabstand der Plattenmitten
ZE = 16                  # Zeilenabstand
FUGE = 1.6               # Breite der Fuge (Abstandsdifferenz zur Nachbarplatte)

MITTEN = []
for i in range(G // SP):
    for j in range(G // ZE):
        MITTEN.append((i * SP + SP / 2, j * ZE + (ZE / 2 if i % 2 == 0 else 0.0), i, j))


def naechste(x, y):
    """Die zwei nächsten Plattenmitten (mit Umlauf über den Rand): (Abstand, Mitte)."""
    liste = []
    for mx, my, i, j in MITTEN:
        dx = (x - mx + G / 2) % G - G / 2
        dy = (y - my + G / 2) % G - G / 2
        liste.append(((dx * dx + dy * dy) ** 0.5, (dx, dy, i, j)))
    liste.sort(key=lambda e: e[0])
    return liste[0], liste[1]


def hex_kachel():
    im = Image.new("RGBA", (G, G))
    for y in range(G):
        for x in range(G):
            (d1, (dx, dy, i, j)), (d2, _) = naechste(x + 0.5, y + 0.5)
            rand = d2 - d1
            ton = N2 if (i * 3 + j * 5) % 4 else (0x2f, 0x39, 0x43, 255)
            if rand < FUGE:
                c = N1
            elif rand < FUGE + 0.9:
                c = N4 if dx + dy < 0 else N1   # Kante: oben links im Licht, unten rechts im Schatten
            elif rand < FUGE + 1.8:
                c = N3 if dx + dy < 0 else (0x26, 0x2c, 0x36, 255)
            else:
                c = ton
            if (i + 2 * j) % 3 == 0 and abs(dx) < 1 and abs(dy) < 1:
                c = N4   # Niete
            if (i + 2 * j) % 3 == 0 and 0 < dx < 2 and 0 < dy < 2:
                c = N1   # Schatten der Niete
            im.putpixel((x, y), c)
    return im


def main():
    ziel = Path(__file__).resolve().parent.parent / "assets/neu/ego/hangar"
    for k, a in enumerate(sys.argv):
        if a == "--ziel":
            ziel = Path(sys.argv[k + 1])
    ziel.mkdir(parents=True, exist_ok=True)
    hex_kachel().save(ziel / "boden_hex.png")
    print("boden_hex", G, G)


if __name__ == "__main__":
    main()
