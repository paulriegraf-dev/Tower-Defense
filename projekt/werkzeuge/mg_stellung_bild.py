"""Setzt das Bild der MG-Stellung (Sonde 7) aus den Einzelbildern zusammen: assets/neu/tuerme/mg_stellung.png.

Raster 80x72, 4 Spalten. Reihenfolge der Zellen (dieselbe wie MgBild.STAENDE in scripts/mg_bild.gd):
  0-3   Sockel je Stufe 0-3 (hinter der Truppe)
  4-18  vor der Truppe: Vorderrand und Anbauteile je Ausbaustand (STAENDE)
  19-33 das Geschuetz dazu (eigene Ebene, damit es beim Schuss zurueckfaehrt)
Aufruf: python werkzeuge/mg_stellung_bild.py
"""
from collections import deque
from PIL import Image, ImageDraw

QUELLE = "Claude outputs/helden-fuehren-1912/mg_entwurf/"
ZIEL = "assets/neu/tuerme/mg_stellung.png"
B, H, RX, RY = 80, 72, 8, 6      # Zelle und Lage des 64er-Bilds darin
STAENDE = ["", "takt", "wucht", "takt+streuung", "takt+lafette", "wucht+streuung", "wucht+lafette",
    "sperrfeuer", "huelsenregen", "leuchtspur", "kuehlkreislauf", "splittergurt", "ladeschuss", "railgun", "ausguck"]
WEG = {"sperrfeuer": "takt+streuung", "huelsenregen": "takt+streuung", "leuchtspur": "takt+lafette",
    "kuehlkreislauf": "takt+lafette", "splittergurt": "wucht+streuung", "ladeschuss": "wucht+streuung",
    "railgun": "wucht+lafette", "ausguck": "wucht+lafette"}
# Innenkante des Vorderrands je Sockel (x, y): alles darunter liegt vor der Truppe
KANTE = [
    [(0, 30), (9, 34), (13, 40), (20, 44), (30, 46), (37, 42), (41, 44), (50, 41), (55, 36), (64, 30)],
    [(0, 28), (13, 33), (18, 40), (30, 41), (46, 41), (53, 34), (64, 28)],
    [(0, 18), (9, 34), (16, 40), (27, 41), (28, 36), (33, 36), (34, 41), (46, 41), (53, 34), (55, 22), (64, 18)],
    [(0, 28), (11, 33), (17, 40), (30, 42), (46, 41), (53, 34), (64, 28)],
]


def lade(n):
    return Image.open(QUELLE + n + ".png").convert("RGBA")


def teil(name, kasten, grund, schwelle=40, klein=7):
    """Was `name` im Kasten (oder Vieleck) gegenueber `grund` Neues zeigt: Loecher gefuellt, Kruemel weg."""
    neu, alt = lade(name), lade(grund)
    n, a = neu.load(), alt.load()
    feld = Image.new("1", (64, 64))
    z = ImageDraw.Draw(feld)
    if len(kasten) == 4 and not isinstance(kasten[0], tuple):
        z.rectangle(kasten, fill=1)
    else:
        z.polygon(kasten, fill=1)
    f = feld.load()
    an = {(x, y) for x in range(64) for y in range(64) if f[x, y] and n[x, y][3] > 128
        and (a[x, y][3] <= 128 or sum(abs(a[x, y][i] - n[x, y][i]) for i in range(3)) > schwelle)}
    rest, gut = set(an), set()
    while rest:
        s = rest.pop(); haufen = {s}; offen = [s]
        while offen:
            x, y = offen.pop()
            for p in [(x + i, y + j) for i in (-1, 0, 1) for j in (-1, 0, 1)]:
                if p in rest:
                    rest.remove(p); haufen.add(p); offen.append(p)
        if len(haufen) >= klein:
            gut |= haufen
    aussen, offen = {(-1, -1)}, deque([(-1, -1)])
    while offen:
        x, y = offen.popleft()
        for p in ((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)):
            if -1 <= p[0] <= 64 and -1 <= p[1] <= 64 and p not in aussen and p not in gut:
                aussen.add(p); offen.append(p)
    o = Image.new("RGBA", (64, 64)); m = o.load()
    for x in range(64):
        for y in range(64):
            if (x, y) not in aussen and n[x, y][3] > 128:
                m[x, y] = n[x, y][:3] + (255,)
    return o


def vorderrand(stufe):
    e = lade("e%d" % stufe)
    maske = Image.new("L", (64, 64))
    ImageDraw.Draw(maske).polygon(KANTE[stufe] + [(64, 64), (0, 64)], fill=255)
    o = Image.new("RGBA", (64, 64))
    o.paste(e, (0, 0), maske)
    return o


def faerbe(bild, regel):
    o = bild.copy(); m = o.load()
    for x in range(64):
        for y in range(64):
            if m[x, y][3]:
                m[x, y] = regel(x, y, m[x, y])
    return o


