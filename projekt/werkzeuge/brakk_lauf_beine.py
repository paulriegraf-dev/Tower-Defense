"""Brakks Rückenlauf in der Schultersicht: kürzt den Umhang und zeichnet darunter sichtbare Beine (ein Laufzyklus
aus 6 Bildern: 0-2 steht das rechte Bein, 3-5 das linke, das andere schwingt mit hochgezogener Ferse).
Liest den Ausgangsstreifen aus Git (Stand vor dem ersten Lauf), damit mehrfaches Ausführen nichts doppelt kürzt.
Aufruf: python werkzeuge/brakk_lauf_beine.py <commit>"""
import io, subprocess, sys
from PIL import Image

ORT = "assets/neu/ego/brakk_tp/brakk_"
K, D, M, H, S = (0, 0, 0, 255), (38, 35, 60, 255), (62, 62, 94, 255), (120, 130, 152, 255), (84, 74, 80, 255)
C = (79, 196, 226, 255)
HUB = [5, 10, 6]                  # so hoch ist der schwingende Fuß je Bild
VOR = [2, 0, -1]                  # Standbein: Fuß wandert unter dem Körper durch (Bildpunkte tiefer/höher)
SCHWUNG = [-3, 0, 3]              # Umhangsaum schwingt seitlich mit


def lila(p):
    r, g, b, a = p
    return a > 127 and b > g + 22 and r > g + 14


def hell(p):
    return p[3] > 127 and max(p[:3]) > 24


def bein(bild, x, oben, unten, steht, hub):
    """Ein Bein von hinten: x = Mitte, oben = unter dem Umhang, unten = Sohle des Standbeins."""
    px = bild.load()
    def zeile(y, a, b, farben):
        if not 0 <= y < bild.height:
            return
        for i, xx in enumerate(range(a, b + 1)):
            px[xx, y] = K if xx in (a, b) else farben[min(i - 1, len(farben) - 1)]
    if steht:
        knie = oben + (unten - oben) * 2 // 5
        for y in range(oben, unten + 1):
            if y < knie:
                zeile(y, x - 5, x + 4, [M, H, M, M, D, D, D, D])
            elif y < knie + 2:
                zeile(y, x - 4, x + 4, [H, C, M, D, D, D, D])
            elif y < unten - 6:
                zeile(y, x - 4, x + 4, [M, H, M, D, D, D, D])
            elif y < unten - 1:
                zeile(y, x - 5, x + 5, [H, M, M, D, D, D, D, D, D])
            elif y == unten - 1:
                zeile(y, x - 5, x + 5, [S] * 9)
            else:
                for xx in range(x - 5, x + 6):
                    px[xx, y] = K
    else:                          # Knie nach vorn, Unterschenkel zeigt nach hinten: Sohle im Bild
        sohle = unten - hub
        for y in range(oben, sohle - 7):
            zeile(y, x - 4, x + 4, [M, M, D, D, D, D, D])
        for i, (a, b) in enumerate([(3, 3), (4, 4), (5, 5), (5, 5), (5, 5), (5, 5), (4, 4), (3, 3)]):
            y = sohle - 7 + i
            if i in (0, 7):
                for xx in range(x - a, x + b + 1):
                    px[xx, y] = K
            else:
                zeile(y, x - a, x + b, [H, S, S, S, S, S, M] if i in (2, 4) else [M, S, S, S, S, S, D])


def rechne(name, commit, saum_alt, saum_neu, ab, sohle, mitte):
    roh = subprocess.run(["git", "show", f"{commit}:{ORT}{name}.png"], capture_output=True, check=True).stdout
    alt = Image.open(io.BytesIO(roh)).convert("RGBA")
    z = alt.height
    aus = Image.new("RGBA", alt.size)
    for i in range(alt.width // z):
        f = alt.crop((i * z, 0, i * z + z, z))
        p = f.load()
        umhang, rest = Image.new("RGBA", (z, z)), Image.new("RGBA", (z, z))
        u, r = umhang.load(), rest.load()
        for y in range(z):
            for x in range(z):
                if p[x, y][3] < 128:
                    continue
                if y < ab:
                    r[x, y] = p[x, y]
                    continue
                nb = [p[a, b] for a in range(max(0, x - 1), min(z, x + 2)) for b in range(max(0, y - 1), min(z, y + 2))]
                am_arm = any(hell(n) and not lila(n) for n in nb)
                if lila(p[x, y]) or (not hell(p[x, y]) and any(lila(n) for n in nb)):
                    u[x, y] = p[x, y]
                if not lila(p[x, y]) and am_arm and y < saum_alt - 6:
                    r[x, y] = p[x, y]
        bild = Image.new("RGBA", (z, z))
        j = i % 3
        rechts_steht = i < 3
        for seite in (-1, 1):
            steht = (seite > 0) == rechts_steht
            bein(bild, mitte + seite * (6 if steht else 7), saum_neu - 5, sohle + (VOR[j] if steht else 0) - 1, steht, HUB[j])
        hoch = saum_neu - ab
        kurz = Image.new("RGBA", (z, z))
        ku = kurz.load()
        zug = SCHWUNG[j] * (1 if rechts_steht else -1)
        for y in range(hoch + 1):
            q = min(saum_alt, ab + round(y * (saum_alt - ab) / hoch))
            v = round(zug * (y / hoch) ** 2)
            for x in range(z):
                if u[x, q][3] and 0 <= x + v < z:
                    ku[x + v, ab + y] = u[x, q]
        for x in range(z):         # Saum: unten wieder ein dunkler Rand
            spalte = [y for y in range(z) if ku[x, y][3]]
            if spalte and max(spalte) >= saum_neu - 4:
                ku[x, max(spalte)] = K
        bild.alpha_composite(kurz)
        bild.alpha_composite(rest)
        b = bild.load()
        for y in range(1, z - 1):  # einzelne Reste des alten Saums
            for x in range(1, z - 1):
                if b[x, y][3] and sum(b[x + a, y + c][3] > 0 for a in (-1, 0, 1) for c in (-1, 0, 1)) <= 3:
                    b[x, y] = (0, 0, 0, 0)
        aus.paste(bild, (i * z, 0))
    aus.save(f"{ORT}{name}.png")


if __name__ == "__main__":
    stand = sys.argv[1]
    rechne("laufen_n", stand, 69, 60, 42, 78, 48)
    rechne("laufen_ziel_n", stand, 64, 55, 37, 71, 42)
