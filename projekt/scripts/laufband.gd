class_name Laufband
extends Control
## Taktikplaner des Angreifers (Phantom-Modus und Szenario-Bauer; 16.11.2026, 10.12. neu gebaut, Kupfer = Seite der Myriaden):
##   unten     Angriffskonsole: neun Einheiten als Sechseck-Kacheln (Preisschild, Taste 1–9), links ein Monitor mit
##             dem Budget. Klick = in den gewählten Trupp, Ziehen aufs Band = neuer Trupp an dieser Stelle.
##   darüber   das Band, maßstäblich und in ECHTZEIT beim gewählten Spieltempo (×1/×2/×3, Kopf rechts):
##               Wurf     die Würfe auf ihrer Sekunde
##               zu Fuß   die Trupps als Kärtchen mit Nummer; darunter ein Zeitstrich: voll = Sammeln (einer nach dem
##                        anderen erscheint in der Zone), hell = Abmarsch (die Kolonne geht gestaffelt los)
##               an CP    wann der Trupp am ersten Ziel ankommt (Spitze bis Ende, aus Weglänge und Tempo des
##                        langsamsten Mitglieds); wer dabei einen früheren Trupp überholt, leuchtet gold
##             Kärtchen lassen sich verschieben (auch der erste Trupp – er muss nicht mehr in Sekunde 1 kommen),
##             ←/→ schieben den gewählten Trupp, zwischen den Spuren ziehen = zu Fuß / Wurf.
##   Fenster   über dem gewählten Kärtchen: Einheiten −/+, Start ±1 s, Ausgang bzw. Auslöser und Ziel, Formation, Löschen.
## Gezeichnet im UI-Raster 640×360 (zweifach skaliert) mit ui_stil.gd. Gespeichert wird der Plan im Format von
## Werte.WELLEN: {"weg", "typen", "pause", "wenn", "ziel", "zeit", "ausgang", "dicht", "locker"} je Trupp; der erste
## Trupp zu Fuß trägt dazu "start" (Spielsekunde, ab der er erscheint – fehlt sie, Sekunde 1 wie bisher).
## Intern rechnet alles in Spielsekunden; angezeigt wird Echtzeit = Spielsekunden / (SPIELTEMPO × Tempo).

const Stil := preload("res://scripts/ui/ui_stil.gd")
const HOEHE := 360.0
const RAHMEN_R := Rect2(8, 196, 624, 110)      # das Band
const BAND_X := 56.0
const BAND_B := 566.0
const KOPF_Y := 205.0                          # Mitte der Kopfzeile
const WURF_Y := 216.0
const WURF_H := 18.0
const FUSS_Y := 237.0
const FUSS_H := 31.0
const ANKUNFT_Y := 271.0
const ANKUNFT_H := 15.0
const ACHSE_Y := 289.0
const KONSOLE_R := Rect2(138, 310, 364, 50)
const SCHULTER := 44.0
const KACHEL_B := 28.0
const KACHEL_ABSTAND := 3.0
const AUSLOESER := {"": "auf Zeit", "dock": "wenn angedockt", "drohnen": "nach 2 Drohnen"}
const AUSLOESER_KURZ := {"": "", "dock": "Dock", "drohnen": "2 Dr."}
const AUSGANG := {"oben": "oben", "": "Mitte", "unten": "unten"}
const FORMATION := {"": "Kolonne", "dicht": "dicht", "locker": "locker"}
const PAUSE_MIN := -2.4       # kürzer geht es nicht: zwei Trupps brauchen 0,6 s Abstand
const PAUSE_MAX := 60.0
const RASTER := 0.5           # Kärtchen rasten auf halbe Sekunden (Echtzeit) ein
const ERSTER_START := 1.0     # ohne "start" kommt der erste Trupp zu Fuß nach einer Sekunde (wie im Spiel)
const FIGUR_H := 17.0          # Höhe der kleinen Figuren auf den Kärtchen
const LICHT := Color("ffb070")   # Leuchtfarbe der Angreiferseite (helles Kupfer)
const WURF_GRUND := Color("3a2618")
const TEMPI := [1.0, 2.0, 3.0]
# Brakk-Modus (Szenario mit Spielart Brakk): so bündelt und taktet main.gd die Trupps (BRAKK_GEGNER_MAL usw.)
const BRAKK_MAL := 1.98
const BRAKK_ABSTAND := 0.5
const BRAKK_PAUSE := 0.6
const BRAKK_PAUSE_MIN := 0.4

var spiel: Node
var plan: Array = []
var gewaehlt := -1
var brakk := false              # Szenario im Brakk-Modus – Trupps kommen gebündelt und dichter
var _rechtecke: Array = []      # je Trupp sein Kärtchen auf dem Band
var _zeiten: Array = []         # je Trupp [Start, Sammeln] in Spielsekunden
var _los: Array = []            # je Trupp [erster, letzter] geht los (Spielsekunden)
var _ank: Array = []            # je Trupp [Spitze, Ende] am ersten Ziel (Spielsekunden; Wurf: Landung)
var _nummer: Array = []         # je Trupp seine Nummer (zu Fuß 1, 2, … nach Startzeit; Wurf: Wurfnummer)
var _ueberholt: Array = []      # je Trupp: überholt er unterwegs einen früheren? (Nummer des überholten, sonst 0)
var _spaet: Array = []          # je Trupp: Wurf kommt später als gewollt (Schleuder lädt noch)
var _weg_l := {}                # Ausgang -> Weglänge bis zum ersten Ziel (Felder)
var _pps := 12.0                # UI-Pixel je Spielsekunde
var _pps_fest := 0.0            # beim Ziehen bleibt der Maßstab stehen
var _kopf_n := 0                # so viele Knöpfe gehören zum Kopf des Bands (danach die des Fensters)
# Ziehen eines Kärtchens
var _zieht := -1                # Index des gezogenen Trupps
var _zieh_dx := 0.0             # Abstand Maus – linke Kante beim Anfassen
var _zieh_bewegt := false
var _wunsch: Array = []         # gewünschte Startzeit je Trupp (zu Fuß), eingefroren beim Anfassen
# Ziehen einer Einheit aus der Konsole
var _zieht_typ := ""
var _maus := Vector2.ZERO
var _typ_start := Vector2.ZERO
# Flächen (fangen die Maus nur dort, wo wirklich etwas ist – dazwischen bleibt die Karte bedienbar)
var _band: Flaeche
var _konsole: Flaeche
var _fenster: Flaeche
var _knoepfe: Array = []        # [Rechteck (Wurzel), Aktion, Text, an, aus] – Knöpfe im Kopf des Bands und im Fenster
var _figuren := {}              # Gegnertyp -> {"tex", "zelle", "spiegeln"}


## Fläche, die sich über einen Aufruf zeichnet und Klicks an die Wurzel weitergibt.
class Flaeche extends Control:
	var malen: Callable
	var klick: Callable
	func _draw() -> void:
		if malen.is_valid():
			malen.call(self)
	func _gui_input(event: InputEvent) -> void:
		if klick.is_valid():
			klick.call(self, event)


func _ready() -> void:
	position = Vector2.ZERO
	size = Vector2(640, HOEHE)
	scale = Vector2(Stil.UI_SKALA, Stil.UI_SKALA)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_band = _flaeche(RAHMEN_R, _male_band)
	_konsole = _flaeche(KONSOLE_R, _male_konsole)
	_fenster = _flaeche(Rect2(0, 0, 10, 10), _male_fenster)
	_fenster.visible = false


func _flaeche(r: Rect2, malen: Callable) -> Flaeche:
	var f := Flaeche.new()
	f.position = r.position
	f.size = r.size
	f.mouse_filter = Control.MOUSE_FILTER_STOP
	f.malen = malen
	f.klick = _flaeche_klick
	add_child(f)
	return f


## Bildschirm-Rechteck (1280×720) eines Rechtecks im Laufband-Raster.
func bildschirm(r: Rect2) -> Rect2:
	return get_global_transform() * r


## Bildschirm-Rechteck des Knopfs mit diesem Text (z. B. „Vorlage“); leer, wenn es ihn gerade nicht gibt.
func knopf_bildschirm(text: String) -> Rect2:
	for k: Array in _knoepfe:
		if str(k[2]) == tr(text):   # Knöpfe tragen den übersetzten Text
			return bildschirm(k[0] as Rect2)
	return Rect2()


func _process(_delta: float) -> void:
	if visible:
		_maus = get_local_mouse_position()
		for f: Control in [_band, _konsole, _fenster]:
			f.queue_redraw()
		queue_redraw()


## Zeigt den Plan einer Runde (wird beim Bearbeiten direkt verändert).
func zeige(neuer_plan: Array) -> void:
	plan = neuer_plan
	gewaehlt = -1
	_zieht = -1
	_zieht_typ = ""
	_weg_l.clear()
	_baue_draft()
	_neu()


var ohne_budget := false        # Szenario-Editor – Wellen ohne Budgetgrenze planen
var fenster_links := 8.0        # Szenario-Bauer – das Fenster bleibt rechts der Leiste


func budget() -> int:
	if ohne_budget:
		return 99999
	return Phantom.budget(spiel.welle)


func verbraucht() -> int:
	return Phantom.plan_preis_im_lauf(plan, spiel.welle, _elite())


# ------------------------------------------------------------ Phantom-Eliten (Draft, Elite-Preise, Boss-Karte)

## Draft und Wahl des laufenden Angriffs (Szenario-Editor und andere: leer = Grundpreise, kein Boss).
func _elite() -> Dictionary:
	if ohne_budget or spiel.phantom_modus != "angriff":
		return {}
	return spiel.phantom_partie.elite


func _elite_typ() -> String:
	return Phantom.elite_typ(spiel.welle, _elite())


func _draft_offen() -> bool:
	return not ohne_budget and spiel.phantom_modus == "angriff" and spiel.phantom_partie.elite_draft_offen()


## Darf die Boss-Karte in diese Runde? (letzte Runde des Akts, Elite gewählt, noch kein Boss im Plan)
func _boss_frei() -> bool:
	return _elite_typ() != "" and Phantom.ist_boss_runde(spiel.welle) and not Phantom.hat_boss(plan)


func _boss_hinzu() -> void:
	if not _boss_frei():
		return
	if not _passt(Phantom.boss_preis(spiel.welle)):
		return
	var wunsch := _startzeiten()
	var ende := 0.0
	for k in plan.size():
		if not _ist_wurf(k):
			ende = maxf(ende, float(wunsch[k]) + _sammeln(plan[k]["typen"]) + _luecke(0.0))
	plan.append(Phantom.boss_trupp(_elite_typ()))
	wunsch.append(ende if ende > 0.0 else ERSTER_START)
	gewaehlt = _ordne_nach(wunsch, plan.size() - 1)
	_neu()


func _waehle_elite(typ: String) -> void:
	spiel.phantom_partie.elite_waehlen(typ)
	_baue_draft()
	_neu()


## Der Draft liegt über dem Band: je Angebot eine Karte, dazu „Kein Elite-Akt“. [Rechteck (Wurzel), Typ]
var _draft: Array = []

func _baue_draft() -> void:
	_draft = []
	if not _draft_offen():
		return
	var angebote := Phantom.elite_angebote(_elite(), spiel.welle)
	var r := RAHMEN_R.grow(-4.0)
	var kein_b := 104.0
	var b := (r.size.x - kein_b - 8.0 * angebote.size()) / maxf(1.0, angebote.size())
	var x := r.position.x
	for typ: String in angebote:
		_draft.append([Rect2(x, r.position.y + 10.0, b, r.size.y - 10.0), typ])
		x += b + 8.0
	_draft.append([Rect2(x, r.position.y + 10.0, kein_b, r.size.y - 10.0), ""])


