class_name EliteWellen
extends Node
## Elitewellen – wählbar als Herausforderung „elitewellen“ (Werte.HERAUSFORDERUNGEN).
## Zwei Akte (R11–14, 15–18; 12.12. die frühen Akte gestrichen) mit je einer Elite-Gegnerart, gezogen Akt für Akt aus Pools (Werte.ELITE_POOLS),
## kein Typ zweimal. Die feste Welle v2 bleibt die Grundlage, der Akt legt sich darüber:
##   1. alle Gegner des Akt-Typs bekommen das Special (Runden 1–3 immer; in der Boss-Runde, bis der Boss fällt),
##   2. Zusatztrupps des Typs obendrauf (Form V1–V3 je Akt-Runde, mit normaler Beute),
##   3. in der letzten Akt-Runde der Boss – kommt er durch, ist die Partie verloren.
## Runde 20: die Specials beider Akte sind aktiv. Sandbox: `sandbox_typ` erzwingt für die nächste Runde Akt-Typ + Boss.
## Entwurf: Projekt claude/Elitewellen-Entwurf-04-12.md. Werte: werte.gd Block „9.12. Elitewellen“.

var spiel: Node
var karte: Karte

var akte: Array[String] = []         # gezogene Typen je Akt (Index 0–3)
var _akte_samen := -1                # mit diesem Samen gezogen (-1 = von außen gesetzt: Zwischenstand, Test)
var sandbox_typ := ""                # Sandbox: nächste Runde mit diesem Akt-Typ …
var sandbox_form := 1                # … in dieser Form: 1–3 = Variante V1–V3, 4 = Boss-Runde

var _typen: Array[String] = []       # Akt-Typen, deren Special in dieser Runde gilt
var _special_aus := false            # in der Boss-Runde: Boss gefallen, Special erloschen
var boss: Gegner = null              # der Boss dieser Runde (solange er lebt)
var _boss_typ := ""
var _boss_in := -1.0                 # Sekunden bis zum Boss-Auftritt (-1 = keiner geplant)
var _boss_beute := 0
var _salven: Array = []              # Hunde-Akt V3: {"zeit": s, "anzahl": n, "cp": bool, "geflogen": bool}
var _boss_mitte := false             # E2: Boss kommt zur Rundenmitte (die Hälfte der Trupps ist unterwegs)
var _trupps_gesamt := 0
var _gefallene: Array = []           # E2: die letzten Gefallenen (für den Chefarzt): {typ, pos, ziel, zeit}
var _ansicht: Node2D = null          # E2: Trümmer des Bohrmeisters; E3: Banner, Granatwolken, Marke
var banner: Array = []               # E3: {pos, bis, mal, weit, traeger}
var zonen: Array = []                # E3: Granatwolken {sorte, pos, r, bis}
var _marke: Dictionary = {}          # E3: Belagerer – {z, in}
var _turm_still: Dictionary = {}     # E3: EMP – Turm -> bis (Kampfsekunden)
var _fabrik_stopp: Dictionary = {}   # E3: EMP – Fabrik -> bis
var _folge_nr := 0                   # E3: nächste Granatsorte der Runde
var _fahne_cp: Dictionary = {}       # E3: Fahnen, die schon einen Checkpoint betreten haben
var _gekapert: Dictionary = {}       # E4: Turm -> {rest, takt} (gerade gekapert)
var _kaper_fertig: Dictionary = {}   # E4: Türme, die in dieser Runde schon gekapert waren
var _wartend: Node2D = null          # E-UI: Elite bzw. Boss wartet in der Bauphase in der Myriaden-Zone
var _wartend_fuer := ""              # für welche Runde/Typ/Form er steht
var _angesagt := -1                  # Runde, deren Akt-Banner schon lief


func richte_ein(s: Node) -> void:
	spiel = s
	karte = s.karte


## Elitewellen laufen (normales Spiel mit der Herausforderung, nicht Brakk-Modus, Phantom, Befehl 24).
func aktiv() -> bool:
	return str(spiel.herausforderung) == "elitewellen" and not spiel.brakk_modus and str(spiel.phantom_modus) == "" and spiel.order24 == null


## Phantom-Modus: Akt-Typ und Boss kommen vom Angreifer (Angriff: seine Wahl im Draft und die Boss-Karte im Plan;
## Verteidigung: aus der Aufzeichnung des Angriffs-Phantoms). Kein Ziehen, keine Zusatztrupps, keine Salven, keine Boss-Beute.
func phantom() -> bool:
	return spiel != null and str(spiel.phantom_modus) != ""


func _phantom_typ(runde: int) -> String:
	var t := ""
	if str(spiel.phantom_modus) == "angriff":
		t = Phantom.elite_typ(runde, spiel.phantom_partie.elite)
	else:
		t = str(spiel.phantom_partie.elite_der_runde(runde).get("typ", ""))
	return t if Werte.ELITE_AKTE.has(t) else ""


func _phantom_boss(runde: int) -> bool:
	if not Phantom.ist_boss_runde(runde) or _phantom_typ(runde) == "":
		return false
	if str(spiel.phantom_modus) == "angriff":
		return Phantom.hat_boss(spiel.phantom_partie.plaene.get(runde, []))
	return bool(spiel.phantom_partie.elite_der_runde(runde).get("boss", false))


## Nummer des Akts für Ansagen (Phantom-Modus: 1 und 2).
func _akt_nr(runde: int) -> int:
	return Phantom.elite_akt(runde) + 1 if phantom() else maxi(1, akt_von(runde))


## Was es kostet, wenn der Boss durchkommt (Satz hinter der Boss-Ansage).
func _durch_text() -> String:
	if phantom():
		return tr(" Kommt er durch, kostet das %d Leben.") % Werte.PHANTOM_BOSS_LEBEN
	return tr(" Kommt er durch, ist die Partie verloren.")


static func akt_von(runde: int) -> int:
	for i in Werte.ELITE_AKT_START.size():
		var a: int = Werte.ELITE_AKT_START[i]
		if runde >= a and runde < a + Werte.ELITE_AKT_LAENGE:
			return i + 1
	return 0


## Stufe 1–4 der Runde nach den früheren vier Akt-Lagen (Werte.ELITE_STUFEN_START) – für Pool und Stärke; 0 = keine.
static func stufe_von(runde: int) -> int:
	for i in Werte.ELITE_STUFEN_START.size():
		var a: int = Werte.ELITE_STUFEN_START[i]
		if runde >= a and runde < a + Werte.ELITE_AKT_LAENGE:
			return i + 1
	return 0


static func runde_im_akt(runde: int) -> int:
	var a := akt_von(runde)
	return 0 if a == 0 else runde - Werte.ELITE_AKT_START[a - 1] + 1


static func ist_boss_runde_nr(runde: int) -> bool:
	return runde_im_akt(runde) == Werte.ELITE_AKT_LAENGE


## Zieht die Akte (Pool der Stufe ihrer Startrunde, kein Typ zweimal; nur gebaute Akte). Gibt es zu wenige gebaute, wiederholen sie sich.
## Eigener Generator aus dem Samen der Partie: dieselbe Partie zieht dieselben Akte, und der Simulations-Zufall bleibt unberührt.
func ziehe() -> void:
	akte = []
	_akte_samen = Zufall.samen
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([Zufall.samen, "elitewellen"])
	for i in Werte.ELITE_AKT_START.size():
		var pool: Array = (Werte.ELITE_POOLS[clampi(stufe_von(Werte.ELITE_AKT_START[i]), 1, Werte.ELITE_POOLS.size()) - 1] as Array).filter(func(t: String) -> bool: return Werte.ELITE_GEBAUT.has(t) and not akte.has(t))
		if pool.is_empty():
			pool = Werte.ELITE_GEBAUT.filter(func(t: String) -> bool: return not akte.has(t))
		if pool.is_empty():
			pool = Werte.ELITE_GEBAUT.duplicate()
		akte.append(str(pool[rng.randi() % pool.size()]))


## Akte gezogen? Neu ziehen, wenn sie fehlen oder mit einem anderen Samen gezogen wurden (z. B. vor dem Partiestart abgefragt).
func _gezogen() -> void:
	if akte.size() < Werte.ELITE_AKT_START.size() or (_akte_samen >= 0 and _akte_samen != Zufall.samen):
		ziehe()


## Akt-Typ dieser Runde ("" = kein Akt). Sandbox: der dort gewählte.
func typ_der_runde(runde: int) -> String:
	if spiel.sandbox and sandbox_typ != "":
		return sandbox_typ
	if phantom():
		return _phantom_typ(runde)
	if not aktiv():
		return ""
	var a := akt_von(runde)
	if a == 0:
		return ""
	_gezogen()
	return akte[a - 1]


## Akt-Runde 1–4 (Sandbox: die gewählte Form).
func akt_runde(runde: int) -> int:
	if spiel.sandbox and sandbox_typ != "":
		return clampi(sandbox_form, 1, Werte.ELITE_AKT_LAENGE)
	if phantom():
		var a := Phantom.akt_beginn(runde)
		return 0 if a == 0 else runde - a + 1
	return runde_im_akt(runde)


