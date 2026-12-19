class_name Hangar
extends CanvasLayer
## Hangar des Technoclan – die Benannten aus nemesis.json als Figuren in Reihen nach Rang, wie die
## Armee-Ansicht aus „Mordors Schatten“. Vorn Rang 1, dahinter Rang 2 und 3; Rang 4 und der Herausforderer (hat noch
## keiner den Titel: der mit der besten Bilanz) stehen auf dem Podest. Versetzte stehen grau am Rand, Ausgeschaltete sind ein leerer
## Platz mit Namensschild. Klick oder Pfeiltasten wählen: Die Figur tritt vor, die Kamera fährt heran, rechts die Karte.
## Erreichbar aus dem Startmenü und aus dem Bericht. Liest nur – kein Spielzustand wird verändert.
## Sonde 7 tritt einmal je Spielstart auf (hangar_sonde.gd) – das Tor hinter dem Podest öffnet sich, sie
## landet oben, die Reihen salutieren. Degradierte (intern „versetzt“) stehen grau am Rand; ein Klick zeigt ihr Infofenster
## direkt über ihnen, ohne Kamerafahrt. Requisiten im Stil der Waffenschränke (PixelLab), keine Wartungsdrohne mehr.
## Teile in eigenen Dateien – hangar_tafeln.gd (Steckbrief, Akten, Namen, Stempel), hangar_deko.gd
## (Monitore, Bodenlichter, Funken, Drohne), hangar_schau.gd (was sich seit dem letzten Besuch geändert hat). Den Knopf
## „Meistgesuchte zurücksetzen“ gibt es nicht mehr (vergessen() bleibt ohne Knopf).

signal geschlossen
signal zurueckgesetzt
signal befehl24_starten         # Knopf im Steckbrief von Sonde 7 (startmenue.gd startet)

const Stil := preload("res://scripts/ui/ui_stil.gd")
const LILA := Color("a86bff")
const ZURUECK := Rect2(14, 330, 78, 18)     # UI-Raster 640×360
const AKTEN := Rect2(98, 330, 78, 18)       # Befehl-24-Karten aus [I]
## Reihen: Tiefe (z), Höhe (Stufe), seitlicher Versatz. 4 = Podest.
const REIHEN := {1: [1.7, 0.0, 0.0], 2: [-0.9, 0.35, -1.15], 3: [-3.4, 0.7, 1.15], 4: [-6.3, 2.35, 0.0]}
const PODEST_GROESSE := 1.25                 # wer oben steht, ist etwas größer und gut zu sehen
const ABSTAND := 2.25                        # zwischen zwei Figuren einer Reihe
const PIXEL := 0.056                         # 3D-Einheiten je Bildpunkt der Figur
const SCHRITTE := 1.2                        # so weit tritt die gewählte Figur vor
const KAMERA := Vector3(0.0, 6.3, 11.2)
const BLICK := Vector3(0.0, 1.75, -2.0)
const VERSETZT_MAX := 6
const VERSETZT_GROESSE := 0.74
const GRAU := Color(0.42, 0.42, 0.48)        # Versetzte
## Ein Bildpunkt der Figur ist immer eine ganze Zahl Bildschirmpixel groß; in der Nahaufnahme NAH_MAL
## UI-Pixel (bei 1080p 12 Bildschirmpixel). Der Raum wird in echter Bildschirmauflösung gerendert (bis RENDER_MAX × 720 Zeilen).
const NAH_MAL := 4
const NAH := Vector3(2.66, 1.23, 6.81)       # Kamera zur gewählten Figur (sie steht links, rechts ist Platz für die Karte)
const NAH_BLICK := Vector3(2.66, 1.1, 0.0)
const RENDER_MAX := 2.0
const RAND_FARBE := Color("d9c8ff")          # Kontur und Randlicht
## H5 (1.12.): die Figur tritt mit Lauf-Bildern vor (statt zu gleiten), im Stehen atmet sie in eigenen Bildern;
## Boden, Wände und Requisiten aus Hangar-Teilen (PixelLab, Palette) – fehlt ein Bild, bleibt der alte Kasten.
const GEHEN := 2.4                           # Schritttempo beim Vortreten (Einheiten je Sekunde)
const LAUF_BPS := 12.0                       # Lauf-Bilder je Sekunde
const STEHEN_BPS := 4.0                      # Atem-Bilder je Sekunde
const TEILE := "res://assets/neu/hangar/"
const FIGUR_SHADER := preload("res://scripts/hangar_figur.gdshader")
const SONDE_NAH := Vector3(4.6, 1.6, 13.5)    # Kamera zu Sonde 7 (sie links, rechts ihr Steckbrief)
const SONDE_NAH_BLICK := Vector3(4.6, 1.5, 0.0)
const BOSS_BLATT := {"scharfschuetze": NemesisBossScharf.BLATT, "technogunner": NemesisBossGunner.BLATT, "plasmawerfer": NemesisBossPlasma.BLATT}

var figuren: Array = []        # je {"p", "was": "aktiv"|"versetzt", "datum", "reihe", "ort", "ziel", "knoten", "sprite", "hoehe", "phase", "dreh", "winkel"}
var gaeste: Array = []         # Figuren der Schau, die nicht in der Liste stehen (Ausgeschaltete, gehen gleich ab)
var aufstiege: Dictionary = {} # vor dem Öffnen gesetzt (Bericht): Personen-ID -> „befördert“ / „Rang 2 → 3“
var schau := HangarSchau.new()
var deko: HangarDeko = null
var sonde: HangarSonde = null    # Auftritt von Sonde 7
var tor_mitte: MeshInstance3D = null
var tafeln: HangarTafeln = null
var akten_offen := false
var ohne_start := false        # aus dem Bericht geöffnet: kein „Befehl 24 starten“
var funk: Funkfenster = null   # Funkspruch von Sonde 7
var _aend: Dictionary = {}     # Änderungen seit dem letzten Besuch (Schau, Funkspruch)
var gewaehlt := -1
var kamera: Camera3D = null
var _blick := BLICK
var _welt: Node3D = null
var _viewport: SubViewport = null
var _halter: SubViewportContainer = null
var _fang: Control = null
var _ui: Control = null
var _maus := Vector2(-100, -100)
var _maus_echt := Vector2(-100, -100)   # dieselbe Maus in der Spielfläche (1280×720)
var _t := 0.0
var _sofort := false           # Prüfung: Fahrten ohne Übergang
const FOV := 40.0              # senkrechter Bildwinkel bei 16:9
var _st := 1.0                 # Bildschirmpixel je Spielpixel (1280×720), mit denen der Raum gerendert wird


func _init() -> void:
	layer = 110   # über dem Startmenü (100) und dem Bericht
	process_mode = Node.PROCESS_MODE_ALWAYS