func _schleudern() -> int:
	var n := 0
	for b in spiel.zonenbauten:
		if b.art == "wurf":
			n += 1
	return maxi(1, n)   # fehlt sie noch, stellt das Spiel eine hin, sobald der Plan einen Wurf enthält


## Nummer jedes Wurfs (Index im Plan -> 1, 2, …), von links nach rechts auf der Zeitachse – wie auf der Karte.
static func wurf_nummern(p: Array) -> Dictionary:
	var wuerfe: Array = []
	for i in p.size():
		if p[i].get("weg", "l") == "w":
			wuerfe.append(i)
	wuerfe.sort_custom(func(a: int, b: int): return float(p[a].get("zeit", 0.0)) < float(p[b].get("zeit", 0.0)) or (float(p[a].get("zeit", 0.0)) == float(p[b].get("zeit", 0.0)) and a < b))
	var nr := {}
	for k in wuerfe.size():
		nr[wuerfe[k]] = k + 1
	return nr


func _ist_wurf(i: int) -> bool:
	return plan[i]["weg"] == "w"


# ------------------------------------------------------------ Zeit: Spiel und Echtzeit

## Gewähltes Spieltempo der Anzeige (×1, ×2, ×3); gemerkt im Profil, anfangs ×2 (so spielen die meisten).
func tempo() -> float:
	return float(Profil.einstellung("planer_tempo", 2.0))


func _setze_tempo(t: float) -> void:
	Profil.setze_einstellung("planer_tempo", t)
	_neu()


## Spielsekunden je Sekunde Echtzeit beim gewählten Tempo.
func _tf() -> float:
	return Werte.SPIELTEMPO * tempo()


## Spielsekunden -> angezeigte Sekunden (Echtzeit) als Text mit Komma.
func _echt(spiel_sek: float, stellen: int = 1) -> String:
	return Sprache.komma(("%." + str(stellen) + "f") % (spiel_sek / _tf()))


## Auf das Raster der Anzeige einrasten (halbe Sekunde Echtzeit), Ergebnis in Spielsekunden.
func _raste(spiel_sek: float) -> float:
	return snappedf(snappedf(spiel_sek / _tf(), RASTER) * _tf(), 0.01)


# ------------------------------------------------------------ Ablauf eines Trupps (wie main._spawn_tick)

## So viele Gegner erscheinen wirklich (Brakk-Modus: gebündelt).
func _anzahl(typen: Array) -> int:
	var n := maxi(1, typen.size())
	return maxi(1, roundi(n * BRAKK_MAL)) if brakk else n


## Sekunden zwischen zwei Gegnern beim Erscheinen.
func _abstand() -> float:
	return 0.7 * (BRAKK_ABSTAND if brakk else 1.0)


## Sammeln: vom ersten bis zum letzten Gegner des Trupps (Spielsekunden).
func _sammeln(typen: Array) -> float:
	return (_anzahl(typen) - 1) * _abstand()


## Spielsekunden vom vollständigen Trupp bis zum Erscheinen des ersten Gegners des nächsten (Pause aus dem Plan).
func _luecke(pause: float) -> float:
	var g := maxf(Werte.TRUPP_PAUSE + pause, 0.6)
	return maxf(g * BRAKK_PAUSE, BRAKK_PAUSE_MIN) if brakk else g


## Umkehrung von _luecke: welche Pause ergibt diese Lücke?
func _pause_fuer(luecke: float) -> float:
	var g := luecke / BRAKK_PAUSE if brakk else luecke
	return clampf(snappedf(g - Werte.TRUPP_PAUSE, 0.1), PAUSE_MIN, PAUSE_MAX)


## Abmarsch nach dem Sammeln: [erster geht, letzter geht] relativ zum vollständigen Trupp (Spielsekunden).
func _abmarsch(trupp: Dictionary) -> Vector2:
	var typen: Array = trupp["typen"]
	var staffel := Werte.TRUPP_STAFFEL_SEK
	if bool(trupp.get("locker", false)):
		staffel = Werte.LOCKER_STAFFEL_SEK
	elif bool(trupp.get("dicht", false)):
		staffel = Werte.DICHT_STAFFEL_SEK
	if brakk:
		staffel *= BRAKK_ABSTAND
	var schild := typen.has("schild")
	var rest := 0
	for typ: String in typen:
		if typ != "schild":
			rest += 1
	rest = _anzahl(range(rest)) if rest > 0 else 0
	var vorlauf := Werte.SCHILD_VORLAUF_SEK if schild else 0.0
	if rest == 0:
		return Vector2.ZERO
	return Vector2(0.0, vorlauf + (rest - 1) * staffel)


## Tempo des Trupps unterwegs (Felder je Spielsekunde): das langsamste Mitglied, mit Fahnenträger schneller.
static func trupp_tempo(typen: Array) -> float:
	var t := INF
	var fahne := false
	for typ: String in typen:
		if typ == "fahne":
			fahne = true
		else:
			t = minf(t, float(Werte.GEGNER[typ]["tempo"]))
	if t == INF:
		return float(Werte.GEGNER["fahne"]["tempo"])
	return t * Werte.FAHNE_BONUS if fahne else t


## Name des ersten Ziels der Welle für die Spur „an …“.
func ziel_name() -> String:
	var k: Karte = spiel.karte
	if k == null:
		return tr("Ziel")
	var z := k.erstes_ziel()
	return "CP%d" % (z + 1) if z < k.checkpoints.size() else tr("Basis")   # sprache: fest (CP-Nummer)


## Weglänge (Felder) vom Startfeld bis zum ersten Ziel; Ausgang oben/unten nimmt den Nebenweg, falls es ihn gibt.
func weg_laenge(ausgang: String = "") -> float:
	if _weg_l.has(ausgang):
		return _weg_l[ausgang]
	var k: Karte = spiel.karte
	var l := 0.0
	if k != null:
		var weg: Array = k.pfad
		if ausgang == "oben" and k.neben_pfade.size() >= 1 and not (k.neben_pfade[0] as Array).is_empty():
			weg = k.neben_pfade[0]
		elif ausgang == "unten" and k.neben_pfade.size() >= 2 and not (k.neben_pfade[1] as Array).is_empty():
			weg = k.neben_pfade[1]
		var ziel := k.ziel_zelle(k.erstes_ziel())
		for i in range(1, weg.size()):
			l += Vector2(weg[i] - weg[i - 1]).length()
			if weg[i] == ziel:
				break
	_weg_l[ausgang] = l
	return l


# ------------------------------------------------------------ Bearbeiten

func _passt(mehr: int) -> bool:
	if verbraucht() + mehr > budget():
		spiel.melde(tr("Nicht genug Budget: noch %d von %d frei.") % [budget() - verbraucht(), budget()], 3.0)
		return false
	return true


## Darf `typ` in diesen Trupp? Gibt "" zurück oder den Grund, warum nicht (und meldet ihn).
func _hindernis(trupp: Dictionary, typ: String) -> bool:
	var typen: Array = trupp["typen"]
	if _draft_offen():
		spiel.melde(tr("Erst den Elite-Akt wählen (oder „Kein Elite-Akt“)."), 3.0)
		return true
	if str(trupp.get("boss", "")) != "":
		spiel.melde(tr("Der Boss kommt allein (die Battlesphäre mit ihren zwei Schildträgern)."), 3.0)
		return true
	var mehr := Phantom.preis_im_lauf(typ, spiel.welle, _elite())
	if trupp["weg"] == "w":
		if typen.size() >= Phantom.WURF_HOECHSTENS:
			spiel.melde(tr("Ein Wurf fasst höchstens %d Einheiten.") % Phantom.WURF_HOECHSTENS, 3.0)
			return true
		if Phantom.NICHT_WERFBAR.has(typ):
			spiel.melde(tr("Ein Belagerungsturm lässt sich nicht werfen."), 3.0)
			return true
		if typen.is_empty():
			mehr += Phantom.wurf_aufschlag()
	return not _passt(mehr)


## Eine Einheit in den Trupp `i` legen (-1 = in den gewählten; gibt es keinen, entsteht ein neuer am Ende).
## Die anderen Trupps behalten ihre Startzeit (soweit der größere Trupp sie nicht nach hinten schiebt).
func _fuege_hinzu(typ: String, i: int = -1) -> void:
	if i < 0:
		i = gewaehlt
	var wunsch := _startzeiten()
	if i < 0 or i >= plan.size():
		var ende := 0.0
		for k in plan.size():
			if not _ist_wurf(k):
				ende = maxf(ende, float(wunsch[k]) + _sammeln(plan[k]["typen"]) + _luecke(0.0))
		plan.append({"weg": "l", "typen": [], "pause": 0.0})
		wunsch.append(ende if ende > 0.0 else ERSTER_START)
		i = plan.size() - 1
	if not _hindernis(plan[i], typ):
		(plan[i]["typen"] as Array).append(typ)
	if (plan[i]["typen"] as Array).is_empty():
		plan.remove_at(i)
		wunsch.remove_at(i)
		i = -1
	gewaehlt = _ordne_nach(wunsch, i) if not plan.is_empty() else -1
	_neu()


## Neuer Trupp mit einer Einheit an einer Stelle der Zeitachse: zu Fuß (einsortiert nach Zeit) oder als Wurf.
func _neuer_trupp_bei(typ: String, sek: float, wurf: bool) -> void:
	var neu := {"weg": "w" if wurf else "l", "typen": [], "pause": 0.0}
	if _hindernis(neu, typ):
		return
	(neu["typen"] as Array).append(typ)
	if wurf:
		neu["zeit"] = maxf(0.0, _raste(sek))
		plan.append(neu)
		gewaehlt = plan.size() - 1
		_neu()
		spiel.waehle_wurfziel(neu)   # gleich zielen lassen – abbrechen = automatisch
		return
	# zu Fuß: Wunschzeiten aller festhalten, den neuen dazwischensetzen, Pausen neu ausrechnen
	var wunsch := _startzeiten()
	plan.append(neu)
	wunsch.append(maxf(0.0, _raste(sek)))
	gewaehlt = _ordne_nach(wunsch, plan.size() - 1)
	_neu()


func _nimm_weg(typ: String) -> void:
	if str(plan[gewaehlt].get("boss", "")) != "":
		_loesche()   # die Boss-Karte geht nur ganz
		return
	var wunsch := _startzeiten()
	var typen: Array = plan[gewaehlt]["typen"]
	var i := typen.rfind(typ)
	if i >= 0:
		typen.remove_at(i)
	if typen.is_empty():
		plan.remove_at(gewaehlt)
		wunsch.remove_at(gewaehlt)
		gewaehlt = -1
	if not plan.is_empty():
		gewaehlt = _ordne_nach(wunsch, gewaehlt)
	_neu()


func _loesche() -> void:
	var wunsch := _startzeiten()
	plan.remove_at(gewaehlt)
	wunsch.remove_at(gewaehlt)
	gewaehlt = -1
	if not plan.is_empty():
		_ordne_nach(wunsch, -1)
	_neu()


## Feinschritt für den gewählten Trupp: `um` Sekunden Echtzeit früher oder später. Die anderen bleiben, wo sie sind
## (außer der verschobene drängt sie nach hinten).
func _schritt(um: float) -> void:
	if gewaehlt < 0:
		return
	var t: Dictionary = plan[gewaehlt]
	if t["weg"] == "w":
		t["zeit"] = maxf(0.0, _raste(float(t.get("zeit", 0.0)) + um * _tf()))
		_neu()
		return
	var wunsch := _startzeiten()
	wunsch[gewaehlt] = maxf(0.0, _raste(float(wunsch[gewaehlt]) + um * _tf()))
	gewaehlt = _ordne_nach(wunsch, gewaehlt)
	_neu()


