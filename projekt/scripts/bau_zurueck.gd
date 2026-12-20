class_name BauZurueck
extends RefCounted
## Normalspiel: [Z] nimmt in der Bauphase den letzten Bauschritt zurück. Ein Schritt ist alles, was zwischen
## Drücken und Loslassen der linken Maustaste gebaut wurde (ein gezogener Erdwall = ein Schritt), auch Ausbauten
## (Stellung, Turm, Tor, Spiegel, Magnet). Volle Erstattung, Gratisbauten werden wieder frei.
## Danach sieht alles aus, als wäre der Schritt nie geschehen: die Einträge im Bauprotokoll (Labor-Nachspielen,
## Phantome) verschwinden, und Pauls Aufträge zählen weder den Bau noch den Abriss. Nicht im Brakk-Modus (dort
## nimm_bau_zurueck in main.gd) und nicht im Phantom-Angriff. Der Stapel wird am Wellenstart geleert.

const MAX := 30

var spiel: Node
var _schritte: Array = []   # je Schritt {"bauten": [[Feld, Typ, Ausbau]], "log": [Einträge], "zaehler": {Schlüssel: Zuwachs}}
var _offen := {}
static var _hinweis_gezeigt := false


func _init(s: Node) -> void:
	spiel = s


func _an() -> bool:
	return not bool(spiel.brakk_modus) and str(spiel.phantom_modus) != "angriff" and int(spiel.phase) == 0 and spiel.order24 == null


## Linke Maustaste gedrückt: ein neuer Schritt beginnt.
func beginne() -> void:
	schliesse()
	if not _an():
		return
	_offen = {"bauten": [], "log_von": _log().size(), "zaehler": _zaehler_kopie()}


## Von main.baue nach jedem gelungenen Bau (Kommandant nicht).
func gebaut(z: Vector2i, typ: int, ausbau: bool) -> void:
	if not _offen.is_empty() and typ != Karte.KOMMANDANT:
		(_offen["bauten"] as Array).append([z, typ, ausbau])


## Linke Maustaste losgelassen: der Schritt ist fertig.
func schliesse() -> void:
	if _offen.is_empty():
		return
	var o := _offen
	_offen = {}
	if (o["bauten"] as Array).is_empty():
		return
	var log := _log()
	var eigene: Array = []
	for i in range(int(o["log_von"]), log.size()):
		eigene.append(log[i])
	var zuwachs := {}
	var vorher: Dictionary = o["zaehler"]
	for k: Variant in _zaehler():
		var d := int(_zaehler()[k]) - int(vorher.get(k, 0))
		if d != 0:
			zuwachs[k] = d
	_schritte.append({"bauten": o["bauten"], "log": eigene, "zaehler": zuwachs})
	while _schritte.size() > MAX:
		_schritte.pop_front()
	if not _hinweis_gezeigt:
		_hinweis_gezeigt = true
		spiel.melde(spiel.tr("[Z] nimmt den letzten Bau zurück (nur in der Bauphase).") if not Touch.ohne_maus()
			else spiel.tr("Der Pfeil unten rechts nimmt den letzten Bau zurück (nur in der Bauphase)."), 4.0)


func leeren() -> void:
	_schritte.clear()
	_offen = {}


func anzahl() -> int:
	return _schritte.size()


