class_name Namhaft
extends Node
## Namhafte Truppen – nur Anführer Sonde 7 im Normalmodus (Werte.af("namhafte")).
## Truppen sammeln Marken (erlebte Verluste in der Nähe) und werden ab NAMHAFT_MARKEN namhaft (Name aus
## Nemesis.EIGENNAMEN), kämpfen draußen besser (Frontbuff), überleben die Runde und marschieren zum HQ zurück.
## Elite (Fabrik-Stufe 4) gibt es nur für eine Fabrik mit namhafter Truppe; Elite-Fähigkeiten nur außerhalb des Nests.
## Marken und Name hängen an der Fabrik (Sonde 7: genau eine Truppe je Fabrik): fabriken[z]["marken"], ["namhaft"].
## Kindknoten von main.gd (`spiel.namhaft`). Im Brakk-Mode, Phantom-Angriff und Befehl 24 aus (an()).

var spiel: Node
var karte: Karte

var gefallene: Array = []      # [{"name", "runde"}] – Gedenkzeilen der Endtafel
var _bleiben: Array = []       # Rundenende: diese Truppen werden nicht gelöscht (bleibt())
var _marsch: Array = []        # Bauphase: Truppen auf dem Weg zu ihrem Platz vor dem HQ


func richte_ein(s: Node) -> void:
	spiel = s
	karte = s.karte


## Gilt für diese Partie? Nur Sonde 7 im Normalspiel (nicht Brakk-Mode, nicht Phantom-Angriff, nicht Befehl 24).
func an() -> bool:
	return spiel != null and bool(Werte.af("namhafte")) and not spiel.brakk_modus and spiel.phantom_modus != "angriff" and spiel.order24 == null


# ------------------------------------------------------------------ Fabrik und Truppe

## Fabrik-Eintrag der Truppe ({} = keine eigene Fabriktruppe: Pilot, Kommandant, Werkschutz, Klon …).
func _fabrik(e: Einheit) -> Dictionary:
	if e == null or not is_instance_valid(e) or e is Kommandant or e.ist_pilot or bool(e.daten.get("pilot", false)) or e.klon:
		return {}
	var f: Dictionary = spiel.fabriken.get(e.fabrik_zelle, {})
	if f.is_empty() or not (f["einheiten"] as Array).has(e):
		return {}
	return f


func marken(z: Vector2i) -> int:
	return int((spiel.fabriken.get(z, {}) as Dictionary).get("marken", 0))


func name_von(z: Vector2i) -> String:
	return str((spiel.fabriken.get(z, {}) as Dictionary).get("namhaft", ""))


## Die lebende Truppe dieser Fabrik (oder null).
func truppe(z: Vector2i) -> Einheit:
	var f: Dictionary = spiel.fabriken.get(z, {})
	if f.is_empty():
		return null
	for e in f["einheiten"]:
		if is_instance_valid(e) and (e as Einheit).leben > 0.0:
			return e
	return null


func ist_namhaft(e: Einheit) -> bool:
	var f := _fabrik(e)
	return not f.is_empty() and str(f.get("namhaft", "")) != ""


static func art(e: Einheit) -> String:
	return MgStellung.truppe(e)


func _lebende_namhafte() -> int:
	var n := 0
	for z: Vector2i in spiel.fabriken:
		if name_von(z) != "" and truppe(z) != null:
			n += 1
	return n


# ------------------------------------------------------------------ Marken und Aufstieg

## Aus main.einheit_gefallen (nicht Kommandant): Marken an alle Fabriktruppen im Umkreis, Tod setzt die eigene Fabrik zurück.
func gefallen(e: Einheit) -> void:
	if not an() or e is Kommandant or e.ist_pilot or bool(e.daten.get("pilot", false)):
		return
	var f := _fabrik(e)
	var frei := false
	var andere := not f.is_empty() and (f["einheiten"] as Array).any(func(u): return u != e and is_instance_valid(u) and (u as Einheit).leben > 0.0)
	if not f.is_empty() and not andere:   # mit „+1 Truppe“: Name und Marken bleiben, solange eine Truppe der Fabrik lebt
		if str(f.get("namhaft", "")) != "":
			gefallene.append({"name": str(f["namhaft"]), "runde": int(spiel.welle)})
			frei = true
		f["namhaft"] = ""
		f["marken"] = 0   # die nächste Truppe dieser Fabrik beginnt bei 0
	var weite := float(Werte.NAMHAFT["marken_felder"]) * Werte.ZELLE
	for u in spiel.einheiten:
		if u == e or not is_instance_valid(u) or u.leben <= 0.0 or u.position.distance_to(e.position) > weite:
			continue
		var fu := _fabrik(u)
		if fu.is_empty():
			continue
		fu["marken"] = int(fu.get("marken", 0)) + 1
	_pruefe_aufstieg()
	if frei:
		_pruefe_aufstieg()


