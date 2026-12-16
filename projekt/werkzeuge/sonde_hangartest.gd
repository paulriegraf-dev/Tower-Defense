extends SceneTree
## Test U3 (headless): Sonde 7 im Hangar – steht beim weiteren Besuch oben, Klick wählt sie (Funkspruch, Steckbrief),
## Appell, Esc zurück; Funkspruch nach Vorrang; Duell-Zähler in nemesis.json (alte Dateien ohne Zähler laden).
## Schreibt nur user://nemesis_sonde_test.json.  Aufruf: Godot --headless --path . -s werkzeuge/sonde_hangartest.gd

const DATEI := "user://nemesis_sonde_test.json"

var _fehler := 0
var _schritt := 0
var _h: Hangar = null
var _gestartet := 0


func _ok(bed: bool, was: String) -> void:
	print(("OK   " if bed else "FEHL ") + was)
	if not bed:
		_fehler += 1


func _initialize() -> void:
	Nemesis.datei = DATEI
	var personen: Array = []
	for i in 3:
		personen.append({"id": i + 1, "art": "technogunner", "rang": i + 1, "name": ["Vex", "Pell", "Kord"][i], "beiname": "", "look": i,
			"bilanz": {"er": i, "brakk": 1}, "zuletzt_erledigt": i == 1,
			"chronik": [{"zeit": 754.0, "text": "hat Brakk erledigt – „Brakks Bezwinger“", "datum": "2026-12-15"}] if i == 1 else []})
	var f := FileAccess.open(DATEI, FileAccess.WRITE)
	f.store_string(JSON.stringify({"version": 1, "appell_vergeben": true, "personen": personen, "chronik": []}))   # alte Datei: ohne „sonde“
	f.close()
	var z := Nemesis.sonde_zaehler()
	_ok(int(z["begegnet"]) == 0 and int(z["besiegt"]) == 0, "alte Datei ohne Zähler: 0/0")
	Nemesis.sonde_zaehlen(true)
	Nemesis.sonde_zaehlen(false)
	z = Nemesis.sonde_zaehler()
	_ok(int(z["begegnet"]) == 2 and int(z["besiegt"]) == 1, "Zähler: 2 Duelle, 1 vertrieben")
	_ok(Nemesis.meistgesuchte().size() == 3, "Personen bleiben beim Zählen erhalten")
	# Funkspruch: Vorrang und Folgeklicks
	var pers := Nemesis.meistgesuchte()
	var l := HangarSonde.funkspruch(pers, {"neu": [3], "weg": []}, z, 1)
	_ok(l.size() == 2 and str(l[0]).contains("Kord") and str(l[1]).contains("12:34"), "Funkspruch: erst Neue, dann wer Brakk erwischt hat (%s)" % str(l))
	l = HangarSonde.funkspruch([], {}, {}, 1)
	_ok(l.size() == 1 and str(l[0]).contains("Befehl 24"), "Funkspruch ohne Benannte")
	_ok(str(HangarSonde.funkspruch(pers, {}, z, 2)[0]) == "Noch etwas, Verräter?", "zweiter Klick")
	_ok(str(HangarSonde.funkspruch(pers, {}, z, 5)[0]) == "Weggetreten.", "dritter und weiterer Klick")
	HangarSonde.gezeigt = true   # weiterer Besuch: sie steht schon oben
	_h = Hangar.new()
	_h._sofort = true
	_h.befehl24_starten.connect(func() -> void: _gestartet += 1)
	root.add_child(_h)


func _process(_d: float) -> bool:
	_schritt += 1
	match _schritt:
		5:
			_ok(_h.sonde.bereit(), "Sonde 7 steht beim weiteren Besuch oben")
			var r := _h.sonde_rect()
			_ok(r.size != Vector2.ZERO, "Klickfläche vorhanden")
			_h.klick(r.get_center())
			_ok(_h.sonde.gewaehlt and is_instance_valid(_h.funk), "Klick wählt sie, Funkspruch läuft")
			_ok(_h.gewaehlt == -1, "keine Figur gewählt")
		8:
			_h.sonde_knopf("appell")
			var salut := _h.figuren.filter(func(f: Dictionary) -> bool: return bool(f.get("salutiert", false)))
			var vorn := _h.figuren.filter(func(f: Dictionary) -> bool: return int(f["reihe"]) in [1, 2, 3])
			_ok(salut.size() == vorn.size(), "Appell: die Reihen vor dem Podest salutieren (%d)" % salut.size())
			_ok(_h.sonde._appell > 0.0, "Appell läuft")
			_h.sonde_knopf("start")
			_ok(_gestartet == (1 if Profil.rogue_frei() else 0), "Befehl 24 starten nur, wenn frei")
		10:
			if is_instance_valid(_h) and _gestartet == 0:
				_h.taste(KEY_ESCAPE)
				_ok(not _h.sonde.gewaehlt and not is_instance_valid(_h.funk), "Esc: zurück zur Übersicht, Funk zu")
				_h.klick(_h.sonde_rect().get_center())
				_h.klick(Vector2(30, 300))
				_ok(not _h.sonde.gewaehlt, "Klick daneben: zurück")
				_ok(_h.sonde.klicks == 2, "Klicks gezählt")
		12:
			DirAccess.remove_absolute(ProjectSettings.globalize_path(DATEI))
			print("TEST SONDE HANGAR " + ("OK" if _fehler == 0 else "FEHLER (%d)" % _fehler))
			quit(1 if _fehler > 0 else 0)
	return false