func boss_runde(runde: int) -> bool:
	if phantom():
		return _phantom_boss(runde)
	return typ_der_runde(runde) != "" and akt_runde(runde) == Werte.ELITE_AKT_LAENGE


## Sandbox-Leiste: Akt und Form weiterschalten (aus → Typ V1 … Typ Boss → nächster Typ … → aus).
func sandbox_weiter(d: int) -> void:
	var liste: Array = [["", 1]]
	for t: String in Werte.ELITE_GEBAUT:
		for f in range(1, Werte.ELITE_AKT_LAENGE + 1):
			liste.append([t, f])
	var i := 0
	for k in liste.size():
		if liste[k][0] == sandbox_typ and (sandbox_typ == "" or liste[k][1] == sandbox_form):
			i = k
	var neu: Array = liste[posmod(i + d, liste.size())]
	sandbox_typ = neu[0]
	sandbox_form = neu[1]


func sandbox_text() -> String:
	if sandbox_typ == "":
		return tr("aus")
	var name := tr(str(Werte.ELITE_AKTE.get(sandbox_typ, {}).get("name", sandbox_typ)))
	return "%s %s" % [name, tr("Boss") if sandbox_form >= Werte.ELITE_AKT_LAENGE else "V%d" % sandbox_form]   # sprache: fest


## Typen, deren Special in dieser Runde gilt (Runde 20: beide Akte).
func special_typen(runde: int) -> Array[String]:
	var aus: Array[String] = []
	var t := typ_der_runde(runde)
	if t != "":
		aus.append(t)
	elif aktiv() and runde >= Werte.LETZTE_RUNDE:
		_gezogen()
		for a: String in akte:
			if not aus.has(a):
				aus.append(a)
	return aus


# ------------------------------------------------------------------ Welle

## Plan der Runde mit den Zusatztrupps des Akts (Grundlage: die feste Welle, unverändert).
func plan(runde: int, grund: Dictionary) -> Dictionary:
	var typ := typ_der_runde(runde)
	if typ == "":
		return grund
	var r := akt_runde(runde)
	if r < 1 or r > 3:
		return grund
	var p := maxi(1, stufe_von(runde))
	var neu := grund.duplicate(true)
	(neu["trupps"] as Array).append_array(zusatz(typ, r, p))
	return neu


## Zusatztrupps eines Akts: Form V1/V2/V3 (Akt-Runde `r`), Größe wächst mit der Akt-Position `p`.
## Umfang (Entwurf: „ein bis zwei Zusatztrupps“): etwa zwei Trupps zu `n` = 3 + p Einheiten, in der Form der Variante verteilt.
func zusatz(typ: String, r: int, p: int) -> Array:
	var n := 3 + p * Werte.ELITE_ZUSATZ_JE_AKT
	match typ:
		"hund":
			match r:
				1:
					# V1: oben, Mitte, unten gleichzeitig – zwei Pulse
					var aus: Array = []
					for puls in 2:
						for i in 3:
							var t := {"weg": "l", "typen": _viele("hund", maxi(2, ceili(n / 3.0))), "ausgang": ["oben", "mitte", "unten"][i], "dicht": true}
							if i > 0:
								t["pause"] = -Werte.TRUPP_PAUSE
							elif puls > 0:
								t["pause"] = 4.0
							aus.append(t)
					return aus
				2:
					# V2: Fünfer-Rudel, Fahne davor, mehrere Sanitäter – von der Seite mit den meisten Erdwällen, ohne Ansage
					var seite := _wallseite()
					var aus: Array = []
					for i in (1 if p <= 2 else 2):
						aus.append({"weg": "l", "typen": ["fahne"] + _viele("hund", 5) + ["sani", "sani"], "ausgang": seite, "form": "keil"})
					return aus
				3:
					# V3: Katapult-Zug – Fahnen und Hunde zu Fuß; die Würfe fliegen als Salven (runde_beginnt)
					var aus: Array = [{"weg": "l", "typen": ["fahne"] + _viele("hund", n), "form": "keil"}]
					if p >= 3:
						aus.append({"weg": "l", "typen": ["fahne"] + _viele("hund", n), "ausgang": "oben", "form": "keil"})
					return aus
		"schild":
			match r:
				1:
					# V1 Schildwall: drei Schilde nebeneinander, Hunde dicht dahinter, Sphären decken
					return [{"weg": "l", "typen": _viele("schild", 3) + _viele("hund", n) + _viele("sphaere", 2), "form": "front"}]
				2:
					# V2 Zangenschild: zwei Arme oben/unten zugleich, Schild vorn, Sanitäter und Hunde
					var h := maxi(2, ceili(n / 2.0))
					return [{"weg": "l", "typen": ["schild", "sani"] + _viele("hund", h), "ausgang": "oben", "form": "front"},
						{"weg": "l", "typen": ["schild", "sani"] + _viele("hund", h), "ausgang": "unten", "pause": -Werte.TRUPP_PAUSE, "form": "front"}]
				3:
					# V3 Phalanx: zwei Reihen Schild, Sphären dahinter (ohne Fahne – sonst zerreißt der Gleichschritt)
					return [{"weg": "l", "typen": _viele("schild", 4) + _viele("sphaere", 2 if p <= 2 else 3), "form": "front"}]
		"sprenger":
			match r:
				1:
					# V1 Abrisskommando: drei Pioniere hinter einem Schild, Hunde im Keil hinterher durch die Bresche
					return [{"weg": "l", "typen": ["schild"] + _viele("sprenger", 3), "form": "front"},
						{"weg": "l", "typen": ["fahne"] + _viele("hund", n - 1), "form": "keil"}]
				2:
					# V2 zwei Kolonnen oben/unten
					var h := maxi(1, n / 2)
					return [{"weg": "l", "typen": _viele("sprenger", 2) + _viele("hund", h), "ausgang": "oben", "form": "kolonne"},
						{"weg": "l", "typen": _viele("sprenger", 2) + _viele("hund", h), "ausgang": "unten", "pause": -Werte.TRUPP_PAUSE, "form": "kolonne"}]
				3:
					# V3 Bresche: Pioniere hinter Schilden; ein Wurf-Trupp landet in der ersten Bresche
					return [{"weg": "l", "typen": _viele("schild", 2) + _viele("sprenger", 3), "form": "front"},
						{"weg": "w", "typen": _viele("hund", 4), "wenn": "bresche"}]
		"sani":
			match r:
				1:
					# V1 Lazarett: Hunde mit zwei Sanitätern
					return [{"weg": "l", "typen": _viele("hund", n) + _viele("sani", 2), "form": "front"}]
				2:
					# V2 Verbandsplatz: Schild vorn, Hunde, drei Sanitäter
					return [{"weg": "l", "typen": ["schild"] + _viele("hund", n) + _viele("sani", 3), "form": "front"}]
				3:
					# V3 Zähe Front: zwei Schilde, Hunde, drei Sanitäter (ab Akt 3 ein zweiter Trupp)
					var aus: Array = [{"weg": "l", "typen": _viele("schild", 2) + _viele("hund", n) + _viele("sani", 3), "form": "front"}]
					if p >= 3:
						aus.append({"weg": "l", "typen": _viele("hund", n) + _viele("sani", 2), "ausgang": "oben", "form": "front"})
					return aus
		"sphaere":
			match r:
				1:
					# V1 Feuerlinie: drei Sphären hinter einem Schildträger – zugleich Hunde aus dem zweiten Ausgang
					return [{"weg": "l", "typen": ["schild"] + _viele("sphaere", 3), "ausgang": "oben", "form": "front"},
						{"weg": "l", "typen": _viele("hund", n), "ausgang": "unten", "pause": -Werte.TRUPP_PAUSE}]
				2:
					# V2 Rauch und Feuer: Rauchwerfer vorweg, Hunde als Schirm
					return [{"weg": "l", "typen": ["rauch"] + _viele("hund", n) + _viele("sphaere", 2), "form": "front"}]
				3:
					# V3 Stellungswechsel: zwei Gruppen 10 s versetzt, die zweite vom Ausgang nächst einer Fabrik
					return [{"weg": "l", "typen": ["schild"] + _viele("sphaere", 2), "form": "front"},
						{"weg": "l", "typen": _viele("sphaere", 2) + _viele("hund", maxi(2, n / 2)), "ausgang": _fabrikseite(), "pause": 10.0, "form": "front"}]
		"fahne":
			match r:
				1:
					# V1 Läufer: drei kleine Trupps aus wechselnden Ausgängen
					var aus: Array = []
					for a: String in ["oben", "mitte", "unten"]:
						aus.append({"weg": "l", "typen": ["fahne"] + _viele("hund", maxi(2, n / 2)), "ausgang": a, "form": "keil"})
					return aus
				2:
					# V2 Doppelzug auf zwei Checkpoints, Sanitäter dahinter
					var h := maxi(2, n / 2)
					return [{"weg": "l", "typen": ["fahne"] + _viele("hund", h) + ["sani"], "ausgang": "oben", "form": "keil"},
						{"weg": "l", "typen": ["fahne"] + _viele("hund", h) + ["sani"], "ausgang": "unten", "pause": -Werte.TRUPP_PAUSE, "form": "keil"}]
				3:
					# V3 Schildträger decken die Fahne; ein Wurf-Trupp, sobald sie einen Checkpoint betritt
					return [{"weg": "l", "typen": _viele("schild", 2) + ["fahne"] + _viele("hund", n), "form": "front"},
						{"weg": "w", "typen": _viele("hund", 4), "wenn": "fahne_cp"}]
		"rauch":
			match r:
				1:
					# V1 Vorhang: Rauch und Gas vorweg
					return [{"weg": "l", "typen": _viele("rauch", 2) + _viele("hund", n), "form": "kolonne"}]
				2:
					# V2 Klebefalle: zwei Arme mit Kleber, Schild und Hunde
					var h := maxi(2, n / 2)
					return [{"weg": "l", "typen": ["schild", "rauch"] + _viele("hund", h), "ausgang": "oben", "form": "front"},
						{"weg": "l", "typen": ["rauch"] + _viele("hund", h), "ausgang": "unten", "pause": -Werte.TRUPP_PAUSE, "form": "front"}]
				3:
					# V3 Fabrikangriff: Kleber auf den Ausgang, Schall auf die Stellungen, Sphären; Aufputsch für die Hunde
					return [{"weg": "l", "typen": _viele("rauch", 3) + _viele("sphaere", 2) + _viele("hund", n), "form": "kolonne"}]
		"belagerung":
			match r:
				1:
					# V1 ein Turm mit Hunde-Schirm, Wurf-Trupp beim Andocken
					return [{"weg": "l", "typen": ["belagerung"] + _viele("hund", n), "form": "front"},
						{"weg": "w", "typen": _viele("hund", 4), "wenn": "dock"}]
				2:
					# V2 zwei Türme oben/unten, 8 s versetzt, Sanitäter dazwischen
					return [{"weg": "l", "typen": ["belagerung"] + _viele("hund", 2), "ausgang": "oben"},
						{"weg": "l", "typen": ["belagerung", "sani"] + _viele("hund", 2), "ausgang": "unten", "pause": 8.0}]
				3:
					# V3 Sturmleiter: zweiter Turm aus demselben Ausgang hinterher, Sphären decken
					var a := _wallseite()
					return [{"weg": "l", "typen": ["belagerung"] + _viele("sphaere", 2), "ausgang": a, "form": "front"},
						{"weg": "l", "typen": ["belagerung"] + _viele("hund", n), "ausgang": a, "pause": 4.0}]
		"schwarm":
			match r:
				1:
					# V1 zwei Geister mit Sanitäter
					return [{"weg": "l", "typen": _viele("schwarm", 2) + ["sani"], "form": "front"}] + _schwarm_extra(p)
				2:
					# V2 Geisterzange plus Rauchwerfer
					return [{"weg": "l", "typen": ["schwarm"] + _viele("hund", 2), "ausgang": "oben"},
						{"weg": "l", "typen": ["schwarm", "rauch"] + _viele("hund", 2), "ausgang": "unten", "pause": -Werte.TRUPP_PAUSE}] + _schwarm_extra(p)
				3:
					# V3 Kette: drei Geister, 6 s Abstand
					var aus: Array = []
					for i in 3:
						aus.append({"weg": "l", "typen": ["schwarm"] + _viele("hund", 1 + p / 2), "pause": 6.0 if i > 0 else 0.0})
					return aus + _schwarm_extra(p)
	return []


