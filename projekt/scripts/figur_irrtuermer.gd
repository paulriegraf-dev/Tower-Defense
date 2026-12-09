class_name FigurIrrtuermer
extends FigurKit
## 7.12. (Paul 7.12., Block F1): Irrtürmer als Figur im Normalmodus. Werte (Platzhalter): Werte.FIGUR_IRRTUERMER.
##   Normalwaffe Fingerpistole: lila Energietropfen mit Cyan-Kern.
##   [Q] Überladung: kurz aufladen (steht still, schießt nicht), danach eine Zeit lang doppelte Schussrate.
##   [E] PliPlop rufen: der nächste PliPlop 3cK des Spielers (Turm auf einem Einzelwall) kommt; Klick auf eine erlaubte
##       Zelle stellt ihn dort ab (nach den Bauregeln des PliPlop: freies Feld ohne Nachbarwall – der Erdwall zieht mit –
##       oder ein einzelner Erdwall). Rechtsklick oder nochmal [E] bricht ab. Ohne PliPlop gesperrt.
##       8.12. (F2): er rollt über freie Felder hin (Turmfeuer.pp_rolle_los) und zieht erst bei Ankunft um.
##   [R] Großer Plop (einmal je Runde): alle PliPlops eine Zeit lang verwandelt – schneller, weiter, größer, leuchten
##       (Karte.plop_rest; turmfeuer.gd und turmbild.gd lesen ihn).

const TROPFEN := Color("856391")   # lila Energietropfen …
const KERN := Color("70d0da")      # … mit Cyan-Kern
const STAUB := Color("8a949f")
const FREUDE := Color("70d0da")

var laden_rest := 0.0           # Q: lädt noch auf (steht still)
var ueber_rest := 0.0           # Q: doppelte Schussrate noch so lange
var pp_wahl := Karte.KEINE      # E: dieser PliPlop wartet auf seine Zelle
var _finger := false            # in der Überladung abwechselnd der zweite Finger


func weiter(delta: float) -> void:
	super.weiter(delta)
	if laden_rest > 0.0:
		laden_rest -= delta
		if laden_rest <= 0.0:
			ueber_rest = float(d["q"]["sek"])
	elif ueber_rest > 0.0:
		ueber_rest = maxf(0.0, ueber_rest - delta)
	if karte.plop_rest > 0.0:
		karte.plop_rest = maxf(0.0, karte.plop_rest - delta)
	if pp_wahl != Karte.KEINE and not ist_pliplop(pp_wahl):
		pp_wahl = Karte.KEINE   # inzwischen zerstört oder abgerissen


func takt_faktor() -> float:
	return float(d["q"]["mal"]) if ueber_rest > 0.0 else 1.0


func waffe_frei() -> bool:
	return laden_rest <= 0.0


func steht_still() -> bool:
	return laden_rest > 0.0


func schuss(ziel: Gegner) -> void:
	var von := muendung()
	if ueber_rest > 0.0:
		_finger = not _finger
		if _finger:
			von += Vector2(-2.0 * float(d["muendung"].x) * (-1.0 if k._sprite.flip_h else 1.0), 0)   # zweiter Finger: andere Hand
	Ton.am_ort(spiel, "irr_fingerpistole", k.position, "tc-pistol")   # 9.12.: eigene Klänge statt tc-* (wie im Brakk-Modus)
	var dauer := 0.08 + von.distance_to(ziel.position) / 1800.0
	spiel.effekte.leuchtschuss(von, 0.0, ziel.position + Vector2(0, -10), 0.0, TROPFEN, dauer, 7.0)
	spiel.effekte.leuchtschuss(von, 0.0, ziel.position + Vector2(0, -10), 0.0, KERN, dauer, 3.0)
	ziel.nimm_schaden(float(d["schaden"]))


