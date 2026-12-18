extends SceneTree
## Truppen holen verlorene Checkpoints zurück, auch wenn ein Held näher steht (main.gd darf_checkpoint_holen).
## Normalmodus auf PaulLand, Welle läuft ohne Gegner (Nachspiel). Fälle je Aufruf:
##   held  – der Held steht neben dem Checkpoint, die Truppe weiter weg: die Truppe geht hin und holt ihn zurück
##   zwei  – zwei verlorene Checkpoints, Held daneben, zwei Truppen: jede holt einen
##   weg   – die zugeteilte Truppe kommt nicht mehr hin (eingesperrt): eine andere bekommt den Checkpoint
##   ohne  – ohne Held wie bisher
##   godot --headless --path . --fixed-fps 60 -s werkzeuge/cpheldtest.gd -- <brakk|paul|sonde7|irrtuermer|ohne>
## Am Ende „TEST CPHELD OK“ oder die Fehler.

const KOMMANDANT := Karte.KOMMANDANT
const FRIST_SEK := 14.0   # Bilder/60; das Nachspiel (Werte.NACHSPIEL_MAX) zählt Spielzeit und reicht so lange

var spiel: Node
var held := "brakk"
var faelle: Array[String] = []
var fall := -1
var phase := ""
var bilder := 0
var truppen: Array = []
var cps: Array[int] = []
var merk := {}
var fehler: Array[String] = []
var warte := 8


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	held = a[0] if a.size() > 0 else "brakk"
	BrakkTutorial.erzwingen = false
	(load("res://scripts/main.gd") as GDScript).set("naechster_start", "normal")
	OS.set_environment("TD_KARTE_NAME", "paulland")
	Werte.setze_anfuehrer("brakk" if held == "ohne" else held)
	Werte.herausforderung = ""
	Zufall.gewuenscht = 4242
	faelle.assign(["ohne"] if held == "ohne" else ["held", "zwei", "weg"])
	spiel = load("res://main.tscn").instantiate()
	root.add_child(spiel)


func pruefe(ok: bool, text: String) -> void:
	print("%s %s" % ["OK  " if ok else "FEHL", text])
	if not ok:
		fehler.append(text)


func ende() -> void:
	print("TEST CPHELD OK (%s)" % held if fehler.is_empty() else "TEST CPHELD FEHLER (%s): %s" % [held, ", ".join(fehler)])
	quit(0 if fehler.is_empty() else 1)


func _process(_d: float) -> bool:
	if warte > 0:
		warte -= 1
		return false
	match phase:
		"":
			_naechster()
		"laeuft":
			_laeuft()
	return false


func karte() -> Karte:
	return spiel.karte


## Bodenfeld mit Fußweg zum Checkpoint; `abstand` = Felder des Wegs mit Start und Ziel (2 = direkt daneben).
func _feld_im_abstand(cp: Vector2i, abstand: int, ausser: Array) -> Vector2i:
	for dx in range(-abstand - 2, abstand + 3):
		for dy in range(-abstand - 2, abstand + 3):
			var z := cp + Vector2i(dx, dy)
			if z == cp or ausser.has(z) or not karte().ist_frei(z) or karte().checkpoints.has(z):
				continue
			var w := karte().einheiten_weg(z, cp).size()
			if w == abstand:
				return z
	return Karte.KEINE


func _truppe(z: Vector2i) -> Einheit:
	var e := Einheit.new()
	spiel.figuren.add_child(e)
	e.start(spiel, karte(), "technogunner", z, 1)
	e.position = karte().mitte(z)
	e._punkte.clear()
	e.zustand = Einheit.Zustand.BODEN
	e.leben = 1e6
	spiel.einheiten.append(e)
	return e


