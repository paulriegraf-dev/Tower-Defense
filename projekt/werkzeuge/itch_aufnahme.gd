extends SceneTree
## Aufnahmen für die itch-Seite (Titelbild, Screenshots, GIFs, Trailer): stellt eine Lage immer gleich her (fester
## Samen, glaubwürdige Leben und Gold, gebaute Serpentine) und spielt ein festes Drehbuch ab – Kamera, Welle, Fähigkeiten.
## Ändert keinen Spielcode; schreibt nichts online (TD_OFFLINE) und nichts in partien/ (Labor.sperren).
##   TD_OFFLINE=1 TD_SPRACHE=en godot --path . --windowed --resolution 1920x1080 --fixed-fps 60 [--write-movie <x>.avi]
##     -s werkzeuge/itch_aufnahme.gd -- <lage> <ordner> [ohnehud]
## Lagen: normal (R14, Serpentine, Elite-Boss), bau (Mauer ziehen, Weg biegt um), bruch (Bohrmeister sprengt Wälle),
##        ego (Brakk landet, springt auf die Mauer, Lichtsäule), paul (Schulter, Jackpot mit Multicast),
##        b24 (Befehl 24, Boss mit Namensschild), menue (Startmenü Klippe), wahl (Anführerwahl).
## Standbilder landen als <ordner>/<lage>_<name>.png; „MARKE <name> bild=<n>“ im Protokoll nennt die Bildnummer im
## Film (zum Schneiden: Sekunde = n / 60).
## Der Movie Writer nimmt in Projektgröße (1280×720) auf. Für 1920×1080 vorübergehend eine `override.cfg` neben
## project.godot legen (nicht committen) mit: [display] window/size/window_width_override=1920,
## window/size/window_height_override=1080, window/size/borderless=true; [editor] movie_writer/mjpeg_quality=0.96.

const SAMEN := 4242
## Serpentine im Feld 3..15 (Basis auf 16,3): Spalte -> [von Zeile, bis Zeile]; die Lücken wechseln oben/unten.
const MAUERN := {5: [0, 11], 8: [2, 13], 11: [0, 11], 14: [2, 13]}
## T-Stücke an den Biegungen: Querstück neben dem Wallende, darauf ein Geschützturm.
const TURM_ENDEN := [Vector2i(5, 11), Vector2i(8, 2), Vector2i(11, 11)]

var lage := "normal"
var ordner := "user://itch"
var mit_hud := true
var spiel: Node
var bot: BotApi
var ego: EgoModus
var menue: Startmenue
var bereit_bild := -1            # Bildnummer, ab der das Drehbuch zählt
var drehbuch: Array = []         # [Bild nach bereit, Callable]
var _i := 0
var _gehalten := ""
var _halten_bis := 0
var _zielen := false
var _kamera_fahrt: Dictionary = {}
var _vorbereitet := false
var _warte_auf_boss := false
var _boss_ab := -1   # {von: Vector3, nach: Vector3, ab: int, dauer: int}


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	if a.size() > 0:
		lage = a[0]
	if a.size() > 1:
		ordner = a[1]
	mit_hud = not a.has("ohnehud")
	DirAccess.make_dir_recursive_absolute(ordner)
	Online.gesperrt = true
	BrakkTutorial.erzwingen = false
	Nemesis.datei = "user://nemesis.json"
	if DisplayServer.get_name() != "headless":
		DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, true)
	match lage:
		"menue", "wahl":
			Profil.setze_einstellung("pe_menue", true)
			Profil.setze_gefragt()
			menue = Startmenue.new()
			menue.maus_test = Vector2(-50, -50)
			root.add_child(menue)
		"ego", "paul":
			Werte.setze_anfuehrer("paul" if lage == "paul" else "brakk")
			Profil.setze_einstellung("perspektive_brakk", "ego")
			Profil.setze_einstellung("perspektive_paul", "schulter")
			_starte("brakk", "paulland")
		"b24":
			# Boss-Arena aus Befehl 24: Duell mit einem benannten Technogunner (Name aus nemesis.json)
			Werte.setze_anfuehrer("brakk")
			Werte.lade_karte(Werte.ORDER24_KARTE_NAME)
			BrakkBossarena.laeuft = true
			BrakkBossarena.wahl = {"boss": "technogunner", "stufe": 8, "ringe": "standard",
				"frei": [["laser", 1], ["markierung", 1], ["feuerteam", 1]], "ladungen": 1, "phase2": false, "klon": false}
			_starte("normal", Werte.ORDER24_KARTE_NAME)
		_:
			Werte.setze_anfuehrer("brakk")
			_starte("normal", "paulland")
	_plane()
	drehbuch.sort_custom(func(x: Array, y: Array) -> bool: return int(x[0]) < int(y[0]))


