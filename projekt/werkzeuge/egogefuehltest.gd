extends SceneTree
## Bewegungsgefühl der Ego-/Schultersicht (scripts/ego_gefuehl.gd) – Messung und Prüfung ohne Fenster:
## Anlauf und Abbremsen (mit und ohne „Bewegungsglättung“), Luftsteuerung, Coyote-Zeit, Sprungpuffer, Strecke der Rolle.
##   godot --headless --path . -s werkzeuge/egogefuehltest.gd

const DT := 1.0 / 60.0
var fehler := 0


func pruefe(ok: bool, text: String) -> void:
	print(("OK   " if ok else "FEHL ") + text)
	if not ok:
		fehler += 1


func _zeit_bis(g: EgoGefuehl, ziel: Vector2, luft: bool) -> float:
	var t := 0.0
	while g.glaette(ziel, DT, luft).distance_to(ziel) > 0.001 and t < 3.0:
		t += DT
	return t + DT


func _initialize() -> void:
	var vorher: Variant = Profil.einstellung(EgoGefuehl.GLATT, true)
	Profil.setze_einstellung(EgoGefuehl.GLATT, true)
	var g := EgoGefuehl.new(null)
	var lauf := Vector2(3.0, 0.0)
	var an := _zeit_bis(g, lauf, false)
	var ab := _zeit_bis(g, Vector2.ZERO, false)
	g.v = Vector2.ZERO
	var luft := _zeit_bis(g, lauf, true)
	print("MESSUNG Anlauf 0→3 Felder/s: %.3f s · Abbremsen: %.3f s · Anlauf in der Luft: %.3f s" % [an, ab, luft])
	pruefe(an > 0.1 and an < 0.2, "Anlauf dauert 0,1–0,2 s (%.3f)" % an)
	pruefe(ab > 0.06 and ab < 0.15, "Abbremsen 0,06–0,15 s (%.3f)" % ab)
	pruefe(luft > an * 1.8, "in der Luft lenkt man schwächer (%.3f s)" % luft)
	Profil.setze_einstellung(EgoGefuehl.GLATT, false)
	g.v = Vector2.ZERO
	pruefe(g.glaette(lauf, DT, false) == lauf, "Glättung aus: sofort volle Geschwindigkeit")
	Profil.setze_einstellung(EgoGefuehl.GLATT, true)
	# Coyote-Zeit und Puffer
	g.weiter(DT, true)
	pruefe(is_equal_approx(g.coyote, Werte.EGO_COYOTE), "am Boden: Coyote-Zeit voll")
	for i in 4:
		g.weiter(DT, false)
	pruefe(g.coyote > 0.0, "kurz nach der Kante: Sprung zählt noch (%.3f s übrig)" % g.coyote)
	for i in 4:
		g.weiter(DT, false)
	pruefe(g.coyote == 0.0, "nach %.2f s nicht mehr" % (8.0 * DT))
	g.puffer = Werte.EGO_SPRUNG_PUFFER
	for i in 8:
		g.weiter(DT, false)
	pruefe(g.puffer == 0.0, "Sprungpuffer läuft nach %.2f s ab" % Werte.EGO_SPRUNG_PUFFER)
	# Rolle: Tempoprofil hält die Strecke
	var weg := 0.0
	var t := 0.0
	while t < EgoModus.TUMBLE_DAUER:
		var teil := clampf(t / EgoModus.TUMBLE_DAUER, 0.0, 1.0)
		weg += EgoModus.TUMBLE_FELDER / EgoModus.TUMBLE_DAUER * lerpf(Werte.TUMBLE_PROFIL, 2.0 - Werte.TUMBLE_PROFIL, teil) * DT
		t += DT
	print("MESSUNG Rolle: %.2f Felder in %.2f s (Soll %.1f), Tempo %.1f → %.1f Felder/s" % [weg, t, EgoModus.TUMBLE_FELDER,
		EgoModus.TUMBLE_FELDER / EgoModus.TUMBLE_DAUER * Werte.TUMBLE_PROFIL, EgoModus.TUMBLE_FELDER / EgoModus.TUMBLE_DAUER * (2.0 - Werte.TUMBLE_PROFIL)])
	pruefe(absf(weg - EgoModus.TUMBLE_FELDER) < 0.25, "Rolle: Strecke bleibt %.1f Felder (%.2f)" % [EgoModus.TUMBLE_FELDER, weg])
	pruefe(Werte.SCHULTER_ROLLE_KIPP < 0.5, "Schulter: Kamera kippt bei der Rolle höchstens halb (%.2f)" % Werte.SCHULTER_ROLLE_KIPP)
	Profil.setze_einstellung(EgoGefuehl.GLATT, vorher)
	print("TEST EGOGEFUEHL " + ("OK" if fehler == 0 else "FEHLER: %d" % fehler))
	quit(0 if fehler == 0 else 1)
