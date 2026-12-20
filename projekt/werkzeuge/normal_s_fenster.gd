extends SceneTree
## Bilder zu Laserzaun, Karussell und Heilturm Weitbereich im Normalmodus (Sandbox, Irrtürmer), 1920×1080.
## Aufruf mit Fenster (TD_OFFLINE=1): godot --path . -s werkzeuge/normal_s_fenster.gd -- <Ordner> [2d]

class Probe extends ZaunAusrichten:   # ohne echte Maus: das Feld unter dem Zeiger wird vorgegeben
	var feld := Karte.KEINE
	func _maus_feld() -> Vector2i:
		return feld

var spiel: Node
var k: Karte
var ordner := "user://"
var flach := false
var n := 0
var zaun_turm := Karte.KEINE
var kar := Karte.KEINE
var probe: Probe


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	ordner = a[0]
	flach = a.has("2d")
	OS.set_environment("TD_KARTE_NAME", "paulland")
	Zufall.gewuenscht = 4242
	Werte.setze_anfuehrer("irrtuermer")
	load("res://scripts/main.gd").set("naechster_start", "sandbox")
	spiel = load("res://main.tscn").instantiate()
	root.add_child(spiel)
	spiel.protokoll_an = false


func _turm(z: Vector2i, art: String, stufe: int, s3: String, s4: String = "") -> void:
	if k.inhalt(z) == Karte.FREI:
		k.setze(z, Karte.WALL)
	k.ausbau[z] = Karte.TURM
	k.turm_art[z] = art
	k.turm_stufe[z] = stufe
	k.turm_faehigkeit[z] = s3
	if s4 != "":
		k.turm_stufe4[z] = s4


func _stellung(z: Vector2i) -> void:
	k.setze(z, Karte.WALL)
	k.ausbau[z] = Karte.STELLUNG


func _truppe(z: Vector2i, typ: String, karte_name: String) -> void:
	var e := Einheit.new()
	spiel.figuren.add_child(e)
	e.start(spiel, k, typ, z, 0)
	e.position = k.mitte(z) + Vector2(0, -12)
	e.posten_zelle = z
	e.zustand = Einheit.Zustand.AUF_POSTEN
	e.wahl2 = karte_name
	k.posten[z] = e
	spiel.einheiten.append(e)


func _bild(name: String) -> void:
	root.get_texture().get_image().save_png(ordner.path_join(("2d_" if flach else "hd_") + name + ".png"))
	print("BILD ", name)


func _aufbau() -> void:
	k = spiel.karte
	spiel._setze_anfuehrer("irrtuermer")
	Werte.grafik_hd = not flach
	for c in root.find_children("*", "Control", true, false):   # Sandbox-Tafel aus dem Bild
		if c.get_script() == load("res://scripts/sandboxleiste.gd"):
			c.visible = false
	for i in range(1, k.pfad.size() - 1):
		var c: Vector2i = k.pfad[i]
		if k.pfad[i - 1].y != c.y or k.pfad[i + 1].y != c.y or c.x <= Werte.ZONE_SPALTEN + 2:
			continue
		var ok := true
		for d: Vector2i in [Vector2i(0, -2), Vector2i(0, -1), Vector2i(0, 1), Vector2i(0, 2), Vector2i(1, -2), Vector2i(2, -2), Vector2i(3, -2)]:
			ok = ok and k.ist_frei(c + d) and not k.pfad.has(c + d) and not k.checkpoints.has(c + d)
		if ok:
			zaun_turm = c + Vector2i(0, -2)
			break
	_turm(zaun_turm, "lanze", 4, "durchschlag", "laserzaun")
	k.setze(zaun_turm + Vector2i(0, 4), Karte.WALL)
	k.setze(zaun_turm + Vector2i(3, 0), Karte.WALL)
	for y in range(7, Werte.ZEILEN - 2):   # freier Platz für das Karussell
		for x in range(zaun_turm.x + 5, Werte.SPALTEN - 4):
			var frei := kar == Karte.KEINE
			for dy in range(-2, 3):
				for dx in range(-2, 4):
					var c := Vector2i(x + dx, y + dy)
					frei = frei and k.ist_frei(c) and not k.pfad.has(c) and not k.ist_basis(c) and not k.checkpoints.has(c)
			if frei:
				kar = Vector2i(x, y)
	print("PLATZ ", zaun_turm, " ", kar)
	_turm(kar, "pliplop", 4, "karussell")
	_stellung(kar + Vector2i(0, 2))
	_stellung(kar + Vector2i(2, -1))
	_turm(kar + Vector2i(3, 1), "heil", 3, "weitbereich")
	probe = Probe.new()
	spiel.turm_stufe4.zaun.queue_free()
	probe.richte_ein(spiel.turm_stufe4)
	spiel.turm_stufe4.zaun = probe
	spiel.turm_stufe4.add_child(probe)


func _process(_dt: float) -> bool:
	n += 1
	if n == 20:
		_aufbau()
	if n > 20 and spiel._hud._pause.visible:
		spiel._hud.pause_aus()
	match n:
		90:
			k.auswahl = kar
			probe.beginne(zaun_turm)
			probe.feld = zaun_turm + Vector2i(0, 4)
		130:
			k.auswahl = kar
		150:
			_bild("1_ausrichten")
			probe.feld = zaun_turm + Vector2i(3, 0)
		175:
			_bild("2_kreuzt_nicht")
			probe.feld = Karte.KEINE
			probe.setze(zaun_turm, zaun_turm + Vector2i(3, 0))
			probe.beende()
			spiel._oeffne_fabrikmenue(zaun_turm)
		205:
			_bild("3_hinweis_menue")
			probe.setze(zaun_turm, zaun_turm + Vector2i(0, 4))
			spiel._oeffne_fabrikmenue(kar)
		235:
			_bild("4_bauphase_karussell")
			spiel._schliesse_fabrikmenue()
			spiel.phase = spiel.Phase.KAMPF
			_truppe(kar + Vector2i(0, 2), "scharfschuetze", "kaliber")
			_truppe(kar + Vector2i(2, -1), "plasmawerfer", "ionisierung")
			for i in 3:
				var g := Gegner.new()
				spiel.figuren.add_child(g)
				g.start(spiel, k, "hund", 1.0, zaun_turm + Vector2i(-1 + i, 2), 0)
				g.position = k.mitte(zaun_turm + Vector2i(-1 + i, 2))
				g.max_leben = 1.0e6
				g.leben = 1.0e6
				spiel.gegner.append(g)
		262:
			_bild("5_welle")
		300:
			_bild("6_welle")
			quit(0)
	return false
