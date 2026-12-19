class_name Formation
extends RefCounted
## Aufstellung der Trupps im Normalmodus („form“ im Wellenplan, Werte.WELLEN_NORMAL und Elitewellen-Trupps).
##   front   = Schildfront: Schildträger nebeneinander vorn, dahinter Nahkampf, Sprenger und Rauch, Sphären, Sanitäter
##   keil    = Keil: einer, zwei, drei … nebeneinander, der Fahnenträger in der Mitte
##   kolonne = Doppelkolonne: immer zwei nebeneinander
## Jeder bekommt Reihe und Platz quer zur Laufrichtung. Bis zum ersten Treffer laufen alle im gleichen Tempo
## (Gegner.form_tempo), so bleiben die Abstände und der Aufbau ist lesbar; danach läuft jeder wie in jedem Trupp.

const NAMEN := {"front": "Schildfront", "keil": "Keil", "kolonne": "Doppelkolonne"}
const RANG := {"schild": 0, "belagerung": 1, "sprenger": 3, "rauch": 3, "fernkampf": 4, "sani": 5}   # Rolle → Reihenfolge der Schildfront, alle anderen 2


static func _rang(g: Gegner) -> int:
	return int(RANG.get("fernkampf" if bool(g.daten["fernkampf"]) else g.rolle, 2))


## Plätze [Reihe, Quer −1…1] für die Ränge `raenge` (aufsteigend sortiert).
static func plaetze(raenge: Array, form: String) -> Array:
	var aus: Array = []
	var reihe := 0
	var i := 0
	while i < raenge.size():
		var breite := 2 if form == "kolonne" else (mini(reihe + 1, 3) if form == "keil" else 3)
		var n := 1
		while n < breite and i + n < raenge.size() and (form != "front" or raenge[i + n] == raenge[i]):
			n += 1
		for j in n:
			aus.append([reihe, 0.0 if n == 1 else lerpf(-1.0, 1.0, float(j) / (n - 1)) * (0.7 if n == 2 else 1.0)])
		i += n
		reihe += 1
	return aus


## Trupp `trupp` (vollständig, steht am selben Fleck) aufstellen: Wartezeit je Reihe, Querplatz, gemeinsames Tempo.
static func stelle_auf(trupp: Array, form: String) -> void:
	var alle: Array = trupp.filter(func(g: Variant) -> bool: return is_instance_valid(g) and not g._tot)
	var tempo := INF
	var fahne := false
	for g: Gegner in alle:
		fahne = fahne or g.rolle == "fahne"
		if g.rolle != "fahne":
			tempo = minf(tempo, float(g.daten["tempo"]))
	if alle.is_empty() or tempo == INF:
		return
	if fahne:
		tempo *= Werte.FAHNE_BONUS
	var paare: Array = []
	for i in alle.size():
		paare.append([_rang(alle[i]) if form == "front" else (1 if (alle[i] as Gegner).rolle == "fahne" else (0 if i <= alle.size() / 2 else 2)), i])
	paare.sort()
	var pl := plaetze(paare.map(func(p: Array) -> int: return p[0]), form)
	for k in paare.size():
		var g: Gegner = alle[paare[k][1]]
		g.form_tempo = tempo
		g.form_quer = float(pl[k][1]) * Werte.FORM_QUER * Werte.ZELLE
		g.warte_noch += float(pl[k][0]) * Werte.FORM_REIHE / tempo


## Namen der Aufstellungen eines Plans in der Reihenfolge, in der sie kommen (für Ansage und Übersicht).
static func namen(plan: Dictionary) -> Array[String]:
	var aus: Array[String] = []
	for t: Dictionary in plan.get("trupps", []):
		var n := str(NAMEN.get(str(t.get("form", "")), ""))
		if n != "" and not aus.has(Sprache.t(n)):
			aus.append(Sprache.t(n))
	return aus
