"""Baut das Blatt eines Helden (Normalmodus) aus PixelLab-Bildern.

  python werkzeuge/heldenblatt.py <plan.json>

plan: {"ziel": blatt.png, "ziel_links": optional, "zelle": 88, "fuss": 86,
       "reihen": [{"bilder": [pfad, ...], "ref": pfad, "spiegeln": bool, "dx": Versatz oder Liste je Bild} | {"blatt": png, "reihe": n, "anzahl": k, "zelle": 56, "fuss": 54}]}
Jede Reihe wird über ihr Bezugsbild (ref, Bild 0 der Animation) ausgerichtet: Die Füße stehen in Zeile `fuss`, die Beine
waagrecht mittig. Danach auf assets/neu/palette.png (plus Hauttöne) reduziert. Mit "ziel_links" entsteht ein zweites
Blatt ohne Scope-Korrektur: Brakk trägt sein Scope am linken Auge, beim Blick nach rechts ist es nicht zu sehen.
"""
import colorsys
import json
import sys

from PIL import Image

HAUT = ["f0beb1", "e49d7c", "c27968", "a45758", "481824", "d2d0d2", "b1b1b5"]


def rgb(h):
    return tuple(int(h[i:i + 2], 16) for i in (0, 2, 4))


def palette():
    p = Image.open("assets/neu/palette.png").convert("RGB")
    f = {p.getpixel((x, y)) for x in range(p.width) for y in range(p.height)}
    return list(f | {rgb(h) for h in HAUT})


_merk = {}


def naechste(c, pal):
    if c not in _merk:
        def d(q):
            m = (c[0] + q[0]) / 2
            return (2 + m / 256) * (c[0] - q[0]) ** 2 + 4 * (c[1] - q[1]) ** 2 + (2 + (255 - m) / 256) * (c[2] - q[2]) ** 2
        _merk[c] = min(pal, key=d)
    return _merk[c]


def bezug(im):
    """(Beinmitte x, unterste Zeile) des Bezugsbilds."""
    b = im.getbbox()
    xs = [x for y in range(b[3] - 5, b[3]) for x in range(im.width) if im.getpixel((x, y))[3] > 100]
    return (min(xs) + max(xs)) / 2, b[3] - 1


def ohne_scope(im):
    """Türkis im Gesicht (umgeben von Haut) durch Auge und Haut ersetzen."""
    a = im.copy()
    px = im.load()

    def ton(x, y):
        if not (0 <= x < im.width and 0 <= y < im.height) or px[x, y][3] < 100:
            return None
        return colorsys.rgb_to_hsv(*[v / 255 for v in px[x, y][:3]])

    def haut(t):
        return t is not None and (t[0] < 0.09 or t[0] > 0.97) and t[1] > 0.12 and t[2] > 0.5

    for y in range(im.height):
        for x in range(im.width):
            t = ton(x, y)
            if t is None or not (0.44 < t[0] < 0.64 and t[1] > 0.14 and t[2] > 0.25):
                continue
            n = sum(haut(ton(x + i, y + j)) for i in range(-2, 3) for j in range(-2, 3))
            if n >= 3:
                a.putpixel((x, y), (rgb("481824") if t[2] > 0.85 else rgb("e49d7c")) + (255,))
    return a


def reihe(r, zelle, fuss):
    aus = []
    if "blatt" in r:
        b = Image.open(r["blatt"]).convert("RGBA")
        c = r["zelle"]
        for i in r.get("wahl", range(r.get("anzahl", 0))):
            z = Image.new("RGBA", (zelle, zelle))
            z.paste(b.crop((i * c, r["reihe"] * c, (i + 1) * c, (r["reihe"] + 1) * c)), ((zelle - c) // 2, fuss - r["fuss"]))
            aus.append(z)
        return aus
    ref = Image.open(r["ref"]).convert("RGBA")
    sp = r.get("spiegeln", False)
    if sp:
        ref = ref.transpose(0)
    mx, my = bezug(ref)
    for i, p in enumerate(r["bilder"]):
        im = Image.open(p).convert("RGBA")
        if sp:
            im = im.transpose(0)
        z = Image.new("RGBA", (zelle, zelle))
        z.paste(im, (round(zelle / 2 - mx) + (r["dx"][i] if isinstance(r.get("dx"), list) else r.get("dx", 0)), fuss - my + r.get("dy", 0)))
        aus.append(z)
    return aus


def reduziere(im, pal):
    for y in range(im.height):
        for x in range(im.width):
            p = im.getpixel((x, y))
            im.putpixel((x, y), naechste(p[:3], pal) + (255,) if p[3] > 127 else (0, 0, 0, 0))
    return im


def baue(plan):
    z, f, pal = plan["zelle"], plan["fuss"], palette()
    zeilen = [reihe(r, z, f) for r in plan["reihen"]]
    n = max(len(r) for r in zeilen)
    for ziel, links in ((plan["ziel"], False), (plan.get("ziel_links"), True)):
        if ziel is None:
            continue
        o = Image.new("RGBA", (n * z, len(zeilen) * z))
        for y, r in enumerate(zeilen):
            for x, im in enumerate(r):
                if plan.get("ziel_links") and not links:
                    im = ohne_scope(im)
                roh = "blatt" in plan["reihen"][y]
                im = im if roh else reduziere(im.copy(), pal)
                for alt, neu in plan.get("umfaerben", {}).items():
                    im.putdata([rgb(neu) + (255,) if q[:3] == rgb(alt) and q[3] else q for q in im.getdata()])
                o.paste(im, (x * z, y * z))
        o.save(ziel)
    print(plan["ziel"], o.size, "bilder", [len(r) for r in zeilen])


baue(json.load(open(sys.argv[1], encoding="utf-8")))