## Wer genug Marken hat und einen freien Platz findet, wird namhaft (die meisten Marken zuerst).
func _pruefe_aufstieg() -> void:
	var kandidaten: Array = []
	for z: Vector2i in spiel.fabriken:
		if name_von(z) == "" and marken(z) >= Werte.NAMHAFT_MARKEN and truppe(z) != null:
			kandidaten.append(z)
	kandidaten.sort_custom(func(a: Vector2i, b: Vector2i): return marken(a) > marken(b))
	for z: Vector2i in kandidaten:
		if _lebende_namhafte() >= Werte.NAMHAFT_MAX_GLEICHZEITIG:
			return
		var n := _neuer_name()
		spiel.fabriken[z]["namhaft"] = n
		spiel.melde(tr("%s hat genug gesehen – namhaft.") % n, 5.0)


## Eigenname wie bei den Benannten in Befehl 24 (Nemesis.EIGENNAMEN, gleiche Auswahl: frei zufällig, in dieser Partie
## nicht doppelt). Nemesis._eigenname hängt an den Personenlisten von Befehl 24, darum hier dieselbe Auswahl.
func _neuer_name() -> String:
	var vergeben := {}
	for g: Dictionary in gefallene:
		vergeben[str(g["name"])] = true
	for z: Vector2i in spiel.fabriken:
		vergeben[name_von(z)] = true
	var frei: Array = []
	for n: String in Nemesis.EIGENNAMEN:
		if not vergeben.has(n):
			frei.append(n)
	if frei.is_empty():
		return str(Zufall.waehle(Nemesis.EIGENNAMEN as Array))
	return str(Zufall.waehle(frei))


# ------------------------------------------------------------------ Frontbuff und Elite-Fähigkeiten

## Draußen = nicht im MG-Nest, nicht im Turm, nicht in der Batterie.
static func draussen(e: Einheit) -> bool:
	return e.am_boden()


func buff_an(e: Einheit) -> bool:
	return an() and ist_namhaft(e) and draussen(e)


func elite_art(e: Einheit) -> String:
	if not an() or not bool(e.daten.get("elite", false)) or _fabrik(e).is_empty():
		return ""
	return art(e)


## Faktor auf die Pause zwischen zwei Schüssen (Einheit._feuere_auf).
func takt_faktor(e: Einheit) -> float:
	if not an() or not draussen(e):
		return 1.0
	var f := 1.0
	if elite_art(e) == "technogunner":
		f *= float(Werte.ELITE_FAEHIGKEIT_TRUPPE["technogunner"]["abkling"])   # Bollwerk: Dauerfeuer
	var weite := float(Werte.NAMHAFT["takt_felder"]) * Werte.ZELLE
	for u in spiel.einheiten:
		if u != e and is_instance_valid(u) and buff_an(u) and u.position.distance_to(e.position) <= weite:
			f /= float(Werte.NAMHAFT["takt"])   # kein Stapeln: ein Namhafter reicht
			break
	return f


## Faktor auf eingehenden Schaden (Einheit.nimm_schaden): Bollwerk deckt, wer bis 1 Feld hinter ihm steht.
func schutz_faktor(e: Einheit) -> float:
	if not an() or e.ist_pilot:
		return 1.0
	var w: Dictionary = Werte.ELITE_FAEHIGKEIT_TRUPPE["technogunner"]
	var weite := float(w["felder"]) * Werte.ZELLE
	for b in spiel.einheiten:
		if b == e or not is_instance_valid(b) or not draussen(b) or elite_art(b) != "technogunner":
			continue
		var vorn := Vector2.LEFT if b._sprite.flip_h else Vector2.RIGHT   # Blickrichtung = zum Ziel
		var rel: Vector2 = e.position - b.position
		var hinten := -rel.dot(vorn)
		if hinten > 0.0 and hinten <= weite and absf(rel.dot(vorn.orthogonal())) <= weite * 0.75:
			return 1.0 - float(w["schutz"])
	return 1.0


