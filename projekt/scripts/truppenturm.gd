class_name Truppenturm
extends Node2D
## Truppenturm im Normalmodus (Irrtürmer; auch Sandbox und Phantom-Verteidigung).
## Kindknoten von main.gd (`spiel.truppenturm`), main ruft je Kampftakt `tick`, am Rundenende `runde_ende`.
## Im Brakk-Mode und in Befehl 24 bleibt alles beim alten Werkschutz (turmfeuer.gd `_truppenturm`).
##   - Besatzung: „gunner“ Technogunner (Stufe 1: 1, Stufe 2: 2, Kaserne: 5) und „pilot“ 1 Pilot (kämpft nicht).
##   - Der Turm schießt selbst: je Gunner im Turm ein Lauf, je Lauf ein Schuss im Takt eines Technogunners der
##     Turmstufe (Abklingzeit / Treffer je Angriff), mit dessen Schaden. Leer = schweigt. Ausfall wie bisher.
##   - Ausbau „Werkstatt-Pilot“ (Karte.turm_werkstatt): Der Pilot läuft über zusammenhängende Erdwälle (nie über ein
##     Feld des Gegnerwegs) zu Türmen bis TRUPPENTURM_WERKSTATT.weite: lahm → nach reparatur_sek wieder an, sonst heilt er
##     Drohnenschaden. Auf der Mauer ist er eine Einheit wie in einer Stellung (Gegner können ihn treffen).
##   - Stufe 4 „Wandelturm“: wird ein Checkpoint bis wandel_felder bedroht, geht der Turm als Koloss (eine Einheit mit
##     dem Turmleben) dorthin, kämpft mit seinen Läufen und kehrt zurück; fällt er, steht er nächste Runde wieder.
## Figuren, die dieser Knoten steuert (Pilot auf der Mauer, Koloss), sind Einheiten mit `halt = true` (wie bei den
## Nemesis-Fähigkeiten): einheit.gd tut dann nichts mit ihnen, Gegner greifen sie aber an wie jede andere Einheit.

const NACHBARN: Array[Vector2i] = [Vector2i.LEFT, Vector2i.UP, Vector2i.DOWN, Vector2i.RIGHT]
# Platzhalter-Farben aus assets/neu/STIL.md (Palette)
const F_DUNKEL := Color("1b1a28")
const F_STEIN := Color("464841")
const F_HELL := Color("eed7d1")
const F_WERK := Color("e8945a")
const F_LEBEN := Color("257c4e")

var spiel: Node
var karte: Karte
var effekte: Effekte
var tuerme: Dictionary = {}    # Turm-Zelle -> Zustand (siehe _neu)
var zaehler: Dictionary = {}   # Ereignisse für Tests und Bericht (salve, laeufe, reparatur, heilung, koloss_los, …)
var _zeit := 0.0


func richte_ein(s: Node) -> void:
	spiel = s
	karte = s.karte
	effekte = s.effekte
	z_index = 2


## Gilt der neue Truppenturm? (nicht im Brakk-Mode und nicht in Befehl 24)
func an() -> bool:
	return not spiel.brakk_modus and spiel.order24 == null


func _zaehle(was: String, n: int = 1) -> void:
	zaehler[was] = int(zaehler.get(was, 0)) + n


func _neu() -> Dictionary:
	return {"drin": 0, "einheiten": [], "timer": 0.0, "ruhe": 0.0, "schuss": 0.0,
		"pilot": "drin", "pilot_e": null, "pilot_timer": 0.0, "pilot_weg": [], "pilot_i": 0, "rep": Karte.KEINE, "rep_zeit": 0.0, "pilot_suche": 0.0,
		"koloss": null, "k": "", "k_weg": [], "k_i": 0, "k_ziel": Karte.KEINE, "k_ruhe": 0.0,
		"anim": "", "anim_t": 0.0, "anim_von": Vector2.ZERO, "anim_nach": Vector2.ZERO}   # Verwandlung raus/rein


## Plätze für Technogunner (= Läufe) im Turm auf `z`.
func gunner_max(z: Vector2i) -> int:
	return int(karte.turm_wert(z, "gunner", 1))


func wahl4(z: Vector2i) -> String:
	return str(karte.turm_stufe4.get(z, "")) if int(karte.turm_stufe.get(z, 1)) >= 4 else ""


func ist_werkstatt(z: Vector2i) -> bool:
	return karte.turm_werkstatt.has(z)


## Ist der Turm auf `z` gerade als Koloss unterwegs (oder gefallen)?
func unterwegs(z: Vector2i) -> bool:
	return tuerme.has(z) and str(tuerme[z]["k"]) != ""


# ---------------------------------------------------------------- Takt

func tick(delta: float) -> void:
	if not an():
		return
	_zeit += delta
	for z: Vector2i in tuerme.keys():
		if karte.ausbau.get(z, Karte.FREI) != Karte.TURM or str(karte.turm_art.get(z, "")) != "truppen":
			_aufloesen(z)
	for z: Vector2i in karte.ausbau:
		if karte.ausbau[z] == Karte.TURM and str(karte.turm_art.get(z, "")) == "truppen":
			_turm(z, delta)
	queue_redraw()


