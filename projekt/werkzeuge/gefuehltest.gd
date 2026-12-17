extends SceneTree
## Spielgefühl Ego/Schulter, zweite Runde (EgoGefuehl, Werte.GEFUEHL_*), headless.
##
##   godot --headless --path . --fixed-fps 60 -s werkzeuge/gefuehltest.gd
##
## Variable Sprunghöhe (kurz getippt springt niedriger), Kamera folgt der Maus im selben Bild (< 100 ms),
## Fadenkreuz öffnet sich beim Laufen und schließt sich im Stand, Zoom beim Zielen in der Schulter, Obergrenze für
## Treffer-Stopps. Am Ende „TEST GEFUEHL OK“. Mit eigenem APPDATA starten.

var spiel: Node
var ego: EgoModus
var warte := 10
var schritt := 0
var n := 0
var fehler: Array[String] = []
var merk := {}
var zeit := 0.0
var uhr := 0


func _initialize() -> void:
	Werte.setze_anfuehrer("brakk")
	Profil.setze_einstellung("perspektive_brakk", "ego")
	var main_skript: GDScript = load("res://scripts/main.gd")
	main_skript.set("naechster_start", "brakk")
	spiel = load("res://main.tscn").instantiate()
	root.add_child(spiel)
	spiel.protokoll_an = false


func pruefe(ok: bool, text: String) -> void:
	print("%s %s" % ["OK  " if ok else "FEHL", text])
	if not ok:
		fehler.append(text)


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
	if ego.landet():
		return false
	var jetzt := Time.get_ticks_usec()
	zeit += (jetzt - uhr) / 1000000.0 if uhr > 0 else 0.0
	uhr = jetzt
	n += 1
	match schritt:
		0, 1:   # 0: voller Sprung, 1: kurz getippt
			if n == 1:
				if ego.schulter_an():
					ego.schulter.umschalten()
				ego.hoehe = ego._boden()
				ego.steig = 0.0
				merk["b"] = ego._boden()
				merk["max"] = ego._boden()
				ego._aktion("leertaste", true)
			elif n == 3 and schritt == 1:
				ego._aktion("leertaste", false)
			merk["max"] = maxf(float(merk["max"]), ego.hoehe)
			if n > 4 and ego.hoehe <= ego._boden() + 0.001:
				var h := float(merk["max"]) - float(merk["b"])
				if schritt == 0:
					pruefe(h > 0.3, "voller Sprung (%.2f Felder hoch)" % h)
					set_meta("voll", h)
				else:
					var voll := float(get_meta("voll"))
					if Werte.GEFUEHL_SPRUNG_KURZ < 1.0:
						pruefe(h < voll * 0.7, "kurz getippt springt niedriger (%.2f < %.2f)" % [h, voll])
					else:
						pruefe(absf(h - voll) < 0.05, "variable Sprunghöhe aus: getippt springt voll (%.2f = %.2f)" % [h, voll])
				weiter()
			elif zeit > 5.0:
				pruefe(false, "Sprung landet nicht")
				weiter()
		2:   # Kamera folgt im selben Bild
			if n == 1:
				merk["g"] = ego.gier + 0.2
				ego.gier = float(merk["g"])
			elif n == 2:
				var k := ego.hd.kamera
				pruefe(absf(wrapf(k.rotation.y - float(merk["g"]), -PI, PI)) < 0.05, "Kamera folgt der Maus im nächsten Bild (< 100 ms)")
				weiter()
		3:   # Fadenkreuz
			if n == 1:
				ego.gefuehl._offen = 0.0
			if n < 20:
				ego.gefuehl.v = Vector2(3.0, 0.0)
			elif n == 20:
				pruefe(ego.gefuehl.kreuz_luecke() > 0.5, "Fadenkreuz öffnet sich beim Laufen (%.2f)" % ego.gefuehl.kreuz_luecke())
				ego.gefuehl.v = Vector2.ZERO
				ego._kick = 0.0
			elif zeit > 1.5:
				pruefe(ego.gefuehl.kreuz_luecke() < 0.2, "und schließt sich im Stand (%.2f)" % ego.gefuehl.kreuz_luecke())
				weiter()
		4:   # Zoom beim Zielen (Schulter)
			if n == 1:
				ego.schulter.umschalten()
				ego._feuer = true
			elif zeit > 0.6 and not merk.has("z"):
				merk["z"] = true
				pruefe(absf(ego.gefuehl.zoom - Werte.GEFUEHL_ZOOM) < 0.3, "Schulter: Zielen zoomt %.1f° (soll %.1f°)" % [ego.gefuehl.zoom, Werte.GEFUEHL_ZOOM])
				ego._feuer = false
			elif zeit > 1.4:
				pruefe(ego.gefuehl.zoom < 0.3, "ohne Zielen wieder weit (%.1f°)" % ego.gefuehl.zoom)
				ego.schulter.umschalten()
				weiter()
		5:   # Treffer-Stopps begrenzt
			ego.gefuehl._stopps.clear()
			var a := ego.gefuehl.stopp_erlaubt(0.07)
			var b := ego.gefuehl.stopp_erlaubt(0.07)
			var c := ego.gefuehl.stopp_erlaubt(0.07)
			if Werte.GEFUEHL_STOP_JE_SEK > 0.0:
				pruefe(a and b and not c, "höchstens %.2f s Treffer-Stopp je Sekunde" % Werte.GEFUEHL_STOP_JE_SEK)
			else:
				pruefe(a and b and c, "Obergrenze für Treffer-Stopps aus: alle erlaubt")
			pruefe(Engine.time_scale > 0.5, "Spieltempo läuft weiter (%.2f)" % Engine.time_scale)
			print("TEST GEFUEHL OK" if fehler.is_empty() else "TEST GEFUEHL FEHLER: %s" % ", ".join(fehler))
			quit(0 if fehler.is_empty() else 1)
	return false
