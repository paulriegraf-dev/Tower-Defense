class_name TruppenGrafik
## 30.11. (Einheiten-Grafik E1b): Look der Truppen je Stufe-2-Wahl in der neuen Grafik (Kennfarben, STIL.md).
## Gilt nur mit Stufen v2 (die Daten tragen dann `wahl2`). Ohne Wahl und wenn ein Bild fehlt, bleibt alles wie bisher.
## Aufgerufen aus werte.gd (grafik_einheit), einheit.gd (Stellung) und figur.gd (Textur, Wartebilder).

const PFAD := "res://assets/neu/truppen/"

## Stufe 2: eigenes Blatt je Wahl statt `<kurz>_s2` (Zeilenaufbau und Treffer-Bilder wie das Vorbild)
const STUFE_2 := {
	"panzerknacker": "gun_s2_panzerknacker", "sperrfeuer": "gun_s2_sperrfeuer",
	"lafette": "gun_s2_lafette", "feuerleitung": "gun_s2_feuerleitung",
	"rhythmus": "sni_s2_rhythmus", "kaliber": "sni_s2_kaliber",
	"spaeher": "sni_s2_spaeher", "spaeher_turm": "sni_s2_spaeher_turm",
	"ueberladung": "pla_s2_ueberladung", "ionisierung": "pla_s2_ionisierung",
	"rueckstoss": "pla_s2_rueckstoss", "plasmaleitung": "pla_s2_plasmaleitung",
}
## Stufe 3: neuere Fassung eines Blatts (Treffer-Bilder wie das Vorbild)
const STUFE_3_NEU := {"gun_minigun": "gun_minigun_v2", "sni_markierung": "sni_markierung_v2"}

## Stellung: Blatt je Stufe-2-Wahl bzw. Stufe-3-Fähigkeit (Zeile 0/1 Warten, Zeile 2 Schuss mit 8 Bildern)
const STELLUNG := {
	"technogunner": {
		"panzerknacker": "technogunner_stellung_panzerknacker", "sperrfeuer": "technogunner_stellung_sperrfeuer",
		"lafette": "technogunner_stellung_lafette", "feuerleitung": "technogunner_stellung_feuerleitung",
		"feuerteam": "technogunner_stellung_feuerteam", "minigun": "technogunner_stellung_minigun",
	},
	"scharfschuetze": {
		"rhythmus": "scharfschuetze_stellung_rhythmus", "kaliber": "scharfschuetze_stellung_kaliber",
		"spaeher": "scharfschuetze_stellung_spaeher", "spaeher_turm": "scharfschuetze_stellung_spaeher_turm",
		"markierung": "scharfschuetze_stellung_markierung",
		"laser": "scharfschuetze_stellung_laser", "durchschuss": "scharfschuetze_stellung_durchschuss",   # 2.12. (Block Q)
	},
	"plasmawerfer": {
		"ueberladung": "plasmawerfer_stellung_ueberladung", "ionisierung": "plasmawerfer_stellung_ionisierung",
		"rueckstoss": "plasmawerfer_stellung_rueckstoss", "plasmaleitung": "plasmawerfer_stellung_plasmaleitung",
		"plasmagel": "plasmawerfer_stellung_plasmagel",
		"brandfeld": "plasmawerfer_stellung_brandfeld", "abpraller": "plasmawerfer_stellung_abpraller",   # 2.12. (Block Q)
	},
}