func _turm(z: Vector2i, delta: float) -> void:
	var neu := not tuerme.has(z)
	var w: Dictionary = tuerme.get(z, _neu())
	tuerme[z] = w
	var hoechst := gunner_max(z)
	karte.werkschutz_max[z] = hoechst
	if neu:
		w["drin"] = hoechst   # frisch gebaut: voll besetzt
	var liste: Array = (w["einheiten"] as Array).filter(func(e: Variant) -> bool: return _lebt(e))
	w["einheiten"] = liste
	var drin := mini(int(w["drin"]), hoechst)
	var weg := str(w["k"]) != ""
	if not weg and not karte.turm_aktiv(z):
		w["drin"] = drin
		karte.werkschutz_zahl[z] = drin
		return   # lahm oder ohne Stütze: Besatzung wartet, niemand kommt nach
	# Nachschub: Gefallene kommen im Turm nach (Gunner und Pilot)
	var nachschub := float(karte.turm_wert(z, "nachschub", 1.0))
	if drin + liste.size() >= hoechst:
		w["timer"] = 0.0
	else:
		w["timer"] = float(w["timer"]) + delta * nachschub
		if float(w["timer"]) >= Werte.PRODUKTION_SEK:
			w["timer"] = 0.0
			drin += 1
			effekte.flaeche(_ort(z, w), Werte.ZELLE * 0.5, Color(Werte.TURMARTEN["truppen"]["farbe"]))
	if str(w["pilot"]) == "weg" and not _lebt(w["pilot_e"]):
		w["pilot"] = "tot"
		w["pilot_e"] = null
		w["rep"] = Karte.KEINE
		_zaehle("pilot_gefallen")
	if str(w["pilot"]) == "tot":
		w["pilot_timer"] = float(w["pilot_timer"]) + delta * nachschub
		if float(w["pilot_timer"]) >= Werte.PRODUKTION_SEK:
			w["pilot_timer"] = 0.0
			w["pilot"] = "drin"
	w["drin"] = drin
	if weg:
		_koloss(z, w, delta)
		karte.werkschutz_zahl[z] = int(w["drin"])
		return
	if wahl4(z) == "wandel" and Werte.WANDELTURM_AN:
		var cp_w := _bedrohter_cp(z, float(Werte.stufe4_eintrag("truppen", "wandel")["wandel_felder"]))
		if cp_w != Karte.KEINE and _koloss_los(z, w, cp_w):
			karte.werkschutz_zahl[z] = int(w["drin"])
			return
	else:
		_ausfall(z, w, delta)
	if ist_werkstatt(z):
		_pilot(z, w, delta)
	karte.werkschutz_zahl[z] = int(w["drin"])
	_salve(z, w, delta, karte.mitte(z) + Vector2(0, -14), z)


func _lebt(e: Variant) -> bool:
	return is_instance_valid(e) and not (e as Node).is_queued_for_deletion() and (e as Einheit).leben > 0.0 and spiel.einheiten.has(e)


func _ort(z: Vector2i, w: Dictionary) -> Vector2:
	return (w["koloss"] as Einheit).position if _lebt(w["koloss"]) else karte.mitte(z)


## Nächster bedrohter Checkpoint bis `weit` Felder (eingenommen oder ein Gegner steht darauf), sonst KEINE.
func _bedrohter_cp(z: Vector2i, weit: float) -> Vector2i:
	var bestes := Karte.KEINE
	var beste := INF
	for i in karte.checkpoints.size():
		var c: Vector2i = karte.checkpoints[i]
		var d := Vector2(c - z).length()
		if d > weit or d >= beste:
			continue
		var bedroht: bool = karte.cp_feind[i]
		if not bedroht:
			for g in spiel.gegner:
				if is_instance_valid(g) and karte.zelle_bei(g.position) == c:
					bedroht = true
					break
		if bedroht:
			beste = d
			bestes = c
	return bestes


# ---------------------------------------------------------------- Ausfall (wie der alte Werkschutz)

