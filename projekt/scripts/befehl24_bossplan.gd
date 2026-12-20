class_name BefehlBossplan
extends RefCounted
## Befehl 24 – was rund um die Termine der Bosse geschieht, das Duell selbst ausgenommen (`o24.herausforderer.plan`):
## Der Termin legt nur fest, wann „Herausforderer bereit“ frühestens beginnt (boss_bereit_vor davor). Dann kommt keine neue
## Welle, und alle Jäger, Eliten und HQ-Gänger ziehen sich kämpfend in den Schild zurück; Besatzungen der Fabriken bleiben
## auf ihren Posten. Sobald keiner von ihnen mehr Kontakt zu Brakk hat (frühestens boss_rueckzug_min, spätestens
## boss_rueckzug_max nach Beginn), kommt ohne weitere Pause die Ansage und mit ihr der Kampfplatz.
## Mit dem Schließen der Kuppel räumt sich die Karte: wer dann noch unterwegs ist, geht zurück in den Schild, der
## Einnahme-Ring sinkt auf 0. Während des Duells kommt niemand, danach ist noch boss_ruhe_sek Ruhe.

const KONTAKT_FELDER := 12.0   # Felder: so nah an Brakk hat ein Jäger Kontakt …
const KONTAKT_SEK := 3.0       # … oder so lange nach dem letzten Treffer zwischen beiden

const MEIDEN_FELDER := 6.0     # Felder um Brakk, die der Rückweg möglichst meidet
const SCHRITT_FELDER := 4      # so weit voraus liegt das nächste Wegziel beim Rückzug …
const VORAUS_FELDER := 6       # … und so weit voraus darf der Weg nicht näher an Brakk heranführen …
const NAEHER_FELDER := 0.5     # … als um so viel
const WEICH_FELDER := 5        # so weit sucht einer, dem Brakk den Rückweg versperrt, ein Feld weiter weg …
const WEICH_SEK := 1.0         # … und so oft neu

const HEIM_TAKT := 0.1         # höchstens alle so viele Sekunden beamt einer zurück
const HEIM_SICHT := 18.0       # Felder: näher und in Sicht läuft er, statt vor Brakks Augen zu verschwinden …
const HEIM_BLIND := 1.5        # … beim Rückzug vor der Ansage erst, wenn Brakk ihn so lange nicht gesehen hat …
const FEST_SEK := 2.0          # … oder wenn er so lange nicht mehr wegkommt (auch vor Brakks Augen) …
const HEIM_MAX := 25.0         # … aber höchstens so lange
const RING_LEER_SEK := 4.0     # so schnell sinkt ein voller Einnahme-Ring auf 0

var h: NemesisHerausforderer
var o24: Order24
var bereit := false            # die Phase läuft (bis zum Auftritt)
var bereit_seit := 0.0         # Beginn der Phase
var rueckzug := false          # die Jagdtrupps ziehen sich kämpfend zurück (bis die Kuppel sich schließt)
var auftritt_um := -1.0        # ab der Ansage: dann kommt er
var _schuss := {}              # Einheit-ID -> Zeit des letzten Treffers zwischen ihr und Brakk
var _takt := 0.0
var _heim := {}                # Einheit-ID -> seit wann Brakk ihn nicht sieht (INF = sieht ihn): auf dem Rückweg in den Schild
var _heim_t := 0.0
var _heim_takt := 0.0
var _drin := Karte.KEINE       # Feld im Schild, zu dem alle zurücklaufen
var _weich := {}               # Einheit-ID -> {"z", "bis"}: Ausweichfeld, wenn Brakk den Rückweg versperrt
var _fest := {}                # Einheit-ID -> [Lage, seit wann (_heim_t)]


func _init(p_h: NemesisHerausforderer) -> void:
	h = p_h
	o24 = h.o24


## Der nächste Termin (INF = keiner mehr). Im Lauf zählt nur der Beginn der Phase davor (bereit_ab), nicht er selbst.
func termin() -> float:
	return float(h.zeiten[h.naechste]) if h.naechste < h.zeiten.size() and not o24.geheim else INF


## Frühester Beginn der nächsten Phase „bereit“.
func bereit_ab() -> float:
	return termin() - o24.wf("boss_bereit_vor")


