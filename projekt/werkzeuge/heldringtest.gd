extends SceneTree
## 9.12. (Paul: „Gegencheck der Waffen im Brakk-Modus mit den Ringeffekten“): headless je Held und Waffe prüfen, dass
## die Ringe ankommen – Durchschlag trifft den Gegner dahinter, Gel bremst, Ziel markiert, Brand legt Feuer, Takt macht
## schneller. Zwei Gegner stehen hintereinander in einer Reihe vor dem Helden.
##
##   godot --headless --path . --fixed-fps 60 -s werkzeuge/heldringtest.gd -- sonde7|irrtuermer
##
## Am Ende „TEST HELDRING OK“ oder die Fehler.

var spiel: Node
var ego: EgoModus
var held := "sonde7"
var warte := 10
var fehler: Array[String] = []
var start_zelle := Vector2i.ZERO
var g1: Gegner
var g2: Gegner
var faelle: Array = []
var fall := -1
var bilder := 0
var t0 := 0                     # Beginn des Falls (ms, echte Zeit – die Waffen laufen in Echtzeit)


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	if not a.is_empty():
		held = a[0]
	Werte.anfuehrer = held
	var main_skript: GDScript = load("res://scripts/main.gd")
	main_skript.set("naechster_start", "brakk")
	spiel = load("res://main.tscn").instantiate()
	root.add_child(spiel)
	spiel.protokoll_an = false
	# [Waffe, Ring, Prüfung]
	if held == "sonde7":
		faelle = [["mp", "durchschuss", "dahinter"], ["mp", "plasmagel", "gebremst"], ["mp", "markierung", "markiert"],
			["mp", "brandfeld", "schaden"], ["mp", "feuerteam", "schneller"], ["pistole", "durchschuss", "dahinter"],
			["schrot", "durchschuss", "schaden"], ["laser", "plasmagel", "schaden"], ["pistole", "", "flaeche"]]
	else:
		faelle = [["bolzen", "durchschuss", "dahinter"], ["bolzen", "plasmagel", "gebremst"], ["bolzen", "markierung", "markiert"],
			["bolzen", "feuerteam", "schneller"], ["strahl", "", "dahinter"]]


func pruefe(ok: bool, text: String) -> void:
	print("%s %s" % ["OK  " if ok else "FEHL", text])
	if not ok:
		fehler.append(text)


func _bahn(k: Karte) -> bool:
	for y in range(2, Werte.ZEILEN - 2):
		for x in range(Werte.ZONE_SPALTEN + 1, Werte.SPALTEN - 8):
			var ok := true
			for dx in 8:
				for dy in [-1, 0, 1]:
					var z := Vector2i(x + dx, y + dy)
					if not k.ist_frei(z) or k.ist_basis(z) or k.checkpoints.has(z):
						ok = false
			if ok:
				start_zelle = Vector2i(x, y)
				return true
	return false


func _gegner(abstand: float) -> Gegner:
	var g := Gegner.new()
	spiel.figuren.add_child(g)
	g.start(spiel, spiel.karte, "hund", 1.0, start_zelle, spiel.karte.erstes_ziel())
	spiel.gegner.append(g)
	g.position = ego._fuss2d() + Vector2(abstand * Werte.ZELLE, 0.0)
	g.set_process(false)
	g.set_physics_process(false)
	g.max_leben = 1e6
	g.leben = 1e6
	return g


func _ziele(g: Gegner) -> void:
	var von := ego.hd.kamera.global_position
	var d := ego._ziel_mitte(g) - von
	ego.gier = atan2(-d.x, -d.z)
	ego.nick = atan2(d.y, Vector2(d.x, d.z).length())