func taste(t: String, punkt: Vector2) -> String:
	if k.gefallen:
		return ""
	match t:
		"q":
			if q_rest > 0.0:
				return tr("Überladung wieder in %d s.") % ceili(q_rest)
			var q: Dictionary = d["q"]
			q_rest = float(q["abkling"])
			laden_rest = float(q["laden"])
			ueber_rest = 0.0
			k._sprite.einmal(Figur.Q, float(d["faehigkeit_sek"][0]))
			Ton.am_ort(spiel, "irr_ueberladung", k.position, "tc-arc")
			notiere(t, punkt)
			return tr("Überladung: %d s doppelte Schussrate.") % int(q["sek"])
		"e":
			if pp_wahl != Karte.KEINE:
				pp_wahl = Karte.KEINE
				return tr("PliPlop bleibt stehen.")
			if e_rest > 0.0:
				return tr("PliPlop rufen wieder in %d s.") % ceili(e_rest)
			var pp := naechster_pliplop()
			if pp == Karte.KEINE:
				return tr("Erst einen PliPlop bauen.")
			pp_wahl = pp
			k._sprite.einmal(Figur.E, float(d["faehigkeit_sek"][1]))
			return tr("PliPlop kommt: Klick auf ein freies Feld oder einen einzelnen Erdwall. Rechtsklick bricht ab.")
		"r":
			if r_genutzt:
				return tr("Den Großen Plop gibt es einmal je Runde.")
			r_genutzt = true
			karte.plop_rest = float(d["r"]["sek"])
			k._sprite.einmal(Figur.R, float(d["faehigkeit_sek"][2]))
			Ton.am_ort(spiel, "irr_grosser_plop", k.position, "tc-arc")
			for z in pliplops():
				spiel.effekte.welle(karte.mitte(z), Werte.ZELLE * 0.8, FREUDE, "staub", 0.5)
			notiere(t, punkt)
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
	if not spiel.turmfeuer.pp_rolle_los(alt, z):   # 8.12. (F2): rollt hin, schießt unterwegs nicht
		return tr("Der PliPlop rollt schon.")
	pp_wahl = Karte.KEINE
	e_rest = float(d["e"]["abkling"])
	spiel._notiere({"a": "figur", "taste": "pp", "x": z.x, "y": z.y, "vx": alt.x, "vy": alt.y})
	return tr("PliPlop rollt los.")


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
			continue   # 8.12. (F2): rollt schon – den nächsten nehmen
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


func faellt() -> void:
	laden_rest = 0.0
	pp_wahl = Karte.KEINE


func neue_runde() -> void:
	super.neue_runde()
	laden_rest = 0.0
	ueber_rest = 0.0
	pp_wahl = Karte.KEINE
	karte.plop_rest = 0.0


func steuer_text() -> String:
	return tr("Irrtürmer gesteuert: [WASD] bewegen · [Q] Überladung · [E] PliPlop rufen · [R] Großer Plop (einmal je Runde). [Esc]: er handelt wieder selbst.")


func zeichne(ci: CanvasItem) -> void:
	var puls := 0.6 + 0.4 * sin(Time.get_ticks_msec() / 110.0)
	if laden_rest > 0.0 or ueber_rest > 0.0:
		ci.draw_arc(Vector2(0, -20), 10.0 + 3.0 * puls, 0.0, TAU, 16, Color(KERN, 0.5 * puls), 2.0)
	if pp_wahl != Karte.KEINE:
		var p := karte.mitte(pp_wahl) - k.position
		ci.draw_arc(p, Werte.ZELLE * 0.55, 0.0, TAU, 24, Color(Color("f0c040"), puls), 2.0)   # Signal-Gelb: Interaktion
	if karte.plop_rest > 0.0:
		for z in pliplops():
			var p := karte.mitte(z) - k.position + Vector2(0, -16)
			ci.draw_circle(p, Werte.ZELLE * 0.5, Color(FREUDE, 0.12 * puls))
			ci.draw_arc(p, Werte.ZELLE * (0.45 + 0.08 * puls), 0.0, TAU, 24, Color(FREUDE, 0.6 * puls), 2.0)
