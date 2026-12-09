extends SceneTree
## 9.12. (Paul: Waffenhöhe je Einheitentyp, Besatzung im Turm): alle Truppentypen am Boden, einer auf dem Wall und zwei als
## Besatzung im Turm (Sandbox, HD-2D). Ein Marker (cyan Kreis) zeigt, wo HdAnsicht.figur_muendung die Mündung sieht,
## gezeichnet in der Deckschicht wie die Schüsse. Speichert <datei>_0.png … während geschossen wird.
##   TD_OFFLINE=1 godot --path . -s werkzeuge/muendung_fenster.gd -- <datei-ohne-endung>

var spiel: Node
var warte := 40
var datei := "user://muendung"
var n := 0
var t := 0
var marker: Node2D
var truppen: Array[Einheit] = []
var plaetze := {}   # Einheit -> Ort (am Boden festgehalten, damit sie nebeneinander stehen bleiben)


class Marker extends Node2D:
	var liste: Array = []
	var hd: Node
	func _process(_d: float) -> void:
		queue_redraw()
	func _draw() -> void:
		for e: Einheit in liste:
			if not is_instance_valid(e):
				continue
			var m: Vector2 = hd.figur_muendung(e._sprite)
			if m != Vector2.INF:
				draw_arc(m, 5.0, 0.0, TAU, 16, Color(0.2, 1.0, 1.0), 2.0)
				draw_circle(m, 1.5, Color.WHITE)


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	if a.size() >= 1:
		datei = a[0]
	DisplayServer.window_set_size(Vector2i(1280, 720))
	Werte.setze_anfuehrer("irrtuermer")
	var main_skript: GDScript = load("res://scripts/main.gd")
	main_skript.set("naechster_start", "sandbox")
	spiel = load("res://main.tscn").instantiate()
	root.add_child(spiel)
	spiel.protokoll_an = false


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


func _einheit(k: Karte, typ: String, z: Vector2i) -> Einheit:
	var e := Einheit.new()
	spiel.figuren.add_child(e)
	e.start(spiel, k, typ, z)
	e.position = k.mitte(z)
	spiel.einheiten.append(e)
	truppen.append(e)
	plaetze[e] = e.position
	return e


func _besatzung(k: Karte, typ: String, t_z: Vector2i) -> void:
	if k.inhalt(t_z) != Karte.FREI:
		k.entferne(t_z)
	k.setze(t_z, Karte.WALL)
	k.baue_aus(t_z, Karte.TURM, "geschuetz")
	k.turm_stufe[t_z] = 3
	var e := Einheit.new()
	spiel.figuren.add_child(e)
	e.start(spiel, k, typ, t_z + Vector2i(3, 0), 3, "besatzung", "")
	e.posten_zelle = t_z
	e.position = k.mitte(t_z)
	e._punkte.clear()
	e.zustand = Einheit.Zustand.IM_TURM
	spiel.einheiten.append(e)
	spiel.stufenwerk.belege_turm(t_z, e)
	truppen.append(e)


func _process(_dt: float) -> bool:
	if warte > 0:
		warte -= 1
		if warte == 20:
			Werte.setze_anfuehrer("irrtuermer")
			var k: Karte = spiel.karte
			var b: Vector2i = k.basis
			var o := b + Vector2i(-13, -2)
			for dx in range(-1, 10):
				for dy in range(-1, 6):
					var z := o + Vector2i(dx, dy)
					if k.inhalt(z) != Karte.FREI and not k.ist_basis(z):
						k.entferne(z)
			var i := 0
			for typ: String in Werte.EINHEITEN.keys():
				_einheit(k, typ, o + Vector2i(0, i))
				i += 1
			var wz := o + Vector2i(2, 4)
			k.setze(wz, Karte.WALL)
			k.baue_aus(wz, Karte.STELLUNG)
			var e := _einheit(k, "technogunner", wz)
			e.zustand = Einheit.Zustand.AUF_POSTEN
			e.posten_zelle = wz
			_besatzung(k, "technogunner", o + Vector2i(4, 0))
			_besatzung(k, "scharfschuetze", o + Vector2i(4, 2))
			for j in 5:
				_gegner(k, o + Vector2i(7, j))
			marker = Marker.new()
			marker.liste = truppen
			marker.hd = spiel.hd
			spiel.add_child(marker)
			spiel.phase = spiel.Phase.KAMPF
			if spiel.hd != null:
				spiel.hd._tcx = float(o.x + 3)
				spiel.hd._tcz = float(o.y + 2)
				spiel.hd._tz = 1.0
		return false
	for e: Einheit in plaetze:
		if is_instance_valid(e):
			e.position = plaetze[e]
	t += 1
	if t % 23 == 0 and n < 4:
		root.get_texture().get_image().save_png("%s_%d.png" % [datei, n])
		n += 1
	if n >= 4:
		print("MUENDUNG-BILD %s" % datei)
		quit(0)
	return false
