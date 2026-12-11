extends SceneTree
## Bilder von Paul im Brakk-Modus classic (EgoPaul, Third-Person über HeldSchulter).
##   TD_OFFLINE=1 godot --path . -s werkzeuge/paul_schulterfenster.gd -- <ordner> [p2|p3|p4]
## Mit „p4“: Ego-Hände (stehen, Münzwurf, Koffer-Zauber) und die Zielvorschau je Zauberart (Fläche, Geschoss, Kette,
## Relais mit Silhouette, Tausch, Spiegelkabinett, außer Reichweite) von hinten und aus der Ego-Sicht.
## Mit „p5“: Zielmodus [R] (Fläche, Geschoss, Ego), Leiste mit Symbolen, großer Zaubername mit Symbol, Übersicht [I]
## → Paul und das Übungsgelände mit vier Held-Knöpfen (Kapitel „Zaubern“).
## Mit „p6“: Spielautomat über Paul (dreht, Spannung, Jackpot, Kleiner Gewinn, Niete, QVX, Ego-Sicht).
## Mit „p3“: je ein Bild der zehn Zauber, dazu Einsatz verfehlt/gewonnen, Ringregen und der Kontakt-Hinweis.
## Mit „p2“: Silhouette (Relais-Hinweis, Relais, Echo, Band), Mischzauber und Multicast an der Silhouette.
## Paul startet von hinten; nacheinander: Blickrichtungen, Laufen, Münzwurf (Wurfbild mit Münze im Flug),
## Zauber (Koffer oben, Walzen drehen), Jackpot (Walzen stehen, Goldregen), Bannkreis, Blink mit Silhouette, Ego-Sicht.

