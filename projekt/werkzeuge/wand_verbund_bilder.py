"""Oberseiten der Technomauer als Verbund (wand/v3/top_<form>.png).

Grundplatte ist top_0 (Stil A, PixelLab). Darauf zeichnet das Skript ein gemeinsames Motiv: einen vertieften Kanal mit
Leitung in Laufrichtung, Schelle je Feld, Verteiler an T-Stücken und Kreuzungen, Abschlusskappe an Enden.
Licht von oben links wie die Glanzstreifen der Platte; darum werden die Richtungen als eigene Bilder gezeichnet
(je Bild ein Streifen aus 64-px-Feldern), nicht im Spiel gedreht.

    python werkzeuge/wand_verbund_bilder.py [--ziel <ordner>]

Farben: die Platte behält die Töne von top_0 (wie die v3-Fronten, sonst würden Ober- und Vorderseite verschieden
wirken – auf palette.png reduziert werden ihre Glanzstreifen türkis); alles Hinzugezeichnete nimmt Farben aus palette.png.

Felder je Bild (Reihenfolge = WandGrafik/Karte):
  top_einzel 1 · top_ende 4 (Anschluss N, O, S, W) · top_gerade 2 (waagrecht, senkrecht)
  top_gerade_akzent 4 (Lüftung waagrecht/senkrecht, Licht waagrecht/senkrecht) · top_ecke 4 (N+O, O+S, S+W, W+N)
  top_t 4 (ohne N, ohne O, ohne S, ohne W) · top_kreuz 1 · top_flaeche 1 · top_stellung 2 (ganz, kurz für 2D mit Front)
  top_tor 2 (Mauer waagrecht, Mauer senkrecht)
  top_stutzen 4 (Anschluss an Fläche/Stellung von N, O, S, W; sonst durchsichtig)
  bruestung (52×16, 2D vor der Truppe) · bruestung3d (64×32, Plattentextur der HD-Brüstung)
"""
import sys
from pathlib import Path
from PIL import Image

WURZEL = Path(__file__).resolve().parent.parent
V3 = WURZEL / "assets" / "neu" / "wand" / "v3"

def hx(s):
    return (int(s[0:2], 16), int(s[2:4], 16), int(s[4:6], 16), 255)

# Neutral- und Akzentrampe aus palette.png
N0, N1, N2, N3, N4, N5, N6, N7 = [hx(c) for c in "0b0a10 1b1a28 333e48 4e6571 6f8491 8a949f b8c0c6 e5e8e7".split()]
C0, C1, C2 = hx("3f7c86"), hx("74b3bb"), hx("70d0da")

G = 64
MI = 32           # Mitte
KB = 6            # halbe Kanalbreite (Kanal 12 px)
LB = 2            # halbe Leitungsbreite (Leitung 4 px)

N, O, S, W = 1, 2, 4, 8
RICHT = {N: (0, -1), O: (1, 0), S: (0, 1), W: (-1, 0)}


def maske():
    return [[False] * G for _ in range(G)]


def rechteck(m, x0, y0, x1, y1):
    for y in range(max(0, y0), min(G, y1)):
        for x in range(max(0, x0), min(G, x1)):
            m[y][x] = True


def arm(m, r, halb, bis=MI, rand=0):
    """Streifen von der Feldkante (Richtung r) bis zur Mitte (+halb, damit sich Arme in der Mitte überdecken)."""
    if r == N:
        rechteck(m, MI - halb, rand, MI + halb, bis + halb)
    elif r == S:
        rechteck(m, MI - halb, G - bis - halb, MI + halb, G - rand)
    elif r == W:
        rechteck(m, rand, MI - halb, bis + halb, MI + halb)
    elif r == O:
        rechteck(m, G - bis - halb, MI - halb, G - rand, MI + halb)


def drin(m, x, y):
    return 0 <= x < G and 0 <= y < G and m[y][x]


