#!/usr/bin/env python3
"""9.12. (Paul): Display der PliPlop-Pfadblätter einmessen – für das Gesicht aus Code (PliplopBild.gesicht_blatt).

Für jedes Blatt assets/neu/tuerme/pliplop/pliplop_<pfad><1-3>_<art>.png werden in den Zeilen mit Display (S = 0, SW = 7)
je Bild die dunklen Display-Pixel gesucht (zusammenhängend, dunkel oder Cyan, im Kopfbereich) und das größte Rechteck
darin. Ergebnis:
  pliplop_display.png   Maske je Bild (Display-Pixel in BG-Farbe), Zeile (2 * Blatt + 0|1) * 64, Spalte = Bild
  pliplop_display.json  {"blaetter": [...], "rechteck": {blatt: {"0": [[x,y,w,h]|null × 7], "7": [...]}}}
Aufruf nach neuen Blättern:  python3 werkzeuge/pliplop_display.py
"""
import json, os, re
from collections import deque
import numpy as np
from PIL import Image

ORDNER = os.path.join(os.path.dirname(__file__), "..", "assets", "neu", "tuerme", "pliplop")
ERWARTET = {0: (35, 21), 7: (25, 22)}   # ungefähre Displaymitte je Zeile
BG = (11, 7, 22, 255)


def maske(a):
	r, g, b, al = [a[..., i].astype(int) for i in range(4)]
	return ((al > 0) & (r + g + b < 95)) | ((al > 0) & (g > 140) & (b > 140) & (r < 170))


def groesstes_rechteck(m):
	h, w = m.shape
	best = (0, None)
	hoehe = [0] * w
	for y in range(h):
		for x in range(w):
			hoehe[x] = hoehe[x] + 1 if m[y, x] else 0
		st = []
		for x in range(w + 1):
			cur = hoehe[x] if x < w else 0
			s = x
			while st and st[-1][1] >= cur:
				s, hh = st.pop()
				sc = min(hh, 8) * min(x - s, 12) + 0.01 * hh * (x - s)   # Gesicht ist 12 × 8: breit vor hoch
				if sc > best[0]:
					best = (sc, (s, y - hh + 1, x - s, hh))
			st.append((s, cur))
	return best


def finde(fr, zeile):
	m = maske(fr)
	fenster = np.zeros_like(m)
	fenster[6:38, 12:52] = True
	m = m & fenster
	lab = np.zeros(m.shape, int)
	n = 0
	teile = []
	for y in range(64):
		for x in range(64):
			if m[y, x] and not lab[y, x]:
				n += 1
				q = deque([(y, x)])
				lab[y, x] = n
				zahl = 0
				while q:
					cy, cx = q.popleft()
					zahl += 1
					for dy, dx in ((1, 0), (-1, 0), (0, 1), (0, -1)):
						ny, nx = cy + dy, cx + dx
						if 0 <= ny < 64 and 0 <= nx < 64 and m[ny, nx] and not lab[ny, nx]:
							lab[ny, nx] = n
							q.append((ny, nx))
				teile.append((n, zahl))
	best = None
	ex, ey = ERWARTET[zeile]
	for k, zahl in teile:
		if zahl < 25:
			continue
		sc, r = groesstes_rechteck(lab == k)
		if r is None or r[2] < 6 or r[3] < 5:
			continue
		cx, cy = r[0] + r[2] / 2, r[1] + r[3] / 2
		sc -= 2 * (abs(cx - ex) + abs(cy - ey))
		if best is None or sc > best[0]:
			best = (sc, r, k)
	if best is None:
		return None, None
	x, y, w, h = best[1]
	rand = np.zeros_like(m)
	rand[max(0, y - 2):y + h + 2, max(0, x - 2):x + w + 2] = True
	return [int(v) for v in best[1]], (lab == best[2]) & rand


def main():
	blaetter = sorted(f[:-4] for f in os.listdir(ORDNER) if re.match(r"pliplop_[a-z]+[123]_(rollen|schuss|stuetzen)\.png$", f))
	atlas = np.zeros((len(blaetter) * 128, 448, 4), np.uint8)
	rechteck = {}
	for i, name in enumerate(blaetter):
		a = np.array(Image.open(os.path.join(ORDNER, name + ".png")).convert("RGBA"))
		rechteck[name] = {}
		for j, zeile in enumerate((0, 7)):
			liste = []
			for sp in range(7):
				fr = a[zeile * 64:zeile * 64 + 64, sp * 64:sp * 64 + 64]
				r, farbe = finde(fr, zeile)
				liste.append(r)
				if r is not None:
					feld = atlas[(i * 2 + j) * 64:(i * 2 + j) * 64 + 64, sp * 64:sp * 64 + 64]
					feld[farbe] = BG
			rechteck[name][str(zeile)] = liste
	Image.fromarray(atlas).save(os.path.join(ORDNER, "pliplop_display.png"))
	with open(os.path.join(ORDNER, "pliplop_display.json"), "w") as f:
		json.dump({"blaetter": blaetter, "rechteck": rechteck}, f, separators=(",", ":"))
	ohne = sum(1 for n in rechteck for z in rechteck[n] for r in rechteck[n][z] if r is None)
	print("Blätter:", len(blaetter), "– Bilder ohne Display:", ohne)


if __name__ == "__main__":
	main()
