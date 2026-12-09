extends SceneTree
## 9.12. (Paul): Holotor des Irrtürmers (ersetzt den Ringtausch) headless prüfen – Lücke zwischen Erdwällen, Ziele je
## Ring (Gegner, Geschosse, Verbündete), Abnutzung, Höchstzahl, Paare mit Mindestabstand, Wall weg → Tor weg,
## PliPlop-Schuss durch ein Lasertor, Lexikonkarte.
##
##   godot --headless --path . --fixed-fps 60 -s werkzeuge/holotortest.gd
##
## Am Ende „TEST HOLOTOR OK“ oder die Fehler.

var spiel: Node
var ego: EgoModus
var warte := 10
var fehler: Array[String] = []
var s := Vector2i.ZERO    # linke Mitte der freien Fläche


func _initialize() -> void:
	Werte.anfuehrer = "irrtuermer"
	var main_skript: GDScript = load("res://scripts/main.gd")
	main_skript.set("naechster_start", "brakk")
	spiel = load("res://main.tscn").instantiate()
	root.add_child(spiel)
	spiel.protokoll_an = false


func pruefe(ok: bool, text: String) -> void:
	print("%s %s" % ["OK  " if ok else "FEHL", text])
	if not ok:
		fehler.append(text)


func _flaeche(k: Karte) -> bool:
	for y in range(3, Werte.ZEILEN - 3):
		for x in range(Werte.ZONE_SPALTEN + 1, Werte.SPALTEN - 17):
			var ok := true
			for dx in 17:
				for dy in [-2, -1, 0, 1, 2]:
					var z := Vector2i(x + dx, y + dy)
					if not k.ist_frei(z) or k.ist_basis(z) or k.checkpoints.has(z):
						ok = false
			if ok:
				s = Vector2i(x, y)
				return true
	# keine ganz freie Fläche: eine ohne Basis und Checkpoints frei räumen
	for y in range(3, Werte.ZEILEN - 3):
		for x in range(Werte.ZONE_SPALTEN + 1, Werte.SPALTEN - 17):
			var ok := true
			for dx in 17:
				for dy in [-2, -1, 0, 1, 2]:
					var z := Vector2i(x + dx, y + dy)
					if k.ist_basis(z) or k.checkpoints.has(z) or not k.in_karte(z):
						ok = false
			if ok:
				for dx in 17:
					for dy in [-2, -1, 0, 1, 2]:
						var z := Vector2i(x + dx, y + dy)
						if not k.ist_frei(z):
							k.entferne(z)
				s = Vector2i(x, y)
				return true
	return false


func _gegner(z: Vector2i) -> Gegner:
	var g := Gegner.new()
	spiel.figuren.add_child(g)
	g.start(spiel, spiel.karte, "hund", 1.0, z, spiel.karte.erstes_ziel())
	spiel.gegner.append(g)
	g.position = spiel.karte.mitte(z)
	g.set_process(false)
	g.set_physics_process(false)
	g.max_leben = 1e6
	g.leben = 1e6
	return g


func _hand(ring: String) -> void:
	var f: BrakkFortschritt = ego.brakk.fortschritt
	f.ringe.clear()
	f.held_st.clear()
	f.held_bez.clear()
	f.held_runde.clear()
	f.ringe.append(ring)
	f.ring_stufen[ring] = 1
	f.held_st.append(1)
	f.held_bez.append(0)
	f.held_runde.append(1)
	f.gewaehlt = 0


## Senkrechte Lücke (3 Felder) in Spalte s.x + dx: Wälle darüber und darunter.
func _wand(dx: int) -> void:
	var k: Karte = spiel.karte
	for z: Vector2i in [s + Vector2i(dx, -2), s + Vector2i(dx, 2)]:
		k.setze(z, Karte.WALL)


func _process(_d: float) -> bool:
	if warte > 0:
		warte -= 1
		return false
	if ego == null:
		ego = spiel.ego
		if ego == null:
			return false
		ego.brakk.fortschritt.stufe = 9
		ego.brakk.fortschritt.alle_frei = true
		return false
	if ego.landet():
		return false
	_alles()
	if fehler.is_empty():
		print("TEST HOLOTOR OK")
		quit(0)
	else:
		print("TEST HOLOTOR FEHLER (%d)" % fehler.size())
		quit(1)
	return true