## Je Bild, solange kein Boss angesagt ist.
func weiter(dt: float) -> void:
	if o24.arena != null:
		return
	if not bereit:
		if o24.zeit < bereit_ab():
			return
		bereit = true
		bereit_seit = o24.zeit
		h.vormerken()
		_takt = 0.0
		_heim.clear()
		_weich.clear()
		_fest.clear()
		_heim_takt = 0.0
		_heim_t = 0.0
		rueckzug = true
		_drin = _feld_im_schild()
		h.protokoll.append({"was": "bereit", "bei": o24.zeit, "termin": termin()})
		o24.spiel.melde(Sprache.t("Sonde 7: „Alle zurück in den Schild. Jetzt kommt mein Herausforderer.“"), 6.0)
		Ton.spiele(o24.spiel, "funkspruch")


## Je Bild von „bereit“ bis zum Schließen der Kuppel, auch während der Ansage.
func rueckzug_weiter(dt: float) -> void:
	if bereit:
		o24.alarm.clear()   # die Besatzungen bleiben auf ihren Posten
	if not rueckzug:
		return
	_takt -= dt
	if _takt <= 0.0:
		_takt = 1.0   # jede Sekunde, damit auch Nachzügler mitkommen
		o24.hqgang.aufloesen()
		for e: Einheit in jaeger() + _nachtragende():
			if not _heim.has(e.get_instance_id()):
				_heimrufen(e)
	heimwaerts(dt)


func zieht_zurueck(e: Einheit) -> bool:
	return rueckzug and _heim.has(e.get_instance_id())


## Darf Sonde 7 ihn jetzt ansagen? In der Bossarena zum Termin, sonst sobald Brakk frei ist.
func ansage_frei() -> bool:
	if o24.arena != null:
		return o24.zeit >= termin() - h.ansage_sek
	var seit := o24.zeit - bereit_seit
	return bereit and (seit >= o24.wf("boss_rueckzug_max") or (seit >= o24.wf("boss_rueckzug_min") and kontakte().is_empty()))


func angesagt() -> void:
	auftritt_um = o24.zeit + h.ansage_sek


func auftritt() -> void:
	bereit = false
	rueckzug = false


## Duell vorbei: die nächste Phase „bereit“ beginnt frühestens boss_abstand_min danach.
func duell_ende() -> void:
	if o24.arena == null and h.naechste < h.zeiten.size():
		h.zeiten[h.naechste] = maxf(float(h.zeiten[h.naechste]), o24.zeit + o24.wf("boss_abstand_min") + o24.wf("boss_bereit_vor"))


# ------------------------------------------------------------------ Rückzug

## Einer macht sich auf den Weg in den Schild.
func _heimrufen(e: Einheit) -> void:
	var id := e.get_instance_id()
	_heim[id] = INF
	if o24.nemesis.faehigkeiten != null and o24.nemesis.faehigkeiten._zust.has(id):   # eine laufende Fähigkeit hielte ihn fest
		o24.nemesis.faehigkeiten._zust.erase(id)
		e.halt = false
	if rueckzug:
		o24.zangenwerk._losschicken(e)   # auch herunter vom Wall
	elif e.zustand == Einheit.Zustand.BODEN:
		e._plan_in = 0.0
		e._punkte.clear()


## Dort kommen die Wellen heraus, und dorthin gehen alle zurück.
func _feld_im_schild() -> Vector2i:
	for f: Vector2i in o24.spiel.fabriken:
		if not o24.fabrik_hp.has(f) and str(o24.spiel.fabriken[f]["typ"]) != "pilot":
			return o24.startfeld(o24.karte.mitte(f))
	return Karte.KEINE


## Wohin läuft einer beim Rückzug: zum nächsten Ausgang des Schilds und hinein, aber nie auf Brakk zu. Steht Brakk im Weg,
## weicht er vor ihm aus, bis er außer Sicht ist. Zurück kommt ein nahes Feld auf diesem Weg.
func ziel(e: Einheit) -> Vector2i:
	var k: Kommandant = o24.spiel.kommandant
	var hier := o24.karte.zelle_bei(e.position)
	var heim := o24._erreichbar_nahe(_drin if _drin != Karte.KEINE else e.fabrik_zelle, hier)
	if k == null:
		return heim
	if heim == hier:   # kein Weg in den Schild
		return _ausweichen(e, k, hier)
	var weg := o24.zangenwerk._weg_mit_strafe(hier, heim, _um_brakk(k))
	if weg.is_empty() or _fuehrt_heran(weg, e, k):
		return _ausweichen(e, k, hier)
	for i in range(mini(SCHRITT_FELDER, weg.size() - 1), 0, -1):
		if o24.karte.ist_frei(weg[i]):
			return weg[i]
	return heim


