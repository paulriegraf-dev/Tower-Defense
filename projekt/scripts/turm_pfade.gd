class_name TurmPfade
extends Node2D
## Stufe 2 und 3 der fünf Formtürme außerhalb von Brakk-Mode und Befehl 24 (Werte.TURM_STUFE_2_WAHL, TURM_STUFE_3_NEU):
## rechnet die Werte eines Turms mit Stufe-2-Wahl aus, wirkt die neuen Stufe-3-Fähigkeiten und hält die Deckel ein.
## Kindknoten von main.gd (`spiel.turm_pfade`). Die Verwandlungen der Stufe 4 stehen in turm_stufe4.gd und turm_formen.gd.

var spiel: Node
var karte: Karte
var effekte: Effekte
var zaehler: Dictionary = {}     # Ereignisse für Tests und Bericht
var _bresche: Dictionary = {}    # Geschütz -> {Gegner-ID: Treffer seit der letzten Bresche}


func richte_ein(s: Node) -> void:
	spiel = s
	karte = s.karte
	effekte = s.effekte


func _zaehle(was: String) -> void:
	zaehler[was] = int(zaehler.get(was, 0)) + 1


## Gelten die neuen Regeln in dieser Partie?
func an() -> bool:
	return not spiel.brakk_modus and spiel.order24 == null


## Alles, was nur eine Runde lang gilt.
func runde_ende() -> void:
	_bresche.clear()
	for e in spiel.einheiten:
		if is_instance_valid(e):
			e.puls_schild = 0.0


# ---------------------------------------------------------------- Werte

## Wert `schluessel` eines Formturms mit Stufe-2-Wahl `w2`: Grundwert der Turmart (`wert`) -> Grundpaket -> Stufe-2-Wahl ->
## Stufe-3-Fähigkeit `f3` -> Verwandlung `s4`. Setzt die Verwandlung den Wert neu, rechnen „mit“ (Stufe 3) und die
## Faktoren der Stufe-2-Wahl noch einmal darauf.
static func wert(art: String, w2: String, stufe: int, f3: String, s4: String, schluessel: String, w: Variant) -> Variant:
	w = (Werte.TURM_STUFE_2_GRUND.get(art, {}) as Dictionary).get(schluessel, w)
	var wahl := Werte.turm_stufe_2_eintrag(art, w2)
	w = _rechne(wahl, schluessel, w)
	if stufe >= 3:
		var f: Dictionary = Werte.turm_stufe_3(art).get(f3, {})
		var neu: Dictionary = f.get("neu", {})
		if neu.has(schluessel) or neu.has(schluessel + "_mal") or neu.has(schluessel + "_plus"):
			w = _rechne(neu, schluessel, w)
		elif f.has(schluessel):
			w = f[schluessel]
	if stufe >= 4 and s4 != "":
		var e := Werte.stufe4_eintrag(art, s4)
		var mit: Dictionary = (e.get("mit", {}) as Dictionary).get(f3, {})
		var gesetzt := e.has(schluessel)
		w = _rechne(mit, schluessel, e.get(schluessel, w))
		w = (wahl.get("s4", {}) as Dictionary).get(schluessel, w)
		if gesetzt:
			w = _faktoren(wahl, schluessel, w)
	return w


static func _rechne(e: Dictionary, schluessel: String, w: Variant) -> Variant:
	return _faktoren(e, schluessel, e.get(schluessel, w))


static func _faktoren(e: Dictionary, schluessel: String, w: Variant) -> Variant:
	if w == null:
		return null
	if e.has(schluessel + "_mal"):
		w = float(w) * float(e[schluessel + "_mal"])
	if e.has(schluessel + "_plus"):
		w = float(w) + float(e[schluessel + "_plus"])
	return w


# ---------------------------------------------------------------- Deckel