## Phantomschütze: Schüsse durchschlagen alle Gegner in Linie bis zur Reichweite (Einheit._durchschuss).
func durchschlag(e: Einheit) -> bool:
	return draussen(e) and elite_art(e) == "scharfschuetze"


## Aus main.gegner_besiegt: Kill des Phantomschützen in diesem Schritt → kurz getarnt.
func besiegt() -> void:
	var s: Variant = spiel.schuetze
	if s == null or not is_instance_valid(s) or not (s is Einheit) or not durchschlag(s as Einheit):
		return
	var e := s as Einheit
	if e.letzter_schuss == spiel.spielzeit():
		e.set_meta("nh_tarn_bis", spiel.spielzeit() + float(Werte.ELITE_FAEHIGKEIT_TRUPPE["scharfschuetze"]["tarn_sek"]))


## Getarnt: Gegner wählen ihn nicht als Ziel (main.fernziel, naechste_bodeneinheit).
func getarnt(e: Einheit) -> bool:
	return e.has_meta("nh_tarn_bis") and spiel.spielzeit() < float(e.get_meta("nh_tarn_bis"))


## Inferno: alle paar Sekunden ein Mörser über Wälle auf die dichteste Gruppe in Reichweite, danach ein Brandteppich.
func _inferno(e: Einheit) -> void:
	var w: Dictionary = Werte.ELITE_FAEHIGKEIT_TRUPPE["plasmawerfer"]
	if spiel.spielzeit() - float(e.get_meta("nh_inferno", -100.0)) < float(w["sek"]):
		return
	var r := float(w["radius"]) * Werte.ZELLE
	var dicht: Gegner = spiel.mg_stellung._dichteste(e.position, e.reichweite_jetzt() * Werte.ZELLE, r)
	if dicht == null:
		return
	e.set_meta("nh_inferno", spiel.spielzeit())
	var punkt := dicht.position
	var schaden := float(e.daten["schaden"])
	spiel.effekte.batterie_schuss(e.position + Vector2(0, -10), punkt, r)
	get_tree().create_timer(Effekte.BOLZEN_FLUG, false, true).timeout.connect(
		_inferno_einschlag.bind(punkt, r, schaden * float(w["mal"]), schaden * float(w["brand_mal"]), float(w["brand_sek"]),
			"fabrik:%d,%d" % [e.fabrik_zelle.x, e.fabrik_zelle.y]))


func _inferno_einschlag(punkt: Vector2, r: float, schaden: float, brand: float, sek: float, quelle: String) -> void:
	if not spiel.im_kampf():
		return
	spiel.schadensquelle = quelle
	spiel.flaechenschaden(punkt, r, schaden, Color("c8322e"))
	spiel._braende.append([punkt, r, sek, brand, quelle, "", 0])   # wie lege_brand, nur mit eigener Dauer
	spiel.effekte.brand(punkt, r, sek)


## Frontbuff: +30 % Schaden und Maximalleben (anteilig umgerechnet), solange die Truppe draußen ist.
func _buff_setzen(e: Einheit, an_jetzt: bool) -> void:
	if bool(e.get_meta("nh_buff", false)) == an_jetzt:
		return
	e.set_meta("nh_buff", an_jetzt)
	var fl := float(Werte.NAMHAFT["leben"])
	var fs := float(Werte.NAMHAFT["schaden"])
	var anteil := clampf(e.leben / maxf(e.max_leben, 0.001), 0.0, 1.0)
	e.max_leben = e.max_leben * fl if an_jetzt else e.max_leben / fl
	e.leben = anteil * e.max_leben
	e.daten["schaden"] = float(e.daten["schaden"]) * fs if an_jetzt else float(e.daten["schaden"]) / fs


# ------------------------------------------------------------------ Rundenende: Rückmarsch zum HQ