## Aus dem Trupp `i` einen Wurf machen bzw. wieder einen Trupp zu Fuß. `sek` = Stelle auf der Zeitachse.
func _wechsle_weg(i: int = -1, sek: float = -1.0) -> bool:
	if i < 0:
		i = gewaehlt
	var t: Dictionary = plan[i]
	var typen: Array = t["typen"]
	if sek < 0.0:
		sek = float(_zeiten[i][0])
	if str(t.get("boss", "")) != "":
		spiel.melde(tr("Ein Boss lässt sich nicht werfen."), 3.0)
		_neu()
		return false
	if t["weg"] == "w":
		var wunsch := _startzeiten()
		t["weg"] = "l"
		t.erase("wenn")
		t.erase("ziel")
		t.erase("zeit")
		t["pause"] = 0.0
		wunsch[i] = maxf(0.0, _raste(sek))
		gewaehlt = _ordne_nach(wunsch, i)
	else:
		if typen.size() > Phantom.WURF_HOECHSTENS:
			spiel.melde(tr("Ein Wurf fasst höchstens %d Einheiten.") % Phantom.WURF_HOECHSTENS, 3.0)
			return false
		for typ: String in typen:
			if Phantom.NICHT_WERFBAR.has(typ):
				spiel.melde(tr("Ein Belagerungsturm lässt sich nicht werfen."), 3.0)
				return false
		if not typen.is_empty() and not _passt(Phantom.wurf_aufschlag()):
			return false
		var wunsch := _startzeiten()
		t["weg"] = "w"
		t["pause"] = 0.0
		t["zeit"] = maxf(0.0, _raste(sek))
		for key: String in ["ausgang", "start", "dicht", "locker"]:
			t.erase(key)
		gewaehlt = _ordne_nach(wunsch, i)
		_neu()
		spiel.waehle_wurfziel(t)   # gleich zielen lassen – abbrechen = automatisch
		return true
	_neu()
	return true


func _setze_ausgang(wahl: String) -> void:
	var t: Dictionary = plan[gewaehlt]
	if wahl == "":
		t.erase("ausgang")
	else:
		t["ausgang"] = wahl
	_neu()


## Formation des Trupps beim Abmarsch – Kolonne (Standard), dicht (fast gleichzeitig) oder locker.
func _setze_formation(wahl: String) -> void:
	var wunsch := _startzeiten()
	var t: Dictionary = plan[gewaehlt]
	t.erase("dicht")
	t.erase("locker")
	if wahl != "":
		t[wahl] = true
	gewaehlt = _ordne_nach(wunsch, gewaehlt)
	_neu()


func _wechsle_ausloeser() -> void:
	var t: Dictionary = plan[gewaehlt]
	var folge: Array = AUSLOESER.keys()
	t["wenn"] = folge[(folge.find(str(t.get("wenn", ""))) + 1) % folge.size()]
	if t["wenn"] != "":
		t.erase("ziel")   # ein Wurf mit Auslöser sucht sein Feld am Belagerungsturm selbst
	_neu()


## Landefeld des gewählten Wurfs: Klick auf die Karte (das Band macht solange Platz) oder zurück auf "automatisch".
func _wurfziel() -> void:
	var t: Dictionary = plan[gewaehlt]
	if t.has("ziel"):
		t.erase("ziel")
		_neu()
	else:
		spiel.waehle_wurfziel(t)


func _vorlage() -> void:
	if _draft_offen():
		spiel.melde(tr("Erst den Elite-Akt wählen (oder „Kein Elite-Akt“)."), 3.0)
		return
	plan.clear()
	var t := ERSTER_START
	var erster := true
	for v: Dictionary in Werte.wellen_plan(spiel.welle)["trupps"]:   # letzte Runde = Gegenangriff
		if int(v.get("jeder", 1)) > 1:
			continue
		var neu := {"weg": v["weg"], "typen": (v["typen"] as Array).duplicate(), "pause": float(v.get("pause", 0.0))}
		for key: String in ["dicht", "locker", "ausgang"]:
			if v.has(key):
				neu[key] = v[key]
		if v["weg"] == "w":
			neu["wenn"] = str(v.get("wenn", ""))
			neu["pause"] = 0.0
			neu["zeit"] = _raste(maxf(t, float(Werte.WURF["wartet"])))   # wie im normalen Spiel: nicht vor Sekunde 10
		else:
			if not erster:
				t += _luecke(float(neu["pause"]))
			else:
				neu["pause"] = 0.0
				neu["start"] = ERSTER_START
			erster = false
			t += _sammeln(neu["typen"])
		plan.append(neu)
	_vorlage_kuerzen()
	gewaehlt = -1
	_neu()


## Im Elite-Akt kostet die Vorlage mehr als das Budget: Einheiten des Elite-Typs von hinten herausnehmen, bis sie passt.
func _vorlage_kuerzen() -> void:
	var typ := _elite_typ()
	if typ == "":
		return
	var i := plan.size() - 1
	while verbraucht() > budget() and i >= 0:
		var typen: Array = plan[i]["typen"]
		var k := typen.rfind(typ)
		if k < 0:
			i -= 1
			continue
		typen.remove_at(k)
		if typen.is_empty():
			plan.remove_at(i)
			i -= 1


func _leeren() -> void:
	plan.clear()
	gewaehlt = -1
	_neu()


# ------------------------------------------------------------ Zeitachse

## Startzeit je Trupp in Spielsekunden, wie sie gerade herauskommt (Würfe: ihre Sekunde).
func _startzeiten() -> Array:
	var zeiten: Array = []
	var t := 0.0
	var erster := true
	for trupp: Dictionary in plan:
		if trupp["weg"] == "w":
			zeiten.append(float(trupp.get("zeit", 0.0)))
			continue
		if erster:
			t = maxf(0.0, float(trupp.get("start", ERSTER_START)))
		else:
			t += _luecke(float(trupp.get("pause", 0.0)))
		erster = false
		zeiten.append(t)
		t += _sammeln(trupp["typen"])
	return zeiten


## Sortiert die Trupps zu Fuß nach ihrer Wunschzeit und rechnet die Pausen so aus, dass jeder möglichst genau auf
## seiner Wunschzeit startet (ein Trupp kann erst nach dem vorigen plus kurzer Lücke kommen). Der erste bekommt seine
## Wunschzeit als "start". Würfe bleiben, wo sie sind. Gibt den neuen Index des Trupps zurück, der vorher an Stelle
## `merke` stand.
func _ordne_nach(wunsch: Array, merke: int) -> int:
	var fuss: Array = []
	var wuerfe: Array = []
	var gemerkt: Dictionary = plan[merke] if merke >= 0 and merke < plan.size() else {}
	for i in plan.size():
		if _ist_wurf(i):
			wuerfe.append(plan[i])
		else:
			fuss.append([float(wunsch[i]), i, plan[i]])
	fuss.sort_custom(func(a: Array, b: Array): return a[0] < b[0] or (a[0] == b[0] and a[1] < b[1]))
	var ende := 0.0
	var neu: Array = []
	for k in fuss.size():
		var trupp: Dictionary = fuss[k][2]
		if k == 0:
			trupp["pause"] = 0.0
			trupp["start"] = snappedf(maxf(0.0, float(fuss[k][0])), 0.01)
			ende = float(trupp["start"])
		else:
			trupp.erase("start")
			trupp["pause"] = _pause_fuer(float(fuss[k][0]) - ende)
			ende += _luecke(float(trupp["pause"]))
		ende += _sammeln(trupp["typen"])
		neu.append(trupp)
	neu.append_array(wuerfe)
	plan.clear()
	plan.append_array(neu)
	return plan.find(gemerkt) if not gemerkt.is_empty() else -1


# ------------------------------------------------------------- Anzeige

## Rechnet Zeiten, Abmarsch, Ankunft und Kärtchen neu aus und baut das Fenster des gewählten Trupps.
func _neu() -> void:
	var start := _startzeiten()
	_zeiten = []
	_los = []
	_ank = []
	_nummer = []
	_ueberholt = []
	_spaet = []
	var ende := 0.0
	var takt := float(Werte.WURF["abklingzeit"]) / float(_schleudern())
	# Würfe nach ihrer Sekunde: lädt die Schleuder noch, kommt der nächste später als gewollt
	var folge: Array = []
	for i in plan.size():
		if _ist_wurf(i):
			folge.append(i)
	folge.sort_custom(func(a: int, b: int): return float(start[a]) < float(start[b]))
	var wurf_start := {}
	var frei := 0.0
	for i: int in folge:
		var s := maxf(float(start[i]), frei)
		wurf_start[i] = s
		frei = s + takt
	var wnr := wurf_nummern(plan)
	var nr := 0
	for i in plan.size():
		var typen: Array = plan[i]["typen"]
		if _ist_wurf(i):
			var n := maxi(1, typen.size())
			var s := float(wurf_start[i])
			var dauer := float(Werte.WURF["flugzeit"]) + float(Werte.WURF["abstand"]) * n
			_zeiten.append([s, dauer])
			_los.append([s, s])
			_ank.append([s + float(Werte.WURF["flugzeit"]), s + dauer])
			_nummer.append(int(wnr.get(i, 0)))
			_spaet.append(s > float(start[i]) + 0.05)
		else:
			nr += 1
			var s := float(start[i])
			var sammeln := _sammeln(typen)
			var ab := _abmarsch(plan[i])
			var voll := s + sammeln
			_zeiten.append([s, sammeln])
			_los.append([voll + ab.x, voll + ab.y])
			var weg := weg_laenge(str(plan[i].get("ausgang", ""))) / maxf(0.1, trupp_tempo(typen))
			_ank.append([voll + ab.x + weg, voll + ab.y + weg])
			_nummer.append(nr)
			_spaet.append(false)
		_ueberholt.append(0)
		ende = maxf(ende, float(_los[i][1]))
	# Wer kommt am Ziel vor einem früher gestarteten an?
	for j in plan.size():
		if _ist_wurf(j):
			continue
		for i in plan.size():
			if i != j and not _ist_wurf(i) and int(_nummer[i]) < int(_nummer[j]) and float(_ank[j][0]) < float(_ank[i][0]) - 0.05:
				_ueberholt[j] = int(_nummer[i])
				break
	var ank_ende := ende
	for a: Array in _ank:
		ank_ende = maxf(ank_ende, float(a[0]))
	ende = minf(maxf(ende, ank_ende), ende + 60.0)
	_pps = _pps_fest if _pps_fest > 0.0 else BAND_B / maxf(20.0 * _tf(), ende + 3.0 * _tf())
	_rechtecke = []
	for i in plan.size():
		var x := BAND_X + float(_zeiten[i][0]) * _pps
		var b := maxf(float(_zeiten[i][1]) * _pps, _karten_breite(plan[i]["typen"]))
		# Kärtchen überdecken sich nicht: das nächste auf derselben Spur begrenzt die Breite (dann kompakt mit ×Anzahl)
		var naechste := INF
		for k in plan.size():
			var xk := BAND_X + float(_zeiten[k][0]) * _pps
			if k != i and _ist_wurf(k) == _ist_wurf(i) and (xk > x + 0.01 or (absf(xk - x) <= 0.01 and k > i)):
				naechste = minf(naechste, xk)
		b = maxf(minf(b, naechste - x - 2.0), maxf(16.0, float(_zeiten[i][1]) * _pps))
		if _ist_wurf(i):
			_rechtecke.append(Rect2(x, WURF_Y + 2.0, b, WURF_H - 4.0))
		else:
			_rechtecke.append(Rect2(x, FUSS_Y + 2.0, b, FUSS_H - 9.0))
	if gewaehlt >= plan.size():
		gewaehlt = -1
	_baue_knoepfe()
	queue_redraw()


