"""Hängt die Zeilen STURZFLUG und AUFPRALL an die Boss-Blätter von Sonde 7 und backt das Hitzeflimmern.
  python werkzeuge/sonde_blatt_backen.py <Ordner mit st1_0.png … st4_8.png>
st1 = Flug kopfüber (Seite), st2 = Aufprall (Seite), st3 = Sturz auf den Betrachter (vorn), st4 = Aufprall (vorn)."""
import math, sys
from PIL import Image

Z, ALT = 80, 14
PAL = sorted({c for c in Image.open("assets/neu/palette.png").convert("RGB").getdata()})


def nah(c):
    return min(PAL, key=lambda p: 2 * (p[0] - c[0]) ** 2 + 4 * (p[1] - c[1]) ** 2 + 3 * (p[2] - c[2]) ** 2)


def zelle(pfad):
    im = Image.open(pfad).convert("RGBA")
    p = im.load()
    for y in range(im.height):
        for x in range(im.width):
            r, g, b, a = p[x, y]
            p[x, y] = (*nah((r, g, b)), 255) if a >= 128 else (0, 0, 0, 0)
    return im


for datei, flug, prall in (("sonde_boss", ("st1", range(3, 9)), ("st2", range(3, 9))), ("sonde_boss_front", ("st3", range(2, 8)), ("st4", range(3, 9)))):
    pfad = f"assets/neu/truppen/{datei}.png"
    blatt = Image.open(pfad).convert("RGBA").crop((0, 0, 11 * Z, ALT * Z))
    neu = Image.new("RGBA", (11 * Z, (ALT + 2) * Z))
    neu.paste(blatt, (0, 0))
    for z, (name, bilder) in enumerate((flug, prall)):
        for i, nr in enumerate(bilder):
            neu.paste(zelle(f"{sys.argv[1]}/{name}_{nr}.png"), (i * Z, (ALT + z) * Z))
    neu.save(pfad)

# Hitzeflimmern unter den Düsen: sechs Bilder, senkrechte Schlieren, die nach unten laufen
B, H, N = 32, 36, 6
f = Image.new("RGBA", (B * N, H))
p = f.load()
hell = nah((200, 240, 245))
for n in range(N):
    for x0 in (7, 12, 16, 20, 25):
        for y in range(H):
            lauf = (y * 2 + n * 12 + x0 * 7) % (N * 12)
            if lauf < 40 and (y + x0) % 3 != 0:
                x = x0 + round(1.6 * math.sin(y * 0.55 - n * math.tau / N + x0))
                p[n * B + x, y] = (*hell, 90 if y < H * 0.6 else 50)
f.save("assets/neu/fx/boss/hitze.png")
