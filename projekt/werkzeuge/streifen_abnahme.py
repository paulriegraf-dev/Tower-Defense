"""Abnahme der Schulter-Streifen (Helden lebendig): jeder Streifen eines Helden muss ins Spiel passen.

    python werkzeuge/streifen_abnahme.py

Je Held aus Werte.SCHULTER_BILDER (Ordner/Präfix hier gespiegelt): Breite = Vielfaches der Höhe (quadratische
Zellen), kein leeres Bild, Figur höchstens 25 % größer oder kleiner als im Stehen (Luft/Fallen/Rolle ausgenommen),
Füße im Laufen
springen höchstens 6 Bildpunkte (Laufschritt mit Flugphase) (sonst hüpft die Figur), alle drei Richtungen
vorhanden. Gibt „ABNAHME OK“ oder die Fehler aus.
"""
import glob
import os

from PIL import Image

HELDEN = {
    "paul": "assets/neu/ego/paul/paul_",
    "brakk": "assets/neu/ego/brakk_tp/brakk_",
    "sonde7": "assets/neu/ego/sonde_tp/sonde_",
    "irrtuermer": "assets/neu/ego/irrtuermer_tp/irrtuermer_",
}
FREI = ("sprung", "fall", "landung", "fallen", "rolle", "treffer", "schweben", "schub", "klinge", "schild")   # Effekt oder Pose ragt heraus


def masse(pfad):
    im = Image.open(pfad).convert("RGBA")
    z = im.height
    aus = []
    for b in range(im.width // z):
        r = im.crop((b * z, 0, b * z + z, z)).getbbox()
        aus.append(None if r is None else (r[3] - r[1], r[3] - z / 2))
    return im.width % z == 0, aus


fehler = []
for held, praefix in HELDEN.items():
    steh = praefix + "stehen_n.png"
    _, m = masse(steh)
    hoehe, fuss = m[0]
    namen = {}
    for p in sorted(glob.glob(praefix + "*_n*.png")):
        name = os.path.basename(p)[len(os.path.basename(praefix)):-4]
        if name.startswith("quelle"):
            continue
        quad, m = masse(p)
        if not quad:
            fehler.append("%s: keine quadratischen Zellen" % p)
        if any(x is None for x in m):
            fehler.append("%s: leeres Bild" % p)
            continue
        art = name.rsplit("_", 1)[0]
        namen.setdefault(art, set()).add(name.rsplit("_", 1)[1])
        if not art.startswith(FREI):
            groesste = max(x[0] for x in m)
            if abs(groesste - hoehe) > hoehe * 0.25:
                fehler.append("%s: Figur %d statt ~%d Bildpunkte hoch" % (p, groesste, hoehe))
        if art.startswith("laufen"):
            fl = [x[1] for x in m]
            if max(fl) - min(fl) > 6:   # das Spiel stellt jeden Streifen auf seine tiefste Fußlinie
                fehler.append("%s: Füße springen um %.0f Bildpunkte" % (p, max(fl) - min(fl)))
    for art, r in namen.items():
        if art != "stehen" and r != {"n", "ne", "nw"}:
            fehler.append("%s %s: Richtungen %s" % (held, art, sorted(r)))
print("ABNAHME OK" if not fehler else "ABNAHME FEHLER\n" + "\n".join(fehler))
