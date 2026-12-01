extends SceneTree
## Prüft die wachsenden Wallformen, die Reaktionsregeln und die Paul-Linie.
##   1) Ausbaustufen W1, W2, W4, W6 (mit viel Geld, Runde 2/5/8/12): der Gegnerweg bleibt offen, Formtürme stehen
##   2) jede Reaktionsregel R1–R4 mit nachgestellter Lage: sie wirkt, schließt den Weg nie, baut keine Fabrik
##   3) echte Partie W6:K4, E1, Samen 4242, 10 Runden: Weg in R5 länger als in R2, mindestens eine Regel feuert, der Weg
##      ist nach keinem Einkauf zu; Kontrolle mit reaktiv=0
##   4) Determinismus E0 wie Teil A (werkzeuge/modelltest.gd)
##   5) protokoll_zu_bauweise auf P1 und 5 Runden nachspielen: mindestens 80 % der Züge gelingen
##
## Aufruf:
##   godot --headless --path . --fixed-fps 60 --audio-driver Dummy -s werkzeuge/reaktionstest.gd
## Teil 5 braucht Pauls Partie im Nachbarordner (nur gelesen).

const P1_PARTIE := "../tower-defense/partien/partie-20261128-175253.json"

var fehler := 0
var aufgaben: Array = []
var bot: BotApi


func _initialize() -> void:
	OS.set_environment("TD_MODELL", "")
	Labor.sperren()
	for w: String in ["W1", "W2", "W4", "W6"]:
		for v in 2:
			aufgaben.append(["stufen", w, v])
		aufgaben.append(["wechsel", w])
	aufgaben.append(["regeln"])


func _pruefe(ok: bool, text: String) -> void:
	print(("OK   " if ok else "FEHL ") + text)
	if not ok:
		fehler += 1


func _process(_delta: float) -> bool:
	if aufgaben.is_empty():
		_partien()
		print("TEST REAKTION %s (%d Fehler)" % ["OK" if fehler == 0 else "FEHLGESCHLAGEN", fehler])
		quit(0 if fehler == 0 else 1)
		return true
	if bot == null:
		bot = BotApi.neue_partie(root, "brakk", 4242)
		return false
	if not bot.bereit():
		return false
	var a: Array = aufgaben.pop_front()
	if a[0] == "stufen":
		_stufen(a[1], a[2])
	elif a[0] == "wechsel":
		_wechsel(a[1])
	else:
		_regeln()
	bot.spiel.queue_free()
	bot = null
	return false


static func _waelle(k: Karte) -> int:
	return k.feld.values().count(Karte.WALL)


# ------------------------------------------------------------------ 1) Ausbaustufen

func _stufen(w: String, variante: int) -> void:
	var s: Node = bot.spiel
	var wf: Dictionary = Bauweise.lade_json("wallformen.json")
	var bw := Bauweise.new(wf[w], {"regeln": [{"tu": "waelle"}], "rest": false}, variante, 0, "brakk", false, 4242)
	var teile: PackedStringArray = []
	var zu := 0
	var start := Wegbau.laenge(s.karte)
	for runde: int in [2, 5, 8, 12]:
		s.welle = runde
		s.budget = 100000
		bw.kaufe(bot)
		zu += Wegbau.durch_alle(s.karte)
		teile.append("R%d: %d Wälle, Weg %d" % [runde, _waelle(s.karte), Wegbau.laenge(s.karte)])
	var tuerme: Array = s.karte.turm_art.values()
	tuerme.sort()
	print("     %s Abwandlung %d, Weg am Anfang %d | %s | Türme %s, Panzer %d, ohne Platz %d" % [w, variante, start, " | ".join(teile), str(tuerme), s.karte.panzer.size(), bw.zaehler["nicht_baubar"]])
	_pruefe(zu == 0, "%s/%d: Gegnerweg nach jeder Stufe offen (alle Eingänge)" % [w, variante])
	_pruefe(bw._stufen_geplant.size() == 4 and _waelle(s.karte) > 0, "%s/%d: vier Stufen geplant, Wälle stehen" % [w, variante])
	_pruefe(Wegbau.laenge(s.karte) >= start, "%s/%d: Weg nicht kürzer als am Anfang" % [w, variante])
	if w == "W4":
		_pruefe(tuerme.size() >= 3, "%s/%d: mindestens drei Formtürme (%s)" % [w, variante, str(tuerme)])
	if w == "W2":
		_pruefe(s.karte.panzer.size() > 0, "%s/%d: Vorriegel gepanzert" % [w, variante])