## Schwarm-Akt: ein zusätzlicher Geister-Trupp je Akt-Runde (ab Akt-Position 2 mit zwei Geistern).
func _schwarm_extra(p: int) -> Array:
	return [{"weg": "l", "typen": _viele("schwarm", 1 if p < 2 else 2) + _viele("hund", 2), "ausgang": "mitte", "pause": 5.0}]


## E3: die Seite (oben/unten) mit der nächsten Fabrik (Sphären-Akt V3); ohne Fabrik die mit mehr Erdwällen.
func _fabrikseite() -> String:
	var oben := 0
	var unten := 0
	var mitte := Werte.ZEILEN / 2.0
	for z: Vector2i in karte.feld:
		if karte.feld[z] == Karte.FABRIK:
			if z.y < mitte:
				oben += 1 + (2 if karte.ausgefallen.has(z) else 0)
			else:
				unten += 1 + (2 if karte.ausgefallen.has(z) else 0)
	if oben == unten:
		return _wallseite()
	return "oben" if oben > unten else "unten"


static func _viele(typ: String, n: int) -> Array:
	var a: Array = []
	for i in n:
		a.append(typ)
	return a


## Die Seite (oben/unten), auf der der Verteidiger mehr Erdwälle gebaut hat.
func _wallseite() -> String:
	var oben := 0
	var unten := 0
	var mitte := Werte.ZEILEN / 2.0
	for z: Vector2i in karte.feld:
		if karte.feld[z] == Karte.WALL:
			if z.y < mitte:
				oben += 1
			else:
				unten += 1
	return "oben" if oben >= unten else "unten"


## Rundenbeginn (nach naechste_welle): Boss und Salven planen; der Wartende in der Zone tritt ab.
func runde_beginnt(runde: int) -> void:
	_raeume_wartend()
	banner = []
	zonen = []
	zonen_vorschau = []
	_marke = {}
	_turm_still = {}
	_fabrik_stopp = {}
	_folge_nr = 0
	_fahne_cp = {}
	_gekapert = {}
	_kaper_fertig = {}
	if str(spiel.phantom_modus) == "angriff":
		spiel.phantom_partie.elite_festlegen(runde)   # nicht gewählt = kein Elite-Akt (die Wahl steht dann fest)
	_typen = special_typen(runde)
	_special_aus = false
	boss = null
	_boss_typ = ""
	_boss_in = -1.0
	_salven = []
	var typ := typ_der_runde(runde)
	if typ == "" or not Werte.ELITE_AKTE.has(typ):
		if not _typen.is_empty():
			spiel.melde(tr("Letzte Runde: die Specials beider Akte sind aktiv."), 6.0)
		return
	var info: Dictionary = Werte.ELITE_AKTE[typ]
	var r := akt_runde(runde)
	var p := maxi(1, stufe_von(runde))
	if _angesagt != runde:
		_ansagen(runde)   # Runde ohne Bauphase davor (Fortsetzen, Sprung): Banner jetzt
	if boss_runde(runde) and not phantom():   # Phantom: der Boss kommt mit seiner Karte im Plan (phantom_boss)
		_boss_typ = typ
		_boss_in = float(info.get("boss_start", 0.0))
		_boss_mitte = bool(info.get("boss_mitte", false))
		_trupps_gesamt = spiel._schlange.size()
		_boss_beute = _beute_der_welle()
	if schleuder_fabrik_plus() > 0.0 or (typ == "sphaere" and r == 3 and not phantom()):
		_sorge_fuer_steinschleuder()   # E3: Sphären-Akt V3 mit Stein-Schleuder
	if not (spiel._welle.get("wurf", []) as Array).is_empty():
		spiel.wurf_schleuder.sorge_fuer_schleuder()   # E2: Bresche-Wurf auch vor Runde 10
	if typ == "hund" and r == 3 and not phantom():
		_salven = [{"zeit": Werte.KATAPULT_SALVE_ERST, "anzahl": 1 + p / 2, "cp": false, "geflogen": false},
			{"zeit": Werte.KATAPULT_SALVE_SPAET, "anzahl": 1 + p / 2, "cp": true, "geflogen": false}]
		spiel.wurf_schleuder.sorge_fuer_schleuder()


## Boss-Beute (Grundbetrag): ein Viertel der Prämien der festen Welle, mindestens so viel wie die Zusatztrupps einer
## ersten Akt-Runde (V1) an dieser Akt-Stelle – der Boss ist eine ganze Akt-Runde wert.
func _beute_der_welle() -> int:
	var summe := 0
	for g: Dictionary in spiel._welle.get("gruppen", []):
		summe += int(g["anzahl"]) * int(Werte.GEGNER.get(g["typ"], {}).get("praemie", 0))
	var v1 := 0
	for t: Dictionary in zusatz(_boss_typ, 1, maxi(1, stufe_von(int(spiel.welle)))):
		for typ: Variant in t["typen"]:
			v1 += int(Werte.GEGNER.get(str(typ), {}).get("praemie", 0))
	return maxi(maxi(10, v1), roundi(float(summe) * Werte.ELITE_BOSS_BEUTE_ANTEIL))


## Während der Welle (main._physics_process).
func tick(delta: float) -> void:
	var leer: bool = spiel.gegner.is_empty() and spiel._schlange.is_empty() and spiel._im_flug == 0
	if _boss_in >= 0.0:
		_boss_in -= delta
		var mitte: bool = _boss_mitte and spiel._trupp_nr * 2 >= _trupps_gesamt
		if _boss_in <= 0.0 or mitte or (leer and spiel._kampf_sek > 2.0):
			_boss_in = -1.0
			_spawne_boss()
	_e3_tick(delta)
	_kaper_tick(delta)
	if not karte.truemmer.is_empty():
		for z: Vector2i in karte.truemmer.keys():
			karte.truemmer[z] = float(karte.truemmer[z]) - delta
			if karte.truemmer[z] <= 0.0:
				karte.truemmer.erase(z)
		_zeige_truemmer()
	for s: Dictionary in _salven:
		if bool(s["geflogen"]):
			continue
		if spiel._kampf_sek >= float(s["zeit"]) or (leer and spiel._kampf_sek > 2.0):
			s["geflogen"] = true
			_salve(int(s["anzahl"]))


