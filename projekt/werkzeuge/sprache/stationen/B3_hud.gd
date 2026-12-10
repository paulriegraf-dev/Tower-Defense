extends RefCounted
## Station B3: Normalspiel (PaulLand, Brakk) – HUD in der Bauphase, Schadensliste, Pausenmenü mit Einstellungen und
## Rückfrage, Fabrik-, Turm-, Batterie- und Generatormenü, Einblendungen (Abrechnung, Banner, Erfolg).

const Tour := preload("res://werkzeuge/sprache/sprachtour.gd")


func ablauf(tour: Tour) -> void:
	Werte.setze_anfuehrer("brakk")
	var s := tour.spiel_starten("normal")
	await tour.warte(3.0)
	await tour.aufnehmen("hud")
	var hud: Node = s.get("_hud")
	# Schadensliste
	hud.call("_schadensliste_klick")
	await tour.warte(0.6)
	await tour.aufnehmen("schadensliste")
	hud.call("_schadensliste_klick")
	# Menüs an Gebäuden (wie werkzeuge/menuebilder.gd)
	var bot := BotApi.new(s)
	s.set("welle", 11)
	s.set("budget", 9000)
	var zf := _platz(s, [Vector2i.ZERO])
	bot.baue(zf, "fabrik")
	var t := [Vector2i.ZERO, Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, -1)]
	var zt := _platz(s, t)
	for d: Vector2i in t:
		bot.baue(zt + d, "wall")
	bot.baue(zt, "turm")
	var pilot := Karte.KEINE
	for z: Vector2i in s.get("fabriken"):
		if str(s.get("fabriken")[z]["typ"]) == "pilot":
			pilot = z
	var turm3 := str((Werte.TURM_STUFE_3["geschuetz"] as Dictionary).keys()[0])
	var ansichten := [
		["fabrik_stufe0", zf, func() -> void: _fabrik(s, zf, "technogunner", 0, "", "")],
		["fabrik_stufe1_gunner", zf, func() -> void: _fabrik(s, zf, "technogunner", 1, "", "")],
		["fabrik_stufe1_scharf", zf, func() -> void: _fabrik(s, zf, "scharfschuetze", 1, "", "")],
		["fabrik_stufe1_plasma", zf, func() -> void: _fabrik(s, zf, "plasmawerfer", 1, "", "")],
		["fabrik_stufe2", zf, func() -> void: _fabrik(s, zf, "technogunner", 2, "lafette", "")],
		["fabrik_stufe2_scharf", zf, func() -> void: _fabrik(s, zf, "scharfschuetze", 2, "kaliber", "")],
		["fabrik_stufe2_plasma", zf, func() -> void: _fabrik(s, zf, "plasmawerfer", 2, "ueberladung", "")],
		["fabrik_fertig", zf, func() -> void: _fabrik(s, zf, "technogunner", 3, "feuerleitung", "besatzung")],
		["turm_stufe1", zt, func() -> void: _turm(s, zt, 1, "")],
		["turm_stufe2", zt, func() -> void: _turm(s, zt, 2, "")],
		["turm_fertig", zt, func() -> void: _turm(s, zt, 3, turm3)],
	]
	if pilot != Karte.KEINE:
		ansichten.append(["batterie_stufe0", pilot, func() -> void: _fabrik(s, pilot, "pilot", 0, "", "")])
		ansichten.append(["batterie_kaliber1", pilot, func() -> void: _fabrik(s, pilot, "pilot", 1, "", "kaliber")])
	for a: Array in ansichten:
		s.call("_schliesse_fabrikmenue")
		s.set("phase", 0)
		(a[2] as Callable).call()
		s.call("melde", "", 0.0)
		var fm: Node = s.get("_fabrikmenue")
		fm.set("_vom_finger", false)
		fm.call("oeffne", a[1])
		await tour.warte(0.6)
		await tour.aufnehmen(str(a[0]))
	s.call("_schliesse_fabrikmenue")
	await tour.warte(0.3)
	# Pausenmenü
	tour.pause_lassen = true
	hud.call("pause_an")
	await tour.warte(0.8)
	await tour.aufnehmen("pause")
	hud.call("_einstellungsseite")
	await tour.warte(0.6)
	await tour.aufnehmen("pause_einstellungen")
	hud.call("_hauptseite")
	hud.set("_pause_seit_ms", -100000)
	hud.call("_nachfragen", "neustart")
	await tour.warte(0.4)
	await tour.aufnehmen("pause_nachfrage")
	hud.call("pause_aus")
	tour.pause_lassen = false
	await tour.warte(0.5)
	# Einblendungen
	var ein: Node = s.get("_einblendung")
	ein.call("abrechnung", Sprache.t("RUNDE %d ÜBERSTANDEN") % 7, [[Sprache.t("Beute"), 96], [Sprache.t("Rundenbonus"), 40], [Sprache.t("Zinsen"), 34]])   # wie main.gd: Texte kommen übersetzt
	await tour.warte(1.5)
	await tour.aufnehmen("abrechnung")
	ein.call("banner", Sprache.t("GEGENANGRIFF!"), Sprache.t("Der Schild ist gefallen – zerstört das HQ der Myriaden."), Color("e08a4f"))
	await tour.warte(1.0)
	await tour.aufnehmen("banner")
	Erfolge.einblendung("Sparfuchs", "In einer Runde mindestens 40 Zinsen kassiert.", "")
	await tour.warte(1.0)
	await tour.aufnehmen("erfolg")


func _platz(s: Node, felder: Array) -> Vector2i:
	var k: Karte = s.get("karte")
	var beste := Karte.KEINE
	var wert := INF
	for y in range(2, Werte.ZEILEN - 2):
		for x in range(Werte.ZONE_SPALTEN + 2, Werte.SPALTEN - 3):
			var z := Vector2i(x, y)
			if felder.any(func(d: Vector2i) -> bool: return not k.ist_bebaubar(z + d) or k.pfad.has(z + d)):
				continue
			var v := Vector2(z).distance_to(Vector2(Werte.SPALTEN * 0.45, Werte.ZEILEN / 2.0))
			if v < wert:
				wert = v
				beste = z
	return beste


func _fabrik(s: Node, z: Vector2i, typ: String, stufe: int, wahl2: String, faehigkeit: String) -> void:
	var f: Dictionary = s.get("fabriken")[z]
	f["typ"] = typ
	f["stufe"] = stufe
	f["wahl2"] = wahl2
	f["faehigkeit"] = faehigkeit
	(s.get("karte") as Karte).fabrik_stufe[z] = stufe
	s.set("budget", 900)


func _turm(s: Node, z: Vector2i, stufe: int, faehigkeit: String) -> void:
	var k: Karte = s.get("karte")
	k.turm_art[z] = "geschuetz"
	k.turm_stufe[z] = stufe
	k.turm_faehigkeit[z] = faehigkeit
	s.set("budget", 900)
