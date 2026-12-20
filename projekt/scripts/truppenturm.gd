class_name Truppenturm
extends Node2D
## Truppenturm im Normalmodus (Irrtürmer; auch Sandbox und Phantom-Verteidigung).
## Kindknoten von main.gd (`spiel.truppenturm`), main ruft je Kampftakt `tick`, am Rundenende `runde_ende`.
## Im Brakk-Mode und in Befehl 24 bleibt alles beim alten Werkschutz (turmfeuer.gd `_truppenturm`).
##   - Drei Pfade (Werte.TRUPPENTURM_PFADE): einer als Hauptpfad bis Stufe 3, ein zweiter als Nebenpfad bis Stufe 2.
##     Hauptstufe = Karte.turm_stufe − 1, Pfad = Karte.turm_faehigkeit, Nebenpfad = Karte.pp_neben; die Werte beider
##     Pfade kommen zusammen aus Karte.turm_wert.
##   - Läufe: je Technogunner im Turm ein Lauf, je Lauf ein Schuss im Takt eines Technogunners (Abklingzeit / Treffer je
##     Angriff) mit dessen Schaden. Leer = schweigt. Ausfall zu bedrohten Checkpoints; Gefallene kommen nach.
##   - Werkstatt: Piloten gehen über zusammenhängende Erdwälle (nie über ein Feld des Gegnerwegs), bis ihr Strahl den
##     Turm erreicht: lahm → nach reparatur_sek wieder an, sonst heilen sie Schaden. Ab Stufe 2 heilt der Strahl nebenbei
##     die am schwersten verletzte Truppe in Strahlweite, auf Stufe 3 treiben sie ohne Schaden je einen Turm an. Auf der
##     Mauer sind sie Einheiten wie in einer Stellung (Gegner können sie treffen).
##   - Koloss: ab Stufe 2 stampft der Turm (Schaden und Bremse im Umkreis). Stufe 3: wird ein Checkpoint bis wandel_felder
##     bedroht, steht er auf, springt vom Wall, geht als eine Einheit mit dem Turmleben dorthin und kehrt zurück; fällt
##     er, steht er nächste Runde wieder.
## Figuren, die dieser Knoten steuert (Pilot auf der Mauer, Koloss), sind Einheiten mit `halt = true` (wie bei den
## Nemesis-Fähigkeiten): einheit.gd tut dann nichts mit ihnen, Gegner greifen sie aber an wie jede andere Einheit.

const NACHBARN: Array[Vector2i] = [Vector2i.LEFT, Vector2i.UP, Vector2i.DOWN, Vector2i.RIGHT]
# Platzhalter-Farben aus assets/neu/STIL.md (Palette)
const F_DUNKEL := Color("1b1a28")
const F_STEIN := Color("464841")
const F_HELL := Color("eed7d1")
const F_WERK := Color("e8945a")
const F_LEIT := Color("70d0da")
const F_LEBEN := Color("257c4e")

var spiel: Node
var karte: Karte
var effekte: Effekte
var tuerme: Dictionary = {}    # Turm-Zelle -> Zustand (siehe _neu)
var zaehler: Dictionary = {}   # Ereignisse für Tests und Bericht (salve, laeufe, reparatur, heilung, koloss_los, …)
var _leit: Dictionary = {}     # Turm-Zelle -> Takt-Faktor, solange ein Pilot des Leitwerks ihn antreibt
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
		"piloten": [], "stampf": 0.0, "stampf_an": -1.0,
		"koloss": null, "k": "", "k_weg": [], "k_i": 0, "k_ziel": Karte.KEINE, "k_ruhe": 0.0,
		"anim": "", "anim_t": 0.0, "anim_von": Vector2.ZERO, "anim_nach": Vector2.ZERO}   # Verwandlung raus/rein


## Zustand eines Werkstatt-Piloten. stand: "drin", "weg" (auf der Mauer), "mit" (begleitet Trupp oder Koloss) oder "tot" (kommt nach).
func _neuer_pilot() -> Dictionary:
	return {"stand": "drin", "e": null, "timer": 0.0, "weg": [], "i": 0, "ziel": Karte.KEINE, "zeit": 0.0, "suche": 0.0, "strahl": 0.0, "ton": 0.0, "an": false}


## Plätze für Technogunner (= Läufe) im Turm auf `z`.
func gunner_max(z: Vector2i) -> int:
	return int(karte.turm_wert(z, "gunner", 1))


## Stufe des Turms im Pfad `pfad` (0 = nicht gewählt; Hauptpfad 1..3, Nebenpfad 1..2).
func stufe_im(z: Vector2i, pfad: String) -> int:
	return int(karte.tt_stufen(z).get(pfad, 0))


func haupt(z: Vector2i) -> String:
	var f := str(karte.turm_faehigkeit.get(z, ""))
	return f if Werte.TRUPPENTURM_PFADE.has(f) else ""


func neben(z: Vector2i) -> String:
	return str((karte.pp_neben.get(z, {}) as Dictionary).get("pfad", ""))


## Takt-Faktor aus dem Leitwerk: ein Pilot treibt den Turm auf `t` gerade an.
func takt(t: Vector2i) -> float:
	return float(_leit.get(t, 1.0))


## Ist der Turm auf `z` gerade als Koloss unterwegs (oder gefallen)?
func unterwegs(z: Vector2i) -> bool:
	return tuerme.has(z) and str(tuerme[z]["k"]) != ""