## Mindestbreite eines Kärtchens: Nummer, jede Einheitenart als kleine Figur, dahinter die Anzahl.
func _karten_breite(typen: Array) -> float:
	var arten := _gruppiert(typen)
	var w := 11.0
	for a: Array in arten:
		w += _figur_breite(a[0], FIGUR_H) + (Stil.breite("×%d" % a[1], Stil.KLEIN) + 1.0 if a[1] > 1 else 0.0)
	return clampf(w + 2.0, 22.0, 150.0)


static func _gruppiert(typen: Array) -> Array:
	var anzahl := {}
	var folge: Array = []
	for typ: String in typen:
		if not anzahl.has(typ):
			folge.append(typ)
		anzahl[typ] = int(anzahl.get(typ, 0)) + 1
	var liste: Array = []
	for typ: String in folge:
		liste.append([typ, anzahl[typ]])
	return liste


## Knöpfe im Kopf des Bands und im Fenster des gewählten Trupps (Rechtecke in Koordinaten der Wurzel).
func _baue_knoepfe() -> void:
	_knoepfe = []
	# Kopf des Bands: rechts Vorlage, Leeren, Ausblenden; davor das Tempo der Anzeige
	var x := RAHMEN_R.end.x - 8.0
	var kopf: Array = [[tr("[L] ausblenden"), func(): visible = false], [tr("Leeren"), _leeren], [tr("Vorlage"), _vorlage]]
	if _boss_frei():
		kopf.append([tr("+ Boss (%d)") % Phantom.boss_preis(spiel.welle), _boss_hinzu])   # Boss-Karte der letzten Akt-Runde
	for k: Array in kopf:
		var w := Stil.breite(k[0], Stil.KLEIN) + 8.0
		x -= w
		_knoepfe.append([Rect2(x, KOPF_Y - 5.0, w, 10.0), k[1], k[0], false, false])
		x -= 3.0
	x -= 6.0
	for t: float in [3.0, 2.0, 1.0]:
		var text := "×%d" % int(t)
		var w := Stil.breite(text, Stil.KLEIN) + 8.0
		x -= w
		_knoepfe.append([Rect2(x, KOPF_Y - 5.0, w, 10.0), _setze_tempo.bind(t), text, is_equal_approx(tempo(), t), false])
		x -= 2.0
	_kopf_n = _knoepfe.size()
	_fenster.visible = gewaehlt >= 0
	if gewaehlt < 0:
		return
	var g: Dictionary = plan[gewaehlt]
	var wurf: bool = g["weg"] == "w"
	# kompakt, drei Zeilen, links am Rand (dort beim Myriaden-HQ passiert für die Planung wenig)
	var pad := 5.0
	var zeile_h := 12.0
	var inhalt: Array = []   # [x, y, Text, Aktion, an, aus, Breite] relativ zum Fenster
	var y := pad + 17.0
	var cx := pad
	# Zeile 1: Einheiten mit − / + (Boss-Karte: nur die Figuren)
	var ist_boss := str(g.get("boss", "")) != ""
	for a: Array in _gruppiert(g["typen"]):
		if not ist_boss:
			inhalt.append([cx, y, "−", _nimm_weg.bind(a[0]), false, false, 9.0])
			cx += 10.0
		inhalt.append([cx, y, "#" + str(a[0]), Callable(), false, false, 22.0])   # Figur mit Anzahl (nur Anzeige)
		cx += 23.0
		if not ist_boss:
			inhalt.append([cx, y, "+", _fuege_hinzu.bind(a[0], gewaehlt), false, false, 9.0])
			cx += 13.0
	var breite := cx
	# Zeile 2: Start (Echtzeit), Feinschritt, Sammeln/Abmarsch bzw. Landung
	y += zeile_h
	cx = pad
	var start_text := tr("Start %s s") % _echt(float(_zeiten[gewaehlt][0]))
	inhalt.append([cx, y, start_text, Callable(), false, false, Stil.breite(start_text, Stil.KLEIN) + 2.0])
	cx += Stil.breite(start_text, Stil.KLEIN) + 4.0
	for k: Array in [["−1", _schritt.bind(-1.0)], ["+1", _schritt.bind(1.0)]]:
		var w := Stil.breite(k[0], Stil.KLEIN) + 6.0
		inhalt.append([cx, y, k[0], k[1], false, false, w])
		cx += w + 2.0
	cx += 3.0
	var info := tr("landet ≈ %s s") % _echt(float(_ank[gewaehlt][0])) if wurf else \
		tr("sammelt %s · los bis %s s") % [_echt(float(_zeiten[gewaehlt][1])), _echt(float(_los[gewaehlt][1]))]
	inhalt.append([cx, y, info, Callable(), false, false, Stil.breite(info, Stil.KLEIN) + 2.0])
	cx += Stil.breite(info, Stil.KLEIN) + 4.0
	breite = maxf(breite, cx)
	# Zeile 3: Ausgang (nur Pfeile), Formation, Ankunft – bzw. beim Wurf Auslöser und Ziel
	y += zeile_h
	cx = pad
	if not wurf:
		for wahl: String in AUSGANG:
			inhalt.append([cx, y, "^" + wahl, _setze_ausgang.bind(wahl), str(g.get("ausgang", "")) == wahl, false, 11.0])
			cx += 12.0
		cx += 4.0
		var jetzt := "dicht" if bool(g.get("dicht", false)) else ("locker" if bool(g.get("locker", false)) else "")
		for wahl: String in FORMATION:
			var w := Stil.breite(tr(FORMATION[wahl]), Stil.KLEIN) + 6.0
			inhalt.append([cx, y, tr(FORMATION[wahl]), _setze_formation.bind(wahl), jetzt == wahl, false, w])
			cx += w + 1.0
		cx += 4.0
		var an_text := "%s ≈ %s s" % [ziel_name(), _echt(float(_ank[gewaehlt][0]))]   # sprache: fest (nur Ziel und Zahl)
		if weg_laenge(str(g.get("ausgang", ""))) <= 0.0:
			an_text = tr("kein Weg")
		inhalt.append([cx, y, an_text, Callable(), false, false, Stil.breite(an_text, Stil.KLEIN) + 2.0])
		cx += Stil.breite(an_text, Stil.KLEIN) + 4.0
	else:
		var a_text := tr(AUSLOESER[str(g.get("wenn", ""))])
		var w := Stil.breite(a_text, Stil.KLEIN) + 6.0
		inhalt.append([cx, y, a_text, _wechsle_ausloeser, false, false, w])
		cx += w + 2.0
		var z_text := tr("Feld %d/%d ×") % [int(g["ziel"][0]), int(g["ziel"][1])] if g.has("ziel") else tr("Ziel wählen")
		w = Stil.breite(z_text, Stil.KLEIN) + 6.0
		inhalt.append([cx, y, z_text, _wurfziel, g.has("ziel"), str(g.get("wenn", "")) != "", w])
		cx += w + 2.0
	breite = maxf(breite, cx)
	var titel := tr("Wurf W%d") % int(_nummer[gewaehlt]) if wurf else tr("Trupp %d") % int(_nummer[gewaehlt])
	if ist_boss:
		titel = tr("BOSS: %s") % tr(str(Werte.ELITE_AKTE.get(str(g["boss"]), {}).get("boss", "Boss")))
	if brakk and not wurf:
		titel += " ×%s" % Sprache.komma("%.1f" % BRAKK_MAL)
	var preis := str(Phantom.trupp_preis_im_lauf(g, spiel.welle, _elite()))
	var loeschen_w := Stil.breite(tr("Löschen"), Stil.KLEIN) + 6.0
	breite = maxf(breite + pad - 3.0, Stil.titel_breite(titel, Stil.NORMAL) + Stil.breite(preis, Stil.KLEIN) + loeschen_w + 34.0)
	var hoehe := y + zeile_h - 2.0 + pad - 5.0
	# Fenster links am Rand (Editor: rechts der Leiste), eine Linie führt zum Kärtchen
	var karte: Rect2 = _rechtecke[gewaehlt]
	var fx := fenster_links
	var fy := RAHMEN_R.position.y - hoehe - 6.0
	_fenster.position = Vector2(fx, fy)
	_fenster.size = Vector2(ceilf(breite), ceilf(hoehe))
	_fenster.set_meta("titel", titel)
	_fenster.set_meta("preis", preis)
	_fenster.set_meta("anker", karte.get_center().x - fx)
	_knoepfe.append([Rect2(fx + breite - loeschen_w - 5.0, fy + 4.0, loeschen_w, 10.0), _loesche, tr("Löschen"), false, false])
	for e: Array in inhalt:
		_knoepfe.append([Rect2(fx + e[0], fy + e[1] - 5.0, e[6], 10.0), e[3], e[2], e[4], e[5]])


## Rundenleiste beim Phantom-Angriff – er beginnt sichtbar in Runde 8; die Runden davor stehen grau da,
## gespielte kupfern, die laufende hell. Gibt das rechte Ende zurück.
func _male_rundenleiste(ci: Control, x: float, y: float) -> float:
	for nr in range(1, Werte.LETZTE_RUNDE + 1):
		var r := Rect2(x, y - 4.0, 4.0, 8.0)
		if nr < Phantom.ANGRIFF_AB_RUNDE:
			ci.draw_rect(Rect2(x, y - 1.0, 4.0, 2.0), Color(Stil.TEXT_BLASS, 0.35))
		elif nr < spiel.welle:
			ci.draw_rect(r, Stil.KUPFER)
		elif nr == spiel.welle:
			ci.draw_rect(r.grow(1.0), LICHT)
		else:
			ci.draw_rect(r, Color(Stil.KUPFER, 0.15))
			ci.draw_rect(r, Color(Stil.KUPFER, 0.6), false, 1.0)
		if Phantom.elite_akt(nr) >= 0:
			ci.draw_rect(Rect2(x, y + 5.0, 4.0, 1.0), Color("ff4d6d") if Phantom.ist_boss_runde(nr) else Color("ff8a3a"))   # Elite-Akt, Boss-Runde rot
		x += 5.0 + (3.0 if nr == Phantom.ANGRIFF_AB_RUNDE - 1 else 0.0)
	return x


## Schritt der Sekundenachse (Echtzeit), so dass die Beschriftungen nicht zu eng stehen.
func _achsen_schritt() -> float:
	for s: float in [1.0, 2.0, 5.0, 10.0, 15.0, 20.0, 30.0, 60.0]:
		if s * _tf() * _pps >= 34.0:
			return s
	return 120.0


