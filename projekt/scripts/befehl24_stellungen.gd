class_name BefehlStellungen
extends RefCounted
## Stellungen der Fabriken in Befehl 24 (`o24.stellungen`): ihre Besatzung reicht weiter, hält mehr aus und trifft
## härter als dieselbe Truppe am Boden. Dazu die Sicht dieser Stellungen und die Nachbesetzung.
## Sicht: über das eigene Feld und die damit verbundenen Wälle des eigenen Lagers hinweg, fremde Wallblöcke verdecken.
## Wird eine Stellung von jemandem beschossen, den sie so nicht sieht, meldet sie ihn: Kurz darauf zählt für das ganze
## Lager die echte Schusslinie mit Höhe – wer über die Wallkronen trifft, wird auf demselben Weg getroffen.

const TAKT := 0.25
const MUENDUNG := 0.45   # Felder über der Wallkrone (wie Einheit._auf_brakk)

var o24: Order24
var gemeldet := {}             # Fabrik -> bis wann ihr Lager den Schützen kennt
var nachbesetzt := 0           # so viele Läufer kamen außer der Reihe (Prüfung, Messung)
var _lager := {}               # Stellung -> Fabrik; bleibt, wenn die Fabrik fällt und oben noch jemand steht
var _offen: Array = []         # geräumte Stellungen: {"s": Stellung, "f": Fabrik, "ab": Zeit}
var _takt := 0.0


func _init(e: Order24) -> void:
	o24 = e


func weiter(dt: float) -> void:
	_nachbesetzen()
	_takt -= dt
	if _takt > 0.0:
		return
	_takt = TAKT
	for x: Variant in o24.spiel.einheiten:
		if is_instance_valid(x) and x != o24.spiel.kommandant:
			_werte_setzen(x as Einheit)


## Zu welcher Fabrik gehört die Stellung? KEINE = zu keiner (etwa aus der Formation).
func lager(s: Vector2i) -> Vector2i:
	var f := o24.lager_von(s)
	if f != Karte.KEINE:
		_lager[s] = f
	return _lager.get(s, Karte.KEINE)


## Steht diese Truppe in einer Fabrik-Stellung?
func besetzt(e: Einheit) -> bool:
	return e.zustand == Einheit.Zustand.AUF_POSTEN and o24.karte.ausbau.get(e.posten_zelle, Karte.FREI) == Karte.STELLUNG and lager(e.posten_zelle) != Karte.KEINE


## Reichweite, Leben und Schaden gelten nur, solange die Truppe oben steht. Der Aufschlag frueh_leben steckt schon im
## Leben jeder neuen Truppe (Order24.leben_mal) und kommt hier nicht noch einmal dazu.
func _werte_setzen(e: Einheit) -> void:
	var an := besetzt(e)
	if an == e.has_meta("stellung_plus"):
		return
	if an:
		var plus := o24.wf("stellung_weite_plus")
		if e.truppe_typ == "scharfschuetze":   # so weit wie Brakks Grundschuss und etwas mehr, damit er nicht gefahrlos farmt
			plus = maxf(plus, EgoModus.SCHUSS_WEITE + o24.wf("stellung_scharf_vor") - float(e.daten["reichweite"]) - Werte.stellung_bonus(e.daten))
		e.set_meta("stellung_plus", {"weite": plus, "leben": o24.wf("stellung_leben_mal"), "schaden": o24.wf("stellung_schaden_mal")})
	var p: Dictionary = e.get_meta("stellung_plus")
	var mal := 1.0 if an else -1.0
	e.daten = e.daten.duplicate()
	e.daten["reichweite"] = float(e.daten["reichweite"]) + float(p["weite"]) * mal
	e.daten["schaden"] = float(e.daten["schaden"]) * pow(float(p["schaden"]), mal)
	e.max_leben *= pow(float(p["leben"]), mal)
	e.leben *= pow(float(p["leben"]), mal)
	if not an:
		e.remove_meta("stellung_plus")


## Ein Scharfschütze in einer Fabrik-Stellung zielt auf Brakk: immer mit Laserpunkt vor dem Schuss, auch mit den
## Fähigkeiten Durchschuss und Zielmarkierung (die treffen sonst ohne Ansage).
func mit_ansage(e: Einheit, ziel: Variant) -> bool:
	return ziel == o24.brakk_ziel and e.truppe_typ == "scharfschuetze" and besetzt(e)


# ------------------------------------------------------------------ Sicht

## karte.sicht_von_wall für Stellungen in Befehl 24.
func sicht(wall: Vector2i, von: Vector2, nach: Vector2) -> bool:
	if _sieht(wall, von, nach):
		return true
	var f := lager(wall)
	return f != Karte.KEINE and float(gemeldet.get(f, -1.0)) >= o24.zeit and _schusslinie(wall, von, nach)