var spiel: Node
var ordner := "user://paul"
var warte := 30
var t := -1.0
var n := 0
var slot := -1
var gegner_da := false
var nach_slot := -1               # P3: Nacharbeit im Slot (Einsatz abkürzen) schon erledigt
const SLOT := 2.0
## [Name, Gier, Nick, Third-Person, Seite (-1/0/1 laufen), Aktion, Foto nach … s]
var plan := [
	["tp_west", PI / 2.0, -0.05, true, 0, "", 0.6],
	["tp_west_runter", PI / 2.0, -0.45, true, 0, "", 0.6],
	["tp_nord", 0.0, -0.1, true, 0, "", 0.6],
	["tp_lauf_rechts", PI / 2.0, -0.1, true, 1, "", 0.6],
	["tp_wurf", PI / 2.0, -0.08, true, 0, "wurf", 0.2],
	["tp_wurf_spaet", PI / 2.0, -0.08, true, 0, "wurf", 0.3],
	["tp_zauber", PI / 2.0, -0.25, true, 0, "zauber", 0.5],
	["tp_jackpot", PI / 2.0, -0.25, true, 0, "jackpot", 1.8],
	["tp_bannkreis", PI / 2.0, -0.3, true, 0, "bannkreis", 1.0],
	["tp_blink", PI / 2.0, -0.12, true, 0, "blink", 0.25],
	["ego_west", PI / 2.0, -0.05, false, 0, "", 0.6],
]
const PLAN_P2 := [
	["p2_relais_hinweis", PI / 2.0, -0.3, true, 0, "relais_hinweis", 0.8],
	["p2_relais", PI / 2.0, -0.3, true, 0, "relais", 1.5],
	["p2_echo_band", PI / 2.0, -0.3, true, 0, "echo", 1.2],
	["p2_falschgeld", PI / 2.0, -0.25, true, 0, "falschgeld", 1.9],
	["p2_koeder_hinweis", PI / 2.0, -0.3, true, 0, "koeder_hinweis", 0.8],
	["p2_schmiergeld", PI / 2.0, -0.3, true, 0, "schmiergeld", 1.3],
	["p2_inflation", PI / 2.0, -0.08, true, 0, "inflation", 0.66],
	["p2_zaubertrick", PI / 2.0, -0.2, true, 0, "zaubertrick", 0.8],
	["p2_multicast", PI / 2.0, -0.3, true, 0, "multicast", 1.95],
]
const PLAN_P3 := [
	["p3_goldregen", PI / 2.0, -0.3, true, 0, "z_QQQ", 1.0],
	["p3_gluecksbombe", PI / 2.0, -0.2, true, 0, "z_XXX", 1.1],
	["p3_bannkreis", PI / 2.0, -0.3, true, 0, "z_VVV", 1.0],
	["p3_falschgeld", PI / 2.0, -0.25, true, 0, "z_QQX", 1.9],
	["p3_schmiergeld", PI / 2.0, -0.3, true, 0, "z_QQV", 1.3],
	["p3_inflation", PI / 2.0, -0.08, true, 0, "z_QXX", 0.66],
	["p3_zaubertrick", PI / 2.0, -0.2, true, 0, "zaubertrick", 0.8],
	["p3_einsatz", PI / 2.0, -0.3, true, 0, "einsatz", 1.2],
	["p3_einsatz_verfehlt", PI / 2.0, -0.3, true, 0, "einsatz_verfehlt", 1.15],
	["p3_einsatz_gewonnen", PI / 2.0, -0.3, true, 0, "einsatz_gewonnen", 1.1],
	["p3_spiegel", PI / 2.0, -0.2, true, 0, "spiegel", 1.0],
	["p3_jackpot_minis", PI / 2.0, -0.3, true, 0, "qvx", 1.45],
	["p3_ringregen", PI / 2.0, -0.3, true, 0, "ringregen", 1.9],
	["p3_kontakt", PI / 2.0, -0.15, true, 0, "kontakt", 0.6],
]
const PLAN_P4 := [
	["p4_ego_haende", PI / 2.0, -0.05, false, 0, "", 0.6],
	["p4_ego_muenzwurf", PI / 2.0, -0.08, false, 0, "wurf_ego", 0.14],
	["p4_ego_koffer", PI / 2.0, -0.2, false, 0, "zauber_ego", 0.56],
	["p4_ego_zaubername", PI / 2.0, -0.2, false, 0, "zauber_ego", 1.0],
	["p4_tp_flaeche", PI / 2.0, -0.3, true, 0, "v_QQQ", 0.8],
	["p4_tp_geschoss", PI / 2.0, -0.2, true, 0, "v_XXX", 0.8],
	["p4_tp_kette", PI / 2.0, -0.08, true, 0, "v_QXX", 0.8],
	["p4_tp_relais", PI / 2.0, -0.3, true, 0, "v_relais", 0.9],
	["p4_tp_tausch", PI / 2.0, -0.2, true, 0, "v_tausch", 0.8],
	["p4_tp_spiegel", PI / 2.0, -0.2, true, 0, "v_spiegel", 0.8],
	["p4_tp_weit", PI / 2.0, 0.3, true, 0, "v_QQV", 0.8],
	["p4_ego_flaeche", PI / 2.0, -0.3, false, 0, "v_VVV", 0.8],
	["p4_ego_geschoss", PI / 2.0, -0.2, false, 0, "v_QQX", 0.8],
	["p4_ego_relais", PI / 2.0, -0.3, false, 0, "v_relais", 0.9],
]

const PLAN_P5 := [
	["p5_ziel_flaeche", PI / 2.0, -0.3, true, 0, "ziel_QQQ", 0.8],
	["p5_ziel_geschoss", PI / 2.0, -0.2, true, 0, "ziel_XXX", 0.8],
	["p5_ziel_ego", PI / 2.0, -0.3, false, 0, "ziel_VVV", 0.8],
	["p5_leiste_symbole", PI / 2.0, -0.1, true, 0, "leiste_QQX", 0.6],
	["p5_zaubername", PI / 2.0, -0.25, true, 0, "zauber", 0.45],
	["p5_uebersicht_paul", PI / 2.0, -0.1, true, 0, "uebersicht", 1.2],
	["p5_uebungsgelaende", PI / 2.0, -0.1, true, 0, "hilfe", 1.6],
]
const PLAN_P6 := [
	["p6_automat_dreht", PI / 2.0, -0.25, true, 0, "jackpot", 0.35],
	["p6_automat_spannung", PI / 2.0, -0.25, true, 0, "jackpot", 1.05],
	["p6_automat_jackpot", PI / 2.0, -0.25, true, 0, "jackpot", 1.95],
	["p6_automat_klein", PI / 2.0, -0.25, true, 0, "klein", 1.9],
	["p6_automat_niete", PI / 2.0, -0.25, true, 0, "niete", 1.2],
	["p6_automat_qvx", PI / 2.0, -0.3, true, 0, "ringregen", 1.95],
	["p6_automat_ego", PI / 2.0, -0.1, false, 0, "jackpot", 1.95],
	["p6_leiste_koffer", PI / 2.0, -0.1, true, 0, "leiste_", 0.6],
]


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	ordner = a[0] if a.size() > 0 else ordner
	if a.size() > 1 and a[1] == "p2":
		plan = PLAN_P2
	if a.size() > 1 and a[1] == "p3":
		plan = PLAN_P3
	if a.size() > 1 and a[1] == "p4":
		plan = PLAN_P4
	if a.size() > 1 and a[1] == "p6":
		plan = PLAN_P6
	if a.size() > 1 and a[1] == "p5":
		plan = PLAN_P5
		Profil.code_einloesen("allesfrei")   # Paul in der Übersicht (eigener Benutzerordner)
	DirAccess.make_dir_recursive_absolute(ordner)
	DisplayServer.window_set_size(Vector2i(1280, 720))
	Engine.max_fps = 30
	seed(7)
	Nemesis.datei = "user://nemesis_test.json"
	Werte.setze_anfuehrer("paul")
	BrakkTutorial.erzwingen = false
	var main_skript: GDScript = load("res://scripts/main.gd")
	main_skript.set("naechster_start", "brakk")
	spiel = load("res://main.tscn").instantiate()
	root.add_child(spiel)
	spiel.protokoll_an = false