def ecke_rund(m, a, b, halb):
    """Knick: Außenecke abschrägen, Innenecke auffüllen (weicher Bogen statt rechtem Winkel)."""
    dx = RICHT[a][0] + RICHT[b][0]
    dy = RICHT[a][1] + RICHT[b][1]
    k = 4
    for y in range(G):
        for x in range(G):
            # Außenecke: Punkte nahe der gegenüberliegenden Ecke des Quadrats wegnehmen
            px = (x - (MI - halb)) if dx > 0 else ((MI + halb - 1) - x)
            py = (y - (MI - halb)) if dy > 0 else ((MI + halb - 1) - y)
            if 0 <= px < 2 * halb and 0 <= py < 2 * halb and px + py < k:
                m[y][x] = False
            # Innenecke: Dreieck zwischen den Armen auffüllen
            qx = (x - (MI + halb)) if dx > 0 else ((MI - halb - 1) - x)
            qy = (y - (MI + halb)) if dy > 0 else ((MI - halb - 1) - y)
            if 0 <= qx and 0 <= qy and qx + qy < k:
                m[y][x] = True


class Bild:
    def __init__(self, grund):
        self.p = [[grund[y][x] for x in range(G)] for y in range(G)]

    def set(self, x, y, c):
        if 0 <= x < G and 0 <= y < G:
            self.p[y][x] = c

    def dunkler(self, x, y):
        if 0 <= x < G and 0 <= y < G:
            c = self.p[y][x]
            if c[3] > 0:
                self.p[y][x] = N2   # Schlagschatten

    def heller(self, x, y):
        if 0 <= x < G and 0 <= y < G:
            c = self.p[y][x]
            if c[3] > 0:
                self.p[y][x] = N5   # Lippe im Licht

    def vertieft(self, m, boden=N2, unten=N3):
        """Kanal: dunkler Rand, Schatten unter der oberen Lippe, beleuchtete untere Lippe."""
        for y in range(G):
            for x in range(G):
                if not m[y][x]:
                    if drin(m, x, y - 1) or drin(m, x - 1, y):
                        self.heller(x, y)   # Lippe unten/rechts im Licht
                    continue
                rand = not (drin(m, x - 1, y) and drin(m, x + 1, y) and drin(m, x, y - 1) and drin(m, x, y + 1))
                if rand:
                    self.set(x, y, N1)
                elif not drin(m, x, y - 2) or not drin(m, x - 2, y):
                    self.set(x, y, N1)   # Schatten unter der Lippe oben/links
                elif not drin(m, x, y + 2) or not drin(m, x + 2, y):
                    self.set(x, y, unten)
                else:
                    self.set(x, y, boden)

    def erhaben(self, m, flaeche=N4, licht=N5, schatten=N3, umriss=N1, wurf=True):
        """Erhabenes Teil: Umriss, Licht oben links, Schatten unten rechts, kleiner Schlagschatten."""
        if wurf:
            for y in range(G):
                for x in range(G):
                    if not m[y][x] and (drin(m, x - 1, y - 1) or drin(m, x, y - 1)) and not drin(m, x, y):
                        self.dunkler(x, y)
        for y in range(G):
            for x in range(G):
                if not m[y][x]:
                    continue
                if not (drin(m, x - 1, y) and drin(m, x + 1, y) and drin(m, x, y - 1) and drin(m, x, y + 1)):
                    self.set(x, y, umriss)
                elif not drin(m, x, y - 2) or not drin(m, x - 2, y):
                    self.set(x, y, licht)
                elif not drin(m, x, y + 2) or not drin(m, x + 2, y):
                    self.set(x, y, schatten)
                else:
                    self.set(x, y, flaeche)

    def leitung(self, m):
        """Leitung im Kanal (ohne Umriss): Licht oben/links, Schatten unten/rechts."""
        for y in range(G):
            for x in range(G):
                if not m[y][x]:
                    continue
                if not drin(m, x, y - 1) or not drin(m, x - 1, y):
                    self.set(x, y, N6)
                elif not drin(m, x, y + 1) or not drin(m, x + 1, y):
                    self.set(x, y, N3)
                else:
                    self.set(x, y, N5)

    def bild(self):
        im = Image.new("RGBA", (G, G))
        for y in range(G):
            for x in range(G):
                im.putpixel((x, y), self.p[y][x])
        return im


