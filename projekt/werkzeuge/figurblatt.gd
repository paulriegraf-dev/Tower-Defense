extends SceneTree
## 7.12. (Block F1): Blätter der Figuren Sonde 7 und Irrtürmer aus den fertigen Streifen bauen.
##   godot --headless --path . -s werkzeuge/figurblatt.gd
## Quelle: assets/neu/anfuehrer/streifen/<figur>_<animation>.png (eine Zeile je Animation, Blick nach rechts,
## 48er bzw. 56er Zellen). Ziel: assets/neu/anfuehrer/<figur>.png mit einheitlicher Zelle 56, eine Zeile je Animation
## in der Reihenfolge von Figur (Stehen, Laufen, Angriff, Q, E, R), nur die ausgewählten Bilder.
## Jedes Bild wird so eingesetzt, dass die Füße (unterste deckende Zeile des Streifens) in Zeile FUSS stehen und die
## Beine waagrecht mittig sitzen. Nicht auf die Palette reduziert: Die Streifen sind schon fast Palette, die Reduktion
## färbte aber die Haut des Irrtürmers orange (Waffenakzent) – darum bleiben die Farben der Streifen.
## Die Bildzahlen je Zeile stehen danach in Werte.FIGUR_SONDE7 / FIGUR_IRRTUERMER ("bilder") – hier ausgegeben.

const ZELLE := 56
const FUSS := 54            # unterste Zeile der Füße im 56er-Feld (wie Brakk: eine Zeile Luft darunter)
const QUELLE := "res://assets/neu/anfuehrer/streifen/"
const ZIEL := "res://assets/neu/anfuehrer/"

## Je Figur die Zeilen: [Streifen, ausgewählte Bilder (1-basiert, leer = alle)]. Auswahl laut Paul 7.12.
const BLAETTER := {
	"sonde7": [["stehen", [1, 6, 7]], ["laufen", []], ["angriff", []], ["q_schrotflinte", []], ["e_heilpuls", []], ["r_schweben", [3, 4]]],
	"irrtuermer": [["stehen", [1, 2, 6, 7]], ["laufen", []], ["angriff", [1, 2, 3, 7]], ["q_ueberladung", []], ["e_beschwoeren", []], ["r_grosser_plop", []]],
}


func _initialize() -> void:
	for figur: String in BLAETTER:
		var zeilen: Array = BLAETTER[figur]
		var bilder: Array[int] = []
		var streifen: Array[Image] = []
		for z: Array in zeilen:
			var s := Image.load_from_file(ProjectSettings.globalize_path(QUELLE + "%s_%s.png" % [figur, z[0]]))
			s.convert(Image.FORMAT_RGBA8)
			streifen.append(s)
			var n := s.get_width() / s.get_height()
			bilder.append(n if (z[1] as Array).is_empty() else (z[1] as Array).size())
		var breite: int = bilder.max()
		var blatt := Image.create(breite * ZELLE, zeilen.size() * ZELLE, false, Image.FORMAT_RGBA8)
		for r in zeilen.size():
			var s := streifen[r]
			var c := s.get_height()
			var n := s.get_width() / c
			var wahl: Array = zeilen[r][1]
			if wahl.is_empty():
				wahl = range(1, n + 1)
			var fuss := _fuss(s, c, n)
			var mitte := _beinmitte(s, c, n, fuss)
			var dx := roundi(ZELLE / 2.0 - mitte)
			var dy := FUSS - fuss
			for i in wahl.size():
				var q := int(wahl[i]) - 1
				blatt.blend_rect(s, Rect2i(q * c, 0, c, c), Vector2i(i * ZELLE + dx, r * ZELLE + dy))
			print("%s %s: %d Bilder, Füße %d → %d, Beine %.1f → %d" % [figur, zeilen[r][0], wahl.size(), fuss, FUSS, mitte, ZELLE / 2])
		blatt.save_png(ProjectSettings.globalize_path(ZIEL + figur + ".png"))
		print("%s: Blatt %d×%d, bilder %s" % [figur, blatt.get_width(), blatt.get_height(), str(bilder)])
	quit()


## Unterste deckende Zeile über alle Bilder eines Streifens.
func _fuss(s: Image, c: int, n: int) -> int:
	var unten := 0
	for i in n:
		for y in c:
			for x in c:
				if s.get_pixel(i * c + x, y).a > 0.16:
					unten = maxi(unten, y)
	return unten


## Waagrechte Mitte der Beine (die 10 Zeilen über den Füßen), Median über die Bilder.
func _beinmitte(s: Image, c: int, n: int, fuss: int) -> float:
	var mitten: Array[float] = []
	for i in n:
		var l := c
		var r := -1
		for y in range(maxi(0, fuss - 10), fuss + 1):
			for x in c:
				if s.get_pixel(i * c + x, y).a > 0.16:
					l = mini(l, x)
					r = maxi(r, x)
		if r >= 0:
			mitten.append((l + r + 1) / 2.0)
	mitten.sort()
	return mitten[mitten.size() / 2] if not mitten.is_empty() else c / 2.0
