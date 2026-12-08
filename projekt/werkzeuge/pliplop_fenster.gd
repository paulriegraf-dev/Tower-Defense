extends SceneTree
## 8.12. (Paul): Bild des neuen PliPlop im Normalmodus (Sandbox, HD-2D): sechs PliPlops – Grundform, die drei Pfade auf
## Stufe 4, Kampfgestell und Breitwalze auf Stufe 2 (diese K.o.). TD_OFFLINE=1 godot --path . -s werkzeuge/pliplop_fenster.gd -- <datei.png> [rollen]
## „rollen“: dazu zwei Truppen neben dem Karussell (Holo-Reiter) und das Kampfgestell Stufe 2 rollt los – drei Bilder
## (<datei>_1.png …) während der Fahrt.

var spiel: Node
var warte := 40
var datei := "user://pliplop.png"
var n := 0
var rollen := false
var _rz := Karte.KEINE


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	if a.size() >= 1:
		datei = a[0]
	rollen = a.size() >= 2 and a[1] == "rollen"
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
			var pfade := ["", "kampfgestell", "karussell", "breitwalze", "kampfgestell", "breitwalze"]
			var stufen := [1, 4, 4, 4, 2, 2]
			for i in 6:
				var z := b + Vector2i(-3 - (i % 3) * 2, -2 + (i / 3) * 3)
				if k.inhalt(z) != Karte.FREI:
					k.entferne(z)
				k.setze(z, Karte.WALL)
				k.baue_aus(z, Karte.TURM, "pliplop")
				if pfade[i] != "":
					k.turm_stufe[z] = stufen[i]
					k.turm_faehigkeit[z] = pfade[i]
			k.pp_ko[b + Vector2i(-7, 1)] = true   # Breitwalze Stufe 2 liegt K.o.
			k.pp_neben[b + Vector2i(-5, -2)] = {"pfad": "breitwalze", "stufe": 2}   # Kampfgestell 4 + Breitwalze 2 (Nebenpfad)
			k.pp_neben[b + Vector2i(-3, 1)] = {"pfad": "kampfgestell", "stufe": 1}  # Breitwalze 4 + Doppellauf
			if rollen:
				var kar: Vector2i = b + Vector2i(-7, -2)
				for d: Vector2i in [Vector2i(0, 1), Vector2i(1, 1)]:
					var e := Einheit.new()
					spiel.figuren.add_child(e)
					e.start(spiel, k, "scharfschuetze" if d.x == 0 else "technogunner", kar + d, 0)
					e.position = k.mitte(kar + d)
					spiel.einheiten.append(e)
				_rz = b + Vector2i(-3, 1)
			if spiel.hd != null:
				spiel.hd._tcx = float(b.x - 4)
				spiel.hd._tcz = float(b.y)
		return false
	n += 1
	if rollen:
		if n == 10:
			print("ROLLT: ", spiel.turmfeuer.pp_rolle_los(_rz, _rz + Vector2i(0, 3)))
		if n in [18, 26, 34]:
			var f := datei.get_basename() + "_%d.png" % ((n - 10) / 8)
			root.get_texture().get_image().save_png(f)
			print("PLIPLOP-BILD ", f)
		if n == 34:
			quit(0)
		return false
	if n == 30:
		root.get_texture().get_image().save_png(datei)
		print("PLIPLOP-BILD ", datei)
		quit(0)
	return false
