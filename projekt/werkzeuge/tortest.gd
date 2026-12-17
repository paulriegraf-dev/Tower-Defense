extends SceneTree
## Tor im Stil der Erdwälle und Stellungen: 2D-Oberseite aus dem Mauerverbund (top_tor, je Mauerrichtung),
## HD-Tor aus der Plattentextur der Brüstung mit Energietor. Wege: Gegner nicht hindurch, eigene Truppen schon.
##   TD_GRAFIK=hd godot --headless --path . -s werkzeuge/tortest.gd
## Am Ende „TEST TOR OK“ oder die Fehler.

var spiel: Node
var warte := 30
var fehler := 0
var n := 0
const O := Vector2i(8, 3)


func _initialize() -> void:
	OS.set_environment("TD_GRAFIK", "hd")
	Werte.setze_anfuehrer("irrtuermer")
	(load("res://scripts/main.gd") as GDScript).set("naechster_start", "sandbox")
	spiel = load("res://main.tscn").instantiate()
	root.add_child(spiel)
	spiel.protokoll_an = false


func _pruefe(ok: bool, text: String) -> void:
	n += 1
	print(("OK   " if ok else "FEHL ") + text)
	if not ok:
		fehler += 1


func _process(_dt: float) -> bool:
	if warte > 0:
		warte -= 1
		return false
	if warte == 0:
		var k: Karte = spiel.karte
		var bild := k._verbund_bild("top_tor")
		_pruefe(bild != null and bild.get_width() == 128 and bild.get_height() == 64, "2D: top_tor mit zwei Richtungen")
		for x in 3:
			k.setze(O + Vector2i(x, 0), Karte.WALL)
		k.baue_aus(O + Vector2i(1, 0), Karte.TOR)
		_pruefe(k.ist_tor(O + Vector2i(1, 0)), "Tor gebaut")
		k.queue_redraw()
		var hd: Variant = spiel.get("hd")
		_pruefe(hd != null, "HD-Ansicht da")
		if hd != null:
			hd._flaechen.clear()
			hd._tor(O + Vector2i(1, 0))
			var f: Dictionary = hd._flaechen
			_pruefe(f.has("bruestung") and f.has("leucht"), "HD: Tor aus Brüstungsplatten mit Energietor (%s)" % str(f.keys()))
			hd._flaechen.clear()
			hd._baue_waende()
		warte = -10   # ein paar Bilder zeichnen lassen (Fehler im Zeichnen würden hier auffallen)
		return false
	warte += 1
	if warte < 0:
		return false
	print("TEST TOR OK (%d Prüfungen)" % n if fehler == 0 else "TEST TOR FEHLER (%d)" % fehler)
	quit(0 if fehler == 0 else 1)
	return true
