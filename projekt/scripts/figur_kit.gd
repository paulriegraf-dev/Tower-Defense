class_name FigurKit
extends RefCounted
## Fähigkeiten einer Figur auf Slot [8] (Normalmodus, Sandbox, Phantom-
## Verteidigung). Der Kommandant bleibt die Basis (Laufbefehl, Posten, Zurückkehren, Fallen und Aufstehen); er fragt das
## Kit nach der Normalwaffe und nach Q/E/R. Im Brakk-Modus hat Brakk kein Kit – dort läuft alles über die Ego-Sicht.
## Kits: FigurBrakk, FigurSonde, FigurIrrtuermer, FigurPaul (scripts/figur_*.gd). Werte: Werte.FIGUR_*, HELD_*.
## Ein Kit füllt: grund(t) = warum gerade nicht, wirke(t, punkt) = auslösen, braucht_ziel(t) = Zielmodus der Steuerung.
## Läuft im festen Simulationsschritt des Kommandanten (Werte.sim_schritt) – Replay und Phantome sehen dasselbe.
## Jede ausgelöste Fähigkeit steht im Partieprotokoll: {"a": "figur", "taste": "q"/"e"/"r", "x", "y", "px", "py"}
## (Zelle und Punkt), das Abstellen des PliPlop als {"a": "figur", "taste": "pp", "x", "y", "vx", "vy"}.

var k: Kommandant
var spiel: Node
var karte: Karte
var d: Dictionary
var q_rest := 0.0              # Abklingzeit Q (Sekunden)
var e_rest := 0.0              # Abklingzeit E
const STOSS_SEK := 0.12
var _stoesse: Array = []      # laufende Rückstöße: [Bild, Ruheversatz, Rest, Richtung]
var r_genutzt := false         # R einmal je Runde
var _abkling := 0.0            # bis zum nächsten Schuss der Normalwaffe
var _schuss_in := -1.0         # Normalschuss angelegt: fällt in so vielen Sekunden (Antizipation), -1 = keiner
var _schuss_ziel: Gegner = null
var teil := "n"                # welcher Teil zuletzt Schaden gemacht hat (_quelle_setzen)
var quelle := ""               # Schadensquelle in der Schadensliste ("figur:<id>")


func _init(p_k: Kommandant, id: String) -> void:
	k = p_k
	spiel = k.spiel
	karte = k.karte
	d = k.daten
	quelle = "figur:" + id
	HeldFx.vorladen()


## Jeder Simulationsschritt (auch in der Bauphase).
func weiter(delta: float) -> void:
	if spiel.im_kampf():   # Pausen laufen nur in der Welle; der Stand vom Rundenende gilt weiter
		q_rest = maxf(0.0, q_rest - delta)
		e_rest = maxf(0.0, e_rest - delta)
	_abkling -= delta * takt_faktor()
	_stoesse_weiter(delta)
	if _schuss_in >= 0.0:
		_schuss_in -= delta
		if _schuss_in < 0.0:
			_abdruecken()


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
			k._sprite.angriff(float(d["angriff_dauer"]) / takt_faktor())
	_schuss_ziel = ziel
	_schuss_in = -1.0
	var bilder: Array = d.get("schuss_bilder", [0])   # im Bild mit dem Mündungsfeuer fällt der Schuss
	var verzug := float(d["angriff_dauer"]) * float(bilder[0]) / float(d["bilder"][Figur.ANGRIFF]) / takt_faktor()
	if verzug <= 0.0:
		_abdruecken()
	else:
		_schuss_in = verzug


## Der angelegte Schuss fällt; ist das Ziel weg, auf das nächste in Reichweite.
func _abdruecken() -> void:
	var weite := k.reichweite_jetzt() * Werte.ZELLE
	if not is_instance_valid(_schuss_ziel) or _schuss_ziel._tot or k.position.distance_to(_schuss_ziel.position) > weite + 12.0:
		_schuss_ziel = _ziel(weite)
	if _schuss_ziel == null or not spiel.im_kampf():
		return
	_quelle_setzen()
	_stosse(_schuss_ziel)
	schuss(_schuss_ziel)


## Kleiner Rückstoß am Getroffenen, nur im Bild (der Aufhell-Blitz kommt aus gegner.gd).
func _stosse(g: Gegner) -> void:
	var b: Sprite2D = g._sprite
	if b == null:
		return
	var ri := (1.0 if g.position.x >= k.position.x else -1.0)
	for s: Array in _stoesse:
		if s[0] == b:
			s[2] = STOSS_SEK
			s[3] = ri
			return
	_stoesse.append([b, b.offset, STOSS_SEK, ri])


