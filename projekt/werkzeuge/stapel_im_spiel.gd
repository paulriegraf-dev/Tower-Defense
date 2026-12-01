extends SceneTree
## 1.12. (Einheiten-Grafik E5, Teil A): Platzhalter-Stapel in der echten Brakk-Ego-Szene zeigen (nur Anzeige, kein
## Spielcode) – Fenster:
##
##   TD_OFFLINE=1 godot --path . --windowed --resolution 1280x720 --position 2020,60 -s werkzeuge/stapel_im_spiel.gd -- <Bildordner> [turm]
##
## Mit `blick`: nur Mauer und Geschützturm; Brakk umrundet ihn in 45°-Schritten (8 Bilder blick_00 …) – zeigt das
## Richtungsbild nach Kamerablick (TurmBild.quelle_fuer_blick).
## Mit `turm`: statt der Platzhalter links der Geschützturm als Scheiben-Stapel (TurmScheiben.geschuetz, Kopf dreht sich)
## neben dem echten Geschützturm (Billboard) in der Mitte; dazu 16 Einzelbilder für ein GIF (bild_00 …), während der
## Kopf einmal herumschwenkt.
##
## Baut vor Brakk eine Mauerreihe mit einem Geschützturm in der Mitte und stellt links und rechts davon je einen
## Platzhalter-Stapel auf die Mauerkrone (drehen sich zu Brakk), dazu einen am Boden weiter hinten (Billboard).
## Zwei Bilder: geradeaus und schräg. Schreibt ins Profil (user://) – mit eigenem APPDATA starten.

var spiel: Node
var ego: EgoModus
var ordner := "user://stapel_spiel"
var warte := 20
var schritt := 0
var t0 := 0
var stapel: Array[Stapel] = []
var _abgelehnt := false
var _r := -1   # Baurichtung: -1 = Norden (vor Brakk), 1 = Süden
var turm := false
var blick := false   # 8-Richtungs-Billboard: Brakk umrundet den Geschützturm, je 45° ein Bild
var _turm_z := Vector2i.ZERO
var kopf: Stapel = null
var _gif := 0
var _gif_t := 0.0
var _fuss := Vector3.ZERO


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	if a.size() >= 1:
		ordner = str(a[0])
	turm = a.size() >= 2 and a[1] == "turm"
	blick = a.size() >= 2 and a[1] == "blick"
	DirAccess.make_dir_recursive_absolute(ordner)
	BrakkTutorial.erzwingen = false
	BrakkTutorial.ohne_neustart = true
	Werte.setze_anfuehrer("brakk")
	var main_skript: GDScript = load("res://scripts/main.gd")
	main_skript.set("naechster_start", "brakk")
	spiel = load("res://main.tscn").instantiate()
	root.add_child(spiel)
	t0 = Time.get_ticks_msec()


func _bild(name: String) -> void:
	root.get_texture().get_image().save_png("%s/stapel_%s.png" % [ordner, name])
	print("BILD ", name)


