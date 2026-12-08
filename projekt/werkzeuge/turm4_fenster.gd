extends SceneTree
## 8.12. (Paul): Bild der [4]-Tafel (Preise je Turm, PliPlop und Truppenturm darin, ohne Erklärtext) und von Brakks
## Abklingzeiten über der Figur im Normalmodus. TD_OFFLINE=1 godot --path . -s werkzeuge/turm4_fenster.gd -- <datei.png>

var spiel: Node
var warte := 40
var datei := "user://turm4.png"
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
			Werte.setze_anfuehrer("brakk")
			spiel._hud.baue_kacheln()
			spiel.budget = 5000
			var k: Karte = spiel.karte
			var z: Vector2i = k.basis + Vector2i(-4, 0)
			if not spiel.baue(z, Karte.KOMMANDANT, true):
				spiel._setze_kommandant(z)
			if spiel.kommandant != null:
				spiel.kommandant.q_rest = 7.0
				spiel.kommandant.ausgewaehlt = true
			spiel.waehle(Karte.TURM)
		return false
	n += 1
	if spiel.kommandant != null:
		spiel.kommandant.queue_redraw()
	if n == 20:
		root.get_texture().get_image().save_png(datei)
		print("TURM4-BILD ", datei)
		quit(0)
	return false
