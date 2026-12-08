extends SceneTree
## 8.12. (Paul): Bild des neuen PliPlop im Normalmodus (Sandbox, HD-2D): vier PliPlops mit verschiedenen Pfaden,
## einer schießt. TD_OFFLINE=1 godot --path . -s werkzeuge/pliplop_fenster.gd -- <datei.png>

var spiel: Node
var warte := 40
var datei := "user://pliplop.png"
var n := 0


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


func _process(_dt: float) -> bool:
	if warte > 0:
		warte -= 1
		if warte == 20:
			Werte.setze_anfuehrer("irrtuermer")
			var k: Karte = spiel.karte
			var b: Vector2i = k.basis
			var pfade := ["", "flak", "schockwelle", "nagler"]
			for i in 4:
				var z := b + Vector2i(-3 - i, -1 + (i % 2) * 2)
				if k.inhalt(z) != Karte.FREI:
					k.entferne(z)
				k.setze(z, Karte.WALL)
				k.baue_aus(z, Karte.TURM, "pliplop")
				if pfade[i] != "":
					k.turm_stufe[z] = 2
					k.turm_faehigkeit[z] = pfade[i]
			if spiel.hd != null:
				spiel.hd._tcx = float(b.x - 4)
				spiel.hd._tcz = float(b.y)
		return false
	n += 1
	if n == 30:
		root.get_texture().get_image().save_png(datei)
		print("PLIPLOP-BILD ", datei)
		quit(0)
	return false
