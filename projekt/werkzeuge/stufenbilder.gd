extends SceneTree
## 29.11. Stufen v2: Bilder zur Sichtprüfung – Fabrikmenü mit vier Karten, Hervorheben beim Klick auf Funkturm und
## Formturm, die Zeichen im Gefecht, Übersicht und Experimente-Seite. Offline, Fenster ohne Fokus auf dem zweiten
## Bildschirm.
##   set TD_OFFLINE=1
##   godot --path . --windowed --resolution 1280x720 --position 2020,120 -s werkzeuge/stufenbilder.gd -- <Ausgabeordner> [grafik=neu|hd|klassisch] [teil=menue,funk,gefecht,lexikon]

var aus := "user://"
var grafik := "neu"
var teile: PackedStringArray = ["menue", "funk", "gefecht", "lexikon"]
var bot: BotApi
var schritt := 0
var warte := 0
var _bilder := 0
var _funk := Karte.KEINE
var _turm := Karte.KEINE
var _fabriken := {}
var _seit := 0


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("grafik="):
			grafik = a.get_slice("=", 1)
		elif a.begins_with("teil="):
			teile = a.get_slice("=", 1).split(",")
		else:
			aus = a
	DirAccess.make_dir_recursive_absolute(aus)
	OS.set_environment("TD_GRAFIK", grafik)
	OS.set_environment("TD_MODELL", "")
	Labor.sperren()
	Werte.vollbild = false
	var cfg := ConfigFile.new()
	cfg.load(Werte.EINSTELLUNGEN)
	cfg.set_value("grafik", "vollbild", false)
	cfg.set_value("ton", "musik_prozent", 0)
	cfg.set_value("ton", "effekte_prozent", 0)
	cfg.save(Werte.EINSTELLUNGEN)
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, true)
	Engine.max_fps = 30
	Werte.stufen_vorgabe = Werte.stufen_liste("alle")
	var skript: GDScript = load("res://scripts/main.gd")
	skript.set("naechster_start", "sandbox")
	OS.set_environment("TD_KARTE_NAME", "paulland")
	Werte.setze_anfuehrer("brakk")
	Zufall.gewuenscht = 4242
	var s: Node = load("res://main.tscn").instantiate()
	root.add_child(s)
	bot = BotApi.new(s)


func _bild(name: String) -> void:
	var pfad := aus.path_join("%s_%s.png" % [name, grafik])
	root.get_viewport().get_texture().get_image().save_png(pfad)
	print("BILD ", pfad)
	_bilder += 1


## Tooltip (wie beim Antippen), Plakette nach dem Kauf – und ob jede Zeile in ihre Kachel bzw. Plakette passt.
var _unter := 0

func _tipps_zeigen() -> void:
	var s: Node = bot.spiel
	var m: Fabrikmenue = s._fabrikmenue
	match _unter:
		0:
			m._tipp_fest = "bollwerk"
		1:
			_bild("menue_tipp_stufe3")
			_menue_auf(_fabriken["menue2"])
			m._tipp_fest = "feuerleitung"
		2:
			_bild("menue_tipp_stufe2")
			_menue_auf(_fabriken["tg"])
			m._tipp_fest = "plakette2"
		3:
			_bild("menue_plakette")
			_passt_alles()
			_menue_auf(_fabriken["menue3"])
	_unter += 1
	warte = 12


func _passt_alles() -> void:
	var stil := preload("res://scripts/ui/ui_stil.gd")
	var kachel := floorf((Fabrikmenue.BREITE_NORMAL - 2.0 * Fabrikmenue.PAD - Fabrikmenue.KACHEL_LUECKE * 3.0) / 4.0)
	var platz := Fabrikmenue.BREITE_NORMAL - 2.0 * Fabrikmenue.PAD - 10.0
	var breiteste := 0.0
	var zu_breit: Array = []
	for k: String in Fabrikmenue.KACHEL_NAMEN:
		for z: String in str(Fabrikmenue.KACHEL_NAMEN[k]).split("\n"):
			var b: float = stil.breite(z, stil.KLEIN)
			breiteste = maxf(breiteste, b)
			if b > kachel - 1.0:
				zu_breit.append("%s (%.0f)" % [z, b])
	for typ: String in Werte.STUFEN_TRUPPEN:
		for nr in [2, 3]:
			var wahl: Dictionary = Werte.STUFE_2_WAHL[typ] if nr == 2 else Werte.stufe_3(typ)
			for k: String in wahl:
				var kopf: float = stil.breite(str(wahl[k]["name"]), stil.KLEIN) + stil.breite("Stufe %d" % nr, stil.KLEIN) + 5.0
				if kopf > platz:
					zu_breit.append("Plakette %s (%.0f)" % [wahl[k]["name"], kopf])
				if stil.breite(str(Fabrikmenue.HALBSATZ.get(k, "")), stil.KLEIN) > platz or not Fabrikmenue.HALBSATZ.has(k) or not Fabrikmenue.KACHEL_NAMEN.has(k):
					zu_breit.append("Halbsatz/Name %s" % k)
	print("PASST: Kachel %.0f breit, breiteste Zeile %.1f; zu breit: %s; Fensterbreite %.0f" % [kachel, breiteste, str(zu_breit), bot.spiel._fabrikmenue.size.x])


