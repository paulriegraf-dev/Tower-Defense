extends SceneTree
## 25.11. (Paul): Hangar mit 0, 3 und 6 Personen aus einer Testdatei bauen, jede Figur anklicken, Pfeiltasten, Esc.
##
##   godot --headless --path . -s werkzeuge/hangartest.gd
##   TD_OFFLINE=1 godot --path . -s werkzeuge/hangartest.gd -- <Ordner für Bilder>      (Fenster: je Fall ein Bild)
##
## Headless zeichnet Godot nichts, darum gibt es Bilder nur im Fensterlauf. Schreibt nur user://nemesis_hangar_test.json.
## Am Ende „TEST HANGAR OK“ oder die Fehler.

const DATEI := "user://nemesis_hangar_test.json"
const FAELLE := [0, 3, 6]

var fehler: Array[String] = []
var fall := 0
var schritt := 0
var warte := 5
var hangar: Hangar = null
var ordner := ""
var _vorher := ""
var _i := 0
var _zu := false
var _getroffen := 0


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		ordner = args[0]
		DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, true)
		DisplayServer.window_set_position(Vector2i(-5000, 100))
		DisplayServer.window_set_size(Vector2i(1280, 720))
		AudioServer.set_bus_mute(0, true)
	Nemesis.datei = DATEI


func pruefe(ok: bool, text: String) -> void:
	print("%s %s" % ["OK  " if ok else "FEHL", text])
	if not ok:
		fehler.append(text)


func _datei_bauen(n: int) -> void:
	var namen := ["Vex", "Pell", "Kord", "Zed", "Taln", "Quill"]
	var arten := ["technogunner", "technogunner", "scharfschuetze", "plasmawerfer", "plasmawerfer", "scharfschuetze"]
	var beinamen := ["der Pünktliche", "Turbo", "Radar", "Domino", "Befehl ist Befehl", "Kobalt"]   # Spitznamen: alte Tat-Beinamen würde das Lesen umstellen
	var raenge := [1, 2, 1, 3, 1, 4]
	var personen: Array = []
	for i in n:
		var p := {"id": i + 1, "art": arten[i], "rang": raenge[i], "name": namen[i], "beiname": beinamen[i], "look": (i * 3) % 10,
			"faehigkeit": NemesisFaehigkeiten.ziehen(arten[i], "", false), "staerke": "zaeh", "schwaeche": "feuer",
			"staerke_bekannt": i % 2 == 0, "schwaeche_bekannt": false, "bilanz": {"er": i % 3, "brakk": (i + 1) % 3},
			"chronik": [{"zeit": 12.0, "text": "Feldbeförderung: hat Brakks Sprengladung überlebt", "datum": "2026-11-24"}]}
		if i == 1:
			p["titel"] = ["Unbelehrbar"]
			p["taktik"] = {"q": {"flanke": 12.0}, "n": {"flanke": 2}}
		personen.append(p)
	var chronik: Array = []
	if n > 0:
		chronik = [
			{"datum": "2026-11-21", "text": "Gefreiter Ohm ‚der Rest‘ versetzt"},
			{"datum": "2026-11-23", "text": "Korporal Brix ‚Aschefuß‘ versetzt", "person": {"name": "Brix", "beiname": "Aschefuß", "rang": 3, "art": "plasmawerfer", "look": 4, "titel": []}},
			{"datum": "2026-11-24", "text": "Hauptgefreiter Nox ‚Spürnase‘ endgültig ausgeschaltet", "person": {"name": "Nox", "beiname": "Spürnase", "rang": 2, "art": "scharfschuetze", "look": 7, "titel": []}},
		]
	var f := FileAccess.open(DATEI, FileAccess.WRITE)
	f.store_string(JSON.stringify({"version": 1, "appell_vergeben": true, "personen": personen, "chronik": chronik}))
	f.close()
	if FileAccess.file_exists(HangarSchau.datei()):   # 02.12. (N5): jeder Fall wie ein erster Besuch
		DirAccess.remove_absolute(ProjectSettings.globalize_path(HangarSchau.datei()))
	_vorher = FileAccess.get_file_as_string(DATEI)


func _bild(name: String) -> void:
	if ordner == "":
		return
	var img := root.get_texture().get_image()
	img.save_png("%s/%s.png" % [ordner, name])
	print("BILD %s %dx%d" % [name, img.get_width(), img.get_height()])


func _aktive() -> Array:
	return hangar.figuren.filter(func(f: Dictionary) -> bool: return str(f["was"]) == "aktiv" and not bool((f["p"] as Dictionary).get("sonde", false)))