def grundplatte():
    im = Image.open(V3 / "top_0.png").convert("RGBA")
    return [[im.getpixel((x, y)) for x in range(G)] for y in range(G)]


def leer():
    return [[(0, 0, 0, 0)] * G for _ in range(G)]


def kanal_und_leitung(b, arme, knick=False):
    k = maske()
    l = maske()
    for r in arme:
        arm(k, r, KB)
        arm(l, r, LB)
    if knick and len(arme) == 2:
        ecke_rund(k, arme[0], arme[1], KB)
        ecke_rund(l, arme[0], arme[1], LB)
    b.vertieft(k)
    b.leitung(l)
    return k


def schelle(b, waagrecht, pos=MI):
    """Schelle quer über den Kanal (Plattenfuge im Takt der Felder)."""
    m = maske()
    if waagrecht:
        rechteck(m, pos - 2, MI - KB - 3, pos + 2, MI + KB + 3)
    else:
        rechteck(m, MI - KB - 3, pos - 2, MI + KB + 3, pos + 2)
    b.erhaben(m, N5, N6, N4)


def verteiler(b, gross=False, licht=True):
    """Achteckiger Verteiler in der Mitte, kleine Linse in Cyan."""
    h = 13 if gross else 11
    m = maske()
    for y in range(G):
        for x in range(G):
            dx, dy = abs(x - MI + 0.5), abs(y - MI + 0.5)
            if dx < h and dy < h and dx + dy < h * 1.45:
                m[y][x] = True
    b.erhaben(m, N4, N5, N3)
    # Schrauben auf den Schrägen
    for sx, sy in ((-1, -1), (1, -1), (-1, 1), (1, 1)):
        x = MI + sx * (h - 5) - (1 if sx > 0 else 0)
        y = MI + sy * (h - 5) - (1 if sy > 0 else 0)
        b.set(x, y, N6)
        b.set(x + 1, y + 1, N2)
    if licht:
        lm = maske()
        for y in range(G):
            for x in range(G):
                if abs(x - MI + 0.5) + abs(y - MI + 0.5) < 4.5:
                    lm[y][x] = True
        b.erhaben(lm, C1, C2, C0, N1, wurf=False)


def kappe(b, r):
    """Abschlusskappe am Ende des Kanals (in der Feldmitte)."""
    m = maske()
    if r in (O, W):
        x0 = MI - 9 if r == O else MI + 1
        rechteck(m, x0, MI - KB - 3, x0 + 8, MI + KB + 3)
    else:
        y0 = MI - 9 if r == S else MI + 1
        rechteck(m, MI - KB - 3, y0, MI + KB + 3, y0 + 8)
    # Ecken abrunden (auf einer Kopie prüfen, sonst frisst sich das Abrunden durch das ganze Rechteck)
    alt = [zeile[:] for zeile in m]
    for y in range(G):
        for x in range(G):
            if alt[y][x]:
                ecken = sum(1 for dx, dy in ((-1, 0), (1, 0), (0, -1), (0, 1)) if not drin(alt, x + dx, y + dy))
                if ecken >= 2:
                    m[y][x] = False
    b.erhaben(m, N4, N5, N3)
    # Lichtpunkt auf der Kappe
    cx, cy = (MI - 5 if r == O else MI + 4, MI - 1) if r in (O, W) else (MI - 1, MI - 5 if r == S else MI + 4)
    b.set(cx, cy, C2)
    b.set(cx + 1, cy, C1)
    b.set(cx, cy + 1, C1)
    b.set(cx + 1, cy + 1, C0)


def einzel():
    b = Bild(grundplatte())
    verteiler(b, gross=True)
    return b.bild()


def ende(r):
    b = Bild(grundplatte())
    k = maske()
    l = maske()
    arm(k, r, KB, bis=MI - 2)
    arm(l, r, LB, bis=MI - 2)
    b.vertieft(k)
    b.leitung(l)
    kappe(b, r)   # Anschluss O: Kanal kommt von rechts, Kappe sitzt links der Mitte
    return b.bild()


