extends SceneTree
## 9.12. (Paul): Erdwälle, Stellungen, Wallpanzer und der Kartenrand im Normalmodus (Sandbox, HD-2D) – Bild zur
## Besprechung der Wallgrafik. TD_OFFLINE=1 godot --path . -s werkzeuge/wall_fenster.gd -- <datei.png> [rand]
## „rand“: Kamera auf den linken Kartenrand und die Felsreihe unten.

var spiel: Node
var warte := 40
var datei := "user://wall.png"
var rand := false
var t := 0


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	if a.size() >= 1:
		datei = a[0]
	rand = a.size() >= 2 and a[1] == "rand"
	DisplayServer.window_set_size(Vector2i(1280, 720))
	Werte.setze_anfuehrer("irrtuermer")
	var main_skript: GDScript = load("res://scripts/main.gd")
	main_skript.set("naechster_start", "sandbox")
	spiel = load("res://main.tscn").instantiate()
	root.add_child(spiel)
	spiel.protokoll_an = false


func _wall(k: Karte, z: Vector2i) -> void:
	if k.inhalt(z) != Karte.FREI:
		k.entferne(z)
	k.setze(z, Karte.WALL)


func _process(_dt: float) -> bool:
	if warte > 0:
		warte -= 1
		if warte == 20:
			Werte.setze_anfuehrer("irrtuermer")
			var k: Karte = spiel.karte
			var b: Vector2i = k.basis
			var o := b + Vector2i(-12, -3)
			if not rand:
				for dx in 6:
					_wall(k, o + Vector2i(dx, 0))   # Reihe
				for dy in range(1, 4):
					_wall(k, o + Vector2i(0, dy))   # Ecke nach unten
				for z: Vector2i in [o + Vector2i(3, 3), o + Vector2i(4, 3), o + Vector2i(3, 4), o + Vector2i(4, 4)]:
					_wall(k, z)   # 2×2-Block
				_wall(k, o + Vector2i(7, 3))   # einzelner Wall
				k.baue_aus(o + Vector2i(2, 0), Karte.STELLUNG)
				k.baue_aus(o + Vector2i(4, 0), Karte.STELLUNG)
				k.baue_aus(o + Vector2i(5, 0), Karte.TURM, "geschuetz")
				for pz: Vector2i in [o + Vector2i(0, 2), o + Vector2i(7, 3)]:   # Wallpanzer in der Reihe und einzeln
					if k.has_method("panzere"):
						k.call("panzere", pz)
					else:
						k.panzer[pz] = 100.0
				if spiel.hd != null:
					spiel.hd._tcx = float(o.x + 3)
					spiel.hd._tcz = float(o.y + 2)
			elif spiel.hd != null:
				spiel.hd._tcx = 6.0
				spiel.hd._tcz = float(Werte.ZEILEN - 3)
		return false
	t += 1
	if t == 20:
		root.get_texture().get_image().save_png(datei)
		if OS.get_environment("TD_BODENBILD") != "" and spiel.hd != null:
			spiel.hd._boden_vp.get_texture().get_image().save_png(OS.get_environment("TD_BODENBILD"))
		print("WALL-BILD %s" % datei)
		quit(0)
	return false
