extends RefCounted
## Station B7: Brakk Classic – Frage nach dem Übungsgelände, HUD, Pausenmenü, Lichtterminal (Ringe), alle Hilfe-Kapitel,
## Sieg mit Übersicht.

const Tour := preload("res://werkzeuge/sprache/sprachtour.gd")


func ablauf(tour: Tour) -> void:
	Werte.setze_anfuehrer("brakk")
	var spiel := tour.spiel_starten("brakk")
	await tour.warte(4.0)
	_ignoriere_zeiten(tour)
	var ego: EgoModus = spiel.ego
	# Frage nach dem Übungsgelände (headless und mit Profil nur zum Lesen kommt sie sonst nicht)
	var t := BrakkTutorial.new()
	t.spiel = spiel
	spiel.tutorial = t
	spiel.add_child(t)
	await tour.warte(0.5)
	await tour.aufnehmen("frage")
	t._ablehnen()
	await tour.warte(1.0)
	await tour.aufnehmen("hud")
	await ringe_und_hilfe(tour, spiel, ego)
	# Pausenmenü (mit den Hilfe-Einträgen des Brakk-Modus)
	spiel.get("_hud").call("pause_an")
	await tour.aufnehmen("pause")
	spiel.get("_hud").call("pause_aus")
	tour.paused = false
	# Sieg: Zeitlupe, Kameraflug, dann die Übersicht
	ego.sieg(754.0)
	await tour.warte(1.2)
	await tour.aufnehmen("sieg_schrift")
	await tour.warte(5.0)
	await tour.aufnehmen("sieg_tafel")


## Lichtterminal (Reiter Ringe, Stufe 9 mit langen Ringnamen) und jedes Hilfe-Kapitel.
static func ringe_und_hilfe(tour: Tour, spiel: Node, ego: EgoModus) -> void:
	var f := ego.brakk.fortschritt
	f.stufe = 9
	f.alle_frei = true
	f.ringe.clear()
	f.held_st.clear()
	f.held_bez.clear()
	f.held_runde.clear()
	for r: String in ["durchschuss", "feuerteam", "plasmagel", "markierung", "bollwerk"]:
		if not BrakkFortschritt.RINGE.has(r) or f.ringe.size() >= 4 + int(ego.anfuehrer() != "irrtuermer"):
			continue
		f.ringe.append(r)
		f.ring_stufen[r] = 2
		f.held_st.append(2)
		f.held_bez.append(175)
		f.held_runde.append(1)
	f.gewaehlt = 0
	spiel.set("budget", 99999)
	ego.ringwerk._terminal_auf()
	await tour.warte(0.5)
	await tour.aufnehmen("terminal_ringe")
	ego.ringwerk._terminal_zu()
	await tour.warte(0.3)
	BrakkHilfe.oeffne(spiel, true, 0)
	var h: BrakkHilfe = ego.hilfe
	for i in h._liste.size():
		h._waehle(i, false)
		h._gezeigt = h._text.text.length()
		h._text.visible_characters = -1
		h._zeit = 5.0
		await tour.warte(0.2)
		await tour.aufnehmen("hilfe_%d" % i)
	h.schliessen()
	await tour.warte(0.3)


## Uhrzeiten, Countdown und Bildrate schwanken von Lauf zu Lauf.
static func _ignoriere_zeiten(tour: Tour) -> void:
	tour.ignoriere("^\\d+:\\d\\d$")
	tour.ignoriere("^\\d+ ?fps$")