func _process(_delta: float) -> bool:
	if ordner != "":
		Input.set_deferred("mouse_mode", Input.MOUSE_MODE_VISIBLE)
	if fall == 0 and schritt == 0 and warte == 5:
		_pruefe_plaetze()
	if warte > 0:
		warte -= 1
		return false
	var n: int = FAELLE[fall]
	match schritt:
		0:
			_datei_bauen(n)
			hangar = Hangar.new()
			if n == 6:
				hangar.aufstiege = {4: "befördert", 2: "Rang 1 → 2"}   # C1: wie aus dem Bericht
			_zu = false
			hangar.geschlossen.connect(func() -> void: _zu = true)
			root.add_child(hangar)
			warte = 40 if ordner != "" else 8
			schritt = 1
		1:
			_pruefe_aufbau(n)
			_bild("hangar_%d_uebersicht" % n)
			hangar._sofort = true
			_i = 0
			_getroffen = 0
			warte = 3
			schritt = 2
		2:
			# jede Figur einzeln anklicken (dazwischen abwählen, sonst liegt die Karte darüber)
			if _i < hangar.figuren.size():
				var r := hangar.rechteck(_i)
				var mitte := r.get_center()
				pruefe(r.size != Vector2.ZERO and root.get_visible_rect().has_point(mitte), "%d: Figur %d (%s) steht im Bild bei %s" % [n, _i, str(hangar.figuren[_i]["p"]["name"]), str(mitte.round())])
				hangar.klick(mitte)
				if hangar.gewaehlt == _i:
					_getroffen += 1
				else:
					pruefe(false, "%d: Klick auf Figur %d wählt %d" % [n, _i, hangar.gewaehlt])
				warte = 3
				schritt = 3
			else:
				pruefe(_getroffen == hangar.figuren.size(), "%d Personen: Klick auf jede der %d Figuren wählt genau sie" % [n, hangar.figuren.size()])
				schritt = 4
		3:
			hangar.waehle(-1)
			_i += 1
			warte = 3
			schritt = 2
		4:
			if n > 0:
				var wahl := -1
				for i in hangar.figuren.size():
					if str(hangar.figuren[i]["p"]["name"]) == "Pell":
						wahl = i
				hangar._sofort = false
				hangar.waehle(wahl)
				warte = 90 if ordner != "" else 40
				schritt = 5
			else:
				schritt = 6
		5:
			var f: Dictionary = hangar.figuren[hangar.gewaehlt]
			pruefe((f["knoten"] as Node3D).position.z > (f["ort"] as Vector3).z + Hangar.SCHRITTE * 0.8, "%d: die gewählte Figur ist vorgetreten" % n)
			pruefe(hangar.kamera.position.distance_to((f["knoten"] as Node3D).position) < 8.0, "%d: die Kamera ist herangefahren" % n)
			_bild("hangar_%d_karte" % n)
			schritt = 6
		6:
			_pruefe_tasten(n)
			hangar = null
			fall += 1
			schritt = 0
			warte = 3
			if fall >= FAELLE.size():
				_pruefe_aenderungen()
				_pruefe_chronik()
				DirAccess.remove_absolute(ProjectSettings.globalize_path(DATEI))
				DirAccess.remove_absolute(ProjectSettings.globalize_path(HangarSchau.datei()))
				if fehler.is_empty():
					print("TEST HANGAR OK")
				else:
					print("TEST HANGAR FEHLER (%d): %s" % [fehler.size(), "; ".join(PackedStringArray(fehler))])
				quit(0 if fehler.is_empty() else 1)
				return true
	return false


## Alle Besetzungen mit höchstens 6 Personen: niemand steht genau hinter einer Figur der vorderen Reihen.
func _pruefe_plaetze() -> void:
	var schlecht := PackedStringArray()
	var zahl := 0
	for a in 7:
		for b in 7 - a:
			for c in 7 - a - b:
				var orte := Hangar.reihen_plaetze({1: a, 2: b, 3: c, 4: 1})
				var davor: Array = []
				var enge := INF
				for r: int in [1, 2, 3]:
					for x: float in orte[r]:
						for v: float in davor:
							enge = minf(enge, absf(x - v))
						if absf(x) > 5.8:
							enge = -1.0
					davor.append_array(orte[r])
				zahl += 1
				if enge < 0.5:
					schlecht.append("%d/%d/%d (%.2f)" % [a, b, c, enge])
	pruefe(schlecht.is_empty(), "Plätze: %d Besetzungen, niemand steht genau hintereinander%s" % [zahl, "" if schlecht.is_empty() else " – eng: " + ", ".join(schlecht)])