def gerade(waagrecht):
    b = Bild(grundplatte())
    kanal_und_leitung(b, [O, W] if waagrecht else [N, S])
    schelle(b, waagrecht)
    return b.bild()


def akzent(waagrecht, art):
    b = Bild(grundplatte())
    if art == "licht":
        k = maske()
        for r in ([O, W] if waagrecht else [N, S]):
            arm(k, r, KB)
        b.vertieft(k)
        # Leitung bis kurz vor die Mitte, dazwischen ein Lichtstreifen
        l = maske()
        for r in ([O, W] if waagrecht else [N, S]):
            arm(l, r, LB, bis=MI - 18)
        b.leitung(l)
        lm = maske()
        if waagrecht:
            rechteck(lm, MI - 17, MI - 3, MI + 17, MI + 3)
        else:
            rechteck(lm, MI - 3, MI - 17, MI + 3, MI + 17)
        b.erhaben(lm, C1, C2, C0, N1, wurf=False)
        schelle(b, waagrecht, MI - 19)
        schelle(b, waagrecht, MI + 19)
    else:
        kanal_und_leitung(b, [O, W] if waagrecht else [N, S])
        # Lüftungsgehäuse über dem Kanal, Schlitze quer zur Laufrichtung
        m = maske()
        if waagrecht:
            rechteck(m, MI - 11, MI - 10, MI + 11, MI + 10)
        else:
            rechteck(m, MI - 10, MI - 11, MI + 10, MI + 11)
        b.erhaben(m, N4, N5, N3)
        for i in range(-7, 8, 3):
            for j in range(-6, 6):
                x, y = (MI + i, MI + j) if waagrecht else (MI + j, MI + i)
                b.set(x, y, N1)
                if waagrecht:
                    b.set(x + 1, y, N3)
                else:
                    b.set(x, y + 1, N3)
    return b.bild()


def ecke(a, c):
    b = Bild(grundplatte())
    kanal_und_leitung(b, [a, c], knick=True)
    return b.bild()


def t_stueck(ohne):
    b = Bild(grundplatte())
    kanal_und_leitung(b, [r for r in (N, O, S, W) if r != ohne])
    verteiler(b)
    return b.bild()


def kreuz():
    b = Bild(grundplatte())
    kanal_und_leitung(b, [N, O, S, W])
    verteiler(b, gross=True)
    return b.bild()


def flaeche():
    return Image.open(V3 / "top_0.png").convert("RGBA")


def stellung(kurz=False):
    """Plattform: abgesetzte Standfläche mit Trittmuster, helle Eckwinkel als Markierung, Lichtmarke vorn.
    `kurz`: für 2D-Felder mit sichtbarer Front (dort zeigt das Spiel nur die oberen 46 px der Oberseite)."""
    b = Bild(grundplatte())
    y0, y1 = (7, 39) if kurz else (9, 53)
    m = maske()
    rechteck(m, 10, y0, 54, y1)
    b.vertieft(m, N3, N4)
    for y in range(y0 + 3, y1 - 2):
        for x in range(13, 52):
            if (x + y) % 6 == 0 and (x - y) % 6 == 0:
                b.set(x, y, N5)
                b.set(x + 1, y, N2)
    # Eckwinkel
    for sx, sy in ((0, 0), (1, 0), (0, 1), (1, 1)):
        x0 = 13 if sx == 0 else 50
        ey = y0 + 3 if sy == 0 else y1 - 4
        dx = 1 if sx == 0 else -1
        dy = 1 if sy == 0 else -1
        for i in range(8 if not kurz else 6):
            for d in range(2):
                b.set(x0 + i * dx, ey + d * dy, N6 if d == 0 else N5)
                b.set(x0 + d * dx, ey + i * dy, N6 if d == 0 else N5)
        b.set(x0, ey, N7)
    # Lichtmarke vorn (zur Front hin, passend zum hellen Leuchtband)
    lm = maske()
    rechteck(lm, MI - 8, y1 + 1, MI + 8, y1 + 5)
    b.erhaben(lm, C1, N7, C2, N1, wurf=False)
    return b.bild()


