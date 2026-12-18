extends SceneTree
## Laser von Sonde 7: das Ziel verschwindet, während der Laser darauf sitzt (ego_sonde.gd _laser_haelt).
## Übungsgelände, Sonde 7, rechte Maustaste gehalten. Je Fall wird ein Ziel gefasst, dann
##   laser  – der Laser tötet es,  andere – jemand anderes tötet es,
##   weg    – es verschwindet ohne Treffer (wie eine Figur nach Zeitablauf),  duckt – es duckt sich hinter die Barriere.
## Fälle: alle sechs Schießstand-Figuren und jeder Gegnertyp aus Werte.GEGNER × diese vier, dazu jeder Ring einmal.
## Der nächste Fall prüft zugleich, dass der Laser danach ein neues Ziel nimmt.
## Fehlgeschlagen, sobald ein Skriptfehler gemeldet wird (eigener Logger, zusätzlich „SCRIPT ERROR“ in der Ausgabe).
##   godot --headless --path . --fixed-fps 60 -s werkzeuge/zielwegtest.gd   (eigenen APPDATA setzen)

const EREIGNISSE: Array[String] = ["laser", "andere", "weg", "duckt"]
const FIGUREN: Array[String] = ["hund", "schild", "flink", "geisel", "sprenger", "sphaere"]
const FASSEN_SEK := 3.0
const DANACH_BILDER := 20


class Fehlerzaehler extends Logger:
	var anzahl := 0
	var erster := ""

	func _log_error(function: String, file: String, line: int, code: String, rationale: String, _editor_notify: bool,
			error_type: int, _script_backtraces: Array[ScriptBacktrace]) -> void:
		if error_type != ERROR_TYPE_SCRIPT:
			return
		anzahl += 1
		if erster == "":
			erster = "%s:%d %s %s %s" % [file, line, function, code, rationale]


var spiel: Node
var tut: BrakkTutorial
var ego: EgoModus
var kit: EgoSonde
var zaehler := Fehlerzaehler.new()
var faelle: Array = []          # [art („figur“/„gegner“), typ, ereignis, ring]
var fall := -1
var phase := ""
var bilder := 0
var ziel: Gegner = null
var figur: Dictionary = {}
var richtung := Vector2.RIGHT
var fehler: Array[String] = []
var geprueft := 0
var t0 := 0
var fehler_vorher := 0


func _initialize() -> void:
	OS.add_logger(zaehler)
	BrakkTutorial.erzwingen = true
	BrakkTutorial.ohne_neustart = true
	BrakkTutorial.direkt = true
	Profil.setze_einstellung(BrakkTutorial.MERKER, "")
	Werte.setze_anfuehrer("brakk")   # das Übungsgelände beginnt immer mit Brakk
	if Werte.karte_name != "paulland" or not Werte.karte_gross:
		Werte.karte_name = "paulland"
		Werte.setze_karte(true)
	(load("res://scripts/main.gd") as GDScript).set("naechster_start", "brakk")
	for typ: String in FIGUREN:
		for er: String in EREIGNISSE:
			faelle.append(["figur", typ, er, ""])
	for typ: String in Werte.GEGNER:
		for er: String in EREIGNISSE:
			faelle.append(["gegner", typ, er, ""])
	var i := 0
	for r: String in (Werte.RING_GRUND["sonde7"] as Dictionary):
		faelle.append(["gegner", "hund", EREIGNISSE[i % EREIGNISSE.size()], r])
		i += 1
	faelle.append(["gegner", "hund", "laser", ""])   # zuletzt: nimmt der Laser nach dem letzten Ereignis ein neues Ziel?
	spiel = load("res://main.tscn").instantiate()
	root.add_child(spiel)
	spiel.protokoll_an = false
	t0 = Time.get_ticks_msec()


func pruefe(ok: bool, text: String) -> void:
	geprueft += 1
	if not ok:
		print("FEHL " + text)
		fehler.append(text)


func ende() -> void:
	kit._rechts = false
	pruefe(zaehler.anzahl == 0, "Skriptfehler: %d, erster: %s" % [zaehler.anzahl, zaehler.erster])
	print("TEST ZIELWEG OK (%d Fälle, %d Prüfungen)" % [faelle.size(), geprueft] if fehler.is_empty() else "TEST ZIELWEG FEHLER (%d): %s" % [fehler.size(), ", ".join(fehler.slice(0, 12))])
	quit(0 if fehler.is_empty() else 1)