func _ausfall(z: Vector2i, w: Dictionary, delta: float) -> void:
	var liste: Array = w["einheiten"]
	var drin := int(w["drin"])
	var stufe := _truppenstufe(z)
	var cp := _bedrohter_cp(z, float(karte.turm_wert(z, "ausfall_felder", 4.0)))
	if cp != Karte.KEINE:
		w["ruhe"] = 0.0
		var raus := karte.freier_nachbar(z)
		if drin > 0 and raus != Karte.KEINE:
			_zaehle("ausfall")
		while drin > 0 and raus != Karte.KEINE:   # alle zugleich (Kaserne: Sturmtrupp)
			drin -= 1
			var e := Einheit.new()
			e.wach_turm = z
			e.wach_ziel = cp
			spiel.figuren.add_child(e)
			e.start(spiel, karte, "technogunner", z, stufe, "")
			e._schutz_rest = 0.0
			e.klon = true
			e.daten["name"] = "Werkschutz"   # sprache: fest (Kennung in den Einheitendaten, wird nicht angezeigt)
			e.max_leben *= float(karte.turm_wert(z, "leben_mal", 1.0))
			e.leben = e.max_leben
			e.position = karte.mitte(raus)
			e._punkte.clear()
			effekte.flaeche(e.position, Werte.ZELLE * 0.5, Color(Werte.TURMARTEN["truppen"]["farbe"]))
			spiel.einheiten.append(e)
			liste.append(e)
		for e: Einheit in liste:
			e.wach_ziel = cp
			e.wach_heim = false
	elif not liste.is_empty():
		w["ruhe"] = float(w["ruhe"]) + delta
		if float(w["ruhe"]) >= float(karte.turm_wert(z, "ausfall_ruhe", 3.0)):
			var heim := karte.freier_nachbar(z)
			for e: Einheit in liste.duplicate():
				e.wach_heim = true
				e.wach_ziel = heim
				var da := karte.zelle_bei(e.position)
				if heim == Karte.KEINE or da == heim or Vector2(da - z).length() <= 1.5 or float(w["ruhe"]) > 20.0:
					liste.erase(e)
					spiel.einheiten.erase(e)
					e.queue_free()
					drin = mini(gunner_max(z), drin + 1)
	w["drin"] = drin


func _truppenstufe(z: Vector2i) -> int:
	return 2 if int(karte.turm_stufe.get(z, 1)) >= 2 else 0   # Truppenstufe 2 = Wertepaket (wie bisher)


# ---------------------------------------------------------------- Läufe

## Je Gunner im Turm ein Lauf, je Lauf ein Schuss im Takt eines Technogunners der Turmstufe.
func _salve(z: Vector2i, w: Dictionary, delta: float, von: Vector2, von_wall: Vector2i) -> void:
	var laeufe := int(w["drin"])
	if laeufe <= 0:
		w["schuss"] = 0.0
		return   # leer: schweigt
	var rest := float(w["schuss"]) - delta * float(spiel.turm_takt(z))
	if rest > 0.0:
		w["schuss"] = rest
		return
	var d: Dictionary = Werte.einheit_daten("technogunner", _truppenstufe(z), "")
	var ziele := _ziele(von, float(karte.turm_wert(z, "reichweite")) * Werte.ZELLE, von_wall)
	if ziele.is_empty():
		w["schuss"] = 0.0
		return
	spiel.schadensquelle = "turm:truppen"
	spiel.schuetze = null
	spiel.schadensobjekt = z
	spiel.schuss_herkunft = von
	if spiel.turmbilder.has(z) and von_wall != Karte.KEINE:
		(spiel.turmbilder[z] as TurmBild).feuert((ziele[0] as Gegner).position)
	elif von_wall == Karte.KEINE and tuerme.has(z) and _lebt(tuerme[z]["koloss"]) and _koloss_blatt():
		var kk: Einheit = tuerme[z]["koloss"]
		kk._sprite.angriff(0.3)   # Rückstoßbilder des Wandelturms
		kk._sprite.flip_h = (ziele[0] as Gegner).position.x < kk.position.x
	Ton.am_ort(spiel, "turm_geschuetz", von, "tc-heavy")   # neuer Geschützklang
	var farbe := Color(Werte.TURMARTEN["truppen"]["farbe"])
	for i in laeufe:
		var g: Gegner = ziele[i % ziele.size()]
		if not is_instance_valid(g) or g.leben <= 0.0:
			continue
		var versatz := Vector2((float(i) - float(laeufe - 1) / 2.0) * 4.0, 0.0)
		spiel.schuss(von + versatz, g.position, farbe)
		g.nimm_schaden(float(d["schaden"]))
	_zaehle("salve")
	_zaehle("laeufe", laeufe)
	w["schuss"] = float(d["abklingzeit"]) / float(maxi(1, (d.get("schuss_bilder", [0]) as Array).size()))


## Gegner in Reichweite, sortiert wie „erste“ (Schildträger zuerst); vom Wall mit Wallsicht, sonst freie Sicht.
func _ziele(von: Vector2, weite: float, von_wall: Vector2i) -> Array:
	var liste: Array = []
	var grenze := weite * weite
	for g: Gegner in spiel.gegner:
		if not is_instance_valid(g) or g.leben <= 0.0 or von.distance_squared_to(g.position) > grenze or spiel._geschuetzt(g):
			continue
		if von_wall != Karte.KEINE:
			if not karte.sicht_von_wall(von_wall, von, g.position):
				continue
		elif not karte.sicht_frei(von, g.position):
			continue
		liste.append(g)
	liste.sort_custom(func(a: Gegner, b: Gegner) -> bool:
		if (a.rolle == "schild") != (b.rolle == "schild"):
			return a.rolle == "schild"
		return a.rest_weg() < b.rest_weg())
	return liste


# ---------------------------------------------------------------- Werkstatt-Pilot