## [Z]: letzten Schritt zurücknehmen. true = etwas zurückgenommen.
func zurueck() -> bool:
	schliesse()
	if not _an():
		if not bool(spiel.brakk_modus) and str(spiel.phantom_modus) != "angriff":
			spiel.melde(spiel.tr("Zurücknehmen nur in der Bauphase."), 2.0)
		return false
	if _schritte.is_empty():
		spiel.melde(spiel.tr("Nichts zum Zurücknehmen in dieser Bauphase."), 2.0)
		return false
	var s: Dictionary = _schritte.back()
	for b: Array in s["bauten"]:
		var z: Vector2i = b[0]
		if bool(b[2]) and spiel.karte.posten.has(z):
			spiel.melde(spiel.tr("Die Stellung ist schon besetzt – erst die Truppe abziehen."), 3.0)
			return false
	_schritte.pop_back()
	var log := _log()
	var log_vor := log.size()
	var zaehler_vor := _zaehler_kopie()
	var budget_vor := int(spiel.budget)
	var bauten: Array = s["bauten"]
	for i in range(bauten.size() - 1, -1, -1):
		var b: Array = bauten[i]
		if bool(b[2]):
			_ausbau_weg(b[0], int(b[1]))
		else:
			_bau_weg(b[0], int(b[1]))
	# Protokoll: die Abriss-Einträge dieses Zurücknehmens und die Bau-Einträge des Schritts verschwinden
	log.resize(log_vor)
	for e: Variant in s["log"]:
		for j in range(log.size() - 1, -1, -1):
			if is_same(log[j], e):
				log.remove_at(j)
				break
	# Aufträge: Stand vor dem Zurücknehmen, minus was der Schritt gezählt hatte
	var z := _zaehler()
	z.clear()
	z.merge(zaehler_vor)
	var zuwachs: Dictionary = s["zaehler"]
	for k: Variant in zuwachs:
		z[k] = int(z.get(k, 0)) - int(zuwachs[k])
	spiel.melde(spiel.tr("Zurückgenommen (+%d)") % (int(spiel.budget) - budget_vor), 2.5, "geld")
	Ton.spiele(spiel, "tf-earth", -6.0)
	return true


func _bau_weg(z: Vector2i, typ: int) -> void:
	var karte: Karte = spiel.karte
	if typ == Karte.PANZER:
		if karte.panzer.has(z):
			var b := int((spiel._bezahlt.get(z, {}) as Dictionary).get("panzer", 0))
			karte.panzer.erase(z)
			if spiel._bezahlt.has(z):
				(spiel._bezahlt[z] as Dictionary).erase("panzer")
			spiel.budget += b
			karte.queue_redraw()
		return
	if karte.inhalt(z) != typ:
		return   # inzwischen abgerissen
	if spiel._gratis.has(z):
		if typ == Karte.WALL:
			spiel.freie_waelle += 1
		elif typ == Karte.FABRIK:
			spiel.gratis_fabriken += 1
	spiel.reisse_ab(z)


func _ausbau_weg(z: Vector2i, typ: int) -> void:
	var karte: Karte = spiel.karte
	if karte.ausbau.get(z, Karte.FREI) != typ:
		return
	var bezahlt: Dictionary = spiel._bezahlt.get(z, {})
	spiel.budget += int(bezahlt.get("ausbau", 0))
	bezahlt.erase("ausbau")
	if spiel._gratis_stellung.has(z):
		spiel._gratis_stellung.erase(z)
		spiel.freie_stellungen += 1
	for d: Dictionary in [karte.ausbau, karte.turm_art, karte.turm_stufe, karte.turm_faehigkeit, karte.turm_wahl2, karte.turm_stufe4,
			karte.turm_werkstatt, karte.pp_preis, karte.pp_ko, karte.pp_neben, karte.zaun_ziel, karte.magnet_richtung, karte.mg_stufe,
			karte.mg_wahl, karte.stuetzen]:
		d.erase(z)
	karte.pruefe_stuetzen()
	if typ == Karte.TOR:
		karte._gewichte_fuer(z)
	karte.aktualisiere_pfad()
	karte.queue_redraw()


## Aktionen der laufenden Runde im Bauprotokoll ([] ohne Protokoll; legt keine neue Runde an).
func _log() -> Array:
	if not spiel.protokoll_an or spiel._protokoll.is_empty():
		return []
	var runden: Array = spiel._protokoll.get("runden", [])
	if runden.is_empty() or (runden.back() as Dictionary).has("ergebnis"):
		return []
	return runden.back()["aktionen"]


func _zaehler() -> Dictionary:
	var a: Dictionary = spiel.auftrag
	if a.is_empty() or not a.has("zaehler"):
		return {}
	return a["zaehler"]


func _zaehler_kopie() -> Dictionary:
	return _zaehler().duplicate(true)