func _um_brakk(k: Kommandant) -> Array[Vector2i]:
	var aus: Array[Vector2i] = []
	var bz := o24.karte.zelle_bei(k.position)
	var r := ceili(MEIDEN_FELDER)
	for dy in range(-r, r + 1):
		for dx in range(-r, r + 1):
			if Vector2(dx, dy).length() <= MEIDEN_FELDER:
				aus.append(bz + Vector2i(dx, dy))
	return aus


## Bringt der Anfang dieses Wegs die Truppe näher an Brakk?
func _fuehrt_heran(weg: Array[Vector2i], e: Einheit, k: Kommandant) -> bool:
	var hier := o24.karte.mitte(o24.karte.zelle_bei(e.position))
	var d := minf(e.position.distance_to(k.position), hier.distance_to(k.position)) - NAEHER_FELDER * Werte.ZELLE
	for i in range(1, mini(VORAUS_FELDER, weg.size())):   # 0 = das eigene Feld
		var da := o24.karte.mitte(weg[i]).distance_to(k.position)
		if da < d and da < KONTAKT_FELDER * Werte.ZELLE:
			return true
	return false


func _ausweichen(e: Einheit, k: Kommandant, hier: Vector2i) -> Vector2i:
	var id := e.get_instance_id()
	var w: Dictionary = _weich.get(id, {})
	if not w.is_empty() and o24.zeit < float(w["bis"]) and hier != (w["z"] as Vector2i):
		return w["z"]
	var karte := o24.karte
	var d := e.position.distance_to(k.position)
	var kand: Array = []
	for dy in range(-WEICH_FELDER, WEICH_FELDER + 1):
		for dx in range(-WEICH_FELDER, WEICH_FELDER + 1):
			var z := hier + Vector2i(dx, dy)
			if z != hier and karte.in_karte(z) and z.x >= Werte.ZONE_SPALTEN and karte.ist_begehbar(z) and karte.ist_frei(z) and karte.mitte(z).distance_to(k.position) > d:
				kand.append([karte.mitte(z).distance_to(k.position), z])
	kand.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) > float(b[0]))
	var bestes := hier
	for a: Array in kand.slice(0, 30):
		var z: Vector2i = a[1]
		var weg := karte.einheiten_weg(hier, z)
		if weg.is_empty() or weg.size() > 3 * WEICH_FELDER or _fuehrt_heran(weg, e, k):
			continue
		if bestes == hier:
			bestes = z
		if not karte.sicht_frei(karte.mitte(z), k.position):
			bestes = z   # außer Sicht: von dort beamt er heim
			break
	_weich[id] = {"z": bestes, "bis": o24.zeit + WEICH_SEK}
	return bestes


# ------------------------------------------------------------------ Die Karte wird leer

## Die Kuppel schließt sich: alle Jagdtrupps zurück in den Schild. Was der Boss später selbst ruft, zählt nicht dazu.
func raeumen() -> void:
	rueckzug = false
	_heim.clear()
	_heim_t = 0.0
	o24._wartend = 0
	o24.alarm.clear()
	o24.hqgang.aufloesen()
	for e: Einheit in jaeger() + _nachtragende():
		_heimrufen(e)
	h.protokoll.append({"was": "geraeumt", "bei": o24.zeit, "zahl": _heim.size()})


func auf_heimweg() -> bool:
	return not _heim.is_empty()