## Aus main._naechste_bauphase: true = diese Truppe bleibt (wird nicht gelöscht).
func bleibt(e: Einheit) -> bool:
	if not an() or not is_instance_valid(e) or e.leben <= 0.0 or e.kampfunfaehig or e.wach_turm != Karte.KEINE:
		return false
	if _fabrik(e).is_empty():
		return false
	if karte.ausbau.get(e.posten_zelle, Karte.FREI) == Karte.STELLUNG:
		e.set_meta("nh_nest", e.posten_zelle)   # runde_ende läuft erst nach dem Leeren der Stellungen
	_bleiben.append(e)
	return true


## Aus main._naechste_bauphase, nachdem Stellungen, Besatzungen und Türme geleert sind: Überlebende zurück in die
## Listen, voll geheilt, und im normalen Tempo zu ihrem Platz vor dem HQ.
func runde_ende() -> void:
	_marsch.clear()
	var liste := _bleiben.filter(func(e): return is_instance_valid(e))
	_bleiben.clear()
	for e: Einheit in liste:
		var nest: Vector2i = e.get_meta("nh_nest", Karte.KEINE)
		if karte.ausbau.get(nest, Karte.FREI) != Karte.STELLUNG:
			nest = Karte.KEINE
		_parken(e)
		e.leben = e.max_leben
		e.visible = true
		if not spiel.einheiten.has(e):
			spiel.einheiten.append(e)
		var f: Dictionary = spiel.fabriken[e.fabrik_zelle]
		if not (f["einheiten"] as Array).has(e):
			(f["einheiten"] as Array).append(e)
		if nest != Karte.KEINE and _an_nest(e, nest, false):
			continue   # MG-Besatzung wartet neben ihrem Nest
		e.remove_meta("nh_nest")
		_marsch.append(e)
	_aufstellen(false)


# ------------------------------------------------------------------ MG-Nester: Besatzung wartet davor

## Freies Bodenfeld direkt neben dem Nest – bevorzugt zur eigenen Basis hin, nie in der Gegnerzone, nicht doppelt belegt.
func _nest_platz(nest: Vector2i, fuer: Einheit) -> Vector2i:
	var zur_basis := 1 if karte.basis.x >= nest.x else -1
	for d: Vector2i in [Vector2i(zur_basis, 0), Vector2i(0, 1), Vector2i(0, -1), Vector2i(zur_basis, 1), Vector2i(zur_basis, -1), Vector2i(-zur_basis, 0)]:
		var z := nest + d
		if not karte.in_karte(z) or z.x < Werte.ZONE_SPALTEN or not karte.ist_begehbar(z):
			continue
		var belegt := false
		for e in spiel.einheiten:
			if e != fuer and is_instance_valid(e) and e.has_meta("nh_platz") and e.get_meta("nh_platz") == z:
				belegt = true
				break
		if not belegt:
			return z
	return Karte.KEINE


## Truppe `e` an ihr Nest stellen (sofort) oder hinlaufen lassen. false = kein Platz frei.
func _an_nest(e: Einheit, nest: Vector2i, sofort: bool) -> bool:
	var platz := _nest_platz(nest, e)
	if platz == Karte.KEINE:
		return false
	e.set_meta("nh_nest", nest)
	e.set_meta("nh_platz", platz)
	e._punkte.clear()
	if sofort or not e._plane_zur_zelle(platz):
		e.position = karte.mitte(platz)
	else:
		if not e._punkte.is_empty():
			e._punkte.remove_at(e._punkte.size() - 1)
		e._punkte.append(karte.mitte(platz))
		_marsch.append(e)
	return true


## Bauphase: Nester ohne Besatzung bekommen eine freie Truppe; steht eine Wartende auf einem neu bebauten Feld oder ist ihr
## Nest weg, weicht sie aus bzw. geht zum HQ.
func _nester_pflegen() -> void:
	if not Werte.mg_stellung():
		return
	var besetzt := {}
	for e in spiel.einheiten:
		if not is_instance_valid(e) or not e.has_meta("nh_nest") or _fabrik(e).is_empty():
			continue
		var nest: Vector2i = e.get_meta("nh_nest")
		if karte.ausbau.get(nest, Karte.FREI) != Karte.STELLUNG or besetzt.has(nest):
			e.remove_meta("nh_nest")
			e.remove_meta("nh_platz")
			_marsch.append(e)
			_aufstellen(false)
			continue
		besetzt[nest] = true
		if not karte.ist_begehbar(e.get_meta("nh_platz")):
			e.remove_meta("nh_platz")
			if not _an_nest(e, nest, false):
				e.remove_meta("nh_nest")
	for z: Vector2i in karte.ausbau:
		if karte.ausbau[z] != Karte.STELLUNG or besetzt.has(z):
			continue
		var beste: Einheit = null
		for e in spiel.einheiten:
			if is_instance_valid(e) and not (e is Kommandant) and not e.has_meta("nh_nest") and not _fabrik(e).is_empty() \
					and (beste == null or e.position.distance_to(karte.mitte(z)) < beste.position.distance_to(karte.mitte(z))):
				beste = e
		if beste == null:
			return
		_marsch.erase(beste)
		if _an_nest(beste, z, false):
			besetzt[z] = true


