class_name FigurPaul
extends FigurKit
## 8.12. (Paul, „so what“): Paul als Figur im Normalmodus. Werte: Werte.FIGUR_PAUL. Kostet nur PAUL_FIGUR_PREIS.
## 9.12. (Paul): Paul kämpft – vorher hatte er keine Waffe und war „langweilig“.
##   Normalwaffe Münzschnipsen: schnipst Goldmünzen. Goldene Munition wirkt auch auf sie, jede Beförderung +15 %.
##   Passiv Kleingeld: besiegte Gegner lassen eine Münze liegen (paul.gd), Paul hebt sie im Vorbeigehen auf.
##   [Q] Schmiergeld: Gegner im Umkreis werden bestochen und bleiben stehen (keine Eliten, keine Großen). Kostet einen
##       kleinen Teil des Kontos. Paul redet dabei (Sprechblasen) und ist kurz unverwundbar.
##   [E] Koffer-Wurf: wirft den Koffer auf die Maus; er platzt in einen Münzregen (Schaden im Umkreis, Kleingeld).
##   [R] Reality Shift (einmal je Partie): Fingerschnippen – beide Checkpoints wieder eigen, kostet die Beute der Runde.
##   Pauls Bauten (Laden) baut er selbst: er läuft zum Erdwall und baut dort (bau_auftrag, paul.gd).
## Bilder (assets/neu/anfuehrer/paul.png): Stehen, Laufen, Münzschnipsen, Schmiergeld, Koffer-Wurf, Reality Shift,
## Bücken (Münze aufheben, Bauen). Sprechblasen und fliegende Münzen laufen in echter Zeit (lesbar auch bei Tempo ×3).

const KOFFER_FARBE := Color("c87743")
const SHIFT_FARBE := Color("c21dc1")
const GOLD := [Color("7a5418"), Color("c9952e"), Color("ffd66b")]
const BUECKEN := 6                      # Zeile im Blatt: Bücken (Münze aufheben, bauen)
const BLASEN := ["$", "♪", "€", "♫", "$$"]

var blick := Vector2.RIGHT
var shift_genutzt := false      # R einmal je Partie (nicht je Runde)
var _shift_bild := 0.0          # Glitch-Ring kurz sichtbar
var _muenzflug: Array = []      # [{"von", "nach", "start" (ms), "dauer" (ms)}] – nur Bild
var _koffer := {}               # fliegender Koffer {"von", "nach", "t", "dauer"} (Spielzeit, Treffer bei Ankunft)
var _koffer_bild_bis := 0       # ms: Münzregen nach dem Aufprall (nur Bild)
var _koffer_ort := Vector2.ZERO
var _blasen_bis := 0            # ms: Sprechblasen beim Bestechen
var _blasen_start := 0
var _bestochen: Array = []      # Gegner (Bild: Geldschein über dem Kopf, solange betäubt)
var bau := {}                   # laufender Bauauftrag {"z": Vector2i, "art": String, "steh": Vector2, "t": Bauzeit}
var _oben: Node2D = null        # eigene Ebene über Gegnern und Effekten (Sprechblasen, fliegende Münzen, Koffer)


func weiter(delta: float) -> void:
	super.weiter(delta)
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
	if p.muenze_aufheben(k.position, float(d["kleingeld"]["greifen"]) * Werte.ZELLE * (1.6 if int(p.perks.get("trinkgeld", 0)) > 0 else 1.0)):
		k._sprite.einmal(BUECKEN, 0.45)
	_bauen(delta, p)


## Münzschnipsen: Schaden sofort (Replay-sicher), die Münze fliegt nur als Bild hinterher.
func schuss(ziel: Gegner) -> void:
	var von := muendung()
	Ton.am_ort(spiel, "paul_schnipp", k.position, "tc-pistol")
	var jetzt := Time.get_ticks_msec()
	_muenzflug.append({"von": von, "nach": ziel.position + Vector2(0, -10), "start": jetzt, "dauer": 160 + int(von.distance_to(ziel.position) * 0.5)})
	ziel.nimm_schaden(float(d["schaden"]) * muenz_faktor())


## Goldene Munition und Titel (jede Beförderung +15 %).
func muenz_faktor() -> float:
	var p: PaulModus = spiel.get("paul")
	if p == null:
		return 1.0
	return p.gold_faktor * (1.0 + float(d["je_titel"]) * p.stufe)


func waffe_frei() -> bool:
	return bau.is_empty()


## Im Kampf ohne Steuerung: zur nächsten Münze (Kommandant fragt das über ziel_selbst()).
func ziel_selbst() -> Vector2:
	var p: PaulModus = spiel.get("paul")
	return p.naechste_muenze(k.position, 5.0 * Werte.ZELLE) if p != null else Vector2.INF


## Richtung zum Bauplatz (Vector2.INF = kein Bauauftrag). Kommandant fragt das in jedem Schritt.
func bau_richtung() -> Vector2:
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
		return tr("Paul kommt an diesen Erdwall nicht heran (kein freies Feld daneben).")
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