GESCHUETZ = {
    "": teil("nest_leer", [(0, 18), (34, 18), (34, 31), (31, 31), (31, 42), (17, 42), (17, 34), (0, 34)], "e0"),
    "streuung": teil("p_streuung", [(0, 18), (34, 18), (34, 31), (31, 31), (31, 42), (17, 42), (17, 34), (0, 36)], "e0"),
    "lafette": teil("p_lafette", [(0, 14), (39, 14), (45, 45), (9, 45), (9, 34), (0, 30)], "e0"),
}
DOPPEL = teil("p_sperrfeuer", [(0, 18), (34, 18), (34, 31), (31, 31), (31, 42), (17, 42), (17, 36), (0, 36)], "e0")
SCHIENEN = teil("p_railgun", (0, 21, 27, 32), "nest_leer")
GURT = teil("nest_leer", [(27, 26), (34, 26), (41, 38), (41, 42), (33, 42), (27, 32)], "e0")
KISTE = teil("nest_leer", (36, 31, 50, 42), "e0")
GROSS = teil("p_takt", (23, 24, 60, 63), "nest_leer")
LAEUFE = teil("p_wucht", (15, 43, 34, 57), "nest_leer")
RUTSCHE = teil("p_huelsenregen", (13, 42, 40, 63), "nest_leer")
LAMPE = teil("p_leuchtspur", (2, 33, 19, 53), "nest_leer")
TANK = teil("p_kuehlkreislauf", [(10, 28), (19, 28), (19, 40), (44, 40), (44, 24), (60, 24), (60, 44), (46, 50), (10, 50)], "nest_leer")
SPLITTER = teil("p_splittergurt", (26, 24, 54, 43), "nest_leer")
MOERSER = teil("p_ladeschuss", [(44, 16), (60, 16), (60, 30), (53, 43), (44, 43)], "nest_leer")
MAST = teil("p_ausguck", (47, 5, 59, 32), "nest_leer")
GELB = (255, 226, 74, 255)
ORANGE = (200, 90, 40, 255)


def vorn(stand):
    weg = WEG.get(stand, stand).split("+")
    stufe = 3 if stand in WEG else (0 if stand == "" else len(weg))
    o, g_ebene = Image.new("RGBA", (B, H)), Image.new("RGBA", (B, H))

    def leg(bild, dx=0, dy=0):
        o.alpha_composite(bild, (RX + dx, RY + dy))
        g_ebene.paste((0, 0, 0, 0), (RX + dx, RY + dy), bild)   # was davor liegt, verdeckt das Geschuetz

    def leg_geschuetz(bild, dx=0, dy=0):
        g_ebene.alpha_composite(bild, (RX + dx, RY + dy))

    lauf = weg[1] if len(weg) > 1 else ""
    gross = "takt" in weg
    if not gross and stand != "splittergurt":
        leg(KISTE)
    leg(vorderrand(stufe))
    if "wucht" in weg:
        leg(LAEUFE, -7, 0)
    if stand == "huelsenregen":
        leg(RUTSCHE, -8, 0)
    if stand == "sperrfeuer":
        leg_geschuetz(DOPPEL)
        for y in (23, 24, 25, 30, 31, 32):   # Ring der Streuung an beiden Laeufen
            for x in (9, 10):
                g_ebene.putpixel((RX + x, RY + y), ORANGE)
    else:
        leg_geschuetz(GESCHUETZ[lauf])
    if stand == "railgun":
        leg_geschuetz(SCHIENEN, 0, -3)
    if gross:
        g = GROSS
        if stand == "leuchtspur":
            g = faerbe(g, lambda x, y, f: GELB if f[0] > f[2] + 50 and (x + y) % 5 < 2 else f)
        leg(g, 5, 4)
    elif stand == "splittergurt":
        leg(SPLITTER)
    else:
        leg(GURT)
    if stand == "leuchtspur":
        leg(LAMPE)
    if stand == "kuehlkreislauf":
        leg(TANK, 1, 1)
    if stand == "ladeschuss":
        leg(MOERSER, 4, 2)
    if stand == "ausguck":
        leg(MAST, 3, 2)
    return o, g_ebene


def palette_reduzieren(bild):
    p = Image.open("assets/neu/palette.png").convert("RGBA")
    farben = sorted({f[:3] for f in p.get_flattened_data() if f[3] > 0})
    visier = Image.open("assets/sprites/technogunner.png").convert("RGBA")
    gruen = sorted({f[:3] for f in visier.get_flattened_data() if f[3] > 200 and f[1] > f[0] + 50 and f[1] > f[2] + 30})   # Plasmagruen fehlt der Palette
    cache = {}
    m = bild.load()
    for x in range(bild.width):
        for y in range(bild.height):
            f = m[x, y]
            if f[3] < 128:
                m[x, y] = (0, 0, 0, 0)
                continue
            if f[:3] not in cache:
                # gewichteter Abstand: Gruen zaehlt am meisten, wie das Auge
                cache[f[:3]] = min(gruen if f[1] > f[0] + 60 and f[1] > f[2] + 60 else farben, key=lambda c: 3 * (c[0] - f[0]) ** 2 + 6 * (c[1] - f[1]) ** 2 + 2 * (c[2] - f[2]) ** 2)
            m[x, y] = cache[f[:3]] + (255,)
    return bild


def main():
    zellen = []
    for i in range(4):
        z = Image.new("RGBA", (B, H)); z.alpha_composite(lade("e%d" % i), (RX, RY)); zellen.append(z)
    paare = [vorn(s) for s in STAENDE]
    zellen += [p[0] for p in paare] + [p[1] for p in paare]
    blatt = Image.new("RGBA", (4 * B, 9 * H))
    for i, z in enumerate(zellen):
        blatt.alpha_composite(z, (i % 4 * B, i // 4 * H))
    palette_reduzieren(blatt).save(ZIEL)
    # Nest ohne Ausbau und Truppe als Einzelbild (Uebersicht, Menues) und als Symbol der Bauleiste
    offen = Image.new("RGBA", (B, H))
    offen.alpha_composite(zellen[0]); offen.alpha_composite(zellen[4]); offen.alpha_composite(zellen[19])
    offen = palette_reduzieren(offen.crop((RX, RY, RX + 64, RY + 64)))
    offen.save("assets/neu/tuerme/mg_nest_offen.png")
    offen.crop((0, 10, 64, 64)).resize((32, 27), Image.NEAREST).crop((0, -3, 32, 29)).save("assets/neu/ui/bau_mg_nest_offen.png")


if __name__ == "__main__":
    main()