## Aus der Stellung, dem Nest, der Batterie oder dem Turm holen und am Boden ohne Ziel stehen lassen.
func _parken(e: Einheit) -> void:
	if e.posten_zelle != Karte.KEINE:
		if karte.posten.get(e.posten_zelle) == e:
			karte.posten.erase(e.posten_zelle)
		if karte.besatzung.has(e.posten_zelle):
			(karte.besatzung[e.posten_zelle] as Array).erase(e)
	e.posten_verloren()   # Turm frei, Bild zurück, Zustand BODEN
	e._wartet = false
	e.folge = null
	e.sturm_bis = 0.0
	e.sturm_ziel = Karte.KEINE
	e._gefolgt = false
	e._ausstehend.clear()
	e.set_meta("nh_tarn_bis", 0.0)
	if e._sprite != null:
		e._sprite.visible = true
		e._sprite.self_modulate.a = 1.0


## Plätze vor dem HQ (zum Gegner hin), Reihe für Reihe: namhafte vorn, dann nach Marken.
func _plaetze(n: int) -> Array:
	var b: Vector2i = karte.basis
	var aus: Array = []
	var x := b.x - 2
	while aus.size() < n and x >= 0:
		for dy in [-1, 0, -2, 1, -3, 2]:
			var z := Vector2i(x, b.y + dy)
			if z.y < 0 or z.y >= Werte.ZEILEN or not karte.ist_begehbar(z):
				continue
			for oy in [-9.0, 9.0]:
				aus.append([z, karte.mitte(z) + Vector2(0, oy)])
		x -= 1
	return aus


## sofort = auf den Platz stellen (Laden eines Zwischenstands), sonst hinlaufen.
func _aufstellen(sofort: bool) -> void:
	var reihe: Array = _marsch.filter(func(e): return is_instance_valid(e) and not e.has_meta("nh_nest"))   # MG-Besatzung: eigener Platz
	reihe.sort_custom(func(a: Einheit, b: Einheit):
		var na := ist_namhaft(a)
		var nb := ist_namhaft(b)
		if na != nb:
			return na
		return marken(a.fabrik_zelle) > marken(b.fabrik_zelle))
	var plaetze := _plaetze(reihe.size())
	for i in reihe.size():
		var e: Einheit = reihe[i]
		if i >= plaetze.size():
			break
		var ziel: Vector2i = plaetze[i][0]
		var punkt: Vector2 = plaetze[i][1]
		e._punkte.clear()
		if sofort or not e._plane_zur_zelle(ziel):
			e.position = punkt
		else:
			if not e._punkte.is_empty():
				e._punkte.remove_at(e._punkte.size() - 1)
			e._punkte.append(punkt)
		if e.position == punkt and e._punkte.is_empty():
			e._sprite.flip_h = false   # Blick nach rechts
	if sofort:
		_marsch.clear()


## Aus main.starte_welle: die Überlebenden laufen vom HQ zu ihrem Ziel – wie eine frisch gebaute Truppe.
func welle_beginnt() -> void:
	_marsch.clear()
	if not an():
		return
	for e in spiel.einheiten:
		if not is_instance_valid(e) or _fabrik(e).is_empty():
			continue
		e.remove_meta("nh_platz")   # die Wartenden stehen direkt am Nest: _suche_posten findet es als nächstes
		e.remove_meta("nh_nest")
		e._punkte.clear()
		e._marschziel = Karte.KEINE
		e.zustand = Einheit.Zustand.BODEN
		e.posten_zelle = Karte.KEINE
		e.schutz_geben()
		e._suche_posten()


