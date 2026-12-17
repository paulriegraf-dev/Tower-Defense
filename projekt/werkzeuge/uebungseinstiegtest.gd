extends SceneTree
## Einstieg ins Übungsgelände: Vom Ende des Ladebilds bis zur freien Steuerung steht die Halle (BrakkHangar) im Bild,
## die Kamera bleibt unter der Decke und vor den Wänden, nie Gelände von außen. Zwei Wege: Startmenü „Tutorial“
## (ohne Frage) und die Frage beim ersten Brakk-Spiel (nach dem Ja kurz wieder Ladebild).
##
##   godot --headless --path . -s werkzeuge/uebungseinstiegtest.gd
##   TD_OFFLINE=1 godot --path . -s werkzeuge/uebungseinstiegtest.gd -- <Ordner für Bilder>   (Fenster: Bildfolge)
##
## Schreibt wie das Spiel in user:// – eigenen APPDATA setzen. Am Ende „TEST UEBUNGSEINSTIEG OK“ oder die Fehler.

const MAX_EINSTIEG := 6.0           # Sekunden vom Szenenstart, bis das Ladebild die Halle freigibt (PC)
const BILD_ALLE := 8                # im Fensterlauf jedes so vielte Bild speichern

var spiel: Node
var ego: EgoModus
var weg := 0                        # 1 = Startmenü, 2 = Frage
var fehler: Array[String] = []
var geprueft := 0
var ordner := ""
var t0 := 0
var warte := 0
var _gefragt := false
var _ladebild_weg := false
var _bilder := 0
var _verstoesse := 0


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		ordner = args[0]
		DirAccess.make_dir_recursive_absolute(ordner)
	BrakkTutorial.erzwingen = true
	BrakkTutorial.ohne_neustart = true
	_neue_partie()


func pruefe(ok: bool, text: String) -> void:
	geprueft += 1
	print("%s %s" % ["OK  " if ok else "FEHL", text])
	if not ok:
		fehler.append(text)


func _neue_partie() -> void:
	if spiel != null:
		spiel.queue_free()
		spiel = null
	weg += 1
	ego = null
	_gefragt = false
	_ladebild_weg = false
	_bilder = 0
	_verstoesse = 0
	Profil.setze_einstellung(BrakkTutorial.MERKER, "")
	Werte.setze_anfuehrer("brakk")
	if Werte.karte_name != "paulland" or not Werte.karte_gross:
		Werte.karte_name = "paulland"
		Werte.setze_karte(true)
	BrakkTutorial.direkt = weg == 1
	(load("res://scripts/main.gd") as GDScript).set("naechster_start", "brakk")
	Ladebild.nur_schwarz(self)   # wie aus dem Startmenü: hinter Schwarz
	spiel = load("res://main.tscn").instantiate()
	root.add_child(spiel)
	spiel.protokoll_an = false
	t0 = Time.get_ticks_msec()
	warte = 2
	print("--- Weg %d: %s" % [weg, "Startmenü" if weg == 1 else "Frage beim ersten Brakk-Spiel"])


func ende() -> void:
	print("TEST UEBUNGSEINSTIEG OK (%d Prüfungen)" % geprueft if fehler.is_empty()
		else "TEST UEBUNGSEINSTIEG FEHLER: %s" % ", ".join(fehler))
	quit(0 if fehler.is_empty() else 1)


func _ladebild_steht() -> bool:
	return Ladebild._aktiv != null and is_instance_valid(Ladebild._aktiv)


func _process(_delta: float) -> bool:
	if warte > 0:
		warte -= 1
		return false
	if paused and spiel._hud.pausiert():
		spiel._hud.pause_aus()   # ohne Fokus öffnet sich das Pausenmenü
	if Time.get_ticks_msec() - t0 > 30000:
		pruefe(false, "Weg %d hängt" % weg)
		ende()
		return true
	if ego == null:
		ego = spiel.ego
		return false
	var tut := spiel.tutorial as BrakkTutorial
	if tut == null:
		return false
	if tut._frage:
		if not _gefragt:
			_gefragt = true
			pruefe(weg == 2, "Weg %d: Frage %s" % [weg, "kommt" if weg == 2 else "kommt nicht"])
			pruefe(tut.halle() == null, "während der Frage steht noch keine Halle")
			tut._weiter()   # „Übungsgelände“
			pruefe(_ladebild_steht(), "nach dem Ja kurz wieder das Ladebild")
		return false
	if _ladebild_steht() and Ladebild._aktiv._phase < 3:
		pruefe_still(tut.halle() != null, "Ladebild steht: Halle schon gebaut")
		return false
	if not _ladebild_weg:
		_ladebild_weg = true
		var steht := (Time.get_ticks_msec() - tut._start_ms) / 1000.0
		pruefe(steht >= BrakkTutorial.EINSTIEG_MIN - 0.05, "Ladebild stand %.2f s (mindestens %.1f s)" % [steht, BrakkTutorial.EINSTIEG_MIN])
		pruefe(tut.halle() != null and tut._ss != null and tut._wall_a.size() == 3, "Halle, Schießstand und Parkour stehen, bevor das Ladebild weicht")
		var n := tut.halle()._nische
		var hq: Node = spiel.get("hq")
		pruefe(n.y - n.x >= 2.0 * (BrakkHangar.HQ_HALB + 0.4) and hq != null and hq.has_meta("bild_fest")
			and spiel.karte.has_meta("basis_aufrecht"), "Gegner-HQ in eigener Nische (%.1f Felder breit), Bild fest zur Halle" % (n.y - n.x))
		if weg == 1:
			var bis := (Time.get_ticks_msec() - t0) / 1000.0
			pruefe(bis <= MAX_EINSTIEG or DisplayServer.get_name() == "headless",
				"Einstieg bis zur Halle %.1f s (höchstens %.0f s)" % [bis, MAX_EINSTIEG])
			print("Einstieg bis zur Halle: %.1f s" % bis)
	# Jedes Bild bis zur freien Steuerung: Halle sichtbar, Kamera innen
	var k := (spiel.hd as Node).get("kamera") as Camera3D
	var p := k.global_position
	var innen := p.x > 0.0 and p.x < float(Werte.SPALTEN) and p.z > 0.0 and p.z < float(Werte.ZEILEN) \
		and p.y < BrakkHangar.DECKE_HOEHE - 0.2
	if not innen or not tut.halle().visible:
		_verstoesse += 1
		if _verstoesse == 1:
			pruefe(false, "Bild %d: Kamera bei %s außerhalb der Halle oder Halle unsichtbar" % [_bilder, str(p)])
	if ordner != "" and _bilder % BILD_ALLE == 0:
		var img := root.get_texture().get_image()
		img.save_png(ordner.path_join("weg%d_%03d.png" % [weg, _bilder]))
	_bilder += 1
	if ego.landet():
		return false
	var sek := (Time.get_ticks_msec() - t0) / 1000.0
	pruefe(_verstoesse == 0, "Weg %d: %d Bilder bis zur freien Steuerung, alle in der Halle" % [weg, _bilder])
	print("Weg %d: frei nach %.1f s (mit Landung)" % [weg, sek])
	if weg >= 2:
		ende()
		return true
	_neue_partie()
	return false


func pruefe_still(ok: bool, text: String) -> void:
	if not ok:
		pruefe(false, text)
		ende()
