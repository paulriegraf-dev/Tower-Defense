class_name FigurPaul
extends FigurKit
## Vorgabe Paul: „so what“ – Paul als Figur im Normalmodus. Werte: Werte.FIGUR_PAUL. Kostet nur PAUL_FIGUR_PREIS.
## Paul kämpft – vorher hatte er keine Waffe und war „langweilig“.
##   Normalwaffe Münzschnipsen: schnipst Goldmünzen. Goldene Munition wirkt auch auf sie, jede Beförderung +15 %.
##   Passiv Kleingeld: besiegte Gegner lassen eine Münze liegen (paul.gd), Paul hebt sie im Vorbeigehen auf.
##   [Q] Tempo-Boost: Paul und seine Münzen sind eine Zeit lang deutlich schneller.
##   [E] Geldregen: Wolke über dem Ziel, aus der Münzen regnen.
##   [R] Reality Shift (Taste halten, danach einige Runden Pause): beide Checkpoints wieder eigen, kostet die Beute der Runde.
##   Meister-Karten (Werte.HELD_MEISTER["paul"]): Schmiergeld = Getroffene bleiben im Boost kurz bestochen stehen,
##   Koffer-Wurf = der Regen beginnt mit dem geworfenen Koffer. Aura „Kleingeld“ und die Aura-Karten: held_aura.gd.
##   Pauls Bauten (Laden) baut er selbst: er läuft zum Erdwall und baut dort (bau_auftrag, paul.gd).
## Bilder (assets/neu/anfuehrer/paul.png): Stehen, Laufen, Münzschnipsen, Schmiergeld, Koffer-Wurf, Reality Shift,
## Bücken (Münze aufheben, Bauen). Sprechblasen und fliegende Münzen laufen in echter Zeit (lesbar auch bei Tempo ×3).

const KOFFER_FARBE := Color("c87743")
const SHIFT_FARBE := Color("c21dc1")
const GOLD := [Color("7a5418"), Color("c9952e"), Color("ffd66b")]
const BUECKEN := 6                      # Zeile im Blatt: Bücken (Münze aufheben, bauen)
const BLASEN := ["$", "♪", "€", "♫", "$$"]

var blick := Vector2.RIGHT
var shift_rest := 0             # R: Runden, bis Reality Shift wieder bereit ist
var shift_genutzt: bool:        # älterer Name (paul.gd speichert ihn): gerade verbraucht?
	get:
		return shift_rest > 0
	set(neu):
		shift_rest = int(d["r"]["runden"]) if neu else 0
var gold_welle := 0             # „Goldene Runde“: in dieser Runde zählt die Beute mehrfach (0 = noch nicht genutzt)
var _jackpot := 0               # Münzen seit dem letzten Jackpot
var boost_rest := 0.0           # Q läuft noch so lange
var regen: Array = []           # E: [{"pos", "ruf", "rest", "takt", "bild": HeldFx}]
var _inflation := 1.0           # Meister „Inflation“: Faktor für den nächsten Regen der Runde
var _bestech_ab := {}           # Meister „Schmiergeld“: Gegner (instance_id) -> ab dieser Spielzeit wieder bestechlich
var _wurf_nr := 0
var leben_start := 0            # Leben zu Rundenbeginn (Meister „Zweite Chance“)
var _shift_bild := 0.0          # Glitch-Ring kurz sichtbar
var _muenzflug: Array = []      # [{"von", "nach", "start" (ms), "dauer" (ms)}] – nur Bild
var _koffer := {}               # fliegender Koffer {"von", "nach", "t", "dauer"} (Spielzeit, Treffer bei Ankunft)
var _koffer_bild_bis := 0       # ms: Münzregen nach dem Aufprall (nur Bild)
var _koffer_ort := Vector2.ZERO
var _blasen_bis := 0            # ms: Sprechblasen beim Bestechen
var _blasen_start := 0
var _anzeigen: Array = []       # „Kopf oder Zahl“: [{"p", "text", "gut", "start" (ms)}] – nur Bild
var _bestochen: Array = []      # Gegner (Bild: Geldschein über dem Kopf, solange betäubt)
var bau := {}                   # laufender Bauauftrag {"z": Vector2i, "art": String, "steh": Vector2, "t": Bauzeit}
var _oben: Node2D = null        # eigene Ebene über Gegnern und Effekten (Sprechblasen, fliegende Münzen, Koffer)


