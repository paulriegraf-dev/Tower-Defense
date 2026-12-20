class_name NemesisKegel
## Kegelsalve: `zahl` Linien gleichmäßig über `grad` um die Richtung zu Brakk. Jede zweite Welle (`versetzt`) schießt durch
## die Lücken der vorigen: Die Mitte zeigt einmal mit einer Linie, einmal mit einer Lücke auf Brakk. Angesagt und gefeuert wird wie jede Salve
## des Herausforderers (rote Linien am Boden, Schüsse exakt darauf, eine Welle trifft höchstens einmal).
## Genutzt vom Technogunner-Boss und von der Vorhut der Sonde 7.

## Rückgabe wie NemesisHerausforderer.salve_linien – direkt für salve_feuern(). `von`: dort steht er, wenn er schießt.
## `vorhalt` > 0: die Mitte zeigt dorthin, wo Brakk beim Einschlag wäre (höchstens so viele Felder voraus).
static func linien(h: NemesisHerausforderer, e: Einheit, vor: float, grad: float, zahl: int, versetzt: bool, farbe: Color, von: Vector2 = Vector2.INF, vorhalt: float = 0.0) -> Dictionary:
	var k: Kommandant = h.spiel.kommandant
	var ort := e.position if von == Vector2.INF else von
	var hoehen := h.typ != null and h.typ.hoehen()
	var da := NemesisHoehe.brakk_ort(h) if hoehen else k.position
	var ziel := h.vorhersage(vor + k.position.distance_to(ort) / (Werte.BOSS_GUNNER_KEGEL_TEMPO * Werte.ZELLE), vorhalt) if vorhalt > 0.0 else da
	var zu := (ziel - ort).normalized() if ziel.distance_to(ort) > 1.0 else Vector2.RIGHT
	var m := ort + zu * 0.35 * Werte.ZELLE
	var bg: BrakkGeschosse = h.spiel.brakk_geschosse
	var hoch := h.markierung_h()
	var weit := m.distance_to(k.position) + 2.5 * Werte.ZELLE
	var abstand := deg_to_rad(grad) / float(maxi(1, zahl - 1))
	var n := zahl - 1 if versetzt else zahl
	var dirs: Array = []
	var laengen: Array = []
	for i in n:
		var r := zu.rotated(abstand * (float(i) - float(n - 1) * 0.5))
		dirs.append(r)
		if hoehen:
			laengen.append(NemesisHoehe.linie(h, ort, m, r, weit, farbe, 0.035, NemesisHerausforderer._bg(vor + 0.12)))
			continue
		var lang := weit if k.oben else h.weite_bis_wand(m, r, weit)
		laengen.append(lang)
		bg._balken(bg._zu3d(m, hoch), bg._zu3d(m + r * lang, hoch), farbe, 0.035, NemesisHerausforderer._bg(vor + 0.12))
	return {"m": m, "dirs": dirs, "lang": laengen, "e": e}