func _stoesse_weiter(delta: float) -> void:
	for i in range(_stoesse.size() - 1, -1, -1):
		var s: Array = _stoesse[i]
		if not is_instance_valid(s[0]):
			_stoesse.remove_at(i)
			continue
		s[2] = maxf(0.0, float(s[2]) - delta)
		(s[0] as Sprite2D).offset = (s[1] as Vector2) + Vector2(roundf(2.0 * float(s[2]) / STOSS_SEK) * float(s[3]), 0)
		if s[2] == 0.0:
			_stoesse.remove_at(i)


## Vordersten Gegner in Reichweite (in der Luft über Wälle hinweg).
func _ziel(weite: float) -> Gegner:
	return spiel.gegner_in_reichweite(k.position, weite, not k.luft and not k.oben, k.posten_zelle if k.oben else Karte.KEINE, "erste", false)


## `was`: Teil des Helden, der gerade Schaden macht ("n", "q", "e", "r", "karte") – nur das Labor liest ihn.
func _quelle_setzen(was := "n") -> void:
	teil = was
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


## Q/E/R ("q", "e", "r") sofort auf `punkt` auslösen. Rückgabe: Meldung ("" = keine).
func taste(t: String, punkt: Vector2) -> String:
	var g := gesperrt(t)
	return g if g != "" else wirke(t, punkt)


## Warum die Fähigkeit gerade nicht geht ("" = bereit): gefallen, Stufe zu niedrig, sonst der Grund des Kits.
func gesperrt(t: String) -> String:
	if k.gefallen:
		return tr("%s ist gefallen – zurück zur nächsten Runde.") % tr(str(d["name"]))
	if k.stufen != null and not k.stufen.offen(t):
		return tr("[%s] wird auf Stufe %d frei.") % [t.to_upper(), HeldStufen.frei_ab(t)]
	return grund(t)


func grund(_t: String) -> String:
	return ""


func wirke(_t: String, _punkt: Vector2) -> String:
	return ""


## Zielmodus der Steuerung: {} = wirkt sofort, sonst {"art": "linie"|"kreis"|"feld"|"turm", "weite", "radius", "breite"}
## (Felder; weite 0 = überall).
func braucht_ziel(_t: String) -> Dictionary:
	return {}


## Muss die Taste so lange gehalten werden (Sekunden, 0 = nein)?
func halten(_t: String) -> float:
	return 0.0


## Faktor auf das Lauftempo, Zuschlag auf die Reichweite (Felder).
func tempo_faktor() -> float:
	return 1.0


func weite_plus() -> float:
	return 0.0


## Das Kit bestimmt die Laufrichtung selbst (Bauplatz, Bombenteppich); INF = nein.
func eigene_richtung() -> Vector2:
	return Vector2.INF


## Ein neuer Laufbefehl kommt an.
func befehl() -> void:
	pass


## Wie weit die Abklingzeit ist: 0 = gerade benutzt, 1 = bereit (Leiste am Emblem).
func ladung(t: String) -> float:
	match t:
		"q":
			return 1.0 - clampf(q_rest / maxf(0.1, float(d["q"].get("abkling", 1.0))), 0.0, 1.0)
		"e":
			return 1.0 - clampf(e_rest / maxf(0.1, float(d["e"].get("abkling", 1.0))), 0.0, 1.0)
	return 0.0 if r_genutzt else 1.0


## Werte der Meister-Karte `id` ({} = nicht gewählt).
func perk(id: String) -> Dictionary:
	return k.stufen.karte(id) if k.stufen != null else {}


func hat(id: String) -> bool:
	return k.stufen != null and k.stufen.hat(id)


## Sterben und Zurückkommen: kleine Bilder am Helden (Grundbewegung steckt im Blatt).
func tod_bild() -> void:
	pass


func faellt() -> void:
	_schuss_in = -1.0


func neue_runde() -> void:
	r_genutzt = false


## Text beim Anklicken bzw. beim Kauf.
func steuer_text() -> String:
	return ""


## Zusätzliches Bild am Kommandanten (lokale Koordinaten).
func zeichne(_ci: CanvasItem) -> void:
	pass


## Fähigkeitsanzeige: [Taste, Rest-Text ("" = bereit)].
func anzeige() -> Array:
	return [["Q", _sek(q_rest)], ["E", _sek(e_rest)], ["R", tr("%d R.") % 1 if r_genutzt else ""]]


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
