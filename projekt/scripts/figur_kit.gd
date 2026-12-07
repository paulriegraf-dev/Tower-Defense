class_name FigurKit
extends RefCounted
## 7.12. (Paul 7.12., Block F1): Fähigkeiten einer Figur auf Slot [8] außer Brakk (Normalmodus, Sandbox, Phantom-
## Verteidigung). Der Kommandant bleibt die Basis (Steuern, Posten, Zurückkehren, Fallen und Aufstehen); er fragt das Kit
## nach der Normalwaffe und nach Q/E/R. Brakk hat kein Kit – bei ihm läuft alles wie bisher.
## Kits: FigurSonde (scripts/figur_sonde.gd), FigurIrrtuermer (scripts/figur_irrtuermer.gd). Werte: Werte.FIGUREN.
## Läuft im festen Simulationsschritt des Kommandanten (Werte.sim_schritt) – Replay und Phantome sehen dasselbe.
## Jede ausgelöste Fähigkeit steht im Partieprotokoll: {"a": "figur", "taste": "q"/"e"/"r", "x", "y", "px", "py"}
## (Zelle und Punkt), das Abstellen des PliPlop als {"a": "figur", "taste": "pp", "x", "y", "vx", "vy"}.

var k: Kommandant
var spiel: Node
var karte: Karte
var d: Dictionary
var q_rest := 0.0              # Abklingzeit Q (Sekunden)
var e_rest := 0.0              # Abklingzeit E
var r_genutzt := false         # R einmal je Runde
var _abkling := 0.0            # bis zum nächsten Schuss der Normalwaffe
var quelle := ""               # Schadensquelle in der Schadensliste ("figur:<id>")


func _init(p_k: Kommandant, id: String) -> void:
	k = p_k
	spiel = k.spiel
	karte = k.karte
	d = k.daten
	quelle = "figur:" + id


## Jeder Simulationsschritt (auch in der Bauphase).
func weiter(delta: float) -> void:
	q_rest = maxf(0.0, q_rest - delta)
	e_rest = maxf(0.0, e_rest - delta)
	_abkling -= delta * takt_faktor()


## Normalwaffe: im Kampf auf den vordersten Gegner in Reichweite, ein Schuss je Abklingzeit.
func feuern(_delta: float) -> void:
	if _abkling > 0.0 or not waffe_frei() or spiel.im_rauch(k.position):
		return
	var ziel := _ziel(k.reichweite_jetzt() * Werte.ZELLE)
	if ziel == null:
		_abkling = 0.0
		return
	_abkling = float(d["abklingzeit"])
	k._sprite.flip_h = ziel.position.x < k.position.x
	if not k._sprite._reihe in [Figur.ANGRIFF, Figur.Q, Figur.E, Figur.R] or k._sprite._angriff_sek <= 0.0:
		if k._sprite._halte < 0:
			k._sprite.angriff(float(d["angriff_dauer"]))
	_quelle_setzen()
	schuss(ziel)


## Vordersten Gegner in Reichweite (in der Luft über Wälle hinweg).
func _ziel(weite: float) -> Gegner:
	return spiel.gegner_in_reichweite(k.position, weite, not k.luft, Karte.KEINE, "erste", false)


func _quelle_setzen() -> void:
	spiel.schadensquelle = quelle
	spiel.schuetze = null
	spiel.schuss_herkunft = k.position


## Mündung in Weltkoordinaten (Blick nach rechts, links gespiegelt), mit Schwebehöhe.
func muendung() -> Vector2:
	var m: Vector2 = d["muendung"]
	if k._sprite.flip_h:
		m.x = -m.x
	return k.position + m - Vector2(0, k._sprite.hoehe)


# ------------------------------------------------------------ für die Kits

func schuss(_ziel_g: Gegner) -> void:
	pass


func takt_faktor() -> float:
	return 1.0


func waffe_frei() -> bool:
	return true


func steht_still() -> bool:
	return false


func wartet_auf_klick() -> bool:
	return false


func klick(_z: Vector2i) -> String:
	return ""


## Q/E/R ("q", "e", "r") auf `punkt` (Maus bzw. Blickpunkt am Handy). Rückgabe: Meldung ("" = keine).
func taste(_t: String, _punkt: Vector2) -> String:
	return ""


func faellt() -> void:
	pass


func neue_runde() -> void:
	q_rest = 0.0
	e_rest = 0.0
	r_genutzt = false


## Text beim Anklicken bzw. beim Kauf.
func steuer_text() -> String:
	return ""


## Zusätzliches Bild am Kommandanten (lokale Koordinaten).
func zeichne(_ci: CanvasItem) -> void:
	pass


## Fähigkeitsanzeige: [Taste, Rest-Text ("" = bereit)].
func anzeige() -> Array:
	return [["Q", _sek(q_rest)], ["E", _sek(e_rest)], ["R", tr("nächste Runde") if r_genutzt else ""]]


func _sek(s: float) -> String:
	return "" if s <= 0.0 else "%d" % ceili(s)


## Fähigkeit ins Partieprotokoll (Phantome, Replay).
func notiere(t: String, punkt: Vector2) -> void:
	var z := karte.zelle_bei(punkt)
	spiel._notiere({"a": "figur", "taste": t, "x": z.x, "y": z.y, "px": snappedf(punkt.x, 0.1), "py": snappedf(punkt.y, 0.1)})


## Gegner, die einen Rückstoß bekommen dürfen (keine Großen wie Belagerungsturm und Schwarmgeist, keine Eliten/Bosse).
static func stossbar(g: Gegner) -> bool:
	return not BrakkFortschritt.gross(g) and not g.elite


## Gegner von `von` wegstoßen, höchstens bis vor ein Hindernis (wie die Schockwelle des PliPlop).
func stosse(g: Gegner, von: Vector2, weite: float) -> void:
	var richtung := (g.position - von).normalized()
	if richtung == Vector2.ZERO:
		richtung = Vector2.RIGHT
	var ziel := g.position
	var s := 0.0
	while s < weite:
		s = minf(weite, s + 4.0)
		var neu := g.position + richtung * s
		if not karte.ist_begehbar(karte.zelle_bei(neu)):
			break
		ziel = neu
	if ziel != g.position:
		g.position = ziel
		g.plane_neu()


## Nächstes begehbare Feld (Mitte) bei `p`; das Feld selbst, wenn es begehbar ist.
func freies_feld(p: Vector2) -> Vector2:
	var z0 := karte.zelle_bei(p)
	if karte.in_karte(z0) and karte.ist_begehbar(z0):
		return p
	for r in range(1, 6):
		var beste := Vector2.INF
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				var z := z0 + Vector2i(dx, dy)
				if karte.in_karte(z) and karte.ist_begehbar(z) and p.distance_to(karte.mitte(z)) < p.distance_to(beste):
					beste = karte.mitte(z)
		if beste != Vector2.INF:
			return beste
	return p