func _process(dt: float) -> bool:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if paused:
		var h: Variant = spiel.get("_hud")
		if h != null:
			h.pause_aus()
		paused = false
	if warte > 0:
		warte -= 1
		return false
	var ego: EgoModus = spiel.ego
	if ego == null or not (ego.kit is EgoPaul):
		return false
	if spiel.tutorial is BrakkTutorial and not gegner_da:
		(spiel.tutorial as BrakkTutorial).queue_free()
		spiel.tutorial = null
	if t < 0.0:
		t = 0.0
	t += dt
	if t < 6.0:
		return false
	var kit: EgoPaul = ego.kit
	ego.brakk.fortschritt.stufe = 10
	if not gegner_da:
		gegner_da = true
		_gegner(ego)
	var i := int((t - 6.0) / SLOT)
	if i >= plan.size():
		print("PAUL fertig: %d Bilder" % n)
		quit(0)
		return false
	var p: Array = plan[i]
	var im_slot := t - 6.0 - i * SLOT
	ego.gier = float(p[1])
	ego.nick = float(p[2])
	ego.brakk.leben = ego.brakk.max_leben
	if bool(p[3]) != ego.schulter_an():
		ego.schulter.umschalten()
	var spaet := str(p[5]) in ["relais_hinweis", "relais", "koeder_hinweis", "v_relais"]   # erst wenn die Kamera steht
	if i != slot and (not spaet or im_slot >= 0.4):
		slot = i
		_aktion(ego, kit, str(p[5]))
	if i != nach_slot and im_slot >= 0.9 and str(p[5]) in ["einsatz_verfehlt", "einsatz_gewonnen"]:
		nach_slot = i
		for e: Dictionary in kit.zauber.misch.einsaetze:   # die Wette sofort entscheiden
			if str(p[5]) == "einsatz_gewonnen":
				e["kills"] = int(Werte.PAUL_EGO["einsatz"]["kills"])
			else:
				e["rest"] = 0.01
	if ego.schulter_an():
		var s := int(p[4])
		ego._geht = s != 0
		ego._seit = float(s)
	if i == n and im_slot > float(p[6]):
		root.get_texture().get_image().save_png("%s/%02d_%s.png" % [ordner, n, str(p[0])])
		print("PAUL Bild ", p[0], " Kamera ", ego.hd.kamera.position, " Paul ", ego._fuss3d(), " Jetons ", kit.jetons)
		n += 1
	return false


## Drei stehende Gegner vor Paul (Blick nach Westen), damit Münze, Bombe und Bannkreis etwas treffen.
func _gegner(ego: EgoModus) -> void:
	var karte: Karte = spiel.karte
	var start := karte.zelle_bei(ego._fuss2d())
	for k in 3:
		var g := Gegner.new()
		spiel.figuren.add_child(g)
		g.start(spiel, karte, "hund", 1.0, start, karte.erstes_ziel())
		spiel.gegner.append(g)
		g.position = ego._fuss2d() + Vector2(-(3.5 + k * 0.6) * Werte.ZELLE, (k - 1) * 0.5 * Werte.ZELLE)
		g.set_process(false)
		g.set_physics_process(false)
		g.max_leben = 1e9
		g.leben = 1e9


