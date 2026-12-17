extends SceneTree
## Bilder aus der Übungshalle (brakk_hangar.gd): beide HQs aus fünf Richtungen, dazu Überblicke von Parkour, Schießstand
## und Gefecht, Startblick, beide Pulte, Parkour-Start und -Ziel. Nur Fenster – headless zeichnet Godot nichts.
##
##   TD_OFFLINE=1 godot --path . -s werkzeuge/uebungshallebilder.gd -- <Ordner> [schulter]
##
## Schreibt wie das Spiel in user:// – eigenen APPDATA setzen. Am Ende „UEBUNGSHALLE BILDER FERTIG (n Bilder)“.

var spiel: Node
var ego: EgoModus
var ordner := ""
var schulter := false
var plaetze: Array = []             # je Bild [Name, Standort (Felder), Blickziel (Felder), Nick]
var i := -1
var warte := 0
var t0 := 0


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	ordner = args[0] if args.size() > 0 else OS.get_user_data_dir().path_join("hangarbilder")
	schulter = args.has("schulter")
	DirAccess.make_dir_recursive_absolute(ordner)
	BrakkTutorial.erzwingen = true
	BrakkTutorial.ohne_neustart = true
	BrakkTutorial.direkt = true
	Werte.setze_anfuehrer("brakk")
	if Werte.karte_name != "paulland" or not Werte.karte_gross:
		Werte.karte_name = "paulland"
		Werte.setze_karte(true)
	(load("res://scripts/main.gd") as GDScript).set("naechster_start", "brakk")
	spiel = load("res://main.tscn").instantiate()
	root.add_child(spiel)
	spiel.protokoll_an = false
	t0 = Time.get_ticks_msec()


func _planen() -> void:
	var k: Karte = spiel.karte
	var hq := Vector2(Werte.START_ZELLE) + Vector2(0.5, 0.9)
	for w: float in [-70.0, -35.0, 0.0, 35.0, 70.0]:
		var r := Vector2.from_angle(deg_to_rad(w))
		plaetze.append(["hq_gegner_%+d" % int(w), hq + r * 4.0, hq + Vector2(0, -0.6), -0.12])
	var b := k.mitte(k.basis) / float(Werte.ZELLE) + Vector2(0, 0.4)
	for w: float in [180.0, 135.0, 225.0, 90.0, 270.0]:
		var r := Vector2.from_angle(deg_to_rad(w))
		var ort := b + r * 3.2
		ort = Vector2(clampf(ort.x, 0.6, Werte.SPALTEN - 0.6), clampf(ort.y, 0.6, Werte.ZEILEN - 0.6))
		plaetze.append(["hq_eigen_%03d" % int(w), ort, b + Vector2(0, -0.6), -0.12])
	var tut := spiel.tutorial as BrakkTutorial
	var start := k.mitte(k.basis) / float(Werte.ZELLE)
	if tut != null and spiel.kommandant != null:
		start = spiel.kommandant.position / float(Werte.ZELLE)
	if tut != null and tut._plan != null and tut._plan.blick_start != Vector2.ZERO:
		plaetze.append(["start", start, start + tut._plan.blick_start * 5.0, BrakkTutorial.START_NICK])
	if tut != null and tut._ue != null:
		for pult: BrakkPult in [tut._ue.stand_pult, tut._ue.gefecht_pult]:
			if pult != null:
				var vor := pult.to_global(Vector3(0, 0, 2.0))
				var o := pult.global_position
				plaetze.append(["pult_" + ("stand" if pult == tut._ue.stand_pult else "gefecht"), Vector2(vor.x, vor.z), Vector2(o.x, o.z), -0.25])   # leicht nach unten, wie man vor dem Pult steht
		if tut._ue.ziel != Karte.KEINE:
			var z := Vector2(tut._ue.ziel) + Vector2(0.5, 0.5)
			plaetze.append(["parkour_ziel", z + Vector2(2.5, 0), z, -0.05])
			plaetze.append(["parkour_start", Vector2(tut._ue.start) + Vector2(3.5, 0.5), Vector2(tut._ue.start) + Vector2(-2, 0.5), -0.05])
	plaetze.append(["ueberblick_links", start, start + Vector2(-6, 0), -0.08])
	plaetze.append(["ueberblick_oben", start, start + Vector2(-3, -5), -0.08])
	plaetze.append(["ueberblick_unten", start, start + Vector2(-3, 5), -0.08])


func _process(_delta: float) -> bool:
	if paused and spiel._hud.pausiert():
		spiel._hud.pause_aus()   # ohne Fokus öffnet sich das Pausenmenü
	if Time.get_ticks_msec() - t0 > 90000:
		print("UEBUNGSHALLE BILDER HÄNGT")
		quit(1)
		return true
	if warte > 0:
		warte -= 1
		return false
	if ego == null:
		ego = spiel.ego
		return false
	if ego.landet() or spiel.tutorial == null:
		return false
	if plaetze.is_empty():
		_planen()
		if schulter and ego.schulter != null:
			ego.schulter.setze(true)
		warte = 30
		return false
	if i >= 0:
		var p: Array = plaetze[i]
		var img := root.get_texture().get_image()
		img.save_png(ordner.path_join("%s%s.png" % [p[0], "_schulter" if schulter else ""]))
	i += 1
	if i >= plaetze.size():
		print("UEBUNGSHALLE BILDER FERTIG (%d Bilder)" % plaetze.size())
		quit(0)
		return true
	var q: Array = plaetze[i]
	var ort: Vector2 = q[1]
	var ziel: Vector2 = q[2]
	spiel.kommandant.position = ort * float(Werte.ZELLE)
	var d := ziel - ort
	ego.gier = atan2(-d.x, -d.y)
	ego.nick = float(q[3])
	warte = 12
	return false