def tor(waagrecht):
    """Tor im Wall von oben: zwei Pfostenblöcke an den Mauerseiten, dazwischen die Durchfahrt (vertieft, mit
    Laufschienen) und quer darüber das Energietor (Cyan-Linie mit Emittern an den Pfosten).
    `waagrecht`: die Mauer läuft waagrecht (Durchfahrt nach Norden/Süden)."""
    b = Bild(grundplatte())
    gang = maske()
    if waagrecht:
        rechteck(gang, 16, 0, 48, G)
    else:
        rechteck(gang, 0, 16, G, 48)
    b.vertieft(gang, N2, N3)
    # Laufschienen in der Durchfahrt
    for i in range(G):
        for q in (22, 41):
            if waagrecht:
                b.set(q, i, N4)
                b.set(q + 1, i, N1)
            else:
                b.set(i, q, N4)
                b.set(i, q + 1, N1)
    # Pfosten
    for seite in (0, 1):
        m = maske()
        if waagrecht:
            x0 = 3 if seite == 0 else 49
            rechteck(m, x0, 8, x0 + 12, 56)
        else:
            y0 = 3 if seite == 0 else 49
            rechteck(m, 8, y0, 56, y0 + 12)
        b.erhaben(m, N4, N5, N3)
        # Emitter zur Durchfahrt hin
        e = maske()
        if waagrecht:
            ex = x0 + (9 if seite == 0 else 0)
            rechteck(e, ex, MI - 4, ex + 3, MI + 4)
        else:
            ey = y0 + (9 if seite == 0 else 0)
            rechteck(e, MI - 4, ey, MI + 4, ey + 3)
        b.erhaben(e, C1, C2, C0, N1, wurf=False)
        # Warnmarken auf dem Pfosten
        for k in range(3):
            if waagrecht:
                b.set(x0 + 4 + k * 2, 12, N7)
                b.set(x0 + 4 + k * 2, 51, N7)
            else:
                b.set(12, y0 + 4 + k * 2, N7)
                b.set(51, y0 + 4 + k * 2, N7)
    # Energietor quer über die Durchfahrt
    for i in range(16, 48):
        for d in (-1, 0, 1):
            c = C2 if d == 0 else C1
            if (i + d) % 4 == 0 and d != 0:
                c = C0
            if waagrecht:
                b.set(i, MI + d, c)
            else:
                b.set(MI + d, i, c)
    return b.bild()


def stutzen(r):
    """Kanalstück von der Kante (r) mit Flansch – auf Fläche und Stellung, wo ein Kanal ankommt."""
    b = Bild(grundplatte())
    k = maske()
    l = maske()
    arm(k, r, KB, bis=7, rand=0)
    arm(l, r, LB, bis=7)
    b.vertieft(k)
    b.leitung(l)
    f = maske()
    if r in (O, W):
        x0 = 8 if r == W else G - 12
        rechteck(f, x0, MI - KB - 3, x0 + 4, MI + KB + 3)
    else:
        y0 = 8 if r == N else G - 12
        rechteck(f, MI - KB - 3, y0, MI + KB + 3, y0 + 4)
    b.erhaben(f, N5, N6, N4)
    # nur den Stutzen behalten (Kanal, Lippe, Flansch und Schatten), Rest durchsichtig
    grund = grundplatte()
    out = Image.new("RGBA", (G, G))
    nah = maske()
    if r == W:
        rechteck(nah, 0, MI - KB - 4, 14, MI + KB + 5)
    elif r == O:
        rechteck(nah, G - 14, MI - KB - 4, G, MI + KB + 5)
    elif r == N:
        rechteck(nah, MI - KB - 4, 0, MI + KB + 5, 14)
    else:
        rechteck(nah, MI - KB - 4, G - 14, MI + KB + 5, G)
    for y in range(G):
        for x in range(G):
            if nah[y][x] and b.p[y][x] != grund[y][x]:
                out.putpixel((x, y), b.p[y][x])
    return out


