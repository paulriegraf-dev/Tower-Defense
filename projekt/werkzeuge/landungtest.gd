extends SceneTree
## Einstieg in den Brakk-Modus (brakk_landung.gd): Dauer der Sequenz, Steuerung erst danach, Meldungen zurückgehalten,
## ab dem zweiten Mal mit der Leertaste überspringbar, fortgesetzter Lauf kurz, Befehl 24 mit Auftakt-Flug.
## Dazu: Umsehen erst ab UMSEHEN, vorgemerkte Taste (Sprung) gilt danach, Bergung nach dem Tod (Beam, kurz, aus den
## Augen) und Heldenwechsel (kurz).
## Die Landung läuft in Echtzeit: gemessen wird ihre eigene Uhr (`_t`), Abbruch nach 90 echten Sekunden.
##   godot --headless --path . --fixed-fps 60 -s werkzeuge/landungtest.gd -- [befehl24]

var spiel: Node
var befehl24 := false
var fehler := 0
var n := 0
var schritt := 0
var bilder := 0
var lauf_t := 0.0
var meldung_waehrend := false
var frei_waehrend := false
var meldung_gedrueckt := false
var start_ms := 0
var umsehen_frueh := false
var umsehen_t := -1.0
var gemerkt := false
var nach_ende := 0


func pruefe(ok: bool, was: String) -> void:
	n += 1
	if not ok:
		fehler += 1
		print("FEHLER: ", was)


func _initialize() -> void:
	befehl24 = OS.get_cmdline_user_args().has("befehl24")
	seed(7)
	Nemesis.datei = "user://nemesis_test.json"
	DirAccess.remove_absolute(ProjectSettings.globalize_path(BrakkLandung.MERKER))
	BrakkLandung._gesehen = -1
	Werte.setze_anfuehrer("brakk")
	var main_skript: GDScript = load("res://scripts/main.gd")
	if befehl24:
		OS.set_environment("TD_KARTE_NAME", Werte.ORDER24_KARTE_NAME)
		Werte.lade_karte(Werte.ORDER24_KARTE_NAME)
		main_skript.set("naechster_start", "normal")
	else:
		BrakkTutorial.erzwingen = false
		main_skript.set("naechster_start", "brakk")
	spiel = load("res://main.tscn").instantiate()
	root.add_child(spiel)
	spiel.protokoll_an = false


func _taste(k: Key) -> void:
	var e := InputEventKey.new()
	e.keycode = k
	e.pressed = true
	spiel.ego.landung._input(e)


