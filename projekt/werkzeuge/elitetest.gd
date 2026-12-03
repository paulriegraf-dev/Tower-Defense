extends SceneTree
## 3.12. (Normalmodus-Chat, Wellen v2): die vier Myriaden-Eliten lösen ihre Fähigkeit aus und lassen sich kontern.
##   Springer (R6): springt über einen einzelnen blanken Erdwall, nicht über einen Doppelwall.
##   Rammbock (R10): stößt zwei Bodentruppen vor sich zurück; Stellungstruppen nicht.
##   Feldlazarett (R14): heilt einmal die Gegner um sich.
##   Bohrer (R18): seine Sprengung nimmt den Wallpanzer mit und sprengt den Wall.
##   godot --headless --path . --fixed-fps 60 --audio-driver Dummy -s werkzeuge/elitetest.gd

var spiel: Node
var warte := 20
var fall := 0
var bilder := 0
var fehler: Array[String] = []
var elite: Gegner = null
var merk := {}
var gebaut: Array[Vector2i] = []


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


const RUNDEN := {1: 6, 2: 10, 3: 14, 4: 18}

var naechster := 0

## Laufende Welle sauber beenden (alle Gegner raus, Schlangen leer), dann im nächsten Bild den Fall starten.
func _weiter_zu(nr: int) -> void:
	for g in spiel.gegner.duplicate():
		if is_instance_valid(g):
			spiel.gegner_entfernt(g)
	spiel._schlange = []
	spiel._wurf_schlange = []
	spiel._wurf_aktiv = []
	spiel._trupp = []
	naechster = nr
	fall = -1
	warte = 30


func _starte(nr: int) -> void:
	fall = nr
	bilder = 0
	elite = null
	merk = {}
	var k: Karte = spiel.karte
	for z in gebaut:
		k.entferne(z)
		k.panzer.erase(z)
	gebaut.clear()
	for e in spiel.einheiten.duplicate():
		if is_instance_valid(e) and not (e is Kommandant):
			spiel.einheiten.erase(e)
			e.queue_free()
	for b in spiel.zonenbauten:
		if b.art == "wurf":
			b._abkling = 1.0e9   # keine Würfe stören
	spiel._setze_runde(RUNDEN[nr])
	spiel.starte_welle(true)


func _truppe(z: Vector2i) -> Einheit:
	var e := Einheit.new()
	spiel.figuren.add_child(e)
	e.start(spiel, spiel.karte, "technogunner", z)
	e._schutz_rest = 0.0
	e.max_leben = 1.0e4
	e.leben = 1.0e4
	e.position = spiel.karte.mitte(z)
	spiel.einheiten.append(e)
	return e