func _ready() -> void:
	_halter = SubViewportContainer.new()
	_halter.stretch = true
	_halter.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_halter.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_halter)
	_viewport = SubViewport.new()
	_viewport.own_world_3d = true   # eigene Welt: nichts aus dem Spielfeld scheint hinein
	_viewport.msaa_3d = Viewport.MSAA_2X
	_halter.add_child(_viewport)
	_welt = Node3D.new()
	_viewport.add_child(_welt)
	kamera = Camera3D.new()
	kamera.fov = FOV
	var umgebung := Environment.new()
	umgebung.background_mode = Environment.BG_COLOR
	umgebung.background_color = Color("0b0913")
	kamera.environment = umgebung
	_welt.add_child(kamera)
	kamera.current = true
	_fang = Control.new()
	_fang.mouse_filter = Control.MOUSE_FILTER_STOP
	_fang.gui_input.connect(_eingabe)
	add_child(_fang)
	_ui = Control.new()
	_ui.size = Vector2(640, 360)
	_ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui.draw.connect(_male)
	add_child(_ui)
	tafeln = HangarTafeln.new(self, _ui)
	_groesse()
	_raum()
	deko = HangarDeko.new()
	_welt.add_child(deko)
	deko.einrichten(self)
	var personen := Nemesis.meistgesuchte()
	var ehemalige := Nemesis.ehemalige()
	_besetzen(personen, ehemalige)
	deko.besetzen(figuren)
	sonde = HangarSonde.new()
	_welt.add_child(sonde)
	sonde.einrichten(self, tor_mitte)
	_aend = HangarSchau.aenderungen(personen, ehemalige, HangarSchau.stand_lesen(), aufstiege)
	schau.einrichten(self, _aend)
	HangarSchau.stand_schreiben(personen)   # gezeigt wird jede Änderung nur einmal
	_kamera_stellen(1.0)
	for f: Dictionary in figuren + gaeste:
		_bild_stellen(f, 1.0)


func _groesse() -> void:
	var g := get_viewport().get_visible_rect().size
	# höher als 16:9 (16:10, 4:3): senkrechten Bildwinkel weiten, damit die Breite wie bei 16:9 bleibt
	kamera.fov = rad_to_deg(2.0 * atan(tan(deg_to_rad(FOV) / 2.0) * maxf(1.0, (16.0 / 9.0) / maxf(0.1, g.x / maxf(1.0, g.y)))))
	_st = clampf(Stil.skala() / Stil.UI_SKALA, 0.5, RENDER_MAX)
	var echt := (g * _st).round()
	if _halter.size != echt:   # echte Bildschirmpixel, kein Hochskalieren des fertigen Bilds
		_halter.size = echt
		_halter.scale = g / echt
		_fang.size = g
	SichererRand.einpassen(_ui, Stil.UI_SKALA)


# ------------------------------------------------------------------ Raum