## Ohne Fokus öffnet das HUD das Pausenmenü – wieder schließen (nicht, wenn die Übersicht selbst pausiert).
func _entpausen() -> void:
	var s: Node = bot.spiel
	if paused and not s._lexikon.visible:
		if s._hud.has_method("pause_aus"):
			s._hud.pause_aus()
		paused = false


func _frei(c: Vector2i, felder: Array) -> bool:
	for d: Vector2i in felder:
		if not bot.spiel.karte.ist_bebaubar(c + d) or bot.spiel.karte.pfad.has(c + d):
			return false
	return true


func _platz_nah_am_weg(felder: Array, meide: Vector2i = Vector2i(-99, -99)) -> Vector2i:
	var k: Karte = bot.spiel.karte
	var beste := Karte.KEINE
	var wert := INF
	for y in range(2, Werte.ZEILEN - 2):
		for x in range(Werte.ZONE_SPALTEN + 3, Werte.SPALTEN - 4):
			var c := Vector2i(x, y)
			if Vector2(c - meide).length() < 6.0 or not _frei(c, felder):
				continue
			var nah := INF
			for w: Vector2i in k.pfad:
				nah = minf(nah, Vector2(w - c).length())
			var v := nah * 10.0 + Vector2(c - Vector2i(Werte.SPALTEN / 2, Werte.ZEILEN / 2)).length()
			if v < wert:
				wert = v
				beste = c
	return beste


func _fabrik(typ: String, wahl2: String, wahl3: String, nahe: Vector2i) -> Vector2i:
	var k: Karte = bot.spiel.karte
	var frei: Array = []
	for y in Werte.ZEILEN:
		for x in range(Werte.ZONE_SPALTEN + 1, Werte.SPALTEN - 1):
			var z := Vector2i(x, y)
			if k.ist_bebaubar(z) and not k.pfad.has(z) and Vector2(z - nahe).length() >= 2.5:
				frei.append(z)
	frei.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return Vector2(a - nahe).length_squared() < Vector2(b - nahe).length_squared())
	for z: Vector2i in frei:
		if not bot.baue(z, "fabrik")["ok"]:
			continue
		bot.fabrik_einheit(z, typ)
		bot.aufwerten(z)
		if wahl2 != "":
			bot.aufwerten(z, wahl2)
		if wahl3 != "":
			bot.aufwerten(z, wahl3)
		return z
	return Karte.KEINE


func _aufbau() -> void:
	var s: Node = bot.spiel
	s.welle = 11
	# Geschützturm (T) mit drei Stellungen
	var form := [Vector2i.ZERO, Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, 1)]
	var stellen := [Vector2i(0, -2), Vector2i(-2, -1), Vector2i(2, -1)]
	_turm = _platz_nah_am_weg(form + stellen)
	for d: Vector2i in stellen:
		bot.baue(_turm + d, "wall")
		bot.baue(_turm + d, "stellung")
	for d: Vector2i in form:
		bot.baue(_turm + d, "wall")
	bot.baue(_turm, "turm")
	# Funkturm (Kreuzung) mit Stellungen im Umkreis
	var kreuz := [Vector2i.ZERO, Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(0, -1)]
	var um := [Vector2i(-2, 0), Vector2i(2, 0), Vector2i(-1, -2), Vector2i(1, 2)]
	_funk = _platz_nah_am_weg(kreuz + um, _turm)
	if _funk != Karte.KEINE:
		for d: Vector2i in um:
			bot.baue(_funk + d, "wall")
			bot.baue(_funk + d, "stellung")
		for d: Vector2i in kreuz:
			bot.baue(_funk + d, "wall")
		bot.baue(_funk, "turm")
	_fabriken["menue2"] = _fabrik("technogunner", "", "", _turm)
	_fabriken["menue3"] = _fabrik("technogunner", "lafette", "", _turm)
	_fabriken["tg"] = _fabrik("technogunner", "feuerleitung", "besatzung", _turm)
	_fabriken["sc"] = _fabrik("scharfschuetze", "spaeher", "markierung", _turm)
	_fabriken["pw"] = _fabrik("plasmawerfer", "plasmaleitung", "abpraller", _turm)
	_fabriken["io"] = _fabrik("plasmawerfer", "ionisierung", "brandfeld", _funk if _funk != Karte.KEINE else _turm)
	_fabriken["pk"] = _fabrik("technogunner", "panzerknacker", "minigun", _funk if _funk != Karte.KEINE else _turm)
	s.schalte_turm_zuweisung(_fabriken["tg"], _turm)
	for d: Vector2i in stellen:
		if d.x != 0:
			s.schalte_zuweisung(_fabriken["pw"], _turm + d)
	print("Aufbau: Geschützturm %s (%s), Funkturm %s (%s)" % [_turm, s.karte.turm_art.get(_turm, "-"), _funk, s.karte.turm_art.get(_funk, "-")])