## Kennfarbe der Stufe-2-Wahl (dunkler, mittlerer, heller Ton aus palette.png). Welche Pixel sie trägt, sagt die Maske
## `masken/<blatt>_kenn.png` (weiß = umfärben): beim Technogunner der Helmkamm der Stufe 3, beim Scharfschützen das
## Visier-Leuchten, beim Plasmawerfer die Glaskuppel (Stufe 2 und 3; kein Kamm, Paul 30.11.). Blätter ohne Maske
## bleiben, wie sie sind.
const KENNFARBE := {
	"panzerknacker": ["a17045", "c87743", "e8945a"],   # Orange: Wucht
	"sperrfeuer": ["3f7c86", "74b3bb", "70d0da"],      # Cyan: Takt
	"lafette": ["856391", "b08fb0", "b08fb0"],         # Hellviolett: Stellung
	"feuerleitung": ["6f8491", "8a949f", "b8c0c6"],    # Stahlhell: Verbund
	"kaliber": ["a17045", "c87743", "e8945a"],
	"rhythmus": ["3f7c86", "74b3bb", "70d0da"],
	"spaeher": ["856391", "b08fb0", "b08fb0"],
	"spaeher_turm": ["6f8491", "8a949f", "b8c0c6"],
	"ueberladung": ["a17045", "c87743", "e8945a"],
	"ionisierung": ["3f7c86", "74b3bb", "70d0da"],
	"rueckstoss": ["856391", "b08fb0", "b08fb0"],
	"plasmaleitung": ["6f8491", "8a949f", "b8c0c6"],
}

static var _texturen := {}   # "<blatt>|<wahl>" -> umgefärbte Textur (einmal je Blatt und Wahl)


## Blatt je Wahl einsetzen (für Stufe 2 und 3) und die Kennfarbe vormerken (wirkt nur, wo es eine Maske gibt).
## `n` = Daten aus grafik_einheit.
static func einheit(n: Dictionary, stufe: int) -> void:
	var wahl := str(n.get("wahl2", ""))
	if wahl == "":
		return
	var name := str(n["blatt"]).get_file().get_basename()
	var neu := str(STUFE_2.get(wahl, "")) if stufe == 2 else str(STUFE_3_NEU.get(name, ""))
	if neu != "" and ResourceLoader.exists(PFAD + neu + ".png"):
		n["blatt"] = PFAD + neu + ".png"
	n["kennfarbe"] = wahl


## Stellungs-Haltung nach Stufe, Wahl und Fähigkeit; ohne Ausbau die bisherige `h` (Werte.NEU_HALTUNG).
## 2.12. (Block Q, Paul): jede Stufe ist zu erkennen. Stufe 1 trägt eine Schulterplatte (`<typ>_stellung_1`), Stufe 3 ihr eigenes
## Bild; hat sie keins (Besatzung), das der Stufe-2-Wahl. Ohne Wahl (Brakk-Modus) zeigt Stufe 2 die Schulterplatte.
static func haltung(typ: String, h: Dictionary, stufe: int, faehigkeit: String, wahl: String) -> Dictionary:
	if stufe < 1:
		return h
	var bilder: Dictionary = STELLUNG.get(typ, {})
	var name := str(bilder.get(wahl, typ + "_stellung_1")) if stufe >= 2 else typ + "_stellung_1"
	if stufe >= 3:
		name = str(bilder.get(faehigkeit, name))
	if not ResourceLoader.exists(PFAD + name + ".png"):
		return h
	var n := h.duplicate()
	n["blatt"] = PFAD + name + ".png"
	n["kennfarbe"] = wahl
	return n


## Textur eines Blatts, bei `kennfarbe` mit umgefärbtem Helmkamm (nur wenn es eine Maske gibt).
static func textur(d: Dictionary) -> Texture2D:
	var pfad := str(d["blatt"])
	var tex := load(pfad) as Texture2D
	var wahl := str(d.get("kennfarbe", ""))
	if wahl == "" or not KENNFARBE.has(wahl) or tex == null:
		return tex
	var maske_pfad := PFAD + "masken/" + pfad.get_file().get_basename() + "_kenn.png"
	if not ResourceLoader.exists(maske_pfad):
		return tex
	var schluessel := pfad + "|" + wahl
	if not _texturen.has(schluessel):
		_texturen[schluessel] = ImageTexture.create_from_image(umfaerben(tex.get_image(), (load(maske_pfad) as Texture2D).get_image(), wahl))
	return _texturen[schluessel]