func _process(_dt: float) -> bool:
	if Time.get_ticks_msec() - t0 > 600000:
		pruefe(false, "Test hängt in Fall %d (%s)" % [fall, phase])
		ende()
		return true
	if ego == null:
		ego = spiel.get("ego")
		tut = spiel.get("tutorial") as BrakkTutorial
		if ego == null or tut == null or ego.landet() or tut._ss == null:
			ego = null
			return false
		if ego.anfuehrer() != "sonde7":
			ego.wechsle_anfuehrer("sonde7")
			ego = null
			return false
		if not (ego.kit is EgoSonde):
			ego = null
			return false
		kit = ego.kit
		ego.brakk.fortschritt.stufe = 10
		var welle: Dictionary = spiel.get("_welle")
		if not welle.has("leben_faktor"):
			welle["leben_faktor"] = 1.0   # Übungsgelände ohne Welle: Schwarm und Brut setzen Junge mit Wellenwerten
		var b0: Dictionary = tut._ss.bahnen[0]
		richtung = ((b0["mitte"] as Vector2) - ego._fuss2d()).normalized()
		print("Sonde 7 im Übungsgelände, %d Fälle" % faelle.size())
		return false
	ego.brakk.leben = ego.brakk.max_leben
	kit._hitze = 0.0
	kit._sperre = 0.0
	if not kit._rechts:
		ego._aktion("rechts", true)   # headless kein Mausfang: direkt die Belegung
	match phase:
		"":
			_naechster()
		"fassen":
			_fassen()
		"danach":
			bilder += 1
			if phase == "danach" and _ereignis() == "laser" and is_instance_valid(ziel) and not ziel._tot and bilder < 120:
				_ziele(ziel)
				return false   # der Laser braucht ein paar Takte
			if bilder >= DANACH_BILDER:
				_aufraeumen()
				pruefe(zaehler.anzahl == fehler_vorher, "%s: Skriptfehler nach dem Ereignis (%s)" % [_name(), zaehler.erster])
				fehler_vorher = zaehler.anzahl
				phase = ""
	return false


func _ereignis() -> String:
	return str(faelle[fall][2])


func _name() -> String:
	var f: Array = faelle[fall]
	return "%s %s %s%s" % [f[0], f[1], f[2], (" Ring " + str(f[3])) if str(f[3]) != "" else ""]


func _naechster() -> void:
	fall += 1
	if fall >= faelle.size():
		ende()
		return
	var f: Array = faelle[fall]
	_ring(str(f[3]))
	figur = {}
	var figur_ziele: Array = tut._ss.ziele.map(func(z: Dictionary) -> Variant: return z["g"])
	for g: Gegner in (spiel.gegner as Array).duplicate():   # Junge von Schwarm und Brut aus dem vorigen Fall
		if is_instance_valid(g) and not figur_ziele.has(g):
			spiel.gegner_entfernt(g)
	if str(f[0]) == "figur":
		var ss := tut._ss
		for z: Dictionary in ss.ziele:   # die übrigen Figuren aus dem Weg
			if ss._lebt(z):
				spiel.gegner_entfernt(z["g"] as Gegner)
		ss._rest = 1e9   # im freien Üben keine neuen Figuren nachstellen
		ss._stelle(0, str(f[1]), 0.0, 0.0)
		figur = ss.ziele[ss.ziele.size() - 1]
		ziel = figur["g"]
	else:
		ziel = Gegner.new()
		spiel.figuren.add_child(ziel)
		var p := ego._fuss2d() + richtung * 2.2 * Werte.ZELLE
		ziel.start(spiel, spiel.karte, str(f[1]), 1.0, spiel.karte.zelle_bei(p), spiel.karte.erstes_ziel())
		spiel.gegner.append(ziel)
		ziel.position = p
		ziel.set_process(false)
	ziel.leben = 1e6
	ziel.max_leben = 1e6
	bilder = 0
	phase = "fassen"


func _fassen() -> void:
	bilder += 1
	if not is_instance_valid(ziel) or ziel._tot:
		pruefe(false, "%s: Ziel vor dem Fassen weg" % _name())
		phase = ""
		return
	ziel.leben = 1e6
	_ziele(ziel)
	if kit._laser_ziel != ziel:
		if bilder > int(FASSEN_SEK * 60.0):
			pruefe(false, "%s: Laser fasst das neue Ziel nicht (sitzt auf %s)" % [_name(), str(kit._laser_ziel)])
			_aufraeumen()
			phase = ""
		return
	pruefe(true, "%s: gefasst" % _name())
	match _ereignis():
		"laser":
			ziel.leben = 1.0
		"andere":
			ziel.nimm_schaden(1e9)   # ein Turm oder eine Truppe trifft tödlich
		"weg":
			spiel.gegner_entfernt(ziel)   # wie die Figur nach Zeitablauf: weg ohne Treffer
		"duckt":
			if not figur.is_empty():
				figur["duck"] = BrakkSchiessstand.DUCK_SEK * 0.3
			else:
				ziel.set_meta("treffer_hoehe", -3.0)   # Trefferpunkt unter dem Boden wie beim Ducken
	bilder = 0
	phase = "danach"


func _aufraeumen() -> void:
	if is_instance_valid(ziel) and not ziel._tot and spiel.gegner.has(ziel):
		spiel.gegner_entfernt(ziel)
	ziel = null


func _ring(r: String) -> void:
	var f: BrakkFortschritt = ego.brakk.fortschritt
	f.ringe.clear()
	f.held_st.clear()
	f.held_bez.clear()
	f.held_runde.clear()
	if r != "":
		f.ringe.append(r)
		f.ring_stufen[r] = 1
		f.held_st.append(1)
		f.held_bez.append(0)
		f.held_runde.append(1)
	f.gewaehlt = 0
	f.wechsel_rest = 0.0


func _ziele(e: Gegner) -> void:
	var von := ego.hd.kamera.global_position
	var c := kit._mitte3d(e)
	var d := c - von
	ego.gier = atan2(-d.x, -d.z)
	ego.nick = atan2(d.y, Vector2(d.x, d.z).length())
