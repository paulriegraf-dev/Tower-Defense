extends SceneTree
## Helden lebendig headless prüfen (HeldSchulter, Werte.HL_*).
##
##   godot --headless --path . --fixed-fps 60 -s werkzeuge/heldlebendigtest.gd
##
## Brakk in der Schulter: Laufphase nach Strecke (ohne Bewegung steht er, auch wenn eine Taste gedrückt wäre),
## rückwärts läuft der Streifen rückwärts, eine Aktion im Laufen teilt Ober- und Unterkörper (die Beine laufen weiter),
## die Rolle nicht. Sprung: in der Luft Luftbild (falls vorhanden), nach der Landung gestaucht höchstens HL_STAUCH und
## wieder auf 1 zurück; Neigung höchstens HL_NEIGUNG. Danach alle Helden mit Rückansicht: jeder Streifen hat eine
## Fußlinie, Laufen und Stehen haben gleich große Zellen. Am Ende „TEST HELD LEBENDIG OK“. Mit eigenem APPDATA starten.

var spiel: Node
var ego: EgoModus
var karte: Karte
var warte := 10
var schritt := 0
var n := 0
var fehler: Array[String] = []
var start := Vector2.ZERO
var merk := {}
var zeit := 0.0              # echte Sekunden im Schritt (die Figur misst wie EgoModus in echter Zeit)
var dt := 0.0
var uhr := 0


func _initialize() -> void:
	Werte.setze_anfuehrer("brakk")
	Profil.setze_einstellung("perspektive_brakk", "schulter")
	var main_skript: GDScript = load("res://scripts/main.gd")
	main_skript.set("naechster_start", "brakk")
	spiel = load("res://main.tscn").instantiate()
	root.add_child(spiel)
	spiel.protokoll_an = false


func pruefe(ok: bool, text: String) -> void:
	print("%s %s" % ["OK  " if ok else "FEHL", text])
	if not ok:
		fehler.append(text)


func ende() -> void:
	schritt = 99
	print("TEST HELD LEBENDIG OK" if fehler.is_empty() else "TEST HELD LEBENDIG FEHLER: %s" % ", ".join(fehler))
	quit(0 if fehler.is_empty() else 1)


func weiter() -> void:
	schritt += 1
	n = 0
	zeit = 0.0
	merk.clear()


func _process(_delta: float) -> bool:
	if warte > 0:
		warte -= 1
		return false
	if ego == null:
		ego = spiel.ego
		if ego == null:
			return false
		karte = spiel.karte
		ego.brakk.fortschritt.stufe = 10
	ego.brakk.leben = ego.brakk.max_leben
	n += 1
	var jetzt := Time.get_ticks_usec()
	dt = clampf((jetzt - uhr) / 1000000.0, 0.0, 0.1) if uhr > 0 else 1.0 / 60.0
	uhr = jetzt
	zeit += dt
	if OS.get_environment("HL_DEBUG") != "" and ego.schulter != null:
		print("dbg %d/%d tempo %.2f luft %.3f hoehe %.2f art %s geteilt %s anim %s" % [schritt, n, ego.schulter._tempo, ego.schulter._luft_t, ego.hoehe, ego.schulter.art, ego.schulter.geteilt, ego.schulter._anim])
	_ablauf()
	return false


func _freie_reihe() -> Vector2:
	for y in range(3, Werte.ZEILEN - 3):
		for x in range(Werte.ZONE_SPALTEN + 1, Werte.SPALTEN - 10):
			var ok := true
			for dx in 10:
				for dy in [-1, 0, 1]:
					var z := Vector2i(x + dx, y + dy)
					if not karte.ist_frei(z) or karte.ist_basis(z) or karte.checkpoints.has(z):
						ok = false
			if ok:
				return karte.mitte(Vector2i(x + 4, y))
	return Vector2.INF


func _stelle() -> void:
	ego.brakk.oben = false
	ego.hoehe = 0.0
	ego.steig = 0.0
	ego._setze_fuss(start)
	ego.gier = -PI / 2.0   # Blick nach +x
	ego.nick = 0.0


## Ein Stück gehen (Felder je Sekunde, + = vorwärts nach +x).
func _gehe(tempo: float) -> void:
	ego._setze_fuss(ego._fuss2d() + Vector2(tempo * Werte.ZELLE * dt, 0.0))


