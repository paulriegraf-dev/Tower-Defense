extends SceneTree
## Mauer-Oberseiten im Verbund und Stellungen (Sandbox, Normalmodus) – Vergleichsbilder je Szene:
## formen (gerade Strecke mit 8 Feldern, Ecke, T-Stück, Kreuzung), block (3×3-Block, Schnecke),
## stellungen (Mauer mit drei leeren und drei besetzten Stellungen: Technogunner, Scharfschütze, Plasmawerfer),
## turm_tor (Stellung neben Geschützturm und Tor).
##   TD_OFFLINE=1 TD_GRAFIK=neu|hd godot --path . --position 2020,60 -s werkzeuge/wand_verbund_fenster.gd -- <ordner> <vorsilbe>
## Speichert <ordner>/<vorsilbe>_<szene>.png (Ausschnitt um die Szene; kleine Ausschnitte doppelt vergrößert).

const SZENEN := ["formen", "block", "stellungen", "turm_tor"]

var spiel: Node
var warte := 40
var ordner := "user://wand_verbund"
var vorsilbe := "bild"
var szene := -1
var t := 0
var ursprung := Vector2i(6, 2)
var groesse := Vector2i(12, 6)
var truppen: Array[Einheit] = []


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	if a.size() >= 1:
		ordner = a[0]
	if a.size() >= 2:
		vorsilbe = a[1]
	DirAccess.make_dir_recursive_absolute(ordner)
	DisplayServer.window_set_size(Vector2i(1280, 720))
	Werte.setze_anfuehrer("irrtuermer")
	var main_skript: GDScript = load("res://scripts/main.gd")
	main_skript.set("naechster_start", "sandbox")
	spiel = load("res://main.tscn").instantiate()
	root.add_child(spiel)
	spiel.protokoll_an = false


func _wall(k: Karte, z: Vector2i) -> void:
	z += ursprung
	if k.inhalt(z) != Karte.FREI:
		k.entferne(z)
	k.setze(z, Karte.WALL)


func _reihe(k: Karte, von: Vector2i, laenge: int, waagrecht := true) -> void:
	for i in laenge:
		_wall(k, von + (Vector2i(i, 0) if waagrecht else Vector2i(0, i)))


func _truppe(k: Karte, typ: String, z: Vector2i) -> void:
	z += ursprung
	k.baue_aus(z, Karte.STELLUNG)
	var e := Einheit.new()
	spiel.figuren.add_child(e)
	e.start(spiel, k, typ, z)
	e.position = k.mitte(z)
	e.zustand = Einheit.Zustand.AUF_POSTEN
	e.posten_zelle = z
	k.posten[z] = e
	spiel.einheiten.append(e)
	truppen.append(e)


func _leeren(k: Karte) -> void:
	for e in truppen:
		if is_instance_valid(e):
			spiel.einheiten.erase(e)
			e.queue_free()
	truppen.clear()
	k.posten.clear()
	for dx in range(-1, groesse.x + 1):
		for dy in range(-1, groesse.y + 1):
			var z := ursprung + Vector2i(dx, dy)
			if k.inhalt(z) != Karte.FREI and not k.ist_basis(z):
				k.entferne(z)
			k.ausbau.erase(z)