## Silhouette `seite` Felder quer zum Blick, `vor` Felder voraus (oder am Zielpunkt, wenn `am_ziel`).
func _silhouette(ego: EgoModus, kit: EgoPaul, vor: float, seite: float, am_ziel := false) -> void:
	for s in kit.silhouetten:
		s.weg()
	kit.silhouetten.clear()
	var r := Vector2(ego._rechts().x, ego._rechts().z).normalized()
	var v := Vector2(r.y, -r.x)
	var p := kit.ziel_boden(9.0) if am_ziel else ego._fuss2d() + (v * vor + r * seite) * Werte.ZELLE
	kit.silhouette_setzen(ego._zu3d(p, 0.0), 8.0)


func _zaubere(kit: EgoPaul, slots: Array[String], saat := 3) -> void:
	kit.zauber.slots = slots
	kit.zauber.rng.seed = saat
	kit.jetons = 12
	kit.zauber.zaubern()


## QVX-Startwert: drei gleiche Walzen (`drei`) oder nicht – wie in paultest_ego.
func _qvx_saat(kit: EgoPaul, drei: bool) -> int:
	for s in range(1, 2000):
		kit.zauber.rng.seed = s
		kit.zauber.rolle_walzen("V", false)
		var w: Array[String] = []
		for k in 3:
			w.append(["Q", "X", "V"][kit.zauber.rng.randi_range(0, 2)])
		if (w.count(w[0]) == 3) == drei:
			return s
	return 1


func _ohne_silhouette(kit: EgoPaul) -> void:
	for s in kit.silhouetten:
		s.weg()
	kit.silhouetten.clear()