## Kauf des Ausbaus „Werkstatt-Pilot“ (Turmmenü). Einmal je Turm, ab Stufe 1, nur zwischen den Wellen.
## Werkstatt-Stufe des Turms (0 = keine, 1..3).
func werkstatt_stufe(z: Vector2i) -> int:
	if not karte.turm_werkstatt.has(z):
		return 0
	var v: Variant = karte.turm_werkstatt[z]
	return clampi(int(v) if not (v is bool) else 1, 1, 3)


func _ww(z: Vector2i, schluessel: String) -> float:
	return float(Werte.werkstatt_wert(maxi(1, werkstatt_stufe(z)), schluessel, 0.0))


## Nächste Werkstatt-Stufe kaufen (8.12.: bis 3, jede erst ab der gleichen Turmstufe).
func kaufe_werkstatt(z: Vector2i) -> bool:
	if not an() or str(karte.turm_art.get(z, "")) != "truppen" or not spiel.ausbau_moeglich():
		return false
	var neu := werkstatt_stufe(z) + 1
	if neu > 3:
		return false
	if int(karte.turm_stufe.get(z, 1)) < neu:
		spiel.melde(tr("Werkstatt %d erst ab Turm-Stufe %d.") % [neu, neu])
		return false
	var preis := Werte.kosten_werkstatt(neu)
	if int(spiel.budget) < preis:
		spiel.melde(tr("Nicht genug Budget."))
		return false
	spiel._merke_bezahlt(z, "werkstatt", preis)
	spiel.budget -= preis
	karte.turm_werkstatt[z] = neu
	spiel._notiere({"a": "werkstatt", "x": z.x, "y": z.y, "stufe": neu})
	spiel.melde(tr("Truppenturm – %s: %s") % [tr(str(Werte.werkstatt_wert(neu, "name"))), tr(str(Werte.werkstatt_wert(neu, "text")))], 5.0)
	effekte.funken(karte.mitte(z), 3.0)
	karte.queue_redraw()
	return true


func _pilot(z: Vector2i, w: Dictionary, delta: float) -> void:
	match str(w["pilot"]):
		"drin":
			w["pilot_suche"] = float(w["pilot_suche"]) - delta
			if float(w["pilot_suche"]) > 0.0:
				return
			w["pilot_suche"] = 1.0
			var fund := _reparaturziel(z)
			if fund.is_empty():
				return
			var e := Einheit.new()
			e.wach_turm = z   # nimmt keine Batterie und keine Stellung (einheit.gd _suche_posten)
			spiel.figuren.add_child(e)
			e.start(spiel, karte, "pilot", z, 0, "")
			e.halt = true   # dieser Knoten steuert ihn
			e.klon = true
			e._schutz_rest = 0.0
			e.zustand = Einheit.Zustand.AUF_POSTEN   # auf der Mauer: getroffen wird er wie in einer Stellung
			e.position = karte.mitte(z) + Vector2(0, -12)
			e._punkte.clear()
			e.set_meta("werkstatt_pilot", z)
			spiel.einheiten.append(e)
			w["pilot_e"] = e
			w["pilot"] = "weg"
			w["rep"] = fund["ziel"]
			w["rep_zeit"] = 0.0
			w["pilot_weg"] = fund["weg"]
			w["pilot_i"] = 1
			_zaehle("pilot_los")
		"weg":
			var e: Einheit = w["pilot_e"]
			var ziel: Vector2i = w["rep"]
			var pweg: Array = w["pilot_weg"]
			var i := int(w["pilot_i"])
			# Weg kaputt (Erdwall weg)? Neu über die Wälle suchen – zum Ziel oder heim.
			if i < pweg.size() and karte.inhalt(pweg[i]) != Karte.WALL:
				var hier := karte.zelle_bei(e.position)
				var neu := _wall_weg(hier, ziel if ziel != Karte.KEINE else z)
				if neu.is_empty():
					neu = _wall_weg(hier, z)
					ziel = Karte.KEINE
					w["rep"] = Karte.KEINE
				if neu.is_empty():
					_pilot_heim(z, w, true)   # abgeschnitten: zurück in den Turm (der Platz ist weg)
					return
				pweg = neu
				w["pilot_weg"] = neu
				i = 1
			if i < pweg.size():
				var punkt := karte.mitte(pweg[i]) + Vector2(0, -12)
				var schritt := float(e.daten["tempo"]) * Werte.ZELLE * delta
				e._sprite.bewegt(true)
				if e.position.distance_to(punkt) <= schritt:
					e.position = punkt
					w["pilot_i"] = i + 1
				else:
					e.position += (punkt - e.position).normalized() * schritt
				return
			e._sprite.bewegt(false)
			if ziel == Karte.KEINE:
				_pilot_heim(z, w, false)   # daheim angekommen
				return
			if _arbeite(ziel, w, delta):
				return
			# fertig: nächstes Ziel von hier aus, sonst heim
			var fund := _reparaturziel(z, karte.zelle_bei(e.position))
			if not fund.is_empty():
				w["rep"] = fund["ziel"]
				w["rep_zeit"] = 0.0
				w["pilot_weg"] = fund["weg"]
				w["pilot_i"] = 1
				return
			w["rep"] = Karte.KEINE
			var heim := _wall_weg(karte.zelle_bei(e.position), z)
			if heim.is_empty():
				_pilot_heim(z, w, true)
				return
			w["pilot_weg"] = heim
			w["pilot_i"] = 1