func _process(_delta: float) -> bool:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if paused:
		var hud: Variant = spiel.get("_hud") if spiel != null else null
		if hud != null:
			hud.pause_aus()
		paused = false
	if ego != null:
		for s in stapel:
			s.richte_auf(ego.hd._welt_3d(ego.brakk.position, 0.0))
		if kopf != null:
			var w := -PI * 0.5 + TAU * (_gif / 16.0)   # je GIF-Bild ein Sechzehntel Drehung, beginnend Richtung Brakk
			kopf.richte_auf(_fuss + Vector3(sin(w) * 5.0, 0, cos(w) * 5.0 * -_r))
	if warte > 0:
		warte -= 1
		return false
	if ego == null:
		ego = spiel.ego
		if ego == null and Time.get_ticks_msec() - t0 > 30000:
			print("STAPEL keine Ego-Sicht")
			quit(1)
		return false
	if ego.anzeige._briefing_offen():
		ego.anzeige._briefing_los()
		warte = 20
		return false
	if not _abgelehnt:
		for k in root.find_children("*", "", true, false):
			if k is BrakkTutorial:
				(k as BrakkTutorial)._ablehnen()
				_abgelehnt = true
	match schritt:
		0:
			var b: Vector2i = spiel.karte.zelle_bei(ego.brakk.position)
			_r = -1 if b.y >= 6 else 1   # Brakk steht manchmal am oberen Kartenrand: dann nach Süden bauen und umdrehen
			spiel.budget = 999999
			var n := 0
			for dx in range(-1 if blick else -3, 2 if blick else 4):   # beim Umrunden nur das kleine T-Stück
				if spiel.baue(b + Vector2i(dx, 3 * _r), Karte.WALL, true):   # Reihe 3 Felder vor Brakk (Baureichweite 5)
					n += 1
			if spiel.baue(b + Vector2i(0, 4 * _r), Karte.WALL, true):   # Stiel hinter der Reihe: T-Stück, darauf darf ein Turm
				n += 1
			elif spiel.baue(b + Vector2i(0, 2 * _r), Karte.WALL, true):   # geht hinten nicht (Kartenrand): Stiel vorn
				n += 1
			var turm_ok: bool = spiel.baue(b + Vector2i(0, 3 * _r), Karte.TURM, true)
			var f := FileAccess.open(ordner + "/protokoll.txt", FileAccess.WRITE)   # Fensterläufe geben nichts auf die Konsole
			if f != null:
				f.store_line("gebaut %d Wälle, Turm %s, Brakk bei %s, Grund Turm: %s" % [n, turm_ok, b, spiel.bau_hindernis(b + Vector2i(0, 3 * _r), Karte.TURM)])
			var hd: HdAnsicht = ego.hd
			var d := 40
			var blatt := Stapel.platzhalter_blatt(16, d)
			var billboard := Stapel.platzhalter_billboard(blatt, 16, d, 2)
			_turm_z = b + Vector2i(0, 3 * _r)
			if blick:
				warte = 30
				schritt = 5
				return false
			if turm:
				_fuss = hd._welt_3d(spiel.karte.mitte(b + Vector2i(-2, 3 * _r)), hd.H)
				var bb := AtlasTexture.new()
				bb.atlas = spiel.karte.neu_bild("tuerme/gef_frames.png")
				bb.region = Rect2(0, 0, 68, 68)
				var teile := TurmScheiben.geschuetz(hd, _fuss, bb, 13)
				kopf = teile[1]
				teile[0].billboard_ab = 40.0
				warte = 40
				schritt += 1
				return false
			for p: Array in [[Vector2i(-2, 3 * _r), hd.H, 30.0], [Vector2i(2, 3 * _r), hd.H, 30.0], [Vector2i(5, 7 * _r), 0.0, 5.0]]:
				var s := Stapel.new()
				hd.add_child(s)
				s.einrichten(blatt, Vector2i(d, d), 16, 0.03, billboard)
				s.billboard_ab = float(p[2])
				s.position = hd._welt_3d(spiel.karte.mitte(b + (p[0] as Vector2i)), float(p[1]))
				stapel.append(s)
			warte = 40
		1:
			# drei Felder zurück, sonst füllt die Mauer das Bild
			var b2: Vector2i = spiel.karte.zelle_bei(ego.brakk.position)
			for z in 3:
				var ziel_z: Vector2i = b2 + Vector2i(0, (3 - z) * -_r)
				if spiel.karte.in_karte(ziel_z) and spiel.karte.ist_begehbar(ziel_z):
					ego._setze_fuss(spiel.karte.mitte(ziel_z))
					break
			ego.gier = 0.0 if _r == -1 else PI
			ego.nick = -0.1
			warte = 25
		2:
			_bild("geradeaus")
			ego.gier += 0.3 * -_r   # zur Seite des Stapels
			ego.nick = -0.15
			warte = 25
		3:
			_bild("schraeg")
			if not turm:
				quit()
			ego.gier = 0.0 if _r == -1 else PI
			ego.gier += 0.18 * -_r
			ego.nick = -0.12
			warte = 20
		5:
			# Brakk steht 4 Felder vom Turm, alle 45° weiter, und schaut ihn an
			var w := TAU * _gif / 8.0
			var p: Vector2 = spiel.karte.mitte(_turm_z) + Vector2(cos(w), sin(w)) * 4.0 * Werte.ZELLE
			var z: Vector2i = spiel.karte.zelle_bei(p)
			if spiel.karte.in_karte(z) and spiel.karte.ist_begehbar(z):
				ego._setze_fuss(spiel.karte.mitte(z))
				var d: Vector2 = spiel.karte.mitte(_turm_z) - spiel.karte.mitte(z)
				ego.gier = atan2(-d.x, -d.y)
				ego.nick = 0.08   # der Turm steht auf der Mauer, also leicht nach oben
				warte = 12
				schritt = 6
			else:
				_gif += 1
				if _gif >= 8:
					quit()
				schritt -= 1
			return false
		6:
			_bild("blick_%02d" % _gif)
			_gif += 1
			if _gif >= 8:
				quit()
			schritt = 4   # zurück zu 5
		4:
			if blick:
				schritt = 5
				return false
			_bild("bild_%02d" % _gif)
			_gif += 1
			if _gif >= 16:
				quit()
			schritt -= 1   # bleibt in Schritt 4
			warte = 6
	schritt += 1
	return false
