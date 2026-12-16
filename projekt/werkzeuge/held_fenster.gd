extends SceneTree
## 8.12. (Paul): Fenster-Werkzeug für Bilder aus der Ego-Sicht von Sonde 7 und Irrtürmer (wie brakk_handfenster.gd).
##
##   TD_OFFLINE=1 godot --path . -s werkzeuge/held_fenster.gd -- <held> <szene> <ordner> [sekunden]
##
## held: sonde7 / irrtuermer. Szenen: ruhe, schrot / sondengewehr / luftschlag (Sonde 7: Rufwaffe), feuer (Linksklick halten – bei Sonde 7 bis ins Nachladen), ring (Mausrad:
## Ringwechsel mit Holo-Ring), hack (Irrtürmer: Rechtsklick auf den PliPlop), wechsel (Brakk → Sonde 7 → Irrtürmer im
## Übungsgelände). Stufe 9, vier Ringe. Speichert je Bild eine PNG (<ordner>/<held>_<szene>_0000.png …).

var spiel: Node
var ego: EgoModus
var held := "sonde7"
var szene := "ruhe"
var ordner := "user://heldfenster"
var warte := 30
var t := -1.0
var n := 0
var dauer := 3.0
var _schritt := 0


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	if a.size() >= 1:
		held = a[0]
	if a.size() >= 2:
		szene = a[1]
	if a.size() >= 3:
		ordner = a[2]
	if a.size() >= 4:
		dauer = float(a[3])
	DirAccess.make_dir_recursive_absolute(ordner)
	var gr := OS.get_environment("TD_FENSTER")   # z. B. 1920x1080 (Standard 1280x720)
	DisplayServer.window_set_size(Vector2i(int(gr.split("x")[0]), int(gr.split("x")[1])) if gr.contains("x") else Vector2i(1280, 720))
	Engine.max_fps = 30
	BrakkTutorial.erzwingen = false
	BrakkTutorial.direkt = szene in ["wechsel", "terminal"]   # Übungsgelände ohne Frage (wie Startmenü → Tutorial)
	Werte.setze_anfuehrer("brakk" if szene in ["wechsel", "terminal"] else held)
	var main_skript: GDScript = load("res://scripts/main.gd")
	main_skript.set("naechster_start", "brakk")
	spiel = load("res://main.tscn").instantiate()
	root.add_child(spiel)
	spiel.protokoll_an = false


func _process(dt: float) -> bool:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if paused and szene not in ["wechsel", "terminal"]:
		var h: Variant = spiel.get("_hud")
		if h != null:
			h.pause_aus()
		paused = false
	if warte > 0:
		warte -= 1
		return false
	if ego == null:
		ego = spiel.ego
		if ego == null:
			return false
		warte = 70   # Einflug abwarten
		_vorbereiten()
		return false
	if t < 0.0:
		t = 0.0
	t += dt
	var k: Kommandant = spiel.kommandant
	k.leben = k.max_leben
	_szene()
	Ruckelwaechter.ueberspringen()   # Bild speichern ist kein Hänger des Spiels (TD_RUCKEL)
	var img := root.get_texture().get_image()
	img.save_png("%s/%s_%s_%04d.png" % [ordner, held, szene, n])
	n += 1
	if t >= dauer:
		print("FENSTER %s %s fertig: %d Bilder" % [held, szene, n])
		quit(0)
	return false


func _vorbereiten() -> void:
	for nd: Node in root.find_children("*", "", true, false):
		if nd is BrakkTutorial and szene != "wechsel":
			(nd as BrakkTutorial)._ablehnen()
	var f := ego.brakk.fortschritt
	f.stufe = 9
	f.alle_frei = true
	f.ringe.clear()
	f.held_st.clear()
	f.held_bez.clear()
	f.held_runde.clear()
	for r: String in ["durchschuss", "laser", "feuerteam", "plasmagel"]:
		f.ringe.append(r)
		f.ring_stufen[r] = 2
		f.held_st.append(2)
		f.held_bez.append(175)
		f.held_runde.append(1)
	f.gewaehlt = 0
	ego.brakk.max_leben = maxf(ego.brakk.max_leben, 300.0)
	spiel.budget = 5000


