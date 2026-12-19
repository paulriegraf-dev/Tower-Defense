extends "res://werkzeuge/bosstest.gd"
## Scharfschütze, Tarnung in der Dunkelphase (Werte.SNIPER_TARNUNG_AN, nemesis_sniper_dunkel.gd), headless:
##
##   godot --headless --path . --fixed-fps 60 -s werkzeuge/snipertarnungtest.gd
##
## Aufbau wie bosstest.gd (Duell im Kampfplatz), dann 90 s Dunkelphase mit einem Ausweich-Bot:
##  - im Dunkeln unsichtbar (Figur, Minikarte), außer nach einem Schuss und im Sturm,
##  - Pirsch: kein Angriff beim Abtauchen und Umsetzen, Linsenblitz ≥ SNIPER_PIRSCH_BLITZ_MIN s vor jedem Schuss, jedes
##    Mal eine neue Position (≥ SNIPER_PIRSCH_ABSTAND vom alten Ort), 3–4 Zyklen je Dunkelhälfte,
##  - der Bot weicht nur nach dem, was zu sehen und zu hören ist (Linsenblitz, Linien am Boden, sichtbarer Boss) aus
##    und kommt ohne Treffer durch Salven und Stürme.

const BOT_TEMPO := 4.5   # Felder je Sekunde, seitlich zur Schusslinie


func _scharf() -> void:
	Werte.SNIPER_TARNUNG_AN = OS.get_environment("TD_TARNUNG_OHNE") == ""   # Vergleich mit sichtbarem Ausholen
	var s := h.typ as NemesisBossScharf
	var k: Kommandant = spiel.kommandant
	_stelle(Vector2i(6, -1), Vector2i(-5, -1))
	s.dunkel.start()
	s.dunkel._takt = 0.0
	h._bis_angriff = 1.0
	h.kennwerte["wall"] = false   # auf dem Boden bleiben: die Messung gilt dem Ausweichen
	h._wall_abkling = 999.0
	var vorher: Dictionary = (h.zaehlung["treffer"] as Dictionary).duplicate(true)
	var w := {"unsichtbar": 0, "unsichtbar_greift": 0, "minikarte": 0, "fort": 0, "verraten": 0, "seite": 1.0, "wende": 0.0, "laufen": 0.0, "ring": 0}
	_lauf(90.0, func(_i: int) -> void:
		var d := s.dunkel
		d._takt = minf(d._takt, Werte.BOSS_SNIPER_DUNKEL_SEK - 0.1) if d.dunkel else d._takt   # durchgehend dunkel
		var sicht: bool = h.einheit._sprite.visible
		if d.dunkel and not sicht:
			if s._rw != null and is_instance_valid(s._rw) and s._rw.visible:
				w["ring"] += 1
			w["unsichtbar"] += 1
			if not h.angriff.is_empty():
				w["unsichtbar_greift"] += 1
			if bool(h.einheit.get_meta("getarnt", false)):
				w["minikarte"] += 1
		if d.phase == "umsetzen" and h.einheit.has_meta("weg"):
			w["fort"] += 1
			d._treffer = 2.0 if d._phase_t < d._umsetz_sek * 0.5 else 0.0   # auch kurz nach Treffern
			var rang := h.einheit.get_node_or_null("Rang") as Sprite2D
			if sicht or rang != null and rang.visible or o._ziele.values().any(func(t: Variant) -> bool: return t.einheit == h.einheit):
				w["verraten"] += 1
		_bot(w))
	pruefe(int(w["unsichtbar"]) > 60 * 20 and int(w["unsichtbar_greift"]) > 0, "im Dunkeln unsichtbar (%d Bilder, davon %d beim Ausholen)" % [int(w["unsichtbar"]), int(w["unsichtbar_greift"])])
	pruefe(int(w["minikarte"]) == int(w["unsichtbar"]), "unsichtbar = ohne Minikarten-Marke (%d/%d)" % [int(w["minikarte"]), int(w["unsichtbar"])])
	pruefe(int(w["fort"]) > 60 * 8 and int(w["verraten"]) == 0, "beim Umsetzen ganz fort: kein Bild, kein Rangsymbol, kein Ziel (%d Bilder, %d verraten)" % [int(w["fort"]), int(w["verraten"])])
	pruefe(int(w["ring"]) == 0, "unsichtbar: auch kein Reichweitenring (%d Bilder)" % int(w["ring"]))
	_pirsch_pruefen(s, 90.0)
	var nachher: Dictionary = h.zaehlung["treffer"]
	var treffer := {}
	for art_name: String in nachher:
		var n := int((nachher[art_name] as Dictionary)["n"]) - int((vorher.get(art_name, {"n": 0}) as Dictionary)["n"])
		if n > 0:
			treffer[art_name] = n
	# Der Bot hat keinen Tumble und plant nur ein Bild voraus: ein Treffer in 90 s ist sein Fehler, mehr wäre der Boss
	pruefe(treffer.values().reduce(func(x: int, n: int) -> int: return x + n, 0) <= 1, "Bot weicht ohne Tumble aus: höchstens ein Treffer in 90 s (%s)" % str(treffer))
	s.dunkel.aus()