## Je Bild beim Rückzug und solange der Fahrplan ruht: wen Brakk nicht sieht, der beamt zurück; wer den Schild erreicht,
## ist weg. Der Einnahme-Ring leert sich erst mit der Kuppel.
func heimwaerts(dt: float) -> void:
	if not rueckzug and not o24.hq_eingenommen and o24.vorstoss_anteil > 0.0:
		o24.hqgang.stand = "sinkt"   # sprache: fest
		o24.vorstoss_anteil = maxf(0.0, o24.vorstoss_anteil - dt / RING_LEER_SEK)
	if _heim.is_empty():
		return
	_heim_t += dt
	_heim_takt -= dt
	var k: Kommandant = o24.spiel.kommandant
	for id: int in _heim.keys():
		var x: Variant = instance_from_id(id)
		if not Nemesis.lebt(x):
			_heim.erase(id)
			continue
		var e := x as Einheit
		if e.position.distance_to(o24.schild_mitten[0]) <= (Order24.SCHILD_RADIUS + 0.5) * Werte.ZELLE:
			_heim.erase(id)
			o24.nemesis._wegbeamen(e, false)
			continue
		if _heim_takt > 0.0:
			continue
		if _in_sicht(e, k):
			_heim[id] = INF
		elif is_inf(float(_heim[id])):
			_heim[id] = _heim_t
		if (not rueckzug and _heim_t > HEIM_MAX) or (rueckzug and _sitzt_fest(e)) or (_heim_t - float(_heim[id]) >= (HEIM_BLIND if rueckzug else 0.0)):
			_heim_takt = HEIM_TAKT
			_heim.erase(id)
			o24.nemesis._wegbeamen(e)
	if _heim_takt <= 0.0:
		_heim_takt = HEIM_TAKT


## Kommt er seit FEST_SEK nicht mehr vom Fleck (in die Ecke gedrängt oder ohne Weg in den Schild)?
func _sitzt_fest(e: Einheit) -> bool:
	var f: Array = _fest.get_or_add(e.get_instance_id(), [e.position, _heim_t])
	if e.position.distance_to(f[0]) > 0.5 * Werte.ZELLE:
		_fest[e.get_instance_id()] = [e.position, _heim_t]
		return false
	return _heim_t - float(f[1]) >= FEST_SEK


func _in_sicht(e: Einheit, k: Kommandant) -> bool:
	return k != null and e.position.distance_to(k.position) <= HEIM_SICHT * Werte.ZELLE and o24.karte.sicht_frei(e.position, k.position)


## Kommen gerade keine Wellen (Phase vor dem Boss, Ansage, Duell)?
func haelt_wellen() -> bool:
	return bereit or h.laeuft()


func schuss(id: int) -> void:
	_schuss[id] = o24.zeit


## Jäger mit Kontakt zu Brakk.
func kontakte() -> Array:
	var k: Kommandant = o24.spiel.kommandant
	return (jaeger() + _nachtragende()).filter(func(e: Einheit) -> bool:
		return e.position.distance_to(k.position) <= KONTAKT_FELDER * Werte.ZELLE or o24.zeit - float(_schuss.get(e.get_instance_id(), -INF)) <= KONTAKT_SEK)


## Alle lebenden Jäger, Eliten und HQ-Gänger. Besatzungen zählen nicht.
func jaeger() -> Array:
	var aus: Array = []
	for t: Dictionary in o24.trupps:
		aus.append_array((t["mitglieder"] as Array).filter(func(x: Variant) -> bool: return Nemesis.lebt(x)))
	return aus


## Nachtragende, die Brakk ohne Trupp hinterherlaufen (nemesis.marschziel).
func _nachtragende() -> Array:
	var aus: Array = []
	for id: int in o24.nemesis._person_von:
		var x: Variant = instance_from_id(id)
		if not Nemesis.lebt(x) or o24.jaeger.has(id) or str((o24.nemesis._person_von[id] as Dictionary).get("schwaeche", "")) != "nachtragend":
			continue
		var e := x as Einheit
		if e.zustand == Einheit.Zustand.BODEN and not e.has_meta("herausforderer") and not o24._ist_innen(e):
			aus.append(e)
	return aus


## Sekunden bis zum Auftritt (spätestens, solange die Ansage noch wartet).
func rest() -> float:
	return maxf(0.0, (auftritt_um if h.zustand == "angesagt" else bereit_seit + o24.wf("boss_rueckzug_max") + h.ansage_sek) - o24.zeit)


## Balken unter der Uhr, 0..1 vom Beginn des Rückzugs bis zum Auftritt.
func anteil() -> float:
	return clampf(1.0 - rest() / maxf(1.0, o24.wf("boss_rueckzug_max") + h.ansage_sek), 0.0, 1.0)


func zeigt() -> bool:
	return bereit and h.zustand != "duell"


func zeile() -> String:
	return Sprache.t("Der Technoclan zieht sich zurück – der Herausforderer kommt")
