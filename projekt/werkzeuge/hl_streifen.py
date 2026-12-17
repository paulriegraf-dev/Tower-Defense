"""Streifen der Schulterfiguren aus einem PixelLab-ZIP bauen (Helden lebendig).

    python werkzeuge/hl_streifen.py <zip> <zielordner> <praefix> "<Animationsname>=<streifen>" ...

Je Zuordnung werden die Richtungen north/north-east/north-west als <praefix><streifen>_<n|ne|nw>.png geschrieben:
die Bilder einer Richtung nebeneinander, quadratische Zellen in Leinwandgröße (nicht skaliert). Ein Bild 0, das nur
die Ausgangshaltung zeigt (keep_first_frame), bleibt dabei – es ist die Ruhe wie in den alten Streifen.
`<streifen>:ohne0` lässt Bild 0 weg (Schleifen wie fall).
"""
import io
import sys
import zipfile

from PIL import Image

RICHTUNG = {"north": "n", "north-east": "ne", "north-west": "nw"}


def main() -> None:
    z = zipfile.ZipFile(sys.argv[1])
    ziel, praefix = sys.argv[2], sys.argv[3]
    namen = z.namelist()
    for zuordnung in sys.argv[4:]:
        anim, streifen = zuordnung.split("=")
        ohne0 = streifen.endswith(":ohne0")
        streifen = streifen.replace(":ohne0", "")
        for richtung, kurz in RICHTUNG.items():
            teil = "/animations/%s/%s/" % (anim, richtung)
            bilder = sorted(n for n in namen if teil in n and n.endswith(".png"))
            if ohne0:
                bilder = bilder[1:]
            if not bilder:
                print("FEHLT", anim, richtung)
                continue
            ims = [Image.open(io.BytesIO(z.read(b))).convert("RGBA") for b in bilder]
            zelle = max(max(i.size) for i in ims)
            s = Image.new("RGBA", (zelle * len(ims), zelle))
            for k, i in enumerate(ims):
                s.paste(i, (k * zelle + (zelle - i.width) // 2, (zelle - i.height) // 2))
            pfad = "%s/%s%s_%s.png" % (ziel, praefix, streifen, kurz)
            s.save(pfad)
            print(pfad, len(ims), "Bilder", zelle)


if __name__ == "__main__":
    main()