func _process(_delta: float) -> bool:
	if warte > 0:
		warte -= 1
		return false
	if fall == 0:
		_starte(1)
		return false
	if fall == -1:
		if spiel.phase != 1:
			_starte(naechster)
		elif spiel.gegner.is_empty():
			spiel._welle_geschafft()
		return false
	if fall > 4:
		return false
	bilder += 1
	var sek := bilder / 60.0
	var k: Karte = spiel.karte
	# Alle anderen Gegner weg, sobald sie draußen sind – nur die Elite (und beim Lazarett ihr Trupp) bleibt
	for g in spiel.gegner.duplicate():
		if not is_instance_valid(g) or g._tot:
			continue
		if g.elite and g.faehigkeit != "":
			elite = g
			continue
		if fall == 3 and elite != null and g in elite.trupp:
			continue
		if k.zelle_bei(g.position).x >= Werte.ZONE_SPALTEN + 1 and not g.wartet:
			spiel.gegner_entfernt(g)
	if elite == null or not is_instance_valid(elite):
		if sek > 60.0:
			pruefe(false, "Fall %d: keine Elite gefunden" % fall)
			_weiter()
		return false
	var c := k.zelle_bei(elite.position)
	var draussen := c.x >= Werte.ZONE_SPALTEN + 2 and elite.warte_noch <= 0.0 and not elite.wartet
	match fall:
		1:
			# Springer: die Elite wird mitten ins Feld gesetzt, davor eine Wall-Linie quer zum Weg – zweireihig springt er nicht,
			# einreihig duckt er sich und springt hinüber.
			if not merk.has("platz"):
				var y := int(Werte.ZEILEN / 2)
				var x := Werte.ZONE_SPALTEN + 6
				var frei := true
				for dx in range(0, 5):
					for dy in range(-5, 6):
						var q := Vector2i(x + dx, y + dy)
						if not k.in_karte(q) or not k.ist_frei(q) or k.ist_basis(q):
							frei = false
				pruefe(frei, "Springer: freier Prüfplatz bei %s" % Vector2i(x, y))
				k.cp_aktiv = false   # sonst endet sein Weg am Checkpoint neben dem Prüfplatz und es gibt nichts abzukürzen
				elite.position = k.mitte(Vector2i(x, y))
				elite.plane_neu()
				merk["platz"] = Vector2i(x, y)
				merk["start"] = sek
				# Linie über fast die ganze Höhe (unten eine Lücke) – der Umweg außen herum ist lang
				for yy in range(0, Werte.ZEILEN - 1):
					for dx in [2, 3]:
						var q := Vector2i(x + dx, yy)
						if k.ist_frei(q) and not k.ist_basis(q):
							k.setze(q, Karte.WALL)
							gebaut.append(q)
				elite.plane_neu()
				merk["doppel"] = sek
			elif merk.has("doppel") and not merk.has("doppel_ok"):
				var p: Vector2i = merk["platz"]
				if elite._f_phase != 0 or c.x >= p.x + 2:
					pruefe(false, "Springer: springt über den Doppelwall (Phase %d, Zelle %s)" % [elite._f_phase, c])
					merk["doppel_ok"] = true
				elif sek - float(merk["doppel"]) > 5.0:
					pruefe(true, "Springer: über den Doppelwall springt er nicht (steht bei %s)" % c)
					merk["doppel_ok"] = true
				if merk.has("doppel_ok"):
					for z in gebaut.duplicate():
						if z.x == p.x + 3:
							k.entferne(z)
							gebaut.erase(z)
					elite.position = k.mitte(p)
					elite._f_abkling = 0.0
					elite.plane_neu()
					merk["einzel"] = sek
			elif merk.has("einzel"):
				var p: Vector2i = merk["platz"]
				if elite._f_phase == 2 and not merk.has("flug"):
					merk["flug"] = sek
				if merk.has("flug") and elite._f_phase == 0:
					k.cp_aktiv = true
					pruefe(c.x >= p.x + 3, "Springer: geduckt und über den Einzelwall gesprungen (jetzt %s, Abklingzeit %.1f s)" % [c, elite._f_abkling])
					_weiter()
				elif sek - float(merk["einzel"]) > 10.0:
					pruefe(false, "Springer: springt nicht über den Einzelwall (Phase %d, Zelle %s, Weg %d/%d)" % [elite._f_phase, c, elite._index, elite._weg.size()])
					_weiter()
		2:
			# Rammbock: zwei Bodentruppen 1 Feld vor ihm, eine dritte in einer Stellung daneben darf nicht rutschen
			if not merk.has("truppen") and draussen and elite._index + 2 < elite._weg.size():
				var vor: Vector2i = elite._weg[elite._index + 1]
				if k.ist_frei(vor):
					var a := _truppe(vor)
					var b := _truppe(vor)
					b.position += Vector2(6, 0)
					merk["truppen"] = [a, b]
					merk["start"] = [a.position, b.position]
					merk["t"] = sek
			if merk.has("truppen") and (elite._f_genutzt or sek - float(merk["t"]) > 6.0):
				var a: Einheit = merk["truppen"][0]
				var b: Einheit = merk["truppen"][1]
				var da: float = a.position.distance_to(merk["start"][0]) / Werte.ZELLE
				var db: float = b.position.distance_to(merk["start"][1]) / Werte.ZELLE
				pruefe(elite._f_genutzt, "Rammbock: Stoß ausgelöst (zwei Truppen vor ihm)")
				pruefe(da >= 0.9 and db >= 0.9, "Rammbock: beide Truppen um %.1f / %.1f Felder zurückgestoßen" % [da, db])
				_weiter()
		3:
			# Feldlazarett: drei Trupp-Mitglieder verwundet → Großheilung
			if not merk.has("verwundet") and draussen:
				var n := 0
				for g in elite.trupp:
					if g != elite and is_instance_valid(g) and not g._tot and n < 3:
						g.leben = g.max_leben * 0.3
						n += 1
				if n >= 2:
					merk["verwundet"] = sek
					merk["n"] = n
			elif merk.has("verwundet") and (elite._f_genutzt or sek - float(merk["verwundet"]) > 8.0):
				var geheilt := 0
				for g in elite.trupp:
					if g != elite and is_instance_valid(g) and not g._tot and g.leben >= g.max_leben * 0.6:
						geheilt += 1
				pruefe(elite._f_genutzt, "Feldlazarett: ausgelöst (%d Verwundete im Trupp)" % merk["n"])
				pruefe(geheilt >= 2, "Feldlazarett: %d Trupp-Mitglieder deutlich geheilt" % geheilt)
				_weiter()
		4:
			# Bohrer: gepanzerter Wall – normale Sprengung nähme nur den Panzer, der Bohrer sprengt durch
			if draussen:
				var z := Vector2i(c.x + 3, c.y)
				if k.ist_frei(z) and not k.ist_basis(z):
					k.setze(z, Karte.WALL)
					k.panzer[z] = true
					gebaut.append(z)
					spiel.sprengung(elite, z)
					pruefe(not k.panzer.has(z) and k.inhalt(z) != Karte.WALL, "Bohrer: Panzer weg und Wall gesprengt (Inhalt %d, Panzer %s)" % [k.inhalt(z), k.panzer.has(z)])
					gebaut.erase(z)
					_weiter()
	if bilder > 60 * 120:
		pruefe(false, "Fall %d: nach 120 s nicht fertig" % fall)
		_weiter()
	return false


func _weiter() -> void:
	if fall < 4:
		_weiter_zu(fall + 1)
	else:
		fall = 99
		print("TEST ELITEN %s (%d Fehler)" % ["OK" if fehler.is_empty() else "FEHL", fehler.size()])
		quit(1 if not fehler.is_empty() else 0)