## Hat sich die Fabrik in der Bauphase geändert (Ausbau, Elite, Umstellen)? Dann tritt die Truppe neu an –
## am selben Platz, mit den neuen Werten. Marken und Name hängen an der Fabrik und bleiben.
func _passt(e: Einheit, f: Dictionary) -> bool:
	var stufe := int(f.get("stufe", 0))
	var typ := str(f["typ"])
	var faehigkeit := str(f.get("faehigkeit", "")) if stufe >= 3 else ""   # wie Werte.einheit_daten
	var wahl2 := str(f.get("wahl2", "")) if stufe >= 2 and Werte.v2(typ) else ""
	return e.ausbaustufe == stufe and e.wahl2 == wahl2 and e.faehigkeit == faehigkeit \
		and str(e.daten["name"]) == str(Werte.EINHEITEN[typ]["name"])


func _neu_antreten(alt: Einheit, z: Vector2i) -> Einheit:
	var f: Dictionary = spiel.fabriken[z]
	var ort := alt.position
	var blick := alt._sprite.flip_h
	var punkte := alt._punkte.duplicate()
	var marschiert := _marsch.has(alt)
	(f["einheiten"] as Array).erase(alt)
	spiel.einheiten.erase(alt)
	_marsch.erase(alt)
	alt.queue_free()
	var e := Einheit.new()
	spiel.figuren.add_child(e)
	e.start(spiel, karte, f["typ"], z, int(f.get("stufe", 0)), str(f.get("faehigkeit", "")), str(f.get("wahl2", "")))
	_parken(e)
	e.position = ort
	e._sprite.flip_h = blick
	e._punkte.assign(punkte)
	spiel.einheiten.append(e)
	(f["einheiten"] as Array).append(e)
	if marschiert:
		_marsch.append(e)
	return e


## Zwischenstand: Marken, Namen, wer am HQ steht, Gefallene.
func speichern() -> Dictionary:
	var fab := {}
	for z: Vector2i in spiel.fabriken:
		var f: Dictionary = spiel.fabriken[z]
		var t := truppe(z)
		fab["%d,%d" % [z.x, z.y]] = {"marken": int(f.get("marken", 0)), "namhaft": str(f.get("namhaft", "")), "lebt": t != null}
		if t != null and t.has_meta("nh_nest"):
			var n: Vector2i = t.get_meta("nh_nest")
			fab["%d,%d" % [z.x, z.y]]["nest"] = [n.x, n.y]
	return {"fabriken": fab, "gefallene": gefallene.duplicate(true)}


## Laden mitten in der Bauphase (nach _naechste_bauphase): die Überlebenden stehen gleich vor dem HQ.
func laden(d: Dictionary) -> void:
	if not an():
		return
	gefallene = (d.get("gefallene", []) as Array).duplicate(true)
	var fab: Dictionary = d.get("fabriken", {})
	_marsch.clear()
	for schluessel: String in fab:
		var t := schluessel.split(",")
		var z := Vector2i(int(t[0]), int(t[1]))
		if not spiel.fabriken.has(z) or str(spiel.fabriken[z]["typ"]) == "pilot":
			continue
		var w: Dictionary = fab[schluessel]
		var f: Dictionary = spiel.fabriken[z]
		f["marken"] = int(w.get("marken", 0))
		f["namhaft"] = str(w.get("namhaft", ""))
		if bool(w.get("lebt", false)) and truppe(z) == null:
			var e := Einheit.new()
			spiel.figuren.add_child(e)
			e.start(spiel, karte, f["typ"], z, int(f.get("stufe", 0)), str(f.get("faehigkeit", "")), str(f.get("wahl2", "")))
			_parken(e)
			spiel.einheiten.append(e)
			(f["einheiten"] as Array).append(e)
			var n: Array = w.get("nest", [])
			if n.size() == 2 and karte.ausbau.get(Vector2i(int(n[0]), int(n[1])), Karte.FREI) == Karte.STELLUNG and _an_nest(e, Vector2i(int(n[0]), int(n[1])), true):
				continue
			_marsch.append(e)
	_aufstellen(true)


# ------------------------------------------------------------------ Elite nur mit Namhaftem

## Darf diese Fabrik Elite kaufen? (immer, wenn die Regel nicht gilt)
func elite_frei(z: Vector2i) -> bool:
	if not an():
		return true
	return truppe(z) != null and name_von(z) != ""