# ---------------------------------------------------------------- Takt

func tick(delta: float) -> void:
	if not an():
		return
	_zeit += delta
	_leit.clear()
	for z: Vector2i in karte.turm_ruestung.keys():
		karte.turm_ruestung[z] = float(karte.turm_ruestung[z]) - delta
		if float(karte.turm_ruestung[z]) <= 0.0:
			karte.turm_ruestung.erase(z)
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
	var nachschub: float = float(karte.turm_wert(z, "nachschub", 1.0)) * spiel.turm_pfade.besatzung_eil(z)
	if drin + liste.size() >= hoechst:
		w["timer"] = 0.0
	else:
		w["timer"] = float(w["timer"]) + delta * nachschub
		if float(w["timer"]) >= Werte.PRODUKTION_SEK:
			w["timer"] = 0.0
			drin += 1
			effekte.flaeche(_ort(z, w), Werte.ZELLE * 0.5, Color(Werte.TURMARTEN["truppen"]["farbe"]))
	var piloten: Array = w["piloten"]
	while piloten.size() < int(karte.turm_wert(z, "piloten", 0)):
		piloten.append(_neuer_pilot())
	for p: Dictionary in piloten:
		if str(p["stand"]) in ["weg", "mit"] and not _lebt(p["e"]):
			p["stand"] = "tot"
			p["e"] = null
			p["ziel"] = Karte.KEINE
			_zaehle("pilot_gefallen")
		if str(p["stand"]) == "tot":
			p["timer"] = float(p["timer"]) + delta * nachschub
			if float(p["timer"]) >= Werte.PRODUKTION_SEK:
				p["timer"] = 0.0
				p["stand"] = "drin"
	w["drin"] = drin
	if weg:
		_koloss(z, w, delta)
		if not _kreuz(z, "koloss+werkstatt").is_empty():
			if str(w["k"]) in ["geht", "heim"] and str(w["anim"]) == "" and _lebt(w["koloss"]):
				_begleite(z, w, karte.zelle_bei((w["koloss"] as Einheit).position), [w["koloss"]], float(karte.turm_wert(z, "heilung", 10.0)), delta)
			else:
				_begleiter_heim(w)
		karte.werkschutz_zahl[z] = int(w["drin"])
		return
	if stufe_im(z, "koloss") >= 3 and Werte.WANDELTURM_AN:
		var cp_w := _bedrohter_cp(z, float(Werte.stufe4_eintrag("truppen", "wandel")["wandel_felder"]))
		if cp_w != Karte.KEINE and _koloss_los(z, w, cp_w):
			karte.werkschutz_zahl[z] = int(w["drin"])
			return
	else:
		_ausfall(z, w, delta)
	for p: Dictionary in piloten:
		_pilot(z, w, p, delta)
	_stampfe(z, w, delta, karte.mitte(z))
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
		w["cp"] = cp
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
		_mit_trupp(z, w, cp, delta)
	elif not liste.is_empty():
		w["ruhe"] = float(w["ruhe"]) + delta
		if float(w["ruhe"]) >= float(karte.turm_wert(z, "ausfall_ruhe", 3.0)):
			var heim := karte.freier_nachbar(z)
			if not _kreuz(z, "sturm+koloss").is_empty() and w.get("cp", Karte.KEINE) != Karte.KEINE:
				_stampf_schlag(z, karte.mitte(w["cp"]), float(karte.turm_wert(z, "stampf_weite", 1.8)) * Werte.ZELLE)   # Abzug: der Checkpoint bebt einmal
				w["cp"] = Karte.KEINE
				_zaehle("abzug_stampf")
			_mit_trupp(z, w, heim, delta)
			for e: Einheit in liste.duplicate():
				e.wach_heim = true
				e.wach_ziel = heim
				var da := karte.zelle_bei(e.position)
				if heim == Karte.KEINE or da == heim or Vector2(da - z).length() <= 1.5 or float(w["ruhe"]) > 20.0:
					liste.erase(e)
					spiel.einheiten.erase(e)
					e.queue_free()
					drin = mini(gunner_max(z), drin + 1)
		else:
			_mit_trupp(z, w, w.get("cp", Karte.KEINE), delta)
	if liste.is_empty():
		_begleiter_heim(w)
	w["drin"] = drin


# ---------------------------------------------------------------- Haupt- und Nebenpfad übers Kreuz (Werte.PFAD_KREUZ)

func _kreuz(z: Vector2i, paar: String) -> Dictionary:
	return spiel.turm_pfade.kreuz("truppen", z, paar)


func _mit_trupp(z: Vector2i, w: Dictionary, ziel: Vector2i, delta: float) -> void:
	var x := _kreuz(z, "sturm+werkstatt")
	if not x.is_empty() and ziel != Karte.KEINE and not (w["einheiten"] as Array).is_empty():
		_begleite(z, w, ziel, w["einheiten"], maxf(float(x["heilung"]), float(karte.turm_wert(z, "truppen_heilung", 0.0))), delta)