## Wie lange `g` jetzt stillstehen darf, wenn ihn etwas `sek` Sekunden anhalten will (Schockfrost, Kryo-Kern, Späher,
## Lafette, Hülsenregen, Batterie). Je Gegner zählt ein Konto: höchstens „still_sek“ in „still_fenster“ Sekunden, Große
## einen Anteil davon. Gezählt wird nur, was über den schon laufenden Stillstand hinausgeht.
func stillstand(g: Gegner, sek: float) -> float:
	if not an():
		return sek
	var laeuft := maxf(0.0, maxf(g.eingefroren, maxf(g.betaeubt, g.angehalten)))
	var mehr := sek - laeuft
	if mehr <= 0.0:
		return sek
	var d: Dictionary = Werte.TURM_DECKEL
	var jetzt := float(spiel._kampf_sek)
	var verbraucht := 0.0
	var konto: Array = []
	for k: Array in g.still_konto:
		if float(k[0]) > jetzt - float(d["still_fenster"]):
			konto.append(k)
			verbraucht += float(k[1])
	var grenze := float(d["still_sek"]) * (float(d["still_gross"]) if ist_gross(g) else 1.0)
	var frei := clampf(grenze - verbraucht, 0.0, mehr)
	if frei > 0.0:
		konto.append([jetzt, frei])
	if frei < mehr:
		_zaehle("still_gedeckelt")
	g.still_konto = konto
	return laeuft + frei if frei > 0.0 else 0.0


static func ist_gross(g: Gegner) -> bool:
	return TurmStufe4.gross(g) or bool(g.daten.get("gross", false))


# ---------------------------------------------------------------- Stufe 3: Bresche, Thermoschock, Frostlähmung

## Geschützturm `z` hat `g` getroffen: jeder soundsovielte Treffer auf dasselbe Ziel reißt es auf.
func bresche(z: Vector2i, g: Gegner) -> void:
	var jeder := int(karte.turm_wert(z, "bresche_jeder", 0))
	if jeder <= 0 or not is_instance_valid(g) or g._tot:
		return
	var konto: Dictionary = _bresche.get_or_add(z, {})
	var id: int = g.get_instance_id()
	konto[id] = int(konto.get(id, 0)) + 1
	if int(konto[id]) >= jeder:
		konto.erase(id)
		reisse_auf(g)


func reisse_auf(g: Gegner) -> void:
	var b: Dictionary = Werte.TURM_STUFE_3_NEU["geschuetz"]["bresche"]
	if g.offen <= 0.0:
		effekte.fx("treffer_c", g.position + Vector2(0, -10), 0.8, false, "turm:geschuetz")
		effekte.splitter(g.position, "geschuetz")
	g.offen = maxf(g.offen, float(b["bresche_sek"]))
	g.offen_panzer = float(b["bresche_panzer"]) if g.elite or g.boss or g.has_meta("boss") else INF
	g.queue_redraw()
	_zaehle("bresche")


## Faktor des Lanzenstrahls von `z` auf `g` (Thermoschock).
func thermo(z: Vector2i, g: Gegner) -> float:
	var kalt := float(karte.turm_wert(z, "thermo_bremse", 0.0)) if z != Karte.KEINE else 0.0
	if kalt <= 0.0:
		return 1.0
	if g.eingefroren > 0.0:
		return float(karte.turm_wert(z, "thermo_eis"))
	return kalt if g.gefroren > 0.0 or g.gebremst > 0.0 else 1.0


## Der Treffer hat Bremse und Eis verbraucht. Sprödes Eis und Lähmung laufen weiter.
func thermo_verbraucht(g: Gegner) -> void:
	effekte.welle(g.position, Werte.ZELLE * 0.55, Color("e5e8e7"), "staub", 0.45)   # Dampf
	g.gefroren = 0.0
	g.gebremst = 0.0
	g.eingefroren = 0.0
	_zaehle("thermo")


## Ein Frosttreffer des Kältespeichers `z`: bremst wie sein Puls, samt Stufe 2 und 3.
func bremse(z: Vector2i, g: Gegner) -> void:
	var sek := float(karte.turm_wert(z, "bremse_sek"))
	var tempo := float(karte.turm_wert(z, "bremse_tempo"))
	g.frost_tempo = minf(g.frost_tempo, tempo) if g.gefroren > 0.0 else tempo
	g.gefroren = maxf(g.gefroren, sek)
	if float(karte.turm_wert(z, "sproede", 0.0)) > 0.0:
		g.sproede = maxf(g.sproede, sek)
	frost_dazu(z, g, sek)