func _pruefe_aufbau(n: int) -> void:
	var aktiv := _aktive()
	pruefe(aktiv.size() == n, "%d Personen: %d Figuren im Dienst" % [n, aktiv.size()])
	if n == 0:
		pruefe(hangar.figuren.is_empty(), "0 Personen: leerer Hangar")
		return
	var oben := aktiv.filter(func(f: Dictionary) -> bool: return int(f["reihe"]) == 4)
	var beste := Hangar.herausforderer(Nemesis.meistgesuchte())
	pruefe(oben.any(func(f: Dictionary) -> bool: return str(f["p"]["name"]) == str(beste["name"])), "%d: die beste Bilanz (%s) steht auf dem Podest (%d dort)" % [n, str(beste["name"]), oben.size()])
	pruefe(aktiv.all(func(f: Dictionary) -> bool: return int(f["reihe"]) == 4 or int(f["reihe"]) == int(f["p"]["rang"])), "%d: Reihen nach Rang" % n)
	if n == 6:
		pruefe(oben.any(func(f: Dictionary) -> bool: return int(f["p"]["rang"]) == 4), "6: Rang 4 steht auf dem Podest")
		pruefe(hangar.figuren.all(func(f: Dictionary) -> bool: return not bool((f["p"] as Dictionary).get("sonde", false))), "6: Sonde 7 steht nicht im Hangar (02.12., Paul)")
	var versetzt := hangar.figuren.filter(func(f: Dictionary) -> bool: return str(f["was"]) == "versetzt")
	var leer := hangar.figuren.filter(func(f: Dictionary) -> bool: return str(f["was"]) == "ausgeschaltet")
	pruefe(versetzt.size() == 2 and (versetzt[0]["knoten"] as Node3D).scale.x < 0.9 and (versetzt[0]["sprite"] as Sprite3D).modulate.r < 0.6, "%d: 2 Versetzte grau und kleiner (auch ein alter Eintrag ohne Bild)" % n)
	pruefe(leer.is_empty(), "%d: Ausgeschaltete stehen nicht mehr im Hangar (C1)" % n)
	if n == 6:
		_pruefe_auftritt()
	for f: Dictionary in aktiv:
		var z := {}
		for zeile: Array in Hangar.karten_zeilen(f["p"] as Dictionary):
			z[zeile[0]] = zeile[1]
		if str(f["p"]["name"]) == "Pell":
			pruefe(str(z["Stärke"]) == "?" and str(z["Schwäche"]) == "?" and not z.has("Truppe") and not z.has("Taktik") and str(z["Titel"]) == "Unbelehrbar", "%d: Karte Pell – Unbekanntes „?“, Titel, ohne Truppe und Taktik" % n)
		elif str(f["p"]["name"]) == "Vex":
			pruefe(str(z["Stärke"]).begins_with("zäh"), "%d: Karte Vex – gesehene Stärke steht da" % n)


## Aus dem Bericht geöffnet (erster Besuch): die Neue tritt per Beam ein, der Beförderte bekommt sein Abzeichen.
func _pruefe_auftritt() -> void:
	var schau := hangar.schau
	pruefe(schau.schritte.size() == 2, "6: zwei Schritte der Schau (%d)" % schau.schritte.size())
	var zed: Dictionary = hangar.figuren.filter(func(f: Dictionary) -> bool: return str(f["p"]["name"]) == "Zed")[0]
	var vor := {}
	var leer := false
	for k in 400:
		schau.weiter(1.0 / 60.0)
		if not schau.stempel.is_empty():
			vor[str(schau.stempel["f"]["p"]["name"])] = (schau.stempel["f"]["ziel"] as Vector3) != (schau.stempel["f"]["ort"] as Vector3) or vor.get(str(schau.stempel["f"]["p"]["name"]), false)
		leer = leer or float(zed["auftauchen"]) < 1.0
	var texte := schau.protokoll.map(func(x: Dictionary) -> String: return "%s: %s" % [str(x["name"]), str(x["text"])])
	pruefe(texte == ["Zed: NEU GESUCHT", "Pell: Rang 1 → 2"] and vor.get("Zed", false) and vor.get("Pell", false), "6: nacheinander – %s" % " · ".join(PackedStringArray(texte)))
	pruefe(leer and not schau.laeuft() and hangar.figuren.all(func(f: Dictionary) -> bool: return f["ziel"] == f["ort"] and float(f["auftauchen"]) == 1.0 and (f["knoten"] as Node3D).visible), "6: danach stehen alle in der Reihe")