## Ein Pilot geht mit nach draußen (stand „mit“) und heilt unterwegs den am schwersten Verletzten seiner Schützlinge, so weit der Strahl reicht.
func _begleite(z: Vector2i, w: Dictionary, ziel: Vector2i, wen: Array, heilung: float, delta: float) -> void:
	if (w["piloten"] as Array).is_empty():
		return
	var p: Dictionary = w["piloten"][0]
	if str(p["stand"]) == "weg":
		_pilot_heim(p, false)   # lässt die Reparatur liegen
	if str(p["stand"]) == "drin":
		var raus := karte.freier_nachbar(z)
		if raus == Karte.KEINE:
			return
		var neu := Einheit.new()
		neu.wach_turm = z
		neu.wach_ziel = ziel
		spiel.figuren.add_child(neu)
		neu.start(spiel, karte, "pilot", z, 0, "")
		neu.klon = true
		neu._schutz_rest = 0.0
		neu.position = karte.mitte(raus)
		neu._punkte.clear()
		neu.set_meta("werkstatt_pilot", z)
		spiel.einheiten.append(neu)
		p["e"] = neu
		p["stand"] = "mit"
		_zaehle("pilot_mit")
	if str(p["stand"]) != "mit" or not _lebt(p["e"]):
		return
	var e: Einheit = p["e"]
	e.wach_ziel = ziel
	var weite := float(Werte.PFAD_KREUZ["truppen"]["sturm+werkstatt"]["strahl"]) * Werte.ZELLE
	var beste: Einheit = null
	var anteil := 0.999
	for s: Variant in wen:
		if _lebt(s) and (s as Einheit).position.distance_to(e.position) <= weite and (s as Einheit).leben / maxf(1.0, (s as Einheit).max_leben) < anteil:
			beste = s
			anteil = beste.leben / maxf(1.0, beste.max_leben)
	if beste == null:
		return
	beste.leben = minf(beste.max_leben, beste.leben + heilung * delta)
	_strahle(p, beste.position + Vector2(0, -10), delta, true)
	_zaehle("begleiter_heilt")


func _begleiter_heim(w: Dictionary) -> void:
	for p: Dictionary in w["piloten"]:
		if str(p["stand"]) == "mit":
			_pilot_heim(p, false)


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
		if float(w["stampf_an"]) < 0.0:
			kk._sprite.angriff(0.3)   # Mündungsblitz und Rückstoß, nicht mitten im Stampfen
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


# ---------------------------------------------------------------- Ausbau

## Nächste Stufe kaufen. `wahl`: beim ersten Kauf der Hauptpfad, danach "" oder der Hauptpfad selbst; „neben:<pfad>“ =
## Nebenpfad (erst mit Hauptpfad, höchstens TRUPPENTURM_NEBEN_MAX). Unbekannte Wahl (Bot, alte Aufzeichnung) = Hauptpfad.
func werte_auf(z: Vector2i, wahl: String = "") -> bool:
	if not an() or str(karte.turm_art.get(z, "")) != "truppen" or not spiel.ausbau_moeglich():
		return false
	if wahl.begins_with("neben:"):
		return _neben_auf(z, wahl.substr(6))
	var pfad := haupt(z)
	if pfad == "":
		wahl = str(Werte.TRUPPENTURM_UMDEUTUNG.get(wahl, wahl))
		pfad = wahl if Werte.TRUPPENTURM_PFADE.has(wahl) else "sturm"
	var hat := int(karte.turm_stufe.get(z, 1)) - 1
	if hat >= mini(3, Werte.turm_max_stufe() - 1):
		return false
	var grenze: String = spiel.turm_stufe4.grenze_hindernis(z) if hat == 2 else ""
	if grenze != "":
		spiel.melde(grenze, 4.0)
		return false
	var preis: int = Werte.kosten_turm_stufen()[hat]
	if int(spiel.budget) < preis:
		spiel.melde(tr("Nicht genug Budget."))
		return false
	spiel._merke_bezahlt(z, "stufen", preis)
	spiel.budget -= preis
	karte.turm_stufe[z] = hat + 2
	karte.turm_faehigkeit[z] = pfad
	var eintrag := {"a": "upgrade", "x": z.x, "y": z.y, "stufe": hat + 2, "faehigkeit": pfad}
	var e: Dictionary = Werte.TRUPPENTURM_PFADE[pfad]
	if hat == 2:
		karte.turm_stufe4[z] = str(e["s4"])
		eintrag["stufe4"] = str(e["s4"])
		spiel.turm_stufe4.freischalten(z)
	_gekauft(z, e, hat + 1, eintrag)
	return true


func _neben_auf(z: Vector2i, pfad: String) -> bool:
	if haupt(z) == "" or pfad == haupt(z) or not Werte.TRUPPENTURM_PFADE.has(pfad):
		return false
	var hat := stufe_im(z, pfad)
	if (neben(z) != "" and neben(z) != pfad) or hat >= Werte.TRUPPENTURM_NEBEN_MAX:
		spiel.melde(tr("Nur ein Nebenpfad, höchstens bis Stufe %d.") % Werte.TRUPPENTURM_NEBEN_MAX)
		return false
	var preis: int = Werte.kosten_truppenturm_neben()[hat]
	if int(spiel.budget) < preis:
		spiel.melde(tr("Nicht genug Budget."))
		return false
	spiel._merke_bezahlt(z, "neben", preis)
	spiel.budget -= preis
	karte.pp_neben[z] = {"pfad": pfad, "stufe": hat + 1}
	_gekauft(z, Werte.TRUPPENTURM_PFADE[pfad], hat + 1, {"a": "upgrade", "x": z.x, "y": z.y,
		"stufe": int(karte.turm_stufe.get(z, 1)), "neben": pfad, "neben_stufe": hat + 1, "faehigkeit_neben": "neben:" + pfad})
	return true