## Die Welle darf erst enden, wenn Boss und Salven durch sind.
func fertig() -> bool:
	if _boss_in >= 0.0:
		return false
	for s: Dictionary in _salven:
		if not bool(s["geflogen"]):
			return false
	return true


## Ein Gegner ist erschienen: Special des Akts dazu.
func bei_spawn(g: Gegner) -> void:
	if _special_aus or _typen.is_empty() or not _typen.has(g.typ) or g.faehigkeit != "":
		return
	match str(Werte.ELITE_AKTE.get(g.typ, {}).get("special", "")):
		"galopp":
			g.faehigkeit = "galopp"
			g.galopp_rest = Werte.GALOPP_SPRUENGE
		"rammbock_l":
			g.faehigkeit = "rammbock_l"
		"pionier":
			g.faehigkeit = "pionier"
			g.pi_ladungen = Werte.PIONIER_LADUNGEN
		"feldarzt":
			g.faehigkeit = "feldarzt"
			g.fa_schild = Werte.FELDARZT_SCHILD
		"splitter":
			g.faehigkeit = "splitter"
		"banner":
			g.faehigkeit = "banner"
		"granaten":
			g.faehigkeit = "granate"
			g.granate = _naechste_sorte()
		"drohnenwurf":
			if g.typ == "schwarm" and not g.boss:
				g.max_leben *= Werte.ELITE_SCHWARM_LEBEN   # Schwarmgeister im Schwarm-Akt zäher
				g.leben = g.max_leben
	g.queue_redraw()


func _spawne_boss() -> void:
	if _boss_typ == "":
		return
	var trupp: Array = []
	# Geleit: kommt mit dem Boss aus der Zone, als Schildfront aufgestellt (normale Beute)
	for typ: String in Werte.ELITE_BOSS_GELEIT[_boss_typ]:
		var s: Gegner = spiel._neuer_gegner(typ, spiel._start_zelle, spiel._erstes_ziel)
		s.trupp = trupp
		trupp.append(s)
	var g: Gegner = spiel._neuer_gegner(_boss_typ, spiel._start_zelle, spiel._erstes_ziel)
	trupp.append(g)
	g.trupp = trupp
	g.mache_boss(_boss_typ, _boss_beute)
	boss = g
	if karte.zelle_bei(g.position).x < Werte.ZONE_SPALTEN:
		Formation.stelle_auf(trupp, "front")
	var info: Dictionary = Werte.ELITE_AKTE.get(_boss_typ, {})
	spiel.melde(tr("%s greift an – kommt er durch, ist die Partie verloren!") % tr(str(info.get("boss", _boss_typ))), 5.0)
	Ton.spiele(spiel, "boss_ankuendigung", -2.0, 0.0, "boss_auftritt")   # eigener Boss-Klang


## Phantom-Modus: der Gegner der Boss-Karte ist erschienen (main._neuer_gegner). Werte wie bei den Elitewellen,
## Beute nur die normale Prämie seiner Art.
func phantom_boss(g: Gegner) -> void:
	_boss_typ = g.typ
	g.mache_boss(g.typ, int(g.daten.get("praemie", 0)))
	boss = g
	var info: Dictionary = Werte.ELITE_AKTE.get(g.typ, {})
	spiel.melde(tr("%s greift an – kommt er durch, kostet das %d Leben!") % [tr(str(info.get("boss", g.typ))), Werte.PHANTOM_BOSS_LEBEN], 5.0)
	Ton.spiele(spiel, "boss_ankuendigung", -2.0, 0.0, "boss_auftritt")


## Der Boss ist gefallen: Special erlischt für den Rest der Runde.
func boss_gefallen(g: Gegner) -> void:
	if g != boss:
		return
	boss = null
	_special_aus = true
	for x: Gegner in spiel.gegner:
		if is_instance_valid(x) and not x.boss and _typen.has(x.typ):
			x.special_aus()   # ein laufender Sprung, Stoß oder eine laufende Zündung endet noch
	spiel.melde(tr("Boss besiegt – das Special seiner Truppen erlischt."), 5.0)
	if not spiel.brakk_modus:
		spiel.erfolg("elitejaeger")


## E2: Sprenger-Akt ab V2 und in der Boss-Runde – so viele Felder reicht die Stein-Schleuder weiter auf Fabriken (sonst 0).
func schleuder_fabrik_plus() -> float:
	if spiel == null or _special_aus:
		return 0.0
	var runde: int = spiel.welle
	if typ_der_runde(runde) != "sprenger" or akt_runde(runde) < 2:
		return 0.0
	return Werte.STEIN_FABRIK_PLUS


## E2: Steht noch keine Stein-Schleuder (vor Runde 5), kommt für den Sprenger-Akt jetzt eine.
func _sorge_fuer_steinschleuder() -> void:
	for b in spiel.zonenbauten:
		if b.art == "schleuder":
			return
	for nr in Werte.ZONENBAUTEN.size():
		var s: Dictionary = Werte.ZONENBAUTEN[nr]
		if s["art"] == "schleuder" and not spiel._zone_gebaut.has(nr):
			spiel._zone_gebaut[nr] = true
			spiel._neuer_zonenbau("schleuder", s["zelle"])
			return


# ------------------------------------------------------------------ E3: Banner, Granaten, Marke, EMP

## Granatsorten je Akt-Runde – wenig Rauch, damit keine Dauer-Rauchwand entsteht (Boss-Runde und R20 alle fünf).
func _naechste_sorte() -> String:
	var runde: int = spiel.welle
	var folge: Array = ["rauch", "gas", "kleber", "schall", "aufputsch"]
	if typ_der_runde(runde) == "rauch":
		match akt_runde(runde):
			1:
				folge = ["gas", "kleber", "rauch"]
			2:
				folge = ["kleber", "gas", "schall"]
			3:
				folge = ["kleber", "schall", "aufputsch"]
	var s: String = folge[_folge_nr % folge.size()]
	_folge_nr += 1
	return s


func _e3_tick(delta: float) -> void:
	var jetzt: float = spiel._kampf_sek
	var neu_zeichnen := false
	# Banner und Schlachtruf (der Bannerträger trägt seins mit)
	if not banner.is_empty():
		banner = banner.filter(func(b: Dictionary) -> bool: return float(b["bis"]) > jetzt and (b["traeger"] == null or is_instance_valid(b["traeger"])))
		for b: Dictionary in banner:
			if b["traeger"] != null:
				b["pos"] = (b["traeger"] as Gegner).position
			_rausch_um(b["pos"], float(b["weit"]) * Werte.ZELLE, float(b["mal"]), b["traeger"])   # der Träger treibt sich nicht selbst an
		neu_zeichnen = true
	if is_instance_valid(boss) and boss.typ == "fahne":
		_rausch_um(boss.position, Werte.AURA_WEIT * Werte.ZELLE, 1.0 + Werte.AURA_PLUS, boss)   # Großbanner-Aura, nicht für ihn selbst
		var z := karte.zelle_bei(boss.position)
		var i := karte.checkpoints.find(z)
		if i >= 0 and karte.cp_aktiv and not karte.cp_feind[i]:
			spiel.checkpoint_erreicht(i)   # erreicht er einen Checkpoint, fällt der sofort
	# Fahnen auf einem Checkpoint: Wurf-Trupp „fahne_cp“
	if _wartet_auf("fahne_cp"):
		for g: Gegner in spiel.gegner:
			if g.rolle == "fahne" and not _fahne_cp.has(g.get_instance_id()) and karte.checkpoints.has(karte.zelle_bei(g.position)):
				_fahne_cp[g.get_instance_id()] = true
				spiel.wurf_schleuder.loese_aus("fahne_cp", {"nahe": g.position})
	# Granatwolken
	if not zonen.is_empty():
		zonen = zonen.filter(func(w: Dictionary) -> bool: return float(w["bis"]) > jetzt)
		for w: Dictionary in zonen:
			match str(w["sorte"]):
				"gas":
					for e in spiel.einheiten:
						if is_instance_valid(e) and e.position.distance_to(w["pos"]) <= float(w["r"]):
							e.nimm_schaden(Werte.GAS_DPS * delta)
				"aufputsch":
					_rausch_um(w["pos"], float(w["r"]), Werte.AUFPUTSCH_TEMPO)
		neu_zeichnen = true
	# Marke des Belagerers
	if not _marke.is_empty():
		_marke["in"] = float(_marke["in"]) - delta
		if float(_marke["in"]) <= 0.0:
			_einschlag_marke(_marke["z"])
			_marke = {}
		neu_zeichnen = true
	if not zonen_vorschau.is_empty():
		zonen_vorschau = zonen_vorschau.filter(func(v: Dictionary) -> bool: return float(v["bis"]) > jetzt)
		neu_zeichnen = true
	if neu_zeichnen:
		_zeige_truemmer()


## Wartet ein Wurf der Welle auf diesen Auslöser?
func _wartet_auf(wenn: String) -> bool:
	for e: Dictionary in spiel._wurf_schlange:
		if str(e.get("wenn", "")) == wenn:
			return true
	return false