## N5: Änderungen seit dem letzten Besuch, je genau einmal; Überspringen stellt den Endzustand her.
func _pruefe_aenderungen() -> void:
	_datei_bauen(3)
	HangarSchau.stand_schreiben(Nemesis.meistgesuchte())
	pruefe(_besuch().is_empty(), "nichts geändert: keine Schau")
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(DATEI))
	var weg: Dictionary = (d["personen"] as Array).pop_at(0)   # Vex ausgeschaltet
	(d["chronik"] as Array).append({"datum": "2026-12-01", "text": "Gefreiter Vex endgültig ausgeschaltet", "person": Nemesis.abbild(weg)})
	var zweiter: Dictionary = (d["personen"] as Array).pop_at(1)   # Kord versetzt
	(d["chronik"] as Array).append({"datum": "2026-12-01", "text": "Gefreiter Kord versetzt", "person": Nemesis.abbild(zweiter)})
	d["personen"][0]["rang"] = 3   # Pell 2 → 3
	(d["personen"] as Array).append({"id": 1, "art": "plasmawerfer", "rang": 1, "name": "Oxa", "look": 2})   # neu, mit der Nummer von Vex
	var f := FileAccess.open(DATEI, FileAccess.WRITE)
	f.store_string(JSON.stringify(d))
	f.close()
	var inhalt := FileAccess.get_file_as_string(DATEI)
	var s := _besuch()
	pruefe(s == ["weg Kord", "weg Vex", "neu Oxa", "rang Pell"], "Schau: %s" % " · ".join(PackedStringArray(s)))
	pruefe(_besuch().is_empty(), "beim nächsten Besuch nicht noch einmal")
	pruefe(FileAccess.get_file_as_string(DATEI) == inhalt, "nemesis.json unverändert")


func _besuch() -> Array:
	var h := Hangar.new()
	root.add_child(h)
	var aus := h.schau.schritte.map(func(x: Dictionary) -> String: return "%s %s" % [str(x["art"]), str(x["f"]["p"]["name"])])
	for k in 60:
		h.schau.weiter(1.0 / 60.0)
	h.schau.ueberspringen()
	pruefe(h.gaeste.is_empty() and h.figuren.all(func(f: Dictionary) -> bool: return f["ziel"] == f["ort"] and float(f["auftauchen"]) == 1.0), "   übersprungen: Endzustand (%d Schritte)" % aus.size())
	h.akten(true)
	pruefe(h.akten_offen and h.tafeln.akten_zahl() >= 4, "   Akten: %d Blätter" % h.tafeln.akten_zahl())
	h.taste(KEY_DOWN)
	h.taste(KEY_ESCAPE)
	pruefe(not h.akten_offen and not h.is_queued_for_deletion(), "   Esc schließt zuerst die Akten")
	h.zu()
	return aus


## N2: Chronik zusammengefasst, neueste zuerst; Erklärungen für jede Fähigkeit und Angewohnheit.
func _pruefe_chronik() -> void:
	var ch: Array = [{"datum": "2026-11-26", "text": "Feldbeförderung: x"}]
	for i in 3:
		ch.append({"datum": "2026-11-27", "text": "von Brakk kampfunfähig geschossen (Bergung %d)" % (i + 1)})
		ch.append({"datum": "2026-11-27", "text": "in den Schild geborgen"})
	var k := HangarTafeln.chronik_kurz(ch)
	pruefe(k.size() == 2 and str(k[0]["text"]).begins_with("3× ") and str(k[1]["art"]) == "rang" and HangarTafeln.datum_kurz("2026-11-27") == "27.11.", "Chronik: %s" % str(k.map(func(x: Dictionary) -> String: return str(x["text"]))))
	var ok := true
	for a: String in NemesisFaehigkeiten.NAMEN:
		ok = ok and HangarTafeln.faehigkeit_text(a) != "" and not HangarTafeln.faehigkeit_text(a).contains("%d")
	for a: String in NemesisGewohnheiten.ARTEN:
		ok = ok and str(HangarTafeln.erklaerung("Gelernt von dir", {"rang": 1, "name": "x", "angewohnheit": a})[0][1]).length() > 20
	pruefe(ok and str(HangarTafeln.erklaerung("Vergeltung", {"vergeltung": "Lichtsäule"})[0][1]).contains("raus aus dem Kreis"), "Erklärfenster: alle Texte da")


func _pruefe_tasten(n: int) -> void:
	var zahl := hangar.figuren.size()
	hangar.waehle(-1)
	var besucht := {}
	for i in zahl:
		hangar.taste(KEY_RIGHT)
		besucht[hangar.gewaehlt] = true
	pruefe(besucht.size() == zahl, "%d: Pfeil rechts erreicht alle %d Figuren" % [n, zahl])
	for c: int in [KEY_UP, KEY_UP, KEY_UP, KEY_DOWN, KEY_DOWN, KEY_DOWN, KEY_LEFT]:
		hangar.taste(c)
	pruefe(hangar.gewaehlt < zahl, "%d: Pfeile hoch, runter, links ohne Fehler" % n)
	if hangar.gewaehlt >= 0:
		hangar.taste(KEY_ESCAPE)
		pruefe(hangar.gewaehlt == -1 and not _zu, "%d: Esc wählt zuerst ab" % n)
	pruefe(FileAccess.get_file_as_string(DATEI) == _vorher, "%d: nemesis.json unverändert" % n)
	hangar.taste(KEY_ESCAPE)
	pruefe(_zu, "%d: Esc schließt den Hangar" % n)
