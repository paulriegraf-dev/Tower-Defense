extends SceneTree
## 02.12. (Normalmodus-Chat, Pauls Partie: Runde 19 endete nie, „noch 12“ = drei Wurf-Trupps zu vier).
## Eine Runde darf nicht hängen, wenn die Wurf-Schleuder ihre Trupps nicht loswird:
##   1) kein Landefeld: die Gegnerseite ist durch eine durchgehende Wallreihe geschlossen (wie mit einem Tor) – jedes Feld
##      in Wurfweite liegt dann „im geschlossenen Kern“. Die Würfe laufen zu Fuß, die Welle endet.
##   2) Landefeld da, aber die Schleuder wird nie bereit (gestellt): nach Werte.WURF_STAU_SEK laufen die Würfe zu Fuß.
##   3) gewöhnliche Runde 19 ohne Störung: die Schleuder wirft wie bisher (mindestens ein Trupp fliegt).
## Lauf-Gegner werden sofort entfernt (es geht nur um das Ende der Welle).
##   godot --headless --path . --fixed-fps 60 --audio-driver Dummy -s werkzeuge/wurfstautest.gd

var spiel: Node
var warte := 20
var fall := 0
var bilder := 0
var fehler: Array[String] = []
var geworfen := 0
var mauer: Array[Vector2i] = []


func _initialize() -> void:
	BrakkTutorial.erzwingen = false
	Zufall.gewuenscht = 4711
	var main_skript: GDScript = load("res://scripts/main.gd")
	main_skript.set("ohne_spuren", true)
	main_skript.set("naechster_start", "sandbox")
	spiel = load("res://main.tscn").instantiate()
	root.add_child(spiel)
	spiel.protokoll_an = false


func pruefe(ok: bool, text: String) -> void:
	print("%s %s" % ["OK  " if ok else "FEHL", text])
	if not ok:
		fehler.append(text)


func _starte(nr: int) -> void:
	fall = nr
	bilder = 0
	geworfen = 0
	var k: Karte = spiel.karte
	for z in mauer:
		k.setze(z, Karte.FREI)
	mauer.clear()
	if nr == 1:
		var x := Werte.ZONE_SPALTEN + 10
		for y in Werte.ZEILEN:
			var z := Vector2i(x, y)
			if k.ist_frei(z):
				k.setze(z, Karte.WALL)
				mauer.append(z)
		pruefe(k.wurf_landefeld(Vector2i(0, 7)).is_empty(), "Fall 1: geschlossene Gegnerseite – kein Landefeld")
	for b in spiel.zonenbauten:
		if b.art == "wurf":
			b._abkling = 0.0
	spiel._setze_runde(19)
	spiel.starte_welle(true)
	pruefe(spiel.phase == 1 and spiel._wurf_schlange.size() == 3, "Fall %d: Runde 19 läuft mit 3 Wurf-Trupps" % nr)


func _process(_delta: float) -> bool:
	if warte > 0:
		warte -= 1
		return false
	if fall == 0:
		_starte(1)
		return false
	if fall > 3:
		return false
	bilder += 1
	if fall == 2:
		for b in spiel.zonenbauten:
			if b.art == "wurf":
				b._abkling = 1.0e9   # gestellt: diese Schleuder wird nie bereit
	for g in spiel.gegner.duplicate():
		if is_instance_valid(g):
			if g.geworfen:
				geworfen += 1
			spiel.gegner.erase(g)
			g.queue_free()
	if spiel.phase != 1:
		var sek := bilder / 60.0
		match fall:
			1, 2:
				pruefe(spiel._wurf_schlange.is_empty(), "Fall %d: Welle endet nach %.0f s, geworfen gelandet %d" % [fall, sek, geworfen])
			3:
				pruefe(geworfen > 0, "Fall 3: gewöhnliche Runde – die Schleuder wirft (%d gelandet), Ende nach %.0f s" % [geworfen, sek])
		if fall < 3:
			warte = 10
			_starte(fall + 1)
		else:
			_ende()
	elif bilder > 60 * 300:
		pruefe(false, "Fall %d: Welle hängt nach 300 s – Wurf-Schlange %d, aktiv %d, im Flug %d, Schlange %d, noch %d" % [fall, spiel._wurf_schlange.size(), spiel._wurf_aktiv.size(), spiel._im_flug, spiel._schlange.size(), spiel._noch_offen()])
		_ende()
	return false


func _ende() -> void:
	fall = 99
	print("TEST WURFSTAU %s (%d Fehler)" % ["OK" if fehler.is_empty() else "FEHL", fehler.size()])
	quit(1 if not fehler.is_empty() else 0)