func _menue_auf(z: Vector2i) -> void:
	bot.spiel._oeffne_fabrikmenue(z)


func _process(_delta: float) -> bool:
	if not bot.bereit() and schritt == 0:
		return false
	_entpausen()
	if bot.spiel._sandbox_leiste != null:
		bot.spiel._sandbox_leiste.modulate.a = 0.0   # das Sandbox-Fenster verdeckt sonst die Tafel (im Spiel gibt es keins)
	if warte > 0:
		warte -= 1
		return false
	var s: Node = bot.spiel
	match schritt:
		0:
			_aufbau()
			s.melde("", 0.0)
			warte = 20
		1:
			if "menue" in teile:
				_menue_auf(_fabriken["menue2"])
				warte = 12
		2:
			if "menue" in teile:
				_bild("menue_stufe2")
				_menue_auf(_fabriken["menue3"])
				warte = 12
		3:
			if "tipp" in teile and _unter < 4:
				_tipps_zeigen()
				return false
			if "menue" in teile:
				_bild("menue_stufe3")
				s._schliesse_fabrikmenue()
			if "funk" in teile or "gefecht" in teile:
				s.leben = 9999
				bot.welle_starten()
				s._tempo_faktor = 2.0
				Engine.time_scale = Werte.SPIELTEMPO * 2.0
				_seit = Time.get_ticks_msec()
			warte = 5
		4:
			# warten, bis Truppen stehen und Gegner am Turm sind
			if "funk" in teile or "gefecht" in teile:
				s.leben = 9999
				var nah := 0
				for g: Gegner in s.gegner:
					if is_instance_valid(g) and g.position.distance_to(s.karte.mitte(_turm)) < 4.5 * Werte.ZELLE:
						nah += 1
				var oben := 0
				for e: Einheit in s.einheiten:
					if e.auf_wall():
						oben += 1
				if (nah < 3 or oben < 3) and Time.get_ticks_msec() - _seit < 120000:
					if s.phase == 0:
						bot.welle_starten()   # Welle vorbei, ohne dass es gepasst hat: die nächste
						s._tempo_faktor = 2.0
						Engine.time_scale = Werte.SPIELTEMPO * 2.0
					return false
				s._tempo_faktor = 1.0
				Engine.time_scale = Werte.SPIELTEMPO * 0.15
				print("Gefecht: %d Gegner am Turm, %d Truppen oben" % [nah, oben])
				warte = 8
		5:
			if "gefecht" in teile:
				_bild("gefecht_zeichen")
				_menue_auf(_turm)
				warte = 10
		6:
			if "gefecht" in teile:
				_bild("klick_geschuetzturm_verbund")
				print("hervorgehoben: ", s.stufenwerk.zeichen.hervorgehoben)
			if "funk" in teile and _funk != Karte.KEINE:
				_menue_auf(_funk)
				warte = 10
		7:
			if "funk" in teile and _funk != Karte.KEINE:
				_bild("klick_funkturm")
				print("hervorgehoben: ", s.stufenwerk.zeichen.hervorgehoben)
			s._schliesse_fabrikmenue()
			if "lexikon" in teile:
				s._lexikon.umschalten()
				warte = 15
		8:
			if "lexikon" in teile:
				var lx: Lexikon = s._lexikon
				for r in lx._daten.size():
					for i in (lx._daten[r] as Array).size():
						if str(lx._daten[r][i].get("name", "")) == "Technogunner":
							lx._reiter = r
							lx._wahl[r] = i
							lx._knoten["Technogunner"] = 2
				warte = 8
		9:
			if "lexikon" in teile:
				_bild("uebersicht_stufe2")
		_:
			print("fertig: %d Bilder" % _bilder)
			quit()
			return true
	schritt += 1
	return false