func _szene() -> void:
	match szene:
		"feuer":
			ego._feuer = true
			if ego.kit is EgoSonde:
				(ego.kit as EgoSonde)._links = true
		"schrot", "schildpistole", "luftschlag":
			# Sonde 7: Waffe in der Hand, dann feuern (Schild und Pistole: ab 1,2 s Schild hoch, bei 2 s Schildstoß)
			if _schritt == 0 and ego.kit is EgoSonde:
				_schritt = 1
				(ego.kit as EgoSonde)._rufe(szene)
			if t > 0.8 and ego.kit is EgoSonde:
				var ks := ego.kit as EgoSonde
				ks._links = fmod(t, 1.0) < 0.15 if szene != "schildpistole" else fmod(t, 0.4) < 0.1
				if szene == "schildpistole":
					ks._rechts = t > 1.2 and t < 2.4
					if t > 2.0 and _schritt == 1:
						_schritt = 2
						ks._schildstoss()
		"mpleer":
			# Sonde 7: MP feuert, die Energiezelle leert sich
			if ego.kit is EgoSonde:
				(ego.kit as EgoSonde)._links = true
		"laser":
			if ego.kit is EgoSonde:
				(ego.kit as EgoSonde)._rechts = true
		"teleport":
			if ego.kit is EgoSonde:
				(ego.kit as EgoSonde)._tele_vorschau = true
				ego.nick = -0.25
		"ring":
			if (t > 0.4 and _schritt == 0) or (t > 2.2 and _schritt == 1):
				_schritt += 1
				ego.ringwerk._ring_waehlen(1)
		"holotor":
			# 9.12. (Paul): zwei Holotore vor dem Irrtürmer (Laser vorn, Gel dahinter), er feuert hindurch
			if _schritt == 0 and ego.kit is EgoIrrtuermer:
				_schritt = 1
				_holotore(ego.kit as EgoIrrtuermer)
			if t > 1.2 and _schritt == 1:
				_schritt = 2
				(ego.kit as EgoIrrtuermer).aktion("holotor", true)   # zweites Tor wirklich mit dem Fadenkreuz (Vorschau, Aufbau)
			if t > 2.0 and _schritt == 2:
				_schritt = 3
				ego.nick = -0.06
			ego._feuer = t > 2.2 and fmod(t, 0.9) < 0.3
		"hack":
			if t > 0.3 and _schritt == 0 and ego.kit is EgoIrrtuermer:
				_schritt = 1
				var kit := ego.kit as EgoIrrtuermer
				kit._hack_ziel = {"art": "pliplop", "zelle": Karte.KEINE}
				kit._hack = true
		"ueberladen":
			# 8.12.: Irrtürmer [Q] – Auslösung, dann beide Finger im Dauerfeuer
			if ego.kit is EgoIrrtuermer:
				var ki := ego.kit as EgoIrrtuermer
				if t > 0.3 and _schritt == 0:
					_schritt = 1
					ki._ueberladen_rest = 0.0
					ki.aktion("ueberladen", true)
				if t > 0.5 and _schritt == 1:
					_schritt = 2
					ki.aktion("prellbolzen", true)
		"strahl":
			# 8.12.: Irrtürmer – Linksklick halten (Dreischuss, dann laden), bei 2,2 s loslassen = Fingerstrahl
			if ego.kit is EgoIrrtuermer:
				var ki := ego.kit as EgoIrrtuermer
				if t > 0.3 and _schritt == 0:
					_schritt = 1
					ki.aktion("hack", true)   # 8.12.: Rechtsklick ohne Hack-Ziel lädt
				if t > 2.2 and _schritt == 1:
					_schritt = 2
					ki.aktion("hack", false)
		"treppe":
			# 8.12.: Lichttreppe [E] – nur die Handgeste (Aufbau künstlich laufen lassen)
			if t > 0.4 and t < 1.6:
				ego.lichtwerk._treppe_aufbau = t - 0.4
			elif t >= 1.6:
				ego.lichtwerk._treppe_aufbau = -1.0
		"treppe3d":
			# 9.12. (Paul: Treppe wie bei Brakk): Erdwall 3 Felder vor dem Helden, [E] wirft die Lichttreppe wirklich
			if _schritt == 0:
				_schritt = 1
				var k: Karte = spiel.karte
				var v := ego._vorne()
				var f := Vector2i(signi(roundi(v.x)), 0) if absf(v.x) >= absf(v.z) else Vector2i(0, signi(roundi(v.z)))
				var z := k.zelle_bei(ego._fuss2d()) + f * 3
				for q in [Vector2i.ZERO, Vector2i(f.y, f.x), -Vector2i(f.y, f.x)]:
					if k.inhalt(z + q) != Karte.WALL:
						k.entferne(z + q)
						k.setze(z + q, Karte.WALL)
				ego.nick = -0.18
			if t > 0.5 and _schritt == 1:
				_schritt = 2
				ego._aktion("E", true)
				ego._aktion("E", false)
		"turmwahl":
			# 8.12.: Brakk-Modus – [4] Turm mit Turmwahl-Liste, bei 1,2 s Mausrad weiter
			if t > 0.4 and _schritt == 0:
				_schritt = 1
				spiel.waehle(Karte.TURM)
			if t > 1.2 and _schritt == 1:
				_schritt = 2
				spiel.brakk_turm_wechseln(2)
		"terminal":
			# Übungsgelände: Ringe-Tafel des Lichtterminals mit „Held üben“, dann Sonde 7
			if t > 4.0 and _schritt == 0:
				_schritt = 1
				ego.ringwerk._terminal_auf()
			if t > 4.8 and _schritt == 1:
				_schritt = 2
				ego.wechsle_anfuehrer("sonde7")
				ego._terminal.queue_redraw()
		"wechsel":
			# Übungsgelände: Lichtterminal-Hilfe auf, unten „Held“ nacheinander Sonde 7, Irrtürmer, zu
			if t > 4.0 and _schritt == 0:
				_schritt = 1
				BrakkHilfe.oeffne(spiel, true)
				print("HILFE offen: ", ego.hilfe != null, " Übung: ", spiel.tutorial)
			if t > 4.6 and _schritt == 1 and ego.hilfe != null:
				_schritt = 2
				ego.hilfe._held("sonde7")
				print("HELD jetzt: ", ego.anfuehrer())
			if t > 5.4 and _schritt == 2 and ego.hilfe != null:
				_schritt = 3
				ego.hilfe._held("irrtuermer")
				print("HELD jetzt: ", ego.anfuehrer())
			if t > 6.2 and _schritt == 3 and ego.hilfe != null:
				_schritt = 4
				ego.hilfe.schliessen()


