extends SceneTree
## Laserzaun ausrichten: erlaubte Ziele, Ziel wählen, Automatik ohne Wahl, Zielwall fällt, Speichern/Laden (Feld 13),
## Bauprotokoll -> Phantom, Bedienung (Klick, Rechtsklick), Hinweiszeichen.
##
## Aufruf: godot --headless --path . --fixed-fps 60 --audio-driver Dummy -s werkzeuge/zauntest.gd

var fehler := 0
var nur := ""
var bot: BotApi
var schritt := "start"
var s: Node
var k: Karte
var m: TurmStufe4
var _gebaut: Array[Vector2i] = []


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("nur="):
			nur = a.get_slice("=", 1)
	OS.set_environment("TD_MODELL", "")
	OS.set_environment("TD_STUFEN", "")
	OS.set_environment("TD_GRAFIK", "neu")
	Labor.sperren()


func _pruefe(ok: bool, text: String) -> void:
	print(("OK   " if ok else "FEHL ") + text)
	if not ok:
		fehler += 1


func _teil(name: String) -> bool:
	return nur == "" or name.contains(nur)


func _process(_delta: float) -> bool:
	match schritt:
		"start":
			var skript: GDScript = load("res://scripts/main.gd")
			skript.set("naechster_start", "sandbox")
			OS.set_environment("TD_KARTE_NAME", "paulland")
			Werte.setze_anfuehrer("brakk")
			Werte.herausforderung = ""
			Zufall.gewuenscht = 4242
			var szene: Node = load("res://main.tscn").instantiate()
			root.add_child(szene)
			bot = BotApi.new(szene)
			schritt = "warte"
		"warte":
			if bot.bereit():
				s = bot.spiel
				k = s.karte
				m = s.turm_stufe4
				s.ohne_spuren = true
				_alles()
				print("TEST ZAUN %s (%d Fehler)" % ["OK" if fehler == 0 else "FEHLGESCHLAGEN", fehler])
				quit(0 if fehler == 0 else 1)
				return true
	return false


# ------------------------------------------------------------------ Aufbau

## Linke obere Ecke eines freien Rechtecks (w × h) außerhalb der Zone, das den Gegnerweg nicht berührt.
func _frei(w: int, h: int, ab_x: int = 0) -> Vector2i:
	var weg := {}
	for z: Vector2i in k.pfad:
		weg[z] = true
	for y in range(1, Werte.ZEILEN - h):
		for x in range(maxi(Werte.ZONE_SPALTEN + 2, ab_x), Werte.SPALTEN - w - 1):
			var gut := true
			for dy in h:
				for dx in w:
					var c := Vector2i(x + dx, y + dy)
					gut = gut and k.ist_frei(c) and not weg.has(c) and not k.checkpoints.has(c) and not k.ist_basis(c)
			if gut:
				return Vector2i(x, y)
	return Karte.KEINE


## Turm direkt hinstellen (ohne Stützen – der Irrtürmer braucht keine): Art, Stufe, Stufe-3-Fähigkeit, Verwandlung.
func _turm(z: Vector2i, art: String, stufe: int, s3: String = "", s4: String = "") -> void:
	if k.inhalt(z) != Karte.WALL:
		k.setze(z, Karte.WALL)
	k.ausbau[z] = Karte.TURM
	k.turm_art[z] = art
	k.turm_stufe[z] = stufe
	if s3 != "":
		k.turm_faehigkeit[z] = s3
	else:
		k.turm_faehigkeit.erase(z)
	if s4 != "":
		k.turm_stufe4[z] = s4
	else:
		k.turm_stufe4.erase(z)
	k.turm_schaden.erase(z)
	_gebaut.append(z)


func _gegner(typ: String, zelle: Vector2i, leben: float = 1.0e6, versatz: Vector2 = Vector2.ZERO) -> Gegner:
	var g := Gegner.new()
	s.figuren.add_child(g)
	g.start(s, k, typ, 1.0, zelle, 0)
	g.position = k.mitte(zelle) + versatz
	g.max_leben = leben
	g.leben = leben
	s.gegner.append(g)
	return g


func _wall(z: Vector2i) -> void:
	k.setze(z, Karte.WALL)
	_gebaut.append(z)


func _klick(z: Vector2i, knopf: MouseButton = MOUSE_BUTTON_LEFT) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = knopf
	e.pressed = true
	m.zaun.eingabe(e, z)