func _naechster() -> void:
	fall += 1
	if fall >= faelle.size():
		ende()
		return
	# aufräumen: Truppen, Checkpoints, Gegner
	for x: Variant in spiel.einheiten.duplicate():
		if x is Einheit and not x is Kommandant:
			spiel.einheiten.erase(x)
			(x as Node).queue_free()
	for i in karte().checkpoints.size():
		karte().cp_feind[i] = false
		karte().cp_fortschritt[i] = 0.0
	(spiel.get("_cp_einnehmer") as Dictionary).clear()
	truppen.clear()
	cps.clear()
	merk.clear()
	var art := faelle[fall]
	cps.append(0)
	if art == "zwei":
		cps.append(1 if karte().checkpoints.size() > 1 else 0)
	# Held kaufen (einmal), neben den ersten Checkpoint stellen
	var cp0: Vector2i = karte().checkpoints[cps[0]]
	var k: Kommandant = spiel.kommandant
	if art != "ohne":
		if k == null:
			spiel.budget = 5000
			var z := _feld_im_abstand(cp0, 4, [])
			pruefe(spiel.baue(z, KOMMANDANT, true) and spiel.kommandant != null, "Held %s gekauft" % held)
			k = spiel.kommandant
		merk["held_feld"] = _feld_im_abstand(cp0, 2, [])   # Weg zählt Start und Ziel: direkt daneben
	var belegt: Array = [merk.get("held_feld", Karte.KEINE)]
	for i in cps.size():
		var cp: Vector2i = karte().checkpoints[cps[i]]
		var z := _feld_im_abstand(cp, 5, belegt)
		belegt.append(z)
		truppen.append(_truppe(z))
	if art == "weg":
		# zweite Truppe etwas weiter weg; die erste wird nach der Zuteilung eingesperrt
		var z2 := _feld_im_abstand(cp0, 7, belegt)
		truppen.append(_truppe(z2))
	# Welle läuft ohne Gegner: Nachspiel für den Checkpoint
	spiel.starte_welle(true)
	(spiel.get("_schlange") as Array).clear()
	for g: Variant in spiel.gegner.duplicate():
		spiel.gegner_entfernt(g)
	if art != "ohne":   # erst nach dem Wellenstart: der stellt den Helden an seinen Platz
		k.position = karte().mitte(merk["held_feld"])
		k.leben = 1e6
	karte().cp_aktiv = true   # Checkpoints gelten erst ab Werte.CHECKPOINTS_AB_WELLE
	for i in cps:
		karte().cp_feind[i] = true
	bilder = 0
	phase = "laeuft"
	print("Fall %s: Held %s, Checkpoints %s, Truppen %s" % [art, held, cps, truppen.map(func(e: Einheit) -> Vector2i: return karte().zelle_bei(e.position))])


func _laeuft() -> void:
	bilder += 1
	var art := faelle[fall]
	var amt: Dictionary = spiel.get("_cp_einnehmer")
	for i: int in amt:
		var e: Variant = amt[i]
		if is_instance_valid(e) and e is Kommandant and karte().cp_feind[i]:
			merk["held_amt"] = true
	if art == "zwei" and cps.size() > 1:
		var a0: Variant = amt.get(cps[0])
		var a1: Variant = amt.get(cps[1])
		if is_instance_valid(a0) and is_instance_valid(a1) and a0 != a1:
			merk["je_eine"] = true
	if art == "weg" and bilder == 30 and not merk.has("gesperrt"):
		merk["gesperrt"] = true
		var a: Variant = amt.get(cps[0])
		pruefe(is_instance_valid(a) and a == truppen[0], "zuerst ist die nächste Truppe zugeteilt")
		# eingesperrt: auf ein Feld ohne Fußweg zum Checkpoint setzen
		var cp0: Vector2i = karte().checkpoints[cps[0]]
		for x in range(Werte.SPALTEN):
			for y in range(Werte.ZEILEN):
				var z := Vector2i(x, y)
				if not karte().ist_frei(z) and karte().einheiten_weg(z, cp0).is_empty():
					truppen[0].position = karte().mitte(z)
					truppen[0].set_physics_process(false)
					truppen[0].set_process(false)
					merk["zelle"] = z
					break
			if merk.has("zelle"):
				break
		if not merk.has("zelle"):   # kein eingeschlossenes Feld auf der Karte: knapp außerhalb, dort gibt es auch keinen Weg
			var z := Vector2i(-2, -2)
			truppen[0].position = karte().mitte(z)
			truppen[0].set_physics_process(false)
			truppen[0].set_process(false)
			merk["zelle"] = z
	var offen := 0
	for i in cps:
		if karte().cp_feind[i]:
			offen += 1
	if offen == 0 or bilder > int(FRIST_SEK * 60.0):
		pruefe(offen == 0, "%s: alle verlorenen Checkpoints zurückgeholt (%d offen nach %.1f s)" % [art, offen, bilder / 60.0])
		pruefe(not merk.has("held_amt"), "%s: der Held war nie als Einnehmer eingeteilt" % art)
		if art == "zwei" and cps[0] != cps[1]:
			pruefe(merk.has("je_eine"), "zwei: jeder Checkpoint hatte seine eigene Truppe")
		if art == "weg":
			pruefe(merk.has("zelle"), "weg: Truppe eingesperrt (Feld %s)" % str(merk.get("zelle", "-")))
		phase = ""
		warte = 5
