extends SceneTree
## Der Auftritt eines Bosses als Szene (befehl24_bossauftritt.gd), in der Bossarena mit „Auftritt: an“:
##
##   godot --headless --path . --fixed-fps 60 -s werkzeuge/b24_bossauftritttest.gd -- scharf|gunner|plasma|sonde
##
## Prüft je Boss: erst Räumen, Wälle, Kuppel, dann die Szene; ihre Teile in der Reihenfolge; Brakk unverwundbar, am
## festen Punkt und ohne Steuerung; die Uhr steht; kein Angriff vor dem Ende; die Kamera geht hinaus und kommt in
## Brakks Sicht zurück; der Boss steht am Ende auf dem Boden im Platz. Danach dieselbe Szene noch einmal: überspringbar.

const ARTEN := {"scharf": "scharfschuetze", "gunner": "technogunner", "plasma": "plasmawerfer", "sonde": "sonde"}

var spiel: Node
var o: Order24
var h: NemesisHerausforderer
var art := "gunner"
var schritt := 0
var warte := 10
var fehler: Array[String] = []
var geprueft := 0
var zeit_vorher := 0.0
var leben_vorher := 0.0
var weit := 0.0                  # so weit war die Kamera höchstens von Brakk weg
var hoch := 0.0
var bilder := 0
var ende_um := 0.0
var kamera_ende := INF


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		art = str(args[0])
	Profil.setze_einstellung("boss_auftritte", {})
	OS.set_environment("TD_KARTE_NAME", Werte.ORDER24_KARTE_NAME)
	Werte.lade_karte(Werte.ORDER24_KARTE_NAME)
	BrakkBossarena.laeuft = true
	BrakkBossarena.wahl = {"boss": str(ARTEN[art]), "stufe": 6, "ringe": "standard", "frei": [["laser", 1], ["markierung", 1], ["feuerteam", 1]],
		"ladungen": 2, "phase2": false, "klon": false, "auftritt": true}
	(load("res://scripts/main.gd") as GDScript).set("naechster_start", "normal")
	spiel = load("res://main.tscn").instantiate()
	root.add_child(spiel)


func pruefe(ok: bool, text: String) -> void:
	geprueft += 1
	print("%s %s" % ["OK  " if ok else "FEHL", text])
	if not ok:
		fehler.append(text)


func _fertig() -> bool:
	if geprueft < 17:
		fehler.append("nur %d von 17 Prüfungen gelaufen" % geprueft)
	print("TEST BOSSAUFTRITT %s %s" % [art, "OK (%d Prüfungen)" % geprueft if fehler.is_empty() else "FEHLER: " + "; ".join(PackedStringArray(fehler))])
	quit(0 if fehler.is_empty() else 1)
	return true


func _abstand_kamera() -> float:
	return spiel.hd.kamera.global_position.distance_to(spiel.ego._fuss3d()) if spiel.hd != null and spiel.ego != null else 0.0