func _gekauft(z: Vector2i, e: Dictionary, stufe: int, eintrag: Dictionary) -> void:
	var st: Dictionary = e["stufen"][stufe - 1]
	Auftraege.zaehle(spiel.auftrag, "upgrade")
	spiel._notiere(eintrag)
	spiel.melde(tr("Truppenturm – %s: %s") % [tr(str(st["name"])), tr(str(st["text"]))], 5.0)
	effekte.funken(karte.mitte(z), 3.0)
	if tuerme.has(z):   # neue Plätze sind sofort besetzt, gekauft wird zwischen den Wellen
		tuerme[z]["drin"] = maxi(0, gunner_max(z) - (tuerme[z]["einheiten"] as Array).size())
	karte.werkschutz_max[z] = gunner_max(z)
	karte.werkschutz_zahl[z] = gunner_max(z)
	karte.queue_redraw()
	spiel._pruefe_baumeister()


## Ältere Aufzeichnungen kaufen die Werkstatt einzeln: ohne Hauptpfad wird sie der Hauptpfad, sonst der Nebenpfad.
func kaufe_werkstatt(z: Vector2i) -> bool:
	return werte_auf(z, "werkstatt" if haupt(z) in ["", "werkstatt"] else "neben:werkstatt")


## Truppentürme aus Ständen und Phantomen von vor den drei Pfaden auf die Pfade umstellen: die Verwandlung der Stufe 4
## bestimmt den Hauptpfad, sonst die Fähigkeit der Stufe 3, sonst Sturmtrupp; die Werkstatt wird Nebenpfad.
func deute_um() -> void:
	if not an():
		return
	for z: Vector2i in karte.ausbau:
		if karte.ausbau[z] != Karte.TURM or str(karte.turm_art.get(z, "")) != "truppen":
			continue
		var ws := int(karte.turm_werkstatt.get(z, 0))
		karte.turm_werkstatt.erase(z)
		var stufe := int(karte.turm_stufe.get(z, 1))
		if haupt(z) == "":
			if stufe >= 2:
				var alt := str(karte.turm_stufe4.get(z, karte.turm_faehigkeit.get(z, "")))
				karte.turm_faehigkeit[z] = str(Werte.TRUPPENTURM_UMDEUTUNG.get(alt, "sturm"))
			elif ws > 0:
				karte.turm_stufe[z] = 2
				karte.turm_faehigkeit[z] = "werkstatt"
				ws = 0
			else:
				continue
		if int(karte.turm_stufe.get(z, 1)) >= 4:
			karte.turm_stufe4[z] = str(Werte.TRUPPENTURM_PFADE[haupt(z)]["s4"])
		if ws > 0 and haupt(z) != "werkstatt" and not karte.pp_neben.has(z):
			karte.pp_neben[z] = {"pfad": "werkstatt", "stufe": mini(ws, Werte.TRUPPENTURM_NEBEN_MAX)}


# ---------------------------------------------------------------- Werkstatt-Piloten

func _pilot(z: Vector2i, w: Dictionary, p: Dictionary, delta: float) -> void:
	match str(p["stand"]):
		"drin":
			p["suche"] = float(p["suche"]) - delta
			if float(p["suche"]) > 0.0:
				return
			p["suche"] = 1.0
			var fund := _reparaturziel(z, w, p, z)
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
			p["e"] = e
			p["stand"] = "weg"
			_auf_den_weg(p, fund)
			_zaehle("pilot_los")
		"weg":
			p["an"] = false
			_gehe_oder_arbeite(z, w, p, delta)
			if str(p["stand"]) == "weg":
				_heile_truppe(z, p, delta)


func _gehe_oder_arbeite(z: Vector2i, w: Dictionary, p: Dictionary, delta: float) -> void:
	var e: Einheit = p["e"]
	var pweg: Array = p["weg"]
	var i := int(p["i"])
	if i < pweg.size() and karte.inhalt(pweg[i]) != Karte.WALL:   # Erdwall weg: neu suchen, zum Ziel oder heim
		_naechstes(z, w, p)
		return
	if i < pweg.size():
		var punkt := karte.mitte(pweg[i]) + Vector2(0, -12)
		var schritt := float(e.daten["tempo"]) * Werte.ZELLE * delta
		e._sprite.bewegt(true)
		if absf(punkt.x - e.position.x) > 1.0:
			e._sprite.flip_h = punkt.x < e.position.x
		if e.position.distance_to(punkt) <= schritt:
			e.position = punkt
			p["i"] = i + 1
		else:
			e.position += (punkt - e.position).normalized() * schritt
		return
	e._sprite.bewegt(false)
	if p["ziel"] == Karte.KEINE:
		_pilot_heim(p, karte.zelle_bei(e.position + Vector2(0, 12)) != z)   # daheim angekommen oder abgeschnitten
	elif not _arbeite(z, w, p, delta):
		_naechstes(z, w, p)


## Von hier aus das nächste Ziel, sonst heim (leerer Weg = abgeschnitten, er ist gleich wieder im Turm).
func _naechstes(z: Vector2i, w: Dictionary, p: Dictionary) -> void:
	var hier := karte.zelle_bei((p["e"] as Einheit).position + Vector2(0, 12))
	var fund := _reparaturziel(z, w, p, hier)
	if fund.is_empty():
		fund = {"ziel": Karte.KEINE, "weg": _wall_weg(hier, z)}
	_auf_den_weg(p, fund)