func _stoff(farbe: Color, durchsichtig: bool = false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED   # gleich in jedem Renderer (auch im Browser)
	m.albedo_color = farbe
	if durchsichtig or farbe.a < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


func _kasten(groesse: Vector3, farbe: Color, pos: Vector3) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = groesse
	m.mesh = box
	m.material_override = _stoff(farbe)
	m.position = pos
	_welt.add_child(m)
	return m


## H5: ein Hangar-Teil (Bild) oder null, wenn es fehlt.
static func _teil(name: String) -> Texture2D:
	var pfad := TEILE + name + ".png"
	return load(pfad) as Texture2D if ResourceLoader.exists(pfad) else null


## H5: Kasten mit Bild, in Weltkoordinaten gekachelt (`kachel` = Weltgröße eines Bildes, `ab` = Ecke, an der es beginnt).
## Ohne Bild der alte einfarbige Kasten.
func _kasten_bild(groesse: Vector3, farbe: Color, pos: Vector3, bild: Texture2D, kachel: Vector3, ton: Color, ab := Vector3.ZERO) -> MeshInstance3D:
	var m := _kasten(groesse, farbe, pos)
	if bild != null:
		var stoff := _stoff(ton)
		stoff.albedo_texture = bild
		stoff.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		stoff.uv1_triplanar = true
		stoff.uv1_world_triplanar = true
		stoff.uv1_scale = Vector3(1.0 / kachel.x, 1.0 / kachel.y, 1.0 / kachel.z)
		stoff.uv1_offset = Vector3(-ab.x / kachel.x, -ab.y / kachel.y, -ab.z / kachel.z)   # Godot dreht y danach um: Bildoberkante oben
		m.material_override = stoff
	return m


## H5: Requisit als stehendes Bild (wie die Figuren), Fuß auf dem Boden.
func _requisit(name: String, pos: Vector3, pixel: float, spiegeln: bool) -> void:
	var bild := _teil(name)
	if bild == null:
		return
	var s := Sprite3D.new()
	s.texture = bild
	s.pixel_size = pixel
	s.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	s.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	s.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	s.offset = Vector2(0, bild.get_image().get_used_rect().end.y - bild.get_height() / 2.0)
	s.flip_h = spiegeln
	s.position = pos
	_welt.add_child(s)
	var schatten := _scheibe(0.7, Color(0, 0, 0, 0.45))
	schatten.position += pos
	_welt.add_child(schatten)


func _raum() -> void:
	var boden := _teil("boden")
	_kasten_bild(Vector3(30.0, 0.2, 24.0), Color("171221"), Vector3(0, -0.1, -3.0), boden, Vector3.ONE * 1.5, Color(0.6, 0.58, 0.68))   # Boden
	if boden == null:
		for x in range(-12, 13, 3):   # Fugen
			_kasten(Vector3(0.04, 0.02, 24.0), Color("241c33"), Vector3(x, 0.01, -3.0))
		for z in range(-12, 7, 3):
			_kasten(Vector3(30.0, 0.02, 0.04), Color("241c33"), Vector3(0, 0.011, z))
	# Markierungen: lila Leitlinien zum Podest und eine gestrichelte Haltelinie vorn
	for seite: float in [-1.0, 1.0]:
		_kasten(Vector3(0.12, 0.02, 12.0), Color(LILA, 1.0).darkened(0.35), Vector3(5.7 * seite, 0.025, -1.0))
	for i in 17:
		_kasten(Vector3(0.5, 0.02, 0.14), Color("c9a23a") if i % 2 == 0 else Color("2a2236"), Vector3(-4.0 + i * 0.5, 0.025, 4.0))
	# Stufen für die hinteren Reihen
	var stufe := _teil("boden_b")
	var wand := _teil("wand")
	_kasten_bild(Vector3(12.6, 0.3, 2.2), Color("1f182d"), Vector3(0, 0.15, -1.0), stufe, Vector3.ONE * 1.1, Color(0.66, 0.62, 0.74))
	_kasten(Vector3(12.6, 0.04, 0.06), Color(LILA, 1.0).darkened(0.25), Vector3(0, 0.3, 0.1))
	_kasten_bild(Vector3(12.0, 0.6, 2.2), Color("221a31"), Vector3(0, 0.3, -3.5), stufe, Vector3.ONE * 1.1, Color(0.7, 0.66, 0.78))
	_kasten(Vector3(12.0, 0.04, 0.06), Color(LILA, 1.0).darkened(0.25), Vector3(0, 0.6, -2.4))
	# Vorstufen zum Podest – zwei schmale Absätze im Wandstil, jede Kante mit Lichtleiste (cyan wie die
	# Waffenschränke) und kleinen Warnlichtern; Stirnseiten der unteren Stufen ebenfalls im Wandstil
	var cyan := Color("6fe3f0")
	for st: Array in [[12.6, 0.3, 0.1], [12.0, 0.6, -2.4]]:   # Breite, Höhe, Vorderkante z der unteren Stufen
		_kasten_bild(Vector3(float(st[0]), float(st[1]) - 0.06, 0.04), Color("241b36"), Vector3(0, (float(st[1]) - 0.06) / 2.0, float(st[2]) + 0.02), wand, Vector3.ONE * 1.2, Color(0.62, 0.58, 0.7), Vector3(-float(st[0]) / 2.0, 0.0, 0.0))
		_kasten(Vector3(float(st[0]) - 0.4, 0.035, 0.03), Color(cyan, 1.0).darkened(0.25), Vector3(0, float(st[1]) - 0.1, float(st[2]) + 0.05))
	for st: Array in [[8.1, 1.15, -4.75], [8.25, 1.75, -5.05]]:   # Breite, Höhe, Mitte z der Vorstufen (je 0,3 tief)
		_kasten_bild(Vector3(float(st[0]), float(st[1]), 0.3), Color("251c38"), Vector3(0, float(st[1]) / 2.0, float(st[2])), wand, Vector3.ONE * 1.4, Color(0.72, 0.68, 0.8), Vector3(-float(st[0]) / 2.0, 0.0, 0.0))
		_kasten(Vector3(float(st[0]), 0.05, 0.05), LILA.darkened(0.1), Vector3(0, float(st[1]), float(st[2]) + 0.15))
		_kasten(Vector3(float(st[0]) - 0.6, 0.04, 0.03), cyan, Vector3(0, float(st[1]) - 0.12, float(st[2]) + 0.16))
		for seite: float in [-1.0, 1.0]:
			_kasten(Vector3(0.09, 0.09, 0.03), Color("ff9a3a"), Vector3((float(st[0]) / 2.0 - 0.18) * seite, float(st[1]) - 0.3, float(st[2]) + 0.16))
	# Podest
	_kasten_bild(Vector3(8.4, 2.35, 2.4), Color("2a2040"), Vector3(0, 1.175, -6.4), wand, Vector3(2.35, 2.35, 2.35), Color(0.78, 0.74, 0.86), Vector3(-4.2, 0.0, 0.0))
	_kasten(Vector3(7.6, 0.05, 0.04), cyan, Vector3(0, 2.22, -5.18))   # Lichtleiste unter der Podestkante
	_kasten(Vector3(8.4, 0.08, 0.08), LILA, Vector3(0, 2.35, -5.2))
	for seite: float in [-1.0, 1.0]:
		_kasten(Vector3(0.08, 2.35, 0.08), LILA.darkened(0.2), Vector3(4.2 * seite, 1.175, -5.2))
		_kasten(Vector3(0.5, 1.2, 0.04), LILA.darkened(0.55), Vector3(2.6 * seite, 1.3, -5.18))   # Banner am Podest
		for i in 3:   # Lichtsäulen an den Podestecken
			_kasten(Vector3(0.06, 0.5, 0.06), cyan.darkened(0.15 * i), Vector3(4.32 * seite, 0.45 + i * 0.7, -5.12))
	# Rückwand mit drei Toren
	_kasten_bild(Vector3(30.0, 9.0, 0.3), Color("120e1c"), Vector3(0, 4.5, -10.0), wand, Vector3.ONE * 3.0, Color(0.55, 0.52, 0.62))
	var tor := _teil("tor")
	_kasten(Vector3(5.0, 5.2, 0.06), Color("07040d"), Vector3(0.0, 2.6, -9.9))   # dunkle Halle hinter dem mittleren Tor
	for x: float in [-7.0, 0.0, 7.0]:
		var torbild := _kasten_bild(Vector3(5.2, 5.2, 0.1), Color("1d1630"), Vector3(x, 2.6, -9.8), tor, Vector3.ONE * 5.2, Color(0.72, 0.68, 0.8), Vector3(x - 2.6, 0.0, 0.0))
		if x == 0.0:
			tor_mitte = torbild   # fährt beim Auftritt von Sonde 7 hoch
		for i in (0 if tor != null else 6):   # das Torbild hat seine Lamellen selbst
			_kasten(Vector3(5.0, 0.05, 0.05), Color("2c2247"), Vector3(x, 0.7 + i * 0.8, -9.72))
		_kasten(Vector3(5.4, 0.12, 0.1), LILA.darkened(0.15), Vector3(x, 5.3, -9.72))
		for seite: float in [-1.0, 1.0]:
			_kasten(Vector3(0.12, 5.3, 0.1), LILA.darkened(0.45), Vector3(x + 2.65 * seite, 2.65, -9.72))
	# Stützen an den Seiten
	var saeule := _teil("saeule")
	for z: float in [-7.5, -4.0, -0.5]:
		for seite: float in [-1.0, 1.0]:
			_kasten_bild(Vector3(0.6, 8.0, 0.6), Color("241b36"), Vector3(8.6 * seite, 4.0, z), saeule, Vector3(0.6, 4.0, 0.6), Color(0.8, 0.76, 0.88), Vector3(8.6 * seite - 0.3, 0.0, z - 0.3))
			_kasten(Vector3(0.08, 3.2, 0.08), LILA.darkened(0.3), Vector3(8.25 * seite, 2.6, z + 0.32))
	# Scheinwerfer: Kegel aus Licht auf Podest und Reihen
	for o: Array in [[-3.0, -6.4, 2.35], [3.0, -6.4, 2.35], [0.0, -3.4, 0.6], [-4.0, 1.7, 0.0], [4.0, 1.7, 0.0]]:
		var kegel := MeshInstance3D.new()
		var z := CylinderMesh.new()
		z.top_radius = 0.12
		z.bottom_radius = 1.35
		z.height = 7.0
		z.cap_top = false
		z.cap_bottom = false
		kegel.mesh = z
		var stoff := _stoff(Color(0.72, 0.6, 1.0, 0.045), true)
		stoff.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		kegel.material_override = stoff
		kegel.position = Vector3(float(o[0]), float(o[2]) + 3.5, float(o[1]))
		_welt.add_child(kegel)
		_kasten(Vector3(0.34, 0.16, 0.34), Color("e6dcff"), Vector3(float(o[0]), float(o[2]) + 7.05, float(o[1])))
	# H5: Requisiten am Rand – zwischen den Stützen, neben dem Podest und vorn in den Ecken (außerhalb der Reihen und der Versetzten)
	for seite: float in [-1.0, 1.0]:
		_requisit("staender", Vector3(7.95 * seite, 0.0, -2.25), 0.034, seite > 0.0)
		_requisit("staender", Vector3(7.95 * seite, 0.0, -5.75), 0.034, seite > 0.0)
		_requisit("kartenschrank", Vector3(5.3 * seite, 0.0, -6.7), 0.03, seite > 0.0)   # statt Fernseher
		_requisit("ruestung", Vector3(7.2 * seite, 0.0, 3.0), 0.032, seite > 0.0)       # Rüstungsschrank statt Kistenstapel


# ------------------------------------------------------------------ Besetzung

## Wer oben steht: Rang NEMESIS_RANG_MAX und der Herausforderer (hat noch keiner den Titel: die beste Bilanz).
static func herausforderer(personen: Array) -> Dictionary:
	for p: Dictionary in personen:
		if Nemesis.hat_titel(p, Nemesis.TITEL_HERAUSFORDERER):
			return p
	var bester: Dictionary = {}
	for p: Dictionary in personen:
		if bester.is_empty() or Nemesis._guete(p) > Nemesis._guete(bester):
			bester = p
	return bester


func _besetzen(personen: Array, ehemalige: Array) -> void:
	var oben := herausforderer(personen)
	var reihen := {1: [], 2: [], 3: [], 4: []}
	for p: Dictionary in personen:
		var r := 4 if int(p["rang"]) >= Werte.NEMESIS_RANG_MAX or p == oben else clampi(int(p["rang"]), 1, 3)
		(reihen[r] as Array).append(p)
	var orte := reihen_plaetze({1: (reihen[1] as Array).size(), 2: (reihen[2] as Array).size(), 3: (reihen[3] as Array).size(), 4: (reihen[4] as Array).size()})
	for r: int in [4, 3, 2, 1]:   # Reihenfolge der Pfeiltasten: Podest zuerst, dann nach vorn
		var liste: Array = reihen[r]
		var lage: Array = REIHEN[r]
		for i in liste.size():
			_figur(liste[i] as Dictionary, "aktiv", "", r, Vector3(float((orte[r] as Array)[i]), float(lage[1]), float(lage[0])))
	var v := 0
	for e: Dictionary in ehemalige:   # C1 (26.11., Paul): Ausgeschaltete stehen nicht mehr im Hangar (kein leerer Platz)
		if str(e["was"]) == "versetzt" and v < VERSETZT_MAX:
			var seite := -1.0 if v % 2 == 0 else 1.0
			_figur(e["person"] as Dictionary, "versetzt", str(e["datum"]), 0, Vector3(seite * (6.5 + 0.2 * float(v / 2)), 0.0, -1.2 - 2.1 * float(v / 2)))
			v += 1


## Plätze je Reihe (x) bei den Besetzungszahlen `je` (Reihe -> Anzahl). Von vorn nach hinten: Stünde jemand genau hinter
## einer Figur davor (ihr Schild würde ihn verdecken), rückt die ganze Reihe in die Lücke. Das Podest steht hoch genug.
static func reihen_plaetze(je: Dictionary) -> Dictionary:
	var aus := {}
	var davor: Array = []
	for r: int in [1, 2, 3, 4]:
		var n := int(je.get(r, 0))
		var weit := minf(ABSTAND, 10.5 / maxf(1.0, float(n)))
		var beste: Array = []
		var bester_abstand := -1.0
		for schub: float in [0.0, 1.1, -1.1, 0.55, -0.55, 1.65, -1.65]:
			var xs: Array = []
			var enge := INF
			for i in n:
				var x := (float(i) - (n - 1) / 2.0) * weit + float((REIHEN[r] as Array)[2]) + schub
				xs.append(x)
				for v: float in davor:
					enge = minf(enge, absf(x - v))
				if absf(x) > 5.7:
					enge = -0.5   # zu weit außen
			if enge > bester_abstand:
				bester_abstand = enge
				beste = xs
			if r == 4 or enge >= 0.95:
				break
		aus[r] = beste
		if r < 4:
			davor.append_array(beste)
	return aus


## Das Truppenblatt einer Person im Look (Elite-Aussehen wie im Feld). H5: der Herausforderer im Boss-Blatt (wie in der
## Arena), dazu – wenn es sie gibt – die Atem-Bilder (`<blatt>_stehen.png`) und die Zahl der Lauf-Bilder (Zeile 1).
static func blatt_von(p: Dictionary) -> Dictionary:
	var art := str(p.get("art", "technogunner"))
	var d: Dictionary = Werte.grafik_daten(Werte.grafik_einheit(Werte.einheit_daten(art, 4, ""), art, 4))
	var zelle := int(d.get("zelle", 48))
	var pfad := str(d["blatt"])
	if Nemesis.hat_titel(p, Nemesis.TITEL_HERAUSFORDERER) and BOSS_BLATT.has(art) and ResourceLoader.exists(str(BOSS_BLATT[art])):
		pfad = str(BOSS_BLATT[art])
		zelle = 48
	var look := int(p.get("look", -1))
	var bilder: Array = d.get("bilder", [1, 0, 0])
	var aus := {"tex": NemesisLook.bild(load(pfad) as Texture2D, zelle, look), "zelle": zelle, "stand": int(bilder[0]), "lauf": int(bilder[1])}
	var stehen := pfad.get_basename() + "_stehen.png"
	if ResourceLoader.exists(stehen):
		aus["stehen"] = NemesisLook.bild(load(stehen) as Texture2D, zelle, look)
	var salut := pfad.get_basename() + "_salut.png"   # Salut-Bild (PixelLab), wenn Sonde 7 auftritt
	if ResourceLoader.exists(salut):
		aus["salut"] = NemesisLook.bild(load(salut) as Texture2D, zelle, look)
	return aus


func _figur(p: Dictionary, was: String, datum: String, reihe: int, ort: Vector3) -> Dictionary:
	var knoten := Node3D.new()
	knoten.position = ort
	_welt.add_child(knoten)
	var f := {"p": p, "was": was, "datum": datum, "reihe": reihe, "ort": ort, "ziel": ort, "knoten": knoten, "sprite": null,
		"hoehe": 0.6, "ton": Color.WHITE, "phase": randf() * TAU, "dreh": 3.0 + randf() * 6.0, "winkel": null,
		"auftauchen": 1.0, "weiss": 0.0, "winkel_hub": 0.0, "neu": false, "schatten": null}
	var bild := blatt_von(p)
	var zelle := int(bild["zelle"])
	var tex: Texture2D = bild["tex"]
	var benutzt := tex.get_image().get_region(Rect2i(0, 0, zelle, zelle)).get_used_rect()
	f["blatt"] = tex
	f["zelle"] = zelle
	f["lauf"] = int(bild.get("lauf", 0))
	f["stand"] = int(bild.get("stand", 1))
	f["stehen"] = bild.get("stehen") if was == "aktiv" else null
	f["salut"] = bild.get("salut") if was == "aktiv" else null
	if f["stehen"] != null:   # im Stehen kann etwas (Antenne) höher ragen
		var oben := (f["stehen"] as Texture2D).get_image().get_region(Rect2i(0, 0, zelle, zelle)).get_used_rect().position.y
		benutzt = Rect2i(benutzt.position.x, mini(oben, benutzt.position.y), benutzt.size.x, benutzt.end.y - mini(oben, benutzt.position.y))
	var s := Sprite3D.new()
	s.texture = tex if f["stehen"] == null else f["stehen"]
	s.region_enabled = true
	s.region_rect = Rect2(0, 0, zelle, zelle)
	s.pixel_size = PIXEL
	s.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	var stoff := ShaderMaterial.new()   # bildschirmparallel, Kontur und Randlicht
	stoff.shader = FIGUR_SHADER
	s.material_override = stoff
	s.offset = Vector2(0, benutzt.end.y - zelle / 2.0)   # die Füße stehen auf dem Boden
	s.flip_h = ort.x > 0.1   # die Blätter schauen nach rechts: rechts im Raum zur Mitte drehen
	knoten.add_child(s)
	f["sprite"] = s
	f["blickt"] = s.flip_h
	f["benutzt"] = benutzt
	f["hoehe"] = float(benutzt.size.y) * PIXEL
	if was == "versetzt":
		f["ton"] = GRAU
		s.modulate = GRAU
		knoten.scale = Vector3.ONE * VERSETZT_GROESSE
		f["schatten"] = _scheibe(0.6, Color(0, 0, 0, 0.45))
	else:
		f["schatten"] = _scheibe(0.75, Color(0, 0, 0, 0.5))
		var winkel := Sprite3D.new()
		winkel.texture = Nemesis.rangwinkel(int(p.get("rang", 1)))
		winkel.pixel_size = 0.03
		winkel.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		winkel.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		knoten.add_child(winkel)
		f["winkel"] = winkel
	knoten.add_child(f["schatten"] as Node)
	if reihe == 4:
		knoten.scale = Vector3.ONE * PODEST_GROESSE
	figuren.append(f)
	return f


func _scheibe(radius: float, farbe: Color) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var z := CylinderMesh.new()
	z.top_radius = radius
	z.bottom_radius = radius
	z.height = 0.01
	m.mesh = z
	m.material_override = _stoff(farbe)
	m.position = Vector3(0, 0.02, 0)
	m.scale = Vector3(1.0, 1.0, 0.45)
	return m


# ------------------------------------------------------------------ Wahl und Bewegung

func waehle(i: int) -> void:
	if i < -1 or i >= figuren.size() or i == gewaehlt:
		return
	schau.ueberspringen()   # wer selbst wählt, braucht die Vorstellung nicht mehr
	if i >= 0:
		sonde_waehlen(false)
	if gewaehlt >= 0:
		(figuren[gewaehlt] as Dictionary)["ziel"] = (figuren[gewaehlt] as Dictionary)["ort"]
	gewaehlt = i
	if i >= 0:
		var f: Dictionary = figuren[i]
		f["ziel"] = (f["ort"] as Vector3) + Vector3(0, 0, SCHRITTE)
		if str(f["was"]) == "versetzt":
			f["ziel"] = f["ort"]   # Degradierte treten nicht vor, die Kamera bleibt – das Infofenster steht über ihnen
		Ton.spiele(self, "ui-fenster-auf", 0.0, 0.0, "ui-klick")
		tafeln.karte_auf()
	else:
		Ton.spiele(self, "ui-fenster-zu")
	_sicht()
	if _sofort:
		_kamera_stellen(1.0)
	_ui.queue_redraw()


## Nahaufnahme: Was vor der gewählten Figur steht, verschwindet, der Rest tritt zurück (die Namen blendet _male aus).
func _sicht() -> void:
	for i in figuren.size():
		var f: Dictionary = figuren[i]
		var knoten: Node3D = f["knoten"]
		var vorn := gewaehlt >= 0 and i != gewaehlt and not _nah_nicht() and (f["ort"] as Vector3).z > (figuren[gewaehlt]["ziel"] as Vector3).z - 1.0
		knoten.visible = not vorn
		var s: Sprite3D = f["sprite"]
		if s != null:
			var grund: Color = f["ton"]
			s.modulate = grund if gewaehlt < 0 or i == gewaehlt else grund.darkened(0.55)


## Gewählt ist ein Degradierter – keine Nahaufnahme, keine Kamerafahrt.
func _nah_nicht() -> bool:
	return gewaehlt >= 0 and str((figuren[gewaehlt] as Dictionary)["was"]) == "versetzt"


## Wohin die Kamera will: [Ort, Blickpunkt] – Übersicht oder nah an der gewählten Figur.
func _kamera_ziel() -> Array:
	if sonde != null and sonde.gewaehlt:
		return [HangarSonde.ZIEL + SONDE_NAH, HangarSonde.ZIEL + SONDE_NAH_BLICK]
	if gewaehlt < 0 or _nah_nicht():
		return [KAMERA, BLICK]
	var z: Vector3 = (figuren[gewaehlt] as Dictionary)["ziel"]
	return [z + NAH, z + NAH_BLICK]


func _kamera_stellen(anteil: float) -> void:
	var ziel := _kamera_ziel()
	kamera.position = kamera.position.lerp(ziel[0], anteil)
	_blick = _blick.lerp(ziel[1], anteil)
	if kamera.position.distance_to(ziel[0]) < 0.004:   # ganz ankommen: nur dann ist jeder Bildpunkt genau gleich groß
		kamera.position = ziel[0]
		_blick = ziel[1]
	kamera.look_at(_blick, Vector3.UP)


## Bildpunktgröße so, dass ein Bildpunkt der Figur am Ende der Kamerafahrt eine ganze Zahl Bildschirmpixel
## misst; dazu Kontur (1 UI-Pixel breit), Höhe, Abzeichen und die Farben für den Figuren-Shader.
func _bild_stellen(f: Dictionary, anteil: float) -> void:
	var s: Sprite3D = f["sprite"]
	var knoten: Node3D = f["knoten"]
	var ziel := _kamera_ziel()
	var tiefe := ((f["ziel"] as Vector3) - (ziel[0] as Vector3)).dot(((ziel[1] as Vector3) - (ziel[0] as Vector3)).normalized())
	var je_einheit := float(_halter.size.y) / (2.0 * tan(deg_to_rad(kamera.fov) / 2.0)) / maxf(tiefe, 0.5)
	var natur := PIXEL * knoten.scale.x * je_einheit
	var ui_pixel := Stil.UI_SKALA * _st
	var mal := maxf(1.0, roundf(natur))
	if gewaehlt >= 0 and f == figuren[gewaehlt] and not _nah_nicht():
		mal = maxf(1.0, floorf(NAH_MAL * ui_pixel + 0.01))
	s.pixel_size = lerpf(s.pixel_size, PIXEL * mal / maxf(natur, 0.001), anteil)
	if absf(s.pixel_size * natur / PIXEL - mal) < 0.01:
		s.pixel_size = PIXEL * mal / natur
	f["mal"] = mal
	f["hoehe"] = float((f["benutzt"] as Rect2i).size.y) * s.pixel_size
	var winkel: Sprite3D = f["winkel"]
	if winkel != null:
		winkel.pixel_size = s.pixel_size * ceilf(mal * 0.5) / mal
		winkel.position.y = float(f["hoehe"]) + 0.12 + winkel.texture.get_height() * winkel.pixel_size * 0.5 + float(f["winkel_hub"])
	(f["schatten"] as Node3D).visible = float(f["auftauchen"]) > 0.3
	var m := s.material_override as ShaderMaterial
	var g := s.texture.get_size()
	m.set_shader_parameter("bild", s.texture)
	m.set_shader_parameter("feld", Vector4(s.region_rect.position.x / g.x, s.region_rect.position.y / g.y, s.region_rect.end.x / g.x, s.region_rect.end.y / g.y))
	m.set_shader_parameter("mitte", s.offset * s.pixel_size)
	m.set_shader_parameter("ton", s.modulate)
	m.set_shader_parameter("rand", Color(RAND_FARBE, 0.95 if gewaehlt >= 0 and f == figuren[gewaehlt] else (0.5 if gewaehlt < 0 and str(f["was"]) == "aktiv" else 0.12)))
	m.set_shader_parameter("weit", maxf(1.0, roundf(ui_pixel if gewaehlt >= 0 and not _nah_nicht() else ui_pixel * 0.5)) / mal)
	m.set_shader_parameter("auftauchen", float(f["auftauchen"]))
	m.set_shader_parameter("weiss", float(f["weiss"]))


func _process(delta: float) -> void:
	var echt := minf(delta / maxf(Engine.time_scale, 0.01), 0.1)
	_t += echt
	_groesse()
	var w := 1.0 - exp(-echt * 9.0)
	var alle := figuren + gaeste
	for i in alle.size():
		var f: Dictionary = alle[i]
		var knoten: Node3D = f["knoten"]
		var ziel: Vector3 = f["ziel"]
		var lauf := int(f.get("lauf", 0))
		var geht := not _sofort and lauf > 0 and knoten.position.distance_to(ziel) > 0.01
		if lauf > 0:   # H5: in gleichem Schritt vor und zurück, dazu die Lauf-Bilder
			knoten.position = ziel if _sofort else knoten.position.move_toward(ziel, GEHEN * echt)
		else:
			knoten.position = knoten.position.lerp(ziel, 1.0 if _sofort else w)
		var s: Sprite3D = f["sprite"]
		var z := int(f.get("zelle", 48))
		if str(f["was"]) != "aktiv" and not geht:   # Versetzte und Abgänge stehen still
			s.texture = f["blatt"]
			s.region_rect = Rect2(0, 0, z, z)
			continue
		var stehen: Texture2D = f.get("stehen")
		if bool(f.get("salutiert", false)) and f.get("salut") != null and not geht:   # Salut für Sonde 7
			s.texture = f["salut"]
			s.region_rect = Rect2(0, 0, z, z)
			s.scale = Vector3.ONE
			s.flip_h = bool(f["blickt"])
			continue
		if geht:
			s.texture = f["blatt"]
			s.region_rect = Rect2((int(_t * LAUF_BPS) % lauf) * z, z, z, z)
			s.scale = Vector3.ONE
			s.flip_h = bool(f["blickt"])
		elif stehen != null:
			s.texture = stehen
			var bilder := maxi(1, stehen.get_width() / z)
			s.region_rect = Rect2((int(_t * STEHEN_BPS + float(f["phase"])) % bilder) * z, 0, z, z)
			s.scale = Vector3.ONE
		elif int(f.get("stand", 1)) > 1:   # klassische Blätter: die Stand-Zeile hat schon mehrere Bilder
			s.texture = f["blatt"]
			s.region_rect = Rect2((int(_t * STEHEN_BPS + float(f["phase"])) % int(f["stand"])) * z, 0, z, z)
			s.scale = Vector3.ONE
		else:
			s.texture = f["blatt"]
			s.region_rect = Rect2(0, 0, z, z)
			s.scale = Vector3(1.0, 1.0 + (0.0 if i == gewaehlt else 0.022 * sin(_t * 1.9 + float(f["phase"]))), 1.0)   # atmen (nah: ganze Bildpunkte)
		f["dreh"] = float(f["dreh"]) - echt   # gelegentlich den Kopf zur anderen Seite drehen
		if float(f["dreh"]) <= 0.0:
			s.flip_h = not bool(f["blickt"]) if s.flip_h == bool(f["blickt"]) else bool(f["blickt"])
			f["dreh"] = 1.3 if s.flip_h != bool(f["blickt"]) else 4.0 + randf() * 6.0
		if i == gewaehlt or geht:
			s.flip_h = bool(f["blickt"])
	schau.weiter(echt)
	deko.weiter(echt)
	if sonde != null:
		if sonde.soll() and not schau.laeuft() and gewaehlt < 0 and not akten_offen:
			sonde.start()
		sonde.weiter(echt)
	if sonde != null:
		sonde.hover = sonde.bereit() and not sonde.gewaehlt and gewaehlt < 0 and not akten_offen and sonde_rect().has_point(_maus_echt)
		_fang.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if sonde.hover else Control.CURSOR_ARROW
	_kamera_stellen(1.0 if _sofort else w)
	var dran := schau.figur()
	for f: Dictionary in figuren + gaeste:
		if gewaehlt < 0:   # Schau: alle anderen treten zurück
			var ton: Color = f["ton"]
			(f["sprite"] as Sprite3D).modulate = ton if dran.is_empty() or f == dran or str(f["was"]) == "ausgeschaltet" else ton.darkened(0.45)
		_bild_stellen(f, 1.0 if _sofort else w)
	_ui.queue_redraw()


## Sonde 7 kommt – wer auf dem Podest steht, tritt zur Seite (die Mitte wird frei).
func sonde_platz() -> void:
	var oben: Array = figuren.filter(func(f: Dictionary) -> bool: return int(f["reihe"]) == 4)
	oben.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return (a["ort"] as Vector3).x < (b["ort"] as Vector3).x)
	var links := ceili(oben.size() / 2.0)
	for i in oben.size():   # an die Ränder des Podests: links von außen nach innen, rechts ebenso
		var f: Dictionary = oben[i]
		var o: Vector3 = f["ort"]
		var x := -3.4 + 1.25 * i if i < links else 3.4 - 1.25 * (oben.size() - 1 - i)
		f["ort"] = Vector3(x, o.y, o.z)
		f["ziel"] = f["ort"]