func _process(_delta: float) -> bool:
	if warte > 0:
		warte -= 1
		return false
	o = spiel.order24
	if o == null:
		return false
	h = o.herausforderer
	var k: Kommandant = spiel.kommandant
	if h == null or k == null:
		return false
	var kp := h.kampfplatz
	bilder += 1
	if bilder > 60 * 120:
		pruefe(false, "Schritt %d hängt (Zustand %s, Platz %s, Licht %.2f)" % [schritt, h.zustand, kp.zustand, kp.licht])
		return _fertig()
	match schritt:
		0:
			if h.auftritt.laeuft():
				var reihe := kp.protokoll.map(func(x: Dictionary) -> String: return str(x["was"]))
				print("     Platz: ", reihe)
				pruefe(kp.zu() and kp._plan.is_empty() and kp.kuppel.da() and is_equal_approx(kp.kuppel.stand, 1.0), "erst Wälle und Kuppel, dann die Szene")
				pruefe(not h.auftritt.ueberspringbar, "das erste Mal nicht überspringbar")
				pruefe(kp.innen_px(k.position) and kp.innen_px(h.auftritt._steht) and k.position.y > kp.karte.mitte(kp.mitte).y, "Brakk im Süden, Boss gegenüber")
				pruefe(o.sperrt_steuerung() and o.szene_laeuft() and not h.einzug.is_empty(), "Steuerung gesperrt")
				var p: Dictionary = {"bilanz": {"er": 2, "brakk": 1}}
				pruefe(BefehlBossauftritt.spruch_fuer(p, "technogunner") != "" and h.auftritt.spruch != "", "Spruch: %s" % h.auftritt.spruch)
				zeit_vorher = o.zeit
				leben_vorher = k.leben
				schritt = 1
		1:
			weit = maxf(weit, _abstand_kamera())
			if h.einheit != null and is_instance_valid(h.einheit):
				hoch = maxf(hoch, float(h.einheit.get_meta("hebt_ab", 0.0)))
			if h.auftritt.laeuft():
				k.nimm_schaden(50.0)
				h.auftritt.ueberspringen()   # darf beim ersten Mal nichts tun
				return false
			var l := h.auftritt.protokoll
			var namen := l.map(func(x: Dictionary) -> String: return str(x["was"]))
			var soll := ["beginn", "landung", "spruch", "kampf", "ende"]
			if art == "plasma":
				soll.insert(1, "gesprengt")
			pruefe(namen == soll, "Reihenfolge: %s" % str(namen))
			pruefe(float(l.back()["t"]) >= 7.0 and float(l.back()["t"]) <= 9.0, "volle Länge %.1f s" % float(l.back()["t"]))
			pruefe(is_equal_approx(k.leben, leben_vorher), "Brakk unverwundbar (%.0f → %.0f)" % [leben_vorher, k.leben])
			pruefe(o.zeit - zeit_vorher < 0.2 and h.angriffe_je_art.is_empty() and h.angriff.is_empty(), "Uhr steht, kein Angriff vor dem Ende (%.2f s)" % (o.zeit - zeit_vorher))
			pruefe(weit > 2.0, "Kamera war %.1f Felder weg" % weit)
			pruefe(hoch > 0.5 or art == "plasma", "er kam von oben (%.1f)" % hoch)
			pruefe(h.zustand == "duell" and h.einzug.is_empty() and kp.innen_px(h.einheit.position) and not o.sperrt_steuerung(), "Kampf beginnt, er steht im Platz")
			pruefe(not h.einheit.has_meta("grund_bezug") or art == "sonde", "Höhenbezug zurückgesetzt")
			ende_um = o.zeit
			schritt = 2
		2:
			k.leben = k.max_leben
			if o.zeit - ende_um < 0.5:
				return false
			kamera_ende = _abstand_kamera()
			pruefe(kamera_ende < weit * 0.9 or kamera_ende < 3.5, "Kamera zurück bei Brakk (%.1f Felder)" % kamera_ende)
			pruefe(h.auftritt._gesehen() == 1 and (Profil.einstellung("boss_auftritte", {}) as Dictionary).is_empty(), "in der Arena nur für die Sitzung gezählt")
			# noch einmal: jetzt überspringbar
			h.einzug = {"teil": "szene"}
			h.auftritt.beginnen(str(ARTEN[art]), h.einheit.position)
			pruefe(h.auftritt.ueberspringbar, "das zweite Mal überspringbar")
			ende_um = 0.0
			schritt = 3
		3:
			if h.auftritt.laeuft():
				ende_um += 1.0 / 60.0
				if ende_um > 1.0 and not h.auftritt.protokoll.any(func(x: Dictionary) -> bool: return x["was"] == "uebersprungen"):
					h.auftritt.ueberspringen()
				return false
			pruefe(ende_um < 3.0 and h.einzug.is_empty() and kp.innen_px(h.einheit.position) and h.auftritt._fenster == null, "übersprungen: nach %.1f s Kampf" % ende_um)
			return _fertig()
	return false