## Feld des Ziels; Brakk oben auf einem Wall zählt mit dem Wall, auf dem er steht (seine Position liegt etwas darüber).
func _zielfeld(nach: Vector2) -> Vector2i:
	var k: Kommandant = o24.spiel.kommandant
	return k.posten_zelle if k != null and k.oben and nach == k.position and k.posten_zelle != Karte.KEINE else o24.karte.zelle_bei(nach)


func _sieht(wall: Vector2i, von: Vector2, nach: Vector2) -> bool:
	if o24.lichtwand_schnitt(von, nach) != Vector2.INF:
		return false
	var karte := o24.karte
	var ziel := _zielfeld(nach)
	var ziel_oben: bool = karte.feld.get(ziel, Karte.FREI) == Karte.WALL   # Höhe gegen Höhe: Wälle verdecken nicht
	var f := lager(wall)
	var stueck := karte.stueck_nr(wall)
	for z in _felder(von, nach):
		if z == ziel or z == wall:
			continue
		if karte.sperrt_sicht(z):
			return false
		if karte.feld.get(z, Karte.FREI) == Karte.WALL and not ziel_oben:
			if f == Karte.KEINE or karte.stueck_nr(z) != stueck or maxi(absi(z.x - f.x), absi(z.y - f.y)) > Order24.LAGER_RADIUS:
				return false
	return true


## Freie Linie von der Mündung zu Brakks Augen, mit Wallhöhen.
func _schusslinie(wall: Vector2i, von: Vector2, nach: Vector2) -> bool:
	if o24.lichtwand_schnitt(von, nach) != Vector2.INF:
		return false
	var karte := o24.karte
	var h: float = o24.spiel.hd.H if o24.spiel.hd != null else 0.8
	var ziel := _zielfeld(nach)
	var fuss: float = h if karte.feld.get(ziel, Karte.FREI) == Karte.WALL else 0.0
	var n := int(von.distance_to(nach) / 4.0) + 1
	for i in range(1, n):
		var z := karte.zelle_bei(von.lerp(nach, float(i) / n))
		if z == wall or z == ziel:
			continue
		if karte.sperrt_sicht(z) or (karte.feld.get(z, Karte.FREI) == Karte.WALL and lerpf(h + MUENDUNG, fuss + EgoModus.AUGE, float(i) / n) <= h):
			return false
	return true


func _felder(von: Vector2, nach: Vector2) -> Array[Vector2i]:
	var aus: Array[Vector2i] = []
	var n := int(von.distance_to(nach) / 4.0) + 1
	for i in range(1, n):
		var z := o24.karte.zelle_bei(von.lerp(nach, float(i) / n))
		if aus.is_empty() or aus[-1] != z:
			aus.append(z)
	return aus


## Brakk hat eine Stellung getroffen: Sieht sie ihn nicht, meldet sie ihn ihrem Lager.
func beschossen(e: Einheit) -> void:
	var k: Kommandant = o24.spiel.kommandant
	if k != null and besetzt(e) and not _sieht(e.posten_zelle, e.position, k.position):
		gemeldet[lager(e.posten_zelle)] = o24.zeit + o24.wf("stellung_melde_sek")


# ------------------------------------------------------------------ Nachbesetzung

## Eine Truppe fällt (noch in ihrer Stellung): die Fabrik schickt nach besetz_verzug einen Läufer.
func gefallen(e: Einheit) -> void:
	if besetzt(e):
		_offen.append({"s": e.posten_zelle, "f": lager(e.posten_zelle), "ab": o24.zeit + o24.wf("besetz_verzug")})


## Je Fabrik ein Läufer auf einmal. Steht schon wieder jemand oben oder ist die Fabrik lahm oder weg, kommt keiner.
func _nachbesetzen() -> void:
	var noch: Array = []
	var dran := {}
	for o: Dictionary in _offen:
		var f: Vector2i = o["f"]
		if o24.zeit < float(o["ab"]) or dran.has(f):
			noch.append(o)
			continue
		if not o24.fabrik_hp.has(f) or not o24.spiel.fabriken.has(f) or o24.karte.ausgefallen.has(f) \
				or o24.karte.ausbau.get(o["s"], Karte.FREI) != Karte.STELLUNG or is_instance_valid(o24.karte.posten.get(o["s"])):
			continue
		var fb: Dictionary = o24.spiel.fabriken[f]
		# wer mit einem Jagdtrupp fort ist, hält keinen Platz im Lager mehr besetzt
		fb["einheiten"] = (fb["einheiten"] as Array).filter(func(x: Variant) -> bool: return is_instance_valid(x) and not o24.jaeger.has((x as Node).get_instance_id()))
		if (fb["einheiten"] as Array).size() < o24.truppen_limit(f):
			fb["timer"] = maxf(float(fb["timer"]), o24.produktion_sek())
			nachbesetzt += 1
			dran[f] = true
	_offen = noch
