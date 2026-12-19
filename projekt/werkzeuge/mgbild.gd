extends SceneTree
## Bilder der MG-Stellung (Sonde 7): alle 15 Ausbaustände mit Besatzung, ein leeres Nest, Einstieg, Schuss nach links und rechts,
## Abkühlen, Ausbau. Fenster nötig.
##   TD_OFFLINE=1 godot --path . --resolution 1920x1080 -s werkzeuge/mgbild.gd -- <Ordner> <2d|hd>
## Schreibt <Ordner>/mg_<2d|hd>_<name>.png. Schreibt user:// – eigenen Benutzerordner nehmen.

const TRUPPEN := ["technogunner", "scharfschuetze", "plasmawerfer"]

var s: Node
var ordner := ""
var hd := false
var _an := false


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	ordner = str(a[0])
	hd = a.size() > 1 and str(a[1]) == "hd"
	if DisplayServer.get_screen_count() > 1:
		DisplayServer.window_set_current_screen(1)   # rechter Bildschirm
	AudioServer.set_bus_mute(0, true)


func _process(_delta: float) -> bool:
	if not _an:
		_an = true
		_los()
	if s != null and s._hud != null:
		s._hud.pause_aus()
		s._spawn_in = 1.0e9
		Engine.time_scale = 0.2 if s.im_kampf() else 1.0   # Schüsse und Dampf im Bild festhalten
	return false


func warte(sek: float) -> void:
	await create_timer(sek, true, false, true).timeout


func foto(name: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(ordner.path_join("mg_%s_%s.png" % ["hd" if hd else "2d", name]))


func _wahl(stand: String) -> Array:
	if stand == "" or not stand in ["sperrfeuer", "huelsenregen", "leuchtspur", "kuehlkreislauf", "splittergurt", "ladeschuss", "railgun", "ausguck"]:
		return Array(stand.split("+", false))
	for weg: String in Werte.MG_SONDER:
		if (Werte.MG_SONDER[weg] as Dictionary).has(stand):
			return Array(weg.split("+")) + [stand]
	return []


func _nest(z: Vector2i, wahl: Array) -> void:
	var k: Karte = s.karte
	k.setze(z, Karte.WALL)
	k.ausbau[z] = Karte.STELLUNG
	k.mg_stufe[z] = wahl.size()
	k.mg_wahl[z] = wahl


func _besetze(z: Vector2i, truppe: String) -> Einheit:
	var k: Karte = s.karte
	var e := Einheit.new()
	s.figuren.add_child(e)
	e.start(s, k, truppe, z, 0, "", "")
	e.posten_zelle = z
	e.position = k.mitte(z)
	e._punkte.clear()
	e.zustand = Einheit.Zustand.AUF_POSTEN
	k.posten[z] = e
	s.einheiten.append(e)
	return e


func _los() -> void:
	BrakkTutorial.erzwingen = false
	OS.set_environment("TD_GRAFIK", "hd" if hd else "neu")
	(load("res://scripts/main.gd") as GDScript).set("naechster_start", "sandbox")
	OS.set_environment("TD_KARTE_NAME", "paulland")
	Werte.setze_anfuehrer("sonde7")
	s = load("res://main.tscn").instantiate()
	root.add_child(s)
	await warte(3.0)
	s.sandbox_anfuehrer("sonde7")
	await warte(0.5)
	var k: Karte = s.karte
	# freier Platz für 4 Reihen zu 4 Nestern mit einem Feld Abstand
	var ecke := Karte.KEINE
	var beste := -1
	for y in range(1, 12):
		for x in range(Werte.ZONE_SPALTEN + 1, Werte.SPALTEN - 9):
			var n := 0
			for i in 16:
				if k.ist_frei(Vector2i(x + i % 4 * 2, y + i / 4 * 2)):
					n += 1
			if n > beste:
				beste = n
				ecke = Vector2i(x, y)
	var nester: Array = []
	for i in 16:
		var z := ecke + Vector2i(i % 4 * 2, i / 4 * 2)
		if not k.ist_frei(z):
			k.setze(z, Karte.FREI)
		_nest(z, _wahl(MgBild.STAENDE[i] if i < 15 else ""))
		nester.append([z, null])
	s._turmbilder_abgleichen()
	var mitte := k.mitte(ecke + Vector2i(3, 3))
	s.zeige_ort(mitte)
	if s.kamera_2d != null:
		s.kamera_2d._ziel_zoom = 1.0
	elif s.hd != null:
		s.hd._tz = 1.0
	await warte(1.0)
	s.zeige_ort(mitte)
	s._hud.visible = false
	await warte(0.4)
	s.starte_welle(true)   # in der Bauphase stehen keine Truppen auf der Karte
	await process_frame
	for i in 15:
		nester[i][1] = _besetze(nester[i][0], TRUPPEN[(i + i / 4) % 3])
	for i in 5:   # Truppe springt ins Nest
		await foto("einstieg%d" % i)
		await warte(0.4)
	await warte(1.5)
	await foto("ruhe")
	for seite: int in [-1, 1]:
		for n: Array in nester:
			if n[1] == null:
				continue
			var g := Gegner.new()
			s.figuren.add_child(g)
			g.start(s, k, "hund", 20.0, n[0], 0)
			g.position = k.mitte(n[0]) + Vector2(seite * 100, 20)
			g.max_leben = 1.0e7
			g.leben = 1.0e7
			s.gegner.append(g)
			s.mg_stellung.feuer(n[1], g, n[0])
			s.gegner_entfernt(g)
			g.queue_free()
		for b: Variant in s.mg_stellung._bilder.values():
			(b as Node2D).queue_redraw()
		for i in 4:
			await process_frame
			await foto("schuss%s%d" % ["_links" if seite < 0 else "_rechts", i])
			await warte(0.15)
	for i in 12:   # Hitzebalken und Dampf ein paar Bilder lang halten
		for n: Array in nester:
			var st: Dictionary = s.mg_stellung._st(n[0])
			st["phase"] = MgStellung.KUEHL
			st["rest"] = 5.0
			st["kuehl"] = 8.0
			st["hitze0"] = 1.0
			st["hitze"] = 0.7
			st["dampf"] = 0.9
			st["blitz"] = 0.0
		for b: Variant in s.mg_stellung._bilder.values():
			(b as Node2D).queue_redraw()
		await process_frame
	await foto("abkuehlen")
	var erst: Vector2i = nester[0][0]
	_nest(erst, ["wucht"])
	for i in 4:
		await foto("ausbau%d" % i)
		await warte(0.25)
	print("MGBILD fertig")
	quit()