func _alles() -> void:
	var k: Karte = spiel.karte
	if not _flaeche(k):
		pruefe(false, "keine freie Fläche")
		return
	spiel.starte_welle(true)
	ego.brakk.oben = false
	ego.hoehe = 0.0
	ego._setze_fuss(k.mitte(s + Vector2i(0, 0)))
	var kit: EgoIrrtuermer = ego.kit
	var tor := kit.tor
	pruefe(Werte.ANFUEHRER_EGO["irrtuermer"]["tasten"]["V"] == "holotor" and not Werte.ANFUEHRER_EGO["irrtuermer"]["ab"].has("ringtausch"), "Taste V ist das Holotor (kein Ringtausch mehr)")
	for dx in [3, 7, 11, 15]:
		_wand(dx)
	var l := tor.luecke(s + Vector2i(3, 0))
	pruefe(not l.is_empty() and (l["zellen"] as Array).size() == 3, "Lücke zwischen zwei Erdwällen: 3 Felder")
	pruefe(tor.luecke(s + Vector2i(5, 0)).is_empty(), "ohne Wälle keine Lücke")
	# ohne Ring
	ego.brakk.fortschritt.ringe.clear()
	pruefe(tor.setzen() != "", "ohne Ring an der Hand kein Tor")
	# Gegner-Tore: Gel (Spalte 3) und Brand (Spalte 7) – 4 Felder auseinander → Paar Dampf
	_hand("plasmagel")
	pruefe(tor.setzen_bei(s + Vector2i(3, 0), "plasmagel") == "", "Geltor gesetzt")
	_hand("brandfeld")
	pruefe(tor.setzen_bei(s + Vector2i(7, 1), "brandfeld") == "", "Brandtor gesetzt")
	var g := _gegner(s + Vector2i(3, -1))
	var ladung0 := float(tor.tore[0]["ladung"])
	tor.weiter(0.016)
	pruefe(g.gebremst > 0.0 and float(tor.tore[0]["ladung"]) < ladung0, "Geltor: Gegner gebremst %.1f s, Ladung %d → %d" % [g.gebremst, ladung0, float(tor.tore[0]["ladung"])])
	var gb := g.gebremst
	tor.weiter(0.016)
	pruefe(float(tor.tore[0]["ladung"]) == ladung0 - 1.0, "Sperre: im Tor stehen löst nicht jedes Bild aus")
	g.position = k.mitte(s + Vector2i(7, 0))
	var leben := g.leben
	tor.weiter(0.016)
	pruefe(int(tor.paare_ausgeloest.get("brandfeld+plasmagel", 0)) == 1 and g.leben < leben, "Paar Dampf: gebremst + Brand → Dampfstoß (Leben %.0f → %.0f)" % [leben, g.leben])
	pruefe(gb > 0.0 and kit._glut.size() > 0, "Brandtor: Gegner brennt nach")
	# Verbündete: Feuerteam in Spalte 11, der Irrtürmer läuft durch
	_hand("feuerteam")
	pruefe(tor.setzen_bei(s + Vector2i(11, 0), "feuerteam") == "", "Feuerteam-Tor gesetzt")
	pruefe(tor.takt_faktor("held") == 1.0, "vor dem Durchlaufen kein Takt-Vorteil")
	ego._setze_fuss(k.mitte(s + Vector2i(11, 0)))
	tor.weiter(0.016)
	pruefe(tor.takt_faktor("held") < 1.0, "Feuerteam-Tor: Irrtürmer feuert schneller (Pause ×%.2f)" % tor.takt_faktor("held"))
	ego._setze_fuss(k.mitte(s + Vector2i(0, 0)))
	pruefe(tor.tore.size() == 3, "drei Tore stehen")
	# Höchstzahl: ein viertes ersetzt das älteste (Gel)
	_hand("laser")
	pruefe(tor.setzen_bei(s + Vector2i(15, 0), "laser") == "", "viertes Tor (Laser) gesetzt")
	var ringe: Array = tor.tore.map(func(t: Dictionary) -> String: return str(t["ring"]))
	pruefe(tor.tore.size() == 3 and not ringe.has("plasmagel"), "Höchstens 3: das älteste (Gel) ist weg – %s" % [ringe])
	# Geschosse: Laser (15) + Durchschuss (3, wieder frei) – Paar Glühbohrer
	_hand("durchschuss")
	tor.abkling = 0.0
	pruefe(tor.setzen_bei(s + Vector2i(3, 0), "durchschuss") == "", "Durchschuss-Tor gesetzt (ersetzt Brand als ältestes)")
	var m := {}
	for t: Dictionary in tor.gekreuzt(k.mitte(s + Vector2i(1, 0)), k.mitte(s + Vector2i(16, 0))):
		tor.geschoss_durch(m, t)
	pruefe(absf(float(m.get("mal", 1.0)) - 1.3) < 0.01 and bool(m.get("tor_durch_offen", false)), "Geschoss durch Laser + Durchschuss: ×%.2f Schaden, durchschlägt" % float(m.get("mal", 1.0)))
	pruefe(HoloTore.hat_paar(m, "durchschuss+laser") and tor.durch_anteil(m) == 1.0, "Paar Glühbohrer: Durchschlag mit vollem Schaden")
	var m2 := {}
	for t: Dictionary in tor.gekreuzt(k.mitte(s + Vector2i(1, 0)), k.mitte(s + Vector2i(5, 0))):
		tor.geschoss_durch(m2, t)
	pruefe(not m2.has("mal") and tor.durch_anteil(m2) == 0.6, "nur Durchschuss-Tor: kein Paar, Durchschlag 60 %")
	# echter Bolzen durch das Durchschuss-Tor (Spalte 3)
	var dt_tor: Dictionary = tor.tore[tor.tore.size() - 1]
	var l0 := float(dt_tor["ladung"])
	var gz := _gegner(s + Vector2i(6, 0))
	# Bolzen wie aus schuss(): von Spalte 0 waagerecht auf den Gegner (Kamera steht im Test nicht nach)
	var p0 := ego._zu3d(k.mitte(s), 0.6)
	var r0 := (ego._zu3d(gz.position, 0.42) - p0).normalized()
	var kn := kit._bolzen_knoten()
	ego.hd.add_child(kn)
	kit._bolzen.append({"p": p0, "v": r0 * 15.0, "weg": 0.0, "prall": 0, "knoten": kn, "durch": [], "mal": 1.0, "ohne": [], "gprall": 0, "glut": false})
	for i in 90:
		kit._bolzen_weiter(1.0 / 60.0)
	pruefe(float(dt_tor["ladung"]) < l0, "echter Bolzen fliegt durchs Durchschuss-Tor (Ladung %.2f → %.2f)" % [l0, float(dt_tor["ladung"])])
	# PliPlop-Schuss durch das Lasertor trifft härter
	var ziel := _gegner(s + Vector2i(16, 0))
	kit.pp.position = k.mitte(s + Vector2i(13, 0))
	var vor := ziel.leben
	kit.pfad_feuer(kit.pp.position, ego._zu3d(kit.pp.position, 0.55), ziel, "", "pliplop", "pp")
	var mit := vor - ziel.leben
	kit.pp.position = k.mitte(s + Vector2i(16, -1))
	vor = ziel.leben
	kit.pfad_feuer(kit.pp.position, ego._zu3d(kit.pp.position, 0.55), ziel, "", "pliplop", "pp")
	var ohne := vor - ziel.leben
	pruefe(mit > ohne * 1.2, "PliPlop-Schuss durchs Lasertor: %.1f statt %.1f Schaden" % [mit, ohne])
	# Wall weg → Tor fällt
	var n := tor.tore.size()
	k.entferne(s + Vector2i(15, -2))
	if k.inhalt(s + Vector2i(15, -2)) == Karte.WALL:
		k.setze(s + Vector2i(15, -2), Karte.FREI)
	tor.weiter(0.016)
	pruefe(tor.tore.size() == n - 1, "Wall weg: das Lasertor fällt")
	# Abnutzung: Ladung leer → weg
	var t0: Dictionary = tor.tore[0]
	t0["ladung"] = 0.0
	tor.weiter(0.016)
	pruefe(not tor.tore.has(t0), "Ladung leer: Tor verschwindet")
	# Lexikon und Texte
	var lex: Object = load("res://scripts/lexikon.gd").new()
	var karte: Dictionary = lex.call("_holotor_karte", "irrtuermer")
	pruefe(str(karte.get("name", "")) == "Holotor" and (karte.get("abschnitte", []) as Array).size() >= 5, "Lexikonkarte Holotor (Ziele und Paare)")
	if lex is Node:
		(lex as Node).free()
	for r: String in Werte.HOLOTOR["ringe"]:
		pruefe(Werte.holotor_text(r, 1).find("{w}") < 0 and BrakkFortschritt.RINGE.has(r), "Text Holotor %s" % r)
	tor.alle_weg()