## Bauen, während der Gegner Checkpoints hält (dann beginnt sein Weg dort): Auch nach jeder Rückeroberung und jedem
## neuen Verlust muss der Weg offen sein.
func _wechsel(w: String) -> void:
	var s: Node = bot.spiel
	var k: Karte = s.karte
	var wf: Dictionary = Bauweise.lade_json("wallformen.json")
	var bw := Bauweise.new(wf[w], {"regeln": [{"tu": "waelle"}], "rest": false}, 0, 0, "brakk", false, 4242)
	var lagen := {2: [false, false], 5: [true, false], 8: [true, true], 12: [true, false]}
	for runde: int in lagen:
		for i in k.cp_feind.size():
			k.cp_feind[i] = lagen[runde][i]
		k.aktualisiere_pfad()
		s.welle = runde
		s.budget = 100000
		bw.kaufe(bot)
	var zu: PackedStringArray = []
	for lage: Array in [[false, false], [true, false], [false, true], [true, true]]:
		for i in k.cp_feind.size():
			k.cp_feind[i] = lage[i]
		k.aktualisiere_pfad()
		var n := Wegbau.durch(k, k.pfad)
		if n > 0:
			zu.append("%s: %d" % [str(lage), n])
	_pruefe(zu.is_empty() and _waelle(k) > 0, "%s mit wechselnden Checkpoints gebaut (%d Wälle): Weg in jeder Lage offen%s" % [w, _waelle(k), "" if zu.is_empty() else " – zu bei " + ", ".join(zu)])


# ------------------------------------------------------------------ 2) Reaktionsregeln