func _auf_den_weg(p: Dictionary, fund: Dictionary) -> void:
	p["ziel"] = fund["ziel"]
	p["zeit"] = 0.0
	p["weg"] = fund["weg"]
	p["i"] = 1


## Am Zielturm: lahm → nach reparatur_sek wieder an; sonst Schaden heilen; heil → als Leitwerk antreiben.
## true = hier gibt es weiter zu tun.
func _arbeite(z: Vector2i, w: Dictionary, p: Dictionary, delta: float) -> bool:
	var t: Vector2i = p["ziel"]
	if karte.ausbau.get(t, Karte.FREI) != Karte.TURM:
		return false
	var schaden := float(karte.turm_schaden.get(t, 0.0))
	if schaden <= 0.0:
		if float(karte.turm_wert(z, "leit_takt", 0.0)) <= 1.0 or spiel.gegner.is_empty() or not karte.turm_aktiv(t):
			return false
		_leit[t] = float(karte.turm_wert(z, "leit_takt", 1.0))
		var x := _kreuz(z, "werkstatt+sturm")
		if not x.is_empty():
			_leit[t] = float(_leit[t]) * (1.0 + minf(float(x["hoechst"]), float(x["je_gunner"]) * float(w["drin"])))
		_strahle(p, karte.mitte(t) + Vector2(0, -24), delta, false)
		_zaehle("leit")
		p["zeit"] = float(p["zeit"]) + delta
		if float(p["zeit"]) < 1.0:
			return true
		p["zeit"] = 0.0   # jede Sekunde nachsehen, ob irgendwo etwas kaputt ist
		return _reparaturziel(z, w, p, karte.zelle_bei((p["e"] as Einheit).position + Vector2(0, 12))).get("ziel") == t
	_strahle(p, karte.mitte(t) + Vector2(0, -24), delta, true)
	if karte.turm_lahm(t):
		p["zeit"] = float(p["zeit"]) + delta
		if float(p["zeit"]) < float(karte.turm_wert(z, "reparatur_sek", 5.0)):
			return true
		karte.turm_schaden.erase(t)
		karte.queue_redraw()
		_zaehle("reparatur")
	else:
		schaden -= float(karte.turm_wert(z, "heilung", 10.0)) * delta
		_zaehle("heilung")
		if schaden > 0.0:
			karte.turm_schaden[t] = schaden
			return true
		karte.turm_schaden.erase(t)
	effekte.funken(karte.mitte(t), 3.0)
	_ueberhole(z, t)
	if not _kreuz(z, "werkstatt+koloss").is_empty():
		karte.turm_ruestung[t] = float(Werte.PFAD_KREUZ["truppen"]["werkstatt+koloss"]["sek"])
		_zaehle("ruestung")
	return false


## Ab Reparaturstrahl: der Pilot draußen heilt nebenbei die am schwersten verletzte Truppe in Strahlweite.
func _heile_truppe(z: Vector2i, p: Dictionary, delta: float) -> void:
	var heilung := float(karte.turm_wert(z, "truppen_heilung", 0.0))
	if heilung <= 0.0:
		return
	var von: Vector2 = (p["e"] as Einheit).position
	var weite := float(karte.turm_wert(z, "strahl", 1.5)) * Werte.ZELLE
	var beste: Einheit = null
	var anteil := 0.999
	for e: Variant in spiel.einheiten:
		if not _lebt(e) or (e as Einheit).position.distance_to(von) > weite:
			continue
		var hat: float = (e as Einheit).leben / maxf(1.0, (e as Einheit).max_leben)
		if hat < anteil:
			anteil = hat
			beste = e
	if beste == null:
		return
	beste.leben = minf(beste.max_leben, beste.leben + heilung * delta)
	_zaehle("truppe_geheilt")
	if not bool(p["an"]) and beste != p["e"]:
		_strahle(p, beste.position + Vector2(0, -10), delta, true)


## Strahl vom Werkzeug des Piloten zum Ziel: kurze Striche in Folge, orange = Arbeit, cyan = Antrieb; leiser Klang dazu.
func _strahle(p: Dictionary, nach: Vector2, delta: float, arbeit: bool) -> void:
	var e: Einheit = p["e"]
	p["an"] = arbeit
	e._sprite.flip_h = nach.x < e.position.x
	p["strahl"] = float(p["strahl"]) - delta
	p["ton"] = float(p["ton"]) - delta
	if float(p["strahl"]) <= 0.0:
		p["strahl"] = 0.12
		effekte.strahl(e.position + Vector2(-5.0 if e._sprite.flip_h else 5.0, -6.0), nach, F_WERK if arbeit else F_LEIT, 2.0)
	if arbeit and float(p["ton"]) <= 0.0:
		p["ton"] = 1.6
		Ton.am_ort(spiel, "werkstatt_strahl", e.position)


## Leitwerk: der reparierte bzw. geheilte Turm feuert eine Weile schneller.
func _ueberhole(z: Vector2i, t: Vector2i) -> void:
	var sek := float(karte.turm_wert(z, "ueberholt_sek", 0.0))
	if sek <= 0.0:
		return
	spiel.turm_ueberladen[t] = [Time.get_ticks_msec() + int(sek * 1000.0), float(karte.turm_wert(z, "ueberholt_takt", 1.0))]
	effekte.welle(karte.mitte(t), Werte.ZELLE * 0.6, F_WERK, "funk", 0.4)
	_zaehle("ueberholt")