## Gegner im Umkreis bekommen kurz Rausch (das stärkste gilt, kein Stapeln). `ausser`: der Träger von Aura bzw.
## Schlachtruf – sein eigenes Banner treibt ihn nicht an (fremde Banner und Aufputsch schon).
func _rausch_um(um: Vector2, r: float, mal: float, ausser: Gegner = null) -> void:
	for g: Gegner in spiel.gegner:
		if is_instance_valid(g) and g != ausser and not g._tot and g.position.distance_to(um) <= r:
			if g.rausch <= 0.0:
				g.rausch_faktor = 1.0
			g.rausch = maxf(g.rausch, 0.2)
			g.rausch_faktor = maxf(g.rausch_faktor, mal)


func banner_setzen(pos: Vector2, dauer: float, mal: float, weit: float, traeger: Gegner = null) -> void:
	banner.append({"pos": pos, "bis": float(spiel._kampf_sek) + dauer, "mal": mal, "weit": weit, "traeger": traeger})
	spiel.effekte.welle(pos, weit * Werte.ZELLE, Color("ff5ad0"), "staub", 0.5)


## Wirkt eine Granatwolke dieser Sorte an diesem Punkt?
func wirkt(sorte: String, punkt: Vector2) -> bool:
	if zonen.is_empty():
		return false
	for w: Dictionary in zonen:
		if w["sorte"] == sorte and punkt.distance_to(w["pos"]) <= float(w["r"]):
			return true
	return false


## Kleber: steckt eine eigene Bodentruppe hier fest?
func klebt(punkt: Vector2) -> bool:
	return wirkt("kleber", punkt)


## Takt eines Turms: Schall bremst, EMP lässt ihn schweigen (0).
func turm_takt(z: Vector2i) -> float:
	if not _turm_still.is_empty() and float(_turm_still.get(z, -1.0)) > float(spiel._kampf_sek):
		return 0.0
	return Werte.SCHALL_TAKT if wirkt("schall", karte.mitte(z)) else 1.0


func turm_still(z: Vector2i) -> bool:
	return not _turm_still.is_empty() and float(_turm_still.get(z, -1.0)) > float(spiel._kampf_sek)


## Fabrik steht (EMP) oder ihr Ausgang klebt (Nachschub kommt nicht heraus).
func fabrik_gestoppt(z: Vector2i) -> bool:
	if not _fabrik_stopp.is_empty() and float(_fabrik_stopp.get(z, -1.0)) > float(spiel._kampf_sek):
		return true
	if zonen.is_empty():
		return false
	var m := karte.mitte(z)
	for w: Dictionary in zonen:
		if w["sorte"] == "kleber" and m.distance_to(w["pos"]) <= float(w["r"]) + Werte.ZELLE * 0.7:
			return true
	return false


## Wohin wirft ein Granatwerfer diese Sorte? null = kein lohnendes Ziel in Reichweite.
func granatziel(g: Gegner, sorte: String, weite: float) -> Variant:
	var von := g.position
	match sorte:
		"rauch":
			return spiel.rauchziel(von, weite)
		"gas":
			var h: Variant = spiel.haufen_ziel(von, weite)
			return h if h != null else spiel.rauchziel(von, weite)
		"kleber":
			for z: Vector2i in karte.feld:
				if karte.feld[z] == Karte.FABRIK and not karte.ausgefallen.has(z) and von.distance_to(karte.mitte(z)) <= weite:
					return karte.mitte(z) + (von - karte.mitte(z)).normalized() * Werte.ZELLE * 0.8   # auf den Ausgang
			var h2: Variant = spiel.haufen_ziel(von, weite)
			if h2 != null:
				return h2
			var e: Einheit = spiel.naechste_bodeneinheit(von, weite)
			return e.position if e != null else null
		"schall":
			var bester: Variant = null
			var beste := weite
			for z: Vector2i in karte.ausbau:
				if karte.ausbau[z] in [Karte.TURM, Karte.STELLUNG]:
					var d := von.distance_to(karte.mitte(z))
					if d <= beste:
						beste = d
						bester = karte.mitte(z)
			return bester
		"aufputsch":
			var mitte := Vector2.ZERO
			var n := 0
			for o: Gegner in spiel.gegner:
				if o != g and is_instance_valid(o) and not o._tot and o.position.distance_to(von) <= weite:
					mitte += o.position
					n += 1
			return mitte / n if n >= 3 else null
	return null


## Ersatzziel einer Nicht-Rauch-Granate ohne passendes Ziel: die nächste Truppe, sonst Stellung/Turm, sonst wie Rauch.
func granatziel_ersatz(g: Gegner, weite: float) -> Variant:
	var e: Einheit = spiel.naechste_bodeneinheit(g.position, weite)
	if e != null:
		return e.position
	var bester: Variant = null
	var beste := weite
	for z: Vector2i in karte.ausbau:
		var d := g.position.distance_to(karte.mitte(z))
		if d <= beste:
			beste = d
			bester = karte.mitte(z)
	return bester if bester != null else spiel.rauchziel(g.position, weite)


## Granate werfen: Landefeld GRANATE_ANSAGE vorher in der Sortenfarbe, dann die Wolke.
func wirf_granate(von: Vector2, punkt: Vector2, sorte: String, r: float) -> void:
	var farbe: Color = Werte.GRANATE_FARBEN.get(sorte, Color.WHITE)
	spiel.effekte.warnung(punkt, Werte.GRANATE_ANSAGE)
	zonen_vorschau.append({"pos": punkt, "r": r * Werte.ZELLE, "farbe": farbe, "bis": float(spiel._kampf_sek) + Werte.GRANATE_ANSAGE})
	spiel.effekte.wurf(von + Vector2(0, -20), punkt, Werte.GRANATE_ANSAGE, _granate_landet.bind(punkt, sorte, r), "granate")


var zonen_vorschau: Array = []


func _granate_landet(punkt: Vector2, sorte: String, r: float) -> void:
	var farbe: Color = Werte.GRANATE_FARBEN.get(sorte, Color.WHITE)
	spiel.effekte.flaeche(punkt, r * Werte.ZELLE, farbe)
	var jetzt: float = spiel._kampf_sek
	match sorte:
		"rauch":
			spiel.effekte.rauch(punkt, r * Werte.ZELLE, Werte.GRANATE_SEK)
		"emp":
			for z: Vector2i in karte.ausbau:
				if karte.ausbau[z] == Karte.TURM and karte.mitte(z).distance_to(punkt) <= r * Werte.ZELLE:
					_turm_still[z] = jetzt + Werte.EMP_SEK
			for z: Vector2i in spiel.fabriken:
				if karte.mitte(z).distance_to(punkt) <= r * Werte.ZELLE:
					_fabrik_stopp[z] = jetzt + Werte.EMP_SEK
			Ton.am_ort(spiel, "hit-boom", punkt)
			spiel.melde(tr("EMP-Granate: Türme und Fabriken im Feld stehen %d s still!") % int(Werte.EMP_SEK), 3.0)
			return
	# frischt auf, stapelt nicht: dieselbe Sorte an (fast) derselben Stelle ersetzt die alte Wolke
	for w: Dictionary in zonen:
		if w["sorte"] == sorte and (w["pos"] as Vector2).distance_to(punkt) < Werte.ZELLE * 0.6:
			zonen.erase(w)
			break
	zonen.append({"sorte": sorte, "pos": punkt, "r": r * Werte.ZELLE, "bis": jetzt + (Werte.KLEBER_SEK if sorte == "kleber" else Werte.GRANATE_SEK)})


## Belagerer: Marke auf ein Gebäude – BELAGERER_MARKE_ANSAGE s später schlagen alle Sphären dort ein.
func marke_setzen(z: Vector2i) -> void:
	_marke = {"z": z, "in": Werte.BELAGERER_MARKE_ANSAGE}
	spiel.effekte.warnung(karte.mitte(z), Werte.BELAGERER_MARKE_ANSAGE)
	spiel.melde(tr("Der Belagerer markiert ein Ziel – gleich schlagen alle Sphären dort ein!"), 3.0)


func _einschlag_marke(z: Vector2i) -> void:
	var n := 0
	for g: Gegner in spiel.gegner:
		if is_instance_valid(g) and not g._tot and g.typ == "sphaere":
			n += 1
			spiel.schuss(g.position + Vector2(0, -6), karte.mitte(z), Color("ff7ad9"))
	if n == 0:
		return
	var schaden := Werte.BELAGERER_EINSCHLAG * n
	if karte.ausbau.get(z, Karte.FREI) == Karte.TURM:
		karte.schade_turm(z, schaden)   # Turm: legt ihn bei genug Sphären lahm
	else:
		karte.beschiesse(z, schaden)
	spiel.effekte.welle(karte.mitte(z), Werte.ZELLE, Color("ff7ad9"), "staub", 0.5)
	Ton.am_ort(spiel, "hit-boom", karte.mitte(z))