func _process(_dt: float) -> bool:
	bilder += 1
	if paused:
		paused = false
	if spiel.get("ego") == null:
		return bilder > 1200 and _ende("keine Ego-Sicht")
	if spiel.tutorial is BrakkTutorial:
		(spiel.tutorial as BrakkTutorial).queue_free()
		spiel.tutorial = null
	var ego: EgoModus = spiel.ego
	var l := ego.landung
	match schritt:
		0:   # erste Landung: läuft bis zum Ende
			if l.laeuft():
				if l._t > 0.0:
					lauf_t = l._t
					if str(spiel.get("_meldung")) != "":
						meldung_waehrend = true
					if l._t - l._auftakt < BrakkLandung.KAMERA and not ego.landet():
						frei_waehrend = true
				if lauf_t > 0.5 and not meldung_gedrueckt:
					meldung_gedrueckt = true
					_taste(KEY_SPACE)   # beim ersten Mal nicht überspringbar
				var lt := l._t - l._auftakt
				if l.umsehen() and lt < BrakkLandung.ENDE * BrakkLandung.UMSEHEN - 0.05:
					umsehen_frueh = true
				if l.umsehen() and umsehen_t < 0.0:
					umsehen_t = lt
				if l.umsehen() and not gemerkt and lt > BrakkLandung.ENDE * 0.85:
					gemerkt = true
					var e := InputEventKey.new()
					e.keycode = KEY_SPACE
					e.physical_keycode = KEY_SPACE
					e.pressed = true
					ego._input(e)   # Sprung während der Kamerafahrt: vorgemerkt
					pruefe(l._vorgemerkt.size() == 1, "Leertaste gegen Ende vorgemerkt")
			elif lauf_t > 0.0:
				var soll := BrakkLandung.ENDE + (BrakkLandung.AUFTAKT if befehl24 else 0.0)
				pruefe(lauf_t > soll - 0.3 and lauf_t <= soll + 0.3, "erste Landung nicht übersprungen, %.2f s (soll %.2f)" % [lauf_t, soll])
				pruefe(BrakkLandung.ENDE <= 6.0, "Landung selbst höchstens 6 s")
				pruefe(not meldung_waehrend, "keine Meldung über der Sequenz")
				pruefe(not frei_waehrend, "Steuerung gesperrt während der Landung")
				if befehl24:   # erst nach der Verrat-Sequenz und der ersten Lage-Meldung (gestaffelt)
					pruefe(not l._meldung.is_empty(), "Meldung nach der Landung zurückgehalten")
				else:
					pruefe(str(spiel.get("_meldung")) != "", "Meldung nach der Landung nachgeholt")
				pruefe(BrakkLandung.gesehen(), "nach der ersten Landung gemerkt")
				pruefe(l._saeule == null and l._figur == null, "Effekte aufgeräumt")
				pruefe(not l.verdeckt(), "Anzeigen nach der Landung frei")
				pruefe(not umsehen_frueh and umsehen_t >= 0.0, "Umsehen erst ab %.0f %% (ab %.2f s)" % [BrakkLandung.UMSEHEN * 100.0, umsehen_t])
				schritt = 10
				nach_ende = 0
		10:   # die vorgemerkte Leertaste springt nach der Landung
			nach_ende += 1
			if ego.steig > 0.0 or ego.hoehe > ego._boden() + 0.01:
				pruefe(true, "")
				schritt = 1
				lauf_t = 0.0
				l.starten()
			elif nach_ende > 20:
				pruefe(false, "vorgemerkter Sprung nach der Landung")
				schritt = 1
				lauf_t = 0.0
				l.starten()
		1:   # zweites Mal: Leertaste überspringt
			if l.laeuft():
				if l._t > 0.3 and lauf_t == 0.0:
					_taste(KEY_SPACE)
					lauf_t = l._t
					pruefe(lauf_t >= l._auftakt + BrakkLandung.DRUCK - 0.1, "Leertaste springt zur Druckwelle (%.2f)" % lauf_t)
					start_ms = Time.get_ticks_msec()
			elif lauf_t > 0.0:
				var rest := (Time.get_ticks_msec() - start_ms) / 1000.0
				pruefe(rest < 1.2, "nach dem Überspringen noch %.2f s" % rest)
				schritt = 2
				lauf_t = 0.0
				if befehl24:
					spiel.order24.zeit = 30.0   # wie fortgesetzt
				else:
					spiel.welle = 5
				l.starten()
				pruefe(l._auftakt == 0.0 and l._tempo > 1.0, "fortgesetzter Lauf: kurz und ohne Auftakt")
		2:
			if l.laeuft():
				if l._t > 0.0 and lauf_t == 0.0:
					lauf_t = 0.01
					start_ms = Time.get_ticks_msec()
			elif lauf_t > 0.0:
				var dauer := (Time.get_ticks_msec() - start_ms) / 1000.0
				pruefe(dauer <= 1.5, "fortgesetzt höchstens 1,5 s: %.2f s" % dauer)
				schritt = 3
				lauf_t = 0.0
				ego._wieder_da()   # wie nach dem Tod
				pruefe(l.laeuft() and l._art == "beam", "Bergung per Beam")
				pruefe(ego.brakk.unverwundbar > 0.0, "im Strahl unverwundbar")
				start_ms = Time.get_ticks_msec()
		3:
			if l.laeuft():
				if l._t > 0.0 and lauf_t == 0.0:
					pruefe(not l.verdeckt(), "Bergung: Anzeigen bleiben")
					lauf_t = 0.01
			else:
				var dauer := (Time.get_ticks_msec() - start_ms) / 1000.0
				pruefe(dauer <= 1.25, "Bergung höchstens 1,2 s: %.2f s" % dauer)
				pruefe(l._figur == null, "Bergung aufgeräumt")
				if befehl24:
					return _ende("")
				schritt = 4
				lauf_t = 0.0
				ego.wechsle_anfuehrer("sonde7", true)
				pruefe(l.laeuft() and l._art == "wechsel", "Heldenwechsel landet")
		4:
			if l.laeuft():
				if l._t > 0.0 and lauf_t == 0.0:
					lauf_t = 0.01
					start_ms = Time.get_ticks_msec()
			elif lauf_t > 0.0:
				var dauer := (Time.get_ticks_msec() - start_ms) / 1000.0
				pruefe(dauer <= 1.5, "Heldenwechsel höchstens 1,5 s: %.2f s" % dauer)
				return _ende("")
	if Time.get_ticks_msec() > 90000:
		return _ende("hängt in Schritt %d" % schritt)
	return false


func _ende(grund: String) -> bool:
	if grund != "":
		pruefe(false, grund)
	print("TEST LANDUNG%s %s (%d Prüfungen)" % [" BEFEHL24" if befehl24 else "", "OK" if fehler == 0 else "FEHLER", n])
	DirAccess.remove_absolute(ProjectSettings.globalize_path(BrakkLandung.MERKER))
	quit(1 if fehler else 0)
	return true