func _male_band(ci: Control) -> void:
	var o := RAHMEN_R.position
	var zeit := Time.get_ticks_msec() / 1000.0
	Stil.holo_insel(ci, Rect2(Vector2(2, 2), ci.size - Vector2(4, 4)), zeit, 1.0, Stil.KUPFER, true)
	var ky := KOPF_Y - o.y
	# Kopf: Titel, Rundenleiste, Budget, Hilfe, Tempo, Knöpfe
	var x := 14.0
	var angriff: bool = not ohne_budget and spiel.phantom_modus == "angriff"
	x += Stil.titel(ci, Vector2(x, ky), (tr("Taktikplaner · Runde %d von %d") % [spiel.welle, Werte.LETZTE_RUNDE]) if angriff else tr("Taktikplaner · Runde %d") % spiel.welle, Stil.NORMAL, LICHT) + 10.0
	if angriff:
		x = _male_rundenleiste(ci, x, ky) + 10.0
	var rest := budget() - verbraucht()
	Stil.symbol(ci, "muenze", Vector2(x + 4.0, ky), 1.0, Stil.GOLD)
	x += 10.0
	var preis_text := (tr("Preis %d") % verbraucht()) if ohne_budget else ("%d / %d" % [verbraucht(), budget()])   # Editor ohne Grenze
	x += Stil.schreibe(ci, Vector2(x, ky), preis_text, Stil.KLEIN, Stil.GOLD if rest >= 0 else Stil.WARN) + 6.0
	if not ohne_budget:
		var balken := Rect2(Vector2(x, ky - 1.0), Vector2(40, 3))
		ci.draw_rect(balken, Color(0, 0, 0, 0.4))
		ci.draw_rect(Rect2(balken.position, Vector2(balken.size.x * clampf(float(verbraucht()) / maxf(1.0, float(budget())), 0.0, 1.0), 3)), Stil.GOLD if rest >= 0 else Stil.WARN)
		x = balken.end.x + 8.0
	# Phantom-Eliten: Akt der Runde bzw. die offene Wahl
	var tempo_x: float = (_knoepfe[_kopf_n - 1][0] as Rect2).position.x - o.x if _kopf_n > 0 else ci.size.x
	var echt_text := tr("Echtzeit bei")
	var ew := Stil.breite(echt_text, Stil.KLEIN)
	var akt_texte: Array[String] = []   # lang bis kurz; gezeigt wird der erste, der vor „Echtzeit bei“ passt
	var et := _elite_typ()
	if _draft_offen():
		akt_texte = [tr("Elite-Akt wählen: Runde %d–%d") % [spiel.welle, spiel.welle + Werte.ELITE_AKT_LAENGE - 1], tr("Elite-Akt wählen")]
	elif et != "":
		var info: Dictionary = Werte.ELITE_AKTE[et]
		var boss := ("  ·  " + tr("Boss-Runde")) if Phantom.ist_boss_runde(spiel.welle) else ""
		var special := tr(str(info["special_name"]))
		akt_texte = [tr("Akt: %s (%s)") % [tr(str(info["name"])), special] + boss, special + boss, special]
	for akt_text in akt_texte:
		if x + Stil.breite(akt_text, Stil.KLEIN) <= tempo_x - ew - 12.0:
			x += Stil.schreibe(ci, Vector2(x, ky), akt_text, Stil.KLEIN, Color("ff8a3a")) + 8.0
			break
	Stil.schreibe(ci, Vector2(tempo_x - ew - 4.0, ky), echt_text, Stil.KLEIN, Color(LICHT, 0.8))
	var platz := tempo_x - ew - 12.0 - x
	var dauer_text := ""
	if not plan.is_empty():
		var letzter := 0.0
		for l: Array in _los:
			letzter = maxf(letzter, float(l[1]))
		dauer_text = tr("letzter los nach %s s") % _echt(letzter, 0)
	for hilfe: String in [dauer_text + tr(" · Einheit aufs Band ziehen · ←/→ schiebt"), dauer_text, tr("Einheit aufs Band ziehen · Kärtchen verschieben · ←/→ schiebt")]:
		if hilfe.begins_with(" · "):
			hilfe = hilfe.substr(3)
		if hilfe != "" and Stil.breite(hilfe, Stil.KLEIN) <= platz:
			Stil.schreibe(ci, Vector2(x, ky), hilfe, Stil.KLEIN, Stil.TEXT_BLASS)
			break
	for i in _kopf_n:
		_male_knopf(ci, _knoepfe[i], -o)
	# Spuren (beim Ziehen leuchtet die, auf der losgelassen würde)
	var ueber := _spur_bei(_maus) if (_zieht >= 0 and _zieh_bewegt) or _zieht_typ != "" else ""
	for spur: Array in [["w", WURF_Y, WURF_H, tr("Wurf")], ["l", FUSS_Y, FUSS_H, tr("zu Fuß")], ["a", ANKUNFT_Y, ANKUNFT_H, tr("an %s") % ziel_name()]]:
		var r := Rect2(Vector2(BAND_X, spur[1]) - o, Vector2(BAND_B, spur[2]))
		var hell: bool = ueber == spur[0]
		ci.draw_rect(r, Color(LICHT, 0.14) if hell else Color(0.02, 0.01, 0.0, 0.45))
		ci.draw_rect(Rect2(r.position, Vector2(r.size.x, 1.0)), Color(Stil.KUPFER, 0.25))
		Stil.schreibe(ci, Vector2(12, r.get_center().y), spur[3], Stil.KLEIN, LICHT if hell else (Color(LICHT, 0.75) if spur[0] != "a" else Stil.TEXT_BLASS))
	if _draft_offen():
		_male_draft(ci, o)
		return
	# Sekunden-Achse in Echtzeit
	var schritt := _achsen_schritt()
	var sek := 0.0
	while sek * _tf() * _pps <= BAND_B:
		var ax := roundf(BAND_X + sek * _tf() * _pps - o.x)
		ci.draw_rect(Rect2(Vector2(ax, ACHSE_Y - o.y), Vector2(1, 3)), Color(LICHT, 0.6))
		ci.draw_rect(Rect2(Vector2(ax, WURF_Y - o.y), Vector2(1, ANKUNFT_Y + ANKUNFT_H - WURF_Y)), Color(LICHT, 0.05))
		var lt := "%d s" % int(sek)
		if ax + 2.0 + Stil.breite(lt, Stil.KLEIN) < BAND_X + BAND_B - o.x:
			Stil.schreibe(ci, Vector2(ax + 2.0, ACHSE_Y - o.y + 7.0), lt, Stil.KLEIN, Stil.TEXT_BLASS)
		var halb := ax + schritt * 0.5 * _tf() * _pps
		if halb < BAND_X + BAND_B - o.x:
			ci.draw_rect(Rect2(Vector2(roundf(halb), ACHSE_Y - o.y), Vector2(1, 1)), Color(LICHT, 0.4))
		sek += schritt
	# Wunschplatz beim Ziehen: wird der Trupp nach hinten gedrängt, zeigt ein Umriss, wo er hin sollte
	if _zieht >= 0 and _zieh_bewegt and _zieht < plan.size() and not _ist_wurf(_zieht) and _zieht < _wunsch.size():
		var wx := BAND_X + float(_wunsch[_zieht]) * _pps - o.x
		var ist := (_rechtecke[_zieht] as Rect2).position.x - o.x
		if ist - wx > 3.0:
			var wr := Rect2(Vector2(wx, FUSS_Y + 2.0 - o.y), Vector2((_rechtecke[_zieht] as Rect2).size.x, FUSS_H - 9.0))
			_gestrichelt(ci, wr, Stil.WARN)
			Stil.schreibe(ci, Vector2(wx + 2.0, wr.position.y + 5.0), tr("wartet auf den vorigen Trupp"), Stil.KLEIN, Stil.WARN)
	# Kärtchen
	var voriges := -1
	for i in plan.size():
		_male_karte(ci, i, voriges, o)
		if not _ist_wurf(i):
			voriges = i
	# Ankunft am ersten Ziel
	_male_ankunft(ci, o)
	if plan.is_empty():
		Stil.schreibe(ci, Vector2(BAND_X - o.x + 8.0, FUSS_Y - o.y + FUSS_H / 2.0), tr("Noch leer: Einheit aus der Konsole hierher ziehen – oder „Vorlage“."), Stil.KLEIN, Stil.TEXT_BLASS)


## Draft-Karten über dem Band: Special, Akt, Boss, Elite-Preis je Einheit – und „Kein Elite-Akt“.
func _male_draft(ci: Control, o: Vector2) -> void:
	var orange := Color("ff8a3a")
	ci.draw_rect(Rect2(Vector2(4, 12), ci.size - Vector2(8, 14)), Color(0.04, 0.02, 0.01, 0.85))
	for d: Array in _draft:
		var r: Rect2 = (d[0] as Rect2)
		r.position -= o
		var typ: String = d[1]
		var drueber := (d[0] as Rect2).has_point(_maus)
		ci.draw_colored_polygon(Stil.holo_umriss(r, 4.0), Color(0.09, 0.045, 0.02, 0.95))
		Stil.holo_feld(ci, r, drueber, orange if typ != "" else Stil.KUPFER, LICHT if drueber else Color(orange if typ != "" else Stil.KUPFER, 0.8))
		var innen := r.grow(-6.0)
		if typ == "":
			Stil.schreibe_mittig(ci, Vector2(r.get_center().x, innen.position.y + 8.0), tr("Kein Elite-Akt"), Stil.NORMAL, LICHT)
			Stil.absatz(ci, innen.position + Vector2(0, 20), tr("Alle Preise bleiben, keine Boss-Karte. Die Wahl gilt für alle vier Runden."), innen.size.x, Stil.KLEIN, Stil.TEXT_BLASS)
			continue
		var info: Dictionary = Werte.ELITE_AKTE[typ]
		_male_figur(ci, typ, innen.position + Vector2(10, 20), 22.0)
		var tx := innen.position.x + 24.0
		Stil.titel(ci, Vector2(tx, innen.position.y + 6.0), tr(str(info["special_name"])), Stil.NORMAL, orange)
		Stil.schreibe(ci, Vector2(tx, innen.position.y + 17.0), tr("Akt: %s") % tr(str(info["name"])), Stil.KLEIN, LICHT)
		Stil.absatz(ci, innen.position + Vector2(0, 26), tr(str(info["special_text"])), innen.size.x, Stil.KLEIN, Stil.TEXT)
		var unten := innen.end.y - 4.0
		var preis_text := tr("%s je Einheit: %d statt %d") % [tr(str(Werte.GEGNER[typ]["name"])), int(Werte.PHANTOM_ELITE_PREIS.get(typ, 0)), Phantom.preis(typ)]
		Stil.symbol(ci, "muenze", Vector2(innen.position.x + 3.0, unten), 1.0, Stil.GOLD)
		Stil.schreibe(ci, Vector2(innen.position.x + 9.0, unten), preis_text, Stil.KLEIN, Stil.GOLD)
		Stil.schreibe(ci, Vector2(innen.position.x, unten - 10.0), tr("Boss in Runde %d: %s") % [spiel.welle + Werte.ELITE_AKT_LAENGE - 1, tr(str(info["boss"]))], Stil.KLEIN, Color("ff8090"))


func _gestrichelt(ci: CanvasItem, r: Rect2, farbe: Color) -> void:
	var x := r.position.x
	while x < r.end.x:
		var w := minf(3.0, r.end.x - x)
		ci.draw_rect(Rect2(x, r.position.y, w, 1.0), farbe)
		ci.draw_rect(Rect2(x, r.end.y - 1.0, w, 1.0), farbe)
		x += 5.0
	ci.draw_rect(Rect2(r.position.x, r.position.y, 1.0, r.size.y), farbe)
	ci.draw_rect(Rect2(r.end.x - 1.0, r.position.y, 1.0, r.size.y), farbe)