func _starte(art: String, karte_name: String) -> void:
	Labor.sperren()
	Werte.herausforderung = "elitewellen" if art == "normal" and lage != "b24" else ""   # Elite-Akte ab R11 (Boss in R14)
	Zufall.gewuenscht = SAMEN
	OS.set_environment("TD_KARTE_NAME", karte_name)
	var skript: GDScript = load("res://scripts/main.gd")
	skript.set("naechster_start", art)
	skript.set("ohne_spuren", true)
	spiel = load("res://main.tscn").instantiate()
	root.add_child(spiel)
	spiel.protokoll_an = false
	bot = BotApi.new(spiel)


# ------------------------------------------------------------------ Ablauf

func _ist_bereit() -> bool:
	if menue != null:
		return Engine.get_process_frames() > 30
	if spiel == null or not spiel.is_node_ready() or spiel.karte == null or spiel.welle < 1:
		return false
	if lage == "b24":
		ego = spiel.get("ego")
		return ego != null and spiel.order24 != null and spiel.order24.herausforderer != null and Ladebild._aktiv == null
	if lage in ["ego", "paul"]:
		ego = spiel.get("ego")
		return ego != null and ego.brakk != null and Ladebild._aktiv == null and not ShaderHalter.laeuft()
	return spiel.phase == 0 and Ladebild._aktiv == null


func _process(_dt: float) -> bool:
	if paused and spiel != null:
		var h: Variant = spiel.get("_hud")
		if h != null and h.has_method("pause_aus"):
			h.pause_aus()
		paused = false
	if spiel != null:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if not _vorbereitet and spiel != null and spiel.is_node_ready() and spiel.karte != null and lage in ["ego", "paul"]:
		_vorbereitet = true
		_vorbereiten_ego()
	if bereit_bild < 0:
		if not _ist_bereit():
			return false
		bereit_bild = Engine.get_process_frames()
		_marke("bereit")
	var n := Engine.get_process_frames() - bereit_bild
	if _gehalten != "" and n >= _halten_bis:
		ego._aktion(_gehalten, false)
		_gehalten = ""
	if _zielen:
		_ziele()
	if lage == "b24" and ego != null:
		_boss_duell()
	if _warte_auf_boss:
		_folge_boss()
	_fahre(n)
	if spiel != null and spiel.kommandant != null:
		spiel.kommandant.leben = spiel.kommandant.max_leben   # Aufnahme: Held fällt nicht
	if _leben_fest > 0:
		spiel.leben = _leben_fest
	while _i < drehbuch.size() and n >= int(drehbuch[_i][0]):
		(drehbuch[_i][1] as Callable).call()
		_i += 1
	return false


func _marke(name: String) -> void:
	print("MARKE %s bild=%d" % [name, Engine.get_frames_drawn()])