## Am Zielturm: lahm → nach reparatur_sek wieder an; sonst Drohnenschaden heilen. true = noch zu tun.
func _arbeite(t: Vector2i, w: Dictionary, delta: float) -> bool:
	if karte.ausbau.get(t, Karte.FREI) != Karte.TURM:
		return false
	if karte.turm_lahm(t):
		w["rep_zeit"] = float(w["rep_zeit"]) + delta
		if float(w["rep_zeit"]) >= _ww(_heim(w), "reparatur_sek"):
			karte.turm_schaden.erase(t)
			_ueberhole(_heim(w), t)
			effekte.funken(karte.mitte(t), 3.0)
			karte.queue_redraw()
			_zaehle("reparatur")
			return false
		return true
	var schaden := float(karte.turm_schaden.get(t, 0.0))
	if schaden <= 0.0:
		return false
	schaden -= _ww(_heim(w), "heilung") * delta
	_zaehle("heilung")
	if schaden <= 0.0:
		karte.turm_schaden.erase(t)
		_ueberhole(_heim(w), t)
		return false
	karte.turm_schaden[t] = schaden
	return true


## Truppenturm, zu dem der Zustand `w` gehört.
func _heim(w: Dictionary) -> Vector2i:
	for z: Vector2i in tuerme:
		if tuerme[z] == w:
			return z
	return Karte.KEINE


## Werkstatt 3 „Überholung“ – der reparierte bzw. geheilte Turm feuert eine Weile schneller.
func _ueberhole(z: Vector2i, t: Vector2i) -> void:
	if werkstatt_stufe(z) < 3:
		return
	spiel.turm_ueberladen[t] = [Time.get_ticks_msec() + int(_ww(z, "ueberholt_sek") * 1000.0), _ww(z, "ueberholt_takt")]
	effekte.welle(karte.mitte(t), Werte.ZELLE * 0.6, F_WERK, "funk", 0.4)
	_zaehle("ueberholt")


func _pilot_heim(z: Vector2i, w: Dictionary, abgeschnitten: bool) -> void:
	var e: Variant = w["pilot_e"]
	if is_instance_valid(e):
		spiel.einheiten.erase(e)
		(e as Node).queue_free()
	w["pilot_e"] = null
	w["pilot"] = "drin"
	w["rep"] = Karte.KEINE
	w["pilot_suche"] = 1.0
	if abgeschnitten:
		_zaehle("pilot_abgeschnitten")


## Turm bis „weite“ Felder um den Truppenturm `z`, der Hilfe braucht und über Wälle erreichbar ist:
## lahmgelegte zuerst, dann der mit dem meisten Drohnenschaden. {"ziel", "weg"} oder {}.
func _reparaturziel(z: Vector2i, von: Vector2i = Karte.KEINE) -> Dictionary:
	var start := z if von == Karte.KEINE else von
	var weite := _ww(z, "weite")
	var kandidaten: Array = []
	for t: Vector2i in karte.turm_schaden:
		if t == z or karte.ausbau.get(t, Karte.FREI) != Karte.TURM or Vector2(t - z).length() > weite:
			continue
		if float(karte.turm_schaden[t]) <= 0.0:
			continue
		kandidaten.append(t)
	kandidaten.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		if karte.turm_lahm(a) != karte.turm_lahm(b):
			return karte.turm_lahm(a)
		return float(karte.turm_schaden[a]) > float(karte.turm_schaden[b]))
	for t: Vector2i in kandidaten:
		var weg := _wall_weg(start, t)
		if not weg.is_empty():
			return {"ziel": t, "weg": weg}
	return {}


## Weg über zusammenhängende Erdwälle (4er-Nachbarn) von `von` nach `nach`, nie über ein Feld des Gegnerwegs
## (karte.pfad). Breitensuche wie die Myr-Drohnen (karte.wall_weg_zur_stellung). Leer = nicht erreichbar.
func _wall_weg(von: Vector2i, nach: Vector2i) -> Array:
	if karte.inhalt(von) != Karte.WALL or karte.inhalt(nach) != Karte.WALL:
		return []
	var gegnerweg := {}
	for c: Vector2i in karte.pfad:
		gegnerweg[c] = true
	if gegnerweg.has(von) or gegnerweg.has(nach):
		return []
	var vorgaenger: Dictionary = {von: von}
	var offen: Array[Vector2i] = [von]
	var i := 0
	while i < offen.size() and i < 400:
		var c := offen[i]
		i += 1
		if c == nach:
			var weg: Array = [c]
			while weg[0] != von:
				weg.push_front(vorgaenger[weg[0]])
			return weg
		for n in NACHBARN:
			var nz := c + n
			if not vorgaenger.has(nz) and karte.inhalt(nz) == Karte.WALL and not gegnerweg.has(nz):
				vorgaenger[nz] = c
				offen.append(nz)
	return []