func _alles() -> void:
	# Turm drei Felder über einem geraden Wegstück; unten (über den Weg) und rechts (neben dem Weg) je ein Erdwall
	var stelle := Karte.KEINE
	for i in range(1, k.pfad.size() - 1):
		var c: Vector2i = k.pfad[i]
		if k.pfad[i - 1].y != c.y or k.pfad[i + 1].y != c.y or c.x <= Werte.ZONE_SPALTEN + 1:
			continue
		var ok := true
		for d: Vector2i in [Vector2i(0, -2), Vector2i(0, -1), Vector2i(0, 1), Vector2i(0, 2), Vector2i(0, 3), Vector2i(1, -2), Vector2i(2, -2), Vector2i(3, -2), Vector2i(4, -2)]:
			ok = ok and k.ist_frei(c + d) and not k.pfad.has(c + d) and not k.checkpoints.has(c + d)
		if ok:
			stelle = c
			break
	_pruefe(stelle != Karte.KEINE, "Platz für den Laserzaun")
	if stelle == Karte.KEINE:
		return
	var t := stelle + Vector2i(0, -2)
	var unten := stelle + Vector2i(0, 2)
	var rechts := t + Vector2i(4, 0)
	_turm(t, "lanze", 4, "durchschlag", "laserzaun")
	m._zaeune_berechnen()
	_pruefe(not m.zaeune.has(t) and m.zaun.zustand(t) == "fehlt" and m.zaun_sorgen.has(t), "ohne Erdwall: Zaun aus, Hinweiszeichen")
	_wall(unten)
	_wall(rechts)
	var z := m.zaun.ziele(t)
	_pruefe(z.has(unten) and z.has(rechts) and z[unten]["weg"] == [stelle] and (z[rechts]["weg"] as Array).is_empty(), "erlaubte Ziele: unten über den Weg, rechts daneben")
	m._zaeune_berechnen()
	_pruefe(m.zaeune.has(t) and m.zaeune[t][2] == unten and m.zaun_sorgen.is_empty(), "ohne Wahl: Automatik nimmt den Wall über dem Weg")
	# Durchschlag reicht bis 8 Felder
	_pruefe(int(k.turm_wert(t, "reichweite")) >= 8, "Durchschlag: Zaun bis 8 Felder (%s)" % k.turm_wert(t, "reichweite"))
	# Bedienung
	m.zaun.beginne(t)
	_pruefe(m.zaun.an() and not s.held_steuerung.aktiv(), "Ausrichten läuft, die Heldensteuerung pausiert")
	_klick(t + Vector2i(0, -1) if not z.has(t + Vector2i(0, -1)) else Vector2i(0, 0))
	_pruefe(m.zaun.an() and k.zaun_ziel.is_empty(), "Klick daneben: nichts gewählt, Modus bleibt")
	_klick(unten, MOUSE_BUTTON_RIGHT)
	_pruefe(not m.zaun.an() and k.zaun_ziel.is_empty(), "Rechtsklick bricht ab")
	m.zaun.beginne(t)
	_klick(t + Vector2i(2, 0))   # ein Feld auf der Linie zählt wie der Wall an ihrem Ende
	_pruefe(not m.zaun.an() and k.zaun_ziel.get(t) == rechts and m.zaeune[t][2] == rechts, "Klick auf die Linie legt den rechten Wall fest")
	_pruefe(m.zaun.zustand(t) == "leer" and m.zaun_sorgen.has(t), "deckt keinen Weg: Zaun steht, Hinweiszeichen")
	_pruefe(m.zaun.setze(t, unten) == "" and m.zaeune[t][2] == unten, "neu ausgerichtet, kostenlos")
	_pruefe(m.zaun.setze(t, stelle) != "", "freies Feld ist kein Ziel")
	var g := _gegner("hund", stelle, 1000.0)
	m._zaun_schaden(t, 1.0)
	_pruefe(is_equal_approx(g.leben, 800.0), "Schaden auf dem gewählten Strahl (%.0f)" % g.leben)
	s.gegner_entfernt(g)
	# Speichern und Laden
	m.zaun.setze(t, rechts)
	var stand: Variant = JSON.parse_string(JSON.stringify(Phantom._stand(s._zellen_jetzt(), s._schilde_jetzt())))
	s._setze_stand(stand)
	_pruefe(k.zaun_ziel.get(t) == rechts and str(k.turm_stufe4.get(t, "")) == "laserzaun", "Speichern/Laden: Ziel wieder da (%s)" % [k.zaun_ziel])
	for w: Array in (stand as Dictionary)["waelle"]:
		if w.size() > 12:
			w.resize(9)
	s._setze_stand(stand)
	m._zaeune_berechnen()
	_pruefe(k.zaun_ziel.is_empty() and m.zaeune[t][2] == unten, "alter Stand ohne Feld 13: Automatik")
	# Zielwall fällt, wird nachgebaut
	m.zaun.setze(t, rechts)
	k.entferne(rechts)
	m._zaeune_berechnen()
	_pruefe(not m.zaeune.has(t) and m.zaun_sorgen.has(t) and m.zaun.knopf_text(t).contains("fehlt"), "Zielwall weg: Zaun aus, Hinweis")
	_wall(rechts)
	m._zaeune_berechnen()
	_pruefe(m.zaeune.has(t) and m.zaeune[t][2] == rechts, "Zielwall nachgebaut: Zaun steht wieder")
	k.entferne(t)
	_pruefe(k.zaun_ziel.is_empty(), "Turm weg: Wahl weg")
	# Bauprotokoll -> Phantom
	var zellen := {t: {"typ": "wall", "ausbau": "turm", "art": "lanze"}}
	Phantom._wende_an(zellen, {}, {"a": "upgrade", "x": t.x, "y": t.y, "stufe": 4, "stufe4": "laserzaun"})
	Phantom._wende_an(zellen, {}, {"a": "zaun", "x": t.x, "y": t.y, "zx": unten.x, "zy": unten.y})
	var w2: Array = Phantom._stand(zellen, {})["waelle"][0]
	_pruefe(w2.size() == 13 and w2[12] == [unten.x, unten.y] and str(w2[8]) == "laserzaun", "Bauprotokoll -> Phantom: Ziel kommt mit (%s)" % [w2])