## Die Reihen vor dem Podest salutieren (an/aus).
func sonde_salut(an: bool) -> void:
	for f: Dictionary in figuren:
		f["salutiert"] = an and int(f["reihe"]) in [1, 2, 3]


## Beam wie in Befehl 24: Lichtsäule, aufsteigende Pixelfunken und der Klang „beamen“ (befehl24_objekte.gd).
func beam(fuss: Vector3) -> void:
	for teil: Array in [[1.5, 0.12], [1.0, 0.16], [0.35, 0.5]]:   # weicher Rand, heller Kern
		var saeule := _kasten(Vector3(float(teil[0]), 8.0, float(teil[0])), Order24.TECHNO_FARBE, fuss + Vector3(0, 4.0, 0))
		var stoff := _stoff(Color(Order24.TECHNO_FARBE, float(teil[1])), true)
		stoff.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		saeule.material_override = stoff
		var tw := saeule.create_tween()
		tw.set_ignore_time_scale(true)
		tw.tween_property(saeule, "scale", Vector3(0.2, 1.0, 0.2), 0.8).set_ease(Tween.EASE_IN)
		tw.parallel().tween_property(stoff, "albedo_color:a", 0.0, 0.8).set_ease(Tween.EASE_IN)
		tw.tween_callback(saeule.queue_free)
	Befehl24Objekte.funken(_welt, fuss + Vector3(0, 0.1, 0.2), Order24.TECHNO_FARBE)
	Ton.spiele(self, Befehl24Objekte.beam_klang(), -6.0)