## Was der Frostturm `z` einem Gegner außer der Bremse mitgibt (Frostlähmung).
func frost_dazu(z: Vector2i, g: Gegner, sek: float) -> void:
	if float(karte.turm_wert(z, "laehm_tempo", 0.0)) > 0.0:
		if g.gelaehmt <= 0.0:
			_zaehle("laehmung")
		g.gelaehmt = maxf(g.gelaehmt, sek)


# ---------------------------------------------------------------- Heilturm

## So viel heilt der Heilturm `z` eine Truppe oder einen Turm mit dem Lebensanteil `anteil` (Erste Hilfe).
func heilmenge(z: Vector2i, menge: float, anteil: float) -> float:
	if anteil < float(karte.turm_wert(z, "erste_unter", 0.0)):
		return menge * float(karte.turm_wert(z, "erste_mal", 1.0))
	return menge


## Schutzpuls: was über das volle Leben hinausgeht, wird Schild (zusammen mit dem Entzugspuls höchstens doppelt so viel).
func schutzpuls(z: Vector2i, e: Einheit, ueberschuss: float) -> bool:
	var hoechst := float(karte.turm_wert(z, "schild_puls", 0.0))
	if hoechst <= 0.0:
		return false
	var jetzt := float(spiel._kampf_sek)
	if jetzt >= e.puls_schild_bis:
		e.puls_schild = 0.0
	var vorher := e.puls_schild
	e.puls_schild = maxf(vorher, minf(minf(hoechst, vorher + maxf(0.0, ueberschuss)), hoechst * 2.0 - e.entzug_schild))
	e.puls_schild_bis = jetzt + float(karte.turm_wert(z, "schild_halt", 0.0))
	if e.puls_schild > vorher:
		e.queue_redraw()
		_zaehle("schutzpuls")
		return true
	return false


## Instandsetzung: beschädigte Türme im Umkreis von `z` bekommen die Heilmenge.
## `sperre`/`sek`: Heilmunition wirkt auf jeden Turm nur alle `sek` Sekunden (Turm -> Kampfsekunde).
func heile_tuerme(z: Vector2i, menge: float, mitte: Vector2, weite: float, sperre: Dictionary = {}, sek: float = 0.0) -> void:
	for t: Vector2i in karte.turm_schaden.keys():
		if karte.turm_lahm(t) or karte.mitte(t).distance_to(mitte) > weite or float(sperre.get(t, -1.0)) > float(spiel._kampf_sek):
			continue
		if sek > 0.0:
			sperre[t] = float(spiel._kampf_sek) + sek
		var leben := karte.turm_leben(t)
		var rest := float(karte.turm_schaden[t]) - heilmenge(z, menge, 1.0 - float(karte.turm_schaden[t]) / maxf(1.0, leben))
		effekte.funken(karte.mitte(t))
		_zaehle("turm_geheilt")
		if rest <= 0.0:
			karte.turm_schaden.erase(t)
		else:
			karte.turm_schaden[t] = rest


# ---------------------------------------------------------------- Funkturm: Bodenkanal, Einsatzfunk

## Wirkt der Funkturm `t` auf die Stellung `z` (im Umkreis oder über sein Fabriknetz)?
func funk_wirkt(t: Vector2i, z: Vector2i) -> bool:
	return str(karte.turm_art.get(t, "")) == "funk" and karte.turm_aktiv(t) \
		and (Vector2(z - t).length() <= float(karte.turm_wert(t, "reichweite")) or spiel.turm_formen.netz_tuerme(z).has(t))