# ---------------------------------------------------------------- Wandelturm (Stufe 4 B)

func _koloss_los(z: Vector2i, w: Dictionary, cp: Vector2i) -> bool:
	var raus := karte.freier_nachbar(z)
	if raus == Karte.KEINE:
		return false
	var weg := karte.einheiten_weg(raus, cp)
	if weg.is_empty() and raus != cp:
		return false
	if str(w["pilot"]) == "weg":
		_pilot_heim(z, w, false)   # der Pilot steigt mit ein
	var e := Einheit.new()
	e.wach_turm = z   # nimmt keine Stellung (einheit.gd _suche_posten)
	spiel.figuren.add_child(e)
	e.start(spiel, karte, "technogunner", z, _truppenstufe(z), "")
	e.halt = true
	e.klon = true
	e._schutz_rest = 0.0
	e.zustand = Einheit.Zustand.BODEN
	e.daten["name"] = "Wandelturm"   # sprache: fest (Kennung in den Einheitendaten wie „Werkschutz“, wird nicht angezeigt)
	e.max_leben = karte.turm_leben(z) * float(karte.turm_wert(z, "leben_mal", 1.0))
	e.leben = e.max_leben
	e.position = karte.mitte(z) + Vector2(0, -10)   # steht erst oben auf dem Wall, springt dann hinunter
	e._punkte.clear()
	if _koloss_blatt():
		# Pixel-Blatt (PixelLab aus dem Turmbild: der Turm auf zwei Beinen) – Stehen, Laufen, Feuern; klein wie
		# vorher. Als Sprite2D sieht man ihn auch in HD-2D.
		e._sprite.einrichten(KOLOSS_DATEN)
		e._sprite.visible = true
	else:
		e._sprite.visible = false   # gezeichnet wird der Koloss hier (_draw)
	e.set_meta("koloss", z)
	spiel.einheiten.append(e)
	w["koloss"] = e
	w["k"] = "geht"
	w["k_weg"] = weg
	w["k_i"] = 0
	w["k_ziel"] = cp
	w["k_ruhe"] = 0.0
	# Vorgabe Paul: „glatter“ – Verwandlung statt Verschwinden – der Turm zieht sich zusammen, der Wandelturm wächst aus ihm
	# heraus und springt im Bogen vom Wall auf das freie Feld (VERWANDLUNG_SEK); erst dann ist der Turm weg
	w["anim"] = "raus"
	w["anim_t"] = 0.0
	w["anim_von"] = karte.mitte(z) + Vector2(0, -10)
	w["anim_nach"] = karte.mitte(raus)
	effekte.flaeche(karte.mitte(z), Werte.ZELLE, Color(Werte.TURMARTEN["truppen"]["farbe"]))
	Ton.am_ort(spiel, "ringwechsel", karte.mitte(z))
	_zaehle("koloss_los")
	return true


const VERWANDLUNG_SEK := 0.6
const KOLOSS_DATEN := {"blatt": "res://assets/neu/tuerme/koloss.png", "zelle": 64, "bilder": [2, 4, 2], "angriff_dauer": 0.3, "massstab": 0.8}


func _koloss_blatt() -> bool:
	return ResourceLoader.exists(str(KOLOSS_DATEN["blatt"]))


func _koloss(z: Vector2i, w: Dictionary, delta: float) -> void:
	if str(w["k"]) == "gefallen":
		return   # steht erst nächste Runde wieder auf dem Wall
	if str(w["anim"]) != "" and _lebt(w["koloss"]):
		_verwandlung(z, w, delta)
		return
	var e: Variant = w["koloss"]
	if not _lebt(e):
		w["k"] = "gefallen"
		w["koloss"] = null
		w["anim"] = ""
		if spiel.turmbilder.has(z):
			(spiel.turmbilder[z] as Node2D).scale = Vector2.ONE
			(spiel.turmbilder[z] as Node2D).modulate = Color.WHITE
			(spiel.turmbilder[z] as Node2D).visible = false
		effekte.flaeche(karte.mitte(z), Werte.ZELLE, F_STEIN)
		_zaehle("koloss_gefallen")
		return
	var k: Einheit = e
	var weite := float(Werte.stufe4_eintrag("truppen", "wandel")["wandel_felder"])
	if str(w["k"]) == "geht":
		var cp := _bedrohter_cp(z, weite)
		if cp == Karte.KEINE:
			w["k_ruhe"] = float(w["k_ruhe"]) + delta
			if float(w["k_ruhe"]) >= float(karte.turm_wert(z, "ausfall_ruhe", 3.0)):
				var heim := karte.freier_nachbar(z)
				w["k"] = "heim"
				w["k_weg"] = karte.einheiten_weg(karte.zelle_bei(k.position), heim) if heim != Karte.KEINE else []
				w["k_i"] = 0
		else:
			w["k_ruhe"] = 0.0
			if cp != w["k_ziel"]:
				w["k_ziel"] = cp
				w["k_weg"] = karte.einheiten_weg(karte.zelle_bei(k.position), cp)
				w["k_i"] = 0
	var kweg: Array = w["k_weg"]
	var i := int(w["k_i"])
	if i < kweg.size():
		var punkt := karte.mitte(kweg[i])
		if not karte.ist_begehbar(kweg[i]):
			kweg.clear()   # verbaut: stehen bleiben und kämpfen
		else:
			var tempo := float(k.daten["tempo"]) * float(Werte.stufe4_eintrag("truppen", "wandel")["wandel_tempo"])
			var schritt := tempo * Werte.ZELLE * delta
			if k.position.distance_to(punkt) <= schritt:
				k.position = punkt
				w["k_i"] = i + 1
			else:
				k.position += (punkt - k.position).normalized() * schritt
				if _koloss_blatt():
					k._sprite.flip_h = punkt.x < k.position.x
			if _koloss_blatt():
				k._sprite.bewegt(true)
	elif str(w["k"]) == "heim":
		_koloss_zurueck(z, w)
		return
	elif _koloss_blatt():
		k._sprite.bewegt(false)
	_salve(z, w, delta, k.position + Vector2(0, -20), Karte.KEINE)


