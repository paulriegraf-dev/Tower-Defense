"""Fähigkeitssymbole der Helden im Normalmodus: assets/neu/ui/symbole_held.png, 28 Felder zu 32×32
(brakk, sonde7, irrtuermer, paul; je n, q, e, aura, r; dann die acht Meisterstücke). Vorhandene Symbole des Brakk-Modus werden übernommen, der Rest
ist hier als Pixelbild gezeichnet und sitzt im leeren Sechseckrahmen. Palette: assets/neu/palette.png.
Aufruf: python werkzeuge/heldensymbole.py     Reihenfolge im Spiel: held_stil.gd, symbolbild()."""
from PIL import Image

ECK = Image.open("assets/neu/ego/g/symbole_eckig.png").convert("RGBA")
HELD = Image.open("assets/neu/ego/g/symbole_helden.png").convert("RGBA")
PAUL = Image.open("assets/neu/ego/paul/symbole/symbole_paul.png").convert("RGBA")
FARBE = {"o": "0b0a10", "d": "333e48", "g": "6f8491", "h": "b8c0c6", "w": "ffffff", "c": "70d0da", "k": "3f7c86", "v": "644170",
         "l": "856391", "p": "b08fb0", "b": "e3d4b6", "y": "f0c040", "n": "c87743", "t": "74b3bb", "u": "28153e"}


def feld(blatt, i):
    return blatt.crop((i * 32, 0, i * 32 + 32, 32))


def neu(zeilen, dx=0, dy=0):
    """Pixelbild mittig in den leeren Rahmen, mit 1 px dunkler Kontur."""
    b = feld(ECK, 9).copy()
    w = max(len(z) for z in zeilen)
    x0, y0 = 16 - w // 2 + dx, 16 - len(zeilen) // 2 + dy
    punkte = {(x0 + x, y0 + y): c for y, z in enumerate(zeilen) for x, c in enumerate(z) if c not in ". "}
    for (x, y) in punkte:
        for n in ((x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1)):
            if n not in punkte and 0 <= n[0] < 32 and 0 <= n[1] < 32:
                b.putpixel(n, (11, 10, 16, 255))
    for p, c in punkte.items():
        b.putpixel(p, tuple(int(FARBE[c][i:i + 2], 16) for i in (0, 2, 4)) + (255,))
    return b


BLASTER = [
    "....................c...",
    "...hhhhhhhhhh.....c..c..",
    "..hggggggggggggcc..cc.ww",
    ".hgglllllgdddddcwwwwwwww",
    ".gdglppplgggggdcc..cc.ww",
    ".dddlllllddddd....c..c..",
    ".dvvdddddd..........c...",
    "..dvvd.dkd..............",
    "..dvvd..d...............",
    "..dvvd..................",
    "...ddd.................."]
KLON = [
    "...ppp.......ccc...",
    "..plllp.....cwwwc..",
    "..lllll.....ccccc..",
    "..uccuu.....wkkww..",
    "..vlllv..w..ccccc..",
    "...vvv...ww..ccc...",
    ".lplllpl.wwwcwcccwc",
    ".lvlllvl.ww.ckcccKc".replace("K", "k"),
    ".vuvvvuv.w..ckcccck",
    ".vuvlvuv....ckckcck",
    "..vvuvv......cckcc.",
    "..vu.uv......ck.kc.",
    "..vu.uv......ck.kc.",
    "ggggggggggggggggggg",
    ".dtdtdtdtdtdtdtdtd."]
KOMMANDO = [
    "........w........",
    ".......pwp.......",
    "......pllwp......",
    ".....pllllwp.....",
    "....pllpvllwp....",
    "...pllp...vllp...",
    "...llp.....vll...",
    "...lp...w...vl...",
    ".......pwp.......",
    "......pllwp......",
    ".....pllllwp.....",
    "....pllpvllwp....",
    "...pllp...vllp...",
    "...llp.....vll...",
    "...lp.......vl..."]
NETZ = [
    "........c........",
    ".......cwc.......",
    "....kkk.c.kkk....",
    "..kk....k....kk..",
    ".c......k......c.",
    "cwck....k....kcwc",
    ".c..kk.ccc.kk..c.",
    ".k....chhhc....k.",
    ".k...cchwhcc...k.",
    ".k....chhhc....k.",
    ".c..kk.ccc.kk..c.",
    "cwck....k....kcwc",
    ".c......k......c.",
    "..kk....k....kk..",
    "....kkk.c.kkk....",
    ".......cwc.......",
    "........c........"]
WARTUNG = [
    ".......hhh.......",
    "...gg..ggg..gg...",
    "..gggggggggggg...",
    "..ggggddddgggg...",
    "...ggd....dggw.w.",
    "..ggd......dwh.ww",
    "hggg........whhww",
    "hggg.......whhhw.",
    "hggg......whhw...",
    "..ggd....whhw....",
    "...ggd..whhw.....",
    "..gggggwhhw......",
    "..ggggwhhw.......",
    "...gg.whw........",
    ".......w........."]
UHR = [
    "......yyyyy......",
    "....yybbbbbyy....",
    "...ybb..w..bby...",
    "..yb....w....by..",
    "..yb....w....by..",
    ".yb.....w.....by.",
    ".yb.....w.....by.",
    ".yb..wwww.....by.",
    ".yb...........by.",
    "y.yb.........by..",
    "yyyb.........by..",
    "yyybb.......by...",
    "yyyy.yybbbyy.....",
    ".......yyy......."]

def doppelgaenger():
    """Brakks Kopf und Schulter, dahinter derselbe als Hologramm (brakk_holo.py)."""
    leer = feld(ECK, 9)
    b = leer.copy()
    for blatt, x in (("brakk_holo", 13), ("brakk", 6)):
        kopf = Image.open(f"assets/neu/anfuehrer/{blatt}.png").convert("RGBA").crop((39, 47, 55, 66))
        for yy in range(kopf.height):   # nichts über den Rahmen hinaus
            for xx in range(kopf.width):
                p = kopf.getpixel((xx, yy))
                if p[3] and leer.getpixel((x + xx, 7 + yy)) == leer.getpixel((16, 16)):
                    b.putpixel((x + xx, 7 + yy), p)
    return b


SATZ = [
    neu(BLASTER), feld(ECK, 2), feld(ECK, 4), neu(KOMMANDO, 0, 0), neu(KLON),
    feld(HELD, 0), feld(HELD, 4), feld(HELD, 10), neu(NETZ), feld(HELD, 8),
    feld(HELD, 11), feld(HELD, 13), feld(HELD, 17), neu(WARTUNG), feld(HELD, 18),
    feld(PAUL, 13), feld(PAUL, 15), feld(PAUL, 3), feld(PAUL, 0), neu(UHR),
    # Meisterstücke, Reihenfolge wie MEISTERSTUECKE in held_stil.gd
    doppelgaenger(), feld(HELD, 6), feld(HELD, 7), feld(PAUL, 25), feld(HELD, 21), feld(HELD, 12), feld(PAUL, 12), feld(PAUL, 22)]
aus = Image.new("RGBA", (32 * len(SATZ), 32))
for i, s in enumerate(SATZ):
    aus.paste(s, (i * 32, 0))
aus.save("assets/neu/ui/symbole_held.png")