## Bodenkanal: Faktor auf die Pause einer Truppe am Boden.
func boden_faktor(e: Einheit) -> float:
	var bester := 1.0
	for t: Vector2i in karte.turm_wahl2:
		if str(karte.turm_wahl2[t]) == "boden" and karte.turm_aktiv(t) \
				and (karte.mitte(t).distance_to(e.position) <= float(karte.turm_wert(t, "reichweite")) * Werte.ZELLE \
				or (spiel.turm_formen.netz.get(e.fabrik_zelle, []) as Array).has(t)):
			bester = minf(bester, float(karte.turm_wert(t, "boden_faktor", 1.0)))
	return bester


## Eine Truppe fällt (main.einheit_gefallen, solange sie ihren Platz noch hat): Einsatzfunk ruft Ersatz.
func gefallen(e: Einheit) -> void:
	if e.zustand != Einheit.Zustand.AUF_POSTEN or not spiel.fabriken.has(e.fabrik_zelle):
		return
	for t: Vector2i in karte.turm_art:
		if not funk_wirkt(t, e.posten_zelle):
			continue
		var sek := float(karte.turm_wert(t, "einsatz_sek", 0.0))
		if sek <= 0.0:
			continue
		var f: Dictionary = spiel.fabriken[e.fabrik_zelle]
		f["timer"] = maxf(float(f["timer"]), float(spiel.produktion_sek()) - sek)
		f["einsatz"] = float(karte.turm_wert(t, "einsatz_tempo", 1.0))
		effekte.welle(karte.mitte(e.fabrik_zelle), Werte.ZELLE * 0.7, Color(Werte.TURMARTEN["funk"]["farbe"]), "funkpuls", 0.6)
		_zaehle("einsatz")
		return


## Die Fabrik `f` hat gerade `e` gebaut: Ersatz aus dem Einsatzfunk läuft schneller bis auf seinen Platz.
func neue_truppe(f: Dictionary, e: Einheit) -> void:
	if f.has("einsatz"):
		e.eil = float(f["einsatz"])
		f.erase("einsatz")


## Truppenturm `z` im Umkreis einer Kommandozentrale mit Einsatzfunk: seine Besatzung kommt schneller nach.
func besatzung_eil(z: Vector2i) -> float:
	for t: Vector2i in karte.turm_stufe4:
		if str(karte.turm_stufe4[t]) == "kommando" and funk_wirkt(t, z) and float(karte.turm_wert(t, "einsatz_sek", 0.0)) > 0.0:
			return float(karte.turm_wert(t, "einsatz_tempo", 1.0))
	return 1.0


# ---------------------------------------------------------------- Haupt- und Nebenpfad übers Kreuz

## Eintrag aus Werte.PFAD_KREUZ für das Bauwerk auf `z`, wenn es genau das Paar `paar` („hauptpfad+nebenpfad“) ausgebaut
## hat ({} = nein). Bei PliPlop und Batterie ist egal, welcher der beiden der Hauptpfad ist.
func kreuz(art: String, z: Vector2i, paar: String) -> Dictionary:
	if not an():
		return {}
	var haupt := ""
	var neben := ""
	match art:
		"truppen":
			haupt = spiel.truppenturm.haupt(z)
			neben = spiel.truppenturm.neben(z)
			if haupt + "+" + neben != paar:
				return {}
		"pliplop":
			haupt = spiel.turmfeuer.pp_pfad(z)
			neben = spiel.turmfeuer.pp_neben_pfad(z)
		"batterie":
			haupt = spiel.batterie_pfad(z)
			neben = spiel.batterie_neben(z)
	if haupt == "" or neben == "" or not (haupt + "+" + neben == paar or neben + "+" + haupt == paar):
		return {}
	return Werte.PFAD_KREUZ[art][paar]


## Erkennungsfarbe einer Fabrik (Reihenfolge des Baus) für kleine Zeichen: Nest mit zwei Plätzen, Fabriknetz.
const FABRIK_FARBEN := ["ffd34d", "7fe0ff", "ff8a3d", "7dff9a", "c9a6ff", "ff6b6b"]

static func fabrik_farbe(s: Node, f: Vector2i) -> Color:
	return Color(FABRIK_FARBEN[maxi(0, s.fabriken.keys().find(f)) % FABRIK_FARBEN.size()])