## Verwandlung abspielen – „raus“: Turmbild schrumpft und blitzt, der Wandelturm wächst und springt im Bogen
## vom Wall; „rein“: er springt zurück auf den Wall und der Turm entfaltet sich wieder.
func _verwandlung(z: Vector2i, w: Dictionary, delta: float) -> void:
	var k: Einheit = w["koloss"]
	w["anim_t"] = float(w["anim_t"]) + delta
	var a := clampf(float(w["anim_t"]) / VERWANDLUNG_SEK, 0.0, 1.0)
	var weich := a * a * (3.0 - 2.0 * a)
	var von: Vector2 = w["anim_von"]
	var nach: Vector2 = w["anim_nach"]
	k.position = von.lerp(nach, weich) + Vector2(0, -sin(a * PI) * Werte.ZELLE * 0.5)
	if _koloss_blatt():   # wächst aus dem Turm bzw. schrumpft zurück hinein
		var gr := lerpf(0.35, 1.0, a) if str(w["anim"]) == "raus" else lerpf(1.0, 0.35, a)
		k._sprite._massstab = float(KOLOSS_DATEN["massstab"]) * gr
		k._sprite.scale = Vector2.ONE * k._sprite._massstab
	var bild: Node2D = spiel.turmbilder.get(z) if spiel.turmbilder.has(z) else null
	var raus := str(w["anim"]) == "raus"
	if bild != null:
		var s := (1.0 - weich) if raus else weich
		bild.visible = s > 0.05
		bild.scale = Vector2(lerpf(0.6, 1.0, s), s)
		bild.modulate = Color(1, 1, 1).lerp(Color(1.6, 1.4, 1.2), sin(a * PI) * 0.7)
	if a < 1.0:
		return
	w["anim"] = ""
	if bild != null:
		bild.scale = Vector2.ONE
		bild.modulate = Color.WHITE
		bild.visible = not raus
	if not raus:
		_koloss_entfernen(z, w)


func _koloss_zurueck(z: Vector2i, w: Dictionary) -> void:
	# erst zurück auf den Wall springen (Verwandlung „rein“), dann aufräumen
	var k0: Einheit = w["koloss"]
	w["anim"] = "rein"
	w["anim_t"] = 0.0
	w["anim_von"] = k0.position
	w["anim_nach"] = karte.mitte(z) + Vector2(0, -10)
	if spiel.turmbilder.has(z):
		var b: Node2D = spiel.turmbilder[z]
		b.visible = true
		b.scale = Vector2(0.6, 0.05)


func _koloss_entfernen(z: Vector2i, w: Dictionary) -> void:
	var k: Einheit = w["koloss"]
	var anteil := clampf(1.0 - k.leben / maxf(1.0, k.max_leben), 0.0, 1.0)
	if anteil > 0.0:
		karte.turm_schaden[z] = anteil * karte.turm_leben(z)   # was er abbekommen hat, trägt der Turm gegen Drohnen weiter
	spiel.einheiten.erase(k)
	k.queue_free()
	w["koloss"] = null
	w["k"] = ""
	if spiel.turmbilder.has(z):
		(spiel.turmbilder[z] as Node2D).visible = true
	effekte.flaeche(karte.mitte(z), Werte.ZELLE, Color(Werte.TURMARTEN["truppen"]["farbe"]))
	_zaehle("koloss_heim")


# ---------------------------------------------------------------- Aufräumen

