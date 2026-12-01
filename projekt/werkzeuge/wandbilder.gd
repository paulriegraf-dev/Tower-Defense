extends SceneTree
## 30.11. (Einheiten-Grafik E4): Erdwall und Stellung aus der Brakk-Ego-Sicht fotografieren (Sichtprüfung, Fenster):
##
##   TD_OFFLINE=1 godot --path . --windowed --resolution 1280x720 --position 2020,60 -s werkzeuge/wandbilder.gd -- <Ordner>
##
## Baut vor Brakk (nach Norden) eine Mauerreihe mit zwei Stellungen und speichert vier Bilder (geradeaus, nach unten,
## schräg, von der Mauerkrone). Vergleich alt/neu über WandGrafik.V2. Schreibt ins Profil (user://) – mit eigenem APPDATA starten.

var spiel: Node
var ego: EgoModus
var ordner := "user://wandbilder"
var warte := 20
var schritt := 0
var t0 := 0
var _abgelehnt := false


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	if a.size() >= 1:
		ordner = str(a[0])
	DirAccess.make_dir_recursive_absolute(ordner)
	BrakkTutorial.erzwingen = false
	BrakkTutorial.ohne_neustart = true   # Ablehnen darf den Brakk-Mode nicht neu laden (sonst baut das Werkzeug ins alte Spiel)
	Werte.setze_anfuehrer("brakk")
	var main_skript: GDScript = load("res://scripts/main.gd")
	main_skript.set("naechster_start", "brakk")
	spiel = load("res://main.tscn").instantiate()
	root.add_child(spiel)
	t0 = Time.get_ticks_msec()


func _bild(name: String) -> void:
	root.get_texture().get_image().save_png("%s/wand_%s.png" % [ordner, name])
	print("BILD ", name)


func _process(_delta: float) -> bool:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE   # Paul arbeitet nebenbei – die Maus bleibt frei
	if paused:
		var hud: Variant = spiel.get("_hud") if spiel != null else null
		if hud != null:
			hud.pause_aus()
		paused = false
	if warte > 0:
		warte -= 1
		return false
	if ego == null:
		ego = spiel.ego
		if ego == null and Time.get_ticks_msec() - t0 > 30000:
			print("WAND keine Ego-Sicht")
			quit(1)
		return false
	if ego.anzeige._briefing_offen():
		ego.anzeige._briefing_los()   # Einsatz-Tafel wegklicken
		warte = 20
		return false
	if not _abgelehnt:
		for k in root.find_children("*", "", true, false):
			if k is BrakkTutorial:
				(k as BrakkTutorial)._ablehnen()   # Tutorial-Angebot ablehnen (nur im Test-Profil)
				_abgelehnt = true
	match schritt:
		0:
			var b: Vector2i = spiel.karte.zelle_bei(ego.brakk.position)
			spiel.budget = 999999
			var n := 0
			for dx in range(-3, 4):
				for dy: int in [-3, -4]:
					if spiel.baue(b + Vector2i(dx, dy), Karte.WALL, true):
						n += 1
			for dx: int in [0, 2]:
				if spiel.baue(b + Vector2i(dx, -3), Karte.STELLUNG, true):
					n += 1
			print("WAND gebaut ", n, " bei ", b)
			warte = 40
		1:
			ego.gier = 0.0
			ego.nick = -0.12
			warte = 25
		2:
			_bild("geradeaus")
			ego.nick = -0.55
			warte = 25
		3:
			_bild("unten")
			ego.gier = 0.7
			ego.nick = -0.3
			warte = 25
		4:
			_bild("schraeg")
			# Auf die Mauerkrone (wie nach der Lichttreppe): schräg hinunter auf Platten und Stellungen
			var w: Vector2i = spiel.karte.zelle_bei(ego.brakk.position) + Vector2i(-2, -4)
			ego.brakk.oben = true
			ego.brakk.posten_zelle = w
			ego.brakk.zustand = Einheit.Zustand.AUF_POSTEN
			ego.hoehe = ego.hd.H
			ego._setze_fuss(spiel.karte.mitte(w))
			ego.gier = atan2(-3.0, -1.0)   # Blick nach Südosten (Vorwärts = (-sin, -cos))
			ego.nick = -0.5
			warte = 25
		5:
			_bild("oben")
			quit()
	schritt += 1
	return false
