extends SceneTree
## 7.12. (Block F1): Sichtbild der Figuren – Brakk, Sonde 7 und Irrtürmer nebeneinander (Größe), dazu Sonde 7 im Kampf
## (Schweben mit Granaten, Schrotkegel, Heil-Schild) und Irrtürmer mit Großem Plop. Mit Fenster, offline:
##   TD_OFFLINE=1 godot --path . --position 1920,0 -s werkzeuge/figurbild.gd -- <Ordner>
## Schreibt <Ordner>/figuren_1.png … _3.png. Schreibt Profil und Zwischenstand (user://) – eigenen Benutzerordner nehmen.

var s: Node
var bild := 0
var ordner := ""
var neben: Array = []


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	ordner = str(a[0]) if a.size() > 0 else OS.get_user_data_dir()
	BrakkTutorial.erzwingen = false
	var skript: GDScript = load("res://scripts/main.gd")
	skript.set("naechster_start", "normal")
	OS.set_environment("TD_KARTE_NAME", "paulland")
	Werte.setze_anfuehrer("sonde7")
	s = load("res://main.tscn").instantiate()
	root.add_child(s)


func _process(_delta: float) -> bool:
	bild += 1
	if s._hud.has_method("pause_aus"):
		s._hud.pause_aus()
	match bild:
		20:
			while s.welle < 3:
				s._naechste_bauphase()
			s.budget = 5000
			var z: Vector2i = s.karte.basis + Vector2i(-4, 0)
			while not s.karte.ist_begehbar(z):
				z.x -= 1
			s.baue(z, Karte.KOMMANDANT, true)
			var k: Kommandant = s.kommandant
			# zum Vergleich: Brakk und Irrtürmer daneben (nur Bild)
			for f: Array in [["brakk", Vector2(-2, 0)], ["irrtuermer", Vector2(2, 0)]]:
				var n := Kommandant.new()
				s.figuren.add_child(n)
				n.einrichten_kommandant(s, s.karte, z, str(f[0]))
				n.position = k.position + (f[1] as Vector2) * Werte.ZELLE
				n.anker = n.position
				neben.append(n)
			if s.kamera_2d != null:   # nur in 2D; in HD-2D bleibt die Übersicht
				s.kamera_2d.position = k.position
				s.kamera_2d.zoom = Vector2(2.2, 2.2)
				s.kamera_2d._ziel_zoom = 2.2
		50:
			_foto(1)
		55:
			var k: Kommandant = s.kommandant
			s.starte_welle(true)
			s._spawn_in = 1.0e9
			if not s._welle.has("leben_faktor"):
				s._welle["leben_faktor"] = 1.0
			for i in 5:
				var g: Gegner = s._neuer_gegner("hund", s.karte.zelle_bei(k.position), 0)
				g.position = k.position + Vector2(90 + i * 14, -30 + i * 16)
				g.max_leben = 5000.0
				g.leben = 5000.0
			var e := Einheit.new()
			s.figuren.add_child(e)
			e.start(s, s.karte, "technogunner", s.karte.zelle_bei(k.position), 0, "", "")
			e.position = k.position + Vector2(-30, 40)
			s.einheiten.append(e)
			k.taste_e(k.position)
			k.taste_r(k.position + Vector2(60, 0))
		80:
			s.kommandant.kit.schweben_rest = maxf(s.kommandant.kit.schweben_rest, 5.0)
			_foto(2)
		85:
			s.kommandant.kit.taste("q", s.kommandant.position + Vector2(60, 0))
			s.kommandant.kit.q_rest = 0.0
		96:
			_foto(3)
		100:
			print("FIGURBILD fertig: ", ordner)
			quit()
	if s != null and s.kommandant != null:
		s._spawn_in = 1.0e9
		s.kommandant.leben = s.kommandant.max_leben
	return false


func _foto(n: int) -> void:
	var img := root.get_viewport().get_texture().get_image()
	var pfad := ordner.path_join("figuren_%d.png" % n)
	img.save_png(pfad)
	print("Bild: ", pfad)