## Ausweich-Bot: sieht nur, was der Spieler sieht – fliegende Geschosse und den (immer sichtbaren) Sturm mit seinem
## roten Kreis. Je Bild prüft er neun Ziele (stehen bleiben und acht Richtungen) und läuft zu dem mit dem größten
## Abstand zu allen Geschossbahnen der nächsten halben Sekunde und zum Sturm.
func _bot(_w: Dictionary) -> void:
	var k: Kommandant = spiel.kommandant
	var bg: BrakkGeschosse = spiel.brakk_geschosse
	# Springen: kurz vor dem Schlag des Sturms (roter Kreis) und vor einem explodierenden Band der Reihenwelle
	var ego: EgoModus = spiel.ego
	var springt := false
	if str(h.angriff.get("art", "")) == "sturm" and str(h.angriff.get("teil", "")) == "ansage" and float(h.angriff.get("um", 0.0)) - float(h.angriff.get("t", 0.0)) < 0.25:
		springt = true
	if h.reihe != null and h.reihe.bild != null:
		for b: Dictionary in h.reihe.bild.baender:
			if float(b["t"]) > float(b["sek"]) - 0.25 and (b["rect"] as Rect2).grow(Werte.ZELLE).has_point(k.position):
				springt = true
	ego.hoehe = ego._boden() + (Werte.HERAUSFORDERER_STURM_SPRUNG + 0.3 if springt else 0.0)
	ego.steig = 0.0   # die Höhe ist gesetzt: sonst fällt er im selben Bild mit angesammeltem Tempo wieder herunter
	var bahnen: Array = []   # [von, nach, Radius]
	for g: Dictionary in bg.geschosse:
		if bool(g.get("harmlos", false)) or g.has("lenk"):
			continue
		var r: Vector2 = g["r"]
		var vorn: Vector2 = (g["von"] as Vector2) + r * float(g["s"])
		var weit := minf(float(g["lang"]) - float(g["s"]), float(g["tempo"]) * Werte.SPIELTEMPO * 0.6)
		bahnen.append([vorn, vorn + r * weit, float(g["radius"]) + Werte.BRAKK_RUMPF * Werte.ZELLE])
	var sturm := str(h.angriff.get("art", "")) == "sturm"
	if bahnen.is_empty() and not sturm:
		return
	var schritt := BOT_TEMPO * Werte.ZELLE / 60.0
	var bester := k.position
	var bester_wert := -INF
	for i in 9:
		var p := k.position if i == 0 else k.position + Vector2.RIGHT.rotated(TAU * float(i - 1) / 8.0) * schritt * 6.0
		var z := o.karte.zelle_bei(p)
		if not kp.im_innern(z) or not o.karte.ist_begehbar(z):
			continue
		var wert := 99.0
		for b: Array in bahnen:
			var q := Geometry2D.get_closest_point_to_segment(p, b[0], b[1])
			wert = minf(wert, (q.distance_to(p) - float(b[2])) / Werte.ZELLE)
		if sturm:
			wert = minf(wert, (h.einheit.position.distance_to(p) - (Werte.HERAUSFORDERER_STURM_RADIUS + Werte.BRAKK_RUMPF) * Werte.ZELLE) / Werte.ZELLE)
		wert = minf(wert, 1.5) - (0.01 if i > 0 else 0.0)   # sicher genug: lieber stehen bleiben
		if wert > bester_wert:
			bester_wert = wert
			bester = p
	if bester != k.position:
		spiel.ego._setze_fuss(k.position + (bester - k.position).normalized() * schritt)


func _fertig() -> bool:
	Nemesis.zuruecksetzen()
	if fehler.is_empty():
		print("TEST SNIPERTARNUNG OK (%d Prüfungen)" % geprueft)
	else:
		print("TEST SNIPERTARNUNG FEHLER (%d): %s" % [fehler.size(), "; ".join(PackedStringArray(fehler))])
	quit(0 if fehler.is_empty() else 1)
	return true
