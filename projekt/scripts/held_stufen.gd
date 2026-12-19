class_name HeldStufen
extends RefCounted
## Stufen 1–10 eines Helden im Normalmodus: Erfahrung, Freischaltung, Ausbilden für Gold und die Meisterwahl auf Stufe 10.
## Werte: Werte.HELD_STUFEN, Werte.HELD_MEISTER. Gehört dem Kommandanten (kommandant.stufen), im Brakk-Modus gibt es ihn nicht.
## Schaden und Leben sind immer Grundwert × Stufenfaktor; der Grundwert selbst wird nie geändert.

signal aufgestiegen(stufe: int)
signal geaendert

const PLAETZE := ["n", "q", "e", "aura", "r"]   # Reihenfolge in Menü und Meisterwahl

var held := "brakk"
var stufe := 1
var exp := 0.0              # gesammelt auf dieser Stufe
var meister := {}           # Platz -> id der gewählten Karte
var _karten := {}           # id -> Werte der gewählten Karte


func _init(p_held: String) -> void:
	held = p_held


static func hoechste() -> int:
	return int(Werte.HELD_STUFEN["max"])


func offen(platz: String) -> bool:
	return stufe >= frei_ab(platz)


static func frei_ab(platz: String) -> int:
	return int(Werte.HELD_STUFEN["frei"].get(platz, 1))


func schaden_faktor() -> float:
	return float(Werte.HELD_STUFEN["grund"]) * (1.0 + float(Werte.HELD_STUFEN["schaden_je"]) * (stufe - 1))


func leben_faktor() -> float:
	return 1.0 + float(Werte.HELD_STUFEN["leben_je"]) * (stufe - 1)


## Erfahrung bis zur nächsten Stufe (0 = höchste Stufe erreicht).
func bedarf() -> float:
	return 0.0 if stufe >= hoechste() else float(Werte.HELD_STUFEN["exp"][stufe - 1])


func gib(menge: float) -> void:
	if menge <= 0.0 or stufe >= hoechste():
		return
	exp += menge
	while stufe < hoechste() and exp >= bedarf():
		exp -= bedarf()
		stufe += 1
		aufgestiegen.emit(stufe)
	if stufe >= hoechste():
		exp = 0.0
	geaendert.emit()


## Preis der nächsten Stufe: sinkt mit der Erfahrung, die auf dieser Stufe schon gesammelt ist.
func preis() -> int:
	if stufe >= hoechste():
		return 0
	var offen_anteil := maxf(float(Werte.HELD_STUFEN["gold_min"]), 1.0 - exp / bedarf())
	return maxi(5, int(ceilf(float(Werte.HELD_STUFEN["gold"][stufe - 1]) * offen_anteil / 5.0)) * 5)


## Eine Stufe sofort (Ausbilden). Die gesammelte Erfahrung steckt im Preis und verfällt.
func steige() -> void:
	if stufe >= hoechste():
		return
	stufe += 1
	exp = 0.0
	aufgestiegen.emit(stufe)
	geaendert.emit()


## Stufe frei setzen (Sandbox, Tests). Unter Stufe 10 fällt die Meisterwahl weg.
func setze(neu: int) -> void:
	stufe = clampi(neu, 1, hoechste())
	exp = 0.0
	if stufe < frei_ab("meister"):
		meister.clear()
		_karten.clear()
	geaendert.emit()


# ------------------------------------------------------------ Meister

func karten(platz: String) -> Array:
	return Werte.HELD_MEISTER[held][platz]


## Muss noch gewählt werden? (Stufe 10, mindestens ein Platz ohne Karte)
func wahl_offen() -> bool:
	return offen("meister") and meister.size() < PLAETZE.size()


func waehle(platz: String, id: String) -> bool:
	if not offen("meister") or meister.has(platz):
		return false
	for karte: Dictionary in karten(platz):
		if str(karte["id"]) == id:
			meister[platz] = id
			_karten[id] = karte
			geaendert.emit()
			return true
	return false


func hat(id: String) -> bool:
	return _karten.has(id)


## Werte der gewählten Karte ({} = nicht gewählt).
func karte(id: String) -> Dictionary:
	return _karten.get(id, {})


# ------------------------------------------------------------ Speichern

func speichern() -> Dictionary:
	return {"figur": held, "stufe": stufe, "exp": snappedf(exp, 0.01), "meister": meister.duplicate()}


func lade(d: Dictionary) -> void:
	if str(d.get("figur", held)) != held:
		return
	setze(int(d.get("stufe", 1)))
	exp = clampf(float(d.get("exp", 0.0)), 0.0, maxf(0.0, bedarf() - 0.01))
	meister.clear()
	_karten.clear()
	var m: Dictionary = d.get("meister", {})
	for platz: String in PLAETZE:
		if m.has(platz):
			waehle(platz, str(m[platz]))
	geaendert.emit()