func _naechster() -> void:
	fall += 1
	bilder = 0
	t0 = Time.get_ticks_msec()
	if fall >= faelle.size():
		print("TEST HELDRING OK" if fehler.is_empty() else "TEST HELDRING FEHLER: %s" % ", ".join(fehler))
		quit(0 if fehler.is_empty() else 1)
		return
	for g: Gegner in [g1, g2]:
		if g != null and is_instance_valid(g):
			g.leben = 1e6
			g.gebremst = 0.0
			g.markiert = 0.0
	if str(faelle[fall][2]) == "flaeche":
		g2.position = g1.position + Vector2(0.0, 0.55 * Werte.ZELLE)   # neben dem ersten, nicht dahinter
	var f: BrakkFortschritt = ego.brakk.fortschritt
	var ring := str(faelle[fall][1])
	f.ringe.clear()
	f.held_st.clear()
	f.held_bez.clear()
	f.held_runde.clear()
	if ring != "":
		f.ringe.append(ring)
		f.ring_stufen[ring] = 1
		f.held_st.append(1)
		f.held_bez.append(0)
		f.held_runde.append(1)
	f.gewaehlt = 0
	f.wechsel_rest = 0.0
	var kit = ego.kit
	if held == "sonde7":
		kit._mp_laden = 0.0
		var w := str(faelle[fall][0])
		kit.waffe = "" if w in ["mp", "laser"] else ("schildpistole" if w == "pistole" else w)
		kit._wechsel_t = 1.0
		kit._nachladen = 0.0
		kit.munition["schrot"] = 20
		kit.munition["schildpistole"] = 20
	ego._takt = 0.0


func _process(_d: float) -> bool:
	if warte > 0:
		warte -= 1
		return false
	if ego == null:
		ego = spiel.ego
		if ego == null:
			return false
		ego.brakk.fortschritt.stufe = 5
		return false
	ego.brakk.leben = ego.brakk.max_leben
	if fall == -1:
		if ego.landet():
			return false
		if not _bahn(spiel.karte):
			pruefe(false, "keine freie Reihe")
			quit(1)
			return true
		spiel.starte_welle(true)
		ego.brakk.oben = false
		ego.hoehe = 0.0
		ego._setze_fuss(spiel.karte.mitte(start_zelle))
		g1 = _gegner(2.5)
		g2 = _gegner(4.0)
		_naechster()
		return false
	_ziele(g1)
	var w := str(faelle[fall][0])
	var ring := str(faelle[fall][1])
	var art := str(faelle[fall][2])
	var kit = ego.kit
	bilder += 1
	var ms := Time.get_ticks_msec() - t0
	# feuern: Sonde über ihre Waffen, Irrtürmer über die Aktionen
	if held == "sonde7":
		if w == "laser":
			kit._links = false
			kit._rechts = true
		else:
			kit._rechts = false
			kit._links = true
		ego._feuer = ms < 900
		if ms >= 900:
			kit._links = false
			kit._rechts = false
			ego._feuer = false
	else:
		if w == "bolzen":
			if bilder == 1:
				kit.aktion("prellbolzen", true)
			if ms >= 700 and kit._taste_l:
				kit.aktion("prellbolzen", false)
		elif w == "strahl":
			if bilder == 1 and kit.pp != null:
				kit.pp.position = ego._fuss2d() + Vector2(0.0, 6.0 * Werte.ZELLE)   # kein Hack-Ziel im Blick
			if bilder == 1:
				kit._strahl_rest = 0.0
				kit.aktion("hack", true)
			if ms >= 1400 and kit._taste_r:
				kit.aktion("hack", false)
	if ms < 2000:
		return false
	var d1 := 1e6 - g1.leben
	var d2 := 1e6 - g2.leben
	var name := "%s %s mit %s" % [held, w, ring if ring != "" else "ohne Ring"]
	match art:
		"dahinter":
			pruefe(d1 > 0.0 and d2 > 0.0, "%s: Gegner vorn %.0f, dahinter %.0f Schaden" % [name, d1, d2])
		"gebremst":
			pruefe(d1 > 0.0 and g1.gebremst > 0.0, "%s: bremst (%.2f s)" % [name, g1.gebremst])
		"markiert":
			pruefe(d1 > 0.0 and g1.markiert > 0.0, "%s: markiert (%.1f s)" % [name, g1.markiert])
		"schneller", "schaden":
			pruefe(d1 > 0.0, "%s: %.0f Schaden" % [name, d1])
		"flaeche":
			pruefe(d1 > 0.0 and d2 > 0.0, "%s: Fläche – vorn %.0f, daneben %.0f" % [name, d1, d2])
	_naechster()
	return false