func _pilot_heim(p: Dictionary, abgeschnitten: bool) -> void:
	if is_instance_valid(p["e"]):
		spiel.einheiten.erase(p["e"])
		(p["e"] as Node).queue_free()
	p["e"] = null
	p["stand"] = "drin"
	p["ziel"] = Karte.KEINE
	p["suche"] = 1.0
	if abgeschnitten:
		_zaehle("pilot_abgeschnitten")


## Turm bis „weite“ Felder um den Truppenturm `z`, um den sich noch kein anderer Pilot kümmert und den der Strahl vom
## Wall aus erreicht: lahme zuerst, dann der mit dem meisten Schaden, im Leitwerk zuletzt der nächste heile Turm
## (Gefechtsturm und Lanze vor den anderen). {"ziel", "weg"} oder {}.
func _reparaturziel(z: Vector2i, w: Dictionary, p: Dictionary, von: Vector2i) -> Dictionary:
	var weite := float(karte.turm_wert(z, "weite", 4.0))
	var strahl := float(karte.turm_wert(z, "strahl", 1.5))
	var leit: bool = float(karte.turm_wert(z, "leit_takt", 0.0)) > 1.0 and not spiel.gegner.is_empty()
	var vergeben := {}
	for a: Dictionary in w["piloten"]:
		if not is_same(a, p) and str(a["stand"]) == "weg":
			vergeben[a["ziel"]] = true
	var kandidaten: Array = []
	for t: Vector2i in karte.ausbau:
		if karte.ausbau[t] != Karte.TURM or t == z or vergeben.has(t) or Vector2(t - z).length() > weite:
			continue
		var schaden := float(karte.turm_schaden.get(t, 0.0))
		if karte.turm_lahm(t):
			kandidaten.append([t, 1.0e6 + schaden])
		elif schaden > 0.0:
			kandidaten.append([t, 1.0e3 + schaden])
		elif leit and karte.turm_aktiv(t):
			kandidaten.append([t, (100.0 if str(karte.turm_art.get(t, "")) in ["geschuetz", "lanze"] else 50.0) - Vector2(t - z).length()])
	kandidaten.sort_custom(func(a: Array, b: Array) -> bool: return a[1] > b[1])
	for k: Array in kandidaten:
		var weg := _wall_weg(von, k[0], strahl)
		if not weg.is_empty():
			return {"ziel": k[0], "weg": weg}
	return {}


## Weg über zusammenhängende Erdwälle (4er-Nachbarn) von `von` bis zu einem Feld, von dem `nach` höchstens `strahl` Felder
## entfernt ist (0 = bis auf das Feld selbst), nie über ein Feld des Gegnerwegs (karte.pfad). Breitensuche wie bei den
## Myr-Drohnen (karte.wall_weg_zur_stellung). Leer = nicht erreichbar.
func _wall_weg(von: Vector2i, nach: Vector2i, strahl: float = 0.0) -> Array:
	var gegnerweg := {}
	for c: Vector2i in karte.pfad:
		gegnerweg[c] = true
	if karte.inhalt(von) != Karte.WALL or gegnerweg.has(von):
		return []
	var vorgaenger: Dictionary = {von: von}
	var offen: Array[Vector2i] = [von]
	var i := 0
	while i < offen.size() and i < 400:
		var c := offen[i]
		i += 1
		if Vector2(nach - c).length() <= strahl:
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


# ---------------------------------------------------------------- Stampfen

const STAMPF_HUB_SEK := 0.35   # so lange hebt er den Fuß, dann schlägt er auf

## Alle stampf_alle Sekunden, sobald ein Gegner im Umkreis ist: Schaden und kurz halbes Tempo für alle dort.
func _stampfe(z: Vector2i, w: Dictionary, delta: float, ort: Vector2) -> void:
	var alle := float(karte.turm_wert(z, "stampf_alle", 0.0))
	if alle <= 0.0:
		return
	var weite := float(karte.turm_wert(z, "stampf_weite", 1.8)) * Werte.ZELLE
	if float(w["stampf_an"]) >= 0.0:   # Fuß ist oben
		w["stampf_an"] = float(w["stampf_an"]) + delta
		if float(w["stampf_an"]) >= STAMPF_HUB_SEK:
			w["stampf_an"] = -1.0
			w["stampf"] = alle
			_stampf_schlag(z, ort, weite)
		return
	w["stampf"] = maxf(0.0, float(w["stampf"]) - delta)
	if float(w["stampf"]) > 0.0 or _im_umkreis(ort, weite).is_empty():
		return
	w["stampf_an"] = 0.0
	if _lebt(w["koloss"]):
		(w["koloss"] as Einheit)._sprite.einmal_name("stampf", STAMPF_HUB_SEK * 2.0)
	elif spiel.turmbilder.has(z):
		(spiel.turmbilder[z] as TurmBild).stampfe(STAMPF_HUB_SEK)


func _im_umkreis(ort: Vector2, weite: float) -> Array:
	return spiel.gegner.filter(func(g: Variant) -> bool:
		return is_instance_valid(g) and (g as Gegner).leben > 0.0 and ort.distance_to((g as Gegner).position) <= weite and not spiel._geschuetzt(g))