## Klickfläche von Sonde 7 (Spielfläche 1280×720); leer, solange sie nicht oben steht.
func sonde_rect() -> Rect2:
	if sonde == null or not sonde.bereit():
		return Rect2()
	var fuss := sonde.bild.position
	var kopf := fuss + Vector3(0, HangarSonde.HOEHE, 0)
	if kamera.is_position_behind(fuss) or kamera.is_position_behind(kopf):
		return Rect2()
	var a := kamera.unproject_position(kopf) * _halter.scale
	var b := kamera.unproject_position(fuss) * _halter.scale
	var h := maxf(24.0, b.y - a.y)
	return Rect2(b.x - h * 0.3, a.y, h * 0.6, h)


## Sonde 7 wählen (Kamera zum Podest, sie schwebt, funkt) oder zurück zur Übersicht.
func sonde_waehlen(an: bool) -> void:
	if sonde == null or sonde.gewaehlt == an:
		return
	sonde.gewaehlt = an
	if is_instance_valid(funk):
		funk.schliessen()
	funk = null
	if an:
		waehle(-1)
		sonde.klicks += 1
		Ton.spiele(self, "ui-fenster-auf", 0.0, 0.0, "ui-klick")
		tafeln.karte_auf()
		var schritte: Array = []
		for z: String in HangarSonde.funkspruch(Nemesis.meistgesuchte(), _aend, Nemesis.sonde_zaehler(), sonde.klicks):
			schritte.append({"text": z})
		funk = Funkfenster.zeige(self, schritte, "SONDE 7")   # sprache: fest (Name)
		funk.layer = layer + 5
	else:
		Ton.spiele(self, "ui-fenster-zu")
	for f: Dictionary in figuren:   # wer rechts oben steht, stünde hinter dem Steckbrief
		(f["knoten"] as Node3D).visible = not (an and int(f["reihe"]) == 4 and (f["ort"] as Vector3).x > 0.5)
	if _sofort:
		_kamera_stellen(1.0)
	_ui.queue_redraw()