func _regeln() -> void:
	var s: Node = bot.spiel
	var k: Karte = s.karte
	var rk := Reaktionen.new()
	s.welle = 6
	s.budget = 100000
	var wf: Dictionary = Bauweise.lade_json("wallformen.json")
	var bw := Bauweise.new(wf["W6"], {"regeln": [{"tu": "fabrik", "max": 3}, {"tu": "waelle"}, {"tu": "stellung", "max": 3}], "rest": false}, 0, 0, "brakk", false, 4242)
	bw.kaufe(bot)
	var fabriken: int = s.fabriken.size()
	var b := bot.beobachter
	# nichts verloren -> nichts tun
	var vorher := _waelle(k)
	rk.fuehre_aus(bot, "leck", 0)
	rk.fuehre_aus(bot, "fabrik_bedraengt", 0)
	_pruefe(_waelle(k) == vorher and rk.zaehler["leck"] == 0, "Ohne Verlust bauen R1 und R3 nichts")
	# R1: Leben verloren
	var weg := Wegbau.laenge(k)
	b.leben_verloren = 2
	rk.fuehre_aus(bot, "leck", 0)
	var neu := _waelle(k) - vorher
	_pruefe(rk.zaehler["leck"] == 1 and neu >= 1 and neu <= 4 and Wegbau.laenge(k) > weg and Wegbau.durch_alle(k) == 0, "R1 (Leben): %d Wälle, Weg %d → %d, offen" % [neu, weg, Wegbau.laenge(k)])
	# R1: nur ein Checkpoint verloren
	b.leben_verloren = 0
	var cps: Array[int] = [0]
	b.cp_verloren = cps
	weg = Wegbau.laenge(k)
	vorher = _waelle(k)
	rk.fuehre_aus(bot, "leck", 0)
	_pruefe(_waelle(k) >= vorher and Wegbau.durch_alle(k) == 0, "R1 (Checkpoint): %d Wälle dazu, Weg %d → %d, offen" % [_waelle(k) - vorher, weg, Wegbau.laenge(k)])
	var leer: Array[int] = []
	b.cp_verloren = leer
	# R2: Panzer, mit wenig Geld Vorriegel – dazu erst zwei Riegel, damit es eine Schwachstelle gibt
	var riegel := Bauweise.new(wf["W2"], {"regeln": [{"tu": "waelle"}], "rest": false}, 0, 0, "brakk", false, 4242)
	s.welle = 5
	riegel.kaufe(bot)
	s.welle = Werte.SPRENGER_AB_WELLE
	var panzer := k.panzer.size()
	rk.fuehre_aus(bot, "sprenger", 0)
	if k.schwachstelle() != Karte.KEINE or k.panzer.size() > panzer:
		_pruefe(k.panzer.size() == panzer + 1 and rk.zaehler["sprenger"] == 1, "R2: Panzer auf die Schwachstelle")
		vorher = _waelle(k)
		var gefeuert: int = rk.zaehler["sprenger"]
		s.budget = Werte.KOSTEN_PANZER - 1
		s.freie_waelle = 0
		rk.fuehre_aus(bot, "sprenger", 0)
		_pruefe(k.panzer.size() == panzer + 1 and Wegbau.durch_alle(k) == 0, "R2 ohne Panzergeld: Vorriegel aus %d Wällen (gefeuert: %s)" % [_waelle(k) - vorher, str(rk.zaehler["sprenger"] > gefeuert)])
		s.budget = 100000
	else:
		_pruefe(false, "R2: trotz Riegel keine Schwachstelle – die Regel ist ungeprüft")
	s.welle = 2
	var n: int = rk.zaehler["sprenger"]
	rk.fuehre_aus(bot, "sprenger", 0)
	_pruefe(rk.zaehler["sprenger"] == n, "R2 schweigt in Runden ohne Sprenger")
	# R4: je erstem Auftritt
	s.budget = 100000
	for typ: String in Reaktionen.BESONDERE:
		var nr := Reaktionen.erste_runde_mit(typ)
		s.welle = nr
		var z0: int = rk.zaehler["konter"]
		var p0 := k.panzer.size()
		rk.fuehre_aus(bot, "konter", 0)
		print("     R4 %s (erster Auftritt R%d): %s" % [typ, nr, rk.phase.back() if rk.zaehler["konter"] > z0 else "nichts zu tun"])
		match typ:
			"schild":
				_pruefe(rk.flanken_stellungen == 2, "R4 Schild: zwei Flanken-Stellungen vorgemerkt")
			"schwarm":
				_pruefe(rk.wunsch_truppen.has("plasmawerfer"), "R4 Schwarm: nächste Fabrik Plasmawerfer")
			"rauch":
				var stufe2: bool = s.fabriken.keys().any(func(z: Vector2i) -> bool: return str(s.fabriken[z]["typ"]) == "scharfschuetze" and int(s.fabriken[z].get("stufe", 0)) >= 2)
				_pruefe(stufe2 or rk.wunsch_truppen.has("scharfschuetze"), "R4 Rauch: Scharfschützen auf Stufe 2 oder als nächste Fabrik")
			"belagerung":
				_pruefe(k.panzer.size() > p0, "R4 Belagerung: %d Wall/Wälle gepanzert" % (k.panzer.size() - p0))
	# R3: Fabrik getroffen
	s.welle = 7
	var f: Vector2i = s.fabriken.keys()[0]
	b.fabriken_getroffen = {f: {"schaden": 0.6, "sphaere": Karte.KEINE}}
	rk.wunsch_truppen = []
	var z3: int = rk.zaehler["fabrik_bedraengt"]
	rk.fuehre_aus(bot, "fabrik_bedraengt", 0)
	_pruefe(rk.zaehler["fabrik_bedraengt"] == z3 + 1 and Wegbau.durch_alle(k) == 0, "R3: %s" % (rk.phase.back() if not rk.phase.is_empty() else "nichts"))
	var r := Wegbau.route(k)
	b.fabriken_getroffen = {f: {"schaden": 1.0, "sphaere": r[Wegbau.index_bei(r, f)]}}
	rk.fuehre_aus(bot, "fabrik_bedraengt", 0)
	rk.fuehre_aus(bot, "fabrik_bedraengt", 0)
	print("     R3 mit Sphäre auf dem Weg: %s" % (rk.phase.back() if not rk.phase.is_empty() else "nichts"))
	_pruefe(Wegbau.durch_alle(k) == 0, "R3: Gegnerweg weiter offen")
	_pruefe(s.fabriken.size() == fabriken, "Keine Regel hat eine Fabrik gebaut oder ersetzt")


# ------------------------------------------------------------------ 3–5) echte Partien in eigenen Prozessen

func _godot(args: Array) -> Array:
	var ausgabe: Array = []
	var kopf := ["--headless", "--path", ProjectSettings.globalize_path("res://"), "--fixed-fps", "60", "--audio-driver", "Dummy", "-s"]
	var code := OS.execute(OS.get_executable_path(), kopf + args, ausgabe, true)
	return [code, "\n".join(PackedStringArray(ausgabe))]


