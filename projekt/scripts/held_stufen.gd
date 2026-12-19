class_name HeldStufen
extends RefCounted
## Stufen 1–10 eines Helden im Normalmodus: Erfahrung, Freischaltung, Ausbilden für Gold und die Helden-Karten.
## Auf jeder Stufe ohne neue Fähigkeit wird der Platz einer Karte frei (2 Angriff, 4 Q, 6 E, 8 Aura, 9 R),
## auf Stufe 10 der des Meisterstücks.
## Werte: Werte.HELD_STUFEN, Werte.HELD_MEISTER. Gehört dem Kommandanten (kommandant.stufen), im Brakk-Modus gibt es ihn nicht.
## Schaden und Leben sind immer Grundwert × Stufenfaktor; der Grundwert selbst wird nie geändert.

signal aufgestiegen(stufe: int)
signal geaendert

const PLAETZE := ["n", "q", "e", "aura", "r"]   # Reihenfolge in Menü und Kartenwahl
const KARTEN_PLAETZE := ["n", "q", "e", "aura", "r", "finale"]   # dazu das Meisterstück auf der höchsten Stufe

var held := "brakk"
var stufe := 1
var exp := 0.0              # gesammelt auf dieser Stufe
var kill_bonus := 0.0       # EXP aus Kills in dieser Runde (gedeckelt)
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


## Ab dieser Stufe darf für den Platz eine Karte gewählt werden.
static func karte_ab(platz: String) -> int:
	return int(Werte.HELD_STUFEN["karte"][platz])


func schaden_faktor() -> float:
	return float(Werte.HELD_STUFEN["grund"]) * (1.0 + float(Werte.HELD_STUFEN["schaden_je"]) * (stufe - 1))


func leben_faktor() -> float:
	return 1.0 + float(Werte.HELD_STUFEN["leben_je"]) * (stufe - 1)


## Erfahrung bis zur nächsten Stufe (0 = höchste Stufe erreicht).
func bedarf() -> float:
	return 0.0 if stufe >= hoechste() else float(Werte.HELD_STUFEN["exp"][stufe - 1])


## Erfahrung für die überlebte Runde `nr`.
static func runden_exp(nr: int) -> float:
	return float(Werte.HELD_STUFEN["runde_grund"]) + float(Werte.HELD_STUFEN["runde_je"]) * nr


## Eigener Kill in Runde `nr`, `taste` = mit Q, E oder R: kleiner Bonus bis zum Deckel der Runde.
func kill(nr: int, taste: bool) -> void:
	var w: Dictionary = Werte.HELD_STUFEN
	var menge := minf(float(w["kill_exp"]) * (float(w["kill_taste"]) if taste else 1.0), runden_exp(nr) * float(w["kill_hoechst"]) - kill_bonus)
	if menge > 0.0:
		kill_bonus += menge
		gib(menge)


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


## Stufe frei setzen (Sandbox, Tests). Karten, deren Stufe damit fehlt, fallen weg.
func setze(neu: int) -> void:
	stufe = clampi(neu, 1, hoechste())
	exp = 0.0
	for platz: String in meister.keys():
		if stufe < karte_ab(platz):
			_karten.erase(meister[platz])
			meister.erase(platz)
	geaendert.emit()


# ------------------------------------------------------------ Helden-Karten

func karten(platz: String) -> Array:
	return Werte.HELD_MEISTER[held][platz]


## Darf für diesen Platz jetzt eine Karte gewählt werden?
func karte_frei(platz: String) -> bool:
	return stufe >= karte_ab(platz) and not meister.has(platz)


## So viele Karten warten auf die Wahl.
func karten_offen() -> int:
	return KARTEN_PLAETZE.filter(karte_frei).size()


func wahl_offen() -> bool:
	return karten_offen() > 0


func waehle(platz: String, id: String) -> bool:
	if not karte_frei(platz):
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
	return {"figur": held, "stufe": stufe, "exp": snappedf(exp, 0.01), "meister": meister.duplicate(), "kurve": int(Werte.HELD_STUFEN["kurve"])}


func lade(d: Dictionary) -> void:
	if str(d.get("figur", held)) != held:
		return
	setze(int(d.get("stufe", 1)))
	exp = float(d.get("exp", 0.0))
	if int(d.get("kurve", 1)) < int(Werte.HELD_STUFEN["kurve"]) and bedarf() > 0.0:   # älterer Stand: gleicher Anteil auf der neuen Kurve
		exp *= bedarf() / float(Werte.HELD_STUFEN["exp_alt"][stufe - 1])
	exp = clampf(exp, 0.0, maxf(0.0, bedarf() - 0.01))
	meister.clear()
	_karten.clear()
	var m: Dictionary = d.get("meister", {})
	for platz: String in KARTEN_PLAETZE:
		if m.has(platz):
			waehle(platz, str(m[platz]))
	geaendert.emit()