func _aufloesen(z: Vector2i) -> void:
	var w: Dictionary = tuerme[z]
	for e: Variant in (w["einheiten"] as Array) + [w["pilot_e"], w["koloss"]]:
		if is_instance_valid(e):
			spiel.einheiten.erase(e)
			(e as Node).queue_free()
	tuerme.erase(z)
	karte.werkschutz_zahl.erase(z)
	karte.werkschutz_max.erase(z)
	if spiel.turmbilder.has(z):
		var b: Node2D = spiel.turmbilder[z]
		b.visible = true
		b.scale = Vector2.ONE   # mitten in der Verwandlung aufgeräumt
		b.modulate = Color.WHITE


## Rundenende (und Laden eines Stands): Besatzung wieder vollzählig im Turm, Koloss zurück auf seinem Wall.
func runde_ende() -> void:
	for z: Vector2i in tuerme.keys():
		_aufloesen(z)
	tuerme.clear()
	for z: Vector2i in karte.ausbau:
		if karte.ausbau[z] == Karte.TURM and str(karte.turm_art.get(z, "")) == "truppen" and an():
			karte.werkschutz_max[z] = gunner_max(z)
			karte.werkschutz_zahl[z] = gunner_max(z)
	queue_redraw()


# ---------------------------------------------------------------- Zeichnen (Platzhalter aus Code)

func _draw() -> void:
	for z: Vector2i in tuerme:
		var w: Dictionary = tuerme[z]
		if _lebt(w["koloss"]) and not _koloss_blatt():
			var gr := 1.0
			if str(w["anim"]) != "":
				var a := clampf(float(w["anim_t"]) / VERWANDLUNG_SEK, 0.0, 1.0)
				gr = lerpf(0.35, 1.0, a) if str(w["anim"]) == "raus" else lerpf(1.0, 0.35, a)
			_zeichne_koloss(w["koloss"], int(w["drin"]), gr)
		var t: Vector2i = w["rep"]
		if str(w["pilot"]) == "weg" and t != Karte.KEINE:
			_zeichne_schluessel(karte.mitte(t) + Vector2(0, -34))


func _zeichne_koloss(k: Einheit, laeufe: int, groesse: float = 1.0) -> void:
	if groesse < 0.999:
		draw_set_transform(k.position, 0.0, Vector2(groesse, groesse))
		var alt := k.position
		k.position = Vector2.ZERO
		_zeichne_koloss(k, laeufe, 1.0)
		k.position = alt
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		return
	var p := k.position
	var farbe := Color(Werte.TURMARTEN["truppen"]["farbe"])
	var schritt := sin(_zeit * 6.0) * 3.0
	# Beine
	draw_rect(Rect2(p + Vector2(-11, -6 + schritt), Vector2(7, 12)), F_STEIN)
	draw_rect(Rect2(p + Vector2(4, -6 - schritt), Vector2(7, 12)), F_STEIN)
	# Turmleib mit Umriss
	var leib := Rect2(p + Vector2(-13, -34), Vector2(26, 30))
	draw_rect(leib.grow(1.0), F_DUNKEL)
	draw_rect(leib, farbe.darkened(0.25))
	draw_rect(Rect2(leib.position, Vector2(26, 5)), farbe)
	# die Besatzung sieht man – je Gunner ein Helm im Sichtfenster
	var fenster := Rect2(p + Vector2(-10, -28), Vector2(20, 7))
	draw_rect(fenster, F_DUNKEL)
	for i in laeufe:
		var hx := fenster.position.x + 3.0 + float(i) * ((fenster.size.x - 6.0) / maxf(1.0, float(maxi(laeufe - 1, 1))))
		draw_rect(Rect2(Vector2(hx - 1.5, fenster.position.y + 2.0), Vector2(3, 4)), Color("856391"))
		draw_rect(Rect2(Vector2(hx - 1.5, fenster.position.y + 3.0), Vector2(3, 1)), Color("70d0da"))
	# Läufe
	for i in laeufe:
		var x := -10.0 + float(i) * (20.0 / maxf(1.0, float(maxi(laeufe - 1, 1))))
		draw_rect(Rect2(p + Vector2(x - 1, -40), Vector2(3, 7)), F_DUNKEL)
	# Lebensbalken
	var anteil := clampf(k.leben / maxf(1.0, k.max_leben), 0.0, 1.0)
	draw_rect(Rect2(p + Vector2(-14, -46), Vector2(28, 3)), F_DUNKEL)
	draw_rect(Rect2(p + Vector2(-14, -46), Vector2(28.0 * anteil, 3)), F_LEBEN)


## Werkzeug-Zeichen über dem Turm, an dem der Werkstatt-Pilot gerade arbeitet (pulsiert).
func _zeichne_schluessel(p: Vector2) -> void:
	var a := 0.6 + 0.4 * sin(_zeit * 8.0)
	var f := Color(F_WERK, a)
	draw_circle(p, 6.0, Color(F_DUNKEL, a * 0.8))
	draw_line(p + Vector2(-3, 3), p + Vector2(3, -3), f, 2.0)
	draw_circle(p + Vector2(3, -3), 2.5, f)
	draw_circle(p + Vector2(-3, 3), 1.5, f)
