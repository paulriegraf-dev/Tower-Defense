extends SceneTree
## 02.12. (UI Block O): Sichtprüfung der neuen Bilder im Spiel – alle Fabriken und Batteriestufen, Brakk, Stein-Schleuder,
## Wurf-Schleuder und Laser in einer Sandbox-Partie (Runde 20), danach ein Gefecht. Offline, Fenster ohne Fokus auf dem
## rechten Bildschirm; die Maus wird nicht angefasst. Film mit --write-movie, headless prüft es nur die Schüsse.
##   TD_OFFLINE=1 godot --path . --windowed --resolution 1920x1080 --position 1920,0 --fixed-fps 30 [--write-movie x.avi]
##     -s werkzeuge/blockobilder.gd -- <ordner> [neu|hd|klassisch] [paare]
## „paare“: nur ein Standbild – Batterie und Pilotenfabrik in allen vier Richtungen, darunter die Bauvorschau.

var ordner := "user://blocko"
var grafik := "hd"
var bot: BotApi
var s: Node
var schritt := 0
var warte := 40
var bild := 0
var nur_paare := false
var laser_schuesse := 0
var steine := 0
var brakk_schuesse := 0


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	if a.size() > 0:
		ordner = a[0]
	if a.size() > 1:
		grafik = a[1]
	nur_paare = a.size() > 2 and a[2] == "paare"
	DirAccess.make_dir_recursive_absolute(ordner)
	OS.set_environment("TD_GRAFIK", grafik)
	OS.set_environment("TD_MODELL", "")
	OS.set_environment("TD_KARTE_NAME", "paulland")
	Labor.sperren()
	Werte.vollbild = false
	var cfg := ConfigFile.new()
	cfg.load(Werte.EINSTELLUNGEN)
	cfg.set_value("grafik", "vollbild", false)
	cfg.set_value("ton", "musik_prozent", 0)
	cfg.set_value("ton", "effekte_prozent", 0)
	cfg.save(Werte.EINSTELLUNGEN)
	if DisplayServer.get_name() != "headless":
		DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, true)
	var skript: GDScript = load("res://scripts/main.gd")
	skript.set("naechster_start", "sandbox")
	Werte.setze_anfuehrer("brakk")
	Zufall.gewuenscht = 4242
	s = load("res://main.tscn").instantiate()
	root.add_child(s)
	bot = BotApi.new(s)


func _bild(name: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	root.get_texture().get_image().save_png(ordner.path_join("%s_%s.png" % [name, grafik]))


func _orte() -> void:
	for b: Zonenbau in s.zonenbauten:
		print("ORT %s zelle=%s schirm=%s" % [b.art, b.zelle, _schirm(b.position)])
	if s.kommandant != null:
		print("ORT brakk schirm=%s" % _schirm(s.kommandant.position))


func _schirm(p: Vector2) -> Vector2:
	if Werte.grafik_hd and s.hd != null and DisplayServer.get_name() != "headless":
		return s.hd.kamera.unproject_position(s.hd._welt_3d(p, 0.0))
	return s.figuren.get_global_transform_with_canvas() * p


func _baue() -> void:
	s.sandbox_springe(20)
	s._aktualisiere_zone()
	var frei: Array = []
	for y in range(2, Werte.ZEILEN - 2):
		for x in range(Werte.ZONE_SPALTEN + 3, Werte.SPALTEN - 3):
			var z := Vector2i(x, y)
			if s.karte.ist_bebaubar(z) and not s.karte.pfad.has(z):
				frei.append(z)
	var mitte := Vector2(Werte.ZONE_SPALTEN + 8, Werte.ZEILEN / 2.0)
	frei.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return (Vector2(a) - mitte).length_squared() < (Vector2(b) - mitte).length_squared())
	var belegt: Array = []
	var nimm := func(breit: int) -> Vector2i:
		for z: Vector2i in frei:
			var ok := true
			for dx in breit:
				ok = ok and s.karte.ist_bebaubar(z + Vector2i(dx, 0)) and not s.karte.pfad.has(z + Vector2i(dx, 0))
			for b: Vector2i in belegt:
				ok = ok and (absi(b.x - z.x) >= 3 or absi(b.y - z.y) >= 2)
			if ok:
				belegt.append(z)
				return z
		return Karte.KEINE
	for typ: String in ["", "technogunner", "scharfschuetze", "plasmawerfer"]:
		var z: Vector2i = nimm.call(1)
		var r := bot.baue(z, "fabrik")
		if typ != "":
			bot.fabrik_einheit(z, typ)
			bot.aufwerten(z)
		print("FABRIK %s %s %s schirm=%s" % [typ, z, r["ok"], _schirm(s.karte.mitte(z))])
	for st in 4:
		var z: Vector2i = nimm.call(2)
		var r := bot.baue(z, "batterie")
		for i in st:
			s.werte_auf(s.karte.paar.get(z, z)) if s.has_method("werte_auf") else s._werte_batterie_auf(s.karte.paar.get(z, z))
		print("BATTERIE %d %s %s schirm=%s" % [st, z, r["ok"], _schirm(s.karte.mitte(z))])
	for z: Vector2i in frei:   # Brakk in Schussweite der Laser
		if z.x <= Werte.ZONE_SPALTEN + 3 and bot.baue(z, "kommandant")["ok"]:
			break