func _init(p_k: Kommandant, id: String) -> void:
	super(p_k, id)
	leben_start = int(spiel.leben)


func weiter(delta: float) -> void:
	super.weiter(delta)
	boost_rest = maxf(0.0, boost_rest - delta)
	for w: Dictionary in regen:
		_regen_weiter(w, delta)
	regen = regen.filter(func(w: Dictionary) -> bool: return float(w["rest"]) > 0.0)
	if _oben == null or not is_instance_valid(_oben):
		_oben = Node2D.new()
		_oben.z_index = 200   # über den Betäubungs-Sternen der Gegner
		_oben.visibility_layer = k.visibility_layer   # HD-Ansicht: dieselbe Zeichenschicht wie der Kommandant
		_oben.draw.connect(func() -> void: _zeichne_oben(_oben))
		k.add_child(_oben)
	_oben.visibility_layer = k.visibility_layer
	_oben.queue_redraw()
	_shift_bild = maxf(0.0, _shift_bild - delta)
	if not _koffer.is_empty():
		_koffer["t"] = float(_koffer["t"]) + delta
		if float(_koffer["t"]) >= float(_koffer["dauer"]):
			_koffer_landet()
	_bestochen = _bestochen.filter(func(g: Gegner) -> bool: return is_instance_valid(g) and not g._tot and g.betaeubt > 0.0)
	var p: PaulModus = spiel.get("paul")
	if p == null or k.gefallen:
		return
	if p.muenze_aufheben(k.position, float(d["kleingeld"]["greifen"]) * Werte.ZELLE):
		k._sprite.einmal(BUECKEN, 0.45)
	_bauen(delta, p)


## Münzschnipsen: Schaden sofort (Replay-sicher), die Münze fliegt nur als Bild hinterher.
func schuss(ziel: Gegner) -> void:
	var von := muendung()
	Ton.am_ort(spiel, "paul_schnipp", k.position, "tc-pistol")
	var jetzt := Time.get_ticks_msec()
	_muenzflug.append({"von": von, "nach": ziel.position + Vector2(0, -10), "start": jetzt, "dauer": int((160.0 + von.distance_to(ziel.position) * 0.5) / takt_faktor())})
	var schaden := float(d["schaden"]) * muenz_faktor()
	var kurs := perk("wechselkurs")
	if not kurs.is_empty():
		schaden *= 1.0 + minf(float(kurs["mehr"]), float(spiel.budget) / float(kurs["je"]))
	var wurf := perk("kopf_oder_zahl")
	if not wurf.is_empty():
		_wurf_nr += 1
		var gut := hash([_wurf_nr, int(spiel.welle)]) % 2 == 0   # fester Wurf: beim Nachspielen fällt die Münze gleich
		schaden *= float(wurf["gut"]) if gut else float(wurf["schlecht"])
		_anzeigen.append({"p": ziel.position, "text": tr("KOPF ×2") if gut else tr("Zahl ×½"), "gut": gut, "start": jetzt})
	if hat("schmiergeld") and boost_rest > 0.0:
		_besteche(ziel)
	var ort := ziel.position
	ziel.nimm_schaden(schaden)
	var jack := perk("jackpot")
	if not jack.is_empty():
		_jackpot += 1
		if _jackpot >= int(jack["jeder"]):
			_jackpot = 0
			_explodiere(ort, float(jack["radius"]) * Werte.ZELLE, schaden * float(jack["mal"]), jetzt)


## „Jackpot“: Die Münze platzt.
func _explodiere(ort: Vector2, radius: float, schaden: float, jetzt: int) -> void:
	HeldFx.zeige(spiel, "einschlag", ort, GOLD[2], 0.0, 1.5)
	HeldFx.zeige(spiel, "muenzen", ort, Color.WHITE, 0.0, 1.2)
	spiel.effekte.welle(ort, radius, GOLD[2], "staub", 0.4)
	Ton.am_ort(spiel, "paul_muenzregen", ort, "hit-boom")
	_anzeigen.append({"p": ort, "text": tr("JACKPOT"), "gut": true, "start": jetzt})
	_quelle_setzen("karte")
	spiel.flaechenschaden(ort, radius, schaden, GOLD[2])


