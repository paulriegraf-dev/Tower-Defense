class_name FigurIrrtuermer
extends FigurKit
## Irrtürmer als Figur im Normalmodus. Werte (Platzhalter): Werte.FIGUR_IRRTUERMER.
##   Normalwaffe Fingerpistole: lila Energietropfen mit Cyan-Kern.
##   [Q] Überladung: einen Turm in der Nähe anklicken – er feuert eine Zeit lang deutlich schneller.
##   [E] PliPlop rufen: der nächste PliPlop 3cK des Spielers (Turm auf einem Einzelwall) kommt; Klick auf eine erlaubte
##       Zelle stellt ihn dort ab (nach den Bauregeln des PliPlop: freies Feld ohne Nachbarwall – der Erdwall zieht mit –
##       oder ein einzelner Erdwall). Rechtsklick oder nochmal [E] bricht ab. Ohne PliPlop gesperrt.
##       er rollt über freie Felder hin (Turmfeuer.pp_rolle_los) und zieht erst bei Ankunft um.
##   [R] Großer Plop (einmal je Runde): alle PliPlops eine Zeit lang verwandelt – schneller, weiter, größer, leuchten
##       (Karte.plop_rest; turmfeuer.gd und turmbild.gd lesen ihn).

const TROPFEN := Color("856391")   # lila Energietropfen …
const KERN := Color("70d0da")      # … mit Cyan-Kern
const STAUB := Color("8a949f")
const FREUDE := Color("70d0da")

var ueber := {}                 # Q: Turm -> {"rest": Sekunden, "spruenge": noch so oft weiter}
var aus := {}                   # „Sicherung raus“: Turm -> so lange steht er still
var riese := Karte.KEINE        # „Riesenplop“: dieser eine PliPlop ist verwandelt
var reitet := Karte.KEINE       # „Huckepack“: auf diesem PliPlop sitzt er
var _reit_ziel := Karte.KEINE   # dorthin rollt er gerade
var _vorgabe: Gegner = null     # „Turmflüsterer“: Ziel des stärksten Turms …
var _vorgabe_zeit := -1.0       # … gerechnet zu dieser Spielzeit
var _zwillinge := {}            # „Plop-Armee“: PliPlop -> HeldZwilling
var pp_wahl := Karte.KEINE      # E: dieser PliPlop wartet auf seine Zelle
var _finger := false            # in der Überladung abwechselnd der zweite Finger


func weiter(delta: float) -> void:
	super.weiter(delta)
	_ueberladen(delta)
	_reiten()
	_zwillinge_weiter(delta)
	if karte.plop_rest > 0.0:
		karte.plop_rest = maxf(0.0, karte.plop_rest - delta)
	if pp_wahl != Karte.KEINE and not ist_pliplop(pp_wahl):
		pp_wahl = Karte.KEINE   # inzwischen zerstört oder abgerissen


## „Plop-Armee“: je PliPlop ein Zwilling. Zieht ein PliPlop um, kommt am neuen Platz ein neuer.
func _zwillinge_weiter(delta: float) -> void:
	var p := perk("plop_armee")
	for z: Vector2i in _zwillinge.keys():
		if p.is_empty() or not ist_pliplop(z):
			(_zwillinge[z] as Node).queue_free()
			_zwillinge.erase(z)
	if p.is_empty():
		return
	for z: Vector2i in pliplops():
		if not _zwillinge.has(z):
			_zwillinge[z] = HeldZwilling.neu(spiel, z, float(p["groesse"]))
		(_zwillinge[z] as HeldZwilling).weiter(delta, float(p["anteil"]))


func takt_faktor() -> float:
	return float(perk("zweihaender").get("mal", 1.0))


func steht_still() -> bool:
	return reitet != Karte.KEINE


## Faktor auf die Schussrate eines Turms (main.turm_takt über held_aura.gd).
func turm_takt(z: Vector2i) -> float:
	if aus.has(z):
		return 0.0001   # Sicherung raus: er steht
	return float(perk("sicherung_raus").get("mal", d["q"]["mal"])) if ueber.has(z) else 1.0


func _ueberladen(delta: float) -> void:
	for z: Vector2i in aus.keys():
		aus[z] = float(aus[z]) - delta
		if float(aus[z]) <= 0.0:
			aus.erase(z)
	for z: Vector2i in ueber.keys():
		var u: Dictionary = ueber[z]
		u["rest"] = float(u["rest"]) - delta
		if not _ist_turm(z):
			ueber.erase(z)
		elif float(u["rest"]) <= 0.0:
			ueber.erase(z)
			_ueberladung_endet(z, int(u["spruenge"]))


