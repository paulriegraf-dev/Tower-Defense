extends SceneTree
## Befehl 24, Spätphase (Prompt AB): Schaden-, Tempo- und Wellengröße-Faktor einer neuen Jagdtruppe bei 5:00, 10:00,
## 12:30 und 15:00 vorher/nachher, Brakks Maximalleben auf Stufe 4 und 10 (Befehl 24 / Brakk-Modus) und das Leben
## von Sonde 7 als zweitem Boss. Rechnet nur, startet keine Partie.
##   godot --headless --path . -s werkzeuge/b24_spaetphasetest.gd

var fehler: Array[String] = []


func pruefe(ok: bool, text: String) -> void:
	print(("OK   " if ok else "FEHL ") + text)
	if not ok:
		fehler.append(text)


## Die Formeln vor Prompt AB (zum Vergleich).
func _schaden_alt(o: Order24, sek: float) -> float:
	var deckel := o.wf("staerke_deckel_ab")
	return 1.0 + (o.wf("staerke_je_min") * minf(sek, deckel) + o.wf("staerke_spaet") * maxf(0.0, sek - deckel)) / 6000.0


func _tempo_alt(o: Order24, sek: float) -> float:
	return minf(1.4, 1.0 + o.wf("tempo_je_min") / 100.0 * sek / 60.0)


func _tempo_neu(o: Order24, sek: float) -> float:
	return minf(1.0 + o.wf("tempo_max") / 100.0, 1.0 + o.wf("tempo_je_min") / 100.0 * sek / 60.0)


func _wachsen_alt(o: Order24, sek: float) -> int:
	return floori(maxf(0.0, sek - o.wf("jagd_start")) / maxf(10.0, o.wf("welle_wachsen_sek")))


func _initialize() -> void:
	var o := Order24.new()
	print("Zeit   | Schaden vorher → nachher | Tempo vorher → nachher | Welle (Grundgröße %d) vorher → nachher" % int(o.w("welle_groesse")))
	for sek: float in [300.0, 600.0, 750.0, 900.0]:
		var s0 := _schaden_alt(o, sek)
		var s1 := o.schaden_mal(sek)
		var t0 := _tempo_alt(o, sek)
		var t1 := _tempo_neu(o, sek)
		var w0 := int(o.w("welle_groesse")) + _wachsen_alt(o, sek)
		var w1 := int(o.w("welle_groesse")) + o.welle_wachsen(sek)
		print("%2d:%02d  | ×%.3f → ×%.3f           | ×%.2f → ×%.2f         | %d → %d" % [int(sek) / 60, int(sek) % 60, s0, s1, t0, t1, w0, w1])
		if sek <= 300.0:
			pruefe(is_equal_approx(s0, s1) and is_equal_approx(t0, t1) and w0 == w1, "5:00 unverändert")
	pruefe(o.schaden_mal(749.0) > 1.4 and o.schaden_mal(750.0) <= 1.25 + 0.0001, "Schaden ab 12:30 höchstens +25 %")
	pruefe(is_equal_approx(_tempo_neu(o, 900.0), 1.2), "Tempo höchstens +20 %")
	for sek: float in range(0, 600, 15):
		if o.welle_wachsen(sek) != _wachsen_alt(o, sek):
			pruefe(false, "Wellenwachstum vor 10:00 gleich (%d s)" % sek)
			break
	pruefe(o.welle_wachsen(780.0) == 5 and o.welle_wachsen(960.0) == 6, "ab 10:00 +1 je 180 s")
	o.free()

	# Brakks Maximalleben – ein Spiel-Ersatz mit bzw. ohne order24
	var basis := float((Werte.FIGUREN.get("brakk", Werte.KOMMANDANT) as Dictionary)["leben"])
	var leer := GDScript.new()
	leer.source_code = "extends Node\nvar order24: Variant = null\nvar brakk_modus := true\n"
	leer.reload()
	var tabelle := {}
	for b24: bool in [false, true]:
		var sp := Node.new()
		sp.set_script(leer)
		if b24:
			sp.set("order24", Node.new())
		var k := Kommandant.new()
		k.spiel = sp
		k.max_leben = basis
		var f := BrakkFortschritt.new(k)
		for st: int in [4, 10]:
			tabelle["%s%d" % ["b24" if b24 else "brakk", st]] = f.basis_leben + BrakkFortschritt.leben_je_stufe(k) * float(st - 1)
		k.free()
		if b24:
			(sp.get("order24") as Node).free()
		sp.free()
	var alt4 := basis + 30.0 * 3.0
	var alt10 := basis + 30.0 * 9.0
	print("Brakk-Leben Stufe 4: Brakk-Modus %d · Befehl 24 %d (vorher %d)" % [tabelle["brakk4"], tabelle["b244"], alt4])
	print("Brakk-Leben Stufe 10: Brakk-Modus %d · Befehl 24 %d (vorher %d)" % [tabelle["brakk10"], tabelle["b2410"], alt10])
	pruefe(is_equal_approx(tabelle["brakk4"], alt4) and is_equal_approx(tabelle["brakk10"], alt10), "Brakk-Modus unverändert (+30)")
	pruefe(is_equal_approx(tabelle["b2410"], basis + 45.0 * 9.0), "Befehl 24 +45 je Stufe")

	# Sonde 7 als zweiter Boss (gleiche Stufe 10)
	var sonde_vorher := Werte.HERAUSFORDERER_LEBEN_MAL * alt10 * 1.0 * Werte.BOSS_LEBEN_ZWEITER
	var sonde_nachher := Werte.HERAUSFORDERER_LEBEN_MAL * float(tabelle["b2410"]) * Werte.BOSS_SONDE_LEBEN_MAL * Werte.BOSS_LEBEN_ZWEITER
	var sonde_nur_mal := Werte.HERAUSFORDERER_LEBEN_MAL * alt10 * Werte.BOSS_SONDE_LEBEN_MAL * Werte.BOSS_LEBEN_ZWEITER
	print("Sonde 7 als zweiter Boss, Stufe 10: vorher %d → nachher %d (nur ×%.1f: %d)" % [sonde_vorher, sonde_nachher, Werte.BOSS_SONDE_LEBEN_MAL, sonde_nur_mal])
	var quelle := FileAccess.get_file_as_string("res://scripts/nemesis_boss_sonde.gd")
	pruefe(quelle.contains("func leben_mal() -> float:\n\treturn Werte.BOSS_SONDE_LEBEN_MAL"), "NemesisBossSonde.leben_mal = BOSS_SONDE_LEBEN_MAL")
	pruefe(Werte.BOSS_TAFEL.has("BOSS_SONDE_LEBEN_MAL"), "BOSS_SONDE_LEBEN_MAL in der Bosstafel")
	print("FEHLER: %d" % fehler.size() if not fehler.is_empty() else "ALLES OK")
	quit(1 if not fehler.is_empty() else 0)