## Knöpfe im Steckbrief von Sonde 7.
func sonde_knopf(was: String) -> void:
	match was:
		"appell":
			sonde.appell()
		"akten":
			sonde_waehlen(false)
			akten(true)
		"start":
			if Profil.rogue_frei():
				Ton.klick(self)
				befehl24_starten.emit()
				zu()


## Punkt einer Figur im UI-Raster: 0 = Füße, 1 = über Kopf und Abzeichen. Hinter der Kamera: (-999, -999).
func ui_ort(f: Dictionary, anteil: float) -> Vector2:
	var knoten: Node3D = f["knoten"]
	var hoch := float(f["hoehe"]) + 0.1
	if f["winkel"] != null:
		hoch += (f["winkel"] as Sprite3D).texture.get_height() * (f["winkel"] as Sprite3D).pixel_size
	var ort := knoten.position + Vector3(0, hoch * knoten.scale.x * anteil, 0)
	if kamera.is_position_behind(ort):
		return Vector2(-999, -999)
	return _ui_punkt(kamera.unproject_position(ort) * _halter.scale)


## Rechteck einer Figur auf dem Bildschirm (Spielfläche 1280×720); leer, wenn sie hinter der Kamera steht.
func rechteck(i: int) -> Rect2:
	var f: Dictionary = figuren[i]
	var knoten: Node3D = f["knoten"]
	var groesse := knoten.scale.x
	var fuss := knoten.position
	var kopf := fuss + Vector3(0, float(f["hoehe"]) * groesse + (0.35 if str(f["was"]) == "aktiv" else 0.2), 0)
	if kamera.is_position_behind(fuss) or kamera.is_position_behind(kopf):
		return Rect2()
	var a := kamera.unproject_position(kopf) * _halter.scale
	var b := kamera.unproject_position(fuss) * _halter.scale
	var h := maxf(24.0, b.y - a.y)
	var breit := h * 0.8
	return Rect2(b.x - breit / 2.0, b.y - h, breit, h + 8.0)