func _ueberladung_endet(z: Vector2i, spruenge: int) -> void:
	var raus := perk("sicherung_raus")
	if not raus.is_empty():
		aus[z] = float(raus["aus"])
		HeldFx.zeige(spiel, "einschlag", karte.mitte(z), Color("ffb37a"), 0.0, 1.6)
		Ton.am_ort(spiel, "irr_ueberladung", karte.mitte(z), "hit-boom")
		if spiel.im_kampf():
			_quelle_setzen("q")
			spiel.flaechenschaden(karte.mitte(z), float(raus["radius"]) * Werte.ZELLE, float(raus["schaden"]), Color("ffb37a"))
		return
	if spruenge <= 0:
		return
	var naechster := Karte.KEINE
	for t: Vector2i in karte.ausbau:   # Überspannung: weiter auf den nächsten Turm
		if t != z and _ist_turm(t) and not ueber.has(t) and karte.mitte(t).distance_to(karte.mitte(z)) <= float(perk("ueberspannung")["weite"]) * Werte.ZELLE \
				and (naechster == Karte.KEINE or karte.mitte(t).distance_to(karte.mitte(z)) < karte.mitte(naechster).distance_to(karte.mitte(z))):
			naechster = t
	if naechster != Karte.KEINE:
		ueber[naechster] = {"rest": float(d["q"]["sek"]), "spruenge": spruenge - 1}
		_blitz(karte.mitte(z), karte.mitte(naechster))


func _ist_turm(z: Vector2i) -> bool:
	return karte.ausbau.get(z, Karte.FREI) == Karte.TURM


func _blitz(von: Vector2, nach: Vector2) -> void:
	HeldFx.strahl(spiel, von + Vector2(0, -20), nach + Vector2(0, -20), 6.0, KERN, 0.3)
	HeldFx.zeige(spiel, "funken", nach, KERN, 0.0, 1.0, 14.0)


## „Turmflüsterer“: worauf der stärkste Turm der Aura gerade zielt (einmal je Simulationsschritt gerechnet).
func turm_vorgabe() -> Gegner:
	if _vorgabe_zeit != spiel._kampf_sek:
		_vorgabe_zeit = spiel._kampf_sek
		_vorgabe = null
		var staerkster := Karte.KEINE
		var wert := 0.0
		for z: Vector2i in karte.ausbau:
			if not karte.turm_aktiv(z) or not spiel.held_aura.wirkt(karte.mitte(z)):
				continue
			var kraft := float(karte.turm_wert(z, "schaden", 0.0)) / maxf(0.05, float(karte.turm_wert(z, "abklingzeit", 1.0)))
			if kraft > wert:
				wert = kraft
				staerkster = z
		if staerkster != Karte.KEINE:
			_vorgabe = spiel.gegner_in_reichweite(karte.mitte(staerkster) + Vector2(0, -14), float(karte.turm_wert(staerkster, "reichweite")) * Werte.ZELLE, false, staerkster)
	return _vorgabe if is_instance_valid(_vorgabe) and not _vorgabe._tot else null


## „Huckepack“: Er sitzt auf dem PliPlop, fährt beim Rollen mit und schießt von oben.
func _reiten() -> void:
	if reitet == Karte.KEINE:
		return
	var tf: Turmfeuer = spiel.turmfeuer
	if not tf.pp_rollt.has(reitet) and _reit_ziel != Karte.KEINE:
		reitet = _reit_ziel if ist_pliplop(_reit_ziel) else reitet
		_reit_ziel = Karte.KEINE
	if not ist_pliplop(reitet):
		befehl()   # der PliPlop ist weg
		return
	var ort: Vector2 = tf.pp_roll_punkt(reitet)[0]
	k.position = (ort if ort != Vector2.INF else karte.mitte(reitet)) + Vector2(0, 2)
	k.anker = k.position
	k.luft = true
	k._sprite.hoehe = 44.0


## Neuer Laufbefehl: absteigen.
func befehl() -> void:
	if reitet == Karte.KEINE:
		return
	reitet = Karte.KEINE
	_reit_ziel = Karte.KEINE
	k.luft = false
	k._sprite.hoehe = 0.0
	k.position = freies_feld(k.position)
	k.anker = k.position


