extends SceneTree
## Elitewellen: Bosse laufen an Bodentruppen vorbei (Werte.ELITE_BOSS_KAEMPFT), nur der Spawner-Hund bleibt stehen und beißt.
## Je Boss eine Bodentruppe (festgehalten, fast unsterblich) mitten auf seinem Weg, Begleiter entfernt, Boss unverwundbar:
##   - alle außer dem Hund laufen durch das Feld der Truppe und sind nach der erwarteten Laufzeit (bis 3 Felder dahinter,
##     4 Felder / Tempo, Fähigkeits-Ansagen eingerechnet) vorbei;
##   - der Spawner-Hund steht nach 4 s noch an der Truppe, und die Truppe hat Schaden.
##   godot --headless --path . --fixed-fps 60 --audio-driver Dummy -s werkzeuge/elitewellen5test.gd

const TYPEN: Array[String] = ["schild", "sprenger", "sani", "sphaere", "fahne", "rauch", "belagerung", "schwarm", "hund"]
const FELDER := 3                       # so weit muss er hinter der Truppe sein (Luftlinie)
const PUFFER := 4.0                     # Sekunden für Ansagen der Fähigkeiten (Sturmstoß, Schlag, EMP …)

var spiel: Node
var warte := 20
var i_typ := -1
var bilder := 0
var fehler: Array[String] = []
var merk := {}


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


func _leeren() -> void:
	for g in spiel.gegner.duplicate():
		if is_instance_valid(g):
			spiel.gegner_entfernt(g)
	spiel._schlange = []
	spiel._wurf_schlange = []
	spiel._wurf_aktiv = []
	spiel._trupp = []
	spiel._im_flug = 0
	for e in spiel.einheiten.duplicate():
		if is_instance_valid(e) and not (e is Kommandant):
			spiel.einheiten.erase(e)
			e.queue_free()
	spiel.elitewellen.zonen = []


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


func _welle(typ: String) -> void:
	_leeren()
	var ew: EliteWellen = spiel.elitewellen
	ew.sandbox_typ = typ
	ew.sandbox_form = 4
	spiel.phase = 0
	spiel._setze_runde(8)
	spiel.karte.cp_aktiv = false
	for b in spiel.zonenbauten:
		if b.art == "wurf" or b.art == "schleuder":
			b._abkling = 1.0e9
	spiel.starte_welle(true)
	spiel._schlange = []
	spiel._wurf_schlange = []
	ew._boss_in = 0.0


func _naechster() -> void:
	_leeren()
	i_typ += 1
	bilder = 0
	merk = {}
	if i_typ >= TYPEN.size():
		_ende()


func _process(_delta: float) -> bool:
	if warte > 0:
		warte -= 1
		return false
	if i_typ < 0:
		_naechster()
	if i_typ >= TYPEN.size():
		return false
	var typ := TYPEN[i_typ]
	bilder += 1
	var ew: EliteWellen = spiel.elitewellen
	var k: Karte = spiel.karte
	var my := int(Werte.ZEILEN / 2)
	var x0 := Werte.ZONE_SPALTEN + 7
	if bilder == 1:
		_welle(typ)
		return false
	var b: Gegner = ew.boss
	if b == null or not is_instance_valid(b):
		if bilder > 60 * 10:
			pruefe(false, "%s: kein Boss erschienen" % typ)
			_naechster()
		return false
	b.leben = b.max_leben
	if not merk.has("t0"):
		for x in b.trupp.duplicate():
			if x != b and is_instance_valid(x):
				spiel.gegner_entfernt(x)   # Begleiter (Schildträger des Belagerers) kämpften sonst selbst
		b.trupp = [b]
		b.position = k.mitte(Vector2i(x0, my))
		b.wartet = false
		b.warte_noch = 0.0
		b.plane_neu()
		var zt: Vector2i = b._weg[mini(b._index + 1, b._weg.size() - 1)]
		merk["zt"] = zt
		merk["e"] = _truppe(zt)
		merk["t0"] = float(spiel._kampf_sek)
		merk["tempo"] = float(b.daten["tempo"])
		return false
	var e: Einheit = merk["e"]
	if is_instance_valid(e):
		e.position = k.mitte(merk["zt"])   # die Truppe bleibt mitten auf dem Weg
	var t := float(spiel._kampf_sek) - float(merk["t0"])
	var ab := b.position.distance_to(k.mitte(merk["zt"])) / float(Werte.ZELLE)
	if ab < 0.5:
		merk["durch"] = true   # er stand auf dem Feld der Truppe
	if typ == "hund":   # Pauls Regel: nur der Spawner-Hund kämpft (prüft zugleich Werte.ELITE_BOSS_KAEMPFT)
		if t >= 4.0:
			pruefe(not merk.has("durch") and is_instance_valid(e) and e.leben < 1.0e4, "%s: bleibt an der Truppe und kämpft (%.1f Felder vor ihr, Truppe %.0f)" % [typ, ab, e.leben if is_instance_valid(e) else -1.0])
			_naechster()
		return false
	var erwartet: float = (FELDER + 1) / float(merk["tempo"]) * 1.25 + PUFFER   # Weg mit Biegungen
	if merk.has("durch") and ab >= FELDER:
		pruefe(true, "%s: durch das Feld der Truppe und %d Felder weiter in %.1f s (erwartet ≤ %.1f s, Tempo %.2f)" % [typ, FELDER, t, erwartet, float(merk["tempo"])])
		_naechster()
	elif t > erwartet:
		pruefe(false, "%s: hängt fest – %.1f Felder von der Truppe nach %.1f s (durch: %s)" % [typ, ab, t, merk.has("durch")])
		_naechster()
	return false


func _ende() -> void:
	i_typ = TYPEN.size()
	print("TEST ELITEWELLEN BOSSE VORBEI %s (%d Fehler)" % ["OK" if fehler.is_empty() else "FEHL", fehler.size()])
	quit(1 if not fehler.is_empty() else 0)