## Welche Figur liegt unter diesem Punkt? Bei Überdeckung die vordere. -1 = keine.
func figur_bei(punkt: Vector2) -> int:
	var treffer := -1
	var naechste := INF
	for i in figuren.size():
		var r := rechteck(i)
		if (figuren[i]["knoten"] as Node3D).visible and r.size != Vector2.ZERO and r.has_point(punkt):
			var d := kamera.position.distance_to((figuren[i]["knoten"] as Node3D).position)
			if d < naechste:
				naechste = d
				treffer = i
	return treffer


func _ui_punkt(punkt: Vector2) -> Vector2:
	return _ui.get_transform().affine_inverse() * punkt


func klick(punkt: Vector2) -> void:
	if sonde != null and sonde.laeuft():
		sonde.ueberspringen()   # Klick überspringt den Auftritt von Sonde 7
		return
	var u := _ui_punkt(punkt)
	if ZURUECK.has_point(u):
		if sonde != null and sonde.gewaehlt:
			sonde_waehlen(false)
		else:
			zu()
		return
	if AKTEN.has_point(u):
		sonde_waehlen(false)
		akten(not akten_offen)
		return
	if sonde != null and sonde.gewaehlt:
		var k := tafeln.sonde_knopf_bei(u)
		if k != "":
			sonde_knopf(k)
		elif not tafeln.karte_rect().has_point(u):
			sonde_waehlen(false)
		return
	if akten_offen:
		if HangarTafeln.AKTEN.has_point(u):
			tafeln.akten_klick(u)
		else:
			akten(false)
		return
	if gewaehlt >= 0 and tafeln.karte_rect().has_point(u):
		return
	var i := figur_bei(punkt)
	schau.ueberspringen()
	if i < 0 and gewaehlt < 0 and sonde_rect().has_point(punkt):
		sonde_waehlen(true)
		return
	waehle(i)


## Akten auf oder zu (N6). Offen ist keine Figur gewählt.
func akten(an: bool) -> void:
	if an == akten_offen:
		return
	schau.ueberspringen()
	Ton.spiele(self, "ui-fenster-auf" if an else "ui-fenster-zu", 0.0, 0.0, "ui-klick")
	waehle(-1)
	akten_offen = an
	if an:
		tafeln.akten_auf()


## Die Meistgesuchten vergessen – seit 02.12. (Paul) ohne Knopf, für Entwicklung und später.
func vergessen() -> void:
	Nemesis.zuruecksetzen()
	zurueckgesetzt.emit()
	zu()


func _eingabe(ereignis: InputEvent) -> void:
	ereignis = TafelKlick.beim_loslassen(ereignis)
	if ereignis is InputEventMouseMotion:
		_maus_echt = (ereignis as InputEventMouseMotion).position
		_maus = _ui_punkt(_maus_echt)
	elif ereignis is InputEventMouseButton and ereignis.pressed:
		var m := ereignis as InputEventMouseButton
		_maus = _ui_punkt(m.position)   # Antippen zeigt am Handy die Erklärung
		if m.button_index == MOUSE_BUTTON_LEFT:
			klick(m.position)
		elif m.button_index == MOUSE_BUTTON_RIGHT:
			taste(KEY_ESCAPE)


## Pfeile: links/rechts die nächste Figur, hoch/runter die Reihe dahinter bzw. davor. Tab: Akten. Esc: erst abwählen bzw.
## Akten zu, dann zurück.
func taste(code: int) -> void:
	if sonde != null and sonde.laeuft():
		sonde.ueberspringen()   # jede Taste überspringt den Auftritt
		return
	if code == KEY_TAB:
		akten(not akten_offen)
		return
	if akten_offen:
		match code:
			KEY_ESCAPE, KEY_BACKSPACE:
				akten(false)
			KEY_UP, KEY_DOWN:
				if tafeln.akten_zahl() > 0:
					tafeln.akten_wahl = posmod(tafeln.akten_wahl + (1 if code == KEY_DOWN else -1), tafeln.akten_zahl())
					Ton.spiele(self, "reiter", 0.0, 0.0, "ui-klick")
		return
	if sonde != null and sonde.gewaehlt and code in [KEY_ESCAPE, KEY_BACKSPACE]:
		sonde_waehlen(false)
		return
	match code:
		KEY_ESCAPE, KEY_BACKSPACE:
			if gewaehlt >= 0:
				waehle(-1)
			else:
				zu()
		KEY_LEFT, KEY_RIGHT:
			if not figuren.is_empty():
				var schritt := 1 if code == KEY_RIGHT else -1
				waehle(posmod(gewaehlt + schritt, figuren.size()) if gewaehlt >= 0 else (0 if schritt > 0 else figuren.size() - 1))
		KEY_UP, KEY_DOWN:
			var ziel := _nachbarreihe(code == KEY_UP)
			if ziel >= 0:
				waehle(ziel)


