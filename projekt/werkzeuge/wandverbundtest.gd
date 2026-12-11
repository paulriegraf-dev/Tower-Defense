extends SceneTree
## Mauer-Oberseiten im Verbund (karte._verbund_form): Form je Nachbarschaft, Takt der Akzente, Fläche mit Stutzen,
## Mitändern beim Anbau, Zwischenspeicher und Leistung.
##   godot --headless --path . -s werkzeuge/wandverbundtest.gd
## Am Ende „TEST WANDVERBUND OK“ oder die Fehler.

var spiel: Node
var warte := 30
var fehler := 0
const O := Vector2i(6, 2)


func _initialize() -> void:
	OS.set_environment("TD_GRAFIK", "neu")
	Werte.setze_anfuehrer("irrtuermer")
	(load("res://scripts/main.gd") as GDScript).set("naechster_start", "sandbox")
	spiel = load("res://main.tscn").instantiate()
	root.add_child(spiel)
	spiel.protokoll_an = false


func _pruefe(ok: bool, text: String) -> void:
	print(("OK   " if ok else "FEHL ") + text)
	if not ok:
		fehler += 1


func _form(k: Karte, z: Vector2i) -> String:
	var f: Array = k._verbund_form(O + z)
	var tex: Texture2D = f[0]
	return "%s:%d:%d" % [tex.resource_path.get_file().get_basename() if tex != null else "-", int(f[1]), int(f[2])]


func _wall(k: Karte, z: Vector2i) -> void:
	k.setze(O + z, Karte.WALL)


func _leeren(k: Karte) -> void:
	for x in range(-1, 16):
		for y in range(-1, 9):
			var z := O + Vector2i(x, y)
			if k.inhalt(z) != Karte.FREI and not k.ist_basis(z):
				k.entferne(z)
			k.ausbau.erase(z)


func _process(_dt: float) -> bool:
	if warte > 0:
		warte -= 1
		return false
	var k: Karte = spiel.karte
	_leeren(k)
	_pruefe(Werte.grafik_neu, "Grafik „Neu“ aktiv")
	# gerade Strecke mit 8 Feldern: Enden, Takt (k % 4 == 2: Lüftung, dann Licht)
	for x in 8:
		_wall(k, Vector2i(x, 0))
	var reihe: Array[String] = []
	for x in 8:
		reihe.append(_form(k, Vector2i(x, 0)))
	print("Reihe ", reihe)
	_pruefe(reihe[0] == "top_ende:1:0" and reihe[7] == "top_ende:3:0", "Enden mit Kappe (Anschluss rechts bzw. links)")
	_pruefe(reihe[2] == "top_gerade_akzent:0:0" and reihe[6] == "top_gerade_akzent:2:0", "drittes Feld Lüftung, siebtes Licht")
	_pruefe(reihe[1] == "top_gerade:0:0" and reihe[3] == "top_gerade:0:0" and reihe[5] == "top_gerade:0:0", "sonst schlichte Strecke waagrecht")
	# T-Stück anbauen: Feld 3 wird zum Verteiler
	_wall(k, Vector2i(3, 1))
	_pruefe(_form(k, Vector2i(3, 0)) == "top_t:0:0", "Anbau nach unten macht aus der Strecke ein T-Stück (ohne N)")
	_pruefe(_form(k, Vector2i(3, 1)) == "top_ende:0:0", "das angebaute Feld endet mit Kappe (Anschluss oben)")
	# Zwischenspeicher: nach Änderung neu, vorher gleich
	k._verbund_pruefen()
	k._verbund[O + Vector2i(3, 0)] = ["alt", 0, 0]
	k._verbund_pruefen()
	_pruefe(k._verbund.has(O + Vector2i(3, 0)), "ohne Änderung bleibt der Zwischenspeicher")
	_wall(k, Vector2i(3, -1))
	k._verbund_pruefen()
	_pruefe(not k._verbund.has(O + Vector2i(3, 0)), "neuer Wall leert den Zwischenspeicher")
	_pruefe(_form(k, Vector2i(3, 0)) == "top_kreuz:0:0", "Kreuzung")
	k.baue_aus(O + Vector2i(5, 0), Karte.STELLUNG)
	k._verbund[O + Vector2i(5, 0)] = ["alt", 0, 0]
	k._verbund_pruefen()
	_pruefe(not k._verbund.has(O + Vector2i(5, 0)), "neuer Ausbau leert den Zwischenspeicher")
	# Ecken und Einzelstück
	_leeren(k)
	for z: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1)]:
		_wall(k, z)
	_wall(k, Vector2i(5, 5))
	_pruefe(_form(k, Vector2i(0, 0)) == "top_ecke:1:0", "Ecke rechts+unten")
	_pruefe(_form(k, Vector2i(5, 5)) == "top_einzel:0:0", "Einzelstück")
	# 3×3-Block mit angesetzter Strecke: Fläche, Stutzen zur Strecke
	_leeren(k)
	for x in 3:
		for y in 3:
			_wall(k, Vector2i(x, y))
	_wall(k, Vector2i(3, 1))
	_wall(k, Vector2i(4, 1))
	_pruefe(_form(k, Vector2i(1, 1)) == "top_flaeche:0:0", "Mitte des Blocks ist Fläche")
	_pruefe(_form(k, Vector2i(2, 1)) == "top_flaeche:0:%d" % Karte.RAND_O, "Rand des Blocks: Stutzen zur Strecke rechts")
	_pruefe(_form(k, Vector2i(3, 1)) == "top_gerade:0:0", "die Strecke läuft bis an den Block")
	# Leistung: viele Wälle, Form neu bestimmen gegen Zwischenspeicher
	_leeren(k)
	var zellen: Array[Vector2i] = []
	for x in 14:
		for y in 8:
			if (x % 3 != 2 or y % 4 == 0) and not k.ist_basis(O + Vector2i(x, y)):
				k.feld[O + Vector2i(x, y)] = Karte.WALL   # ohne Wegsuche je Wall (setze), nur für die Messung
				k.leben[O + Vector2i(x, y)] = k.max_leben(Karte.WALL)
				zellen.append(O + Vector2i(x, y))
	var t0 := Time.get_ticks_usec()
	for i in 20:
		for z in zellen:
			k._verbund_form(z)
	var neu_ms := (Time.get_ticks_usec() - t0) / 1000.0 / 20.0
	k._verbund_pruefen()
	for z in zellen:
		k._verbund[z] = k._verbund_form(z)
	t0 = Time.get_ticks_usec()
	for i in 20:
		k._verbund_pruefen()
		for z in zellen:
			var _f: Array = k._verbund.get(z, [])
	var cache_ms := (Time.get_ticks_usec() - t0) / 1000.0 / 20.0
	print("LEISTUNG %d Wälle: Form neu bestimmen %.3f ms je Bild, aus dem Zwischenspeicher %.3f ms" % [zellen.size(), neu_ms, cache_ms])
	print("TEST WANDVERBUND OK" if fehler == 0 else "TEST WANDVERBUND: %d Fehler" % fehler)
	quit(0 if fehler == 0 else 1)
	return false
