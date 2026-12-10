extends SceneTree
## 9.12. (Paul: Gelände visuell überarbeiten): alle Geländearten nebeneinander in der Sandbox – HD-2D (Standard) oder
## Draufsicht (TD_GRAFIK=neu). Speichert ein Bild.
##   TD_OFFLINE=1 godot --path . -s werkzeuge/gelaende_fenster.gd -- <datei.png>
var spiel: Node
var warte := 40
var datei := "user://gelaende.png"
var t := 0


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	if a.size() >= 1:
		datei = a[0]
	DisplayServer.window_set_size(Vector2i(1280, 720))
	var main_skript: GDScript = load("res://scripts/main.gd")
	main_skript.set("naechster_start", "sandbox")
	spiel = load("res://main.tscn").instantiate()
	root.add_child(spiel)
	spiel.protokoll_an = false


func _process(_dt: float) -> bool:
	if warte > 0:
		warte -= 1
		if warte == 20:
			var k: Karte = spiel.karte
			var arten := ["fels", "wasser", "bruecke", "anhoehe", "sumpf", "ruine", "wald", "erz", "eis", "minen"]
			for i in arten.size():
				var x0 := 4 + (i % 5) * 4
				var y0 := 1 + int(i / 5) * 5
				for dx in 3:
					for dy in 3:
						var z := Vector2i(x0 + dx, y0 + dy)
						if (dx == 2 and dy == 2):
							continue
						if k.inhalt(z) != Karte.FREI:
							k.entferne(z)
						match arten[i]:
							"fels", "wasser":
								k.setze_gelaende(z, arten[i])
							"bruecke":
								k.setze_gelaende(z, "wasser")
								if dx == 1:
									k.setze_boden(z, "bruecke")
							_:
								k.setze_boden(z, arten[i])
			k.aktualisiere_pfad()
			if spiel.hd != null:
				spiel.hd._tcx = 12.0
				spiel.hd._tcz = 5.5
				spiel.hd._tz = 0.75
				spiel.hd.neu_aufbauen() if spiel.hd.has_method("neu_aufbauen") else null
		return false
	t += 1
	if t == 25:
		root.get_texture().get_image().save_png(datei)
		print("GELAENDE-BILD %s" % datei)
		quit(0)
	return false
