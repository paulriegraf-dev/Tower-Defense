extends SceneTree
## 9.12. (Paul): Bodeneffekte und Mündungen im Normalmodus ansehen (Sandbox, HD-2D): Lanzenturm mit Plasmaleitung
## (Pfützenlinie), Geschützturm mit Plasmaleitung, Frostturm-Pfütze, Plasmagel und Brandfeld daneben, dazu feuernde
## Truppen. Speichert drei Bilder <datei>_0.png … während die Türme schießen.
##   TD_OFFLINE=1 godot --path . -s werkzeuge/bodeneffekt_fenster.gd -- <datei-ohne-endung>

var spiel: Node
var warte := 40
var datei := "user://bodeneffekt"
var n := 0
var t := 0
var lanze := Karte.KEINE
var gesch := Karte.KEINE
var frost := Karte.KEINE
var gegner_liste: Array = []


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	if a.size() >= 1:
		datei = a[0]
	DisplayServer.window_set_size(Vector2i(1280, 720))
	Werte.setze_anfuehrer("irrtuermer")   # Türme ohne Stützen aktiv
	var main_skript: GDScript = load("res://scripts/main.gd")
	main_skript.set("naechster_start", "sandbox")
	spiel = load("res://main.tscn").instantiate()
	root.add_child(spiel)
	spiel.protokoll_an = false


func _turm(k: Karte, z: Vector2i, art: String, stufe: int) -> void:
	if k.inhalt(z) != Karte.FREI:
		k.entferne(z)
	k.setze(z, Karte.WALL)
	k.baue_aus(z, Karte.TURM, art)
	k.turm_stufe[z] = stufe


func _gegner(k: Karte, z: Vector2i) -> Gegner:
	var g := Gegner.new()
	spiel.figuren.add_child(g)
	g.start(spiel, k, "hund", 1.0, z, k.erstes_ziel())
	spiel.gegner.append(g)
	g.position = k.mitte(z)
	g.max_leben = 1e6
	g.leben = 1e6
	g.set_process(false)
	g.set_physics_process(false)
	return g


func _process(_dt: float) -> bool:
	if warte > 0:
		warte -= 1
		if warte == 20:
			Werte.setze_anfuehrer("irrtuermer")
			var k: Karte = spiel.karte
			var b: Vector2i = k.basis
			lanze = b + Vector2i(-9, -2)
			gesch = b + Vector2i(-9, 2)
			frost = b + Vector2i(-5, 3)
			_turm(k, lanze, "lanze", 3)
			_turm(k, gesch, "geschuetz", 3)
			_turm(k, frost, "frost", 2)
			for dx in range(-6, 1):
				for dy in [-3, -2, -1, 0, 1, 2, 3]:
					var z := b + Vector2i(-13 + dx, dy)
					if k.inhalt(z) != Karte.FREI and not k.ist_basis(z):
						k.entferne(z)
			for i in 4:
				gegner_liste.append(_gegner(k, lanze + Vector2i(-3 - i, 0)))
			# Truppen: drei Arten am Boden, ein Technogunner auf einem Wall (Mündung in Höhe der Waffe)
			var wz := b + Vector2i(-11, 4)
			if k.inhalt(wz) != Karte.WALL:
				k.entferne(wz)
				k.setze(wz, Karte.WALL)
			for paar: Array in [["technogunner", b + Vector2i(-8, 5)], ["plasmawerfer", b + Vector2i(-7, 6)], ["scharfschuetze", b + Vector2i(-9, 6)]]:
				var e := Einheit.new()
				spiel.figuren.add_child(e)
				e.start(spiel, k, str(paar[0]), paar[1])
				e.position = k.mitte(paar[1])
				spiel.einheiten.append(e)
			gegner_liste.append(_gegner(k, b + Vector2i(-12, 6)))
			gegner_liste.append(_gegner(k, b + Vector2i(-13, 5)))
			gegner_liste.append(_gegner(k, gesch + Vector2i(-3, 0)))
			spiel.phase = spiel.Phase.KAMPF   # Türme feuern
			if spiel.hd != null:
				spiel.hd._tcx = float(b.x - 9)
				spiel.hd._tcz = float(b.y)
		return false
	t += 1
	var k: Karte = spiel.karte
	var sw: StufenV2 = spiel.stufenwerk
	var e: Effekte = spiel.effekte
	if t % 25 == 1:
		# Pfützen wie mit Plasmaleitung (Lanze: Linie, Geschütz: am Treffer, Frost: bremsend)
		var von := k.mitte(lanze)
		var ende := von + Vector2(-1, 0) * 7.0 * Werte.ZELLE
		sw.pfuetzen.append({"ort": k.mitte(gesch + Vector2i(-3, 0)), "rest": 2.0, "dps": 0.0, "bremse": false, "quelle": "turm:geschuetz", "turm": gesch, "tempo": 1.0, "radius": 0.6})
		sw.pfuetzen.append({"ort": k.mitte(frost + Vector2i(-2, 1)), "rest": 2.0, "dps": 0.0, "bremse": true, "quelle": "turm:frost", "turm": frost, "tempo": 0.5, "radius": 0.6})
		var d := float(Werte.ZELLE)
		while d <= von.distance_to(ende):
			sw.pfuetzen.append({"ort": von + (ende - von).normalized() * d, "rest": 2.0, "dps": 0.0, "bremse": false, "quelle": "turm:lanze", "turm": lanze, "tempo": 1.0, "radius": 0.6})
			d += Werte.PFUETZE_ABSTAND * Werte.ZELLE
		e.gel(k.mitte(gesch + Vector2i(-6, 1)), 0.9 * Werte.ZELLE, 2.0)
		e.brand(k.mitte(gesch + Vector2i(-6, -1)), 0.9 * Werte.ZELLE, 2.0)
	for g: Gegner in gegner_liste:
		g.leben = g.max_leben
	if OS.get_environment("BODEN_SERIE") != "" and t % 3 == 0 and t >= 30:
		root.get_texture().get_image().save_png("%s_s%03d.png" % [datei, t])
	if t in [30, 60] or (not e._lanzen.is_empty() and n < 6 and t % 2 == 0):
		root.get_texture().get_image().save_png("%s_%d.png" % [datei, n])
		n += 1
	if t >= 400 or (n >= 6 and (OS.get_environment("BODEN_SERIE") == "" or t >= 150)):
		print("BODENEFFEKT-BILD %s" % datei)
		quit(0)
	return false