func _baue(k: Karte, name: String) -> void:
	match name:
		"formen":
			_reihe(k, Vector2i(0, 0), 8)                                   # gerade Strecke, 8 Felder
			_reihe(k, Vector2i(0, 2), 3)                                   # Ecke
			_reihe(k, Vector2i(0, 3), 2, false)
			_reihe(k, Vector2i(4, 2), 3)                                   # T-Stück
			_reihe(k, Vector2i(5, 3), 2, false)
			_reihe(k, Vector2i(8, 3), 3)                                   # Kreuzung
			_wall(k, Vector2i(9, 2))
			_wall(k, Vector2i(9, 4))
		"block":
			for x in 3:
				_reihe(k, Vector2i(x, 0), 3, false)                        # 3×3-Block
			_reihe(k, Vector2i(5, 0), 6)                                   # Schnecke
			_reihe(k, Vector2i(10, 1), 4, false)
			_reihe(k, Vector2i(5, 4), 5)
			_reihe(k, Vector2i(5, 2), 2, false)
			_reihe(k, Vector2i(6, 2), 2)
		"stellungen":
			_reihe(k, Vector2i(0, 0), 8)
			for x: int in [1, 4, 6]:
				k.baue_aus(ursprung + Vector2i(x, 0), Karte.STELLUNG)
			_reihe(k, Vector2i(0, 3), 8)
			_truppe(k, "technogunner", Vector2i(1, 3))
			_truppe(k, "scharfschuetze", Vector2i(4, 3))
			_truppe(k, "plasmawerfer", Vector2i(6, 3))
		"turm_tor":
			_reihe(k, Vector2i(0, 1), 8)
			_wall(k, Vector2i(2, 2))
			k.baue_aus(ursprung + Vector2i(2, 1), Karte.TURM, "geschuetz")
			k.baue_aus(ursprung + Vector2i(4, 1), Karte.STELLUNG)
			k.baue_aus(ursprung + Vector2i(5, 1), Karte.TOR)
			_truppe(k, "technogunner", Vector2i(7, 1))
			k.pruefe_stuetzen()


func _bild() -> void:
	var name: String = SZENEN[szene]
	var bild := root.get_texture().get_image()
	var a: Vector2
	var b: Vector2
	var f := Vector2(bild.get_size()) / root.get_visible_rect().size   # Fenster größer als die Grundauflösung
	if not Werte.grafik_hd:
		var tf := (spiel.karte as Karte).get_screen_transform()
		a = tf * (Vector2(ursprung - Vector2i.ONE) * Werte.ZELLE) * f
		b = tf * (Vector2(ursprung + groesse + Vector2i.ONE) * Werte.ZELLE) * f
	else:
		# Ecken der Szene (Boden hinten, Mauerkrone vorn) auf das Bild projizieren
		var kam: Camera3D = spiel.hd.kamera
		a = kam.unproject_position(Vector3(ursprung.x - 1.0, 0.0, ursprung.y - 1.5)) * f
		b = kam.unproject_position(Vector3(ursprung.x + groesse.x + 1.0, 0.0, ursprung.y + groesse.y + 1.0)) * f
	var r := Rect2i(Vector2i(a), Vector2i(b - a)).intersection(Rect2i(Vector2i.ZERO, bild.get_size()))
	bild = bild.get_region(r)
	if bild.get_width() < 1100:
		bild.resize(bild.get_width() * 2, bild.get_height() * 2, Image.INTERPOLATE_NEAREST)
	var pfad := "%s/%s_%s.png" % [ordner, vorsilbe, name]
	bild.save_png(pfad)
	print("WANDBILD ", pfad)


func _process(_dt: float) -> bool:
	if paused:
		var hud: Variant = spiel.get("_hud") if spiel != null else null
		if hud != null:
			hud.pause_aus()
		paused = false
	if warte > 0:
		warte -= 1
		return false
	var k: Karte = spiel.karte
	if szene >= 0:
		_bild()
	szene += 1
	if szene >= SZENEN.size():
		print("TEST wand_verbund_fenster OK")
		quit(0)
		return false
	Werte.setze_anfuehrer("irrtuermer")
	_leeren(k)
	_baue(k, SZENEN[szene])
	if spiel.kamera_2d != null:
		(spiel.kamera_2d as Kamera2D).setze_zoom_anteil(0.0)   # 2D: ganze Karte, der Ausschnitt wird unten herausgeschnitten
	if spiel.hd != null:
		spiel.hd._tcx = float(ursprung.x) + groesse.x / 2.0
		spiel.hd._tcz = float(ursprung.y) + groesse.y / 2.0 + 0.5
		spiel.hd._tz = 0.6
		spiel.hd._z = 0.6
		spiel.hd._cx = spiel.hd._tcx
		spiel.hd._cz = spiel.hd._tcz
	warte = 45
	return false