func _stampf_schlag(z: Vector2i, ort: Vector2, weite: float) -> void:
	spiel.schadensquelle = "turm:truppen"
	spiel.schuetze = null
	spiel.schadensobjekt = z
	spiel.schuss_herkunft = ort
	var sek := float(karte.turm_wert(z, "stampf_sek", 1.0))
	var tempo := float(karte.turm_wert(z, "stampf_tempo", 0.5))
	var schaden := float(karte.turm_wert(z, "stampf_schaden", 40.0))
	var je := _kreuz(z, "koloss+sturm")
	if not je.is_empty() and tuerme.has(z):
		schaden *= 1.0 + float(je["je_gunner"]) * float(tuerme[z]["drin"])
	var wecken := _kreuz(z, "koloss+werkstatt")
	if not wecken.is_empty():
		for t: Vector2i in karte.turm_schaden.keys():
			if karte.turm_lahm(t) and karte.mitte(t).distance_to(ort) <= float(wecken["weite"]) * Werte.ZELLE:
				karte.turm_schaden.erase(t)
				karte.queue_redraw()
				effekte.funken(karte.mitte(t), 3.0)
				_zaehle("geweckt")
	for g: Gegner in _im_umkreis(ort, weite):
		g.frost_tempo = minf(g.frost_tempo, tempo) if g.gefroren > 0.0 else tempo
		g.gefroren = maxf(g.gefroren, sek)
		g.nimm_schaden(schaden)
	_aufschlag(ort, weite, 2.5)
	_zaehle("stampf")


## Druckring, Staub nach beiden Seiten, kurzes Beben und der Aufschlagklang.
func _aufschlag(ort: Vector2, weite: float, beben: float) -> void:
	effekte.welle(ort + Vector2(0, 16), weite, Color(Werte.TURMARTEN["truppen"]["farbe"]), "druckring", 0.45)
	_staub(ort)
	effekte.wackeln = maxf(effekte.wackeln, beben)
	Ton.am_ort(spiel, "koloss_stampf", ort)


# ---------------------------------------------------------------- Koloss (dritte Stufe)

## Wohin er vom Wall springt: lieber nach vorn oder zur Seite als hinter den Wall.
func _absprung(z: Vector2i) -> Vector2i:
	for n: Vector2i in [Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP]:
		if karte.ist_frei(z + n):
			return z + n
	return Karte.KEINE


func _koloss_los(z: Vector2i, w: Dictionary, cp: Vector2i) -> bool:
	var raus := _absprung(z)
	if raus == Karte.KEINE:
		return false
	var weg := karte.einheiten_weg(raus, cp)
	if weg.is_empty() and raus != cp:
		return false
	for p: Dictionary in w["piloten"]:
		if str(p["stand"]) == "weg":
			_pilot_heim(p, false)   # die Piloten steigen mit ein
	var e := Einheit.new()
	e.wach_turm = z   # nimmt keine Stellung (einheit.gd _suche_posten)
	spiel.figuren.add_child(e)
	e.start(spiel, karte, "technogunner", z, _truppenstufe(z), "")
	e.halt = true
	e.klon = true
	e._schutz_rest = 0.0
	e.zustand = Einheit.Zustand.BODEN
	e.daten["name"] = "Wandelturm"   # sprache: fest (Kennung in den Einheitendaten wie „Werkschutz“, wird nicht angezeigt)
	e.max_leben = karte.turm_leben(z)   # mit Schwerer Rüstung
	e.leben = e.max_leben
	e.position = karte.mitte(z) + Vector2(0, -10)   # steht erst oben auf dem Wall, springt dann hinunter
	e._punkte.clear()
	if _koloss_blatt():
		# Pixel-Blatt (derselbe Turm auf zwei Beinen) – als Sprite2D sieht man ihn auch in HD-2D
		e._sprite.einrichten(KOLOSS_DATEN)
		e._sprite.visible = true
		w["k_fuss"] = e._sprite.offset.y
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
	# erst auf dem Wall aufstehen, dann im Bogen auf das freie Feld springen
	w["anim"] = "raus"
	w["anim_t"] = 0.0
	w["anim_von"] = karte.mitte(z) + Vector2(0, -10)
	w["anim_nach"] = karte.mitte(raus)
	_staub(karte.mitte(z))
	Ton.am_ort(spiel, "koloss_wandel", karte.mitte(z), "ringwechsel")
	_zaehle("koloss_los")
	return true


const VERWANDLUNG_SEK := 1.3
const SPRUNG_AB := 0.6          # Anteil der Verwandlung, den er auf dem Wall aufsteht; danach springt er
const KOLOSS_DATEN := {"blatt": "res://assets/neu/tuerme/koloss.png", "zelle": 96, "fuss": 4.0, "bilder": [4, 8, 4, 8, 8, 6],
	"reihen": {"stampf": 3, "auf": 4, "tod": 5}, "angriff_dauer": 0.3, "massstab": 1.1}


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
		_wrack(w)
		_zaehle("koloss_gefallen")
		return
	var k: Einheit = e
	w["k_ort"] = k.position
	w["k_links"] = k._sprite.flip_h
	_stampfe(z, w, delta, k.position)
	if float(w["stampf_an"]) >= 0.0:
		return   # beim Stampfen bleibt er stehen
	var weite := float(Werte.stufe4_eintrag("truppen", "wandel")["wandel_felder"])
	if str(w["k"]) == "geht":
		var cp := _bedrohter_cp(z, weite)
		if cp == Karte.KEINE:
			w["k_ruhe"] = float(w["k_ruhe"]) + delta
			if float(w["k_ruhe"]) >= float(karte.turm_wert(z, "ausfall_ruhe", 3.0)):
				var heim := _absprung(z)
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