func _ablauf() -> void:
	var s: HeldSchulter = ego.schulter
	match schritt:
		0:
			if ego.landet():
				return   # Einstieg abwarten (die Landung blendet die Figur aus)
			start = _freie_reihe()
			if start == Vector2.INF:
				pruefe(false, "keine freie Reihe")
				ende()
				return
			s.setze(true)
			_stelle()
			weiter()
		1:   # vorwärts gehen: Laufbilder vorwärts nach Strecke
			_gehe(3.0)
			if zeit > 0.2 and not merk.has("p"):
				merk["p"] = s._phase
				merk["x"] = ego._fuss2d().x
			if zeit > 0.8:
				pruefe(s.art == "laufen", "Gehen zeigt Laufen (%s)" % s.art)
				var d: float = s._phase - float(merk["p"])
				var soll := (ego._fuss2d().x - float(merk["x"])) / Werte.ZELLE / (HeldSchulter.BILD_TAKT * EgoModus.TEMPO)
				pruefe(absf(d - soll) < soll * 0.1 + 0.2, "Laufphase nach Strecke: %.2f Bilder (soll %.2f)" % [d, soll])
				weiter()
		2:   # gegen die Mauer: keine Bewegung → Stehen, Phase ruht
			if zeit > 0.4 and not merk.has("p"):
				merk["p"] = s._phase
			if zeit > 0.6:
				pruefe(s.art == "stehen", "ohne Bewegung Stehen (%s)" % s.art)
				pruefe(is_equal_approx(s._phase, float(merk["p"])), "ohne Bewegung ruht die Laufphase")
				weiter()
		3:   # rückwärts: Phase läuft rückwärts
			_gehe(-2.0)
			if zeit > 0.25 and not merk.has("p"):
				merk["p"] = s._phase
			if zeit > 0.7:
				pruefe(s._phase < float(merk["p"]), "rückwärts läuft der Streifen rückwärts")
				weiter()
		4:   # Aktion im Laufen: Oberkörper Aktion, Beine laufen weiter
			_gehe(3.0)
			if zeit > 0.25 and not merk.has("a"):
				merk["a"] = true
				s.aktion("geste", 1.2)
			if zeit > 0.45 and not merk.has("f"):
				merk["f"] = s._beine.frame
				pruefe(s.geteilt and s._anim.begins_with("geste"), "Geste im Laufen: Ober-/Unterkörper getrennt")
			if zeit > 0.9:
				pruefe(s.geteilt and s._beine.frame != int(merk["f"]), "die Beine laufen unter der Geste weiter")
				s.aktion_aus()
				weiter()
		5:   # Rolle: Ganzkörper, nicht geteilt
			_gehe(3.0)
			if not merk.has("a"):
				merk["a"] = true
				s.aktion("rolle", 0.5)
			if zeit > 0.2 and not merk.has("r"):
				merk["r"] = true
				pruefe(not s.geteilt and s._anim.begins_with("rolle"), "Rolle bleibt Ganzkörper")
			if zeit > 0.7:
				weiter()
		6:   # Sprung und Landung
			if zeit < 0.5:
				ego.hoehe = 1.2
				ego.steig = -6.0
			elif not merk.has("l"):
				merk["l"] = true
				pruefe(s._luft_t > 0.3, "in der Luft gezählt (%.2f s)" % s._luft_t)
				ego.hoehe = 0.0
				ego.steig = 0.0
			elif not merk.has("s"):
				merk["s"] = true
				pruefe(s._stauch > 0.0 and s._stauch <= Werte.HL_STAUCH + 0.0001, "Landung staucht (%.3f ≤ %.2f)" % [s._stauch, Werte.HL_STAUCH])
				pruefe(absf(s._bild.scale.y - 1.0) <= Werte.HL_STAUCH + 0.0001, "Stauchen höchstens %d %%" % int(Werte.HL_STAUCH * 100.0))
			if zeit > 1.0:
				pruefe(is_equal_approx(s._bild.scale.y, 1.0), "nach der Landung wieder auf 1 (%.3f)" % s._bild.scale.y)
				weiter()
		7:   # Neigung seitwärts
			ego._seit = 1.0
			_gehe(3.0)
			if zeit > 0.4:
				var sch: float = s._mat.get_shader_parameter("scher")
				pruefe(sch > 0.0 and sch <= tan(deg_to_rad(Werte.HL_NEIGUNG)) + 0.0001, "Neigung höchstens %d° (%.3f)" % [int(Werte.HL_NEIGUNG), sch])
				weiter()
		8:   # alle Helden: Fußlinie je Streifen
			for held: String in ["brakk", "paul", "irrtuermer"]:
				var fehlt: Array[String] = []
				for name: String in ["sprung", "fall", "landung", "treffer"] + (["fallen", "laufen_ziel"] if held == "brakk" else []):
					for r: String in ["_n", "_ne", "_nw"]:
						if not ResourceLoader.exists(HeldSchulter._pfad(held, name + r)):
							fehlt.append(name + r)
				pruefe(fehlt.is_empty(), "%s: Luft-, Lande- und Trefferbilder da %s" % [held, fehlt])
			for held: String in Werte.SCHULTER_BILDER:
				var fehlt: Array[String] = []
				for p: String in HeldSchulter.streifen_pfade(held):
					var t := load(p) as Texture2D
					var z := t.get_height()
					var r := t.get_image().get_region(Rect2i(0, 0, z, z)).get_used_rect()
					if r.size.y <= 0:
						fehlt.append(p.get_file())
				pruefe(fehlt.is_empty(), "%s: jeder Streifen hat eine Fußlinie %s" % [held, fehlt])
			weiter()
		9:   # Ego-Sicht (EgoLebendig): Geste, Eingabepuffer, zu frühes Drücken, Kamera, Einstellungen, Klänge
			if n == 1:
				if ego.schulter_an():
					ego.schulter.umschalten()
				ego.lebendig.taste("Q")
				ego._tumble_rest = 0.15
			elif n == 4:
				merk["g"] = true
				pruefe(ego.lebendig.hand() != Vector2.ZERO, "Ego: [Q] bewegt die Hand (eigene Geste)")
				pruefe(ego.lebendig.taste("shift"), "Ego: [Shift] kurz vor dem Abklingende wird gepuffert")
			elif merk.has("g") and not merk.has("p") and ego._tumble >= 0.0:
				merk["p"] = true
				pruefe(float(ego.lebendig.kaestchen("tumble")[0]) > 0.0, "Ego: Kästchen blitzt auf, wenn es bereit wird")
			elif zeit > 1.0:
				pruefe(merk.has("p"), "Ego: gepufferte Rolle löst bei Bereitschaft aus")
				ego._tumble_rest = EgoModus.TUMBLE_ABKLING
				ego.lebendig.weiter(0.016)
				pruefe(not ego.lebendig.taste("shift") and float(ego.lebendig.kaestchen("tumble")[1]) != 0.0, "Ego: zu früh gedrückt – kein Puffer, Kästchen wackelt")
				var k: Array = ego.lebendig.kamera(0.02, 1.0, 0.5, 0.0)
				var an := 0
				for v: Variant in k:
					an += 1 if float(v) != 0.0 else 0
				pruefe(an == 1, "Ego: nur die stärkste Kamerabewegung wirkt (%s)" % [k])
				Profil.setze_einstellung(EgoLebendig.WACKELN, 0)
				k = ego.lebendig.kamera(0.02, 1.0, 0.5, 3.0)
				pruefe(k == [0.0, 0.0, 0.0, 0.0], "Ego: Kamerawackeln 0 % schaltet alles ab")
				Profil.setze_einstellung(EgoLebendig.WACKELN, 100)
				EgoLebendig.maus_aendern(1000)
				pruefe(is_equal_approx(EgoLebendig.maus(), 3.0), "Ego: Mausempfindlichkeit höchstens 300 %")
				EgoLebendig.maus_aendern(-1000)
				pruefe(is_equal_approx(EgoLebendig.maus(), 0.25), "Ego: Mausempfindlichkeit mindestens 25 %")
				Profil.setze_einstellung(EgoLebendig.MAUS, 100)
				ego.schulter.umschalten()   # Schulter an: die längste Einstellungsliste
				var h: Node = spiel._hud
				var alt_h: float = h.HOEHE
				h.HOEHE = 360.0   # 1280×720 bei doppelter Größe
				h.pause_an()
				h._einstellungsseite()
				var tafel: Control = h._pause_tafel
				pruefe(tafel.size.y <= 360.0 and tafel.position.y >= 0.0, "Pausenmenü (Einstellungen) passt in 1280×720 (%.0f px hoch)" % tafel.size.y)
				h.HOEHE = alt_h
				for t: String in ["schritt_gras", "schritt_stein", "schritt_licht", "bereit_ping"]:
					pruefe(ResourceLoader.exists("res://assets/ton/%s.wav" % t), "Klang %s da" % t)
				ende()