func _spiele(name: String, rest: Array) -> Dictionary:
	var ziel := OS.get_user_data_dir().path_join("reaktionstest_%s.jsonl" % name)
	DirAccess.remove_absolute(ziel)
	var e := _godot(["werkzeuge/labor.gd", "--", "spiele", ziel] + rest)
	if not FileAccess.file_exists(ziel):
		_pruefe(false, "Partie %s lieferte nichts:\n%s" % [name, e[1]])
		return {}
	var p: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(ziel).split("\n", false)[0])
	DirAccess.remove_absolute(ziel)
	return p


func _partien() -> void:
	# 3) wachsen und reagieren
	print("--- W6:K4, E1, Samen 4242, 10 Runden")
	var p := _spiele("w6k4", ["4242", "1", "brakk", "W6:K4", "runden=10", "modelle=E1"])
	if not p.is_empty():
		var weg := {}
		var zu := 0
		for r: Dictionary in p["runden"]:
			var nr := int(r["runde"])
			weg[nr] = int(r["bau"]["weg_voll"])
			zu += int(r["bau"]["durch_waelle"])
			print("     R%d: Weg %d, Wälle %d, Leben %d → %d%s" % [nr, weg[nr], int(r["bau"]["waelle"]), int(r["leben_vorher"]), int(r["leben_nachher"]), ("  | " + "; ".join(PackedStringArray(r["reaktionen"]))) if r.has("reaktionen") else ""])
		_pruefe(weg.has(5) and weg[5] > weg[2], "Weg wächst: R2 %d → R5 %d" % [weg.get(2, 0), weg.get(5, 0)])
		var gefeuert := 0
		for n: String in p.get("reaktionen", {}):
			gefeuert += int(p["reaktionen"][n])
		_pruefe(gefeuert >= 1, "Mindestens eine Regel hat gefeuert: %s" % JSON.stringify(p.get("reaktionen", {})))
		_pruefe(zu == 0, "Gegnerweg nach keinem Einkauf geschlossen")
	var q := _spiele("kontrolle", ["4242", "1", "brakk", "W6:K4", "runden=10", "modelle=E1", "reaktiv=0"])
	if not q.is_empty():
		_pruefe(not q.has("reaktionen") and q.get("reaktiv") == false and (q["runden"] as Array).all(func(r: Dictionary) -> bool: return not r.has("reaktionen")), "reaktiv=0: keine Regel feuert")
	# 4) Determinismus wie Teil A
	print("--- Determinismus (modelltest)")
	var m := _godot(["werkzeuge/modelltest.gd"])
	for zeile: String in str(m[1]).split("\n"):
		if "Ergebnis-Zeile" in zeile or "TEST MODELL" in zeile or zeile.begins_with("FEHL"):
			print("     ", zeile.strip_edges())
	_pruefe(m[0] == 0, "modelltest grün (E0 wie vor Teil A)")
	# 5) Paul-Linie
	print("--- P1 umwandeln und 5 Runden nachspielen")
	var u := _godot(["werkzeuge/protokoll_zu_bauweise.gd", "--", P1_PARTIE, "P1"])
	_pruefe(u[0] == 0 and not Nachspiel.lade("P1").is_empty(), "protokoll_zu_bauweise auf P1")
	if Nachspiel.lade("P1").is_empty():
		return
	for modell: String in ["E0", "E2"]:
		var n := _spiele("p1", ["1", "1", "brakk", "P1", "runden=5", "modelle=" + modell])
		if n.is_empty():
			continue
		var gesamt := int(n["aktionen"]["gesamt"])
		var gut := int(n["aktionen"]["gelungen"])
		var quote := 100.0 * gut / maxi(gesamt, 1)
		var text := "P1 mit %s, 5 Runden: %d von %d Zügen gelungen (%.0f %%), nicht_moeglich %d" % [modell, gut, gesamt, quote, int(n["nicht_moeglich"])]
		if modell == "E0":
			_pruefe(quote >= 80.0 and gesamt > 0, text)
			var alt: Array = Nachspiel.lade("P1")["runden"]
			var gleich := true
			for r: Dictionary in n["runden"]:
				var a: Dictionary = alt[int(r["runde"]) - 1]["aufgezeichnet"]
				gleich = gleich and int(r["leben_nachher"]) == int(a["leben"]) and int(r["geld_ende"]) == int(a["budget_nachher"])
			_pruefe(gleich, "P1 mit E0: Leben und Geld je Runde wie in Pauls Aufzeichnung")
		else:
			print("     ", text)
		for g: Dictionary in n.get("gescheitert", []):
			print("       gescheitert R%d: %s – %s" % [int(g["runde"]), g["zug"], g["grund"]])