## Grenadier: Ziel der EMP-Granate – Turm in Reichweite, um den die meisten Türme und Fabriken stehen.
func emp_ziel(von: Vector2, weite: float) -> Vector2:
	var bestes := Vector2.INF
	var meiste := 0
	var r := Werte.EMP_RADIUS * Werte.ZELLE
	var ziele: Array[Vector2] = []
	for z: Vector2i in karte.ausbau:
		if karte.ausbau[z] == Karte.TURM:
			ziele.append(karte.mitte(z))
	for z: Vector2i in spiel.fabriken:
		ziele.append(karte.mitte(z))
	for p: Vector2 in ziele:
		if von.distance_to(p) > weite:
			continue
		var n := 0
		for q: Vector2 in ziele:
			if p.distance_to(q) <= r:
				n += 1
		if n > meiste:
			meiste = n
			bestes = p
	return bestes


# ------------------------------------------------------------------ E4: Kaperturm, Drohnenwurf, Schwarmmutter

## Kaperturm: Ein lahmgelegter Turm wird KAPER_SEK lang gekapert und schießt auf die Truppen – einmal je Turm und Runde.
func _kaper_tick(delta: float) -> void:
	if _special_aus or not _typen.has("belagerung"):
		if not _gekapert.is_empty():
			_gekapert = {}
		return
	for z: Vector2i in karte.turm_schaden:
		if not _kaper_fertig.has(z) and karte.ausbau.get(z, Karte.FREI) == Karte.TURM and karte.turm_lahm(z):
			_kaper_fertig[z] = true
			_gekapert[z] = {"rest": Werte.KAPER_SEK, "takt": 0.3}
			spiel.melde(tr("Ein Turm wurde gekapert – er schießt %d s auf deine Truppen!") % int(Werte.KAPER_SEK), 3.0)
	if _gekapert.is_empty():
		return
	for z: Vector2i in _gekapert.keys():
		var k: Dictionary = _gekapert[z]
		k["rest"] = float(k["rest"]) - delta
		k["takt"] = float(k["takt"]) - delta
		if float(k["rest"]) <= 0.0 or karte.ausbau.get(z, Karte.FREI) != Karte.TURM:
			_gekapert.erase(z)
			continue
		if float(k["takt"]) > 0.0:
			continue
		k["takt"] = Werte.KAPER_TAKT
		var von := karte.mitte(z) + Vector2(0, -14)
		var weite := float(karte.turm_wert(z, "reichweite")) * Werte.ZELLE
		var opfer: Einheit = null
		var nah := weite
		for e in spiel.einheiten:
			if is_instance_valid(e) and e.position.distance_to(von) <= nah:
				nah = e.position.distance_to(von)
				opfer = e
		if opfer != null:
			spiel.schuss(von, opfer.position, Color("e08a4f"))
			opfer.nimm_fernschaden(float(karte.turm_wert(z, "schaden")) * Werte.KAPER_SCHADEN)
	_zeige_truemmer()


func gekapert(z: Vector2i) -> bool:
	return _gekapert.has(z)


## Zerfall eines Schwarmgeists: Drohnenwurf (Special) bzw. Tod der Schwarmmutter. true = erledigt.
func zerfall(g: Gegner) -> bool:
	if g.boss and g.typ == "schwarm":
		# zwei Stufen: sechs Drohnen fliegen nach hinten (zur Zone), jede zerfällt beim Tod in zwei kleine
		drohnen_werfen(g.position, g._ziel, Werte.MUTTER_TOD, false, Werte.MUTTER_TEILT)
		return true
	if _special_aus or not _typen.has("schwarm") or g.klon:
		return false
	var n := Werte.DROHNENWURF_ANZAHL
	if stufe_von(int(spiel.welle)) == 4:
		n = Werte.DROHNENWURF_AKT4
	drohnen_werfen(g.position, g._ziel, n, true, 0)
	return true


## Drohnen fliegen von `von` auf freie Felder bis DROHNENWURF_WEIT (auch über Wälle) – nach vorn (Richtung Basis) oder
## nach hinten (Richtung Zone). Landepunkte DROHNENWURF_ANSAGE vorher markiert; die Welle wartet auf sie.
func drohnen_werfen(von: Vector2, ziel: int, anzahl: int, vorwaerts: bool, teilt_in: int) -> void:
	var start := karte.zelle_bei(von)
	var basis: Vector2 = karte.mitte(karte.basis)
	var felder: Array = []
	var w := int(ceil(Werte.DROHNENWURF_WEIT))
	for dx in range(-w, w + 1):
		for dy in range(-w, w + 1):
			var z := start + Vector2i(dx, dy)
			if Vector2(dx, dy).length() > Werte.DROHNENWURF_WEIT or (dx == 0 and dy == 0):
				continue
			if not karte.in_karte(z) or not karte.ist_frei(z) or karte.ist_basis(z) or z.x < Werte.ZONE_SPALTEN:
				continue
			felder.append(z)
	if felder.is_empty():
		felder = [start]
	# nach vorn: die Felder nächst der Basis zuerst; nach hinten: die nächst der Zone (kleines x) zuerst
	felder.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		if vorwaerts:
			return karte.mitte(a).distance_to(basis) < karte.mitte(b).distance_to(basis)
		return a.x < b.x or (a.x == b.x and a.y < b.y))
	var gewaehlt: Array = []
	for z: Vector2i in felder:
		var frei := true
		for q: Vector2i in gewaehlt:
			if Vector2(z - q).length() < 1.0:
				frei = false
		if frei:
			gewaehlt.append(z)
		if gewaehlt.size() >= anzahl:
			break
	while gewaehlt.size() < anzahl:
		gewaehlt.append(gewaehlt[gewaehlt.size() % maxi(1, gewaehlt.size())] if not gewaehlt.is_empty() else start)
	var rudel: Array = []
	for z: Vector2i in gewaehlt:
		spiel._im_flug += 1
		spiel.effekte.warnung(karte.mitte(z), Werte.DROHNENWURF_ANSAGE)
		spiel.effekte.wurf(von + Vector2(0, -16), karte.mitte(z), Werte.DROHNENWURF_ANSAGE, _drohne_landet.bind(z, ziel, rudel, teilt_in), "einheit", "enterer")
	spiel.effekte.flaeche(von, Werte.ZELLE * 0.9, Color("ff7ad9"))


func _drohne_landet(z: Vector2i, ziel: int, rudel: Array, teilt_in: int) -> void:
	spiel._im_flug -= 1
	var feld := z if karte.ist_frei(z) else karte.freier_nachbar(z)
	if feld == Karte.KEINE:
		return
	var d: Gegner = spiel._neuer_gegner("enterer", feld, ziel)
	d._auf_wall = false   # am Boden wie die Drohnen des Schwarmgeists
	d._wall_zelle = Karte.KEINE
	d._letzte_frei = feld
	d.teilt = teilt_in
	d.trupp = rudel
	rudel.append(d)
	d.aufrappeln()
	d.plane_neu()


## Drohne der Schwarmmutter fällt: zwei kleine (ohne Beute, halbes Leben, kleiner).
func teilen(g: Gegner) -> void:
	var zelle := karte.zelle_bei(g.position)
	if not karte.ist_begehbar(zelle):
		return
	var rudel: Array = []
	for i in g.teilt:
		var d: Gegner = spiel._neuer_gegner("enterer", zelle, g._ziel)
		d._auf_wall = false
		d._wall_zelle = Karte.KEINE
		d._letzte_frei = zelle
		d.klon = true
		d.max_leben *= Werte.KLEIN_LEBEN
		d.leben = d.max_leben
		d.scale = Vector2.ONE * 0.7
		d.position = g.position + Vector2(-8.0 + 16.0 * i, 0)
		if karte.zelle_bei(d.position) != zelle:
			d.position = g.position
		d.trupp = rudel
		rudel.append(d)
		d.plane_neu()


## E2: Ein Gegner ist gefallen – merken für den Chefarzt (nur die letzten paar, keine Bosse, keine Myr-Drohnen).
func gefallen(g: Gegner) -> void:
	if g.boss or g.rolle == "enterer":
		return
	_gefallene.append({"typ": g.typ, "pos": g.position, "ziel": g._ziel, "zeit": float(spiel._kampf_sek)})
	if _gefallene.size() > 12:
		_gefallene.pop_front()


func gefallene(um: Vector2, weite: float) -> Array:
	return _gefallene.filter(func(k: Dictionary) -> bool: return (k["pos"] as Vector2).distance_to(um) <= weite)


func gefallen_entfernen(k: Dictionary) -> void:
	_gefallene.erase(k)


## E2: Trümmer des Bohrmeisters auf der Karte zeigen (Steinbrocken, verblassen zum Ende hin).
func _zeige_truemmer() -> void:
	if not is_instance_valid(_ansicht):
		_ansicht = Truemmerbild.new()
		_ansicht.karte = karte
		_ansicht.ew = self
		spiel.figuren.add_child(_ansicht)
	_ansicht.queue_redraw()