## Ein Kärtchen mit Nummer, Figuren, Marken und – zu Fuß – dem Zeitstrich darunter (Sammeln voll, Abmarsch hell).
func _male_karte(ci: Control, i: int, voriges: int, o: Vector2) -> void:
	var r: Rect2 = (_rechtecke[i] as Rect2)
	r.position -= o
	var wurf := _ist_wurf(i)
	var an := i == gewaehlt
	var gold: bool = int(_ueberholt[i]) > 0
	ci.draw_colored_polygon(Stil.holo_umriss(r, 3.0), Color(0.09, 0.045, 0.02, 0.92) if not wurf else Color(WURF_GRUND, 0.95))
	Stil.holo_feld(ci, r, an, Stil.KUPFER, LICHT if an else Color(Stil.KUPFER, 0.8))
	if str(plan[i].get("boss", "")) != "":
		# Boss-Karte: roter Rahmen und Marke darüber
		ci.draw_rect(r.grow(1.0), Color("ff4d6d"), false, 1.0)
		var bt := tr("BOSS")
		var bw := Stil.breite(bt, Stil.KLEIN) + 4.0
		var br := Rect2(Vector2(r.end.x - bw, r.position.y - 7.0), Vector2(bw, 7.0))
		ci.draw_rect(br, Color("ff4d6d").darkened(0.2))
		Stil.schreibe(ci, Vector2(br.position.x + 2.0, br.get_center().y), bt, Stil.KLEIN, Color.WHITE)
	# Nummer oben links
	var nt := (tr("W%d") if wurf else "%d") % int(_nummer[i])
	var nr_r := Rect2(r.position + Vector2(1, 1), Vector2(Stil.breite(nt, Stil.KLEIN) + 3.0, 8.0))
	ci.draw_rect(nr_r, Color(Stil.GOLD, 0.85) if gold else Color(LICHT, 0.85 if an else 0.6))
	Stil.schreibe(ci, Vector2(nr_r.position.x + 1.5, nr_r.get_center().y), nt, Stil.KLEIN, Color("1a0d05"))
	var cx := nr_r.end.x + 1.0
	var fuss := r.end.y - 1.0
	var gezeigt := 0
	var alle := (plan[i]["typen"] as Array).size()
	for a: Array in _gruppiert(plan[i]["typen"]):
		var fb := _figur_breite(a[0], FIGUR_H)
		var zahl := "×%d" % a[1] if a[1] > 1 else ""
		var zw := Stil.breite(zahl, Stil.KLEIN) + 1.0 if zahl != "" else 0.0
		if cx + fb + zw > r.end.x + 1.0:
			break
		_male_figur(ci, a[0], Vector2(cx + fb / 2.0, fuss), FIGUR_H)
		cx += fb
		if zahl != "":
			cx += Stil.schreibe(ci, Vector2(cx, r.end.y - 5.0), zahl, Stil.KLEIN, Stil.TEXT) + 1.0
		gezeigt += int(a[1])
	if gezeigt < alle:
		# zu schmal für alle Figuren: die Gesamtzahl unter der Nummer
		var rest := "+%d" % (alle - gezeigt) if gezeigt > 0 else "×%d" % alle
		if r.end.x - cx >= Stil.breite(rest, Stil.KLEIN) + 1.0:
			Stil.schreibe(ci, Vector2(cx, r.end.y - 5.0), rest, Stil.KLEIN, LICHT)
		else:
			Stil.schreibe(ci, Vector2(r.position.x + 2.0, r.end.y - 5.0), "×%d" % alle, Stil.KLEIN, LICHT)
	if wurf:
		var marke: String = AUSLOESER_KURZ[str(plan[i].get("wenn", ""))]
		marke = tr(marke) if marke != "" else (tr("Ziel", "wurf") if plan[i].has("ziel") else "")
		if marke != "":
			var mw := Stil.breite(marke, Stil.KLEIN) + 4.0
			var mr := Rect2(Vector2(r.end.x - mw, r.position.y - 7.0), Vector2(mw, 7.0))
			ci.draw_rect(mr, Stil.KUPFER.darkened(0.3))
			Stil.schreibe(ci, Vector2(mr.position.x + 2.0, mr.get_center().y), marke, Stil.KLEIN, Stil.TEXT)
		if _spaet[i]:
			ci.draw_rect(Rect2(r.position - Vector2(2, 0), Vector2(2, r.size.y)), Stil.ROT)   # die Schleuder lädt noch
		return
	var ausgang := str(plan[i].get("ausgang", ""))
	if ausgang != "":
		_male_pfeil(ci, Vector2(r.end.x - 4.0, r.position.y + 4.0), ausgang == "oben", LICHT)
	# Zeitstrich: Sammeln (voll) und Abmarsch (hell gestrichelt), maßstäblich
	var sy := FUSS_Y + FUSS_H - 5.0 - o.y
	var x0 := BAND_X + float(_zeiten[i][0]) * _pps - o.x
	var x1 := BAND_X + (float(_zeiten[i][0]) + float(_zeiten[i][1])) * _pps - o.x
	var x2 := BAND_X + float(_los[i][1]) * _pps - o.x
	ci.draw_rect(Rect2(x0, sy, maxf(2.0, x1 - x0), 3.0), Color(LICHT, 0.9 if an else 0.65))
	var lx := x1
	while lx < x2:
		ci.draw_rect(Rect2(lx, sy + 1.0, minf(2.0, x2 - lx), 1.0), Color(LICHT, 0.75 if an else 0.45))
		lx += 3.0
	ci.draw_rect(Rect2(x2, sy - 1.0, 1.0, 5.0), Color(LICHT, 0.8 if an else 0.5))   # der letzte ist los
	if an and x1 - x0 > Stil.breite("sammelt", Stil.KLEIN) + 30.0 and r.end.x < x1 - 4.0:
		Stil.schreibe(ci, Vector2(r.end.x + 3.0, sy - 3.0), tr("sammelt %s s") % _echt(float(_zeiten[i][1])), Stil.KLEIN, Color(LICHT, 0.8))
	# Lücke zum vorigen Trupp (Echtzeit)
	if voriges >= 0:
		var von := float(_zeiten[voriges][0]) + float(_zeiten[voriges][1])
		var vx := BAND_X + von * _pps - o.x
		var vr: Rect2 = _rechtecke[voriges]
		vx = maxf(vx, vr.end.x - o.x)
		var t := _echt(float(_zeiten[i][0]) - von)
		if r.position.x - vx > Stil.breite(t, Stil.KLEIN) + 4.0:
			Stil.schreibe_mittig(ci, Vector2((vx + r.position.x) * 0.5, r.get_center().y), t, Stil.KLEIN, Stil.TEXT_BLASS)


## Spur „an CP“: je Trupp ein Balken von der Spitze bis zum Letzten; Würfe als Raute bei der Landung. Für den gewählten
## Trupp eine feine Linie vom Abmarsch zur Ankunft. Balken, die sich überdecken, weichen in eine zweite Reihe aus.
func _male_ankunft(ci: Control, o: Vector2) -> void:
	var y0 := ANKUNFT_Y - o.y
	var rechts := BAND_X + BAND_B - o.x
	var reihen_ende := [-INF, -INF]
	var folge: Array = range(plan.size())
	folge.sort_custom(func(a: int, b: int): return float(_ank[a][0]) < float(_ank[b][0]))
	for i: int in folge:
		var wurf := _ist_wurf(i)
		var ax := BAND_X + float(_ank[i][0]) * _pps - o.x
		var bx := maxf(ax + 3.0, BAND_X + float(_ank[i][1]) * _pps - o.x)
		var an := i == gewaehlt
		var nt := (tr("W%d") if wurf else "%d") % int(_nummer[i])
		var nw := Stil.breite(nt, Stil.KLEIN) + 3.0
		var reihe := 0 if ax > float(reihen_ende[0]) + 1.0 else (1 if ax > float(reihen_ende[1]) + 1.0 else 0)
		var y := y0 + 1.5 + reihe * 7.0
		if ax > rechts:
			continue
		var farbe := Stil.GOLD if int(_ueberholt[i]) > 0 else LICHT
		if wurf:
			var m := Vector2(ax, y + 3.0)
			ci.draw_colored_polygon(PackedVector2Array([m + Vector2(0, -3), m + Vector2(3, 0), m + Vector2(0, 3), m + Vector2(-3, 0)]), Color(Stil.KUPFER, 0.95))
			Stil.schreibe(ci, Vector2(ax + 4.0, y + 3.0), nt, Stil.KLEIN, Color(LICHT, 0.8))
			reihen_ende[reihe] = ax + 4.0 + nw
			continue
		bx = minf(bx, rechts)
		ci.draw_rect(Rect2(ax, y, bx - ax, 6.0), Color(farbe, 0.85 if an else 0.45))
		ci.draw_rect(Rect2(ax, y, 1.0, 6.0), Color(farbe, 1.0))
		Stil.schreibe(ci, Vector2(ax + 2.0, y + 3.0), nt, Stil.KLEIN, Color("1a0d05") if an or int(_ueberholt[i]) > 0 else Stil.TEXT)
		reihen_ende[reihe] = maxf(bx, ax + nw + 2.0)
		if an:
			var lx := BAND_X + float(_los[i][0]) * _pps - o.x
			var von := Vector2(lx, FUSS_Y + FUSS_H - 2.0 - o.y)
			var nach := Vector2(ax, y)
			var n := int(von.distance_to(nach) / 4.0)
			for k in n:
				if k % 2 == 0:
					ci.draw_line(von.lerp(nach, float(k) / n), von.lerp(nach, float(k + 1) / n), Color(LICHT, 0.6), 1.0)
	if not plan.is_empty() and weg_laenge() <= 0.0:
		Stil.schreibe(ci, Vector2(BAND_X - o.x + 6.0, y0 + ANKUNFT_H / 2.0), tr("kein Weg zum Ziel – Ankunft unbekannt"), Stil.KLEIN, Stil.TEXT_BLASS)


func _male_pfeil(ci: CanvasItem, m: Vector2, hoch: bool, farbe: Color) -> void:
	var s := -1.0 if hoch else 1.0
	ci.draw_colored_polygon(PackedVector2Array([m + Vector2(-2.5, -1.5 * s), m + Vector2(2.5, -1.5 * s), m + Vector2(0, 2.0 * s)]), farbe)


func _male_knopf(ci: CanvasItem, k: Array, verschiebung: Vector2) -> void:
	var r: Rect2 = (k[0] as Rect2)
	r.position += verschiebung
	var text: String = k[2]
	var aktion: Callable = k[1]
	var an: bool = k[3]
	var aus: bool = k[4]
	var drueber := (k[0] as Rect2).has_point(_maus) and aktion.is_valid() and not aus
	if text.begins_with("#"):
		# Figur mit Anzahl
		var typ := text.substr(1)
		var n := (plan[gewaehlt]["typen"] as Array).count(typ)
		_male_figur(ci, typ, Vector2(r.position.x + 5.0, r.end.y + 1.0), 12.0)
		Stil.schreibe(ci, Vector2(r.position.x + 11.0, r.get_center().y), "×%d" % n, Stil.KLEIN, Stil.TEXT)
		return
	if not aktion.is_valid():
		Stil.schreibe(ci, Vector2(r.position.x, r.get_center().y), text, Stil.KLEIN, Stil.TEXT_BLASS)
		return
	Stil.holo_feld(ci, r, an or drueber, Stil.KUPFER, LICHT if an else Color(0, 0, 0, 0))
	var farbe := Stil.TEXT_BLASS.darkened(0.3) if aus else (Color.WHITE if an else Color("ffe2c8"))
	if text.begins_with("^"):
		var wahl := text.substr(1)
		var px := r.get_center().x if r.size.x < 14.0 else r.position.x + 5.0
		if wahl != "":
			_male_pfeil(ci, Vector2(px, r.get_center().y), wahl == "oben", farbe)
		else:
			ci.draw_rect(Rect2(Vector2(px - 1.5, r.get_center().y - 0.5), Vector2(3, 1)), farbe)
		if r.size.x >= 14.0:
			Stil.schreibe(ci, Vector2(r.position.x + 10.0, r.get_center().y), tr(AUSGANG[wahl]), Stil.KLEIN, farbe)
		return
	Stil.schreibe_mittig(ci, r.get_center(), text, Stil.KLEIN, farbe)


