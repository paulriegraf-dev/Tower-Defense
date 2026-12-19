"""Hologramm-Blatt für den Doppelgänger (Meisterstück von Brakk): brakk.png und brakk_links.png in einer Violett-Cyan-Reihe nach
Helligkeit, jede vierte Zeile dunkler (Abtastzeilen). Als Blatt statt als Tönung, weil HD-2D Farben über 1 abschneidet
und Brakks dunkle Rüstung getönt im Gras untergeht. Farben: assets/neu/palette.png.
Aufruf: python werkzeuge/brakk_holo.py"""
from PIL import Image

PALETTE = sorted(set(Image.open("assets/neu/palette.png").convert("RGB").get_flattened_data()))
REIHE = ["28153e", "644170", "856391", "b08fb0", "74b3bb", "70d0da", "e5e8e7"]
GRENZEN = [14, 34, 58, 86, 120, 170]


def farbe(h):
    c = tuple(int(h[i:i + 2], 16) for i in (0, 2, 4))
    return min(PALETTE, key=lambda p: sum((a - b) ** 2 for a, b in zip(p, c)))


REIHE = [farbe(h) for h in REIHE]
for von, nach in (("brakk", "brakk_holo"), ("brakk_links", "brakk_holo_links")):
    b = Image.open(f"assets/neu/anfuehrer/{von}.png").convert("RGBA")
    px = b.load()
    for y in range(b.height):
        for x in range(b.width):
            r, g, bl, a = px[x, y]
            if a == 0:
                continue
            hell = (r * 3 + g * 6 + bl) / 10
            i = sum(hell >= s for s in GRENZEN)
            if y % 4 == 3 and i > 1:
                i -= 1
            px[x, y] = REIHE[i] + (a,)
    b.save(f"assets/neu/anfuehrer/{nach}.png")