## „Goldene Runde“ für die kommende Welle starten (Heldenmenü, Bauphase). Rückgabe: Meldung.
func starte_goldene_runde() -> String:
	if not hat("goldene_runde") or gold_welle > 0:
		return ""
	gold_welle = int(spiel.welle)
	notiere("gold", k.position)
	HeldFx.zeige(spiel, "muenzen", k.position, Color.WHITE, 0.0, 1.4)
	Ton.am_ort(spiel, "paul_muenzregen", k.position, "ui-achievement")
	return tr("Goldene Runde: In der nächsten Welle zählt die Beute dreifach.")


func goldene_runde() -> bool:
	return gold_welle > 0 and gold_welle == int(spiel.welle) and hat("goldene_runde")


## Meister „Schmiergeld“: wer im Boost getroffen wird, bleibt kurz stehen – je Gegner mit Pause, nie große oder Eliten.
func _besteche(g: Gegner) -> void:
	var p := perk("schmiergeld")
	if not stossbar(g) or float(_bestech_ab.get(g.get_instance_id(), -1.0)) > spiel._kampf_sek:
		return
	_bestech_ab[g.get_instance_id()] = spiel._kampf_sek + float(p["pause"])
	g.betaeubt = maxf(g.betaeubt, float(p["sek"]))
	_bestochen.append(g)


func takt_faktor() -> float:
	return float(d["q"]["mal"]) if boost_rest > 0.0 else 1.0


func tempo_faktor() -> float:
	return float(d["q"]["tempo"]) if boost_rest > 0.0 else 1.0


## Titel (jede Beförderung +15 %). Die Goldene Munition rechnet gegner.nimm_schaden für jeden Schaden ein, also nicht hier.
func muenz_faktor() -> float:
	var p: PaulModus = spiel.get("paul")
	return 1.0 if p == null else 1.0 + float(d["je_titel"]) * p.stufe


func waffe_frei() -> bool:
	return bau.is_empty()


## Im Kampf ohne Steuerung: zur nächsten Münze (Kommandant fragt das über ziel_selbst()).
func ziel_selbst() -> Vector2:
	var p: PaulModus = spiel.get("paul")
	return p.naechste_muenze(k.position, 5.0 * Werte.ZELLE) if p != null else Vector2.INF


## Richtung zum Bauplatz (Vector2.INF = kein Bauauftrag). Kommandant fragt das in jedem Schritt.
func eigene_richtung() -> Vector2:
	if bau.is_empty():
		return Vector2.INF
	var steh: Vector2 = bau["steh"]
	if k.position.distance_to(steh) <= 3.0:
		return Vector2.ZERO
	var hier := karte.zelle_bei(k.position)
	var dort := karte.zelle_bei(steh)
	var ziel := steh
	if hier != dort:
		var weg := karte.einheiten_weg(hier, dort)
		if weg.size() >= 2:
			ziel = karte.mitte(weg[1])
		elif weg.is_empty():
			return Vector2.ZERO
	return (ziel - k.position).normalized()


## Bauauftrag annehmen: Standplatz neben dem Erdwall suchen. "" = angenommen, sonst Grund.
func bau_auftrag(z: Vector2i, art: String) -> String:
	if k.gefallen:
		return tr("Paul ist gefallen – er baut ab der nächsten Runde wieder.")
	var beste := Vector2.INF
	var hier := karte.zelle_bei(k.position)
	for n: Vector2i in [z + Vector2i.LEFT, z + Vector2i.RIGHT, z + Vector2i.UP, z + Vector2i.DOWN]:
		if not karte.in_karte(n) or not karte.ist_begehbar(n):
			continue
		if n != hier and karte.einheiten_weg(hier, n).is_empty():
			continue
		var m := karte.mitte(n)
		if m.distance_to(k.position) < beste.distance_to(k.position):
			beste = m
	if beste == Vector2.INF:
		return tr("Paul kommt dort nicht heran (kein freies Feld daneben).")
	bau = {"z": z, "art": art, "steh": beste, "t": 0.0}
	return ""


func bau_abbrechen() -> void:
	if not bau.is_empty():
		bau = {}
		k._sprite.halte(-1)