## Kleines Abzeichen oben im Fabrikmenü ("" = keins).
func abzeichen(z: Vector2i) -> String:
	if not an() or not spiel.fabriken.has(z) or str(spiel.fabriken[z]["typ"]) == "pilot":
		return ""
	if name_von(z) != "" and truppe(z) != null:
		return tr("%s · namhaft") % name_von(z)
	return tr("Marken %d/%d") % [mini(marken(z), Werte.NAMHAFT_MARKEN), Werte.NAMHAFT_MARKEN]


## Für den Stand-Vergleich des Fabrikmenüs (neu zeichnen, wenn sich Marken oder Name ändern).
func stand(z: Vector2i) -> String:
	return "" if not an() else "|%s|%d|%s" % [name_von(z), marken(z), truppe(z) != null]


## Zusatz zum Text des Elite-Knopfs: die Fähigkeit der Truppenart.
func elite_zusatz(typ: String) -> String:
	if not an() or not Werte.ELITE_FAEHIGKEIT_TRUPPE.has(typ):
		return ""
	var w: Dictionary = Werte.ELITE_FAEHIGKEIT_TRUPPE[typ]
	return " " + tr("Draußen: %s – %s.") % [tr(str(w["name"])), tr(str(w["text"]))]


## Anklicken: Name, Marken, Fabrik ("" = nichts Besonderes).
func info(e: Einheit) -> String:
	if not an() or not is_instance_valid(e):
		return ""
	var f := _fabrik(e)
	if f.is_empty():
		return ""
	var z := e.fabrik_zelle
	var kopf := tr("%s · namhaft") % name_von(z) if name_von(z) != "" else tr(str(e.daten["name"]))
	var teile: Array = [kopf, tr("Marken %d/%d") % [mini(marken(z), Werte.NAMHAFT_MARKEN), Werte.NAMHAFT_MARKEN],
		tr("%s-Fabrik (%d, %d)") % [tr(str(Werte.EINHEITEN[f["typ"]]["name"])), z.x, z.y]]
	if elite_art(e) != "":
		teile.append(tr("Elite: %s") % tr(str(Werte.ELITE_FAEHIGKEIT_TRUPPE[elite_art(e)]["name"])))
	return " · ".join(teile)


## Gedenkzeilen für die Endtafel (höchstens vier).
func gedenkzeilen() -> Array:
	var aus: Array = []
	if not an():
		return aus
	for i in gefallene.size():
		if aus.size() == 3 and gefallene.size() > 4:
			aus.append(tr("… und %d weitere Gefallene") % (gefallene.size() - 3))
			break
		aus.append(tr("Gefallen: %s, Runde %d") % [str(gefallene[i]["name"]), int(gefallene[i]["runde"])])
	return aus


# ------------------------------------------------------------------ Takt

func _physics_process(_takt: float) -> void:
	if not an():
		return
	var delta := Werte.sim_schritt()
	var kampf: bool = spiel.im_kampf()
	var bau: bool = spiel.phase == 0   # Phase.BAU
	for u in spiel.einheiten.duplicate():
		if not is_instance_valid(u) or u is Kommandant:
			continue
		var f := _fabrik(u)
		if f.is_empty():
			continue
		var e: Einheit = u
		if bau and not _passt(e, f):
			e = _neu_antreten(e, e.fabrik_zelle)
		_buff_setzen(e, buff_an(e))
		_schild(e)
		if kampf:
			if getarnt(e):
				e._sprite.self_modulate.a = 0.45
			elif e._sprite.self_modulate.a < 1.0:
				e._sprite.self_modulate.a = 1.0
			if elite_art(e) == "plasmawerfer" and draussen(e) and not e.kampfunfaehig:
				_inferno(e)
	if bau:
		_bauphase(delta)


var _nest_takt := 0.0


func _bauphase(delta: float) -> void:
	_nest_takt -= delta
	if _nest_takt <= 0.0:
		_nest_takt = 0.5
		_nester_pflegen()
	# Fabrik abgerissen oder zerstört: ihre Truppe geht mit
	for e in spiel.einheiten.duplicate():
		if is_instance_valid(e) and not (e is Kommandant) and not e.ist_pilot and not spiel.fabriken.has(e.fabrik_zelle) and e.wach_turm == Karte.KEINE:
			spiel.einheiten.erase(e)
			_marsch.erase(e)
			e.queue_free()
	for e: Einheit in _marsch.duplicate():
		if not is_instance_valid(e):
			_marsch.erase(e)
			continue
		if e._gehe(delta):
			e._sprite.flip_h = false   # Blick nach rechts
			e._sprite.bewegt(false)
			_marsch.erase(e)


