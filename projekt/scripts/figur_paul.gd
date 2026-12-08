class_name FigurPaul
extends FigurKit
## 8.12. (Paul, „so what“): Paul als Figur im Normalmodus. Werte (Platzhalter): Werte.FIGUR_PAUL. Kostet nur 150.
##   Keine Waffe. Passiv Kleingeld: besiegte Gegner lassen eine Münze liegen (paul.gd), Paul hebt sie im Vorbeigehen auf
##       (halbe Prämie extra in die Beute der Runde). Im Kampf läuft er selbst zur nächsten Münze.
##   [Q] Sprint: ein paar Sekunden doppeltes Tempo.
##   [E] Push-Koffer: den Koffer wie einen Schild vor sich – was er berührt, wird weggeschoben (keine Großen, keine Eliten).
##   [R] Reality Shift (einmal je Partie): Fingerschnippen – beide Checkpoints wieder eigen, kostet die Beute der Runde.

const KOFFER_FARBE := Color("c87743")
const SHIFT_FARBE := Color("c21dc1")

var sprint_rest := 0.0
var push_rest := 0.0
var blick := Vector2.RIGHT
var shift_genutzt := false      # R einmal je Partie (nicht je Runde)
var _tempo_grund := 0.0
var _shift_bild := 0.0          # Glitch-Ring kurz sichtbar


func _init(p_k: Kommandant, id: String) -> void:
	super._init(p_k, id)
	_tempo_grund = float(d["tempo"])


func weiter(delta: float) -> void:
	super.weiter(delta)
	_shift_bild = maxf(0.0, _shift_bild - delta)
	if sprint_rest > 0.0:
		sprint_rest -= delta
		if sprint_rest <= 0.0:
			d["tempo"] = _tempo_grund
			k._sprite.halte(-1)
	if push_rest > 0.0:
		push_rest -= delta
		_schieben()
		if push_rest <= 0.0:
			k._sprite.halte(-1)
	var p: PaulModus = spiel.get("paul")
	if p != null and not k.gefallen:
		if p.muenze_aufheben(k.position, float(d["kleingeld"]["greifen"]) * Werte.ZELLE):
			k._sprite.einmal(Figur.ANGRIFF, 0.5)   # die Aufheben-Zeile


## Keine Waffe: Paul schießt nicht.
func feuern(_delta: float) -> void:
	pass


## Im Kampf ohne Steuerung: zur nächsten Münze (Kommandant fragt das über ziel_selbst()).
func ziel_selbst() -> Vector2:
	var p: PaulModus = spiel.get("paul")
	return p.naechste_muenze(k.position, 5.0 * Werte.ZELLE) if p != null else Vector2.INF


func taste(t: String, punkt: Vector2) -> String:
	if k.gefallen:
		return ""
	match t:
		"q":
			if q_rest > 0.0:
				return tr("Sprint wieder in %d s.") % ceili(q_rest)
			var q: Dictionary = d["q"]
			q_rest = float(q["abkling"])
			sprint_rest = float(q["sek"])
			d["tempo"] = _tempo_grund * float(q["mal"])
			k._sprite.halte(Figur.Q)
			Ton.am_ort(spiel, "ui-klick", k.position)
			notiere(t, punkt)
			return tr("Sprint: %d s doppeltes Tempo.") % int(q["sek"])
		"e":
			if e_rest > 0.0:
				return tr("Push-Koffer wieder in %d s.") % ceili(e_rest)
			e_rest = float(d["e"]["abkling"])
			push_rest = float(d["e"]["sek"])
			if punkt.distance_to(k.position) > 4.0:
				blick = (punkt - k.position).normalized()
			elif k._sprite.flip_h:
				blick = Vector2.LEFT
			else:
				blick = Vector2.RIGHT
			k._sprite.flip_h = blick.x < 0.0
			k._sprite.halte(Figur.E)
			Ton.am_ort(spiel, "tc-heavy", k.position)
			notiere(t, punkt)
			return tr("Push-Koffer: %d s schieben.") % int(d["e"]["sek"])
		"r":
			if shift_genutzt:
				return tr("Reality Shift gibt es einmal je Partie.")
			shift_genutzt = true
			k._sprite.einmal(Figur.R, float(d["faehigkeit_sek"][2]))
			_shift_bild = 0.8
			var p: PaulModus = spiel.get("paul")
			var n := p.reality_shift() if p != null else 0
			Ton.am_ort(spiel, "tc-arc", k.position)
			notiere(t, punkt)
			return tr("Reality Shift: %d Checkpoints zurück – die Beute der Runde ist weg.") % n
	return ""


func neue_runde() -> void:
	q_rest = 0.0
	e_rest = 0.0
	r_genutzt = false   # R zählt bei Paul je Partie (shift_genutzt)


## Alles vor ihm (Halbkreis in Blickrichtung, bis „weite“) wird mitgeschoben.
func _schieben() -> void:
	var e: Dictionary = d["e"]
	var weite := float(e["weite"]) * Werte.ZELLE
	for g: Gegner in spiel.gegner:
		if not is_instance_valid(g) or g._tot or not stossbar(g):
			continue
		var zu := g.position - k.position
		if zu.length() <= weite and zu.dot(blick) > 0.0:
			stosse(g, g.position - blick * 4.0, float(e["stoss"]) * Werte.ZELLE * 0.25)


func steuer_text() -> String:
	return tr("Paul: keine Waffe, sammelt Kleingeld. [Q] Sprint · [E] Push-Koffer · [R] Reality Shift (einmal je Partie). [8] öffnet Pauls Laden.")


func zeichne(ci: CanvasItem) -> void:
	if push_rest > 0.0:
		var m := blick * 14.0 + Vector2(0, -12)
		ci.draw_arc(m, 10.0, blick.angle() - 1.2, blick.angle() + 1.2, 10, Color(KOFFER_FARBE, 0.7), 2.0)
	if _shift_bild > 0.0:
		var r := (0.8 - _shift_bild) * 90.0
		ci.draw_arc(Vector2(0, -14), r, 0.0, TAU, 32, Color(SHIFT_FARBE, _shift_bild), 3.0)
		ci.draw_arc(Vector2(2, -14), r * 0.8, 0.0, TAU, 32, Color(Color("70d0da"), _shift_bild * 0.7), 2.0)


func anzeige() -> Array:
	return [["Q", _sek(q_rest)], ["E", _sek(e_rest)], ["R", tr("verbraucht") if shift_genutzt else ""]]