func _nachbarreihe(hoch: bool) -> int:
	if figuren.is_empty():
		return -1
	if gewaehlt < 0:
		return 0
	var von: Vector3 = figuren[gewaehlt]["ort"]
	var beste := -1
	var wert := INF
	for i in figuren.size():
		var o: Vector3 = figuren[i]["ort"]
		var tiefer := o.z - von.z
		if (hoch and tiefer > -0.9) or (not hoch and tiefer < 0.9):
			continue
		var d := absf(tiefer) * 10.0 + absf(o.x - von.x)
		if d < wert:
			wert = d
			beste = i
	return beste


func _input(ereignis: InputEvent) -> void:
	if ereignis is InputEventKey and ereignis.pressed:
		var code := (ereignis as InputEventKey).keycode
		if not ereignis.echo or code in [KEY_LEFT, KEY_RIGHT, KEY_UP, KEY_DOWN]:
			taste(code)
		get_viewport().set_input_as_handled()


func zu() -> void:
	TafelKlick.zu()
	Ton.spiele(get_tree().root, "ui-fenster-zu")
	geschlossen.emit()
	queue_free()


# ------------------------------------------------------------------ Beschriftung

func _male() -> void:
	var ci := _ui
	Stil.holo = true
	Stil.schreibe(ci, Vector2(14, 16), tr("HANGAR DES TECHNOCLAN"), Stil.GROSS, LILA.lightened(0.45))
	Stil.holo = false
	if figuren.is_empty() and not akten_offen:
		var r := Rect2(160, 148, 320, 44)
		ci.draw_colored_polygon(Stil.holo_umriss(r, 11.0), HangarTafeln.GRUND)
		Stil.holo_tafel(ci, r, 1.0, _t, false)
		Stil.holo = true
		Stil.schreibe_mittig(ci, Vector2(320, 163), tr("Noch niemand."), Stil.GROSS, Color.WHITE)
		Stil.holo = false
		Stil.schreibe_mittig(ci, Vector2(320, 178), tr("Wer dich in Befehl 24 ärgert, verdient sich hier einen Namen."), Stil.KLEIN, Stil.HOLO_TEXT)
	if gewaehlt < 0 and not akten_offen and not (sonde != null and sonde.gewaehlt):
		tafeln.namen()
		tafeln.stempel()
		if sonde != null and sonde.steht() and not sonde.gewaehlt:   # Namensschild von Sonde 7 (unter der Maus heller)
			var ort := sonde.bild.global_position + Vector3(0, 3.1, 0)
			if not kamera.is_position_behind(ort):
				var k := _ui_punkt(kamera.unproject_position(ort) * _halter.scale)
				tafeln.schattenschrift(Vector2(k.x, k.y - 4.0), tr("Oberkommando"), Stil.KLEIN, Color("e8dcff") if sonde.hover else Color("c8a8ff"))
				tafeln.schattenschrift(Vector2(k.x, k.y - 13.0), "SONDE 7", Stil.NORMAL, Color.WHITE if sonde.hover else Color("e8dcff"))   # sprache: fest (Name)
	if akten_offen:
		tafeln.akten()
	tafeln.knopf(ZURUECK, tr("Zurück"), ZURUECK.has_point(_maus))
	tafeln.knopf(AKTEN, tr("Akten"), AKTEN.has_point(_maus) or akten_offen)
	var hilfe := tr("Figur anklicken oder mit den Pfeiltasten wählen · Esc zurück")
	if sonde != null and sonde.laeuft():
		hilfe = tr("Klick: überspringen")
	elif akten_offen:
		hilfe = tr("Blatt anklicken oder ↑ ↓ · Esc zurück")
	elif sonde != null and sonde.gewaehlt:
		hilfe = tr("Esc zurück")
	elif schau.laeuft():
		hilfe = tr("Klick: überspringen")
	elif figuren.is_empty():
		hilfe = ""
	tafeln.schattenschrift(Vector2(626.0 - Stil.breite(hilfe, Stil.KLEIN) / 2.0, 16), hilfe, Stil.KLEIN, HangarTafeln.BLASS)
	if gewaehlt >= 0:
		tafeln.karte(figuren[gewaehlt] as Dictionary)
	elif sonde != null and sonde.gewaehlt:
		tafeln.sonde_karte()


## Die Zeilen des Steckbriefs: [Beschriftung, Wert]. Stärke und Schwäche nur, wenn Brakk sie erlebt hat, sonst „?“.
## ohne „Truppe“ und „Taktik“; der Dienstgrad steht in der Titelzeile.
static func karten_zeilen(p: Dictionary) -> Array:
	var faehig := NemesisFaehigkeiten.von_person(p)
	var gelernt := NemesisGewohnheiten.von_person(p)
	return [
		["Bilanz", Nemesis.bilanz_text(p)],   # sprache: fest (Kennungen; Beschriftung und Wert übersetzt die Karte)
		["Fähigkeit", " · ".join(PackedStringArray(faehig.map(func(f: Variant) -> String: return NemesisFaehigkeiten.name_von(str(f))))) if not faehig.is_empty() else "—"],   # sprache: fest (Kennung)
		["Gelernt von dir", " · ".join(PackedStringArray(gelernt.map(func(a: Variant) -> String: return NemesisGewohnheiten.name_von(str(a))))) if not gelernt.is_empty() else "—"],   # sprache: fest (Kennung)
		["Spielt wie du", NemesisLernen.duell_text(p) if NemesisLernen.duell_text(p) != "" else "—"],   # der Herausforderer   # sprache: fest (Kennung)
		["Stärke", str(Nemesis.STAERKEN.get(str(p.get("staerke", "")), "?")) if bool(p.get("staerke_bekannt", false)) else "?"],   # sprache: fest (Kennung)
		["Schwäche", str(Nemesis.SCHWAECHEN.get(str(p.get("schwaeche", "")), "?")) if bool(p.get("schwaeche_bekannt", false)) else "?"],   # sprache: fest (Kennung)
		["Titel", Nemesis.titel_text(p) if Nemesis.titel_text(p) != "" else "—"],   # sprache: fest (Kennung)
	]


## die Zeilen der Karte, dazu „Vergeltung“, sobald er sie einmal gezeigt hat.
static func karten_zeilen_alle(p: Dictionary) -> Array:
	var aus := karten_zeilen(p)
	if str(p.get("vergeltung", "")) != "":
		aus.append(["Vergeltung", "kopiert %s" % str(p["vergeltung"])])   # sprache: fest (Kennung; die Karte übersetzt mit Nemesis.satz)
	return aus