func _bauen(delta: float, p: PaulModus) -> void:
	if bau.is_empty():
		return
	if spiel.phase != PaulModus.BAU:
		bau_abbrechen()
		return
	var steh: Vector2 = bau["steh"]
	if k.position.distance_to(steh) > 4.0:
		return
	if float(bau["t"]) == 0.0:
		k._sprite.flip_h = karte.mitte(bau["z"]).x < k.position.x
		k._sprite.halte(BUECKEN)
		Ton.am_ort(spiel, "paul_koffer_auf", k.position, "ui-klick")
	bau["t"] = float(bau["t"]) + delta
	if float(bau["t"]) >= float(d["bauzeit"]):
		var z: Vector2i = bau["z"]
		var art: String = bau["art"]
		bau = {}
		k._sprite.halte(-1)
		spiel.melde(p.bau_fertig(z, art), 3.0)


func braucht_ziel(t: String) -> Dictionary:
	return {"art": "kreis", "weite": float(d["e"]["weite"]), "radius": float(d["e"]["radius"])} if t == "e" else {}


func halten(t: String) -> float:
	return float(d["r"]["halten"]) if t == "r" else 0.0


func grund(t: String) -> String:
	match t:
		"q":
			if not spiel.im_kampf():
				return tr("Erst in der Welle.")
			if q_rest > 0.0:
				return tr("Tempo-Boost wieder in %d s.") % ceili(q_rest)
		"e":
			if e_rest > 0.0:
				return tr("Geldregen wieder in %d s.") % ceili(e_rest)
			if not spiel.im_kampf():
				return tr("Erst in der Welle.")
		"r":
			if shift_rest > 0:
				return tr_n("Reality Shift: wieder in %d Runde.", "Reality Shift: wieder in %d Runden.", shift_rest) % shift_rest
			if hat("zweite_chance"):
				if int(spiel.leben) >= leben_start:
					return tr("Reality Shift: In dieser Runde ging kein Leben verloren.")
			elif hat("umzug"):
				if not spiel.im_kampf() or spiel.gegner.is_empty():
					return tr("Erst in der Welle.")
			elif not true in karte.cp_feind:
				return tr("Reality Shift: Es ist kein Checkpoint verloren.")
	return ""


func wirke(t: String, punkt: Vector2) -> String:
	match t:
		"q":
			q_rest = float(d["q"]["abkling"])
			boost_rest = float(d["q"]["sek"])
			if hat("schmiergeld"):
				k._sprite.einmal_name("schmiergeld", float(d["faehigkeit_sek"][0]))
			else:
				k._sprite.einmal(Figur.Q, float(d["faehigkeit_sek"][0]))
			HeldFx.zeige(spiel, "funken", k.position, GOLD[2], 0.0, 1.2)
			Ton.am_ort(spiel, "paul_glitzer", k.position)
			if hat("schmiergeld"):
				_blasen_start = Time.get_ticks_msec()
				_blasen_bis = _blasen_start + 1800
			notiere(t, punkt)
			return ""
		"e":
			var e: Dictionary = d["e"]
			e_rest = float(e["abkling"])
			var ziel := k.position + (punkt - k.position).limit_length(float(e["weite"]) * Werte.ZELLE)
			k._sprite.flip_h = ziel.x < k.position.x
			if hat("kofferwurf"):
				k._sprite.einmal_name("koffer", float(d["faehigkeit_sek"][1]))
			else:
				k._sprite.einmal(Figur.E, float(d["faehigkeit_sek"][1]))
			Ton.am_ort(spiel, "paul_akten", k.position, "tc-heavy")
			if hat("kofferwurf"):
				_koffer = {"von": k.position + Vector2(0, -20), "nach": ziel, "t": 0.0, "dauer": float(e["ruf"])}
			regen.append({"pos": ziel, "ruf": float(e["ruf"]), "rest": float(e["sek"]), "takt": 0.0, "bild": null, "mal": _inflation})
			notiere(t, punkt)
			return ""
		"r":
			shift_rest = int(d["r"]["runden"])
			k._sprite.einmal(Figur.R, float(d["faehigkeit_sek"][2]))
			_shift_bild = 0.8
			spiel.effekte.wackeln = maxf(spiel.effekte.wackeln, 3.0)
			Ton.am_ort(spiel, "tc-arc", k.position)
			notiere(t, punkt)
			return _shift()
	return ""