## Je Richtung eine Batterie, dazu Stufe 2 (breites Geschützhaus) und eine Vorschau.
func _baue_paare() -> void:
	s.sandbox_springe(8)
	var n := 0
	for st: int in [0, 2]:
		for r: String in ["rechts", "links", "unten", "oben"]:
			var z := Vector2i(Werte.ZONE_SPALTEN + 6 + n * 4, 7 + (3 if st == 2 else 0))
			while not bot.baue(z, "batterie", r)["ok"] and z.x < Werte.SPALTEN - 3:
				z.x += 1
			for i in st:
				s._werte_batterie_auf(s.karte.paar.get(z, z))
			print("PAAR %s Stufe %d %s schirm=%s" % [r, st, z, _schirm(s.karte.mitte(z))])
			n = (n + 1) % 4


func _process(_delta: float) -> bool:
	bild += 1
	if paused and s != null and s._hud.has_method("pause_aus"):
		s._hud.pause_aus()
		paused = false
	if s != null and s.kommandant != null and schritt >= 3:
		s.kommandant.leben = s.kommandant.max_leben
		for b: Zonenbau in s.zonenbauten:
			if b.art == "laser" and b._abkling > 0.95:
				laser_schuesse += 1
		if s.kommandant._angriff_t >= 0.0 and s.kommandant._schuesse > 0:
			brakk_schuesse += 1
	warte -= 1
	if warte > 0:
		return false
	match schritt:
		0:
			if not bot.bereit():
				warte = 5
				return false
			if nur_paare:
				_baue_paare()
				warte = 60
				schritt = 20
				return false
			_baue()
			warte = 45
		1:
			s._werkzeug_weg() if s.has_method("_werkzeug_weg") else null
			_bild("bau")
			_orte()
			print("FILM gefecht ab Bild %d" % bild)
			print("WELLE ", bot.welle_starten())
			warte = 20
		2:
			for b: Zonenbau in s.zonenbauten:
				if b.art == "wurf":
					b.hat_geworfen()
			warte = 15
		3, 4, 5, 6, 7, 8, 9:
			for b: Zonenbau in s.zonenbauten:
				if b.art == "schleuder" and schritt % 2 == 1 and not s.fabriken.is_empty():   # Wurf auf eine Fabrik
					b._sprite.angriff(Werte.SCHLEUDER_ABWURF * 2.0)
					s.wurf(b, s.fabriken.keys()[0])
					steine += 1
			if schritt == 4:     # Brakk: ein Stück gehen ...
				s.kommandant.anker = s.kommandant.position + Vector2(0, 3.0 * Werte.ZELLE)
			elif schritt == 5:   # ... zurück, und ein Schildträger kommt ihm entgegen (mit viel Leben)
				s.kommandant.anker = s.kommandant.position + Vector2(0, -3.0 * Werte.ZELLE)
				var g: Gegner = s._neuer_gegner("schild" if Werte.GEGNER.has("schild") else str(Werte.GEGNER.keys()[0]), s.karte.zelle_bei(s.kommandant.position + Vector2(2.0 * Werte.ZELLE, 0)), 0)
				g.leben = 4000.0
				g.max_leben = 4000.0
			_bild("gefecht%d" % (schritt - 3))
			_orte()
			warte = 50
		20:
			_bild("paare")
			quit()
			return true
		10:
			print("FILM ende Bild %d" % bild)
			print("ERGEBNIS Laserschüsse %d, Steinwürfe %d, Brakk-Schussbilder %d" % [laser_schuesse, steine, brakk_schuesse])
			print("TEST BLOCK O %s" % ("OK" if laser_schuesse > 0 and steine > 0 else "FEHLGESCHLAGEN"))
			quit()
			return true
	schritt += 1
	return false