## Verwandlung abspielen. „raus“: auf dem Wall aus der Hocke aufstehen (das Turmbild weicht dem Koloss), dann im Bogen
## hinunterspringen und aufstampfen. „rein“: dasselbe rückwärts, ohne Schaden.
func _verwandlung(z: Vector2i, w: Dictionary, delta: float) -> void:
	var k: Einheit = w["koloss"]
	var raus := str(w["anim"]) == "raus"
	var vorher := clampf(float(w["anim_t"]) / VERWANDLUNG_SEK, 0.0, 1.0)
	w["anim_t"] = float(w["anim_t"]) + delta
	var a := clampf(float(w["anim_t"]) / VERWANDLUNG_SEK, 0.0, 1.0)
	var b := a if raus else 1.0 - a   # 0 = hockt auf dem Wall, 1 = steht unten
	var sprung := clampf((b - SPRUNG_AB) / (1.0 - SPRUNG_AB), 0.0, 1.0)
	var oben: Vector2 = w["anim_von"] if raus else w["anim_nach"]
	var unten: Vector2 = w["anim_nach"] if raus else w["anim_von"]
	k.position = oben.lerp(unten, sprung)
	k.set_meta("hd_wallhoehe", 1.0 - sprung)
	if _koloss_blatt():
		k._sprite.set_process(false)   # Bilder von hier aus, vorwärts wie rückwärts
		k._sprite._reihe = int(KOLOSS_DATEN["reihen"]["auf"])
		k._sprite._zeige(mini(7, int(b / SPRUNG_AB * 8.0)))
		var ms := lerpf(TurmBild.massstab("truppen"), float(KOLOSS_DATEN["massstab"]), sprung)
		k._sprite.scale = Vector2(ms * (1.0 - 0.08 * sin(sprung * PI)), ms * (1.0 + 0.1 * sin(sprung * PI)))   # im Sprung gestreckt
		k._sprite.offset.y = float(w["k_fuss"]) - sin(sprung * PI) * Werte.ZELLE * 0.6 / ms   # der Bogen nur im Bild, die Füße bleiben über Wall und Feld
	if spiel.turmbilder.has(z):
		(spiel.turmbilder[z] as Node2D).visible = not raus and a >= 1.0
	if raus and vorher < SPRUNG_AB and a >= SPRUNG_AB:
		_staub(oben)   # Absprung
	if a < 1.0:
		return
	w["anim"] = ""
	k.remove_meta("hd_wallhoehe")
	if _koloss_blatt():
		k._sprite.set_process(true)
		k._sprite.steh_auf()
		k._sprite.offset.y = float(w["k_fuss"])
		k._sprite.scale = Vector2.ONE * float(KOLOSS_DATEN["massstab"])
	if raus:
		_stampf_schlag(z, k.position, float(karte.turm_wert(z, "stampf_weite", 2.0)) * Werte.ZELLE)   # Landung
		w["stampf"] = float(karte.turm_wert(z, "stampf_alle", 4.0))
	else:
		_koloss_entfernen(z, w)


## Staub links und rechts neben den Füßen (die stehen unter `ort`), damit die Figur frei bleibt.
func _staub(ort: Vector2) -> void:
	for x: float in [-26.0, 26.0]:
		effekte.fx("staub", ort + Vector2(x, 24.0), 0.45, x < 0.0)


## Gefallen: der Koloss bricht zusammen, das Wrack bleibt kurz liegen und verblasst.
func _wrack(w: Dictionary) -> void:
	var ort: Vector2 = w.get("k_ort", Vector2.INF)
	if ort == Vector2.INF or not _koloss_blatt():
		return
	var traeger := Node2D.new()
	traeger.position = ort
	spiel.figuren.add_child(traeger)
	var f := Figur.new()
	traeger.add_child(f)
	f.einrichten(KOLOSS_DATEN)
	f.flip_h = bool(w.get("k_links", false))
	f.stirb(0.9)
	_aufschlag(ort, Werte.ZELLE, 3.0)
	var tw := traeger.create_tween()
	tw.tween_interval(3.0)
	tw.tween_property(f, "scale:y", 0.0, 0.4)
	tw.tween_callback(traeger.queue_free)


func _koloss_zurueck(z: Vector2i, w: Dictionary) -> void:
	# erst zurück auf den Wall springen (Verwandlung „rein“), dann aufräumen
	var k0: Einheit = w["koloss"]
	w["anim"] = "rein"
	w["anim_t"] = 0.0
	w["anim_von"] = k0.position
	w["anim_nach"] = karte.mitte(z) + Vector2(0, -10)
	Ton.am_ort(spiel, "koloss_wandel", k0.position, "ringwechsel")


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
	_staub(karte.mitte(z))
	_zaehle("koloss_heim")


# ---------------------------------------------------------------- Aufräumen

func _aufloesen(z: Vector2i) -> void:
	var w: Dictionary = tuerme[z]
	for e: Variant in (w["einheiten"] as Array) + [w["koloss"]] + (w["piloten"] as Array).map(func(p: Dictionary) -> Variant: return p["e"]):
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
	_leit.clear()
	karte.turm_ruestung.clear()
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
		for p: Dictionary in w["piloten"]:
			if str(p["stand"]) == "weg" and bool(p["an"]) and p["ziel"] != Karte.KEINE:
				_zeichne_schluessel(karte.mitte(p["ziel"]) + Vector2(0, -34))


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