## Reality Shift: je nach Meister-Karte Checkpoints, Leben oder die Gegner zurück. Kostet immer die Beute der Runde.
func _shift() -> String:
	if hat("zweite_chance"):
		var n := leben_start - int(spiel.leben)
		spiel.leben = leben_start
		spiel.beute = 0
		return tr_n("Zweite Chance: %d Leben zurück – die Beute der Runde ist weg.", "Zweite Chance: %d Leben zurück – die Beute der Runde ist weg.", n) % n
	if hat("umzug"):
		var felder := int(perk("umzug")["felder"])
		var n := 0
		for g: Gegner in spiel.gegner:
			if not is_instance_valid(g) or g._tot or g._auf_wall or karte.zelle_bei(g.position).x < Werte.ZONE_SPALTEN or karte.pfad.is_empty():
				continue
			var nah := 0
			for i in karte.pfad.size():
				if karte.mitte(karte.pfad[i]).distance_to(g.position) < karte.mitte(karte.pfad[nah]).distance_to(g.position):
					nah = i
			HeldFx.zeige(spiel, "funken", g.position, SHIFT_FARBE, 0.0, 0.8)
			g.position = karte.mitte(karte.pfad[maxi(0, nah - felder)])
			g.plane_neu()
			HeldFx.zeige(spiel, "funken", g.position, SHIFT_FARBE, 0.0, 0.8)
			n += 1
		spiel.beute = 0
		return tr_n("Umzug: %d Gegner zurückgesetzt – die Beute der Runde ist weg.", "Umzug: %d Gegner zurückgesetzt – die Beute der Runde ist weg.", n) % n
	var p: PaulModus = spiel.get("paul")
	return tr("Reality Shift: %d Checkpoints zurück – die Beute der Runde ist weg.") % (p.reality_shift() if p != null else 0)


# ------------------------------------------------------------ Geldregen

func _regen_weiter(w: Dictionary, delta: float) -> void:
	if not spiel.im_kampf():
		w["rest"] = 0.0
	elif float(w["ruf"]) > 0.0:
		w["ruf"] = float(w["ruf"]) - delta
		return
	if w["bild"] == null and float(w["rest"]) > 0.0:
		w["bild"] = HeldFx.zeige(spiel, "wolke", w["pos"], Color.WHITE, 100000.0, 1.0, 84.0)
		Ton.am_ort(spiel, "paul_muenzregen", w["pos"], "hit-boom")
	w["rest"] = float(w["rest"]) - delta
	if float(w["rest"]) <= 0.0:
		if is_instance_valid(w["bild"]):
			(w["bild"] as Node).queue_free()
		return
	if hat("kofferwurf"):   # die Wolke zieht dem vordersten Gegner nach
		var g: Gegner = spiel.gegner_in_reichweite(w["pos"], 4.0 * Werte.ZELLE, true, Karte.KEINE, "erste", false)
		if g != null:
			w["pos"] = (w["pos"] as Vector2).move_toward(g.position, float(perk("kofferwurf")["tempo"]) * Werte.ZELLE * delta)
	if is_instance_valid(w["bild"]):
		(w["bild"] as Node2D).position = w["pos"]
	w["takt"] = float(w["takt"]) - delta
	if float(w["takt"]) > 0.0:
		return
	w["takt"] = float(w["takt"]) + float(d["e"]["takt"])
	HeldFx.zeige(spiel, "muenzen", w["pos"])
	var mehr := perk("inflation")
	_quelle_setzen("e")
	spiel.schuss_herkunft = Vector2.INF   # von oben
	for g: Gegner in spiel.gegner.duplicate():
		if is_instance_valid(g) and not g._tot and not spiel._geschuetzt(g) and g.position.distance_to(w["pos"]) <= float(d["e"]["radius"]) * Werte.ZELLE:
			g.nimm_schaden(float(d["e"]["schaden"]) * muenz_faktor() * float(w["mal"]))
			if not mehr.is_empty():
				_inflation = minf(float(mehr["hoechst"]), _inflation + float(mehr["je"]))


## Meister „Koffer-Wurf“: der Koffer schlägt ein und eröffnet den Regen.
func _koffer_landet() -> void:
	var ziel: Vector2 = _koffer["nach"]
	_koffer = {}
	var radius := float(d["e"]["radius"]) * Werte.ZELLE
	_quelle_setzen("e")
	for g: Gegner in spiel.gegner.duplicate():
		if is_instance_valid(g) and not g._tot and g.position.distance_to(ziel) <= radius:
			g.nimm_schaden(float(perk("kofferwurf").get("schaden", 0.0)) * muenz_faktor())
	spiel.effekte.welle(ziel, radius, GOLD[2], "staub", 0.4)
	_koffer_ort = ziel
	_koffer_bild_bis = Time.get_ticks_msec() + 700


