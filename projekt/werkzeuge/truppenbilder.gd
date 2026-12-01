extends SceneTree
## 30.11. (Einheiten-Grafik E1b/E2): Truppe je Stufe-2-Wahl und Stufe 3 – am Boden (Stand, Lauf, Angriff) und in
## der Stellung – als Figuren wie im Spiel (Werte.grafik_einheit, TruppenGrafik.haltung, Figur). Ein Bild, Fenster.
##   TD_OFFLINE=1 godot --path . --windowed --resolution 1920x1000 -s werkzeuge/truppenbilder.gd -- <Ausgabedatei.png> [typ=technogunner|scharfschuetze|plasmawerfer]
## Ohne Stufen v2 (zum Vergleich: so wie bisher): zusätzlich Argument „alt“.

const TYPEN := {
	"technogunner": [["panzerknacker", "sperrfeuer", "lafette", "feuerleitung"], ["bollwerk", "feuerteam", "minigun"]],
	"scharfschuetze": [["rhythmus", "kaliber", "spaeher", "spaeher_turm"], ["durchschuss", "laser", "markierung"]],
	"plasmawerfer": [["ueberladung", "ionisierung", "rueckstoss", "plasmaleitung"], ["abpraller", "brandfeld", "plasmagel"]],
}

var typ := "technogunner"
var WAHLEN: Array = []
var STUFE_3: Array = []

var aus := "user://truppenbilder.png"
var _takt := 0


func _initialize() -> void:
	var alt := false
	for a in OS.get_cmdline_user_args():
		if a == "alt":
			alt = true
		elif a.begins_with("typ="):
			typ = a.get_slice("=", 1)
		else:
			aus = a
	WAHLEN = TYPEN[typ][0]
	STUFE_3 = TYPEN[typ][1]
	Werte.grafik_neu = true
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED   # 1 Pixel = 1 Pixel
	if not alt:
		Werte.experimente_ein()
	var grund := ColorRect.new()
	grund.color = Color8(110, 112, 104)
	grund.size = Vector2(1920, 1000)
	root.add_child(grund)
	# Zeile 0: Stufe 1 und die vier Stufe-2-Wahlen; darunter je Stufe-3-Fähigkeit die vier Kennfarben
	var faelle: Array = [["", 1, ""]]
	for w: String in WAHLEN:
		faelle.append([w, 2, ""])
	for f: String in STUFE_3:
		for w: String in WAHLEN:
			faelle.append([w, 3, f])
	var nr := 0
	for fall: Array in faelle:
		var zeile := 0 if int(fall[1]) < 3 else 1 + STUFE_3.find(str(fall[2]))
		var spalte := nr if zeile == 0 else WAHLEN.find(str(fall[0])) + 1
		nr += 1
		_gruppe(Vector2(10 + spalte * 300, 20 + zeile * 235), str(fall[0]), int(fall[1]), str(fall[2]))


## Vier Figuren nebeneinander: Stand, Lauf, Angriff, Stellung (Angriff)
func _gruppe(ort: Vector2, wahl: String, stufe: int, faehigkeit: String) -> void:
	var d := Werte.grafik_einheit(Werte.einheit_daten(typ, stufe, faehigkeit, wahl), typ, stufe)
	var text := Label.new()
	text.text = "%s %s" % [faehigkeit if stufe >= 3 else ("Stufe 1" if stufe < 2 else "Stufe 2"), wahl]
	text.position = ort
	root.add_child(text)
	for i in (3 if faehigkeit == "bollwerk" else 4):   # Bollwerk nimmt keine Stellung
		var halter := Node2D.new()
		halter.position = ort + Vector2(40 + i * 68 + (20 if i == 3 else 0), 150)
		root.add_child(halter)
		var f := Figur.new()
		halter.add_child(f)
		f.einrichten(d)
		f.set_process(false)
		match i:
			1:
				f.bewegt(true)
				f._zeit = 0.3
			2:
				f.angriff(10.0)
				f._zeit = 0.75
			3:
				f.setze_haltung(TruppenGrafik.haltung(typ, Werte.NEU_HALTUNG[typ], stufe, faehigkeit, str(d.get("wahl2", ""))))
				f.haltung(true)
				f.angriff(10.0)
				f._zeit = 0.75
		f._process(0.0)


func _process(_d: float) -> bool:
	_takt += 1
	if _takt == 10:
		root.get_viewport().get_texture().get_image().save_png(aus)
		print("BILD ", aus)
		return true
	return false