## Namensschild über der Truppe (Name, Buff-Zeichen, Elite-Zeichen; in der Bauphase beim Überfahren die Marken).
func _schild(e: Einheit) -> void:
	var s := e.get_node_or_null("Namensschild") as Schild
	if s == null:
		s = Schild.new()
		s.name = "Namensschild"   # sprache: fest (Knotenname)
		s.nh = self
		s.e = e
		s.position = Vector2(0, -52)
		s.z_index = 5
		e.add_child(s)
	s.queue_redraw()


class Schild extends Node2D:
	var nh: Namhaft
	var e: Einheit
	const UMRISS := Color(0.05, 0.03, 0.08, 0.9)   # wie die Schilder der Benannten in Befehl 24
	const NAME := Color("e5e8e7")
	const AN := Color("70d0da")
	const AUS := Color("333e48")
	const GOLD := Color(1.0, 0.86, 0.45)

	func _draw() -> void:
		if nh == null or not is_instance_valid(e):
			return
		var z := e.fabrik_zelle
		var nm := nh.name_von(z)
		var elite := nh.elite_art(e)
		var maus := get_global_mouse_position().distance_to(e.global_position + Vector2(0, -8)) < 22.0
		var zeigen_marken: bool = (maus or e.ausgewaehlt) and nh.spiel.phase == 0
		if nm == "" and elite == "" and not zeigen_marken:
			return
		var font := ThemeDB.fallback_font
		var gr := 9
		var breite := font.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, gr).x if nm != "" else 0.0
		var x := -breite / 2.0
		if nm != "":
			draw_string_outline(font, Vector2(x, 0), nm, HORIZONTAL_ALIGNMENT_LEFT, -1, gr, 4, UMRISS)
			draw_string(font, Vector2(x, 0), nm, HORIZONTAL_ALIGNMENT_LEFT, -1, gr, GOLD if elite != "" else NAME)
			# Buff-Zeichen: Winkel links vom Namen – leuchtet draußen, ruht im Nest/Turm
			var farbe := AN if nh.buff_an(e) else AUS
			var p := Vector2(x - 6, -3)
			draw_colored_polygon(PackedVector2Array([p + Vector2(-3, 2), p + Vector2(0, -2), p + Vector2(3, 2), p + Vector2(0, 0)]), farbe)
		if elite != "":
			_elite_zeichen(Vector2(breite / 2.0 + 6.0 if nm != "" else 0.0, -3), elite)
		if zeigen_marken:
			var t := tr("Marken %d/%d") % [mini(nh.marken(z), Werte.NAMHAFT_MARKEN), Werte.NAMHAFT_MARKEN]
			var b2 := font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x
			draw_string_outline(font, Vector2(-b2 / 2.0, 10), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, 4, UMRISS)
			draw_string(font, Vector2(-b2 / 2.0, 10), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, AN)

	## Kleines Zeichen der Elite-Fähigkeit: Bollwerk = Schild, Phantomschütze = Raute, Inferno = Flamme.
	func _elite_zeichen(p: Vector2, art: String) -> void:
		var pts: PackedVector2Array
		var farbe := GOLD
		match art:
			"technogunner":
				pts = PackedVector2Array([p + Vector2(-3, -3), p + Vector2(3, -3), p + Vector2(3, 0), p + Vector2(0, 3), p + Vector2(-3, 0)])
				farbe = Color("70d0da")
			"scharfschuetze":
				pts = PackedVector2Array([p + Vector2(0, -4), p + Vector2(3, 0), p + Vector2(0, 4), p + Vector2(-3, 0)])
				farbe = Color("b89cc4")
			_:
				pts = PackedVector2Array([p + Vector2(0, -4), p + Vector2(3, 2), p + Vector2(0, 3), p + Vector2(-3, 2)])
				farbe = Color("c8322e")
		var umriss := PackedVector2Array(pts)
		umriss.append(pts[0])
		draw_colored_polygon(pts, farbe)
		draw_polyline(umriss, UMRISS, 1.0)
