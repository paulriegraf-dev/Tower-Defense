class_name Nachspiel
extends RefCounted
## Balance-Labor: Spielart „P1“, „P2“ … – eine aufgezeichnete Partie (labor/bauweisen/paul/Pn.json, erzeugt mit
## werkzeuge/protokoll_zu_bauweise.gd) wird über die Bot-Schnittstelle nachgespielt: in der Bauphase jeder Runde ihre
## Züge in Protokoll-Reihenfolge, Züge mitten in der Welle zum selben Simulationsschritt. Was nicht geht (kein Geld in
## einem anderen Modell, Feld belegt …), wird gezählt und übersprungen. Samen, Karte, Checkpoints und Basis kommen aus
## der Datei: Dieselbe Partie ist je Modell immer dieselbe.

const ORDNER := "res://labor/bauweisen/paul/"

var daten: Dictionary
var gesamt := 0
var gelungen := 0
var gescheitert: Array = []   # [{"runde", "zug", "grund"}]
var _spaet: Array = []        # Züge mitten in der laufenden Welle, noch offen
var _runde := 0


static func ist_spielart(name: String) -> bool:
	return name.begins_with("P") and name.substr(1).is_valid_int()


static func lade(name: String) -> Dictionary:
	var pfad := ORDNER + name + ".json"
	if not FileAccess.file_exists(pfad):
		return {}
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(pfad))
	return d if d is Dictionary else {}


func _init(p_daten: Dictionary) -> void:
	daten = p_daten


## Nach dem Aufbau der Partie, vor dem ersten Zug: Checkpoints und Basis wie in der Aufzeichnung.
func richte_ein(bot: BotApi) -> void:
	bot.spiel.setze_checkpoints(daten["checkpoints"])
	var b: Array = daten["basis"]
	bot.spiel.setze_basis(Vector2i(int(b[0]), int(b[1])))


## Züge der Bauphase.
func kaufe(bot: BotApi) -> void:
	if bot.spiel.phase != 0:
		return
	abschluss()
	_runde = bot.spiel.welle
	for r: Dictionary in daten.get("runden", []):
		if int(r["runde"]) != _runde:
			continue
		for a: Dictionary in r["aktionen"]:
			if int(a.get("t", 0)) > 0:
				_spaet.append(a)
			else:
				_zug(bot, a)


## Vor jedem Simulationsschritt der Welle: fällige Züge ausführen.
func welle_tick(bot: BotApi) -> void:
	if bot.spiel.phase != 1:
		return
	while not _spaet.is_empty() and int((_spaet[0] as Dictionary)["t"]) <= bot.spiel._kampf_tick:
		_zug(bot, _spaet.pop_front())


## Züge, für die die Welle zu kurz war, zählen als gescheitert.
func abschluss() -> void:
	for a: Dictionary in _spaet:
		gesamt += 1
		gescheitert.append({"runde": _runde, "zug": beschreibe(a), "grund": "Die Welle war vorher vorbei."})
	_spaet = []


static func beschreibe(a: Dictionary) -> String:
	var zusatz: PackedStringArray = []
	for k: String in ["typ", "art", "truppe", "stufe", "wahl", "modus", "richtung"]:
		if a.has(k) and str(a[k]) != "":
			zusatz.append("%s %s" % [k, str(int(a[k])) if a[k] is float else str(a[k])])
	return "%s (%d,%d) %s" % [a["a"], int(a.get("x", 0)), int(a.get("y", 0)), ", ".join(zusatz)]


func _zug(bot: BotApi, a: Dictionary) -> void:
	var z := Vector2i(int(a.get("x", 0)), int(a.get("y", 0)))
	var r := {"ok": false, "grund": "unbekannter Zug"}
	match str(a["a"]):
		"bau":
			var typ := str(a["typ"])
			if typ == "generator":
				typ = "turm"   # ein Turm auf freiem Feld in einer Zitadelle wird zum Generator
			var art := str(a.get("art", ""))
			if art in BotApi.WUNSCHTUERME:
				r = bot.wunschturm(z, art)
			else:
				bot.spiel.karte.turm_wunsch = art
				r = bot.baue(z, typ, str(a.get("richtung", "rechts")))
				bot.spiel.karte.turm_wunsch = ""
		"abriss":
			r = bot.abreissen(z)
		"einheit":
			r = bot.fabrik_einheit(z, str(a["truppe"]))
		"upgrade":
			r = bot.aufwerten(z, str(a.get("wahl", "")))
		"zuweisung":
			r = bot.zuweisung(z, Vector2i(int(a["sx"]), int(a["sy"])))
		"turmzuweisung":   # Stufen v2: Pfeil auf einen Formturm
			var gesetzt: bool = bot.spiel.schalte_turm_zuweisung(z, Vector2i(int(a["sx"]), int(a["sy"])))
			r = {"ok": gesetzt, "grund": "" if gesetzt else bot.spiel._meldung}
		"werkstatt":   # Truppenturm-Ausbau „Werkstatt-Pilot“
			var gekauft: bool = bot.spiel.truppenturm.kaufe_werkstatt(z)
			r = {"ok": gekauft, "grund": "" if gekauft else bot.spiel._meldung}
		"zaun":   # Laserzaun ausrichten
			var zaun_grund: String = bot.spiel.turm_stufe4.zaun.setze(z, Vector2i(int(a["zx"]), int(a["zy"])))
			r = {"ok": zaun_grund == "", "grund": zaun_grund}
		"ziel":
			r = bot.zielwahl(z, str(a["modus"]))
		"schild":
			r = bot.schild(Vector2i(int(a["bx"]), int(a["by"])), z, Vector2i(int(a["x2"]), int(a["y2"])))
		"klon":
			bot.spiel.stelle_klonmaschine(z)
			r = {"ok": true, "grund": ""}
		"figur":   # Fähigkeiten der Figur Sonde 7 / Irrtürmer
			var k: Kommandant = bot.spiel.kommandant
			if k != null and k.kit != null and str(a["taste"]) == "pp":
				r = {"ok": (k.kit as FigurIrrtuermer).stelle_pliplop(Vector2i(int(a["vx"]), int(a["vy"])), z), "grund": "PliPlop nicht umgestellt"}
			elif k != null and k.kit != null:
				k.fuehre_aus(a)
				r = {"ok": true, "grund": ""}
			else:
				r = {"ok": false, "grund": "keine Figur"}
	gesamt += 1
	if r["ok"]:
		gelungen += 1
	else:
		gescheitert.append({"runde": _runde, "zug": beschreibe(a), "grund": str(r["grund"])})
