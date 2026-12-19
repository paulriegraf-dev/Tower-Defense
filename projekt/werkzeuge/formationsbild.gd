extends SceneTree
## Fensterbilder zu Aufstellungen und Helden-Pausen: je Runde die Bauphase mit Ansage und der Aufmarsch, dazu das Emblem
## mit laufender Pause und „bereit“, das Heldenmenü und eine Runde der Elitewellen. Nur zum Anschauen.
##   TD_OFFLINE=1 godot --path . --resolution 1920x1080 -s werkzeuge/formationsbild.gd -- <Ordner> <de|en> [2d|hd]

var s: Node
var ordner := ""
var sprache := "de"
var _an := false


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	ordner = a[0]
	sprache = a[1]
	if DisplayServer.get_screen_count() > 1:
		DisplayServer.window_set_current_screen(1)   # rechter Bildschirm
	AudioServer.set_bus_mute(0, true)
	OS.set_environment("TD_GRAFIK", "neu" if a.size() < 3 or a[2] == "2d" else "hd")


func _process(_d: float) -> bool:
	if not _an:
		_an = true
		_los()
	if s != null and s._hud != null:
		s._hud.pause_aus()
	return false


func warte(sek: float) -> void:
	await create_timer(sek, true, false, true).timeout


func foto(name: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(ordner.path_join("%s_%s.png" % [name, sprache]))
	print("BILD ", name)


func _leeren() -> void:
	s._schlange = []
	s._wurf_schlange = []
	for g in s.gegner.duplicate():
		s.gegner_entfernt(g)


func _los() -> void:
	Sprache.setze(sprache)
	BrakkTutorial.erzwingen = false
	var bot := BotApi.neue_partie(root, "brakk", 4711, "paulland")
	s = bot.spiel
	while not bot.bereit():
		await process_frame
	Sprache.setze(sprache)   # das Spiel liest beim Start die gespeicherte Sprache
	await warte(2.0)
	for r: int in [6, 7, 14]:
		s._setze_runde(r)
		await warte(2.5)
		await foto("r%02d_bau" % r)
		bot.welle_starten()
		for i in 600:
			await warte(0.05)
			if s.gegner.size() >= (6 if r != 6 else 7) and s.gegner[0].position.x > Werte.ZELLE * (Werte.ZONE_SPALTEN + 1):
				break
		await foto("r%02d_marsch" % r)
		_leeren()
		await warte(1.5)
		while s.phase != 0:
			s.phase = 0
	s._setze_runde(9)
	s.budget = 5000
	bot.baue(Vector2i(16, 4), "kommandant")
	var k: Kommandant = s.kommandant
	k.stufen.setze(4)
	k.stufe_anwenden()
	await warte(1.0)
	s.held_steuerung.waehle()
	s._hud.held_menue.zeige_karten()
	await warte(0.8)
	await foto("held_menue")
	bot.welle_starten()
	await warte(6.0)
	await foto("held_bereit")
	for t: String in ["q", "e"]:
		k.kit.set(t + "_rest", 24.0 if t == "q" else 37.0)
	await warte(0.4)
	await foto("held_pause")
	k.kit.q_rest = 0.15
	await warte(0.25)
	await foto("held_wieder_bereit")
	s._hud.held_menue.visible = false
	s.held_steuerung.waehle_ab()
	_leeren()
	s.phase = 0
	s.herausforderung = "elitewellen"
	s.elitewellen.akte.assign(["schild", "sprenger"])
	s._setze_runde(14)
	await warte(2.0)
	await foto("ew_bau")
	s.elitewellen.sandbox_typ = "schild"
	s.elitewellen.sandbox_form = 4
	bot.welle_starten()
	for i in 1200:
		await warte(0.05)
		if s.elitewellen.boss != null and s.elitewellen.boss.position.x > Werte.ZELLE * (Werte.ZONE_SPALTEN + 1):
			break
	await warte(3.0)   # das Banner ist vorbei
	await foto("ew_boss")
	quit()