func tod_bild() -> void:
	HeldFx.zeige(spiel, "muenzen", k.position, Color.WHITE, 0.0, 0.9)
	Ton.am_ort(spiel, "paul_muenzen", k.position, "ui-klick")


func faellt() -> void:
	super.faellt()
	bau_abbrechen()
	_koffer = {}
	boost_rest = 0.0
	for w: Dictionary in regen:
		if is_instance_valid(w["bild"]):
			(w["bild"] as Node).queue_free()
	regen.clear()


func neue_runde() -> void:
	super.neue_runde()
	faellt()
	shift_rest = maxi(0, shift_rest - 1)
	_inflation = 1.0
	_bestech_ab.clear()
	leben_start = int(spiel.leben)


func steuer_text() -> String:
	return tr("Klick = hinlaufen, halten = führen · [Q] Tempo-Boost · [E] Geldregen · [R] halten = Reality Shift · [C] zu ihm springen · [8] Pauls Laden")


func zeichne(ci: CanvasItem) -> void:
	if _oben == null:
		_zeichne_oben(ci)   # ohne eigene Ebene (sollte nicht vorkommen): direkt am Kommandanten


## Alles Bewegte über allem anderen: Münzen, Koffer, Münzregen, Sprechblasen, Geldscheine, Bau-Ring, Reality Shift.
func _zeichne_oben(ci: CanvasItem) -> void:
	var jetzt := Time.get_ticks_msec()
	var font := ThemeDB.fallback_font
	# fliegende Münzen (Bild)
	var rest: Array = []
	for m: Dictionary in _muenzflug:
		var t := float(jetzt - int(m["start"])) / float(m["dauer"])
		if t >= 1.0:
			continue
		rest.append(m)
		var von: Vector2 = m["von"]
		var nach: Vector2 = m["nach"]
		var pos := von.lerp(nach, t) - Vector2(0, sin(t * PI) * 10.0) - k.position
		var b := absf(cos(t * 18.0)) * 2.0 + 0.6   # die Münze dreht sich
		ci.draw_rect(Rect2(pos - Vector2(b, 2), Vector2(b * 2.0, 4)), GOLD[1])
		ci.draw_rect(Rect2(pos - Vector2(b * 0.5, 1), Vector2(maxf(1.0, b), 2)), GOLD[2])
	_muenzflug = rest
	# Kopf oder Zahl über dem Getroffenen
	for a: Dictionary in _anzeigen:
		var t := float(jetzt - int(a["start"])) / 600.0
		if t < 1.0:
			var wo: Vector2 = (a["p"] as Vector2) - k.position + Vector2(-14, -40 - t * 14.0)
			ci.draw_string_outline(font, wo, str(a["text"]), HORIZONTAL_ALIGNMENT_LEFT, -1, 11, 4, Color(0, 0, 0, 1.0 - t))
			ci.draw_string(font, wo, str(a["text"]), HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(GOLD[2] if a["gut"] else Color("b8c0c6"), 1.0 - t * t))
	_anzeigen = _anzeigen.filter(func(a: Dictionary) -> bool: return jetzt - int(a["start"]) < 600)
	# Tempo-Boost: Goldstreifen hinter ihm
	if boost_rest > 0.0:
		var hinten := 1.0 if k._sprite.flip_h else -1.0
		for i in 4:
			var lauf := fmod(jetzt / 160.0 + i * 0.37, 1.0)
			ci.draw_rect(Rect2(Vector2(hinten * (12.0 + lauf * 20.0) - 5.0, -36 + i * 11), Vector2(10, 2)), Color(GOLD[2], 0.85 * (1.0 - lauf)))
	# fliegender Koffer (Spielzeit)
	if not _koffer.is_empty():
		var t := float(_koffer["t"]) / float(_koffer["dauer"])
		var von: Vector2 = _koffer["von"]
		var nach: Vector2 = _koffer["nach"]
		var pos := von.lerp(nach, t) - Vector2(0, sin(t * PI) * 26.0) - k.position
		ci.draw_set_transform(pos, t * TAU * 1.5, Vector2.ONE)
		ci.draw_rect(Rect2(-6, -4, 12, 8), Color("4a2a20"))
		ci.draw_rect(Rect2(-5, -3, 10, 6), KOFFER_FARBE)
		ci.draw_rect(Rect2(-2, -6, 4, 2), Color("4a2a20"))
		ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	# Münzregen nach dem Aufprall (Bild)
	if jetzt < _koffer_bild_bis:
		var t := 1.0 - float(_koffer_bild_bis - jetzt) / 700.0
		var mitte := _koffer_ort - k.position
		for i in 10:
			var w := TAU * float(i) / 10.0 + 0.3
			var r := 6.0 + t * 26.0
			var p := mitte + Vector2(cos(w), sin(w) * 0.6) * r - Vector2(0, sin(t * PI) * (14.0 + float(i % 3) * 5.0))
			ci.draw_rect(Rect2(p - Vector2(1.5, 1.5), Vector2(3, 3)), GOLD[2 if i % 2 == 0 else 1])
	# Sprechblasen beim Bestechen (echte Zeit)
	if jetzt < _blasen_bis:
		var alter := float(jetzt - _blasen_start) / 1000.0
		var seite := -1.0 if k._sprite.flip_h else 1.0
		var mund := Vector2(6.0 * seite, -52.0)
		for i in 4:
			var a := alter - float(i) * 0.35
			if a < 0.0 or a > 1.2:
				continue
			var p := mund + Vector2(-seite * (4.0 + float(i % 2) * 10.0) + sin(a * 9.0 + i) * 2.0, -a * 30.0)   # steigen nach oben, hinter Paul (nicht in die Bestochenen)
			var alpha := clampf(1.4 - a, 0.0, 1.0)
			var txt: String = BLASEN[i % BLASEN.size()]
			var breite := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x + 6.0
			var r := Rect2(p - Vector2(breite / 2.0, 7), Vector2(breite, 12))
			ci.draw_rect(r, Color(Color("f4ead2"), alpha))
			ci.draw_rect(r, Color(Color("2b1e33"), alpha), false, 1.0)
			ci.draw_string(font, p + Vector2(-breite / 2.0 + 3.0, 3), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(Color("2b1e33"), alpha))
		# Schimmer: unantastbar
		ci.draw_arc(Vector2(0, -22), 18.0 + sin(alter * 10.0) * 1.5, 0.0, TAU, 24, Color(GOLD[2], 0.55 * clampf(1.8 - alter, 0.0, 1.0)), 1.5)
	# Geldschein über bestochenen Gegnern
	for g: Gegner in _bestochen:
		var p := g.position - k.position + Vector2(0, -46 + sin(jetzt / 160.0) * 2.0)
		ci.draw_rect(Rect2(p - Vector2(6, 3), Vector2(12, 6)), Color("5b8a3a"))
		ci.draw_rect(Rect2(p - Vector2(5, 2), Vector2(10, 4)), Color("9ad06a"))
		ci.draw_rect(Rect2(p - Vector2(1, 1), Vector2(2, 2)), Color("2f4a1e"))
	# Bauen: Fortschrittsring über dem Erdwall, vorher ein Rahmen als Ziel
	if not bau.is_empty():
		var m: Vector2 = karte.mitte(bau["z"]) - k.position + Vector2(0, -18)
		if float(bau["t"]) > 0.0:
			var anteil := clampf(float(bau["t"]) / float(d["bauzeit"]), 0.0, 1.0)
			ci.draw_arc(m, 9.0, 0.0, TAU, 20, Color(0, 0, 0, 0.5), 3.0)
			ci.draw_arc(m, 9.0, -PI / 2.0, -PI / 2.0 + TAU * anteil, 20, GOLD[2], 3.0)
		else:
			m.y += sin(jetzt / 200.0) * 2.0
			ci.draw_rect(Rect2(m - Vector2(6, 6), Vector2(12, 12)), Color(GOLD[2], 0.8), false, 1.5)
	if _shift_bild > 0.0:
		var r := (0.8 - _shift_bild) * 90.0
		ci.draw_arc(Vector2(0, -14), r, 0.0, TAU, 32, Color(SHIFT_FARBE, _shift_bild), 3.0)
		ci.draw_arc(Vector2(2, -14), r * 0.8, 0.0, TAU, 32, Color(Color("70d0da"), _shift_bild * 0.7), 2.0)


func anzeige() -> Array:
	return [["Q", _sek(q_rest)], ["E", _sek(e_rest)], ["R", tr("%d R.") % shift_rest if shift_rest > 0 else ""]]


func ladung(t: String) -> float:
	return (1.0 - float(shift_rest) / float(d["r"]["runden"])) if t == "r" else super.ladung(t)