func _male_fenster(ci: Control) -> void:
	if gewaehlt < 0 or ci.size.x < 20.0:
		return
	var r := Rect2(Vector2(2, 2), ci.size - Vector2(4, 4))
	ci.draw_colored_polygon(Stil.holo_umriss(r, 10.0), Color(0.05, 0.025, 0.01, 0.75))
	Stil.holo_insel(ci, r, Time.get_ticks_msec() / 1000.0, 1.0, Stil.KUPFER, true)
	var tx := 8.0 + Stil.titel(ci, Vector2(8, 9), str(ci.get_meta("titel", "")), Stil.NORMAL, LICHT) + 7.0
	Stil.symbol(ci, "muenze", Vector2(tx + 3.0, 9), 1.0, Stil.GOLD)
	Stil.schreibe(ci, Vector2(tx + 9.0, 9), str(ci.get_meta("preis", "")), Stil.KLEIN, Stil.GOLD)
	for i in range(_kopf_n, _knoepfe.size()):
		_male_knopf(ci, _knoepfe[i], -ci.position)


func _male_konsole(ci: Control) -> void:
	var w := ci.size.x
	var h := ci.size.y
	var aussen := PackedVector2Array([Vector2(0, h), Vector2(14, 16), Vector2(36, 4), Vector2(w - 36, 4), Vector2(w - 14, 16), Vector2(w, h)])
	ci.draw_colored_polygon(aussen, Color(0.06, 0.03, 0.015, 0.9))
	var farben := PackedColorArray()
	for q: Vector2 in aussen:
		farben.append(Color(Stil.KUPFER.darkened(0.6), 0.5).lerp(Color(Stil.KUPFER.darkened(0.85), 0.6), q.y / h))
	ci.draw_polygon(aussen, farben)
	var kontur := aussen.duplicate()
	ci.draw_polyline(kontur, Color(Stil.KUPFER.lightened(0.3), 0.7), 1.0)
	ci.draw_rect(Rect2(Vector2(40, 2), Vector2(w - 80, 1)), LICHT)
	ci.draw_rect(Rect2(Vector2(44, 0), Vector2((w - 88) * 0.4, 1)), Color(LICHT, 0.5))
	var sy := 7.0
	while sy < h:
		ci.draw_rect(Rect2(Vector2(20, sy), Vector2(w - 40, 1)), Color(LICHT, 0.03))
		sy += 3.0
	# Monitor links: Budget
	var mon := Rect2(Vector2(13, 15), Vector2(28, 26))
	Stil.holo_feld(ci, mon, false, Stil.KUPFER, Color(Stil.KUPFER, 0.8))
	var schirm := mon.grow(-2.0)
	var rest := budget() - verbraucht()
	Stil.symbol(ci, "muenze", schirm.get_center() + Vector2(0, -5), 1.0, Stil.GOLD)
	Stil.schreibe_mittig(ci, schirm.get_center() + Vector2(0, 5), tr("frei") if ohne_budget else str(rest), Stil.KLEIN, Stil.GOLD if rest >= 0 else Stil.WARN)
	# Kacheln
	for i in Phantom.TYPEN.size():
		_male_kachel(ci, i)
	# Einheit, die an der Maus hängt, zeichnet die Wurzel


func _kachel_recht(i: int) -> Rect2:
	return Rect2(KONSOLE_R.position + Vector2(SCHULTER + i * (KACHEL_B + KACHEL_ABSTAND), 8.0), Vector2(KACHEL_B, 40.0))


func _male_kachel(ci: Control, i: int) -> void:
	var typ: String = Phantom.TYPEN[i]
	var r := _kachel_recht(i)
	r.position -= KONSOLE_R.position
	var drueber := (_kachel_recht(i) as Rect2).has_point(_maus) and _zieht_typ == ""
	var greift := _zieht_typ == typ
	var preis := Phantom.preis_im_lauf(typ, spiel.welle, _elite())
	var zahlbar := verbraucht() + preis <= budget()
	var ist_elite := typ == _elite_typ()
	var hoch := -3.0 if greift else (-1.0 if drueber else 0.0)
	var m := Vector2(r.get_center().x, r.position.y + 16.0 + hoch)
	var aussen := Stil.sechseck(m, 28.0, 32.0)
	ci.draw_colored_polygon(aussen, Color(0.08, 0.04, 0.02, 0.95))
	ci.draw_colored_polygon(Stil.sechseck(m, 25.0, 29.0), Color(Stil.KUPFER, 0.28 if greift else (0.2 if drueber else 0.1)))
	var rand := aussen.duplicate()
	rand.append(aussen[0])
	ci.draw_polyline(rand, LICHT if greift or drueber else (Color("ff8a3a") if ist_elite else Color(Stil.KUPFER, 0.75)), 2.0 if ist_elite else 1.0)
	_male_figur(ci, typ, m + Vector2(0, 10), 20.0, Color.WHITE if zahlbar else Color(0.5, 0.5, 0.55))
	if ist_elite:
		Stil.schreibe_mittig(ci, Vector2(m.x, r.position.y - 2.0 + hoch), tr("ELITE"), Stil.KLEIN, Color("ff8a3a"))
	Stil.schreibe(ci, Vector2(r.position.x + 1.0, r.position.y + 3.0 + hoch), str(i + 1), Stil.KLEIN, Stil.TEXT_BLASS)
	Stil.preisschild(ci, Vector2(m.x, r.position.y + 36.0), str(preis), Stil.GOLD if zahlbar else Stil.WARN)


## Breite, die eine Figur von `hoehe` auf dem Kärtchen braucht (dieselbe Rechnung wie _male_figur).
func _figur_breite(typ: String, hoehe: float) -> float:
	var z := float(Werte.grafik_daten(Werte.GEGNER[typ])["zelle"])
	var sk := Stil.skala()
	var bp := maxf(1.0, roundf(hoehe * sk / 30.0))   # gleicher Maßstab für alle Gegner (sonst wirkt der Hund riesig)
	return roundf(z * bp / sk * 0.62)


## Kleine Figur eines Gegnertyps (Standbild), Füße auf `fuss`, etwa `hoehe` UI-Pixel hoch – pixelgenau.
func _male_figur(ci: CanvasItem, typ: String, fuss: Vector2, hoehe: float, farbe: Color = Color.WHITE) -> void:
	if not _figuren.has(typ):
		var g := Werte.grafik_daten(Werte.GEGNER[typ])
		_figuren[typ] = {"tex": load(str(g["blatt"])), "zelle": float(g["zelle"]), "spiegeln": typ in ["sprenger", "enterer"]}
	var f: Dictionary = _figuren[typ]
	var z: float = f["zelle"]
	var sk := Stil.skala()
	var bp := maxf(1.0, roundf(hoehe * sk / 30.0))   # gleicher Maßstab für alle Gegner (sonst wirkt der Hund riesig)
	var g := Vector2(z, z) * bp / sk
	var o := ((fuss - Vector2(g.x / 2.0, g.y * 0.9)) * sk).round() / sk
	var ziel := Rect2(o, g)
	if f["spiegeln"]:
		ziel = Rect2(o, Vector2(-g.x, g.y))
	ci.draw_texture_rect_region(f["tex"], ziel, Rect2(0, 0, z, z), farbe)


func _draw() -> void:
	# Linie vom Fenster (links) zum gewählten Kärtchen – durch die Lücke über dem Band
	if gewaehlt >= 0 and gewaehlt < _rechtecke.size() and _fenster.visible:
		var kx := roundf((_rechtecke[gewaehlt] as Rect2).get_center().x)
		var unten := _fenster.position.y + _fenster.size.y
		var y := RAHMEN_R.position.y - 3.0
		var fx := clampf(kx, _fenster.position.x + 6.0, _fenster.position.x + _fenster.size.x - 6.0)
		draw_rect(Rect2(fx, unten - 1.0, 1.0, y - unten + 1.0), Color(LICHT, 0.8))
		draw_rect(Rect2(minf(fx, kx), y, absf(kx - fx) + 1.0, 1.0), Color(LICHT, 0.8))
		draw_rect(Rect2(kx, y, 1.0, 5.0), Color(LICHT, 0.8))
	# Einheit aus der Konsole hängt an der Maus
	if _zieht_typ != "":
		var r := Rect2(_maus - Vector2(10, 12), Vector2(20, 22))
		Stil.holo_pille(self, r, LICHT)
		_male_figur(self, _zieht_typ, Vector2(r.get_center().x, r.end.y - 2.0), 18.0)


# -------------------------------------------------------------- Maus und Tasten

func _sek_bei(x: float) -> float:
	return (x - BAND_X) / _pps


## "w" = Wurf-Spur, "l" = Spur zu Fuß, "" = daneben.
func _spur_bei(p: Vector2) -> String:
	if p.x < BAND_X - 10 or p.x > BAND_X + BAND_B + 10:
		return ""
	if p.y >= WURF_Y - 4 and p.y < FUSS_Y - 1:
		return "w"
	if p.y >= FUSS_Y - 1 and p.y <= ACHSE_Y + 4:
		return "l"
	return ""


func _karte_bei(p: Vector2) -> int:
	for i in range(plan.size() - 1, -1, -1):
		if (_rechtecke[i] as Rect2).grow(1.5).has_point(p):
			return i
	return -1


## Klick in eine der Flächen (Band, Konsole, Fenster). Position in Koordinaten der Wurzel.
func _flaeche_klick(f: Control, event: InputEvent) -> void:
	if not (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT):
		return
	var p: Vector2 = (event as InputEventMouseButton).position + f.position
	_maus = p
	f.accept_event()
	for k: Array in _knoepfe:
		if (k[0] as Rect2).has_point(p):
			if (k[1] as Callable).is_valid() and not k[4]:
				(k[1] as Callable).call()
			return
	if _draft_offen():
		for d: Array in _draft:
			if (d[0] as Rect2).has_point(p):
				_waehle_elite(str(d[1]))
				return
		if f == _konsole:
			spiel.melde(tr("Erst den Elite-Akt wählen (oder „Kein Elite-Akt“)."), 3.0)
		return
	if f == _konsole:
		for i in Phantom.TYPEN.size():
			if _kachel_recht(i).has_point(p):
				_greife_typ(Phantom.TYPEN[i])
		return
	if f != _band:
		return
	var treffer := _karte_bei(p)
	gewaehlt = treffer
	_zieht = treffer
	_zieh_bewegt = false
	if treffer >= 0:
		_zieh_dx = p.x - (_rechtecke[treffer] as Rect2).position.x
		_wunsch = _startzeiten()
		_pps_fest = _pps
	_neu()


## Eine Einheit in der Konsole wurde angefasst: Sie hängt an der Maus, bis die Taste losgelassen wird.
func _greife_typ(typ: String) -> void:
	if _draft_offen():
		spiel.melde(tr("Erst den Elite-Akt wählen (oder „Kein Elite-Akt“)."), 3.0)
		return
	_zieht_typ = typ
	_maus = get_local_mouse_position()
	_typ_start = _maus
	_pps_fest = _pps
	queue_redraw()