func weite_plus() -> float:
	return float(perk("huckepack")["reichweite"]) if reitet != Karte.KEINE else 0.0


func schuss(ziel: Gegner) -> void:
	var von := muendung()
	if hat("zweihaender"):
		_finger = not _finger
		if _finger:
			von += Vector2(-2.0 * float(d["muendung"].x) * (-1.0 if k._sprite.flip_h else 1.0), 0)   # zweiter Finger: andere Hand
	Ton.am_ort(spiel, "irr_fingerpistole", k.position, "tc-pistol")   # eigene Klänge statt tc-* (wie im Brakk-Modus)
	var dauer := 0.08 + von.distance_to(ziel.position) / 1800.0
	spiel.effekte.leuchtschuss(von, 0.0, ziel.position + Vector2(0, -10), 0.0, TROPFEN, dauer, 7.0)
	spiel.effekte.leuchtschuss(von, 0.0, ziel.position + Vector2(0, -10), 0.0, KERN, dauer, 3.0)
	ziel.nimm_schaden(float(d["schaden"]))
	if hat("rueckkopplung"):
		var naechster := Karte.KEINE
		for z: Vector2i in karte.ausbau:
			if karte.turm_aktiv(z) and spiel.held_aura.wirkt(karte.mitte(z)) and (naechster == Karte.KEINE or karte.mitte(z).distance_to(k.position) < karte.mitte(naechster).distance_to(k.position)):
				naechster = z
		if naechster != Karte.KEINE and spiel.turmfeuer.abkling.has(naechster):
			spiel.turmfeuer.abkling[naechster] = maxf(0.0, float(spiel.turmfeuer.abkling[naechster]) - float(perk("rueckkopplung")["sek"]))
			spiel.effekte.leuchtschuss(ziel.position + Vector2(0, -10), 0.0, karte.mitte(naechster) + Vector2(0, -20), 0.0, KERN, 0.2, 2.0)


func braucht_ziel(t: String) -> Dictionary:
	return {"art": "turm", "weite": float(d["q"]["weite"])} if t == "q" else {}


func grund(t: String) -> String:
	match t:
		"q":
			if not spiel.im_kampf():
				return tr("Erst in der Welle.")
			if q_rest > 0.0:
				return tr("Überladung wieder in %d s.") % ceili(q_rest)
		"e":
			if pp_wahl == Karte.KEINE:
				if pliplops().is_empty():
					return tr("Erst einen PliPlop bauen.")
				if e_rest > 0.0:
					return tr("PliPlop rufen wieder in %d s.") % ceili(e_rest)
				if naechster_pliplop() == Karte.KEINE:
					return tr("Der PliPlop rollt schon.")
		"r":
			if r_genutzt:
				return tr("Den Großen Plop gibt es einmal je Runde.")
			if pliplops().is_empty():
				return tr("Erst einen PliPlop bauen.")
			if not spiel.im_kampf():
				return tr("Erst in der Welle.")
	return ""