func _aktion(ego: EgoModus, kit: EgoPaul, was: String) -> void:
	kit.zauber.abkling = 0.0
	if was.begins_with("z_"):   # P3: reiner Zauber ohne Silhouette
		kit.zauber.beenden()
		_ohne_silhouette(kit)
		var sl: Array[String] = []
		for c in was.substr(2):
			sl.append(c)
		_zaubere(kit, sl, 2)
		return
	if was.begins_with("ziel_") or was.begins_with("leiste_"):   # P5: Zielmodus offen bzw. nur die Leiste
		kit.zauber.beenden()
		_ohne_silhouette(kit)
		var sl5: Array[String] = []
		for c in was.substr(was.find("_") + 1):
			sl5.append(c)
		kit.zauber.slots = sl5
		kit.jetons = 12
		kit.zielt = was.begins_with("ziel_")
		return
	if was == "uebersicht":
		var lx: Lexikon = spiel._lexikon
		if not lx.visible:
			lx.umschalten()
		lx._reiter = 9   # Paul
		lx._wahl[9] = 7   # erste der zehn Kombinationen (Goldregen)
		return
	if was == "hilfe":
		spiel._lexikon.visible = false
		var tut := BrakkTutorial.new()   # nur damit das Hilfe-Fenster den Übungsgelände-Streifen zeigt
		spiel.tutorial = tut
		BrakkHilfe.oeffne(spiel)
		ego.hilfe._waehle(1, false)
		ego.hilfe._gezeigt = 10000.0
		ego.hilfe._text.visible_characters = -1
		return
	if was.begins_with("v_"):   # P4: Zielvorschau, nicht zaubern
		kit.zauber.beenden()
		_ohne_silhouette(kit)
		var art := was.substr(2)
		match art:
			"relais":
				_silhouette(ego, kit, 0.0, 0.0, true)
				art = "QQQ"
			"tausch":
				_silhouette(ego, kit, 3.0, 2.0)
				art = "VXX"
			"spiegel":
				_silhouette(ego, kit, 2.0, 0.0)
				art = "VVX"
		var sl: Array[String] = []
		for c in art:
			sl.append(c)
		kit.zauber.slots = sl
		return
	match was:
		"wurf_ego":
			kit.zauber.beenden()
			kit._wurf_los = float(Werte.PAUL_EGO["muenze"]["los"])
			kit.haende.wurf()
		"zauber_ego":
			kit.zauber.beenden()
			_zaubere(kit, ["Q", "Q", "X"])
		"einsatz", "einsatz_verfehlt", "einsatz_gewonnen":
			kit.zauber.beenden()
			_ohne_silhouette(kit)
			_zaubere(kit, ["Q", "V", "V"])
		"spiegel":
			kit.zauber.beenden()
			_silhouette(ego, kit, 3.0, 0.0)
			_zaubere(kit, ["V", "V", "X"])
		"qvx":
			kit.zauber.beenden()
			_ohne_silhouette(kit)
			_zaubere(kit, ["Q", "V", "X"], _qvx_saat(kit, false))
		"ringregen":
			kit.zauber.beenden()
			kit.f().ringe.assign(["markierung", "brandfeld", "durchschuss", "laser"])
			_zaubere(kit, ["Q", "V", "X"], _qvx_saat(kit, true))
		"kontakt":
			kit.zauber.beenden()
			var r := Vector2(ego._vorne().x, ego._vorne().z).normalized()
			var b := kit.zauber.geschoss("bombe", ego._fuss2d() + r * 2.0 * Werte.ZELLE, r, 0.05, 20.0, 1.0, false, PaulZauber.bild("bombe"), 0.4)
			b["p"] = ego._fuss2d() + r * 2.0 * Werte.ZELLE
		"relais_hinweis":
			_silhouette(ego, kit, 0.0, 0.0, true)
			kit.zauber.slots = ["V", "V", "V"]
		"relais":
			_silhouette(ego, kit, 0.0, 0.0, true)
			_zaubere(kit, ["V", "V", "V"])
		"echo":
			kit.zauber.misch.runde_ende()
			_silhouette(ego, kit, 2.0, 2.5)
			_zaubere(kit, ["Q", "Q", "Q"])
		"falschgeld":
			for s in kit.silhouetten:
				s.weg()
			kit.silhouetten.clear()
			_zaubere(kit, ["Q", "Q", "X"])
		"koeder_hinweis":
			_silhouette(ego, kit, 0.0, 0.0, true)
			kit.zauber.slots = ["Q", "Q", "X"]
		"schmiergeld":
			kit.zauber.misch.runde_ende()
			_silhouette(ego, kit, 1.0, -2.5)
			_zaubere(kit, ["Q", "Q", "V"])
		"inflation":
			_silhouette(ego, kit, 3.5, 2.0)
			_zaubere(kit, ["X", "X", "Q"])
		"zaubertrick":
			kit.zauber.beenden()
			_silhouette(ego, kit, 3.0, 0.5)
			_zaubere(kit, ["V", "X", "X"])
		"multicast":
			_silhouette(ego, kit, 1.5, -3.0)
			for s in range(1, 2000):
				kit.zauber.rng.seed = s
				if kit.zauber.rolle_walzen("V", true).count("V") == 3:
					_zaubere(kit, ["V", "V", "V"], s)
					break
		"wurf":
			ego.schulter.aktion("wurf", float(Werte.PAUL_EGO["muenze"]["wurf"]))
			kit._wurf_los = float(Werte.PAUL_EGO["muenze"]["los"])
		"zauber":
			kit.zauber.slots = ["X", "X", "X"]
			kit.zauber.rng.seed = 1
			kit.zauber.zaubern()
		"jackpot":
			kit.zauber.beenden()
			kit.jetons = 12
			for s in range(1, 2000):
				kit.zauber.rng.seed = s
				if kit.zauber.rolle_walzen("Q", true).count("Q") == 3:
					kit.zauber.rng.seed = s
					break
			kit.zauber.slots = ["Q", "Q", "Q"]
			kit.zauber.zaubern()
		"niete":
			kit.zauber.beenden()
			for s in range(1, 2000):
				kit.zauber.rng.seed = s
				if kit.zauber.rolle_walzen("X", true).count("X") < 2:
					kit.zauber.rng.seed = s
					break
			kit.zauber.slots = ["X", "X", "X"]
			kit.zauber.zaubern()
		"klein":
			kit.zauber.beenden()
			for s in range(1, 2000):
				kit.zauber.rng.seed = s
				if kit.zauber.rolle_walzen("Q", true).count("Q") == 2:
					kit.zauber.rng.seed = s
					break
			kit.zauber.slots = ["Q", "Q", "Q"]
			kit.zauber.zaubern()
		"bannkreis":
			kit.zauber.slots = ["V", "V", "V"]
			kit.zauber.rng.seed = 1
			kit.zauber.zaubern()
		"blink":
			kit._blink_rest = 0.0
			ego._lauf = Vector2(ego._rechts().x, ego._rechts().z) * 3.0   # zur Seite – die Silhouette bleibt im Bild
			kit.blink()
