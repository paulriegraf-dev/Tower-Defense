extends SceneTree
## 2.12. (Block Q4): Nie zwei Musiken zugleich. Zwei Aufrufe im selben Bild, Neustart über das Ladebild, Menü → Spiel → Menü,
## Brakk-Modus hinein und hinaus: danach gibt es genau einen Musik-Spieler, und er spielt das richtige Stück.
## Braucht ein Fenster (ohne gibt es kein Startmenü), dauert etwa 30 s, ohne Ton:
##
##   set TD_OFFLINE=1
##   godot --path . --windowed --resolution 1280x720 --position 1920,0 --audio-driver Dummy -s werkzeuge/musiktest.gd
##
## Am Ende „TEST MUSIK OK“ oder die Fehler. Wie der Übergang klingt, prüft nur das Ohr.

var fehler: Array[String] = []
var schritt := 0
var warte := 0.0


func _initialize() -> void:
	Werte.vollbild = false
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, true)
	BrakkTutorial.erzwingen = false
	Musik.spiele(self, "menue")    # zwei Stücke im selben Bild: vorher zwei Spieler
	Musik.spiele(self, "ingame")
	warte = 2.5


func pruefe(name: String, art: String) -> void:
	var da: Array[String] = []
	var laufen := 0
	var stimmt := false
	for n: Node in root.find_children("*", "AudioStreamPlayer", true, false):
		var s := (n as AudioStreamPlayer).stream
		if n is Musik.Spieler or (s != null and "Musik" in s.resource_path):
			da.append(str(n.name))
			laufen += int((n as AudioStreamPlayer).playing)
			stimmt = s != null and s.resource_path == str(Musik.STUECKE[art]["pfad"])
	var ok := da.size() == 1 and laufen == 1 and stimmt
	print("%s %s: %d Musik-Spieler %s, %d spielt, Stück „%s“ %s" % ["OK  " if ok else "FEHL", name, da.size(), str(da), laufen, art, "richtig" if stimmt else "FALSCH"])
	if not ok:
		fehler.append(name)


func _spieler() -> AudioStreamPlayer:
	for n: Node in root.get_children():
		if n is Musik.Spieler:
			return n
	return null


func _process(dt: float) -> bool:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if paused:
		if current_scene != null and current_scene.get("_hud") != null:
			current_scene._hud.pause_aus()
		paused = false
	warte -= dt / maxf(Engine.time_scale, 0.01)
	if warte > 0.0:
		return false
	schritt += 1
	warte = 3.5
	match schritt:
		1:
			pruefe("zwei Aufrufe im selben Bild", "ingame")
			change_scene_to_file("res://main.tscn")
		2:
			pruefe("Startmenü", "menue")
			current_scene._menue_gewaehlt(false)
		3:
			pruefe("Menü → Spiel", "ingame")
			current_scene._neustart()
		4:
			pruefe("Neustart über das Ladebild", "ingame")
			current_scene._zum_menue()
		5:
			pruefe("Spiel → Menü", "menue")
			current_scene._brakk_modus_gewaehlt()
		6:
			pruefe("Brakk-Modus hinein", "ingame")
			current_scene._zum_menue()
		7:
			pruefe("Brakk-Modus hinaus", "menue")
			for art: String in ["ingame", "menue", "ingame", "menue"]:
				Musik.spiele(self, art)
			warte = 2.5
		8:
			pruefe("viermal umgeschaltet im selben Bild", "menue")
			_spieler().seek(float(Musik.STUECKE["menue"]["ende"]) - 0.5)
			warte = 1.5
		9:
			var start := float(Musik.STUECKE["menue"]["start"])
			var pos := _spieler().get_playback_position()
			var ok := pos > start and pos < start + 2.0
			print("%s Schleife: kurz nach der Marke steht der Spieler bei %.2f s" % ["OK  " if ok else "FEHL", pos])
			if not ok:
				fehler.append("Schleife")
			pruefe("nach der Schleife", "menue")
			print("TEST MUSIK OK" if fehler.is_empty() else "TEST MUSIK: %d Fehler: %s" % [fehler.size(), str(fehler)])
			quit(0 if fehler.is_empty() else 1)
	return false