class Truemmerbild extends Node2D:
	var karte: Karte
	var ew: Node

	func _draw() -> void:
		if ew != null:
			var t := Time.get_ticks_msec() / 1000.0
			for w: Dictionary in ew.zonen:
				var f: Color = Werte.GRANATE_FARBEN.get(w["sorte"], Color.WHITE)
				draw_circle(w["pos"], float(w["r"]), Color(f, 0.16))
				draw_arc(w["pos"], float(w["r"]), 0.0, TAU, 40, Color(f, 0.7), 2.0)
			for v: Dictionary in ew.zonen_vorschau:
				if float(v["bis"]) > float(ew.spiel._kampf_sek):
					draw_arc(v["pos"], float(v["r"]), 0.0, TAU, 40, Color(v["farbe"], 0.5 + 0.5 * sin(t * 20.0)), 3.0)
			for b: Dictionary in ew.banner:
				var p: Vector2 = b["pos"]
				draw_arc(p, float(b["weit"]) * Werte.ZELLE, 0.0, TAU, 48, Color(1.0, 0.35, 0.8, 0.45), 2.0)
				if b["traeger"] == null:
					draw_rect(Rect2(p + Vector2(-2, -60), Vector2(4, 60)), Color("3a2a1c"))
					draw_rect(Rect2(p + Vector2(2, -60), Vector2(26, 16)), Color("ff5ad0"))
			for z: Vector2i in ew._gekapert:
				var m2: Vector2 = karte.mitte(z)
				var h := Werte.ZELLE * 0.48
				draw_rect(Rect2(m2 - Vector2(h, h), Vector2(h, h) * 2.0), Color(0.88, 0.54, 0.31, 0.35))
				draw_rect(Rect2(m2 - Vector2(h, h), Vector2(h, h) * 2.0), Color(0.88, 0.54, 0.31, 0.9), false, 3.0)
				var anteil := clampf(float(ew._gekapert[z]["rest"]) / Werte.KAPER_SEK, 0.0, 1.0)
				draw_arc(m2 + Vector2(0, -h - 10), 7.0, -PI / 2.0, -PI / 2.0 + TAU * anteil, 16, Color("e08a4f"), 3.0)
			if not ew._marke.is_empty():
				var m: Vector2 = karte.mitte(ew._marke["z"])
				var a := 0.5 + 0.5 * sin(t * 12.0)
				draw_arc(m, Werte.ZELLE * 0.6, 0.0, TAU, 32, Color(1.0, 0.3, 0.6, 0.6 + 0.4 * a), 4.0)
				draw_line(m + Vector2(-30, 0), m + Vector2(30, 0), Color(1.0, 0.3, 0.6, 0.8), 2.0)
				draw_line(m + Vector2(0, -30), m + Vector2(0, 30), Color(1.0, 0.3, 0.6, 0.8), 2.0)
		for z: Vector2i in karte.truemmer:
			var m := karte.mitte(z)
			var a := clampf(float(karte.truemmer[z]) / 3.0, 0.2, 1.0)
			var h := Werte.ZELLE * 0.42
			draw_rect(Rect2(m - Vector2(h, h), Vector2(h, h) * 2.0), Color(0.35, 0.27, 0.2, 0.35 * a))
			for i in 5:
				var o := Vector2(fmod(z.x * 13.0 + i * 7.0, 2.0 * h) - h, fmod(z.y * 11.0 + i * 5.0, 2.0 * h) - h) * 0.8
				draw_rect(Rect2(m + o - Vector2(4, 3), Vector2(8, 6)), Color(0.55, 0.45, 0.35, 0.9 * a))


## Ein Checkpoint ging an die Gegner: wartende Salven fliegen jetzt.
func cp_genommen() -> void:
	for s: Dictionary in _salven:
		if bool(s["cp"]) and not bool(s["geflogen"]):
			s["zeit"] = 0.0


## Hunde-Akt V3: mehrere Würfe zugleich an verschiedene Stellen (je 4 Hunde), unabhängig von der Zahl der Schleudern.
func _salve(anzahl: int) -> void:
	var orte: Array = spiel.wurf_schleuder.standorte()
	if orte.is_empty():
		return
	var gelandet: Array[Vector2] = []
	var bau_pos: Vector2 = karte.mitte(orte[0])
	for b in spiel.zonenbauten:
		if b.art == "wurf":
			bau_pos = b.position
	for i in anzahl:
		var von: Vector2i = orte[i % orte.size()]
		var ziel: Dictionary = karte.wurf_landefeld(von, gelandet[-1] if not gelandet.is_empty() else Vector2.INF, Werte.WURF_BELAGERUNG_ABSTAND)
		if ziel.is_empty():
			ziel = karte.wurf_landefeld(von)
		if ziel.is_empty():
			# kein Landefeld: der Trupp läuft
			spiel.trupp_anhaengen(_viele("hund", 4))
			continue
		var landung: Vector2i = ziel["z"]
		gelandet.append(karte.mitte(landung))
		var sturm := karte.sturmziel_ab(landung)
		var rudel: Array = []
		spiel.effekte.warnung(karte.mitte(landung), Werte.WURF["flugzeit"] + 0.6)
		for k in 4:
			spiel._im_flug += 1
			spiel.effekte.wurf(bau_pos + Vector2(k * 4.0, -30), karte.mitte(landung), Werte.WURF["flugzeit"] + k * 0.12,
				spiel.wurf_schleuder._landet.bind(landung, sturm, rudel, "hund"), "einheit", "hund")
	Ton.am_ort(spiel, "myr-launch", bau_pos)
	spiel.melde(tr("Katapult-Zug: %d Rudel fliegen zugleich.") % anzahl, 4.0)


# ------------------------------------------------------------------ Anzeige (E-UI)

## Bauphase: der Akt der kommenden Runde ist schon zu sehen – Banner zu Aktbeginn und vor der Boss-Runde,
## die Elite (bzw. der Boss) wartet in der Myriaden-Zone. In der Welle räumt runde_beginnt auf.
func _process(_delta: float) -> void:
	if spiel == null or spiel.phase != spiel.Phase.BAU:
		return
	var runde: int = spiel.welle
	var typ := typ_der_runde(runde)
	if typ == "" or not Werte.ELITE_AKTE.has(typ):
		_raeume_wartend()
		return
	var fuer := "%d:%s:%d:%s" % [runde, typ, akt_runde(runde), boss_runde(runde)]   # Phantom: die Boss-Karte kann noch dazukommen
	if fuer == _wartend_fuer and is_instance_valid(_wartend):
		return
	_raeume_wartend()
	_wartend_fuer = fuer
	_wartend = _baue_wartend(typ, boss_runde(runde), runde)
	if _angesagt != runde and (akt_runde(runde) == 1 or boss_runde(runde) or spiel.sandbox):
		_ansagen(runde)


func _ansagen(runde: int) -> void:
	_angesagt = runde
	var typ := typ_der_runde(runde)
	if typ == "" or not Werte.ELITE_AKTE.has(typ):
		return
	var info: Dictionary = Werte.ELITE_AKTE[typ]
	var p := _akt_nr(runde)
	if boss_runde(runde):
		spiel._einblendung.banner(tr("BOSS: %s") % tr(str(info["boss"])).to_upper(), tr(str(info["boss_kurz"])) + _durch_text(), Color("ff4d6d"), Werte.ELITE_BANNER_SEK)
		Ton.spiele(spiel, "boss_ankuendigung", 0.0, 0.0, "boss_auftritt")   # Ansage mit Vorlauf, eigener Klang
	else:
		spiel._einblendung.banner(tr("AKT %d: %s") % [p, tr(str(info["name"])).to_upper()], "%s – %s" % [tr(str(info["special_name"])), tr(str(info["special_kurz"]))], Color("ff8a3a"), Werte.ELITE_BANNER_SEK)   # sprache: fest
		Ton.spiele(spiel, "elite_ankuendigung", -2.0, 0.0, "boss_auftritt")   # Ansage mit Vorlauf, eigener Klang


## Ansage der Bauphase (HUD „Neu“), kurz; die langen Texte stehen in der Übersicht [I]. Normalspiel: nur zu Aktbeginn
## und in der Boss-Runde, die Akt-Runden dazwischen bleiben leer (die ELITE-Marke an der Welleninsel zeigt den Akt weiter).
## Sandbox mit gewähltem Akt: in jeder Form. Phantom-Modus: in jeder Akt-Runde.
func ansage(runde: int) -> String:
	var typ := typ_der_runde(runde)
	if typ == "" or not Werte.ELITE_AKTE.has(typ):
		if aktiv() and runde >= Werte.LETZTE_RUNDE:
			return tr("Letzte Runde: die Specials beider Akte sind aktiv.")
		return ""
	var info: Dictionary = Werte.ELITE_AKTE[typ]
	var p := _akt_nr(runde)
	if phantom():
		if boss_runde(runde):
			return tr("Akt %d · Boss: %s – %s Kommt er durch, kostet das %d Leben.") % [p, tr(str(info["boss"])), tr(str(info["boss_kurz"])), Werte.PHANTOM_BOSS_LEBEN]
		return tr("Akt %d · %s (Runde %d von 4): %s – %s") % [p, tr(str(info["name"])), akt_runde(runde), tr(str(info["special_name"])), tr(str(info["special_kurz"]))]
	if boss_runde(runde):
		return tr("Boss: %s – %s Kommt er durch, ist die Partie verloren. Nachlesen: [I]") % [tr(str(info["boss"])), tr(str(info["boss_kurz"]))]
	if akt_runde(runde) != 1 and not (spiel.sandbox and sandbox_typ != ""):
		return ""
	var von := runde - akt_runde(runde) + 1
	var bis := von + Werte.ELITE_AKT_LAENGE - 1
	return tr("Akt %d: %s – %s Runde %d–%d, Boss in Runde %d. Nachlesen: [I]") % [p, tr(str(info["name"])), tr(str(info["special_kurz"])), von, bis, bis]


