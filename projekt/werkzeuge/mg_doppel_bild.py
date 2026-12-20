"""Breiteres Nest fuer den Ausbau "Zweiter Platz": assets/neu/tuerme/mg_doppel.png aus mg_stellung.png.

Raster 96x72, 4 Spalten. Reihenfolge (dieselbe wie MgBild.DOPPEL in scripts/mg_bild.gd):
  0-3  Sockel Stufe 1-3 (Zelle 0 leer, damit Stufe = Nummer)
  4-10 vor der Truppe: Vorderrand und Anbauteile je Ausbaustand
  11-17 das Geschuetz dazu
Der Ring wird in der Mitte um 16 Spalten gestreckt, Kanten und Anbauteile bleiben unverzerrt.
Aufruf: python werkzeuge/mg_doppel_bild.py
"""
from PIL import Image

ALT, ZIEL = "assets/neu/tuerme/mg_stellung.png", "assets/neu/tuerme/mg_doppel.png"
B, H, MEHR = 80, 72, 16
ALTE = ["", "takt", "wucht", "takt+streuung", "takt+lafette", "wucht+streuung", "wucht+lafette",
    "sperrfeuer", "huelsenregen", "leuchtspur", "kuehlkreislauf", "splittergurt", "ladeschuss", "railgun", "ausguck"]
# neuer Stand -> (Vorlage, Trennspalte)
DOPPEL = [("doppel", "", 27), ("doppel+streuung", "wucht+streuung", 33), ("doppel+lafette", "wucht+lafette", 33),
    ("doppel:sperrfeuer", "sperrfeuer", 27), ("doppel:splittergurt", "splittergurt", 33), ("doppel:leuchtspur", "leuchtspur", 33), ("gespann", "railgun", 33)]


def main():
    blatt = Image.open(ALT).convert("RGBA")

    def zelle(nr):
        return blatt.crop((nr % 4 * B, nr // 4 * H, nr % 4 * B + B, nr // 4 * H + H))

    def breit(z, x):
        o = Image.new("RGBA", (B + MEHR, H))
        o.paste(z.crop((0, 0, x, H)), (0, 0))
        for i in range(MEHR):
            o.paste(z.crop((x, 0, x + 1, H)), (x + i, 0))
        o.paste(z.crop((x, 0, B, H)), (x + MEHR, 0))
        return o

    zellen = [Image.new("RGBA", (B + MEHR, H))] + [breit(zelle(i), 33 if i == 3 else 27) for i in (1, 2, 3)]
    zellen += [breit(zelle(4 + ALTE.index(v)), x) for _, v, x in DOPPEL]
    for _, v, _x in DOPPEL:
        g = Image.new("RGBA", (B + MEHR, H))
        g.paste(zelle(19 + ALTE.index(v)), (0, 0))
        zellen.append(g)
    aus = Image.new("RGBA", (4 * (B + MEHR), 5 * H))
    for i, z in enumerate(zellen):
        aus.paste(z, (i % 4 * (B + MEHR), i // 4 * H))
    aus.save(ZIEL)


if __name__ == "__main__":
    main()