func wirke(t: String, punkt: Vector2) -> String:
	match t:
		"q":
			var z := karte.haupt(karte.zelle_bei(punkt))
			if not _ist_turm(z):
				return tr("Überladung: einen Turm anklicken.")
			if k.position.distance_to(karte.mitte(z)) > float(d["q"]["weite"]) * Werte.ZELLE:
				return tr("Der Turm steht zu weit weg.")
			var q: Dictionary = d["q"]
			q_rest = float(q["abkling"])
			ueber[z] = {"rest": float(q["sek"]), "spruenge": int(perk("ueberspannung").get("spruenge", 0))}
			k._sprite.flip_h = karte.mitte(z).x < k.position.x
			_blitz(muendung(), karte.mitte(z))
			if hat("ueberlast"):
				for t2: Vector2i in karte.ausbau:
					if t2 != z and _ist_turm(t2) and spiel.held_aura.wirkt(karte.mitte(t2)):
						ueber[t2] = {"rest": float(q["sek"]), "spruenge": 0}
						_blitz(muendung(), karte.mitte(t2))
			k._sprite.einmal(Figur.Q, float(d["faehigkeit_sek"][0]))
			Ton.am_ort(spiel, "irr_ueberladung", k.position, "tc-arc")
			notiere(t, punkt)
			return tr("Überladung: Der Turm feuert %d s lang schneller.") % int(q["sek"])
		"e":
			if pp_wahl != Karte.KEINE:
				pp_wahl = Karte.KEINE
				return tr("PliPlop bleibt stehen.")
			pp_wahl = naechster_pliplop()
			k._sprite.einmal(Figur.E, float(d["faehigkeit_sek"][1]))
			return tr("PliPlop kommt: Klick auf ein freies Feld oder einen einzelnen Erdwall. Rechtsklick bricht ab.")
		"r":
			if hat("riesenplop") and naechster_pliplop() == Karte.KEINE:
				return tr("PliPlop rollt noch.")
			r_genutzt = true
			riese = naechster_pliplop() if hat("riesenplop") else Karte.KEINE
			karte.plop_rest = float(d["r"]["sek"])
			k._sprite.einmal(Figur.R, float(d["faehigkeit_sek"][2]))
			Ton.am_ort(spiel, "irr_grosser_plop", k.position, "tc-arc")
			for z in pliplops():
				if not spiel.held_aura.plop(z):
					continue
				spiel.effekte.welle(karte.mitte(z), Werte.ZELLE * 0.8, FREUDE, "staub", 0.5)
			notiere(t, punkt)
			if riese != Karte.KEINE:
				return tr("Riesenplop: %d s lang trifft ein PliPlop ganze 3 × 3 Felder.") % int(d["r"]["sek"])
			return tr("Großer Plop: %d s lang alle PliPlops verwandelt.") % int(d["r"]["sek"])
	return ""


func wartet_auf_klick() -> bool:
	return pp_wahl != Karte.KEINE


## Klick, während der PliPlop wartet: abstellen (KEINE = abbrechen).
func klick(z: Vector2i) -> String:
	if z == Karte.KEINE:
		pp_wahl = Karte.KEINE
		return tr("PliPlop bleibt stehen.")
	var alt := pp_wahl
	var grund := pp_grund(alt, z)
	if grund != "":
		return grund
	if not schicke(alt, z):   # rollt hin, schießt unterwegs nicht
		return tr("Der PliPlop rollt schon.")
	pp_wahl = Karte.KEINE
	spiel._notiere({"a": "figur", "taste": "pp", "x": z.x, "y": z.y, "vx": alt.x, "vy": alt.y})
	return tr("PliPlop fliegt los.") if hat("schleuderplop") else tr("PliPlop rollt los.")


## PliPlop losschicken (auch beim Nachspielen): rollen, mit „Schleuderplop“ fliegen, mit „Huckepack“ aufsteigen.
func schicke(alt: Vector2i, z: Vector2i) -> bool:
	var flug := perk("schleuderplop")
	if not spiel.turmfeuer.pp_rolle_los(alt, z, float(flug.get("flug", 0.0))):
		return false
	if spiel.im_kampf():   # in der Bauphase stellt er frei um: dort liefe die Pause nicht ab
		e_rest = float(d["e"]["abkling"])
	if not k.gefallen and hat("huckepack"):
		k.befehl_ende()
		reitet = alt
		_reit_ziel = z
	return true


## Der geschleuderte PliPlop landet (turmfeuer.gd).
func pp_gelandet(z: Vector2i) -> void:
	var p := perk("schleuderplop")
	if p.is_empty():
		return
	HeldFx.zeige(spiel, "einschlag", karte.mitte(z), KERN, 0.0, 1.5)
	Ton.am_ort(spiel, "irr_grosser_plop", karte.mitte(z), "hit-boom")
	if spiel.im_kampf():
		_quelle_setzen("e")
		spiel.flaechenschaden(karte.mitte(z), float(p["radius"]) * Werte.ZELLE, float(p["schaden"]), KERN)


static func ist_pliplop_auf(km: Karte, z: Vector2i) -> bool:
	return km.ausbau.get(z, Karte.FREI) == Karte.TURM and str(km.turm_art.get(z, "")) == "pliplop"


func ist_pliplop(z: Vector2i) -> bool:
	return ist_pliplop_auf(karte, z)


func pliplops() -> Array[Vector2i]:
	var aus: Array[Vector2i] = []
	for z: Vector2i in karte.ausbau:
		if ist_pliplop(z):
			aus.append(z)
	return aus


