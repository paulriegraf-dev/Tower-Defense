extends SceneTree
## 02.12. (Block N): Bilder aus dem Hangar mit Testdaten – Übersicht, Nahaufnahmen, Erklärfenster, Akten und die Schau nach
## einer Befehl-24-Runde als Einzelbilder (schau_000.png …, 15 je Sekunde). Nur mit Fenster:
##   TD_OFFLINE=1 godot --path . --position 1920,0 --fixed-fps 60 -s werkzeuge/hangarbilder.gd -- <Ordner> [Breite Höhe]
## Schreibt nur user://nemesis_bilder_test*.json (danach gelöscht).

const DATEI := "user://nemesis_bilder_test.json"
var ordner := ""


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	ordner = a[0]
	var g := Vector2i(int(a[1]), int(a[2])) if a.size() > 2 else Vector2i(1920, 1080)
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, true)
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, true)
	DisplayServer.window_set_size(g)
	AudioServer.set_bus_mute(0, true)
	Werte.grafik_neu = true
	Nemesis.datei = DATEI
	_laufen()


func _person(id: int, name: String, beiname: String, art: String, rang: int, mehr: Dictionary = {}) -> Dictionary:
	var p := {"id": id, "name": name, "beiname": beiname, "art": art, "rang": rang, "look": (id * 3) % 10, "faehigkeit": str(NemesisFaehigkeiten.JE_ART[art][id % 2]),
		"staerke": "zaeh", "schwaeche": "feuer", "bilanz": {"er": id % 3, "brakk": (id + 1) % 3}, "chronik": [{"text": "Feldbeförderung: hat Brakks Sprengladung überlebt", "datum": "2026-11-24"}]}
	p.merge(mehr, true)
	return p


func _schreiben(personen: Array, chronik: Array) -> void:
	var f := FileAccess.open(DATEI, FileAccess.WRITE)
	f.store_string(JSON.stringify({"version": 1, "appell_vergeben": true, "personen": personen, "chronik": chronik, "gesehen": ["tumble", "fern", "klettern", "sprengen"]}))
	f.close()


func _warte(n: int) -> void:
	for i in n:
		await process_frame


func _bild(name: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [ordner, name])


func _hangar() -> Hangar:
	var h := Hangar.new()
	root.add_child(h)
	return h


func _waehle(h: Hangar, name: String) -> void:
	for i in h.figuren.size():
		if str(h.figuren[i]["p"]["name"]) == name:
			h.waehle(i)


func _laufen() -> void:
	await _warte(5)
	var ch: Array = [{"text": "Feldbeförderung: hat Brakks Sprengladung überlebt", "datum": "2026-11-24"}, {"text": "hat Brakk erledigt – „Brakks Bezwinger“", "datum": "2026-11-26"}]
	for i in 3:
		ch.append({"text": "von Brakk kampfunfähig geschossen (Bergung %d)" % (i + 1), "datum": "2026-11-27"})
		ch.append({"text": "in den Schild geborgen", "datum": "2026-11-27"})
	ch.append({"text": "3. Bergung – Zusatztitel „Unbelehrbar“", "datum": "2026-11-27"})
	ch.append({"text": "hat sich etwas abgeschaut (kampfunfähig geschossen): Doppelblitz", "datum": "2026-11-28"})
	ch.append({"text": "fordert Brakk heraus", "datum": "2026-12-01"})
	var quill := _person(6, "Quill", "Weitblick", "scharfschuetze", 3, {"titel": ["Brakks Bezwinger", "Unbelehrbar", "Herausforderer"], "angewohnheit": "tumble", "angewohnheit2": "fern",
		"vergeltung": "Lichtsäule", "duell": {"abstand": 7.0, "seite": "links", "je_min": 12.0, "wall": true}, "staerke_bekannt": true, "bilanz": {"er": 3, "brakk": 1}, "chronik": ch})
	var vex := _person(1, "Vex", "der Pünktliche", "technogunner", 1)
	var pell := _person(2, "Pell", "der Entschärfer", "technogunner", 2, {"titel": ["Unbelehrbar"], "angewohnheit": "klettern"})
	var kord := _person(3, "Kord", "Falkenauge", "scharfschuetze", 1)
	var zed := _person(4, "Zed", "der Zähe", "plasmawerfer", 3)
	var taln := _person(5, "Taln", "Befehl ist Befehl", "plasmawerfer", 1)
	var alt: Array = [{"datum": "2026-11-23", "text": "Korporal Brix versetzt", "person": Nemesis.abbild(_person(8, "Brix", "Aschefuß", "plasmawerfer", 3))}]
	_schreiben([vex, pell, kord, zed, taln, quill], alt)
	var h := _hangar()
	await _warte(50)
	await _bild("uebersicht")
	for n: String in ["Pell", "Kord", "Zed", "Quill"]:
		_waehle(h, n)
		await _warte(130)
		await _bild("nah_" + n.to_lower())
	for x: Array in h.tafeln.hilfe_rects.duplicate():
		h._maus = (x[0] as Rect2).get_center()
		await _warte(3)
		await _bild("hilfe_" + str(x[1]).to_lower().replace(" ", "_").replace("ä", "ae"))
	h._maus = Vector2(-100, -100)
	for i in h.figuren.size():
		if str(h.figuren[i]["was"]) == "versetzt":
			h.waehle(i)
	await _warte(130)
	await _bild("nah_versetzt")
	h.akten(true)
	await _warte(20)
	await _bild("akten")
	h.tafeln.akten_wahl = 5
	await _warte(3)
	await _bild("akten_ausloeser")
	h.akten(false)
	h.zu()
	# nach einer Runde: Vex versetzt, Taln ausgeschaltet, Oxa und Ivo neu, Pell und Kord befördert
	alt.append({"datum": "2026-12-02", "text": "Gefreiter Vex versetzt", "person": Nemesis.abbild(vex)})
	alt.append({"datum": "2026-12-02", "text": "Gefreiter Taln endgültig ausgeschaltet", "person": Nemesis.abbild(taln)})
	pell["rang"] = 3
	_schreiben([pell, kord, zed, quill, _person(7, "Oxa", "der Wiedergänger", "technogunner", 1)], alt)
	h = _hangar()
	var n := 0
	await _warte(2)
	while h.schau.laeuft() and n < 200:
		await _bild("schau_%03d" % n)
		await _warte(3)
		n += 1
	await _bild("nach_der_schau")
	h.zu()
	_schreiben([], [])
	h = _hangar()
	await _warte(10)
	await _bild("leer")
	for d: String in [DATEI, HangarSchau.datei()]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(d))
	quit()