func taste(t: String, punkt: Vector2) -> String:
	if k.gefallen:
		return ""
	match t:
		"q":
			if q_rest > 0.0:
				return tr("Schmiergeld wieder in %d s.") % ceili(q_rest)
			return _schmiergeld(punkt)
		"e":
			if e_rest > 0.0:
				return tr("Koffer-Wurf wieder in %d s.") % ceili(e_rest)
			if not _koffer.is_empty():
				return ""
			var e: Dictionary = d["e"]
			e_rest = float(e["abkling"])
			var weite := float(e["weite"]) * Werte.ZELLE
			var ziel := punkt
			if ziel.distance_to(k.position) > weite:
				ziel = k.position + (ziel - k.position).normalized() * weite
			if ziel.distance_to(k.position) < 4.0:
				ziel = k.position + (Vector2.LEFT if k._sprite.flip_h else Vector2.RIGHT) * Werte.ZELLE * 2.0
			k._sprite.flip_h = ziel.x < k.position.x
			k._sprite.einmal(Figur.E, float(d["faehigkeit_sek"][1]))
			_koffer = {"von": k.position + Vector2(0, -20), "nach": ziel, "t": 0.0, "dauer": float(e["flug"])}
			Ton.am_ort(spiel, "paul_akten", k.position, "tc-heavy")
			notiere(t, punkt)
			return ""
		"r":
			if shift_genutzt:
				return tr("Reality Shift gibt es einmal je Partie.")
			shift_genutzt = true
			k._sprite.einmal(Figur.R, float(d["faehigkeit_sek"][2]))
			_shift_bild = 0.8
			var p: PaulModus = spiel.get("paul")
			var n := p.reality_shift() if p != null else 0
			Ton.am_ort(spiel, "tc-arc", k.position)
			notiere(t, punkt)
			return tr("Reality Shift: %d Checkpoints zurück – die Beute der Runde ist weg.") % n
	return ""


func _schmiergeld(punkt: Vector2) -> String:
	var q: Dictionary = d["q"]
	var preis := maxi(int(q["min_preis"]), roundi(int(spiel.budget) * float(q["anteil"])))
	if int(spiel.budget) < preis:
		return tr("Schmiergeld: zu wenig Budget (%d nötig).") % preis
	var weite := float(q["radius"]) * Werte.ZELLE
	var n := 0
	for g: Gegner in spiel.gegner:
		if not is_instance_valid(g) or g._tot or not stossbar(g):
			continue
		if g.position.distance_to(k.position) <= weite:
			g.betaeubt = maxf(g.betaeubt, float(q["sek"]))
			_bestochen.append(g)
			n += 1
	q_rest = float(q["abkling"])
	spiel.budget -= preis
	k.unverwundbar = maxf(k.unverwundbar, float(q["schutz"]))
	k._sprite.einmal(Figur.Q, float(d["faehigkeit_sek"][0]))
	_blasen_start = Time.get_ticks_msec()
	_blasen_bis = _blasen_start + 1800
	Ton.am_ort(spiel, "paul_schmiergeld", k.position, "ui-klick")
	notiere("q", punkt)
	if n > 0:
		return tr("Schmiergeld (−%d): %d bestochen, Paul ist kurz unantastbar.") % [preis, n]
	return tr("Schmiergeld (−%d): niemand in der Nähe – Paul redet sich trotzdem raus.") % preis


func _koffer_landet() -> void:
	var ziel: Vector2 = _koffer["nach"]
	_koffer = {}
	var e: Dictionary = d["e"]
	var p: PaulModus = spiel.get("paul")
	var stufe := int(p.perks.get("koffertraeger", 0)) if p != null else 0
	var radius := float(e["radius"]) * (1.0 + 0.3 * stufe) * Werte.ZELLE
	_quelle_setzen()
	for g: Gegner in spiel.gegner.duplicate():
		if is_instance_valid(g) and not g._tot and g.position.distance_to(ziel) <= radius:
			g.nimm_schaden(float(e["schaden"]) * muenz_faktor())
	if p != null and spiel.phase == PaulModus.KAMPF:
		var zahl := int(e["muenzen"]) + 2 * stufe
		for i in zahl:
			var winkel := TAU * float(i) / float(zahl)
			p.muenze_ablegen(ziel + Vector2(cos(winkel), sin(winkel) * 0.6) * radius * 0.5, int(e["muenz_wert"]))
	spiel.effekte.welle(ziel, radius, GOLD[2], "staub", 0.4)
	_koffer_ort = ziel
	_koffer_bild_bis = Time.get_ticks_msec() + 700
	Ton.am_ort(spiel, "paul_muenzregen", ziel, "hit-boom")


func faellt() -> void:
	bau_abbrechen()
	_koffer = {}


func neue_runde() -> void:
	q_rest = 0.0
	e_rest = 0.0
	r_genutzt = false   # R zählt bei Paul je Partie (shift_genutzt)


func steuer_text() -> String:
	return tr("Paul schnipst Goldmünzen und sammelt Kleingeld. [Q] Schmiergeld · [E] Koffer-Wurf · [R] Reality Shift (einmal je Partie). [8] öffnet Pauls Laden – Paul baut selbst.")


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
	return [["Q", _sek(q_rest)], ["E", _sek(e_rest)], ["R", tr("verbraucht") if shift_genutzt else ""]]