func _bild(name: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	root.get_texture().get_image().save_png(ordner.path_join("%s_%s.png" % [lage, name]))
	_marke("bild_" + name)


func _bei(sek: float, f: Callable) -> void:
	drehbuch.append([int(roundf(sek * 60.0)), f])


func _ende() -> void:
	_marke("ende")
	quit(0)


# ------------------------------------------------------------------ Bausteine

func _hud_zeigen(an: bool) -> void:
	var h: Variant = spiel.get("_hud")
	if h is CanvasLayer:
		(h as CanvasLayer).visible = an
	if not an:   # auch die Anzeigen der Ego-Sicht (eigene CanvasLayer)
		for c: Node in get_root().find_children("*", "CanvasLayer", true, false):
			(c as CanvasLayer).visible = false


## Kamera der Draufsicht: Blickpunkt (Felder) und Zoom-Anteil 0 (ganze Karte) .. 1 (nah); sofort oder als weiche Fahrt über `sek`.
func _kamera(cx: float, cz: float, zoom: float, sek: float = 0.0) -> void:
	var hd: Variant = spiel.get("hd")
	if hd == null:
		print("FEHLT hd-Kamera")
		return
	if sek <= 0.0:
		hd._tcx = cx
		hd._cx = cx
		hd._tcz = cz
		hd._cz = cz
		hd._tz = lerpf(hd._z_min, 1.0, zoom)
		hd._z = hd._tz
		_kamera_fahrt = {}
		return
	_kamera_fahrt = {"von": Vector3(hd._tcx, hd._tcz, hd._tz), "nach": Vector3(cx, cz, lerpf(hd._z_min, 1.0, zoom)),
		"ab": Engine.get_process_frames() - bereit_bild, "dauer": int(sek * 60.0)}


func _fahre(n: int) -> void:
	if _kamera_fahrt.is_empty():
		return
	var t := clampf(float(n - int(_kamera_fahrt["ab"])) / float(_kamera_fahrt["dauer"]), 0.0, 1.0)
	t = t * t * (3.0 - 2.0 * t)
	var p: Vector3 = (_kamera_fahrt["von"] as Vector3).lerp(_kamera_fahrt["nach"], t)
	var hd: Variant = spiel.get("hd")
	hd._tcx = p.x
	hd._tcz = p.y
	hd._tz = p.z
	if t >= 1.0:
		_kamera_fahrt = {}


## Serpentine mit T-Stücken und Geschütztürmen an den Biegungen, zwei Fabriken mit Truppen, Brakk an der Basis.
## `bis` begrenzt die Zahl der Mauerfelder (für das schrittweise Ziehen).
func _baue_labyrinth(mit_tuermen: bool = true) -> void:
	spiel.budget = 99999
	for x: int in MAUERN:
		for y in range(MAUERN[x][0], MAUERN[x][1] + 1):
			_wall(Vector2i(x, y))
	if mit_tuermen:
		_tuerme()


func _tuerme() -> void:
	for z: Vector2i in TURM_ENDEN:
		_wall(z + Vector2i(-1, 0))
		_wall(z + Vector2i(1, 0))
		var r := bot.baue(z, "turm")
		for i in 2:
			bot.aufwerten(z)
		print("TURM %s %s" % [z, r.get("form", r["grund"])])


func _wall(z: Vector2i) -> void:
	if spiel.karte.inhalt(z) == Karte.WALL:
		return
	var r := bot.baue(z, "wall")
	if not r["ok"]:
		print("MAUER %s: %s" % [z, r["grund"]])


func _truppen() -> void:
	for f: Array in [[Vector2i(19, 6), "technogunner"], [Vector2i(19, 10), "scharfschuetze"]]:
		var z: Vector2i = f[0]
		var r := bot.baue(z, "fabrik")
		if r["ok"]:
			bot.fabrik_einheit(z, str(f[1]))
			bot.aufwerten(z)
		print("FABRIK %s %s" % [z, r])


var _leben_fest := -1


## Glaubwürdige Anzeige statt Cheat-Werten; die Leben bleiben in der Aufnahme fest (keine Niederlage mitten im Film).
func _glaubwuerdig(leben: int, gold: int) -> void:
	spiel.leben = leben
	spiel.budget = gold
	_leben_fest = leben


## Elite-Akte festlegen (R11–14 = Akt 1, Boss in R14).
func _akte(typ: String) -> void:
	var ew: EliteWellen = spiel.elitewellen
	if ew == null:
		return
	ew.akte.assign([typ, "sani" if typ != "sani" else "schild"])
	ew.set("_akte_samen", -1)


func _schnell(faktor: float) -> void:
	Engine.time_scale = Werte.SPIELTEMPO * faktor


# ------------------------------------------------------------------ Drehbücher

func _plane() -> void:
	match lage:
		"normal":
			_bei(0.0, func() -> void:
				_akte("schild")
				spiel._setze_runde(14)
				_baue_labyrinth()
				_truppen()
				print("BRAKK ", bot.baue(Vector2i(16, 7), "kommandant"))
				_glaubwuerdig(11, 1385)
				_hud_zeigen(mit_hud))
			_bei(0.1, _kamera.bind(10.0, 7.0, 0.5))
			_bei(1.0, func() -> void: _bild("bau"))
			_bei(1.1, func() -> void:
				print("WELLE ", bot.welle_starten())
				_schnell(4.0))
			_bei(8.0, func() -> void:
				_schnell(1.0)
				_kamera(10.0, 7.0, 0.25))
			_bei(8.5, func() -> void:   # Film: langsame Fahrt von der ganzen Karte heran
				_marke("film_ab")
				_kamera(10.0, 7.0, 0.55, 12.0))
			for i in 8:
				_bei(10.0 + i * 3.0, _bild.bind("welle%d" % i))
			_bei(34.0, _ende)
		"bruch":
			_bei(0.0, func() -> void:
				_akte("sprenger")
				spiel._setze_runde(14)
				_baue_labyrinth()
				_truppen()
				_glaubwuerdig(9, 1120)
				_hud_zeigen(mit_hud))
			_bei(0.1, _kamera.bind(9.0, 7.6, 0.62))
			_bei(0.5, func() -> void:
				print("WELLE ", bot.welle_starten())
				_schnell(4.0)
				_warte_auf_boss = true)
			_bei(120.0, _ende)
		"bau":
			# Bauphase: zwei Mauern stehen, zwei weitere werden Feld für Feld gezogen – die Wegpfeile biegen sofort um;
			# dann die Welle (Zeitraffer bis die Gegner im Labyrinth sind), die Gegner laufen den Umweg.
			_bei(0.0, func() -> void:
				_akte("schild")
				spiel._setze_runde(12)
				spiel.budget = 99999
				for x: int in [5, 14]:
					for y in range(MAUERN[x][0], MAUERN[x][1] + 1):
						_wall(Vector2i(x, y))
				_truppen()
				_glaubwuerdig(13, 960)
				_hud_zeigen(mit_hud))
			_bei(0.1, _kamera.bind(9.5, 7.2, 0.62))
			var v := 5.0   # Meldungen vom Fabrikbau abklingen lassen
			_bei(v - 0.2, func() -> void:
				_bild("vorher")
				_marke("film_ab"))
			var k := 0
			for x: int in [8, 11]:
				var bereich: Array = MAUERN[x]
				var ys := range(bereich[0], bereich[1] + 1)
				if x == 8:
					ys.reverse()
				for y: int in ys:
					_bei(v + k * 0.1, _wall_gold.bind(Vector2i(x, y)))
					k += 1
				k += 4
			var fertig := v + k * 0.1
			_bei(fertig + 0.3, func() -> void:
				_tuerme()
				_glaubwuerdig(13, 960 - 10 * 24 - 3 * 120))
			_bei(fertig + 1.2, func() -> void:
				_bild("gezogen")
				_marke("gezogen"))
			_bei(fertig + 2.0, func() -> void:
				print("WELLE ", bot.welle_starten())
				_schnell(4.0)
				_marke("zeitraffer_ab"))
			_bei(fertig + 6.0, func() -> void:
				_schnell(1.0)
				_marke("umweg_ab"))
			for i in 4:
				_bei(fertig + 8.0 + i * 2.0, _bild.bind("umweg%d" % i))
			_bei(fertig + 18.0, _ende)
	if lage in ["ego", "paul"]:
		var paul := lage == "paul"
		_bei(0.0, func() -> void:
			_ego_bereit()
			_marke("landung_ab"))
		_bei(6.5, func() -> void:   # gelandet
			spiel._setze_runde(14)
			print("WELLE ", bot.welle_starten())
			_schnell(4.0))
		_bei(11.0, func() -> void:
			_schnell(1.0)
			_auf_mauer(Vector2i(11, 7) if not paul else Vector2i(8, 9), Vector2(-1, 0.3))
			_schulter(paul)
			_zielen = true
			if not mit_hud:
				_hud_zeigen(false)
			_marke("kampf_ab"))
		_bei(11.0, _taste.bind("links", 6.0))
		for i in 6:
			_bei(12.0 + i * 1.5, _bild.bind("kampf%d" % i))
		if paul:
			_bei(18.0, func() -> void:
				_zielen = false
				_paul_jackpot("QQQ"))
			for i in 6:
				_bei(18.3 + i * 0.4, _bild.bind("jackpot%d" % i))
			for k: int in 2:
				var kombi: String = ["QVX", "VVX"][k]
				_bei(24.0 + k * 5.0, _paul_jackpot.bind(kombi))
				for i in 4:
					_bei(24.3 + k * 5.0 + i * 0.5, _bild.bind("jackpot_%s%d" % [kombi, i]))
			_bei(34.0, _ende)
		else:
			_bei(18.0, func() -> void:
				_zielen = false
				_taste("X"))
			_bei(18.6, func() -> void:
				var g := _naechster_gegner()
				if g != null:
					ego.saeule._saeule_bestaetigen(g.position)
				print("SAEULE ", g != null))
			for i in 6:
				_bei(19.0 + i * 0.5, _bild.bind("saeule%d" % i))
			_bei(23.0, func() -> void: _taste("E"))
			_bei(23.6, _taste.bind("links", 0.1))
			for i in 4:
				_bei(24.0 + i * 0.6, _bild.bind("treppe%d" % i))
			_bei(27.0, func() -> void:
				_schulter(true)
				_zielen = true
				_taste("links", 4.0))
			for i in 4:
				_bei(28.0 + i * 0.8, _bild.bind("schulter%d" % i))
			_bei(32.0, _ende)
	if lage == "b24":
		_bei(0.0, func() -> void:
			_ego_bereit()
			_marke("arena_ab"))
		for i in 30:
			_bei(1.0 + i * 1.0, _bild.bind("einzug%02d" % i))
		_bei(90.0, _ende)
	match lage:
		"menue":
			_bei(1.0, func() -> void: _bild("haupt"))
			_bei(1.1, func() -> void: menue._titel = false)
			_bei(3.0, func() -> void: _bild("haupt_ohne_titel"))
			_bei(3.1, func() -> void:   # nur die Bühne (Klippe, Brakk, Tal) ohne Menütext – für das Titelbild
				var vp: SubViewport = menue._buehne_vp
				vp.get_texture().get_image().save_png(ordner.path_join("menue_buehne.png"))
				print("BUEHNE ", vp.size))
			_bei(4.0, _ende)
		"wahl":
			_bei(0.5, func() -> void:
				menue._titel = false
				menue._zeige_anfuehrer("spielen", Callable()))
			for i in 4:
				_bei(1.5 + i * 1.5, func() -> void: menue._wahl = i)
				_bei(2.6 + i * 1.5, _bild.bind("anfuehrer%d" % i))
			_bei(8.5, _ende)


## Brakk-Mode: das Labyrinth steht schon, bevor der Held landet (die Landung ist Teil der Aufnahme).
func _vorbereiten_ego() -> void:
	_akte("schild")
	_baue_labyrinth()   # Runde 14 erst nach der Landung: ab Runde 2 landet der Held nur kurz (fortgesetzter Lauf)
	spiel.budget = 2150


func _ego_bereit() -> void:
	for nd: Node in root.find_children("*", "", true, false):
		if nd is BrakkTutorial:
			(nd as BrakkTutorial)._ablehnen()
	var f: Variant = ego.brakk.fortschritt
	if f != null:
		f.stufe = 9
		f.alle_frei = true
	ego.brakk.max_leben = maxf(ego.brakk.max_leben, 5000.0)


## Held oben auf ein Mauerfeld stellen, Blick in Richtung `blick` (Felder).
func _auf_mauer(z: Vector2i, blick: Vector2) -> void:
	ego.brakk.oben = true
	ego.brakk.posten_zelle = z
	ego.brakk.zustand = Einheit.Zustand.AUF_POSTEN
	ego.hoehe = ego.hd.H
	ego._setze_fuss(spiel.karte.mitte(z))
	var r := blick.normalized()
	ego.gier = atan2(-r.x, -r.y)
	ego.nick = -0.25


func _schulter(an: bool) -> void:
	if ego.schulter != null and ego.schulter.an != an:
		ego.schulter.umschalten()


func _paul_jackpot(kombi: String = "QQQ") -> void:
	var kit := ego.kit as EgoPaul
	if kit == null:
		print("FEHLT Paul-Kit")
		return
	var z := kit.zauber
	var el := PaulZauber.treffer_elemente(3, kombi, kombi[0])
	var chance := z.jackpot_chance(3, kombi)
	for saat in 2000:   # Startwert suchen, bei dem alle drei Walzen treffen (Jackpot mit Multicast)
		z.rng = RandomNumberGenerator.new()
		z.rng.seed = saat
		var hits := 0
		for e: String in z.rolle_walzen(el, chance):
			if el.contains(e):
				hits += 1
		if hits == 3:
			z.rng = RandomNumberGenerator.new()
			z.rng.seed = saat
			break
	z._ab = [0.0, 0.0, 0.0]
	z.slots.clear()
	for c in kombi:
		z.element(c)
	kit.r_taste()
	if kit.zielt:
		kit.zauber_setzen()
	print("JACKPOT ", z.jackpot)


func _wall_gold(z: Vector2i) -> void:
	var g: int = spiel.budget
	spiel.budget = 99999
	_wall(z)
	spiel.budget = g - 10


# ------------------------------------------------------------------ Ego

func _taste(t: String, halten_sek: float = 0.15) -> void:
	ego._aktion(t, true)
	_gehalten = t
	_halten_bis = Engine.get_process_frames() - bereit_bild + int(halten_sek * 60.0)


var _duell_ab := -1


## Befehl 24: sobald das Duell läuft, schaut Brakk zum Boss und feuert in Stößen (ruhige Kamera).
func _boss_duell() -> void:
	var h: NemesisHerausforderer = spiel.order24.herausforderer
	if h == null or h.einheit == null or not is_instance_valid(h.einheit):
		return
	var n := Engine.get_process_frames() - bereit_bild
	if _duell_ab < 0:
		if h.zustand == "duell" and h.einzug.is_empty():
			_duell_ab = n
			_marke("duell_ab")
		return
	var d := h.einheit.position - ego._fuss2d()
	if d.length() > 1.0:
		ego.gier = lerp_angle(ego.gier, atan2(-d.x, -d.y), 0.15)
		ego.nick = lerpf(ego.nick, -0.06, 0.15)
	var t := n - _duell_ab
	if t % 150 == 20:
		_taste("links", 1.4)
	if t % 60 == 0 and t <= 60 * 16:
		_bild("duell%02d" % (t / 60))
	if t == 60 * 17:
		_ende()


## Elite-Boss: bis zu seinem Auftritt im Zeitraffer, danach Echtzeit. Die Kamera steht still (GIF: wenig Änderung je Bild).
func _folge_boss() -> void:
	var b: Gegner = spiel.elitewellen.boss
	var n := Engine.get_process_frames() - bereit_bild
	if n % 600 == 0:
		var ew: EliteWellen = spiel.elitewellen
		print("BOSS? typ=%s bossrunde=%s boss_in=%.1f gegner=%d phase=%d welle=%d" % [ew.typ_der_runde(spiel.welle), ew.boss_runde(spiel.welle), ew._boss_in, spiel.gegner.size(), spiel.phase, spiel.welle])
	if b == null or not is_instance_valid(b):
		if _boss_ab >= 0 and n - _boss_ab > 120:
			_ende()
		return
	if _boss_ab < 0:
		_boss_ab = n
		_schnell(1.0)
		_marke("boss_ab")
	var t := n - _boss_ab
	if t % 90 == 30:
		_bild("boss%02d" % (t / 90))
	if t > 60 * 40:
		_ende()


func _naechster_gegner() -> Gegner:
	var beste: Gegner = null
	var d := INF
	for g: Gegner in spiel.gegner:
		if is_instance_valid(g) and g.position.distance_to(ego.brakk.position) < d:
			d = g.position.distance_to(ego.brakk.position)
			beste = g
	return beste


func _ziele() -> void:
	if ego == null or ego.hd == null:
		return
	var beste: Variant = null
	var d := INF
	for g: Gegner in spiel.gegner:
		if not is_instance_valid(g):
			continue
		var p3: Vector3 = ego._zu3d(g.position, 0.0)
		var dd := ego.hd.kamera.global_position.distance_to(p3)
		if dd < d:
			d = dd
			beste = p3 + Vector3(0, 0.4, 0)
	if beste == null:
		return
	var r := ego.hd.kamera.global_position.direction_to(beste)
	var ziel_gier := atan2(-r.x, -r.z)
	ego.gier = lerp_angle(ego.gier, ziel_gier, 0.12)   # ruhige Kamera: weich nachführen statt springen
	ego.nick = lerpf(ego.nick, asin(clampf(r.y, -1.0, 1.0)), 0.12)