def bruestung_2d():
    """Brüstung vor der Truppe in 2D (52×16, gleiche Lage wie bruestung_v2): Ecksockel, Schutzplatten mit Fugen,
    cyanes Lichtband, schmale Schießscharte in der Mitte."""
    w, h = 52, 16
    im = Image.new("RGBA", (w, h))
    px = im.load()

    def platte(x0, y0, x1, y1, fuge=None):
        for y in range(y0, y1):
            for x in range(x0, x1):
                if x in (x0, x1 - 1) or y in (y0, y1 - 1):
                    c = N1
                elif y == y0 + 1:
                    c = N5
                elif y == y1 - 2 or x == x1 - 2:
                    c = N2
                elif x == x0 + 1:
                    c = N4
                else:
                    c = N3
                px[x, y] = c
        if fuge is not None:
            for y in range(y0 + 2, y1 - 1):
                px[fuge, y] = N2

    platte(9, 4, 25, 16, 17)
    platte(27, 4, 43, 16, 35)
    # Schießscharte: dunkler Schlitz, darunter die Brüstungsbank
    for y in range(4, 11):
        px[25, y] = N0
        px[26, y] = N0
    for y in range(11, 16):
        px[25, y] = N1 if y in (11, 15) else N2
        px[26, y] = N1 if y in (11, 15) else N2
    # Lichtband auf den Platten (zur Front der Stellung passend)
    for x in list(range(10, 24)) + list(range(28, 42)):
        px[x, 7] = C2
        px[x, 8] = C0
    for x in list(range(13, 21)) + list(range(31, 39)):
        px[x, 7] = N7
    # Ecksockel, etwas höher als die Platten
    platte(0, 0, 10, 16)
    platte(42, 0, 52, 16)
    for x0 in (0, 42):
        for y in range(4, 14, 4):
            px[x0 + 2, y] = N6
            px[x0 + 7, y] = N6
        px[x0 + 4, 2] = C2
        px[x0 + 5, 2] = C1
    return im


def bruestung_3d():
    """Plattentextur der 3D-Brüstung (64×32 = 1 × 0,5 Felder): die dunklen Seitenplatten der Mauer (seite3d, Fugen
    und Nieten), helle Oberkante – dunkel gegen die helle Mauerkrone, damit die Deckung lesbar bleibt."""
    quelle = Image.open(V3 / "seite3d.png").convert("RGBA")
    im = quelle.crop((0, 2, G, 34))
    px = im.load()
    for x in range(G):
        px[x, 0] = N4
    return im


def streifen(bilder):
    s = Image.new("RGBA", (G * len(bilder), G))
    for i, im in enumerate(bilder):
        s.paste(im, (i * G, 0))
    return s


def main():
    ziel = V3
    for i, a in enumerate(sys.argv):
        if a == "--ziel":
            ziel = Path(sys.argv[i + 1])
    ziel.mkdir(parents=True, exist_ok=True)
    bilder = {
        "top_einzel": [einzel()],
        "top_ende": [ende(r) for r in (N, O, S, W)],
        "top_gerade": [gerade(True), gerade(False)],
        "top_gerade_akzent": [akzent(True, "lueftung"), akzent(False, "lueftung"), akzent(True, "licht"), akzent(False, "licht")],
        "top_ecke": [ecke(N, O), ecke(O, S), ecke(S, W), ecke(W, N)],
        "top_t": [t_stueck(r) for r in (N, O, S, W)],
        "top_kreuz": [kreuz()],
        "top_flaeche": [flaeche()],
        "top_stellung": [stellung(), stellung(kurz=True)],
        "top_stutzen": [stutzen(r) for r in (N, O, S, W)],
        "top_tor": [tor(True), tor(False)],
    }
    bilder["bruestung"] = [bruestung_2d()]
    bilder["bruestung3d"] = [bruestung_3d()]
    for name, liste in bilder.items():
        im = streifen(liste) if len(liste) > 1 or liste[0].size == (G, G) else liste[0]
        im.save(ziel / (name + ".png"))
        print(name, im.size)


if __name__ == "__main__":
    main()
