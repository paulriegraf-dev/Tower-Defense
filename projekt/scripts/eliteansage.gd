class_name EliteAnsage
extends Node
## Myriaden-Eliten des normalen Spiels (Werte.ELITE_RUNDEN) ruhig ankündigen, wie die Akte der Elitewellen:
## In der Bauphase davor wartet die Elite sichtbar in der Zone (Schild mit Name, Überfahren zeigt den kurzen Satz).
## Das Banner kommt einmal je Runde, erst wenn nichts anderes läuft (Pauls Nachlauf und Tafeln, Rundenabrechnung,
## andere Banner, Tutorial, Übersicht) und danach RUHE_SEK Ruhe war. Die Runde wird gespeichert, nach dem Laden
## kommt es nicht noch einmal. In der Welle dann nur ein kurzer Hinweis (main._neuer_gegner).

const RUHE_SEK := 1.0

var spiel: Node
var angesagt := -1                 # Runde, deren Banner schon lief (im Zwischenstand)
var _ruhe := 0.0                   # Echtzeit, seit nichts anderes mehr läuft
var _wartend: Node2D = null
var _wartend_fuer := -1
var _leiste: Dictionary = {}
var _leiste_fuer := ""


func richte_ein(s: Node) -> void:
	spiel = s


## Nur im normalen Spiel – nicht Brakk-Modus, Phantom, Befehl 24, Herausforderungen (wie main._lade_durchgang).
func gilt() -> bool:
	return spiel != null and not spiel.brakk_modus and str(spiel.phantom_modus) == "" and str(spiel.herausforderung) == "" and spiel.order24 == null


## Gegnertyp der Myriaden-Elite in Runde `runde` ("" = keine).
func elite_typ(runde: int) -> String:
	return Werte.elite_typ(runde) if gilt() else ""


## Die Eliterunden der Partie: [[Runde, Gegnertyp], …] (leer außerhalb des normalen Spiels).
func eliten() -> Array:
	var runden: Array = Werte.ELITE_RUNDEN.duplicate()
	runden.append_array(Werte.KARTE_PLAN_WELLEN.keys())   # Szenario-Wellen nach dem Plan einer Eliterunde
	runden.sort()
	var liste: Array = []
	for r: int in runden:
		var typ := elite_typ(r) if r <= Werte.LETZTE_RUNDE else ""
		if typ != "" and not liste.any(func(e: Array) -> bool: return int(e[0]) == r):
			liste.append([r, typ])
	return liste


## Rundenleiste der HUD-Welleninsel: die Eliterunden wie Akte der Länge 1 (Format wie EliteWellen.leiste), dazu Name
## und kurzer Satz für den Tipp. Leer außerhalb des normalen Spiels und in endlosen Partien.
func leiste() -> Dictionary:
	var fuer := "%s:%s:%d:%d:%s" % [gilt(), Werte.karte_name, Werte.LETZTE_RUNDE, int(spiel.welle), Sprache.wahl]
	if fuer == _leiste_fuer:
		return _leiste
	_leiste_fuer = fuer
	_leiste = {}
	if not gilt() or Werte.LETZTE_RUNDE > Werte.STANDARD_RUNDEN:
		return _leiste
	var a: Array = []
	for e: Array in eliten():
		a.append({"start": int(e[0]), "laenge": 1, "typ": str(e[1]), "name": namen_der_runde(int(e[0])), "kurz": kurz_der_runde(int(e[0]))})
	if not a.is_empty():
		_leiste = {"runden": Werte.LETZTE_RUNDE, "aktuell": int(spiel.welle), "akte": a, "bosse": []}
	return _leiste


## Namen aller Eliten der Runde („Rammbock, Springer“) und ihr kurzer Satz (bei mehreren steht er in [I]).
static func namen_der_runde(runde: int) -> String:
	return ", ".join(PackedStringArray(Werte.elite_typen(runde).map(func(t: String) -> String: return name_von(t))))


static func kurz_der_runde(runde: int) -> String:
	var typen := Werte.elite_typen(runde)
	return kurz_von(typen[0]) if typen.size() == 1 else Sprache.t("%d Eliten in einer Runde. Nachlesen: [I]") % typen.size()


static func name_von(typ: String) -> String:
	return Sprache.t(str(Werte.ELITE_NAMEN.get(Werte.ELITE_FAEHIGKEIT.get(typ, ""), "Elite")))


static func kurz_von(typ: String) -> String:
	return Sprache.t(str(Werte.ELITE_KURZ.get(Werte.ELITE_FAEHIGKEIT.get(typ, ""), "")))


func _process(delta: float) -> void:
	if spiel == null or spiel.phase != spiel.Phase.BAU or spiel.get("_menue") != null:
		_raeume()
		return
	var runde: int = spiel.welle
	var typ := elite_typ(runde)
	if typ == "":
		_raeume()
		return
	if _wartend_fuer != runde or not is_instance_valid(_wartend):
		_raeume()
		_wartend_fuer = runde
		_wartend = spiel.elitewellen.stelle_wartend(typ, name_von(typ).to_upper(), tr("ELITE · Runde %d") % runde, false, kurz_von(typ))
	if angesagt == runde:
		return
	_ruhe = _ruhe + delta / maxf(Engine.time_scale, 0.01) if _frei() else 0.0
	if _ruhe < RUHE_SEK:
		return
	angesagt = runde
	spiel._einblendung.banner(tr("ELITE: %s") % namen_der_runde(runde).to_upper(), kurz_der_runde(runde), Color("ff8a3a"), Werte.ELITE_BANNER_SEK)
	Ton.spiele(spiel, "elite_ankuendigung", 0.0, 0.0, "boss_auftritt")
	spiel._speichere_zwischenstand()   # damit es nach dem Laden nicht noch einmal kommt


## Läuft gerade nichts, was das Banner überdecken oder unterbrechen würde?
func _frei() -> bool:
	if spiel.verdeckt() or spiel.tutorial != null or (spiel._einblendung as Einblendung).belegt():
		return false
	var p: Variant = spiel.get("paul")
	if p is PaulModus and (p as PaulModus).tafel != null:
		var tafel: PaulTafel = (p as PaulModus).tafel
		if tafel.offen() or (tafel.nachlauf != null and tafel.nachlauf.laeuft()):
			return false
	return true


func _raeume() -> void:
	if is_instance_valid(_wartend):
		_wartend.queue_free()
	_wartend = null
	_wartend_fuer = -1
	_ruhe = 0.0