## Maskierte Pixel auf die Töne der Kennfarbe setzen. Weiß in der Maske: die Helligkeit des Originals wählt den Ton;
## Grau gibt ihn vor (dunkel ~25 %, mittel ~50 %, hell ~75 %), z. B. für das an sich dunkle Magenta des Plasmas.
static func umfaerben(bild: Image, maske: Image, wahl: String) -> Image:
	var b := bild.duplicate() as Image
	if b.is_compressed():
		b.decompress()
	b.convert(Image.FORMAT_RGBA8)
	var m := maske.duplicate() as Image
	if m.is_compressed():
		m.decompress()
	m.convert(Image.FORMAT_RGBA8)
	var toene: Array = KENNFARBE[wahl]
	for y in mini(b.get_height(), m.get_height()):
		for x in mini(b.get_width(), m.get_width()):
			var w := m.get_pixel(x, y)
			if w.a < 0.5:
				continue
			var c := b.get_pixel(x, y)
			if c.a <= 0.0:
				continue
			var hell := 0.299 * c.r + 0.587 * c.g + 0.114 * c.b
			var ton := 0 if hell < 0.45 else (1 if hell < 0.7 else 2)
			if w.r < 0.9:
				ton = 0 if w.r < 0.4 else (1 if w.r < 0.6 else 2)
			b.set_pixel(x, y, Color(str(toene[ton])))
	return b


## 30.11. (E3): Besatzung – die Figur ist im Turm unsichtbar, darüber schwebt ihr Zeichen als Hologramm in der
## Kennfarbe (gezeichnet in stufen_zeichen.gd). 13 × 12 Pixel, Blick nach rechts, # = Fläche.
const ZEICHEN := {
	"gun": [   # Technogunner: dicke Minigun vor dem Körper
		"...###.......", "..#####......", "..#..##......", "..#####......", "...###.......", "..#####......",
		".###########.", ".############", ".###########.", "..##.##......", "..##.##......", ".###.###.....",
	],
	"sni": [   # Scharfschütze: Zielfernrohr, langer dünner Lauf
		"...###.......", "..#####......", "..##..#......", "..#####.###..", "...###...#...", "..###########",
		"..#####......", "..#####......", "..#####......", "..##.##......", "..##.##......", ".###.###.....",
	],
	"pla": [   # Plasmawerfer: Tank auf dem Rücken, Düse
		"....###......", "...#####.....", "...##..#.....", "##.#####.....", "##..###......", "##.######....",
		"##.#########.", "##.######.##.", "##.#####.....", "...##.##.....", "...##.##.....", "..###.###....",
	],
}


static func zeichen(wahl: String) -> Array:
	return ZEICHEN.get(str(STUFE_2.get(wahl, "gun")).left(3), ZEICHEN["gun"])


## Ton 0 dunkel, 1 mittel, 2 hell der Kennfarbe; ohne Kennfarbe `sonst`.
static func kennton(wahl: String, ton: int, sonst: Color) -> Color:
	return Color(str(KENNFARBE[wahl][ton])) if KENNFARBE.has(wahl) else sonst


## 30.11. (E3): Leuchtstreifen am Sockel des Formturms in der Kennfarbe seiner Besatzung, solange sie drin ist.
## Welche Pixel, sagt `tuerme/masken/<bild>_licht.png` (weiß = Streifen; ohne Maske bleibt der Turm, wie er ist).
## Einmal je Bild und Wahl umgefärbt. Aufgerufen aus turmbild.gd (_process).
static var _turm_licht := {}

static func turm_licht(tex: Texture2D, k: Karte, z: Vector2i) -> Texture2D:
	if tex == null or k.spiel == null:
		return tex
	var werk: Variant = k.spiel.get("stufenwerk")
	if werk == null:
		return tex
	var e: Variant = (werk as StufenV2).tuerme.get(z)
	if not is_instance_valid(e) or not (e is Einheit) or not (e as Einheit).im_turm() or not KENNFARBE.has((e as Einheit).wahl2):
		return tex
	var wahl := (e as Einheit).wahl2
	var schluessel := "%d|%s" % [tex.get_instance_id(), wahl]
	if not _turm_licht.has(schluessel):
		var maske := tex.resource_path.get_base_dir() + "/masken/" + tex.resource_path.get_file().get_basename() + "_licht.png"
		_turm_licht[schluessel] = ImageTexture.create_from_image(umfaerben(tex.get_image(), (load(maske) as Texture2D).get_image(), wahl)) 			if ResourceLoader.exists(maske) else tex
	return _turm_licht[schluessel]