func _lass_typ_fallen() -> void:
	var typ := _zieht_typ
	_zieht_typ = ""
	_pps_fest = 0.0
	var karte := _karte_bei(_maus)
	var spur := _spur_bei(_maus)
	if karte >= 0:
		_fuege_hinzu(typ, karte)                       # auf ein Kärtchen: kommt in diesen Trupp
	elif spur != "":
		_neuer_trupp_bei(typ, _sek_bei(_maus.x), spur == "w")   # auf freie Fläche: neuer Trupp an dieser Stelle
	elif _maus.distance_to(_typ_start) < 6.0:
		_fuege_hinzu(typ)                              # nur geklickt: in den gewählten Trupp
	else:
		_neu()


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	if event is InputEventKey and event.pressed and not event.echo and spiel.phase == 0 and spiel._wurfziel_fuer.is_empty():
		var k: int = (event as InputEventKey).keycode
		if _draft_offen():
			return   # erst wählen
		if k >= KEY_1 and k <= KEY_9 and k - KEY_1 < Phantom.TYPEN.size():
			_fuege_hinzu(Phantom.TYPEN[k - KEY_1])     # Taste 1–9: Einheit in den gewählten Trupp
			get_viewport().set_input_as_handled()
		elif (k == KEY_DELETE or k == KEY_BACKSPACE) and gewaehlt >= 0:
			_loesche()
			get_viewport().set_input_as_handled()
		elif (k == KEY_LEFT or k == KEY_RIGHT) and gewaehlt >= 0:
			# Feinschritt mit den Pfeiltasten – halbe Sekunde Echtzeit, mit Umschalt zwei Sekunden
			var um := (2.0 if (event as InputEventKey).shift_pressed else RASTER) * (-1.0 if k == KEY_LEFT else 1.0)
			_schritt(um)
			get_viewport().set_input_as_handled()
		return
	if _zieht_typ != "":
		# die Einheit hängt an der Maus, auch über den Knöpfen
		if event is InputEventMouseMotion:
			_maus = get_local_mouse_position()
			queue_redraw()
		elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
			_maus = get_local_mouse_position()
			_lass_typ_fallen()
	elif _zieht >= 0:
		if event is InputEventMouseMotion:
			_maus = get_local_mouse_position()
			_ziehe_karte()
		elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
			_maus = get_local_mouse_position()
			_lass_karte_los()


## Das angefasste Kärtchen folgt der Maus auf der Zeitachse. Zu Fuß: die anderen behalten ihre Zeit, soweit Platz ist;
## wer überholt wird, tauscht den Platz. Wurf: seine Sekunde.
func _ziehe_karte() -> void:
	if _zieht < 0 or _zieht >= plan.size():
		return
	var sek := _raste(_sek_bei(_maus.x - _zieh_dx))
	if not _zieh_bewegt and absf(_maus.x - _zieh_dx - (_rechtecke[_zieht] as Rect2).position.x) < 2.0:
		return   # nur geklickt
	_zieh_bewegt = true
	if _ist_wurf(_zieht):
		plan[_zieht]["zeit"] = maxf(0.0, sek)
		_neu()
		return
	# Wunschzeiten gehören zu den Trupps, nicht zu den Plätzen: beim Umsortieren wandern sie mit
	var trupps: Array = plan.duplicate()
	var wunsch: Array = _wunsch.duplicate()
	wunsch[_zieht] = maxf(0.0, sek)
	var gezogen: Dictionary = plan[_zieht]
	_ordne_nach(wunsch, _zieht)
	var neu_wunsch: Array = []
	for t: Dictionary in plan:
		neu_wunsch.append(wunsch[trupps.find(t)])
	_wunsch = neu_wunsch
	_zieht = plan.find(gezogen)
	gewaehlt = _zieht
	_neu()


func _lass_karte_los() -> void:
	var i := _zieht
	_zieht = -1
	_pps_fest = 0.0
	if i >= 0 and i < plan.size() and _zieh_bewegt:
		var spur := _spur_bei(_maus)
		if spur != "" and (spur == "w") != _ist_wurf(i):
			gewaehlt = i
			_wechsle_weg(i, _sek_bei(_maus.x - _zieh_dx))   # auf die andere Spur gezogen
			return
	_neu()



## Marken auf der Karte: gewählte Landefelder der Würfe und – beim Wählen – die Wurfweite.
class Marken extends Node2D:
	var spiel: Node

	func _process(_delta: float) -> void:
		queue_redraw()

	func _draw() -> void:
		if spiel.phantom_modus != "angriff" or spiel.phase != 0:
			return
		var schrift := ThemeDB.fallback_font
		if not spiel._wurfziel_fuer.is_empty():
			for z: Vector2i in spiel.wurf_standorte():
				draw_arc(spiel.karte.mitte(z), float(Werte.WURF["weit"]) * Werte.ZELLE, 0.0, TAU, 64, Color("ef9f27"), 2.0)
		var plan: Array = spiel.phantom_partie.plaene.get(spiel.welle, [])
		var nummern := Laufband.wurf_nummern(plan)
		for i in plan.size():
			var t: Dictionary = plan[i]
			if t.get("weg", "l") != "w" or not t.has("ziel"):
				continue
			var nr: int = nummern[i]
			var m: Vector2 = spiel.karte.mitte(Vector2i(int(t["ziel"][0]), int(t["ziel"][1])))
			draw_arc(m, 22.0, 0.0, TAU, 32, Color("ef9f27"), 3.0)
			draw_line(m + Vector2(-8, 0), m + Vector2(8, 0), Color("ef9f27"), 2.0)
			draw_line(m + Vector2(0, -8), m + Vector2(0, 8), Color("ef9f27"), 2.0)
			draw_string(schrift, m + Vector2(14, -14), tr("W%d") % nr, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color("fac775"))


## Kriegsnebel für den Angreifer: Er sieht seine Zone, die Checkpoints und die Basis – und was seine Einheiten im
## Umkreis aufdecken. Einmal aufgedeckte Felder bleiben für dieses Phantom halb sichtbar.
class Nebel extends Node2D:
	var spiel: Node
	var gesehen := {}            # Feld -> true, sobald es einmal aufgedeckt war
	var sichtbar := {}           # Felder, die gerade eine Einheit sieht
	var frei_runde := -1         # in dieser Runde kein Nebel (Ersatz-Phantom übernimmt)

	func aktiv() -> bool:
		return spiel.phantom_modus == "angriff" and spiel.phase != 2 and spiel.welle != frei_runde

	func vergiss() -> void:
		gesehen.clear()
		sichtbar.clear()

	## Liegt das Feld für den Angreifer gerade offen (oder zumindest aufgeklärt)?
	func offen(z: Vector2i, auch_aufgeklaert: bool = true) -> bool:
		if not aktiv() or z.x < Werte.ZONE_SPALTEN or sichtbar.has(z):
			return true
		return auch_aufgeklaert and gesehen.has(z)

	func _process(_delta: float) -> void:
		sichtbar.clear()
		if aktiv():
			for g in spiel.gegner:
				if not is_instance_valid(g):
					continue
				var weit := maxf(Werte.NEBEL_SICHT, float(g.daten.get("reichweite", 0.0)) + 0.5)
				var mitte: Vector2i = spiel.karte.zelle_bei(g.position)
				var r := ceili(weit)
				for dy in range(-r, r + 1):
					for dx in range(-r, r + 1):
						var z := mitte + Vector2i(dx, dy)
						if spiel.karte.in_karte(z) and Vector2(dx, dy).length() <= weit:
							sichtbar[z] = true
							gesehen[z] = true
		# Truppen des Verteidigers sieht man nur, wo gerade eine eigene Einheit hinsieht (aufgeklärte Felder zeigen nur den Bau)
		for e in spiel.einheiten:
			if is_instance_valid(e):
				e.visible = offen(spiel.karte.zelle_bei(e.position), false) and not (e as Einheit).im_nest()   # Besatzung im MG-Nest bleibt unsichtbar
		queue_redraw()
	## Nebel (16.11. neu): echter Dunst statt Decke. Eine kleine Maske (ein Bildpunkt je Feld, weich gefiltert) sagt, wie
	## dicht er ist – ungesehen dicht, aufgeklärt (und Checkpoints, Basis) halb, sichtbar frei; ein Shader lässt darüber
	## Schwaden aus Rauschen treiben. Die Ränder laufen so von selbst weich aus.
	var _maske: Image
	var _maske_tex: ImageTexture
	var _mat: ShaderMaterial

	func _draw() -> void:
		if not aktiv():
			return
		if _mat == null:
			_richte_ein()
		var ziele: Array = (spiel.karte.checkpoints as Array).duplicate()
		ziele.append(Werte.BASIS_ZELLE)
		for y in Werte.ZEILEN:
			for x in Werte.SPALTEN:
				var z := Vector2i(x, y)
				var dichte := 0.0
				if x >= Werte.ZONE_SPALTEN and not sichtbar.has(z):
					dichte = 0.5 if gesehen.has(z) or ziele.has(z) else 1.0
				_maske.set_pixel(x + 1, y + 1, Color(dichte, 0, 0, 1))
		_maske_tex.update(_maske)
		# Die Maske hat einen Rand von einem Feld (wie das Nachbarfeld), damit der Nebel am Kartenrand nicht ausfranst
		for x in Werte.SPALTEN + 2:
			_maske.set_pixel(x, 0, _maske.get_pixel(clampi(x, 1, Werte.SPALTEN), 1))
			_maske.set_pixel(x, Werte.ZEILEN + 1, _maske.get_pixel(clampi(x, 1, Werte.SPALTEN), Werte.ZEILEN))
		for y in Werte.ZEILEN + 2:
			_maske.set_pixel(Werte.SPALTEN + 1, y, _maske.get_pixel(Werte.SPALTEN, y))
		_maske_tex.update(_maske)
		var zg := float(Werte.ZELLE)
		draw_texture_rect(_maske_tex, Rect2(Vector2(-zg, Werte.KARTE_OBEN - zg), Vector2(Werte.SPALTEN + 2, Werte.ZEILEN + 2) * zg), false)

	func _richte_ein() -> void:
		_maske = Image.create(Werte.SPALTEN + 2, Werte.ZEILEN + 2, false, Image.FORMAT_RGBA8)
		_maske_tex = ImageTexture.create_from_image(_maske)
		texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		var sh := Shader.new()
		sh.code = """
shader_type canvas_item;
// Wert-Rauschen mit mehreren Lagen (fbm): treibende Nebelschwaden
float h(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float rauschen(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(h(i), h(i + vec2(1.0, 0.0)), u.x), mix(h(i + vec2(0.0, 1.0)), h(i + vec2(1.0, 1.0)), u.x), u.y);
}
float fbm(vec2 p) {
	float s = 0.0;
	float a = 0.5;
	for (int i = 0; i < 4; i++) { s += a * rauschen(p); p *= 2.03; a *= 0.5; }
	return s;
}
void fragment() {
	float dichte = texture(TEXTURE, UV).r;
	dichte = smoothstep(0.05, 0.95, dichte);
	vec2 p = UV * vec2(22.0, 12.0);
	float n = fbm(p + vec2(TIME * 0.05, TIME * 0.02));
	float n2 = fbm(p * 1.7 - vec2(TIME * 0.03, -TIME * 0.04));
	float schwaden = mix(n, n2, 0.5);
	vec3 dunkel = vec3(0.13, 0.15, 0.20);
	vec3 hell = vec3(0.55, 0.60, 0.68);
	vec3 farbe = mix(dunkel, hell, smoothstep(0.25, 0.85, schwaden));
	float a = dichte * (0.80 + 0.20 * schwaden);
	if (dichte > 0.97) { a = max(a, 0.93); }   // tiefer Nebel verrät nichts
	COLOR = vec4(farbe, clamp(a, 0.0, 0.97));
}
"""
		_mat = ShaderMaterial.new()
		_mat.shader = sh
		material = _mat