## Erdwälle und zwei Tore in Blickrichtung (3 und 6 Felder vor dem Helden, Lücke 3 Felder quer zum Blick).
func _holotore(kit: EgoIrrtuermer) -> void:
	var k: Karte = spiel.karte
	var v := ego._vorne()
	var f := Vector2i(signi(roundi(v.x)), 0) if absf(v.x) >= absf(v.z) else Vector2i(0, signi(roundi(v.z)))
	var q := Vector2i(f.y, f.x)
	var h := k.zelle_bei(ego._fuss2d())
	var ringe := ["laser", "plasmagel"]
	for i in 2:
		var mitte := h + f * (3 + 3 * i)
		for z: Vector2i in [mitte - q * 2, mitte + q * 2]:
			if k.inhalt(z) != Karte.FREI:
				k.entferne(z)
			k.setze(z, Karte.WALL)
		for d in [-1, 0, 1]:
			if k.inhalt(mitte + q * d) == Karte.WALL:
				k.entferne(mitte + q * d)
		if i == 0:
			print("Holotor %s: %s" % [ringe[i], kit.tor.setzen_bei(mitte, ringe[i])])
	kit.tor.abkling = 0.0
	var f2 := ego.brakk.fortschritt
	f2.gewaehlt = maxi(0, f2.ringe.find("plasmagel"))   # Gel an der Hand für das zweite Tor
	var g := Gegner.new()
	spiel.figuren.add_child(g)
	g.start(spiel, k, "hund", 1.0, h + f * 8, k.erstes_ziel())
	spiel.gegner.append(g)
	g.position = k.mitte(h + f * 8)
	g.max_leben = 1e6
	g.leben = 1e6
	g.set_process(false)
	g.set_physics_process(false)
	ego.nick = -0.13   # Blick auf den Boden in der zweiten Lücke (6 Felder vor dem Helden)