## „Neu“-Feld der Bauphase, solange Elitewellen laufen. Hat die Runde eine Akt- oder Boss-Ansage, steht nur sie da; die
## Neuheiten solcher Runden (Werte.NEUHEITEN) kommen in der nächsten Bauphase ohne Ansage nach, vor denen dieser Runde.
## Aus den Runden davor berechnet statt gemerkt, darum stimmt es auch nach Laden und Fortsetzen. Die Myriaden-Eliten
## (Werte.ELITE_ANSAGE) gibt es in dieser Herausforderung nicht, ihre Ansage fehlt deshalb.
func neu_text(runde: int) -> String:
	var akt := ansage(runde)
	if akt != "":
		return akt
	var ab := runde
	while ab > 1 and ansage(ab - 1) != "":
		ab -= 1
	var teile: Array[String] = []
	for n in range(ab, runde + 1):
		var t := _neuheit(n)
		if t != "":
			teile.append(t)
	return "\n".join(teile)


## Neuheit der Runde `n`: Szenario-Wellen bringen ihre eigene Ansage, sonst die neuen Gegner des normalen Spiels.
func _neuheit(n: int) -> String:
	if Werte.KARTE_PLAN_WELLEN.has(n):
		return Werte.ansage(n)
	var t := str(Werte.NEUHEITEN.get(n, ""))
	return tr(t) if t != "" else ""


## Rundenleiste (HUD): leer, wenn keine Elitewellen laufen.
func leiste() -> Dictionary:
	if phantom():
		return _phantom_leiste()
	if not aktiv():
		return {}
	_gezogen()
	var runde: int = spiel.welle
	var a: Array = []
	var bosse: Array = []
	for i in Werte.ELITE_AKT_START.size():
		var start: int = Werte.ELITE_AKT_START[i]
		if start > Werte.LETZTE_RUNDE:
			continue
		a.append({"start": start, "laenge": mini(Werte.ELITE_AKT_LAENGE, Werte.LETZTE_RUNDE - start + 1), "typ": akte[i] if runde >= start else ""})
		if start + Werte.ELITE_AKT_LAENGE - 1 <= Werte.LETZTE_RUNDE:
			bosse.append(start + Werte.ELITE_AKT_LAENGE - 1)
	return {"runden": Werte.LETZTE_RUNDE, "aktuell": runde, "akte": a, "bosse": bosse}


## Phantom-Modus: die Akte mit dem Typ des Angreifers, sobald sie begonnen haben (Akte ohne Elite fehlen); Boss nur, wenn
## er geplant ist. Der Verteidiger sieht einen Akt erst ab seiner ersten Runde, der Angreifer schon vorher als „?“.
func _phantom_leiste() -> Dictionary:
	var runde: int = spiel.welle
	var a: Array = []
	var bosse: Array = []
	for start: int in Werte.PHANTOM_ELITE_AKTE:
		var begonnen := runde >= start
		var typ := _phantom_typ(start) if begonnen else ""
		if (begonnen and typ == "") or (not begonnen and str(spiel.phantom_modus) != "angriff"):
			continue
		a.append({"start": start, "laenge": Werte.ELITE_AKT_LAENGE, "typ": typ})
		var b := start + Werte.ELITE_AKT_LAENGE - 1
		if begonnen and _phantom_boss(b):
			bosse.append(b)
	if a.is_empty():
		return {}
	return {"runden": Werte.LETZTE_RUNDE, "aktuell": runde, "akte": a, "bosse": bosse}


func _raeume_wartend() -> void:
	if is_instance_valid(_wartend):
		_wartend.queue_free()
	_wartend = null
	_wartend_fuer = ""


## Figur in der Zone: Elite des Akts (bzw. der Boss) mit Schild darüber, dort, wo die Welle herauskommt.
func _baue_wartend(typ: String, ist_boss: bool, runde: int) -> Node2D:
	var titel := tr(str(Werte.ELITE_AKTE[typ]["boss"] if ist_boss else Werte.ELITE_AKTE[typ]["name"])).to_upper()
	var unter := tr("BOSS") if ist_boss else (tr("AKT %d") % _akt_nr(runde) if phantom() else tr("AKT %d · V%d") % [maxi(1, akt_von(runde)), akt_runde(runde)])
	return stelle_wartend(typ, titel, unter, ist_boss)


## Stellt die Figur des Gegnertyps `typ` wartend in die Zone (auch für die Myriaden-Eliten des normalen Spiels,
## EliteAnsage). `info`: kurze Erklärung, die beim Überfahren oder Antippen unter der Figur erscheint.
func stelle_wartend(typ: String, titel: String, unter: String, ist_boss: bool, info := "") -> Node2D:
	var w := Wartend.new()
	w.titel = titel
	w.unter = unter
	w.info = info
	w.boss = ist_boss
	# vorn in der Zone, neben dem Ausgang der Welle (nicht auf HQ oder Schleudern)
	var aus: Vector2i = Werte.AUSGAENGE[""]
	var platz := Vector2i(Werte.ZONE_SPALTEN - 1, aus.y)
	for dy in [0, 1, -1, 2, -2]:
		var q := Vector2i(Werte.ZONE_SPALTEN - 1, aus.y + dy)
		var frei := karte.in_karte(q)
		for b in spiel.zonenbauten:
			if b.zelle == q:
				frei = false
		if frei:
			platz = q
			break
	w.position = karte.mitte(platz)
	if karte.start_index() >= 0:
		w.position = karte.mitte(karte.start_zelle())   # eingenommener Checkpoint: dort startet die Welle
	spiel.figuren.add_child(w)
	var f := Figur.new()
	w.add_child(f)
	f.einrichten(Werte.gegner_daten(typ))
	f.bewegt(false)
	BrakkElitebild.anziehen(f)
	w.scale = Vector2.ONE * (Werte.ELITE_BOSS_GROESSE if ist_boss else 1.25)
	return w


## Wartende Elite: Ring am Fuß, Name und Akt darüber. Mit `info`: beim Überfahren die Erklärung darunter,
## ein Klick (Antippen) hält sie fest bzw. schließt sie wieder.
class Wartend extends Node2D:
	var titel := ""
	var unter := ""
	var info := ""
	var boss := false
	var _fest := false

	func _process(_d: float) -> void:
		queue_redraw()

	func _drueber() -> bool:
		var m := get_local_mouse_position()
		return m.x > -32.0 and m.x < 32.0 and m.y > -100.0 and m.y < 34.0

	func _input(ev: InputEvent) -> void:
		if info != "" and ev is InputEventMouseButton and (ev as InputEventMouseButton).pressed and (ev as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
			_fest = _drueber() and not _fest   # nur anzeigen, der Klick geht weiter ans Spielfeld

	func _draw() -> void:
		var p := 0.6 + 0.4 * sin(Time.get_ticks_msec() / 220.0)
		var farbe := Color(1.0, 0.3, 0.4) if boss else Color(1.0, 0.55, 0.2)
		draw_arc(Vector2(0, 8), 22.0, 0.0, TAU, 32, Color(farbe, 0.85 * p), 2.5)
		draw_arc(Vector2(0, 8), 28.0, 0.0, TAU, 32, Color(farbe, 0.35 * p), 1.5)
		var f := ThemeDB.fallback_font
		var b := f.get_string_size(titel, HORIZONTAL_ALIGNMENT_CENTER, -1, 14).x
		var b2 := f.get_string_size(unter, HORIZONTAL_ALIGNMENT_CENTER, -1, 11).x
		var breit := maxf(b, b2) + 10.0
		draw_rect(Rect2(-breit * 0.5, -98, breit, 34), Color(0, 0, 0, 0.6))
		draw_rect(Rect2(-breit * 0.5, -98, breit, 34), Color(farbe, 0.8), false, 1.5)
		draw_string(f, Vector2(-b * 0.5, -82), titel, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color("ffd27a") if not boss else Color("ff8090"))
		draw_string(f, Vector2(-b2 * 0.5, -69), unter, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(1, 1, 1, 0.8))
		if info != "" and (_fest or _drueber()):
			var b3 := f.get_string_size(info, HORIZONTAL_ALIGNMENT_CENTER, -1, 14).x
			draw_rect(Rect2(-b3 * 0.5 - 6.0, 38, b3 + 12.0, 22), Color(0, 0, 0, 0.8))
			draw_rect(Rect2(-b3 * 0.5 - 6.0, 38, b3 + 12.0, 22), Color(farbe, 0.8), false, 1.5)
			draw_string(f, Vector2(-b3 * 0.5, 54), info, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color.WHITE)


# ------------------------------------------------------------------ Speichern

func speichern() -> Dictionary:
	return {"akte": akte.duplicate()}


func laden(d: Dictionary) -> void:
	akte = []
	_akte_samen = -1   # aus dem Zwischenstand: so bleiben
	for t: Variant in d.get("akte", []):
		akte.append(str(t))