func naechster_pliplop() -> Vector2i:
	var beste := Karte.KEINE
	for z in pliplops():
		if spiel.turmfeuer != null and spiel.turmfeuer.pp_rollt.has(z):
			continue   # rollt schon – den nächsten nehmen
		if beste == Karte.KEINE or k.position.distance_to(karte.mitte(z)) < k.position.distance_to(karte.mitte(beste)):
			beste = z
	return beste


## Warum der PliPlop von `alt` nicht nach `z` darf ("" = darf). Bauregeln des PliPlop (main.wunsch_hindernis) ohne
## Preis und Bauphase: freies bebaubares Feld ohne Nachbarwall oder einzelner, nicht ausgebauter Erdwall. Der alte
## Erdwall zählt nicht als Nachbar (er zieht mit bzw. steht leer).
static func pp_grund_auf(km: Karte, alt: Vector2i, z: Vector2i) -> String:
	if not km.in_karte(z) or z.x < Werte.ZONE_SPALTEN:
		return tr_s("Dort kann der PliPlop nicht stehen.")
	if z == alt:
		return tr_s("Da steht er schon.")
	var nachbarn := 0
	for r in Karte.NACHBARN:
		if z + r != alt and km.inhalt(z + r) == Karte.WALL:
			nachbarn += 1
	if km.inhalt(z) == Karte.FREI:
		if not km.ist_bebaubar(z) or km.boden.get(z, "") == "ruine":
			return tr_s("Dort kann der PliPlop nicht stehen.")
	elif km.inhalt(z) != Karte.WALL or km.ausbau.has(z) or km.stuetze_von.has(z):
		return tr_s("PliPlop: auf ein freies Feld oder einen einzelnen Erdwall klicken.")
	if nachbarn > 0:
		return tr_s("PliPlop steht allein: Hier grenzt ein Erdwall an.")
	return ""


func pp_grund(alt: Vector2i, z: Vector2i) -> String:
	return pp_grund_auf(karte, alt, z)


static func tr_s(text: String) -> String:
	return TranslationServer.translate(text)


## PliPlop von `alt` nach `neu` sofort setzen (ohne Rollen; Tests, Nachspielen). 8.12. (F2): die Daten zieht
## Turmfeuer.pp_umsetzen um.
func stelle_pliplop(alt: Vector2i, neu: Vector2i) -> bool:
	return spiel.turmfeuer.pp_umsetzen(alt, neu)


func tod_bild() -> void:
	HeldFx.zeige(spiel, "funken", k.position, KERN, 0.0, 1.4, 12.0)


func faellt() -> void:
	super.faellt()
	befehl()
	pp_wahl = Karte.KEINE


func neue_runde() -> void:
	super.neue_runde()
	ueber.clear()
	aus.clear()
	pp_wahl = Karte.KEINE
	karte.plop_rest = 0.0
	riese = Karte.KEINE


func steuer_text() -> String:
	return tr("Klick = hinlaufen, halten = führen · [Q] Turm überladen · [E] PliPlop rufen · [R] Großer Plop (einmal je Runde) · [C] zu ihm springen")


func zeichne(ci: CanvasItem) -> void:
	var puls := 0.6 + 0.4 * sin(Time.get_ticks_msec() / 110.0)
	for z: Vector2i in ueber:   # überladener Turm: Ring, der mit der Restzeit kürzer wird
		var m := karte.mitte(z) - k.position
		var anteil := clampf(float(ueber[z]["rest"]) / float(d["q"]["sek"]), 0.0, 1.0)
		ci.draw_arc(m, Werte.ZELLE * 0.62, -PI / 2.0, -PI / 2.0 + TAU * anteil, 32, Color(KERN, 0.6 + 0.4 * puls), 4.0)
	for z: Vector2i in aus:
		ci.draw_arc(karte.mitte(z) - k.position, Werte.ZELLE * 0.55, 0.0, TAU, 24, Color(Color("ff6a3a"), 0.7), 3.0)
	if karte.plop_rest > 0.0:
		for z in pliplops():
			if not spiel.held_aura.plop(z):
				continue
			var p := karte.mitte(z) - k.position + Vector2(0, -16)
			ci.draw_circle(p, Werte.ZELLE * 0.5, Color(FREUDE, 0.12 * puls))
			ci.draw_arc(p, Werte.ZELLE * (0.45 + 0.08 * puls), 0.0, TAU, 24, Color(FREUDE, 0.6 * puls), 2.0)
