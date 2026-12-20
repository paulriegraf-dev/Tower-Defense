class_name HdAnsicht
extends Node3D
## HD-2D-Ansicht (Grafik „HD-2D“, 16.11.): dasselbe Spiel, aber in 3D wie die Stilprobe –
## geneigte Kamera (Formeln aus Terrain-Conquester), Zoom mit Einrasten auf saubere Pixelstufen, Mauern als Blöcke.
##
## Die Spiellogik bleibt komplett in 2D. Diese Ansicht zeigt sie nur anders:
## - Zwei SubViewports teilen sich die 2D-Welt des Hauptfensters und zeigen je eine Schicht (visibility_layer):
##   den Boden (Karte) und eine Deckschicht (Effekte, Lebensbalken, Ringe, Nebel). Beide liegen als Flächen in 3D.
## - Jedes Sprite2D unter den Figuren (Truppen, Gegner, Türme, Zonenbauten) bekommt ein Sprite3D, das zur Kamera schaut.
## - Erdwälle werden zu Mauerblöcken; ihre Oberseite zeigt den Boden-Viewport (Stützenfarben, Stellung, Panzer ...).
## - Das Hauptfenster zeigt selbst nur noch die Oberfläche (HUD, Menüs) über der 3D-Ansicht.
## Bedienung: Mausrad zoomt (rastet ein), mittlere Maustaste ziehen oder Pfeiltasten schwenken, Pos1 = ganze Karte.

var H := 0.8                   # Wandhöhe in Feldern (18.11.: veränderlich – die Ego-Sicht zieht die Mauern hoch)
const SCHICHT_OBERFLAECHE := 1
const SCHICHT_KARTE := 2
const SCHICHT_DECKE := 4
const SCHICHT_FIGUR := 8        # Sprites der Figuren: nur als Sprite3D zu sehen

var spiel: Node
var karte: Karte
var kamera: Camera3D
var _boden_vp: SubViewport
var _decke_vp: SubViewport
var _waende: MeshInstance3D
var _wand_sig := -1
var _wand_in := 0.0
var buehne: Befehl24Einsturz = null   # Auftakt von Befehl 24: leere Bühne, dann fällt die Karte herab
var _bilder := {}               # instance_id eines Sprite2D -> Sprite3D
var _umrisse := {}              # instance_id -> Sprite3D: Umriss, der durch Wände scheint (wie in der Stilprobe)
var _umriss_shader: Shader
var _umriss_shader_immer: Shader   # Befehl 24 – Umriss der Benannten (immer sichtbar)
var _umriss_mat := {}           # Farbe (html) -> ShaderMaterial je Textur
var umriss_an := true
var _balken := {}               # instance_id -> [Hintergrund, Füllung] (Lebensbalken über der Figur)
var _punkte := {}               # H7a (1.12.): instance_id -> Sprite3D: Punkt statt Umriss für weiter entfernte Verdeckte (Ego-Sicht)
var _verdeckt: Array = []       # H7a: verdeckte Figuren dieses Bilds als [Abstand zur Kamera, instance_id]
var _umriss_nah := {}           # H7a: die nächsten davon (aus dem letzten Bild) – nur sie bekommen den Umriss
var _weiss: ImageTexture
var ego: Node = null           # Ego-Sicht (ego_modus.gd) aktiv – sie führt dann die Kamera
var _decke_mat: StandardMaterial3D

# Kamera: z = Zoom 0 (weit) .. 1 (nah); cx, cz = Blickpunkt in Feldern
var _z := 0.5
var _tz := 0.5
var _cx := Werte.SPALTEN / 2.0
var _cz := Werte.ZEILEN / 2.0
var _tcx := _cx
var _tcz := _cz
var _z_min := 0.0
var _einrast_in := -1.0
var _zieht := false
var _rad_bild := -1             # Mausrad: Bildnummer und schon gezählter Zoom in diesem Bild
var _rad_summe := 0.0


func einrichten(p_spiel: Node) -> void:
	spiel = p_spiel
	karte = spiel.karte
	var w: int = Werte.SPALTEN * Werte.ZELLE
	var h: int = Werte.ZEILEN * Werte.ZELLE
	_boden_vp = _neuer_viewport(w, h, SCHICHT_KARTE, false)
	_decke_vp = _neuer_viewport(w, h, SCHICHT_DECKE, true)
	get_viewport().canvas_cull_mask = SCHICHT_OBERFLAECHE
	# Eltern werden mit ihren Kindern ausgeblendet: das Spiel selbst (zeichnet nichts) in allen Schichten, die Figurengruppe in der Deckschicht
	(spiel as CanvasItem).visibility_layer = SCHICHT_OBERFLAECHE | SCHICHT_KARTE | SCHICHT_DECKE | SCHICHT_FIGUR
	spiel.figuren.visibility_layer = SCHICHT_DECKE
	for k in spiel.get_children():
		if k == karte or k is HeldAura or k is HeldSteuerung:   # am Boden unter allen Figuren, dort mischen Farben richtig
			_setze_schicht(k, SCHICHT_KARTE)
		elif k == spiel.figuren:
			_setze_schicht_figuren(k)
		elif k is Node2D:
			_setze_schicht(k, SCHICHT_DECKE)   # Effekte, Marken, Nebel
	get_tree().node_added.connect(_bei_neuem_knoten)

	# Boden: dunkle Umgebung, die Karte, darüber die Deckschicht
	_kulisse()
	var boden_mat := _farbmaterial(Color.WHITE)
	boden_mat.albedo_texture = _boden_vp.get_texture()
	boden_mat.texture_repeat = false   # sonst greift die unterste Bildzeile auf die oberste über (heller Strich am Rand)
	var boden := _flaeche(Vector2(Werte.SPALTEN, Werte.ZEILEN), boden_mat)
	boden.position = Vector3(Werte.SPALTEN / 2.0, 0.0, Werte.ZEILEN / 2.0)
	var decke_mat := _farbmaterial(Color.WHITE)
	decke_mat.albedo_texture = _decke_vp.get_texture()
	decke_mat.texture_repeat = false
	decke_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	decke_mat.no_depth_test = true
	_decke_mat = decke_mat
	decke_mat.render_priority = 10
	var decke := _flaeche(Vector2(Werte.SPALTEN, Werte.ZEILEN), decke_mat)
	decke.position = Vector3(Werte.SPALTEN / 2.0, 0.02, Werte.ZEILEN / 2.0)

	_waende = MeshInstance3D.new()
	add_child(_waende)
	# Licht wie in der Stilprobe: Umgebungslicht plus ein Richtungslicht von vorn links oben (nur Mauern und Blöcke sind beleuchtet)
	var sonne := DirectionalLight3D.new()
	sonne.light_energy = 0.75
	add_child(sonne)
	sonne.look_at_from_position(Vector3(-6, 14, 9), Vector3.ZERO, Vector3.UP)
	var umwelt := WorldEnvironment.new()
	var env := Environment.new()
	# Himmel: dunkles Blau oben, dunstiger Horizont hinter den Bergen
	var himmel := ProceduralSkyMaterial.new()
	himmel.sky_top_color = Color("0c1420")
	himmel.sky_horizon_color = Color("34445a")
	himmel.ground_horizon_color = Color("34445a")
	himmel.ground_bottom_color = Color("0b0f14")
	himmel.sun_angle_max = 0.0
	var sky := Sky.new()
	sky.sky_material = himmel
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color.WHITE
	env.ambient_light_energy = 0.62
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	# Dunst in der Ferne (wie die Stilprobe): Kulisse verblasst nach hinten
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_light_color = Color("0e1418")
	env.fog_depth_begin = 40.0
	env.fog_depth_end = 110.0
	env.fog_depth_curve = 1.0
	env.fog_density = 1.0
	# leichtes Glühen der hellen Lichter – 18.11.: nicht am Handy/Tablet (Weichzeichnen übers ganze Bild in mehreren
	# Stufen, am PC ~0,25 ms GPU bei 1080p; am Handy bei voller Pixeldichte ein Vielfaches)
	env.glow_enabled = not Touch.ohne_maus()
	env.glow_intensity = 0.5
	env.glow_bloom = 0.04
	env.glow_hdr_threshold = 0.85
	umwelt.environment = env
	add_child(umwelt)
	_umgebung = env
	sparen = sparen or OS.get_environment("TD_SPAREN") != "" or _web_gross()
	if sparen:
		env.glow_enabled = false
	_vignette()

	kamera = Camera3D.new()
	kamera.near = 0.5
	kamera.far = 400.0
	add_child(kamera)
	kamera.make_current()
	ShaderHalter.vorwaermen.call_deferred(self, kamera, BrakkFx.alle_sheets())   # alle Effekt-Shader beim Start übersetzen (Browser: kein Hänger beim ersten Einsatz); einen Schritt später, wenn die Lichter stehen
	var passend := _passend_z()
	_z_min = passend   # weiter heraus als „ganze Karte“ nicht: sonst sieht man das Ende der Landschaft
	if OS.get_environment("TD_ZOOM") != "":
		passend = float(OS.get_environment("TD_ZOOM"))   # für Testbilder
	if OS.get_environment("TD_DRAUF") != "":
		_drauf = 1.0
		_tdrauf = 1.0
	_z = passend
	_tz = passend
	_kamera_setzen()
	_vorwaermen.call_deferred()


func _exit_tree() -> void:
	if _warm_bilder > 0 and get_viewport() != null:
		get_viewport().set_meta("hd_vorwaermen", false)
	if karte != null:
		karte.waben_raum = false   # ohne HD-Ansicht wieder die 2D-Kuppel
	if is_instance_valid(_vignette_ebene):
		_vignette_ebene.queue_free()
	# zurück auf die normale 2D-Ansicht (das Hauptfenster bleibt beim Szenenwechsel bestehen)
	get_viewport().canvas_cull_mask = 0xFFFFFFFF
	if get_tree().node_added.is_connected(_bei_neuem_knoten):
		get_tree().node_added.disconnect(_bei_neuem_knoten)
	if is_instance_valid(spiel):
		(spiel as CanvasItem).visibility_layer = SCHICHT_OBERFLAECHE
		for k in spiel.get_children():
			if k is Node2D:
				_setze_schicht(k, SCHICHT_OBERFLAECHE)


func _neuer_viewport(w: int, h: int, maske: int, durchsichtig: bool) -> SubViewport:
	var vp := SubViewport.new()
	vp.size = Vector2i(w, h)
	vp.world_2d = get_viewport().world_2d
	vp.canvas_cull_mask = maske
	vp.transparent_bg = durchsichtig
	vp.disable_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	add_child(vp)
	vp.canvas_transform = Transform2D(0.0, Vector2(0, -Werte.KARTE_OBEN))
	return vp


func _farbmaterial(farbe: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = farbe
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


func _flaeche(groesse: Vector2, mat: Material) -> MeshInstance3D:
	var pm := PlaneMesh.new()
	pm.size = groesse
	var mi := MeshInstance3D.new()
	mi.mesh = pm
	mi.material_override = mat
	add_child(mi)
	return mi


var _vp_netz := 0.0

## „Leistung sparen“ – nur im Browser. Braucht ein Bild 2 s lang im Schnitt über 19 ms (unter ~52 Bildern/s), gehen
## Glühen und Tilt-Shift (liest jedes Bild das ganze Bild zurück) aus und bleiben es bis zum Neuladen der Seite; die
## Ränder bleiben dunkel wie am Handy. Am PC außerhalb des Browsers ändert sich nie etwas. Zum Ansehen: TD_SPAREN=1.
## 12.12. (Paul: Brakk-Modus ruckelte im Browser stark): gemessen im Browser auf Pauls PC (GTX 1080) – bei 1080p 60
## Bilder/s, bei 4K-Fläche 48 Bilder/s, ohne Glühen wieder 60. Das Glühen kostet mit der Pixelzahl; darum im Browser
## ab WEB_GROSS_PIXEL Bildpunkten von Anfang an ohne Glühen (spätes Abschalten kostet einen Hänger beim Umbau des
## Shaders), und die Schwelle für das automatische Sparen liegt jetzt bei 19 statt 25 ms.
const SPAREN_MS := 19.0
const SPAREN_SEK := 2.0
const WEB_GROSS_PIXEL := 2560 * 1440


## Browser mit großer Zeichenfläche (z. B. 4K oder 1440p mit Skalierung)?
func _web_gross() -> bool:
	if not OS.has_feature("web"):
		return false
	var g := DisplayServer.window_get_size()
	return g.x * g.y > WEB_GROSS_PIXEL
static var sparen := false
## Browser, zweite Stufe (immer noch über SPAREN_MS nach dem Abschalten des Glühens): Schichten im Takt wie in der Ego-Sicht.
static var sparen_takt := false
var _umgebung: Environment
var _spar_sek := 0.0
var _spar_bilder := 0

func _sparen_pruefen(echt: float) -> void:
	if sparen_takt or not OS.has_feature("web") or get_viewport().disable_3d or echt > 0.25:
		return   # Menü davor oder ein einzelner Hänger (Tab im Hintergrund, Laden) zählt nicht
	if Ladebild._aktiv != null or ShaderHalter.laeuft() or (EinstiegBereit.gestartet() and not EinstiegBereit.bereit()):
		# Ladebild, Vorwärmen und Trockenlauf sind absichtlich langsam. Zählten sie, schaltete das Sparen das Glühen ab – die
		# vorgewärmten Shader-Varianten (mit Glühen) passten dann nicht mehr, alles würde im Spiel neu übersetzt.
		_spar_sek = 0.0
		_spar_bilder = 0
		return
	if _web_gross() and not sparen:
		sparen = true   # Fenster erst nachträglich groß (Vollbild)
		_sparen_an()
		return
	_spar_sek += echt
	_spar_bilder += 1
	if _spar_sek < SPAREN_SEK:
		return
	if _spar_sek * 1000.0 / _spar_bilder > SPAREN_MS:
		if sparen:
			sparen_takt = true   # Stufe 2: Boden und Decke auch in der Draufsicht nur im Takt
		else:
			sparen = true
			_sparen_an()
	_spar_sek = 0.0
	_spar_bilder = 0


func _sparen_an() -> void:
	_umgebung.glow_enabled = false
	# ohne Glühen braucht jeder Shader eine andere Variante: einmal gebündelt vorwärmen statt bei jedem ersten Einsatz
	ShaderHalter.vorwaermen.call_deferred(self, kamera, BrakkFx.alle_sheets())
	if is_instance_valid(_vignette_ebene):
		_vignette_ebene.queue_free()
	_vignette()

## Wird dieses Teil neu gezeichnet, muss auch das Bild seiner Schicht neu. Das Signal kommt vor dem Rendern
## desselben Bilds.
func _beobachte(n: CanvasItem) -> void:
	if not n.draw.is_connected(_schicht_neu):
		n.draw.connect(_schicht_neu.bind(n))


func _schicht_neu(n: CanvasItem) -> void:
	if _boden_vp == null or get_viewport() == null or get_viewport().disable_3d or WebMess.vp_aus:
		return
	if ego != null or _takt_an():
		# 12.12. (Browser-Messung): In der Ego-/Schulter-Sicht zeichnen Pfeile, Puls, Schatten und Brakk die beiden
		# Schichten jedes Bild neu – das ganze Spielfeld (1792×896) zweimal je Bild, zwei Drittel aller Zeichenobjekte.
		# Aus Augenhöhe reicht EGO_SCHICHT_HZ; das Neuzeichnen wird gesammelt und in _schichten_takt ausgelöst.
		if n.visibility_layer & SCHICHT_KARTE:
			_boden_offen = true
		if n.visibility_layer & SCHICHT_DECKE:
			_decke_offen = true
		return
	if n.visibility_layer & SCHICHT_KARTE:
		_boden_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	if n.visibility_layer & SCHICHT_DECKE:
		_decke_vp.render_target_update_mode = SubViewport.UPDATE_ONCE


const EGO_SCHICHT_HZ := 30.0

## „HD-2D leicht“ mit 60 Bildern/s: Boden und Decke auch in der Draufsicht nur im Takt (bei 30 Bildern/s ohnehin).
func _takt_an() -> bool:
	return (HandyLeistung.leicht() and Engine.max_fps != 30) or sparen_takt
var _boden_offen := false
var _decke_offen := false
var _schicht_ms := 0


## Ego-/Schulter-Sicht: gesammelte Änderungen höchstens EGO_SCHICHT_HZ-mal je Sekunde zeichnen – Boden und Decke
## abwechselnd, nie beide im selben Bild (sonst wechseln leichte und schwere Bilder, das ruckelt bei 120/144 Hz).
var _decke_dran := false

func _schichten_takt() -> void:
	var jetzt := Time.get_ticks_msec()
	if jetzt - _schicht_ms < int(500.0 / EGO_SCHICHT_HZ):
		return
	var decke := _decke_offen and (_decke_dran or not _boden_offen)
	if decke:
		_decke_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
		_decke_offen = false
	elif _boden_offen:
		_boden_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
		_boden_offen = false
	else:
		return
	_decke_dran = not decke
	_schicht_ms = jetzt


func _setze_schicht(n: Node, schicht: int) -> void:
	if n is CanvasItem:
		(n as CanvasItem).visibility_layer = schicht
		_beobachte(n)
	for k in n.get_children():
		_setze_schicht(k, schicht)


func _setze_schicht_figuren(n: Node) -> void:
	for k in n.get_children():
		if k is CanvasItem:
			(k as CanvasItem).visibility_layer = SCHICHT_FIGUR if k is Sprite2D else SCHICHT_DECKE
		_setze_schicht_figuren(k)


func _bei_neuem_knoten(n: Node) -> void:
	if not (n is CanvasItem) or not is_instance_valid(spiel):
		return
	if spiel.figuren.is_ancestor_of(n):
		(n as CanvasItem).visibility_layer = SCHICHT_FIGUR if n is Sprite2D else SCHICHT_DECKE
	elif karte.is_ancestor_of(n) or n is HeldAura or n is HeldSteuerung:
		(n as CanvasItem).visibility_layer = SCHICHT_KARTE
	elif n.get_parent() == spiel and n is Node2D:
		(n as CanvasItem).visibility_layer = SCHICHT_DECKE
	else:
		return
	_beobachte(n)


# ------------------------------------------------------------------ jedes Bild

func _process(delta: float) -> void:
	var echt := delta / maxf(Engine.time_scale, 0.01)   # Kamera unabhängig vom Spieltempo
	# Boden und Decke nicht zeichnen, solange das Startmenü davor liegt (es schaltet dann das 3D ab)
	# nur zeichnen, wenn sich etwas geändert hat – jedes neu gezeichnete Teil der beiden Schichten meldet sich
	# (_beobachte). Laufen Truppen oder Gegner herum, bewegt sich ständig etwas; sonst viermal je Sekunde als Netz.
	_vp_netz -= echt
	# Die Formations-Vorschau (VorschauSpiel) kennt keine Phase: Dort läuft immer etwas.
	var laeuft: bool = not ("phase" in spiel) or spiel.phase == 1 or not spiel.einheiten.is_empty() or not spiel.gegner.is_empty() or spiel.phantom_modus != "" or ego != null
	if _boden_vp != null:
		if get_viewport().disable_3d:
			_boden_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
			_decke_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
		elif WebMess.vp_aus:
			pass
		elif ego != null or _takt_an():
			if _vp_netz <= 0.0 or (ego == null and laeuft):
				_vp_netz = 0.25
				_boden_offen = true
				_decke_offen = true
			_schichten_takt()
		elif laeuft or _vp_netz <= 0.0:
			_vp_netz = 0.25
			_boden_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
			_decke_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	_sparen_pruefen(echt)
	if ego == null:
		_kamera_weiter(echt)
	_wand_in -= echt
	if _wand_in <= 0.0:
		_wand_in = 0.2
		var sig := [karte.feld, karte.ausbau, karte.stuetze_von.size(), karte.panzer.size(), Werte.wand_stil].hash()   # Hash statt Text: ~20× billiger
		if sig != _wand_sig and _bau.is_empty():
			_wand_sig = sig
			_baue_waende()
	if not _bau.is_empty():
		_waende_weiter()
	_spiegle_figuren()
	_bauten_bilder()
	_klon_weiter()
	_schilde_weiter()
	if _kuppel == null:
		_kuppel = HdKuppel.new(self)
	_kuppel.weiter()   # Schildkuppel als Halbkugel im Raum
	_wuerfe_weiter()
	_drohnen_weiter()   # Spähdrohnen der Batterien schweben
	_leucht_weiter()
	_bauvorschau()
	_zuschauer_weiter(echt)
	if buehne != null:
		buehne.nach_bild()


## Steht auf diesem Feld ein Mauerblock (Erdwall ohne Tor)?
func ist_hoch(z: Vector2i) -> bool:
	return karte.feld.get(z, -1) == Karte.WALL and karte.ausbau.get(z, Karte.FREI) != Karte.TOR


## Wie ist_hoch, aber fürs Bild: das MG-Nest steht flach (im Ego-Modus bleibt das Feld trotzdem ein Hindernis).
func _hoch(z: Vector2i) -> bool:
	return ist_hoch(z) and not _mg_flach(z) and not karte.pp_flach(z)


## MG-Nest (Sonde 7) steht als eigener Turm auf dem Boden – kein Mauerblock, keine Brüstung darunter.
func _mg_flach(z: Vector2i) -> bool:
	return Werte.mg_stellung() and karte.ausbau.get(z, Karte.FREI) == Karte.STELLUNG


## Das Blatt als Image, je Blatt nur einmal geholt: im Browser liest get_image() es von der Grafikkarte zurück und hält das Bild an.
func blatt_bild(tex: Texture2D) -> Image:
	var id := tex.get_instance_id()
	if not _blatt_bilder.has(id):
		var bild := tex.get_image()
		if bild != null and bild.is_compressed():
			bild.decompress()
		_blatt_bilder[id] = bild
	return _blatt_bilder[id]


## Leere (ganz durchsichtige) Zeilen am unteren Rand eines Bildausschnitts – zwischengespeichert je Bild und Ausschnitt.
var _leer_cache := {}

func _leer_unten(tex: Texture2D, r: Rect2) -> int:
	var schluessel := "%d|%s" % [tex.get_instance_id(), r]
	if _leer_cache.has(schluessel):
		return int(_leer_cache[schluessel])
	var bild := blatt_bild(tex)
	var leer := 0
	if bild != null:
		var ri := Rect2i(r)
		for y in range(ri.end.y - 1, ri.position.y - 1, -1):
			var voll := false
			for x in range(ri.position.x, ri.end.x):
				if bild.get_pixel(x, y).a > 0.05:
					voll = true
					break
			if voll:
				break
			leer += 1
		if leer >= ri.size.y:
			leer = 0
	_leer_cache[schluessel] = leer
	return leer


## Vorgabe Paul: Waffenhöhe je Einheitentyp, Besatzung im Turm – Mündung einer Figur, wie sie gerade zu sehen ist – aus
## ihrem Sprite3D (Bild, Größe, Spiegelung, Turmplatz der Besatzung) statt einer festen Höhe für alle Typen. Die Mündung
## im Bild ist die vorderste deckende Spalte im Waffenbereich (15–80 % der Bildhöhe von oben), ihre Höhe die Mitte der
## deckenden Punkte dort. Ergebnis auf der Deckschicht (wie deck_punkt), Vector2.INF, wenn es kein sichtbares Bild gibt.
var _muendung_cache := {}   # "Textur|Ausschnitt" -> Vector2 (Bildpunkt im Ausschnitt, ungespiegelt)
var _blatt_bilder := {}  # Textur-ID -> Image

func figur_muendung(s: Sprite2D) -> Vector2:
	if kamera == null or ego != null or s == null:
		return Vector2.INF
	var b: Sprite3D = _bilder.get(s.get_instance_id())
	if b == null or not b.visible or b.texture == null:
		return Vector2.INF
	var r := b.region_rect if b.region_enabled else Rect2(Vector2.ZERO, b.texture.get_size())
	var m := _muendung_im_bild(b.texture, r)
	if m == Vector2.INF:
		return Vector2.INF
	var x := (r.size.x - 1.0 - m.x if b.flip_h else m.x) + 0.5 + b.offset.x
	var y := b.offset.y + r.size.y - m.y - 0.5
	var basis := kamera.global_transform.basis
	var p3 := b.global_position + basis.x * (x * b.pixel_size * b.scale.x) + basis.y * (y * b.pixel_size * b.scale.y)
	var bild := kamera.unproject_position(p3)
	var o := kamera.project_ray_origin(bild)
	var ray := kamera.project_ray_normal(bild)
	if absf(ray.y) < 0.0001:
		return Vector2.INF
	var q := o + ray * ((0.02 - o.y) / ray.y)
	return Vector2(q.x * Werte.ZELLE, q.z * Werte.ZELLE + Werte.KARTE_OBEN)


func _muendung_im_bild(tex: Texture2D, r: Rect2) -> Vector2:
	var schluessel := "%d|%s" % [tex.get_instance_id(), r]
	if _muendung_cache.has(schluessel):
		return _muendung_cache[schluessel]
	var bild := blatt_bild(tex)
	var ergebnis := Vector2.INF
	if bild != null:
		var ri := Rect2i(r)
		var y0 := ri.position.y + int(ri.size.y * 0.15)
		var y1 := ri.position.y + int(ri.size.y * 0.8)
		for x in range(ri.end.x - 1, ri.position.x - 1, -1):
			var summe := 0.0
			var n := 0
			for y in range(y0, y1):
				if bild.get_pixel(x, y).a > 0.5:
					summe += y
					n += 1
			if n > 0:
				ergebnis = Vector2(x - ri.position.x, summe / n - ri.position.y)
				break
	_muendung_cache[schluessel] = ergebnis
	return ergebnis


## wie _leer_unten, aber die leeren Zeilen am oberen Rand (für den Lebensbalken in der Ego-Sicht).
func _leer_oben(tex: Texture2D, r: Rect2) -> int:
	var schluessel := "o%d|%s" % [tex.get_instance_id(), r]
	if _leer_cache.has(schluessel):
		return int(_leer_cache[schluessel])
	var bild := blatt_bild(tex)
	var leer := 0
	if bild != null:
		var ri := Rect2i(r)
		for y in range(ri.position.y, ri.end.y):
			var voll := false
			for x in range(ri.position.x, ri.end.x):
				if bild.get_pixel(x, y).a > 0.05:
					voll = true
					break
			if voll:
				break
			leer += 1
		if leer >= ri.size.y:
			leer = 0
	_leer_cache[schluessel] = leer
	return leer


func _welt_3d(p: Vector2, hoehe: float) -> Vector3:
	return Vector3(p.x / Werte.ZELLE, hoehe, (p.y - Werte.KARTE_OBEN) / Werte.ZELLE)


# ------------------------------------------------------------------ Figuren als Sprite3D

func _spiegle_figuren() -> void:
	var gesehen := {}
	_umriss_nah = BrakkSicht.naechste(_verdeckt)   # H7a (1.12.)
	_verdeckt = []
	_sammle(spiel.figuren, gesehen)
	for id in _punkte.keys():
		if not gesehen.has(id):
			(_punkte[id] as Node).queue_free()
			_punkte.erase(id)
	for id in _bilder.keys():
		if not gesehen.has(id):
			(_bilder[id] as Node).queue_free()
			_bilder.erase(id)
	for id in _umrisse.keys():
		if not gesehen.has(id):
			(_umrisse[id] as Node).queue_free()
			_umrisse.erase(id)
	for id in _balken.keys():
		if not gesehen.has(id):
			for n: Node in _balken[id]:
				n.queue_free()
			_balken.erase(id)
	_tuerme_durchsichtig()


func _sammle(n: Node, gesehen: Dictionary) -> void:
	for k in n.get_children():
		if k is Sprite2D:
			_spiegle(k as Sprite2D, gesehen)
		if k.get_child_count() > 0:
			_sammle(k, gesehen)


func _spiegle(s: Sprite2D, gesehen: Dictionary) -> void:
	var id := s.get_instance_id()
	gesehen[id] = true
	var b: Sprite3D = _bilder.get(id)
	if b == null:
		b = Sprite3D.new()
		b.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		b.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		b.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
		b.shaded = false
		b.double_sided = true
		b.centered = false
		add_child(b)
		_bilder[id] = b
	var sichtbar := s.is_visible_in_tree() and s.texture != null
	b.visible = sichtbar
	if not sichtbar:
		# versteckte Figur (Besatzung im MG-Nest) – auch Umriss und Lebensbalken ausblenden
		if _umrisse.has(id):
			(_umrisse[id] as Sprite3D).visible = false
		for n: Node in _balken.get(id, []):
			n.visible = false
		if _punkte.has(id):
			(_punkte[id] as Sprite3D).visible = false
		return
	# Leistung – jede Eigenschaft nur setzen, wenn sie sich ändert: Sprite3D baut bei flip_h, modulate, pixel_size,
	# offset oder billboard sonst in jedem Bild sein Netz neu (bei allen Figuren). Ergebnis wie vorher.
	if b.texture != s.texture:
		b.texture = s.texture
	if b.region_enabled != s.region_enabled:
		b.region_enabled = s.region_enabled
	if b.region_rect != s.region_rect:
		b.region_rect = s.region_rect
	if b.flip_h != s.flip_h:
		b.flip_h = s.flip_h
	var faerbung := s.modulate * s.self_modulate
	var eltern := s.get_parent()
	if eltern is CanvasItem:
		faerbung *= (eltern as CanvasItem).modulate
	if b.modulate != faerbung:
		b.modulate = faerbung
	var pixel := absf(s.global_scale.x) / float(Werte.ZELLE)
	var stauch := Vector3(1.0, absf(s.global_scale.y / s.global_scale.x) if s.global_scale.x != 0.0 else 1.0, 1.0)   # Stauchen (Landung, Ruck)
	if b.scale != stauch:
		b.scale = stauch
	if eltern is Gegner and (eltern as Gegner).typ not in ["belagerung", "schwarm"]:
		pixel *= 0.85   # Gegner etwas kleiner: in den engen Gängen stehen viele dicht beieinander
	if ego != null and eltern is Einheit and eltern.has_meta("figur_max_px") and s == (eltern as Einheit)._sprite:
		pixel = _hoechstens_px(eltern as Node2D, s, pixel * stauch.y, float(eltern.get_meta("figur_max_px"))) / stauch.y   # Boss-Präsenz 1c
	if absf(b.pixel_size - pixel) > 0.000001:   # pixel_size ist einfach genau, `pixel` doppelt: mit != wäre es immer anders
		b.pixel_size = pixel
	var groesse: Vector2 = s.region_rect.size if s.region_enabled else s.texture.get_size()
	var o := s.offset - (groesse / 2.0 if s.centered else Vector2.ZERO)
	# 2D: das Bild reicht von o bis o + groesse (y nach unten). 3D: y nach oben, die Unterkante liegt am Fußpunkt.
	var versatz := Vector2(o.x, -(o.y + groesse.y))
	var traeger: Node2D = eltern as Node2D if eltern is Node2D else s
	var hoehe := H if _hoch(karte.zelle_bei(traeger.global_position)) else 0.0
	if traeger.has_meta("hd_wallhoehe"):
		hoehe = H * float(traeger.get_meta("hd_wallhoehe"))   # Koloss zwischen Wall (1) und Boden (0)
	var ort := _welt_3d(s.global_position, hoehe + 0.002)
	# Ego-Sicht – aus Augenhöhe schwebten die Figuren: Das Bild drehte sich ganz zur Kamera, sein Fuß lag 22 px
	# südlich (für die Schrägsicht) und unten sind oft leere Zeilen. Hier stehen sie aufrecht auf ihrem echten Fußpunkt
	# (dort liegt auch der Schatten), ohne leere Zeilen. Die Draufsicht bleibt wie sie ist.
	var billboard := BaseMaterial3D.BILLBOARD_ENABLED
	if ego == null and traeger is Einheit and (traeger as Einheit).im_turm():
		# Stufen v2: Besatzung – seitlich oben am Turm, etwas vor dessen Bild (sonst verdeckt er sie)
		ort = _welt_3d(traeger.global_position + Vector2(14, 12), hoehe + Werte.BESATZUNG_HOEHE_HD)
	if ego != null:
		billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
		if traeger is Gegner or traeger is Einheit:
			ort = _welt_3d(traeger.global_position, hoehe + 0.002)
			if traeger is Gegner:
				# der Hunde-Sprung hebt das Billboard ab (die Sprite-Position y zählt hier nicht, nur die Trägerposition)
				ort.y += (traeger as Gegner).sprung_hoch * Werte.BRAKK_SPRUNG_HOEHE_FELD
			elif traeger.has_meta("hebt_ab"):
				if traeger.has_meta("grund_bezug"):
					ort.y = float(traeger.get_meta("grund_bezug")) + 0.002   # Sonde-7-Boss – Höhe gegen die Krone, mit der sie gerechnet wurde
				ort.y += float(traeger.get_meta("hebt_ab"))   # Befehl 24 – beim Bergungs-Beam hebt die Figur ab
			if traeger.has_meta("rueckstoss"):
				ort += _welt_3d(traeger.global_position + Vector2(traeger.get_meta("rueckstoss")), 0.0) - _welt_3d(traeger.global_position, 0.0)   # Boss-Präsenz 2: Rückstoß (nur Bild)
		if traeger.has_meta("leer_unten_fest") and traeger is Einheit and s == (traeger as Einheit)._sprite:
			versatz.y -= float(traeger.get_meta("leer_unten_fest"))   # Sonde-7-Boss – fester Fußpunkt (kein Wippen je Bild)
		else:
			versatz.y -= _leer_unten(s.texture, s.region_rect if s.region_enabled else Rect2(Vector2.ZERO, s.texture.get_size()))
	if s.has_meta("hd_vor"):
		ort += kamera.global_basis.z.normalized() * float(s.get_meta("hd_vor"))   # Ebenen eines Bilds am selben Fußpunkt (MG-Stellung)
	if b.offset != versatz:
		b.offset = versatz
	if b.position != ort:
		b.position = ort
	var neigung := float(traeger.get_meta("neigung", 0.0)) if ego != null and traeger is Einheit and s == (traeger as Einheit)._sprite else 0.0
	if neigung != 0.0:
		billboard = BaseMaterial3D.BILLBOARD_DISABLED   # Boss-Präsenz 1d: vorgebeugt (zur Kamera gedreht, um den Fußpunkt geneigt)
	var rollt_schief := ego == null and traeger is TurmBild and traeger.rotation != 0.0   # PliPlop neigt sich beim Rollen
	if rollt_schief:
		billboard = BaseMaterial3D.BILLBOARD_DISABLED
	var fest: Variant = traeger.get_meta("bild_fest") if ego != null and traeger.has_meta("bild_fest") else null   # Übungshalle: Bild steht fest zur Halle
	if fest != null:
		billboard = BaseMaterial3D.BILLBOARD_DISABLED
		var dreh := Basis(Vector3.UP, float(fest)) * Basis.from_scale(stauch)
		if b.basis != dreh:
			b.basis = dreh
	if b.billboard != billboard:
		b.billboard = billboard
	if neigung != 0.0:
		var zu := kamera.global_position - b.global_position
		var w := deg_to_rad(neigung) * (1.0 if b.flip_h else -1.0)
		b.basis = Basis(Vector3.UP, atan2(zu.x, zu.z)) * Basis(Vector3.BACK, w) * Basis.from_scale(stauch)
		b.set_meta("geneigt", true)
	elif rollt_schief:
		b.basis = kamera.global_basis.orthonormalized() * Basis(Vector3.BACK, -traeger.rotation) * Basis.from_scale(stauch)
		b.set_meta("geneigt", true)
	elif b.has_meta("geneigt"):
		b.remove_meta("geneigt")
		b.basis = Basis.from_scale(stauch)
	b.set_meta("turm", traeger is TurmBild)
	if traeger is HeldFx and not b.has_meta("effekt"):
		b.set_meta("effekt", true)   # Staub und Funken machen Türme nicht durchsichtig
	if ego != null and traeger is Einheit and s != (traeger as Einheit)._sprite:
		# Ego-Sicht – Nebenbilder einer Truppe (Rangwinkel der Benannten) tragen keinen eigenen zweiten Balken
		for n: Node in _balken.get(id, []):
			n.visible = false
	else:
		_lebensbalken(id, traeger, b, groesse)
	# Umriss durch Wände: Gegner rot, eigene Bodentruppen violett (nicht für Türme und Truppen oben auf dem Wall)
	var farbe := Color(0, 0, 0, 0)
	var immer := false
	var breite_px := Werte.BOSS_UMRISS_PX
	if traeger is Einheit and traeger.has_meta("telegraph_umriss") and s == (traeger as Einheit)._sprite:
		farbe = traeger.get_meta("telegraph_umriss")   # Boss-Präsenz 1a: Ansage – pulsierender Umriss in der Telegraph-Farbe
		breite_px = Werte.BOSS_TELEGRAPH_UMRISS_PX
		immer = true
	elif traeger is Einheit and traeger.has_meta("nemesis_umriss") and s == (traeger as Einheit)._sprite:
		farbe = traeger.get_meta("nemesis_umriss")   # Befehl 24 – Benannte immer mit farbigem Umriss (Narben dunkler)
		immer = true
	elif umriss_an and hoehe == 0.0 and _hinter_wall(traeger.global_position):
		# nur hinter einem Erdwall (16.11.: sonst lenkt das Rot ab – Bäume, Kulisse und Bauten lösen keinen Umriss aus)
		if traeger is Gegner or (traeger is Einheit and not traeger is Kommandant and spiel.get("order24") != null):
			farbe = Color(1.0, 0.35, 0.4, 0.12)   # Alpha = Füllung innen; der Rand ist immer kräftig (1.12., H4: in Befehl 24 sind die Technoclan-Truppen Gegner)
		elif traeger is Einheit:
			farbe = Color(0.75, 0.55, 1.0, 0.12)
	var punkt := false
	if ego != null and not immer and farbe.a > 0.0:   # H7a (1.12., Paul): nur die nächsten Verdeckten mit Umriss, der Rest als Punkt
		_verdeckt.append([b.position.distance_to(kamera.global_position), id])
		punkt = not _umriss_nah.has(id)
		if punkt:
			_punkt(id, b, Color(farbe, 0.9), groesse)
			farbe = Color(0, 0, 0, 0)
	if not punkt and _punkte.has(id):
		(_punkte[id] as Sprite3D).visible = false
	var u: Sprite3D = _umrisse.get(id)
	if farbe.a <= 0.0:
		if u != null:
			u.visible = false
		return
	if u == null:
		u = Sprite3D.new()
		u.centered = false
		add_child(u)
		_umrisse[id] = u
	u.visible = true
	if u.texture != b.texture:
		u.texture = b.texture
	if u.region_enabled != b.region_enabled:
		u.region_enabled = b.region_enabled
	if u.region_rect != b.region_rect:
		u.region_rect = b.region_rect
	if u.flip_h != b.flip_h:
		u.flip_h = b.flip_h
	if u.pixel_size != b.pixel_size:
		u.pixel_size = b.pixel_size
	if u.offset != b.offset:
		u.offset = b.offset
	var frei := b.has_meta("geneigt") and immer
	if frei:
		u.transform = b.transform   # Boss-Präsenz 1d: der Umriss neigt sich mit (der Shader lässt die Lage dann stehen)
	elif u.position != b.position or u.basis != Basis.IDENTITY:
		u.transform = Transform3D(Basis.IDENTITY, b.position)
	var mat := _umriss_material(b.texture, farbe, immer, breite_px, frei)
	if u.material_override != mat:
		u.material_override = mat


## Steht direkt vor diesem Punkt (zur Kamera hin, ein oder zwei Felder) ein Mauerblock, der ihn verdecken kann?
func _hinter_wall(p: Vector2) -> bool:
	var z := karte.zelle_bei(p)
	for d in [Vector2i(0, 1), Vector2i(0, 2), Vector2i(-1, 1), Vector2i(1, 1)]:
		if _hoch(z + d):
			return true
	return false


## Boss-Präsenz 1c (7.12., Paul): Bildgröße `pixel` (Welt je Blattpunkt) so begrenzen, dass die Blattzelle von `s` auf dem
## Bildschirm höchstens `max_px` Punkte hoch ist (bei 1080 Zeilen) – auch direkt vor der Kamera.
func _hoechstens_px(traeger: Node2D, s: Sprite2D, pixel: float, max_px: float) -> float:
	if kamera == null:
		return pixel
	var zelle_h: float = s.region_rect.size.y if s.region_enabled else float(s.texture.get_height())
	# Boss-Präsenz (7.12., Paul: „nicht plötzlich 2 cm groß“): gemessen wird die sichtbare Figur des Stehbilds, nicht die
	# Zelle mit ihren leeren Zeilen – gleiches Maß für alle Bilder des Blatts, die Größe springt nicht.
	var steh := Rect2(0.0, 0.0, zelle_h, zelle_h)
	zelle_h = maxf(1.0, zelle_h - float(_leer_oben(s.texture, steh)) - float(_leer_unten(s.texture, steh)))
	var d := maxf(0.05, kamera.global_position.distance_to(_welt_3d(traeger.global_position, 0.6 + float(traeger.get_meta("hebt_ab", 0.0)))))
	var px := zelle_h * pixel / (2.0 * d * tan(deg_to_rad(kamera.fov) * 0.5)) * 1080.0
	return pixel * max_px / px if px > max_px else pixel


## H7a (1.12., Paul): Punkt in der Umrissfarbe auf Brusthöhe – für verdeckte Figuren ohne Umriss (scheint durch Wände).
func _punkt(id: int, b: Sprite3D, farbe: Color, groesse: Vector2) -> void:
	var p: Sprite3D = _punkte.get(id)
	if p == null:
		if _weiss == null:
			var img := Image.create(32, 4, false, Image.FORMAT_RGBA8)
			img.fill(Color.WHITE)
			_weiss = ImageTexture.create_from_image(img)
		p = Sprite3D.new()
		p.texture = _weiss
		p.region_enabled = true
		p.region_rect = Rect2(0, 0, 4, 4)
		p.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		p.shaded = false
		p.no_depth_test = true
		p.centered = false
		p.pixel_size = 1.0 / 40.0
		p.render_priority = 19
		add_child(p)
		_punkte[id] = p
	p.visible = true
	var versatz := Vector2(-2.0, (groesse.y * b.pixel_size) * 40.0 * 0.6)
	if p.offset != versatz:
		p.offset = versatz
	if p.position != b.position:
		p.position = b.position
	if p.modulate != farbe:
		p.modulate = farbe


## Lebensbalken als kleines 3D-Bild über dem Kopf (nur wenn die Figur Schaden hat).
func _lebensbalken(id: int, traeger: Node, b: Sprite3D, groesse: Vector2) -> void:
	var zeigen := (traeger is Gegner or traeger is Einheit) and float(traeger.get("leben")) < float(traeger.get("max_leben"))
	if traeger.has_meta("balken_breite"):
		zeigen = true   # Zwischenziel in Befehl 24 (Pilot): Balken immer, auch bei vollem Leben
	elif zeigen and ego != null:
		zeigen = BrakkSicht.balken_zeigen(ego, traeger)   # H7a (1.12., Paul): Ego-Sicht – nur der Anvisierte und Benannte/Bosse
	var paar: Array = _balken.get(id, [])
	if not zeigen:
		for n: Node3D in paar:
			n.visible = false
		return
	if paar.is_empty():
		if _weiss == null:
			var img := Image.create(32, 4, false, Image.FORMAT_RGBA8)
			img.fill(Color.WHITE)
			_weiss = ImageTexture.create_from_image(img)
		for i in 2:
			var s := Sprite3D.new()
			s.texture = _weiss
			s.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			s.shaded = false
			s.no_depth_test = true
			s.centered = false
			s.region_enabled = true
			s.pixel_size = 1.0 / 40.0
			s.render_priority = 20 + i
			add_child(s)
			paar.append(s)
		_balken[id] = paar
	var anteil := clampf(float(traeger.get("leben")) / maxf(float(traeger.get("max_leben")), 0.001), 0.0, 1.0)
	var hoehe_px := (groesse.y * b.pixel_size) * 40.0 + 2.0   # über dem Bild, in Balken-Pixeln
	if ego != null:
		# Ego-Sicht – knapp über dem Kopf (oberste gefüllte Zeile), nicht über der ganzen Blattzelle:
		# in Befehl 24 stand der Balken sonst so hoch, dass er zu einer Figur weiter hinten zu gehören schien
		var r := b.region_rect if b.region_enabled else Rect2(Vector2.ZERO, b.texture.get_size())
		hoehe_px = (b.offset.y + groesse.y - _leer_oben(b.texture, r)) * b.pixel_size * b.scale.y * 40.0 + 2.0
	var grund: Sprite3D = paar[0]
	var fuell: Sprite3D = paar[1]
	grund.visible = true
	fuell.visible = true
	# Lesbarkeit (16.11.): kurze Balken – kleine Einheiten 16, große 26 Pixel breit (vorher 32: im Pulk ein Balkenteppich)
	var gross: bool = traeger is Gegner and (traeger as Gegner).typ in ["belagerung", "schwarm", "schild", "sphaere"]
	var breite := float(traeger.get_meta("balken_breite", 26.0 if gross else 16.0))
	# Leistung – nur bei Änderung setzen (Sprite3D baut sonst in jedem Bild sein Netz neu)
	var rahmen := Rect2(0, 0, breite + 2.0, 4)
	var fuellung := Rect2(0, 0, maxf(1.0, breite * anteil), 2)
	# in Befehl 24 sind die Technoclan-Truppen Brakks Gegner – roter Balken wie beim roten Umriss (H4)
	var feind := traeger is Gegner or (ego != null and traeger is Einheit and not traeger is Kommandant and spiel.get("order24") != null)
	var fuell_farbe := Color("ff5a4d") if feind else Color("7fe0ff")
	var grund_versatz := Vector2(-(breite + 2.0) / 2.0, hoehe_px)
	var fuell_versatz := Vector2(-breite / 2.0, hoehe_px + 1.0)
	if grund.region_rect != rahmen:
		grund.region_rect = rahmen
	if grund.modulate != Color(0, 0, 0, 0.7):
		grund.modulate = Color(0, 0, 0, 0.7)
	if grund.offset != grund_versatz:
		grund.offset = grund_versatz
	if grund.position != b.position:
		grund.position = b.position
	if fuell.region_rect != fuellung:
		fuell.region_rect = fuellung
	if fuell.modulate != fuell_farbe:
		fuell.modulate = fuell_farbe
	if fuell.offset != fuell_versatz:
		fuell.offset = fuell_versatz
	if fuell.position != b.position:
		fuell.position = b.position


## Material für den Umriss: zeichnet nur dort, wo etwas davor steht (umgekehrter Tiefentest), einfarbig und halb durchsichtig.
func _umriss_material(tex: Texture2D, farbe: Color, immer: bool = false, breite_px: float = 1.5, frei: bool = false) -> ShaderMaterial:
	var schluessel := str(tex.get_instance_id()) + farbe.to_html() + ("i%.2f%s" % [breite_px, "f" if frei else ""] if immer else "")
	if _umriss_mat.has(schluessel):
		return _umriss_mat[schluessel]
	if immer:
		# Befehl 24 – Umriss der Benannten, immer sichtbar (normaler Tiefentest). Boss-Präsenz 1b (7.12.):
		# fest `breite` Bildschirmpunkte breit (bei 1080 Zeilen) statt eines Bildpunkts des Blatts – wächst nicht mit dem Billboard.
		# `frei` = 1: die Lage des Sprite3D bleibt stehen (vorgebeugter Boss), sonst zur Kamera gedreht.
		if _umriss_shader_immer == null:
			_umriss_shader_immer = ShaderHalter.shader("""shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix;
uniform sampler2D bild : filter_nearest, source_color;
uniform vec4 farbe : source_color;
uniform float breite = 1.5;
uniform float frei = 0.0;
void vertex() {
	if (frei < 0.5) {
		MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0] * length(MODEL_MATRIX[0].xyz), INV_VIEW_MATRIX[1] * length(MODEL_MATRIX[1].xyz), INV_VIEW_MATRIX[2] * length(MODEL_MATRIX[2].xyz), MODEL_MATRIX[3]);
	}
	MODELVIEW_MATRIX[3].z += 0.02;
	MODELVIEW_NORMAL_MATRIX = mat3(MODELVIEW_MATRIX);
}
void fragment() {
	vec4 c = texture(bild, UV);
	if (c.a >= 0.5) { discard; }
	vec2 px = fwidth(UV) * breite * VIEWPORT_SIZE.y / 1080.0;
	float nah = 0.0;
	for (int i = 0; i < 8; i++) {
		vec2 r = vec2(cos(float(i) * 0.7854), sin(float(i) * 0.7854));
		nah = max(nah, texture(bild, UV + r * px).a);
		nah = max(nah, texture(bild, UV + r * px * 0.5).a);
	}
	if (nah < 0.5) { discard; }
	ALBEDO = farbe.rgb;
	ALPHA = 0.95 * farbe.a;
}
""")
		var mi := ShaderMaterial.new()
		mi.shader = _umriss_shader_immer
		mi.set_shader_parameter("bild", tex)
		mi.set_shader_parameter("farbe", farbe)
		mi.set_shader_parameter("breite", breite_px)
		mi.set_shader_parameter("frei", 1.0 if frei else 0.0)
		mi.render_priority = 5
		_umriss_mat[schluessel] = mi
		return mi
	if _umriss_shader == null:
		_umriss_shader = ShaderHalter.shader("""shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, depth_test_inverted, blend_mix;
uniform sampler2D bild : filter_nearest, source_color;
uniform vec4 farbe : source_color;
void vertex() {
	// Billboard wie bei den Sprite3D
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0] * length(MODEL_MATRIX[0].xyz), INV_VIEW_MATRIX[1] * length(MODEL_MATRIX[1].xyz), INV_VIEW_MATRIX[2] * length(MODEL_MATRIX[2].xyz), MODEL_MATRIX[3]);
	// ein Stück zur Kamera hin: sonst „verdeckt“ die Figur sich selbst und der Umriss liegt immer lila über ihr (16.11.)
	MODELVIEW_MATRIX[3].z += 0.12;
	MODELVIEW_NORMAL_MATRIX = mat3(MODELVIEW_MATRIX);
}
void fragment() {
	// nur der Rand der Figur (1 Bildpunkt) kräftig, innen ein Hauch – eine volle rote Fläche war zu viel (16.11.)
	vec4 c = texture(bild, UV);
	if (c.a < 0.5) { discard; }
	vec2 px = 1.0 / vec2(textureSize(bild, 0));
	float rand = 0.0;
	if (texture(bild, UV + vec2(px.x, 0.0)).a < 0.5) { rand = 1.0; }
	if (texture(bild, UV - vec2(px.x, 0.0)).a < 0.5) { rand = 1.0; }
	if (texture(bild, UV + vec2(0.0, px.y)).a < 0.5) { rand = 1.0; }
	if (texture(bild, UV - vec2(0.0, px.y)).a < 0.5) { rand = 1.0; }
	ALBEDO = farbe.rgb;
	ALPHA = rand > 0.5 ? 0.9 : farbe.a;
}
""")
	var m := ShaderMaterial.new()
	m.shader = _umriss_shader
	m.set_shader_parameter("bild", tex)
	m.set_shader_parameter("farbe", farbe)
	m.render_priority = 5
	_umriss_mat[schluessel] = m
	return m


## Steht eine Figur dicht hinter einem Turm, wird der Turm halb durchsichtig (wie das Pixelraster in der Stilprobe).
func _tuerme_durchsichtig() -> void:
	var figuren: Array[Vector3] = []
	for id in _bilder:
		var b: Sprite3D = _bilder[id]
		if b.visible and not b.get_meta("turm", false) and not b.has_meta("effekt"):
			figuren.append(b.position)
	for id in _bilder:
		var b: Sprite3D = _bilder[id]
		if not b.visible or not b.get_meta("turm", false):
			continue
		var hinten := false
		for p in figuren:
			if absf(p.x - b.position.x) < 0.7 and b.position.z - p.z > 0.1 and b.position.z - p.z < 1.6:
				hinten = true
				break
		b.alpha_cut = SpriteBase3D.ALPHA_CUT_DISABLED if hinten else SpriteBase3D.ALPHA_CUT_DISCARD
		b.modulate.a = 0.55 if hinten else 1.0


## Batterien und Schildgeneratoren stehen als Sprite3D auf ihrem Feld (die Karte zeichnet in HD-2D nur Sockel und Zähler).
var _bauten := {}   # Zelle -> Sprite3D
## die Batterie soll ganz zu sehen sein. Sie steht mitten auf ihren zwei Feldern. Liegt die Pilotenfabrik
## südlich davor, rückt das Bild etwas nach hinten, und die Fabrik ist kleiner. Stände ohne zweites Feld (ältere Phantome):
## Das Bild rückt nur von der Fabrik weg. In der Ego-Sicht zählt allein die Mitte der zwei Felder.
const PILOT_MASSSTAB := 1.25
const BATTERIE_RUCK := Vector2(18, 20)

func _batterie_ruck(z: Vector2i, partner: Vector2i, teil: Vector2i) -> Vector2:
	var mitte := Vector2(teil - z) * Werte.ZELLE * 0.5 if teil != Karte.KEINE else Vector2.ZERO
	if partner == Karte.KEINE or ego != null:
		return mitte
	var weg := Vector2(z - partner)
	var ruck := Vector2(weg.x * BATTERIE_RUCK.x if teil == Karte.KEINE else 0.0, minf(0.0, weg.y) * BATTERIE_RUCK.y)
	return mitte + ruck   # südlich der Fabrik steht sie ohnehin davor


## Maßstab der Pilotenfabrik auf `z`: voll, wenn die Batterie seitlich auf eigenen zwei Feldern steht.
func _pilot_massstab(z: Vector2i, batterie: Vector2i, teil: Vector2i) -> float:
	return FABRIK_MASSSTAB if ego != null or (teil != Karte.KEINE and batterie.y == z.y) else PILOT_MASSSTAB


const FABRIK_MASSSTAB := 1.5   # Fabrikbild etwas größer als ein Mauerblock (16.11.: 1.4 → 1.5, wirkt massiver)

func _bauten_bilder() -> void:
	var gesehen := {}
	for z: Vector2i in karte.feld:
		var typ: int = karte.feld[z]
		if typ != Karte.BATTERIE and typ != Karte.GENERATOR and typ != Karte.FABRIK:
			continue
		gesehen[z] = true
		var b: Sprite3D = _bauten.get(z)
		if b == null:
			b = _neues_bild()
			_bauten[z] = b
			if typ == Karte.FABRIK and not _bauten_erstes:
				_fabrik_seit[z] = Time.get_ticks_msec() / 1000.0
		var m := karte.mitte(z)
		if typ == Karte.FABRIK:
			# 64-px-Bild füllt das Feld (1 Bildpixel = 1 Kartenpixel), Fuß in Zeile 56
			b.texture = karte.neu_bild(karte.fabrik_bild(z))
			b.region_rect = Rect2(0, 0, 64, 64)
			b.flip_h = false
			b.pixel_size = (_pilot_massstab(z, karte.paar[z], karte.batterie_teil.get(karte.paar[z], Karte.KEINE)) if karte.paar.has(z) else FABRIK_MASSSTAB) / Werte.ZELLE
			b.offset = Vector2(-32, -(64 - 57))
			# in der Ego-Sicht mittig und aufrecht auf dem Sockel (von schräg oben passt der Südrand besser)
			b.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y if ego != null else BaseMaterial3D.BILLBOARD_ENABLED
			_fabrik_einsetzen(z, b, _welt_3d(m + (Vector2(0, 4) if ego != null else Vector2(0, 26)), FABRIK_SOCKEL + 0.01))
		elif typ == Karte.BATTERIE:
			b.texture = karte.neu_bild(karte.batterie_bild_pfad(z))   # Bild je Pfad
			var t: float = karte.batterie_schuss.get(z, -1.0)
			b.region_rect = Rect2(0, 0, 48, 48) if t < 0.0 else Rect2(mini(8, int(t / 0.7 * 9.0)) * 48, 48, 48, 48)
			b.flip_h = karte.batterie_blick.get(z, false)
			b.pixel_size = 2.0 / Werte.ZELLE
			b.offset = Vector2(-24, -2)
			b.position = _welt_3d(m + Vector2(0, 16) + _batterie_ruck(z, karte.paar.get(z, Karte.KEINE), karte.batterie_teil.get(z, Karte.KEINE)), 0.002)
		else:
			b.texture = TurmBild.schild_bild(karte)   # Kern pulst
			b.region_rect = TurmBild.schild_quelle(z)
			b.pixel_size = 2.0 / Werte.ZELLE
			b.offset = Vector2(-31, -2)
			b.position = _welt_3d(m + Vector2(0, 24), 0.002)
		b.modulate = Color(0.5, 0.5, 0.55) if karte.ausgefallen.has(z) else Color.WHITE
	# Hauptquartier und Checkpoint-Fahnen
	var extra := {karte.basis: "basis"}
	if karte.cp_aktiv:
		for i in karte.checkpoints.size():
			extra[karte.checkpoints[i]] = "cp_feind" if karte.cp_feind[i] else "cp"
	for z: Vector2i in extra:
		gesehen[z] = true
		var b: Sprite3D = _bauten.get(z)
		if b == null:
			b = _neues_bild()
			_bauten[z] = b
		var m := karte.mitte(z)
		b.pixel_size = 2.0 / Werte.ZELLE
		b.modulate = Color.WHITE
		b.flip_h = false
		if extra[z] == "basis":
			# große Technoclan-Festung (128 px), Gegenstück zur Maschinen-Kuppel der Myriaden
			b.texture = karte.neu_bild("gebaeude/basis_gross.png")
			b.region_rect = Rect2(0, 0, 128, 128)
			b.pixel_size = 1.7 / Werte.ZELLE
			b.offset = Vector2(-57, -(128 - 111))
			b.position = _welt_3d(m + Vector2(0, 26), 0.002)
			# Übungshalle: aufrecht, nur um die Hochachse zur Kamera gedreht (kippt nicht in Wand und Boden)
			b.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y if ego != null and karte.has_meta("basis_aufrecht") else BaseMaterial3D.BILLBOARD_ENABLED
		else:
			b.texture = karte.neu_bild("gebaeude/checkpoint_feind.png" if extra[z] == "cp_feind" else "gebaeude/checkpoint.png")
			b.region_rect = Rect2(0, 0, 48, 48)
			b.offset = Vector2(-25, -(48 - 45))
			b.position = _welt_3d(m + Vector2(0, 22), 0.002)
	for z in _bauten.keys():
		if not gesehen.has(z):
			(_bauten[z] as Node).queue_free()
			_bauten.erase(z)
			_fabrik_seit.erase(z)
	_bauten_erstes = false


## Bauvorschau als richtige Form (16.11.): Mauer als durchsichtiger Block, Fabrik, Turm, Batterie (mit Pilotenfabrik)
## und Schildgenerator als halb durchsichtiges Bild an ihrem Platz. Rot = geht hier nicht.
var _geist_block: MeshInstance3D
var _geist_mat: StandardMaterial3D
var _geister: Array[Sprite3D] = []

var _brustwehr_geist: MeshInstance3D

func _bauvorschau() -> void:
	if _geist_block == null:
		_geist_block = MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(0.9, H, 0.9)
		_geist_block.mesh = box
		_geist_mat = StandardMaterial3D.new()
		_geist_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_geist_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_geist_block.material_override = _geist_mat
		add_child(_geist_block)
		for i in 2:
			var g := _neues_bild()
			g.alpha_cut = SpriteBase3D.ALPHA_CUT_DISABLED   # halb durchsichtig
			g.render_priority = 5
			_geister.append(g)
	_geist_block.visible = false
	for g in _geister:
		g.visible = false
	var z := karte.vorschau_zelle
	var typ := karte.vorschau_typ
	if typ == Karte.FREI or not karte.in_karte(z):
		return
	var ok := karte.vorschau_ok
	var puls := 0.55 + 0.1 * sin(Time.get_ticks_msec() / 160.0)
	var farbe := Color(1, 1, 1, puls) if ok else Color(1.0, 0.35, 0.35, puls)
	if typ == Karte.WALL or not ok:
		_geist_block.visible = true
		var hoch := H if typ == Karte.WALL else 0.12
		(_geist_block.mesh as BoxMesh).size = Vector3(0.9, hoch, 0.9)
		_geist_block.position = Vector3(z.x + 0.5, hoch / 2.0, z.y + 0.5)
		_geist_mat.albedo_color = Color(0.45, 0.85, 1.0, 0.38) if ok else Color(1.0, 0.3, 0.3, 0.38)
		if typ == Karte.WALL or not ok:
			return
	# Energiewand (16.11.): ein Ausbau macht aus dem flachen Feld einen vollen Tech-Mauerblock. Damit man sieht, wie es
	# danach aussieht, steht der ganze Block als Geist da – bei der Stellung mit Brüstung.
	if _brustwehr_geist == null:
		_brustwehr_geist = MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.92, 0.34, 0.12)
		_brustwehr_geist.mesh = bm
		var bwm := StandardMaterial3D.new()
		bwm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		bwm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		bwm.albedo_color = Color(0.5, 0.95, 1.0, 0.6)
		bwm.render_priority = 6
		_brustwehr_geist.material_override = bwm
		add_child(_brustwehr_geist)
	_brustwehr_geist.visible = false
	if Werte.wand_stil == "energie" and typ in [Karte.STELLUNG, Karte.TOR, Karte.PANZER, Karte.TURM] and karte.inhalt(z) == Karte.WALL \
			and karte.ausbau.get(z, Karte.FREI) == Karte.FREI and not karte.stuetze_von.has(z):
		_geist_block.visible = true
		(_geist_block.mesh as BoxMesh).size = Vector3(1.0, H, 1.0)
		_geist_block.position = Vector3(z.x + 0.5, H / 2.0, z.y + 0.5)
		_geist_mat.albedo_color = Color(0.55, 0.78, 0.95, 0.42)
		if typ == Karte.STELLUNG:
			_brustwehr_geist.visible = true
			_brustwehr_geist.position = Vector3(z.x + 0.5, H + 0.17, z.y + 0.9)
	var m := karte.mitte(z)
	if ego != null and not _geist_block.visible:   # das Zielfeld leuchtet am Boden
		_geist_block.visible = true
		(_geist_block.mesh as BoxMesh).size = Vector3(0.94, 0.04, 0.94)
		_geist_block.position = Vector3(z.x + 0.5, (H if _hoch(z) else 0.0) + 0.03, z.y + 0.5)
		_geist_mat.albedo_color = Color(0.45, 0.85, 1.0, 0.45)
	var g := _geister[0]
	g.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	g.modulate = farbe
	g.flip_h = false
	match typ:
		Karte.FABRIK:
			_geist_fabrik(g, z, "gebaeude/fabrik_grund.png")
		Karte.BATTERIE:
			g.visible = true
			g.texture = karte.neu_bild("batterie/bat_0.png")
			g.region_rect = Rect2(0, 0, 48, 48)
			g.pixel_size = 2.0 / Werte.ZELLE
			g.offset = Vector2(-24, -2)
			g.position = _welt_3d(m + Vector2(0, 16) + _batterie_ruck(z, karte.vorschau_partner, karte.vorschau_teil), 0.01)
			if karte.vorschau_partner != Karte.KEINE:
				_geister[1].modulate = farbe
				_geist_fabrik(_geister[1], karte.vorschau_partner, "gebaeude/fabrik_pilot.png")
				_geister[1].pixel_size = _pilot_massstab(karte.vorschau_partner, z, karte.vorschau_teil) / Werte.ZELLE
		Karte.GENERATOR:
			g.visible = true
			g.texture = karte.neu_bild("tuerme/schild.png")
			g.region_rect = Rect2(0, 0, 64, 64)
			g.pixel_size = 2.0 / Werte.ZELLE
			g.offset = Vector2(-31, -2)
			g.position = _welt_3d(m + Vector2(0, 24), 0.01)
		Karte.TURM:
			var b := TurmBild.bild_info(karte, z, 0, -1.0, 1.0)
			var q: Rect2 = b["quelle"]
			var anker: Vector2 = b["anker"]
			g.visible = true
			g.texture = b["bild"]
			g.region_rect = q
			g.pixel_size = 2.0 / Werte.ZELLE
			g.offset = Vector2(-anker.x, anker.y - q.size.y)
			g.position = _welt_3d(m + Vector2(0, 24), (H if _hoch(z) else 0.0) + 0.01)


func _geist_fabrik(g: Sprite3D, z: Vector2i, bild: String) -> void:
	g.visible = true
	g.texture = karte.neu_bild(bild)
	g.region_rect = Rect2(0, 0, 64, 64)
	g.pixel_size = FABRIK_MASSSTAB / Werte.ZELLE
	g.offset = Vector2(-32, -(64 - 57))
	# in der Ego-Sicht genau da, wo die Fabrik danach steht (_bauten_bilder) – sonst rutscht das Bild je
	# nach Blickrichtung neben das Feld
	g.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y if ego != null else BaseMaterial3D.BILLBOARD_ENABLED
	g.position = _welt_3d(karte.mitte(z) + (Vector2(0, 4) if ego != null else Vector2(0, 26)), FABRIK_SOCKEL + 0.01 if ego != null else 0.05)


func _neues_bild() -> Sprite3D:
	var b := Sprite3D.new()
	b.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	b.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	b.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	b.shaded = false
	b.double_sided = true
	b.centered = false
	b.region_enabled = true
	add_child(b)
	return b


# ------------------------------------------------------------------ Mauerblöcke

## Mauerstil in HD-2D (Werte.wand_stil): "tech" = Tech-Mauer wie in der Stilprobe (abgeschrägte Kanten, Licht,
## Kontaktschatten), "block" = schlichte Blöcke, "energie" = Energiewand (Sockel, Pfeiler, Abtastfeld).
## Stellungen und Turm-Stützen sind immer Tech-Mauer. Tore sind ein Durchgang mit zwei Pfeilern und Energiebalken.
const FASE := 0.08
var _flaechen := {}   # Materialname -> SurfaceTool (beim Bauen)
var _mats := {}       # Materialname -> Material


func _wand_materialien() -> void:
	var licht := func(m: StandardMaterial3D) -> StandardMaterial3D:
		m.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
		m.roughness = 1.0
		return m
	_mats["oben"] = licht.call(_farbmaterial(Color.WHITE))
	(_mats["oben"] as StandardMaterial3D).albedo_texture = _boden_vp.get_texture()
	(_mats["oben"] as StandardMaterial3D).albedo_color = WandGrafik.toenung(true)   # Schieferblau wie in der Stilprobe (9.12.: Stil A ungetönt)
	_mats["seite"] = licht.call(_farbmaterial(Color.WHITE))
	(_mats["seite"] as StandardMaterial3D).albedo_texture = karte.neu_bild(WandGrafik.pfad("seite3d"))
	(_mats["seite"] as StandardMaterial3D).albedo_color = WandGrafik.toenung(false)
	_mats["front"] = licht.call(_farbmaterial(Color.WHITE))
	(_mats["front"] as StandardMaterial3D).albedo_texture = karte.neu_bild(WandGrafik.pfad("front3d"))
	(_mats["front"] as StandardMaterial3D).albedo_color = WandGrafik.toenung(false)
	_mats["front_hell"] = licht.call(_farbmaterial(Color.WHITE))   # Stellung – Leuchtband heller
	(_mats["front_hell"] as StandardMaterial3D).albedo_texture = WandGrafik.hell(karte.neu_bild(WandGrafik.pfad("front3d")))
	(_mats["front_hell"] as StandardMaterial3D).albedo_color = WandGrafik.toenung(false)
	# Vorgabe Paul: Technomauer Stil A – Varianten je Seite, Licht- und Pfeilerstücke, Stellungsfront, Wallpanzer (Stil E)
	for paar: Array in [["front_1", "front3d_1"], ["front_2", "front3d_2"], ["front_licht2", "front3d_licht2"], ["front_pfeiler", "front3d_pfeiler"],
			["seite_1", "seite3d_1"], ["seite_2", "seite3d_2"], ["seite_pfeiler", "seite3d_pfeiler"], ["panzer_front", "panzer_front"], ["panzer_seite", "panzer_seite"]]:
		var bild: String = paar[1]
		var m: StandardMaterial3D = licht.call(_farbmaterial(Color.WHITE))
		m.albedo_texture = karte.neu_bild(WandGrafik.pfad(bild if WandGrafik.da(bild) else ("seite3d" if bild.begins_with("seite") or bild == "panzer_seite" else "front3d")))
		m.albedo_color = WandGrafik.toenung(false) if not WandGrafik.da(bild) else Color.WHITE
		_mats[paar[0]] = m
	if WandGrafik.da("stellung3d"):
		(_mats["front_hell"] as StandardMaterial3D).albedo_texture = karte.neu_bild(WandGrafik.pfad("stellung3d"))
	if WandGrafik.da("bruestung3d"):   # Brüstung der Stellung im Stil A (sonst Farbklötze wie bisher)
		var br: StandardMaterial3D = licht.call(_farbmaterial(Color.WHITE))
		br.albedo_texture = karte.neu_bild(WandGrafik.pfad("bruestung3d"))
		br.albedo_color = Color(0.78, 0.8, 0.88)   # eine Stufe dunkler als die Mauerkrone: Deckung hebt sich ab
		_mats["bruestung"] = br
	_mats["fase"] = licht.call(_farbmaterial(Color("8d9cb0")))
	_mats["farbe"] = licht.call(_farbmaterial(Color.WHITE))
	(_mats["farbe"] as StandardMaterial3D).vertex_color_use_as_albedo = true
	_mats["leucht"] = _farbmaterial(Color.WHITE)
	(_mats["leucht"] as StandardMaterial3D).vertex_color_use_as_albedo = true
	var kontakt := _farbmaterial(Color(0, 0, 0, 0.28))
	kontakt.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	kontakt.render_priority = -1
	_mats["kontakt"] = kontakt
	var feld := _farbmaterial(Color(1, 1, 1, 0.75))
	feld.albedo_texture = karte.neu_bild("wand/scan.png")
	feld.uv1_scale = Vector3(1, 3, 1)
	feld.texture_repeat = true
	feld.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mats["feld"] = feld


## Vorgabe Paul: das erste Platzieren hing 4–5 s – Der Kompatibilitäts-Renderer übersetzt Shader erst, wenn etwas
## zum ersten Mal gezeichnet wird – bei der ersten Mauer, Fabrik oder Vorschau. Deshalb wird gleich beim Start einmal
## alles gezeichnet, was später auftaucht (Mauerteile in allen Stilen, Fabrikblock, Vorschau, Gebäudebilder,
## Leuchtgeschosse), ein paar Bilder lang mitten auf der Karte, und danach wieder entfernt. Im Startmenü liegt das
## Menü darüber, sonst blitzt es kurz auf.
var _warm: Array = []
var _warm_bilder := 0

func _vorwaermen() -> void:
	if _mats.is_empty():
		_wand_materialien()
	var z := Vector2i(Werte.SPALTEN / 2, Werte.ZEILEN / 2)
	var alt := _flaechen.duplicate()
	_flaechen.clear()
	_mauer(z, false)
	_mauer(z + Vector2i(1, 0), true)
	_bruestung(z)
	_wallpanzer(z)
	_energiewand(z + Vector2i(-1, 0))
	_tor(z + Vector2i(0, 1))
	_fabrik_block(z + Vector2i(1, 1))
	var mesh := ArrayMesh.new()
	var i := 0
	for name: String in _flaechen:
		var st: SurfaceTool = _flaechen[name]
		st.generate_normals()
		st.commit(mesh)
		if mesh.get_surface_count() > i:   # eine leere Fläche ergibt keine Oberfläche
			mesh.surface_set_material(i, _mats[name])
			i += 1
	_flaechen = alt
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	add_child(mi)
	_warm.append(mi)
	# Vorschau-Geist und Gebäudebilder
	_bauvorschau()
	_geist_block.position = _welt_3d(karte.mitte(z), 0.0) + Vector3(0, H / 2.0, 0)
	_geist_block.visible = true
	var pfade := ["gebaeude/fabrik_grund.png", "gebaeude/fabrik_pilot.png", "gebaeude/basis_gross.png", "gebaeude/checkpoint.png",
		"gebaeude/checkpoint_feind.png", "tuerme/schild.png", "batterie/bat_0.png"]
	for typ: String in karte.FABRIK_BILDER:
		pfade.append("gebaeude/fabrik_%s.png" % karte.FABRIK_BILDER[typ])
	var n := 0
	for pfad: String in pfade:
		if not ResourceLoader.exists("res://assets/neu/" + pfad):
			continue
		var b := _neues_bild()
		b.texture = karte.neu_bild(pfad)
		b.region_rect = Rect2(Vector2.ZERO, b.texture.get_size())
		b.position = _welt_3d(karte.mitte(z + Vector2i(n % 3 - 1, n / 3 - 1)), 0.0)
		_warm.append(b)
		n += 1
	for g: Sprite3D in _geister:
		g.texture = karte.neu_bild("gebaeude/fabrik_grund.png")
		g.region_rect = Rect2(Vector2.ZERO, g.texture.get_size())
		g.position = _welt_3d(karte.mitte(z), 0.0)
		g.visible = true
	# ein Leuchtgeschoss (eigenes Material mit additiver Mischung)
	spiel.effekte.leuchtschuss(karte.mitte(z), 40.0, karte.mitte(z + Vector2i(2, 0)), 10.0, Color("7fe0ff"), 0.3, 12.0)
	# Shader für Flammenteppich und Plasmagel (bodenfeuer.gd), fast durchsichtig
	spiel.effekte.brand(karte.mitte(z), 8.0, 0.05)
	spiel.effekte.gel(karte.mitte(z), 8.0, 0.05)
	_warm_bilder = 6
	# 11.12. (Paul: „die erste Fabrik hängt im Browser“): Das Startmenü schaltet das 3D-Zeichnen ab (disable_3d),
	# solange es offen ist – dann wurde hier gar nichts gezeichnet, und der Browser übersetzte die beleuchteten
	# Mauer-/Fabrik-Shader erst beim ersten Bau (Hänger ~0,5 s, im Browser sind Shader teuer). Für die Bilder des
	# Vorwärmens bleibt 3D an; das Menü liegt deckend darüber (startmenue.gd fragt die Marke ab).
	get_viewport().set_meta("hd_vorwaermen", true)
	get_viewport().disable_3d = false
	set_process_internal(true)


func _notification(what: int) -> void:
	if what == NOTIFICATION_INTERNAL_PROCESS and _warm_bilder > 0:
		_warm_bilder -= 1
		if _warm_bilder == 0:
			get_viewport().set_meta("hd_vorwaermen", false)
			for n: Node in _warm:
				if is_instance_valid(n):
					n.queue_free()
			_warm.clear()
			_geist_block.visible = false
			for g: Sprite3D in _geister:
				g.visible = false
			set_process_internal(false)


func _st(name: String) -> SurfaceTool:
	if not _flaechen.has(name):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		_flaechen[name] = st
	return _flaechen[name]


func _ist_wand(z: Vector2i) -> bool:
	return karte.feld.get(z, -1) == Karte.WALL


## F3 (26.11., Paul, Befehl 24): ein einzelner Bau als eigenes Mesh – "mauer" (wie _baue_waende: Tech-Mauer bzw.
## Block mit Fase und Krone, alle Seiten offen) oder "fabrik" (Sockel wie _fabrik_block). Liegt am Boden des Felds `z`;
## den Kontaktschatten lässt es weg (beim Fallen zeichnet der Aufrufer den wachsenden Schatten).
func einzel_mesh(z: Vector2i, art: String) -> ArrayMesh:
	if _mats.is_empty():
		_wand_materialien()
	var alt := _flaechen
	_flaechen = {}
	if art == "fabrik":
		_fabrik_block(z)
	else:
		_mauer(z, Werte.wand_stil == "block", true)
	var mesh := ArrayMesh.new()
	var i := 0
	for name: String in _flaechen:
		if name == "kontakt":
			continue
		var st: SurfaceTool = _flaechen[name]
		st.generate_normals()
		st.commit(mesh)
		if mesh.get_surface_count() > i:   # eine leere Fläche ergibt keine Oberfläche
			mesh.surface_set_material(i, _mats[name])
			i += 1
	_flaechen = alt
	return mesh


func _baue_waende() -> void:
	if OS.has_feature("web") and ego != null and _waende.mesh != null:
		_bau = {"stil": Werte.wand_stil, "flaechen": {}, "mesh": ArrayMesh.new(), "i": 0, "offen": []}
		for art in 3:
			for z: Vector2i in [karte.feld, karte.gelaende, karte.boden][art]:
				(_bau["offen"] as Array).append([art, z])
		return
	_waende.mesh = waende_mesh()


## Browser, Ego-Sicht: das Netz entsteht über mehrere Bilder und ersetzt das alte erst, wenn es fertig ist – am Stück
## hält der Neubau bei jeder fallenden Mauer das Bild 10 bis 16 ms an.
var _bau := {}
const BAU_USEC := 2500

func _waende_weiter() -> void:
	var ende := Time.get_ticks_usec() + BAU_USEC
	var alt := _flaechen
	_flaechen = _bau["flaechen"]
	var offen: Array = _bau["offen"]
	var i: int = _bau["i"]
	while i < offen.size() and Time.get_ticks_usec() < ende:
		_wand_feld(offen[i][0], offen[i][1], _bau["stil"])
		i += 1
	_bau["i"] = i
	if i >= offen.size() and Time.get_ticks_usec() < ende:
		if _flaechen.is_empty():
			_waende.mesh = _bau["mesh"]
			_bau = {}
		else:
			var name: String = _flaechen.keys()[0]   # je Bild eine Fläche
			_flaeche_fertig(name, _bau["mesh"])
			_flaechen.erase(name)
	_flaechen = alt


func _flaeche_fertig(name: String, mesh: ArrayMesh) -> void:
	var st: SurfaceTool = _flaechen[name]
	var vorher := mesh.get_surface_count()
	st.generate_normals()
	st.commit(mesh)
	if mesh.get_surface_count() > vorher:   # eine leere Fläche ergibt keine Oberfläche
		mesh.surface_set_material(vorher, _mats[name])


## Ein Feld in die Flächen schreiben: art 0 = Bauten, 1 = Felsen, 2 = Gelände mit Wirkung.
func _wand_feld(art: int, z: Vector2i, stil: String) -> void:
	if art == 1:
		# Felsen aus der Karten-Datei als unregelmäßige Steinklötze (Wasser liegt nur als Boden)
		if karte.gelaende.get(z, "") == "fels":
			_fels(z)
		return
	if art == 2:
		# Gelände mit Wirkung – Anhöhe als flacher Hügel, Wald mit Bäumen, Ruine mit Mauerresten
		match str(karte.boden.get(z, "")):
			"anhoehe":
				_huegel(z)
			"wald":
				_baeume(z)
			"ruine":
				_ruinenreste(z)
		return
	var typ: int = karte.feld.get(z, -1)
	if typ == Karte.FABRIK:
		_fabrik_block(z)
		return
	if typ != Karte.WALL:
		return
	var aus: int = karte.ausbau.get(z, Karte.FREI)
	if aus == Karte.TOR:
		_tor(z)
		return
	if _mg_flach(z) or karte.pp_flach(z):   # PliPlop steht auf dem Boden, kein Mauerblock darunter
		return
	var massiv := aus == Karte.STELLUNG or aus == Karte.TURM or karte.stuetze_von.has(z)
	if stil == "energie" and not massiv:
		_energiewand(z)
	else:
		_mauer(z, stil == "block")
	if aus == Karte.STELLUNG:
		_bruestung(z)
	if karte.panzer.has(z) and not WandGrafik.da("panzer_front"):
		_wallpanzer(z)   # mit Stil E trägt die Mauer selbst die Hex-Panzerung


## Das Netz aller Mauern, Sockel und des Geländes; mit `nur` nur die Felder darin (befehl24_einsturz.gd).
func waende_mesh(nur: Variant = null) -> ArrayMesh:
	if _mats.is_empty():
		_wand_materialien()
	_flaechen.clear()
	var stil := Werte.wand_stil
	for art in 3:
		for z: Vector2i in [karte.feld, karte.gelaende, karte.boden][art]:
			if nur == null or (nur as Dictionary).has(z):
				_wand_feld(art, z, stil)
	var mesh := ArrayMesh.new()
	for name: String in _flaechen:
		_flaeche_fertig(name, mesh)
	_flaechen.clear()
	return mesh


func _viereck(st: SurfaceTool, ecken: Array, uvs: Array = [], farbe: Color = Color.WHITE) -> void:
	# Dreiecke so, dass die Vorderseite nach außen zeigt (Normalen für das Licht); beide Seiten werden gezeichnet
	for i: int in [0, 2, 1, 0, 3, 2]:
		st.set_color(farbe)
		if not uvs.is_empty():
			st.set_uv(uvs[i])
		st.add_vertex(ecken[i])


func _uv_boden(x: float, z: float) -> Vector2:
	return Vector2(x / float(Werte.SPALTEN), z / float(Werte.ZEILEN))


func _oben_viereck(x0: float, x1: float, z0: float, z1: float, y: float) -> void:
	_viereck(_st("oben"), [Vector3(x0, y, z0), Vector3(x1, y, z0), Vector3(x1, y, z1), Vector3(x0, y, z1)],
		[_uv_boden(x0, z0), _uv_boden(x1, z0), _uv_boden(x1, z1), _uv_boden(x0, z1)])


## Tech-Mauer (bzw. schlichter Block): Körper, Oberseite mit der Karte, abgeschrägte Kanten an offenen Seiten.
## `allein`: ohne Nachbarn, alle Seiten offen (einzel_mesh, Befehl 24).
func _mauer(z: Vector2i, schlicht: bool, allein := false) -> void:
	var x0 := float(z.x)
	var x1 := x0 + 1.0
	var z0 := float(z.y)
	var z1 := z0 + 1.0
	var n := _ist_wand(z + Vector2i.UP) and not allein
	var s := _ist_wand(z + Vector2i.DOWN) and not allein
	var w := _ist_wand(z + Vector2i.LEFT) and not allein
	var o := _ist_wand(z + Vector2i.RIGHT) and not allein
	var f := 0.0 if schlicht else FASE
	var hk := H - f   # Höhe des Körpers bis zur Fase
	# Oberseite (eingerückt an offenen Seiten)
	var ix0 := x0 + (0.0 if w else f)
	var ix1 := x1 - (0.0 if o else f)
	var iz0 := z0 + (0.0 if n else f)
	var iz1 := z1 - (0.0 if s else f)
	_oben_viereck(ix0, ix1, iz0, iz1, H)
	var uv4 := [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]
	var panz := karte.panzer.has(z) and WandGrafik.da("panzer_front")   # Wallpanzer im Stil E
	var seite_name := "seite"
	if panz:
		seite_name = "panzer_seite"
	elif WandGrafik.da("seite3d_1"):
		seite_name = ["seite", "seite_1", "seite_2"][posmod(hash(z * 5 + Vector2i(2, 9)), 3)]
	# erst bei Bedarf anlegen: eine leere Fläche ergäbe beim Zusammenbau keine Oberfläche (Materialindex verrutscht)
	var seite: SurfaceTool = _st(seite_name) if (not n or not w or not o) else null
	if not s:
		var front := "front_hell" if karte.ausbau.get(z, Karte.FREI) == Karte.STELLUNG else _front_variante(z, w, o)   # Varianten
		if panz:
			front = "panzer_front"
		_viereck(_st(front), [Vector3(x0, hk, z1), Vector3(x1, hk, z1), Vector3(x1, 0, z1), Vector3(x0, 0, z1)], uv4)
		if f > 0.0:
			_viereck(_st("fase"), [Vector3(ix0, H, iz1), Vector3(ix1, H, iz1), Vector3(x1 if o else ix1, hk, z1), Vector3(x0 if w else ix0, hk, z1)])
	if not n:
		_viereck(seite, [Vector3(x1, hk, z0), Vector3(x0, hk, z0), Vector3(x0, 0, z0), Vector3(x1, 0, z0)], uv4)
		if f > 0.0:
			_viereck(_st("fase"), [Vector3(ix1, H, iz0), Vector3(ix0, H, iz0), Vector3(x0 if w else ix0, hk, z0), Vector3(x1 if o else ix1, hk, z0)])
	if not w:
		_viereck(_st("seite_pfeiler") if not panz and WandGrafik.da("seite3d_pfeiler") and n != s else seite, [Vector3(x0, hk, z0), Vector3(x0, hk, z1), Vector3(x0, 0, z1), Vector3(x0, 0, z0)], uv4)
		if f > 0.0:
			_viereck(_st("fase"), [Vector3(ix0, H, iz0), Vector3(ix0, H, iz1), Vector3(x0, hk, z1 if s else iz1), Vector3(x0, hk, z0 if n else iz0)])
	if not o:
		_viereck(_st("seite_pfeiler") if not panz and WandGrafik.da("seite3d_pfeiler") and n != s else seite, [Vector3(x1, hk, z1), Vector3(x1, hk, z0), Vector3(x1, 0, z0), Vector3(x1, 0, z1)], uv4)
		if f > 0.0:
			_viereck(_st("fase"), [Vector3(ix1, H, iz1), Vector3(ix1, H, iz0), Vector3(x1, hk, z0 if n else iz0), Vector3(x1, hk, z1 if s else iz1)])
	if not schlicht:
		# weicher Kontaktschatten am Fuß, leicht nach hinten rechts versetzt wie das Licht
		var k := 0.08
		_viereck(_st("kontakt"), [Vector3(x0 - k + 0.06, 0.006, z0 - k + 0.1), Vector3(x1 + k + 0.06, 0.006, z0 - k + 0.1),
			Vector3(x1 + k + 0.06, 0.006, z1 + k + 0.1), Vector3(x0 - k + 0.06, 0.006, z1 + k + 0.1)])


## Vorgabe Paul: „Reihen als Bauwerk“ – Front eines Mauerstücks – an Enden einer Reihe ein Pfeiler, sonst jedes dritte
## Stück (ab dem linken Ende gezählt) ein Lichtstück, dazwischen schlichte Paneele (zufällig, aber fest je Feld).
func _front_variante(z: Vector2i, w: bool, o: bool) -> String:
	if not WandGrafik.da("front3d_1"):
		return "front"
	if not w or not o:
		return "front_pfeiler" if (w or o) else "front"   # Einzelstück: mit Licht
	var k := 0
	var c := z + Vector2i.LEFT
	while _ist_wand(c) and not _ist_wand(c + Vector2i.DOWN) and k < 64:
		k += 1
		c += Vector2i.LEFT
	if k % 3 == 2:
		return "front" if (z.x + z.y) % 2 == 0 else "front_licht2"
	return ["front_1", "front_1", "front_2"][posmod(hash(z * 3 + Vector2i(7, 1)), 3)]


## Felsbrocken – ein breiter Sockel und ein kleinerer, versetzter Stein darauf (je Feld anders, aus dem Hash).
func _fels(z: Vector2i) -> void:
	var h := hash(z)
	var x0 := float(z.x)
	var z0 := float(z.y)
	var hoch := H * (0.75 + float(h % 5) * 0.08)
	var stein := Color("7a7064")
	_klotz("farbe", x0 + 0.03, x0 + 0.97, 0.0, hoch, z0 + 0.03, z0 + 0.97, stein)
	var dx := float((h >> 4) % 3) * 0.1
	var dz := float((h >> 7) % 3) * 0.1
	_klotz("farbe", x0 + 0.15 + dx, x0 + 0.65 + dx, hoch, hoch + H * 0.35, z0 + 0.15 + dz, z0 + 0.65 + dz, stein.lightened(0.12))


## Anhöhe – flache Kuppe in zwei Stufen (niedrig, damit Figuren darauf nicht versinken).
func _huegel(z: Vector2i) -> void:
	var x0 := float(z.x)
	var z0 := float(z.y)
	var erde := Color("8f8452")
	_klotz("farbe", x0, x0 + 1.0, 0.0, 0.05, z0, z0 + 1.0, erde)
	_klotz("farbe", x0 + 0.12, x0 + 0.88, 0.05, 0.09, z0 + 0.12, z0 + 0.88, erde.lightened(0.12))


## Wald – zwei bis drei Blockbäume je Feld (Stamm und zwei Kronen).
func _baeume(z: Vector2i) -> void:
	var h := hash(z)
	var stamm := Color("5a3d24")
	var krone := Color("2f6b33")
	for i in 2 + h % 2:
		var bx := float(z.x) + 0.18 + float((h >> (i * 3)) % 4) * 0.17
		var bz := float(z.y) + 0.2 + float(i) * 0.28
		var hoch := H * (0.55 + float((h >> (i * 5)) % 3) * 0.1)
		_klotz("farbe", bx + 0.07, bx + 0.15, 0.0, hoch * 0.45, bz + 0.07, bz + 0.15, stamm)
		_klotz("farbe", bx - 0.06, bx + 0.28, hoch * 0.4, hoch * 0.8, bz - 0.06, bz + 0.28, krone)
		_klotz("farbe", bx + 0.02, bx + 0.2, hoch * 0.8, hoch, bz + 0.02, bz + 0.2, krone.lightened(0.15))


## Ruine – niedrige, zerbrochene Mauerreste.
func _ruinenreste(z: Vector2i) -> void:
	var h := hash(z)
	var stein := Color("8d8a96")
	for i in 3:
		var bx := float(z.x) + 0.08 + float((h >> (i * 4)) % 3) * 0.25
		var bz := float(z.y) + 0.1 + float(i) * 0.28
		_klotz("farbe", bx, bx + 0.24, 0.0, H * (0.12 + float((h >> (i * 2)) % 3) * 0.06), bz, bz + 0.18, stein.darkened(float(i) * 0.08))


## Quader mit einer Farbe (Licht über die Normalen).
func _klotz(name: String, x0: float, x1: float, y0: float, y1: float, z0: float, z1: float, farbe: Color) -> void:
	var st := _st(name)
	_viereck(st, [Vector3(x0, y1, z0), Vector3(x1, y1, z0), Vector3(x1, y1, z1), Vector3(x0, y1, z1)], [], farbe)
	_viereck(st, [Vector3(x0, y1, z1), Vector3(x1, y1, z1), Vector3(x1, y0, z1), Vector3(x0, y0, z1)], [], farbe)
	_viereck(st, [Vector3(x1, y1, z0), Vector3(x0, y1, z0), Vector3(x0, y0, z0), Vector3(x1, y0, z0)], [], farbe)
	_viereck(st, [Vector3(x0, y1, z0), Vector3(x0, y1, z1), Vector3(x0, y0, z1), Vector3(x0, y0, z0)], [], farbe)
	_viereck(st, [Vector3(x1, y1, z1), Vector3(x1, y1, z0), Vector3(x1, y0, z0), Vector3(x1, y0, z1)], [], farbe)


## Brüstung der Stellung: zwei Pfeiler und ein niedriges Mittelstück vorn, cyane Kante, dazu niedrige Seitenwangen.
## Stil A (wand/v3/bruestung3d.png): Schutzplatten mit der Pixeltextur der Mauer, Ecksockel mit Kappe, schmale
## Schießscharte nach vorn, Lichtband wie an der Stellungsfront, Seitenwangen nach hinten abgestuft (niedriger Rücken).
## Höhen und Grundriss wie die alte Brüstung (Pfeiler 0,36, Mittelstück 0,24, vorn z1-0,16 … z1-0,04), damit Posen,
## Lafette und Mündungsfeuer der Truppen ohne Änderung passen.
func _bruestung(z: Vector2i) -> void:
	var x0 := float(z.x)
	var x1 := x0 + 1.0
	var z1 := float(z.y) + 1.0
	if _mats.has("bruestung"):
		var kappe := Color("4e6571")
		for s: float in [1.0, -1.0]:
			var a := x0 + 0.04 if s > 0.0 else x1 - 0.34
			var b := a + 0.30
			_platten_klotz(a, b, H, H + 0.34, z1 - 0.17, z1 - 0.03)                       # Ecksockel
			_klotz("farbe", a - 0.01, b + 0.01, H + 0.34, H + 0.37, z1 - 0.18, z1 - 0.02, kappe)   # Kappe
			_klotz("leucht", a + 0.07, b - 0.07, H + 0.25, H + 0.27, z1 - 0.03, z1 - 0.02, Color("70d0da"))
			var w := x0 + 0.03 if s > 0.0 else x1 - 0.11
			_platten_klotz(w, w + 0.08, H, H + 0.24, z1 - 0.38, z1 - 0.17)                # Seitenwange vorn
			_platten_klotz(w, w + 0.08, H, H + 0.13, z1 - 0.58, z1 - 0.38)                # ... nach hinten niedriger
		# zwei Schutzplatten, dazwischen die Schießscharte mit dunkler Bank
		_platten_klotz(x0 + 0.34, x0 + 0.475, H, H + 0.24, z1 - 0.15, z1 - 0.05)
		_platten_klotz(x1 - 0.475, x1 - 0.34, H, H + 0.24, z1 - 0.15, z1 - 0.05)
		_klotz("farbe", x0 + 0.475, x1 - 0.475, H, H + 0.1, z1 - 0.13, z1 - 0.07, Color("1b1a28"))
		for a: float in [x0 + 0.35, x1 - 0.465]:
			_klotz("leucht", a, a + 0.115, H + 0.16, H + 0.18, z1 - 0.05, z1 - 0.04, Color("70d0da"))
			_klotz("leucht", a + 0.03, a + 0.085, H + 0.16, H + 0.18, z1 - 0.04, z1 - 0.035, Color("e5e8e7"))
		return
	var d := Color("3a414b")
	_klotz("farbe", x0 + 0.04, x0 + 0.36, H, H + 0.36, z1 - 0.16, z1 - 0.04, d)
	_klotz("farbe", x1 - 0.36, x1 - 0.04, H, H + 0.36, z1 - 0.16, z1 - 0.04, d)
	_klotz("farbe", x0 + 0.36, x1 - 0.36, H, H + 0.24, z1 - 0.16, z1 - 0.04, d.darkened(0.1))
	_klotz("leucht", x0 + 0.04, x1 - 0.04, H + 0.36, H + 0.38, z1 - 0.16, z1 - 0.04, Color("6fe6ff"))
	_klotz("farbe", x0 + 0.02, x0 + 0.12, H, H + 0.28, z1 - 0.7, z1 - 0.16, d)
	_klotz("farbe", x1 - 0.12, x1 - 0.02, H, H + 0.28, z1 - 0.7, z1 - 0.16, d)


## Quader mit der Plattentextur der Brüstung: jede Fläche beginnt oben links im Bild (helle Oberkante oben),
## 64 × 32 Bildpunkte = 1 × 0,5 Felder – gleiche Pixeldichte wie die Mauer.
func _platten_klotz(x0: float, x1: float, y0: float, y1: float, z0: float, z1: float) -> void:
	var st := _st("bruestung")
	var bx := x1 - x0
	var by := (y1 - y0) / 0.5
	var bz := z1 - z0
	var uv := func(u: float, v: float) -> Array:
		return [Vector2(0, 0), Vector2(u, 0), Vector2(u, v), Vector2(0, v)]
	_viereck(st, [Vector3(x0, y1, z0), Vector3(x1, y1, z0), Vector3(x1, y1, z1), Vector3(x0, y1, z1)], uv.call(bx, bz / 0.5))
	_viereck(st, [Vector3(x0, y1, z1), Vector3(x1, y1, z1), Vector3(x1, y0, z1), Vector3(x0, y0, z1)], uv.call(bx, by))
	_viereck(st, [Vector3(x1, y1, z0), Vector3(x0, y1, z0), Vector3(x0, y0, z0), Vector3(x1, y0, z0)], uv.call(bx, by))
	_viereck(st, [Vector3(x0, y1, z0), Vector3(x0, y1, z1), Vector3(x0, y0, z1), Vector3(x0, y0, z0)], uv.call(bz, by))
	_viereck(st, [Vector3(x1, y1, z1), Vector3(x1, y1, z0), Vector3(x1, y0, z0), Vector3(x1, y0, z1)], uv.call(bz, by))


## Wallpanzer (16.11.): dicke Stahlplatten mit Nieten auf jeder offenen Seite der Mauer, oben eine helle Kante –
## so sieht man gepanzerte Wälle auf einen Blick (passend zum Symbol in der Bauleiste).
func _wallpanzer(z: Vector2i) -> void:
	var x0 := float(z.x)
	var x1 := x0 + 1.0
	var z0 := float(z.y)
	var z1 := z0 + 1.0
	var stahl := Color("6e7888")
	var kante := Color("aeb8c6")
	var niet := Color("dfe6ee")
	var d := 0.05     # so weit stehen die Platten vor
	var y0 := 0.06
	var y1 := H - FASE - 0.03
	var r := 0.07     # Rand zu den Ecken
	if not _ist_wand(z + Vector2i.DOWN):
		_klotz("farbe", x0 + r, x1 - r, y0, y1, z1, z1 + d, stahl)
		_klotz("farbe", x0 + r, x1 - r, y1 - 0.05, y1, z1, z1 + d + 0.01, kante)
		_klotz("farbe", x0 + 0.48, x0 + 0.52, y0, y1 - 0.05, z1 + d, z1 + d + 0.01, stahl.darkened(0.35))
		for nx: float in [x0 + r + 0.06, x1 - r - 0.06]:
			for ny: float in [y0 + 0.07, y1 - 0.12]:
				_klotz("farbe", nx - 0.03, nx + 0.03, ny - 0.03, ny + 0.03, z1 + d, z1 + d + 0.02, niet)
	if not _ist_wand(z + Vector2i.UP):
		_klotz("farbe", x0 + r, x1 - r, y0, y1, z0 - d, z0, stahl)
	if not _ist_wand(z + Vector2i.LEFT):
		_klotz("farbe", x0 - d, x0, y0, y1, z0 + r, z1 - r, stahl)
		_klotz("farbe", x0 - d - 0.01, x0, y1 - 0.05, y1, z0 + r, z1 - r, kante)
		for nz: float in [z0 + r + 0.06, z1 - r - 0.06]:
			_klotz("farbe", x0 - d - 0.02, x0 - d, y1 - 0.15, y1 - 0.09, nz - 0.03, nz + 0.03, niet)
	if not _ist_wand(z + Vector2i.RIGHT):
		_klotz("farbe", x1, x1 + d, y0, y1, z0 + r, z1 - r, stahl)
		_klotz("farbe", x1, x1 + d + 0.01, y1 - 0.05, y1, z0 + r, z1 - r, kante)
		for nz: float in [z0 + r + 0.06, z1 - r - 0.06]:
			_klotz("farbe", x1 + d, x1 + d + 0.02, y1 - 0.15, y1 - 0.09, nz - 0.03, nz + 0.03, niet)


## Energiewand: Sockel, Pfeiler an Enden und jedem zweiten Feld, durchscheinendes Abtastfeld, Strahlschiene oben.
func _energiewand(z: Vector2i) -> void:
	var cx := float(z.x) + 0.5
	var cz := float(z.y) + 0.5
	var n := _ist_wand(z + Vector2i.UP)
	var s := _ist_wand(z + Vector2i.DOWN)
	var w := _ist_wand(z + Vector2i.LEFT)
	var o := _ist_wand(z + Vector2i.RIGHT)
	var dunkel := Color("3a414b")
	_klotz("farbe", cx - 0.45, cx + 0.45, 0.0, 0.24, cz - 0.45, cz + 0.45, dunkel)
	if n:
		_klotz("farbe", cx - 0.45, cx + 0.45, 0.0, 0.24, cz - 0.55, cz - 0.45, dunkel)
	if w:
		_klotz("farbe", cx - 0.55, cx - 0.45, 0.0, 0.24, cz - 0.45, cz + 0.45, dunkel)
	var ende := int(n) + int(s) + int(w) + int(o) <= 1
	var waagrecht := (w or o) and not (n or s)
	if ende or (z.x if waagrecht else z.y) % 2 == 0:
		_klotz("farbe", cx - 0.11, cx + 0.11, 0.0, H + 0.1, cz - 0.11, cz + 0.11, Color("59626d"))
		_klotz("leucht", cx - 0.07, cx + 0.07, H + 0.1, H + 0.14, cz - 0.07, cz + 0.07, Color("6fe6ff"))
	# Feld und Schiene: entlang der Wandrichtung, je zur Hälfte zu jedem Nachbarn hin
	var y0 := 0.24
	var y1 := H - 0.06
	if waagrecht:
		var a := cx - (0.5 if w else 0.0)
		var b := cx + (0.5 if o else 0.0)
		_viereck(_st("feld"), [Vector3(a, y1, cz), Vector3(b, y1, cz), Vector3(b, y0, cz), Vector3(a, y0, cz)], [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)])
		_klotz("leucht", a, b, H - 0.06, H - 0.02, cz - 0.03, cz + 0.03, Color("6fe6ff"))
	else:
		var a := cz - (0.5 if n else 0.0)
		var b := cz + (0.5 if s else 0.0)
		if a == b:
			a -= 0.3
			b += 0.3
		_viereck(_st("feld"), [Vector3(cx, y1, a), Vector3(cx, y1, b), Vector3(cx, y0, b), Vector3(cx, y0, a)], [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)])
		_klotz("leucht", cx - 0.03, cx + 0.03, H - 0.06, H - 0.02, a, b, Color("6fe6ff"))


## Tor: zwei Pfeiler und ein Sturz mit Energiebalken; der Durchgang bleibt frei (Einheiten sieht man hindurchgehen).
func _tor(z: Vector2i) -> void:
	var x0 := float(z.x)
	var x1 := x0 + 1.0
	var z0 := float(z.y)
	var z1 := z0 + 1.0
	var quer := _ist_wand(z + Vector2i.LEFT) or _ist_wand(z + Vector2i.RIGHT)   # Wand läuft waagrecht: Durchgang nach Norden/Süden
	var stein := Color("6f7884")
	var cyan := Color("6fe6ff")
	if _mats.has("bruestung"):
		_tor_platten(x0, z0, quer)
		return
	if quer:
		_klotz("farbe", x0, x0 + 0.22, 0.0, H, z0 + 0.08, z1 - 0.08, stein)
		_klotz("farbe", x1 - 0.22, x1, 0.0, H, z0 + 0.08, z1 - 0.08, stein)
		_klotz("farbe", x0, x1, H - 0.16, H, z0 + 0.14, z1 - 0.14, stein.lightened(0.1))
		_klotz("leucht", x0 + 0.22, x1 - 0.22, H - 0.2, H - 0.16, z0 + 0.4, z0 + 0.6, cyan)
	else:
		_klotz("farbe", x0 + 0.08, x1 - 0.08, 0.0, H, z0, z0 + 0.22, stein)
		_klotz("farbe", x0 + 0.08, x1 - 0.08, 0.0, H, z1 - 0.22, z1, stein)
		_klotz("farbe", x0 + 0.14, x1 - 0.14, H - 0.16, H, z0, z1, stein.lightened(0.1))
		_klotz("leucht", x0 + 0.4, x0 + 0.6, H - 0.2, H - 0.16, z0 + 0.22, z1 - 0.22, cyan)


## Tor im Stil der Stellung (Plattentextur der Brüstung): zwei Pfosten mit Kappe und Leuchtband, ein Sturz darüber,
## Emitter an den Innenseiten und ein Energietor aus drei Cyan-Streben; am Boden zwei Laufschienen. `quer`: die Mauer
## läuft waagrecht, die Durchfahrt geht nach Norden/Süden. Gleiche Höhe wie die Mauer (H).
func _tor_platten(x0: float, z0: float, quer: bool) -> void:
	var kappe := Color("4e6571")
	var cyan := Color("70d0da")
	# lokale Koordinaten: a quer zur Durchfahrt (entlang der Mauer), b entlang der Durchfahrt
	var kl := func(a0: float, a1: float, y0: float, y1: float, b0: float, b1: float, art: String, farbe: Color) -> void:
		var p := [x0 + a0, x0 + a1, z0 + b0, z0 + b1] if quer else [x0 + b0, x0 + b1, z0 + a0, z0 + a1]
		if art == "platten":
			_platten_klotz(p[0], p[1], y0, y1, p[2], p[3])
		else:
			_klotz(art, p[0], p[1], y0, y1, p[2], p[3], farbe)
	for s: float in [0.0, 1.0]:
		var a0 := 0.0 if s == 0.0 else 0.76
		kl.call(a0, a0 + 0.24, 0.0, H, 0.1, 0.9, "platten", Color.WHITE)                     # Pfosten
		kl.call(a0 - 0.01, a0 + 0.25, H, H + 0.04, 0.08, 0.92, "farbe", kappe)              # Kappe
		kl.call(a0 + 0.06, a0 + 0.18, H - 0.12, H - 0.1, 0.09, 0.1, "leucht", cyan)       # Leuchtband vorn
		kl.call(a0 + 0.06, a0 + 0.18, H - 0.12, H - 0.1, 0.9, 0.91, "leucht", cyan)       # … und hinten
		var innen := 0.24 if s == 0.0 else 0.76
		kl.call(innen - 0.02, innen + 0.02, H * 0.15, H * 0.75, 0.45, 0.55, "leucht", cyan)   # Emitter
	kl.call(0.0, 1.0, H - 0.16, H, 0.3, 0.7, "platten", Color.WHITE)                        # Sturz
	for i in 3:   # Energietor: drei Streben zwischen den Emittern
		var y := H * (0.22 + 0.22 * float(i))
		kl.call(0.24, 0.76, y, y + 0.025, 0.49, 0.51, "leucht", cyan)
	for r: float in [0.34, 0.64]:   # Laufschienen
		kl.call(r, r + 0.03, 0.0, 0.015, 0.0, 1.0, "farbe", kappe)


## Fabrik (16.11. massiver): Metallsockel mit Fase, Eckbolzen und Leuchtstreifen vorn, darunter ein Kontaktschatten.
## Die Oberseite zeigt weiter die Karte (Stufe, Fortschritt); das Gebäude selbst steht als Sprite3D auf dem Sockel.
const FABRIK_SOCKEL := 0.15

func _fabrik_block(z: Vector2i) -> void:
	var fh := FABRIK_SOCKEL
	var x0 := float(z.x) + 0.04
	var x1 := float(z.x) + 0.96
	var z0 := float(z.y) + 0.06
	var z1 := float(z.y) + 0.96
	var stahl := Color("3a414b")
	var dunkel := Color("252a32")
	# Schatten nach hinten rechts wie beim Licht der Mauern
	var k := 0.1
	_viereck(_st("kontakt"), [Vector3(x0 - k + 0.08, 0.006, z0 - k + 0.12), Vector3(x1 + k + 0.08, 0.006, z0 - k + 0.12),
		Vector3(x1 + k + 0.08, 0.006, z1 + k + 0.12), Vector3(x0 - k + 0.08, 0.006, z1 + k + 0.12)])
	# Fuß (breiter, dunkel) und Sockel mit abgeschrägter Oberkante
	_klotz("farbe", x0 - 0.02, x1 + 0.02, 0.0, 0.04, z0 - 0.02, z1 + 0.02, dunkel)
	_klotz("farbe", x0, x1, 0.04, fh - 0.03, z0, z1, stahl)
	_klotz("farbe", x0 + 0.03, x1 - 0.03, fh - 0.03, fh - 0.001, z0 + 0.03, z1 - 0.03, stahl.lightened(0.18))
	_oben_viereck(x0 + 0.06, x1 - 0.06, z0 + 0.06, z1 - 0.06, fh)
	# Eckbolzen und Leuchtstreifen vorn
	for bx: float in [x0 + 0.03, x1 - 0.11]:
		for bz: float in [z0 + 0.03, z1 - 0.11]:
			_klotz("farbe", bx, bx + 0.08, fh - 0.001, fh + 0.025, bz, bz + 0.08, Color("8d9cb0"))
	_klotz("leucht", x0 + 0.18, x1 - 0.18, 0.055, 0.075, z1, z1 + 0.006, Color("6fe6ff"))


## Geworfene Steine, Einheiten und Granaten (16.11.): fliegen als Sprite3D in echter Höhe und überschlagen sich;
## Schatten, Staub und Splitter zeichnet effekte.gd am Boden.
var _wurf_bilder: Array = []
var _drohnen_bilder: Array = []   # Sprite3D je Spähdrohne
var _drohne_tex: Texture2D

## Leuchtgeschosse (Gefechtsturm, Batterie, 16.11.): ein heller Kopf und ein Schweif aus kleiner werdenden Glühpunkten,
## in echter Höhe zwischen Mündung und Ziel; Sprites werden wiederverwendet.
var _leucht_bilder: Array = []
var _glut: ImageTexture
const LEUCHT_SCHWEIF := 9
var _glut_mat: StandardMaterial3D

func _leucht_weiter() -> void:
	var liste: Array = spiel.effekte.leucht
	if _glut == null:
		var img := Image.create(16, 16, false, Image.FORMAT_RGBA8)
		for y in 16:
			for x in 16:
				var d := Vector2(x - 7.5, y - 7.5).length() / 7.5
				var a := clampf(1.0 - d, 0.0, 1.0)
				var kern := clampf(1.0 - d * 2.2, 0.0, 1.0)
				img.set_pixel(x, y, Color(lerpf(1.0, 1.0, kern), 1.0, 1.0, a * a))
		_glut = ImageTexture.create_from_image(img)
		_glut_mat = StandardMaterial3D.new()
		_glut_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_glut_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_glut_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		_glut_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		_glut_mat.vertex_color_use_as_albedo = true
		_glut_mat.albedo_texture = _glut
		_glut_mat.no_depth_test = true
		_glut_mat.render_priority = 10
	var noetig := liste.size() * (LEUCHT_SCHWEIF + 1)
	while _leucht_bilder.size() < noetig:
		var b := Sprite3D.new()
		b.texture = _glut
		b.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR
		b.shaded = false
		b.double_sided = true
		b.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		b.no_depth_test = false
		b.render_priority = 10
		b.alpha_cut = SpriteBase3D.ALPHA_CUT_DISABLED
		b.transparent = true
		b.material_override = _glut_mat
		add_child(b)
		_leucht_bilder.append(b)
	for b: Sprite3D in _leucht_bilder:
		b.visible = false
	var i := 0
	for l: Array in liste:
		var t: float = float(l[5]) / float(l[6])
		var farbe: Color = l[4]
		var dicke: float = l[7]
		for s in LEUCHT_SCHWEIF + 1:
			var b: Sprite3D = _leucht_bilder[i]
			i += 1
			var tt := t - s * 0.045
			if tt < 0.0:
				continue
			var lage: Array = Effekte.leucht_lage(l, tt)
			b.visible = true
			b.position = _welt_3d(lage[0], float(lage[1]) / Werte.ZELLE)
			var groesse := dicke / Werte.ZELLE * (1.0 - s * 0.07) * 1.8
			b.pixel_size = groesse / 16.0 * (1.5 if s == 0 else 1.0)
			b.modulate = Color(1.0, 1.0, 1.0, 1.0) if s == 0 else Color(farbe, 1.0 - s * 0.09)


## Spähdrohne der Batterie (Pfad Bodenpersonal) – in HD-2D als aufrechtes Bild in der Luft statt flach auf
## dem Boden; Schatten und Sichtkreis zeichnet Effekte weiter am Boden. Rotoren als Bildfolge (32 px je Bild).
func _drohnen_weiter() -> void:
	var liste: Array = spiel.effekte.bat_drohnen
	if _drohne_tex == null and ResourceLoader.exists(Werte.NEU + "batterie/drohne.png"):
		_drohne_tex = load(Werte.NEU + "batterie/drohne.png")
	if _drohne_tex == null:
		return
	while _drohnen_bilder.size() < liste.size():
		var b := Sprite3D.new()
		b.texture = _drohne_tex
		b.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		b.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
		b.shaded = false
		b.double_sided = true
		b.centered = true
		b.region_enabled = true
		b.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		b.pixel_size = 2.0 / Werte.ZELLE
		add_child(b)
		_drohnen_bilder.append(b)
	var jetzt := Time.get_ticks_msec() / 1000.0
	var n := maxi(1, _drohne_tex.get_width() / 32)
	for i in _drohnen_bilder.size():
		var b: Sprite3D = _drohnen_bilder[i]
		b.visible = i < liste.size()
		if not b.visible:
			continue
		var d: Array = liste[i]
		var bob := sin(jetzt * 3.0 + float(d[1])) * 0.05
		b.region_rect = Rect2((int(jetzt * 12.0 + float(d[1])) % n) * 32, 0, 32, _drohne_tex.get_height())
		b.position = _welt_3d(d[0], 1.6 + bob)   # deutlich über den Köpfen der Gegner


func _wuerfe_weiter() -> void:
	var liste: Array = spiel.effekte.wuerfe()
	while _wurf_bilder.size() < liste.size():
		var b := Sprite3D.new()
		b.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		b.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
		b.shaded = false
		b.double_sided = true
		b.centered = true
		b.region_enabled = true
		add_child(b)
		_wurf_bilder.append(b)
	for i in _wurf_bilder.size():
		var b: Sprite3D = _wurf_bilder[i]
		b.visible = false
		if i >= liste.size():
			continue
		var w: Array = liste[i]
		var bild: Dictionary = w[6]
		var lage: Array = spiel.effekte.wurf_lage(w)
		if bild.is_empty() or not lage[3]:
			continue
		b.visible = true
		b.texture = bild["tex"]
		b.region_rect = bild["quelle"]
		b.pixel_size = float(bild["massstab"]) / Werte.ZELLE
		var q: Rect2 = bild["quelle"]
		b.position = _welt_3d(lage[0], float(lage[1]) / Werte.ZELLE + q.size.y * b.pixel_size * 0.5)
		b.global_transform.basis = kamera.global_transform.basis * Basis(Vector3(0, 0, 1), -float(lage[2]))


## Energieschild der Batterie (16.11.): senkrechte Energiewand zwischen den Innenseiten zweier Erdwälle,
## so hoch wie die Mauer. Waagrechte Lichtlinien wandern, oben blendet sie aus; je weniger Leben, desto schwächer und flackernder.
var _schild_waende: Array = []   # MeshInstance3D je Schild
var _kuppel: HdKuppel = null      # Schildkuppel als Halbkugel (hd_kuppel.gd)
var _schild_shader: Shader

func _schilde_weiter() -> void:
	var liste: Array = spiel.effekte.schilde
	while _schild_waende.size() > liste.size():
		(_schild_waende.pop_back() as Node).queue_free()
	if _schild_shader == null:
		_schild_shader = ShaderHalter.shader("""
shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;
uniform float laenge = 1.0;
uniform float anteil = 1.0;
uniform float aktiv = 1.0;
void fragment() {
	float x = floor(UV.x * laenge * 24.0) / (laenge * 24.0);
	float y = 1.0 - floor(UV.y * 20.0) / 20.0;            // 0 unten, 1 oben, in Pixelstufen
	float linien = step(0.6, fract(y * 6.0 - TIME * 1.2));
	float kante = step(y, 0.06) + step(0.94, y) * 0.6;
	float flacker = anteil < 0.35 ? step(0.25, fract(sin(floor(TIME * 14.0) * 12.9898) * 43758.5)) : 1.0;
	float fuell = (0.18 + 0.22 * linien) * (1.0 - y * 0.55) + kante * 0.55;
	float a = fuell * (0.45 + 0.55 * anteil) * flacker;
	a = mix(kante * 0.25, a, aktiv);
	vec3 farbe = mix(vec3(0.3, 0.85, 1.0), vec3(0.9, 1.0, 1.0), kante + linien * 0.25);
	ALBEDO = farbe;
	ALPHA = clamp(a, 0.0, 0.85);
}
""")
	for i in liste.size():
		var e: Array = liste[i]
		if i >= _schild_waende.size():
			var mi := MeshInstance3D.new()
			mi.mesh = QuadMesh.new()
			var mat := ShaderMaterial.new()
			mat.shader = _schild_shader
			mi.material_override = mat
			add_child(mi)
			# leuchtende Oberkante als flaches Band: so sieht man auch Strahlen, die zur Kamera hin laufen
			var kappe := MeshInstance3D.new()
			kappe.mesh = QuadMesh.new()
			var km := StandardMaterial3D.new()
			km.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			km.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			km.albedo_color = Color(0.75, 0.97, 1.0, 0.8)
			kappe.material_override = km
			kappe.rotation = Vector3(-PI / 2.0, 0, 0)
			kappe.name = "kappe"
			mi.add_child(kappe)
			_schild_waende.append(mi)
		var w: MeshInstance3D = _schild_waende[i]
		var a := karte.zelle_bei(e[0])
		var b := karte.zelle_bei(e[1])
		var felder := maxi(absi(b.x - a.x), absi(b.y - a.y)) - 1
		var mitte := (Vector2(a) + Vector2(b)) / 2.0 + Vector2(0.5, 0.5)
		(w.mesh as QuadMesh).size = Vector2(float(felder), H * 0.92)
		w.position = Vector3(mitte.x, H * 0.46, mitte.y)
		w.rotation = Vector3(0, PI / 2.0 if a.x == b.x else 0.0, 0)
		var kappe: MeshInstance3D = w.get_node("kappe")
		(kappe.mesh as QuadMesh).size = Vector2(float(felder), 0.1)
		kappe.position = Vector3(0, H * 0.46, 0)
		(kappe.material_override as StandardMaterial3D).albedo_color.a = (0.35 + 0.5 * float(e[2])) if e[3] else 0.15
		var m: ShaderMaterial = w.material_override
		m.set_shader_parameter("laenge", float(felder))
		m.set_shader_parameter("anteil", float(e[2]))
		m.set_shader_parameter("aktiv", 1.0 if e[3] else 0.0)


## Klonmaschine [R] (16.11.): flache Bodenplatte mit lila Rand, aus der ein Laserfeld nach oben steigt
## (Zylinder mit Streifen, nach oben ausblendend, ein heller Ring wandert hoch). Die 2D-Zeichnung ist in HD-2D aus.
var _klon: Node3D = null
var _klon_zelle := Karte.KEINE
const KLON_HOEHE := 1.6

func _klon_weiter() -> void:
	var km: Node = spiel.klonmaschine
	var da := km != null and is_instance_valid(km)
	if not da or (_klon != null and _klon_zelle != km.zelle):
		if _klon != null:
			_klon.queue_free()
			_klon = null
		if not da:
			return
	if _klon != null:
		return
	_klon_zelle = km.zelle
	_klon = Node3D.new()
	_klon.position = Vector3(float(_klon_zelle.x) + 0.5, 0.0, float(_klon_zelle.y) + 0.5)
	add_child(_klon)
	var platte := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.82, 0.06, 0.82)
	platte.mesh = bm
	var pm := StandardMaterial3D.new()
	pm.albedo_color = Color("2a2038")
	pm.roughness = 1.0
	platte.material_override = pm
	platte.position.y = 0.03
	_klon.add_child(platte)
	var leucht := StandardMaterial3D.new()
	leucht.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	leucht.albedo_color = Color("c9a6ff")
	for seite in 4:
		var rand := MeshInstance3D.new()
		var rm := BoxMesh.new()
		rm.size = Vector3(0.7, 0.025, 0.04) if seite < 2 else Vector3(0.04, 0.025, 0.7)
		rand.mesh = rm
		rand.material_override = leucht
		rand.position = Vector3(0.0 if seite >= 2 else 0.0, 0.07, (-0.33 if seite == 0 else 0.33) if seite < 2 else 0.0)
		if seite >= 2:
			rand.position.x = -0.33 if seite == 2 else 0.33
		_klon.add_child(rand)
	var feld := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.33
	cm.bottom_radius = 0.33
	cm.height = KLON_HOEHE
	cm.cap_top = false
	cm.cap_bottom = false
	cm.radial_segments = 24
	feld.mesh = cm
	var sh := ShaderHalter.shader("""
shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;
uniform vec3 farbe = vec3(0.78, 0.5, 1.0);
uniform float hoehe = 1.15;
varying float h;
void vertex() { h = VERTEX.y / hoehe + 0.5; }
void fragment() {
	float hq = floor(h * 28.0) / 28.0;                 // Pixelstufen statt weichem Verlauf
	float ux = floor(UV.x * 48.0) / 48.0;
	float fade = pow(1.0 - hq, 1.2);
	float streifen = step(0.55, fract(ux * 12.0 + TIME * 0.35));
	float band = step(abs(hq - fract(TIME * 0.6)), 0.03);
	float a = fade * (0.3 + 0.45 * streifen) + band * 0.8 * (1.0 - hq);
	ALBEDO = mix(farbe, vec3(1.0, 0.92, 1.0), band * 0.7 + streifen * fade * 0.35);
	ALPHA = clamp(a, 0.0, 0.9);
}
""")
	var mat := ShaderMaterial.new()
	mat.shader = sh
	mat.set_shader_parameter("hoehe", KLON_HOEHE)
	feld.material_override = mat
	feld.position.y = 0.06 + KLON_HOEHE / 2.0
	_klon.add_child(feld)


## Einsetz-Animation: neue Fabriken fallen von oben auf ihren Sockel, federn kurz nach und wirbeln Staub auf.
const FABRIK_FALL_SEK := 0.32
const FABRIK_FEDER_SEK := 0.22
var _fabrik_seit := {}   # Zelle -> Zeitpunkt (Sekunden) des Einsetzens
var _bauten_erstes := true

func _fabrik_einsetzen(z: Vector2i, b: Sprite3D, fuss: Vector3) -> void:
	var t0: float = _fabrik_seit.get(z, -1.0)
	b.scale = Vector3.ONE
	b.position = fuss
	if t0 < 0.0:
		return
	var t := Time.get_ticks_msec() / 1000.0 - t0
	if t < FABRIK_FALL_SEK:
		var f := t / FABRIK_FALL_SEK
		b.position = fuss + Vector3(0, (1.0 - f * f) * 2.2, 0)
		b.scale = Vector3(0.94, 1.08, 1.0)
	elif t < FABRIK_FALL_SEK + FABRIK_FEDER_SEK:
		if not b.get_meta("gelandet", false):
			b.set_meta("gelandet", true)
			spiel.effekte.fx("rauch", karte.mitte(z) + Vector2(0, 22), 0.22)
		var f := (t - FABRIK_FALL_SEK) / FABRIK_FEDER_SEK
		var d := sin(f * PI) * (1.0 - f) * 0.35
		b.scale = Vector3(1.0 + d * 0.5, 1.0 - d, 1.0)
	else:
		_fabrik_seit.erase(z)


# ------------------------------------------------------------------ Kulisse (Rand wie Wandering Sword / Terrain-Conquester)

## Vignette und Farbstimmung (16.11.): Ränder leicht abgedunkelt und kühler, die Mitte minimal wärmer – bindet Spielfeld
## und Umland zu einem Bild. Liegt unter der Spielleiste (gleiche Ebene, aber vor ihr im Baum).
var _vignette_ebene: CanvasLayer

func _vignette() -> void:
	_vignette_ebene = CanvasLayer.new()
	_vignette_ebene.layer = 1
	var flaeche := ColorRect.new()
	flaeche.mouse_filter = Control.MOUSE_FILTER_IGNORE
	flaeche.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)   # ganze sichtbare Fläche (aspect expand)
	var code := """
shader_type canvas_item;
uniform sampler2D bild : hint_screen_texture, filter_linear;
void fragment() {
	// Tilt-Shift: oben (Ferne) und ganz unten leicht unscharf wie eine Miniatur – die Mitte (Spielfeld) bleibt scharf
	float unschaerfe = smoothstep(0.34, 0.06, SCREEN_UV.y) * 2.6 + smoothstep(0.86, 1.0, SCREEN_UV.y) * 1.4;
	vec3 c = texture(bild, SCREEN_UV).rgb;
	if (unschaerfe > 0.05) {
		vec3 summe = c;
		for (int i = 0; i < 8; i++) {
			float w = float(i) * 0.785398;
			vec2 o = vec2(cos(w), sin(w)) * SCREEN_PIXEL_SIZE * unschaerfe;
			summe += texture(bild, SCREEN_UV + o).rgb + texture(bild, SCREEN_UV + o * 2.0).rgb;
		}
		c = summe / 17.0;
		// Ferne etwas entsättigt und kühler
		float grau = dot(c, vec3(0.3, 0.59, 0.11));
		c = mix(c, vec3(grau) * vec3(0.92, 0.98, 1.04), clamp(unschaerfe * 0.12, 0.0, 0.3));
	}
	vec2 p = UV - vec2(0.5, 0.52);
	p.x *= 1.35;
	float rand = smoothstep(0.32, 0.78, length(p));
	c = mix(c * vec3(1.02, 1.0, 0.97), vec3(0.02, 0.05, 0.08), rand * rand * 0.62);
	COLOR = vec4(c, 1.0);
}
"""
	if Touch.ohne_maus() or sparen:
		# Leistung am Handy/Tablet – ohne Tilt-Shift und Farbstimmung. Die liest jedes Bild das ganze Bild zurück und
		# zeichnet es weich (am PC ~0,3 ms GPU bei 1080p, am Handy bei voller Pixeldichte ein Vielfaches). Die Ränder werden
		# weiter abgedunkelt – als einfache Überblendung, das ergibt dieselbe Mischung wie mix() oben.
		code = """
shader_type canvas_item;
void fragment() {
	vec2 p = UV - vec2(0.5, 0.52);
	p.x *= 1.35;
	float rand = smoothstep(0.32, 0.78, length(p));
	COLOR = vec4(0.02, 0.05, 0.08, rand * rand * 0.62);
}
"""
	var sh := ShaderHalter.shader(code)
	var mat := ShaderMaterial.new()
	mat.shader = sh
	flaeche.material = mat
	_vignette_ebene.add_child(flaeche)
	spiel.add_child(_vignette_ebene)
	spiel.move_child(_vignette_ebene, 0)   # vor der Spielleiste im Baum: wird unter ihr gezeichnet


## Das Spielfeld liegt auf Bodenhöhe in einer Landschaft (16.11. nachmittags, statt Plateau mit Kante):
## ringsum dasselbe Gras mit denselben Flecken, nach außen mehr Erde und Fels, links setzt sich die Brut-Zone fort,
## nach außen wird es dunkler. Dahinter Wald. Alles fest gesetzt (eigener Zufall, der Spielzufall bleibt unberührt).
const UMLAND := 14   # Rand in Feldern, der als Landschaftsbild gemalt wird

func _kulisse() -> void:
	var sw := float(Werte.SPALTEN)
	var zh := float(Werte.ZEILEN)
	var r := RandomNumberGenerator.new()
	r.seed = 4711
	var t0 := Time.get_ticks_msec()
	# Ferne: großer, dunkler Boden bis zum Horizont (verschwindet im Dunst)
	var gras_bild: Image = karte.neu_bild("terrain/SHEET2.png").get_image()
	gras_bild.convert(Image.FORMAT_RGBA8)
	var fern := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	fern.blit_rect(gras_bild, Rect2i(0, 0, 32, 32), Vector2i.ZERO)
	var fern_mat := _farbmaterial(Color(0.36, 0.4, 0.36))
	fern_mat.albedo_texture = ImageTexture.create_from_image(fern)
	fern_mat.texture_repeat = true
	fern_mat.uv1_scale = Vector3(sw + 200.0, zh + 200.0, 1)
	var aussen := _flaeche(Vector2(sw + 200.0, zh + 200.0), fern_mat)
	aussen.position = Vector3(sw / 2.0, -1.8, zh / 2.0)   # tief genug für die Wiese unterhalb der vorderen Böschung
	# Nah: das gemalte Umland als Gelände mit Höhen (hinten ein Hang, an den Seiten Hügel, vorn eine flache Böschung)
	_plan = _plane_stuecke(r)   # vorher: große Stücke bekommen ebenen Grund (gelaende_hoehe); 9.12.: Felsen bekommen ihr Bett im Umland
	var umland_mat := _farbmaterial(Color.WHITE)
	umland_mat.albedo_texture = ImageTexture.create_from_image(_umland_bild_gemerkt())   # Web – aus dem Zwischenspeicher
	umland_mat.vertex_color_use_as_albedo = true
	var gelaende := MeshInstance3D.new()
	gelaende.mesh = _gelaende_netz()
	gelaende.material_override = umland_mat
	add_child(gelaende)
	# Kulissenstücke: links das Myr-Brutgebiet, rechts der Technoclan-Außenposten, Felsen markieren vorn und hinten den Rand
	var stuecke := _kulissenstuecke(r)
	stuecke.append_array(_zuschauer_aufstellen(r))
	# Wald: Bäume aus dem TC-Blatt, hinten dicht, an den Seiten locker, vorn nur vereinzelt
	var baeume: Texture2D = karte.neu_bild("terrain/SHEET2.png")
	var arten := [0, 1, 2, 3, 4, 5, 7, 14]
	for i in 260:
		var p := Vector3(r.randf_range(-16.0, sw + 16.0), 0.0, r.randf_range(-13.0, zh + 6.0))
		if p.x > -1.3 and p.x < sw + 1.3 and p.z > -1.6 and p.z < zh + 1.4:
			continue
		if p.x < float(Werte.ZONE_SPALTEN) and p.z > -3.0 and p.z < zh + 2.0:
			continue   # links liegt die Brut-Zone: kahl
		if p.z > zh + 1.4 and r.randf() < 0.7:
			continue   # vorn lichter, damit der Rand das Spielfeld nicht verdeckt
		var frei := true
		for st: Vector3 in stuecke:
			if Vector2(p.x - st.x, p.z - st.z).length() < st.y:
				frei = false
		if not frei:
			continue   # nicht in die Kulissenstücke hinein
		var b := _neues_bild()
		b.texture = baeume
		var art: int = arten[r.randi() % arten.size()]
		b.region_rect = Rect2(art * 64, 32, 64, 64)
		b.pixel_size = r.randf_range(1.6, 2.3) / Werte.ZELLE
		b.offset = Vector2(-32, -4)
		var dunkel := clampf(1.0 - _abseits(p.x, p.z) * 0.035, 0.6, 1.0)
		b.modulate = Color(0.86, 0.92, 0.86) * dunkel
		p.y = gelaende_hoehe(p.x, p.z)
		b.position = p
	# Vordergrund: große Baumkronen unten auf der Wiese vor der Böschung – rahmen das Bild (unten leicht unscharf)
	var vx := -3.0
	while vx < sw + 3.0:
		var p := Vector3(vx + r.randf_range(-1.0, 1.0), 0.0, zh + r.randf_range(3.1, 4.0))
		vx += r.randf_range(3.5, 6.0)
		if p.x > sw * 0.3 and p.x < sw * 0.7 and r.randf() < 0.6:
			continue   # in der Mitte lichter
		var verdeckt := false
		for zs: Dictionary in _zuschauer:
			if absf((zs["ort"] as Vector3).x - p.x) < 1.3 and (zs["ort"] as Vector3).z > zh:
				verdeckt = true
		if verdeckt:
			continue   # nicht vor die Zuschauer
		p.y = gelaende_hoehe(p.x, p.z)
		var b := _neues_bild()
		b.texture = baeume
		b.region_rect = Rect2(([0, 1, 3, 4] as Array)[r.randi() % 4] * 64, 32, 64, 64)
		b.pixel_size = r.randf_range(2.4, 3.0) / Werte.ZELLE
		b.offset = Vector2(-32, -4)
		b.flip_h = r.randf() < 0.5
		b.modulate = Color(0.62, 0.68, 0.64)   # im Schatten, etwas dunkler als das Spielfeld
		b.position = p
	print("HD-Kulisse: %d ms" % (Time.get_ticks_msec() - t0))


var _hoehen_rauschen: FastNoiseLite

# ------------------------------------------------------------------ Zuschauer (Helden aus Pauls RPG „Pauls Mini-Adventure“)
## Bilder: Neue Grafik des RPG (PixelLab, Figuren 28×32, Angriff 44×44), je Held ein Blatt: Zeile 0 vorne/Süd/Ost/West, 1 Laufen Süd (4), 2 Angriff (7),
## 3 Laufen Ost (4); Zellen 44×44, Füße unten in der Mitte. Sie stehen vorn auf der Böschung und hinten am Hang. Klick = Tanzen (Tanzschritte wie im RPG,
## dancePose69), Klick beim Tanzen = Angriffs-Pose. Sonst schauen sie sich um und jubeln ab und zu.
## Alle 71 Helden aus dem RPG (16.11.); je Partie stehen 5–10 davon. 24 haben dort nur Standbilder: Bei ihnen zeigen
## Lauf- und Angriffszeile das Standbild von vorn.
const ZUSCHAUER := ["glenys", "ouzo", "gerold", "wicht", "adela", "aldric", "birte", "bodo", "bolle", "bram", "brann", "cord",
	"dagny", "deicen", "dorte", "eckhart", "elske", "enno", "fenja", "fenn", "fips", "gerda", "greta", "gunther",
	"gustav", "hanne", "hedda", "hex", "hinnerk", "ilva", "immo", "jarek", "joris", "jost", "juno", "kage",
	"kasimir", "konrad", "ley", "linail", "lioba", "liska", "lorenz", "lotte", "marlo", "minna", "mira", "morla",
	"nyx", "oda", "olek", "oratio", "ottilie", "pim", "prime", "quirin", "rieke", "ronja", "runa", "selma",
	"sunna", "tamino", "tilda", "tobin", "ulrich", "veit", "wenzel", "wilma", "wyvera", "yara", "zwambo"]
const TANZSCHRITTE := ["wippen", "wiegen", "drehen", "huepfen", "schieben", "ducken", "strecken", "roboter", "moonwalk",
	"pirouette", "pogo", "headbang", "shimmy", "zeigen", "abtauchen"]
const TAKT := 0.5   # Sekunden je Schlag beim Tanzen
## Holztribüne (kulisse/tribuene.png, 192×160, PixelLab 16.11.): Lage am Hang und die Stehplätze der Helden in Bildpunkten
## des Tribünenbilds (Füße auf den Bankreihen). Die Helden stehen in der Bildebene der Tribüne, ein Stück davor.
const TRIB_X := 0.66          # Anteil der Spielfeldbreite
const TRIB_Z := -1.9          # Felder hinter der Hinterkante
const TRIB_FUSS := 149        # unterste Bildzeile der Tribüne (steht auf dem Boden)
const TRIB_BREITE := 192
const TRIB_MASSSTAB := 1.4    # Bildpunkt-Größe von Tribüne und Helden darauf (Helden sonst 2.0): wirkt weiter weg, drängt sich nicht vor
const TRIB_PLAETZE := [Vector2(72, 40), Vector2(124, 62), Vector2(52, 52), Vector2(100, 73), Vector2(80, 86)]
var _tribuene_ort := Vector3.INF
var _tribuene_bild: Sprite3D = null
var _tribuene_weg := false   # im Brakk-Modus keine Zuschauertribüne (samt Helden darauf)


func _brakk_kulisse() -> bool:
	return is_instance_valid(spiel) and "brakk_modus" in spiel and bool(spiel.brakk_modus)
const Z_ZELLE := 44  # Zellen im Zuschauer-Blatt (Angriffsbilder sind 44×44, Füße jeweils unten in der Mitte)
var _zuschauer: Array[Dictionary] = []
var _zrng := RandomNumberGenerator.new()   # eigener Zufall: der globale gehört dem Spiel


func _zuschauer_aufstellen(r: RandomNumberGenerator) -> Array:
	var sw := float(Werte.SPALTEN)
	var zh := float(Werte.ZEILEN)
	var ids := ZUSCHAUER.duplicate()
	for i in range(ids.size() - 1, 0, -1):   # gemischt, aber fest (Zufall der Kulisse)
		var j := r.randi_range(0, i)
		var t: String = ids[i]
		ids[i] = ids[j]
		ids[j] = t
	var orte: Array = []
	# vorn auf der Böschung, einzeln oder zu zweit
	var x := 2.6
	while x < sw - 0.5:
		orte.append(Vector2(x + r.randf_range(-0.4, 0.4), zh + r.randf_range(1.25, 1.6)))
		if r.randf() < 0.35:
			orte.append(Vector2(x + 0.6, zh + r.randf_range(1.3, 1.6)))
		x += r.randf_range(2.4, 4.2)
	# hinten am Hang und weiter oben
	x = 2.0
	while x < sw - 1.0:
		orte.append(Vector2(x + r.randf_range(-0.5, 0.5), -r.randf_range(1.6, 3.6)))
		x += r.randf_range(3.5, 6.0)
	# Je Partie andere Helden (16.11.): 5 bis 10 aus allen, an zufällig gewählten Plätzen. Eigener Zufall, damit die
	# feste Kulisse (Bäume, Felsen) gleich bleibt.
	_zrng.randomize()
	var wahl: Array = ids.duplicate()
	for i in range(wahl.size() - 1, 0, -1):
		var j := _zrng.randi_range(0, i)
		var t: String = wahl[i]
		wahl[i] = wahl[j]
		wahl[j] = t
	var ort_nr: Array = range(orte.size())
	for i in range(ort_nr.size() - 1, 0, -1):
		var j := _zrng.randi_range(0, i)
		var t: int = ort_nr[i]
		ort_nr[i] = ort_nr[j]
		ort_nr[j] = t
	var frei: Array = []
	for n: int in ort_nr:
		var o0: Vector2 = orte[n]
		if _tribuene_ort == Vector3.INF or Vector2(o0.x - _tribuene_ort.x, o0.y - _tribuene_ort.z).length() > 2.8:
			frei.append(o0)
	var auf_tribuene := TRIB_PLAETZE.size() if _tribuene_ort != Vector3.INF else 0
	# Nur noch die Helden auf der Tribüne (Paul 16.11.); ohne Tribüne (alte Kulisse) wie früher 5 bis 10 verteilt
	var anzahl := auf_tribuene if auf_tribuene > 0 else mini(_zrng.randi_range(5, 10), mini(frei.size(), wahl.size()))
	var plaetze: Array = []
	for i in anzahl:
		var id: String = wahl[i]
		var sitz: Variant = TRIB_PLAETZE[i] if i < auf_tribuene else null
		var o: Vector2 = Vector2(_tribuene_ort.x, _tribuene_ort.z) if sitz != null else frei[i - auf_tribuene]
		var b := _neues_bild()
		b.texture = karte.neu_bild("zuschauer/%s.png" % id)
		b.region_rect = Rect2(Z_ZELLE, 0, Z_ZELLE, Z_ZELLE)
		b.pixel_size = 2.0 / Werte.ZELLE
		b.offset = Vector2(-Z_ZELLE / 2.0, -1)
		var ort := Vector3(o.x, gelaende_hoehe(o.x, o.y), o.y)
		b.position = ort
		var name := id.capitalize()
		_zuschauer.append({"b": b, "id": id, "name": name, "ort": ort, "schritte": _eigene_schritte(name),
			"tanz": -1.0, "angriff": -1.0, "jubel": -1.0, "blick": 1, "blick_t": 0.0, "naechstes": _zrng.randf_range(1.0, 6.0)})
		if sitz != null:
			_zuschauer[-1]["sitz"] = sitz
			b.pixel_size = TRIB_MASSSTAB / Werte.ZELLE
		else:
			plaetze.append(Vector3(o.x, 0.8, o.y))
	return plaetze


## Wie moveOf69 im RPG: drei eigene Schritte aus dem Namen (Hash h*31+Zeichen, 32 Bit).
func _eigene_schritte(name: String) -> Array:
	var h := 0
	for c in name:
		h = (h * 31 + c.unicode_at(0)) & 0xFFFFFFFF
	var liste: Array = []
	for k in [TANZSCHRITTE[h % 15], TANZSCHRITTE[(h >> 4) % 15], TANZSCHRITTE[(h >> 8) % 15]]:
		if not liste.has(k):
			liste.append(k)
	return liste


## dancePose69 aus dem RPG: Versatz (dx, dy in Bildpunkten, y nach unten), Streckung (sx, sy), Spiegeln. Drehung entfällt (Billboard).
func _tanzpose(m: String, f: float, bi: int) -> Dictionary:
	var s := sin(f * PI)
	var b4 := posmod(bi, 4)
	match m:
		"wippen": return {"dy": -roundf(s * 2.0), "sy": 1.0 + 0.06 * s}
		"wiegen": return {"dx": roundf(sin((bi + f) * PI) * 3.0), "dy": -roundf(s)}
		"drehen": return {"flip": bi % 2 == 1, "dy": -roundf(s * 2.0)}
		"huepfen": return {"dy": -roundf(maxf(0.0, sin(f * PI)) * 6.0), "sy": 0.9 if f > 0.85 else 1.0}
		"schieben": return {"dx": roundf((posmod(bi, 4) + f) / 4.0 * 8.0 - 4.0), "flip": posmod(bi, 8) >= 4}
		"ducken": return {"sy": 1.0 - 0.14 * s}
		"strecken": return {"sy": 1.0 + 0.1 * s, "sx": 1.0 - 0.04 * s, "dy": -roundf(s * 2.0)}
		"roboter":
			var hh := bi * 2 + (0 if f < 0.5 else 1)
			var P := [[0, 0], [2, 0], [2, -1], [0, 0], [-2, 0], [-2, -1], [0, -2], [0, 0]][hh % 8] as Array
			return {"dx": P[0], "dy": P[1], "flip": hh % 4 >= 2}
		"moonwalk":
			var t := (posmod(bi, 8) + f) / 8.0
			var dir := 1.0 if (bi / 8) % 2 == 1 else -1.0
			return {"dx": roundf(dir * (t * 16.0 - 8.0)), "dy": -roundf(absf(sin(f * PI))), "flip": dir > 0.0}
		"pirouette":
			if b4 < 2:
				var c := cos(((b4 + f) / 2.0) * TAU)
				return {"sx": maxf(0.18, absf(c)), "flip": c < 0.0, "dy": -roundf(sin((b4 + f) / 2.0 * PI) * 3.0), "sy": 1.04}
			return {"sy": 1.0 + 0.05 * s}
		"pogo": return {"dy": -roundf(sin(f * PI) * 9.0), "sy": 0.88 if (f < 0.12 or f > 0.9) else 1.04}
		"headbang":
			var q := sin(fmod(f * 2.0, 1.0) * PI)
			return {"dy": roundf(q), "sy": 1.0 - 0.04 * q}
		"shimmy": return {"dx": roundf(sin(f * PI * 8.0) * 1.6), "sy": 1.0 + 0.03 * sin(f * PI * 4.0), "dy": -roundf(s)}
		"zeigen": return {"sy": 1.0 + (-0.04 if b4 % 2 == 1 else 0.08), "dy": -(0 if b4 % 2 == 1 else 2), "flip": b4 >= 2}
		"abtauchen":
			if b4 == 3:
				return {"sy": 0.72 + 0.2 * (1.0 - f), "sx": 1.15}
			if b4 == 0 and f < 0.4:
				return {"sy": 1.12, "dy": -roundf((1.0 - f / 0.4) * 5.0)}
			return {"dy": -roundf(s)}
	return {}


func _zuschauer_weiter(dt: float) -> void:
	var weg := _brakk_kulisse()
	if weg != _tribuene_weg:
		_tribuene_weg = weg
		if _tribuene_bild != null:
			_tribuene_bild.visible = not weg
		for z: Dictionary in _zuschauer:
			(z["b"] as Sprite3D).visible = not weg
	if weg:
		return
	var jetzt := Time.get_ticks_msec() / 1000.0
	var achsen := kamera.global_transform.basis
	var ps := TRIB_MASSSTAB / Werte.ZELLE
	for z: Dictionary in _zuschauer:
		var b: Sprite3D = z["b"]
		if z.has("sitz"):
			# Platz auf der Tribüne: Bildpunkt der Tribüne -> Weltpunkt in ihrer Billboard-Ebene; weiter vorn = näher zur Kamera
			var sitz: Vector2 = z["sitz"]
			var p := _tribuene_ort + achsen.x * ((sitz.x - TRIB_BREITE / 2.0) * ps) + achsen.y * ((TRIB_FUSS - sitz.y) * ps) \
				+ achsen.z * (0.05 + sitz.y * 0.0015)
			b.position = p
			z["ort"] = p
		var bild := Vector2i(1, 0)   # Spalte, Zeile: von vorn
		var flip := false
		var dx := 0.0
		var dy := 0.0
		var sx := 1.0
		var sy := 1.0
		if z["angriff"] >= 0.0:
			z["angriff"] += dt
			var n := int(z["angriff"] * 12.0)
			if n >= 7:
				z["angriff"] = -1.0
			else:
				bild = Vector2i(n, 2)
		if z["angriff"] < 0.0 and z["tanz"] >= 0.0:
			z["tanz"] += dt
			if z["tanz"] > 12.0:
				z["tanz"] = -1.0
			else:
				var schlag: float = z["tanz"] / TAKT
				var bi := int(schlag)
				var f := schlag - bi
				var schritte: Array = z["schritte"]
				var pose := _tanzpose(schritte[(bi / 8) % schritte.size()], f, bi)
				bild = Vector2i((bi * 2 + (1 if f >= 0.5 else 0)) % 4, 1)   # Füße im Takt
				flip = pose.get("flip", false)
				dx = pose.get("dx", 0.0)
				dy = pose.get("dy", 0.0)
				sx = pose.get("sx", 1.0)
				sy = pose.get("sy", 1.0)
		if z["angriff"] < 0.0 and z["tanz"] < 0.0:
			# Ruhe: umschauen und ab und zu jubeln (auf der Stelle trippeln und hüpfen)
			z["naechstes"] -= dt
			if z["naechstes"] <= 0.0:
				z["naechstes"] = _zrng.randf_range(3.0, 9.0)
				if _zrng.randf() < 0.45:
					z["jubel"] = 0.0
				# (kein Umschauen zur Seite mehr: Paul will die Helden immer von vorn sehen)
			if z["jubel"] >= 0.0:
				z["jubel"] += dt
				if z["jubel"] > 1.6:
					z["jubel"] = -1.0
				else:
					bild = Vector2i(int(z["jubel"] * 8.0) % 4, 1)
					dy = -roundf(absf(sin(z["jubel"] * TAU * 1.5)) * 3.0)
			else:
				bild = Vector2i(z["blick"], 0)
		b.region_rect = Rect2(bild.x * Z_ZELLE, bild.y * Z_ZELLE, Z_ZELLE, Z_ZELLE)
		b.flip_h = flip
		b.offset = Vector2(-Z_ZELLE / 2.0 + dx, -1 - dy)
		b.scale = Vector3(sx, sy, 1.0)


## Linksklick auf einen Zuschauer: tanzen (beim Tanzen: Angriffs-Pose). true, wenn einer getroffen wurde.
func _zuschauer_klick(p: Vector2) -> bool:
	if _tribuene_weg:
		return false
	var bester: Dictionary = {}
	var abst := 30.0
	for z: Dictionary in _zuschauer:
		var mitte: Vector3 = (z["ort"] as Vector3) + Vector3(0, 0.45, 0)
		if kamera.is_position_behind(mitte):
			continue
		var d := kamera.unproject_position(mitte).distance_to(p)
		if d < abst:
			abst = d
			bester = z
	if bester.is_empty():
		return false
	if bester["tanz"] >= 0.0:
		bester["angriff"] = 0.0
	else:
		bester["tanz"] = 0.0
		bester["jubel"] = -1.0
		spiel.melde(tr("%s tanzt!") % bester["name"], 2.0)
	return true

## Setzt die Kulissenstücke (Bilder aus assets/neu/kulisse) und gibt ihre Plätze zurück: Vector3(x, freier Radius, z).
## Lotman-Grenze: links Chaos (Brut), rechts Ordnung (Technoclan), dazwischen das umkämpfte Spielfeld.
var _plan: Array = []     # geplante Kulissenstücke (siehe _plane_stuecke)
var _ebenen: Array = []   # [x, z, Radius, Höhe]: ebener Grund unter großen Stücken

## Plant die Kulissenstücke: [Bild, x, z, Maßstab, Fußzeile im Bild, freier Radius]. Große Bauten bekommen ebenen Grund.
func _plane_stuecke(r: RandomNumberGenerator) -> Array:
	var sw := float(Werte.SPALTEN)
	var zh := float(Werte.ZEILEN)
	var x := 0.0
	var liste := [
		# Myriaden sind Maschinen: kupferne Schwarmbauten und Drohnenkapseln statt organischer Brut
		["schwarmbau", -2.6, zh * 0.22, 2.0, 114, 1.6], ["schwarmbau", 0.2, zh * 0.74 + 4.0, 2.3, 114, 1.8],
		["schwarmbau", 0.6, -2.6, 1.8, 114, 1.5], ["schwarmbau", -1.8, zh + 2.2, 1.6, 114, 1.4],
		["kapseln", -1.4, zh * 0.48, 1.5, 62, 1.0], ["kapseln", -2.2, zh + 0.9, 1.3, 62, 1.0], ["kapseln", -1.0, -1.3, 1.3, 62, 1.0],
		["kapseln", -3.0, zh * 0.4, 1.5, 62, 1.0],
		["depot_kaputt", sw + 2.6, zh * 0.3, 2.0, 111, 2.2], ["depot_kaputt", sw - 2.5, -2.4, 1.8, 111, 2.0],   # zerstört: spielt keine Rolle
		["mast", sw + 1.9, zh * 0.78, 2.0, 98, 1.0], ["mast", sw + 4.4, zh * 0.08, 2.2, 98, 1.0],
		["wrack", sw * 0.46, -2.4, 2.0, 114, 1.8], ["wrack", sw + 2.4, zh + 2.2, 1.6, 114, 1.4],
	]
	# Felsen an der Vorder- und Hinterkante: so sieht man den Rand des Spielfelds.
	# Vorgabe Paul: „nicht so symmetrisch und verschieden groß“ – Gruppen aus 1–3 Brocken mit großen und kleinen,
	# unregelmäßige Lücken, leicht vor- und zurückversetzt.
	for hinten: bool in [false, true]:
		x = 2.5 + r.randf_range(0.0, 2.5)
		while x < sw - 1.0:
			var gruppe := 1 if r.randf() < 0.45 else (2 if r.randf() < 0.7 else 3)
			var gx := x
			for k in gruppe:
				var gross := r.randf_range(1.15, 1.7) if k == 0 else r.randf_range(0.6, 1.05)
				var tz := zh + clampf(kante_vorn(gx) + r.randf_range(0.12, 0.28), 0.1, 0.45) if not hinten else -r.randf_range(0.6, 1.3)
				if k > 0:
					tz += r.randf_range(-0.08, 0.12)   # vorn auf dem flachen Rand vor der Böschung, nicht auf dem Hang
				liste.append(["felsen", gx, tz, gross, 55, 0.9])   # Fuß 4 Zeilen tiefer – steckt im Boden
				gx += r.randf_range(0.7, 1.2) * (1.0 if r.randf() < 0.6 else -1.0) * (gross + 0.3)
			x += r.randf_range(2.5, 6.5) if not hinten else r.randf_range(3.0, 7.0)
	# Holztribüne für die Helden (16.11.): oben am Hang, auf eingeebnetem Grund
	liste.append(["tribuene", sw * TRIB_X, TRIB_Z, TRIB_MASSSTAB, TRIB_FUSS, 2.4])
	_ebenen.clear()
	for e: Array in liste:
		if e[0] in ["schwarmbau", "depot_kaputt", "wrack", "tribuene"]:
			_ebenen.append([e[1], e[2], float(e[5]) * 0.75, _gelaende_roh(e[1], e[2])])
	return liste


func _kulissenstuecke(r: RandomNumberGenerator) -> Array:
	var plaetze: Array = []
	var sw := float(Werte.SPALTEN)
	for e: Array in _plan:
		var tex: Texture2D = karte.neu_bild("kulisse/%s.png" % e[0])
		var b := _neues_bild()
		b.texture = tex
		var g := tex.get_size()
		b.region_rect = Rect2(Vector2.ZERO, g)
		b.pixel_size = float(e[3]) / Werte.ZELLE
		b.offset = Vector2(-g.x / 2.0, -(g.y - float(e[4])))
		b.flip_h = e[0] != "tribuene" and r.randf() < 0.5 and e[0] != "depot_kaputt" and e[0] != "mast"
		var dunkel := clampf(1.0 - _abseits(e[1], e[2]) * 0.03, 0.75, 1.0)
		b.modulate = Color(dunkel, dunkel, dunkel)
		b.position = Vector3(e[1], gelaende_hoehe(e[1], e[2]), e[2])
		if e[0] == "tribuene":
			_tribuene_ort = b.position
			_tribuene_bild = b
		plaetze.append(Vector3(e[1], e[5], e[2]))
	# Gebirge ganz hinten: breites Bild, mehrfach nebeneinander, steht auf dem Hang (immer aufrecht zur Kamera)
	var berge: Texture2D = karte.neu_bild("kulisse/berge.png")
	var bx := -14.0
	var i := 0
	while bx < sw + 14.0:
		var b := _neues_bild()
		b.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
		b.texture = berge
		b.region_rect = Rect2(0, 0, 256, 128)
		b.pixel_size = 0.075
		b.offset = Vector2(-128, -(128 - 116))
		b.flip_h = i % 2 == 1
		b.modulate = Color(0.82, 0.86, 0.92)
		b.position = Vector3(bx + 9.0, gelaende_hoehe(bx + 9.0, -13.5) - 0.6, -13.5 - (i % 2) * 1.5)
		bx += 15.5
		i += 1
	return plaetze

## Höhe des Geländes (in Feldern) an x, z: auf dem Spielfeld 0. Hinten steigt ein Hang an, an den Seiten Hügel,
## vorn direkt am Rand eine niedrige Böschung – so sieht man, wo das Spielfeld endet, ohne Plattform-Kante.
func gelaende_hoehe(x: float, z: float) -> float:
	var roh := _gelaende_roh(x, z)
	if _abseits(x, z) <= 0.0:
		return roh   # Vorgabe Paul: grüner Fleck im Myr-Gebiet – ebener Grund unter großen Stücken darf nie übers Spielfeld ragen
	for e: Array in _ebenen:
		var a := Vector2(x - e[0], z - e[1]).length()
		if a < e[2] * 1.6:
			roh = lerpf(e[3], roh, smoothstep(e[2], e[2] * 1.6, a))
	return roh


## Wie weit hinter dem unteren Spielfeldrand die Böschung beginnt (in Feldern, -0,3 … +0,35), entlang x wellig.
var _kanten_rauschen: FastNoiseLite

func kante_vorn(x: float) -> float:
	if _kanten_rauschen == null:
		_kanten_rauschen = FastNoiseLite.new()
		_kanten_rauschen.seed = 77
		_kanten_rauschen.frequency = 0.22
		_kanten_rauschen.fractal_octaves = 2
	return 0.025 + _kanten_rauschen.get_noise_1d(x) * 0.6


func _gelaende_roh(x: float, z: float) -> float:
	var d := _abseits(x, z)
	if d <= 0.0:
		return -0.004
	if _hoehen_rauschen == null:
		_hoehen_rauschen = FastNoiseLite.new()
		_hoehen_rauschen.seed = 321
		_hoehen_rauschen.frequency = 0.09
		_hoehen_rauschen.fractal_octaves = 3
	var sw := float(Werte.SPALTEN)
	var zh := float(Werte.ZEILEN)
	var n := _hoehen_rauschen.get_noise_2d(x, z)
	var h := 0.0
	if z < 0.0:
		h += smoothstep(0.5, 7.5, -z) * (3.4 + n * 1.8)
	var dx := maxf(-x, x - sw)
	if dx > 0.0:
		h += smoothstep(0.8, 9.0, dx) * (2.0 + n * 1.2)
	if z > zh:
		# vorn: hinter dem Spielfeld fällt eine Erdböschung zu einer tieferen Wiese ab. 9.12. (Paul: sauberer Übergang): ohne
		# Kante, sie beginnt sanft und an jeder Stelle etwas anders weit vom Rand (keine gerade Knickline mehr)
		var v := z - zh - kante_vorn(x)
		h -= smoothstep(0.3, 2.6 + n * 0.4, v) * (1.1 + n * 0.3)
	h += n * 0.2 * smoothstep(1.0, 4.0, d)
	if z <= zh:
		h = maxf(h, 0.0)
	return h * smoothstep(0.05, 0.6, d) - 0.004


## Geländenetz über das gemalte Umland: Raster aus halben Feldern, Licht als Eckenfarbe (eben = 1, damit es nahtlos
## an das unbeleuchtete Spielfeld anschließt).
func _gelaende_netz() -> ArrayMesh:
	var m := float(UMLAND)
	var sw := float(Werte.SPALTEN)
	var zh := float(Werte.ZEILEN)
	var schritt := 0.5
	var nx := int((sw + 2.0 * m) / schritt)
	var nz := int((zh + 2.0 * m) / schritt)
	var licht := Vector3(-6, 14, -3).normalized()   # Hänge zur Kamera hin liegen etwas im Schatten: die Böschung vorn hebt sich ab
	var eben := Vector3.UP.dot(licht)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var punkte := []
	for j in nz + 1:
		var reihe := []
		for i in nx + 1:
			var x := -m + i * schritt
			var z := -m + j * schritt
			var y := gelaende_hoehe(x, z)
			var nrm := Vector3(gelaende_hoehe(x - 0.25, z) - gelaende_hoehe(x + 0.25, z), 0.5,
				gelaende_hoehe(x, z - 0.25) - gelaende_hoehe(x, z + 0.25)).normalized()
			var k := clampf(1.0 + 0.6 * (nrm.dot(licht) - eben), 0.55, 1.2)
			reihe.append([Vector3(x, y, z), Vector2(i / float(nx), j / float(nz)), Color(k, k, k)])
		punkte.append(reihe)
	for j in nz:
		for i in nx:
			for e: Array in [punkte[j][i], punkte[j][i + 1], punkte[j + 1][i + 1], punkte[j][i], punkte[j + 1][i + 1], punkte[j + 1][i]]:
				st.set_color(e[2])
				st.set_uv(e[1])
				st.add_vertex(e[0])
	return st.commit()


## Abstand (in Feldern) eines Punkts vom Spielfeldrand; 0 innerhalb.
func _abseits(x: float, z: float) -> float:
	var dx := maxf(0.0, maxf(-x, x - Werte.SPALTEN))
	var dz := maxf(0.0, maxf(-z, z - Werte.ZEILEN))
	return sqrt(dx * dx + dz * dz)


## Das Umland-Bild hängt nur von Kartengröße, Zonenbreite und Kacheln ab und kostet beim Start
## über eine Sekunde. Im exportierten Spiel (Web/Desktop) wird es deshalb einmal je Spielversion in user:// gemerkt und danach
## nur noch gelesen. Im Editor wird immer neu gemalt (dort zählt jede Änderung am Code sofort).
const UMLAND_ORDNER := "user://zwischenspeicher"


func _umland_bild_gemerkt() -> Image:
	if not OS.has_feature("template"):
		return _umland_bild()
	var name := "umland_v%d_b2_%dx%d_r%d_z%d.bin" % [Werte.VERSION, Werte.SPALTEN, Werte.ZEILEN, UMLAND, Werte.ZONE_SPALTEN]
	var pfad := UMLAND_ORDNER.path_join(name)
	var f := FileAccess.open_compressed(pfad, FileAccess.READ, FileAccess.COMPRESSION_ZSTD)
	if f != null:
		var w := f.get_32()
		var h := f.get_32()
		var daten := f.get_buffer(w * h * 4)
		f.close()
		if w > 0 and h > 0 and daten.size() == w * h * 4:
			return Image.create_from_data(w, h, false, Image.FORMAT_RGBA8, daten)
	var bild := _umland_bild()
	DirAccess.make_dir_recursive_absolute(UMLAND_ORDNER)
	for alt in DirAccess.get_files_at(UMLAND_ORDNER):
		if alt.begins_with("umland_") and alt != name:
			DirAccess.remove_absolute(UMLAND_ORDNER.path_join(alt))   # ältere Spielversion
	var g := FileAccess.open_compressed(pfad, FileAccess.WRITE, FileAccess.COMPRESSION_ZSTD)
	if g != null:
		g.store_32(bild.get_width())
		g.store_32(bild.get_height())
		g.store_buffer(bild.get_data())
		g.close()
	return bild


## Malt das Umland als ein Bild (32 Bildpunkte je Feld wie die Grasfliesen): Gras, Erde- und Felsflecken, Brut-Gelände links,
## Bewuchs und zum Rand hin abgedunkelt. Die Flecken auf dem Gras laufen nahtlos aus der Karte weiter (gleiches Rauschen).
func _umland_bild() -> Image:
	var m := UMLAND
	var zw := Werte.SPALTEN + 2 * m
	var zh := Werte.ZEILEN + 2 * m
	var bw := zw * 32
	var bh := zh * 32
	var blatt: Image = karte.neu_bild("terrain/SHEET2.png").get_image()
	blatt.convert(Image.FORMAT_RGBA8)
	var fels: Image = karte.neu_bild("terrain/SHEET3.png").get_image()
	fels.convert(Image.FORMAT_RGBA8)
	var gras := Image.create(bw, bh, false, Image.FORMAT_RGBA8)
	var erde := Image.create(bw, bh, false, Image.FORMAT_RGBA8)
	var trocken := Image.create(bw, bh, false, Image.FORMAT_RGBA8)
	var brut := Image.create(bw, bh, false, Image.FORMAT_RGBA8)
	for cy in zh:
		for cx in zw:
			var h := hash(Vector2i(cx, cy) * 7 + Vector2i(1, 5))
			var o := Vector2i(cx * 32, cy * 32)
			gras.blit_rect(blatt, Rect2i([0, 0, 0, 1][h % 4] * 32, 0, 32, 32), o)
			erde.blit_rect(blatt, Rect2i([9, 9, 10][(h >> 3) % 3] * 32, 0, 32, 32), o)
			trocken.blit_rect(blatt, Rect2i([2, 2, 3][(h >> 6) % 3] * 32, 0, 32, 32), o)
			brut.blit_rect(fels, Rect2i(Karte.MYR_KACHELN[(h >> 5) % 2] * 32, 0, 32, 32), o)
	# Masken in Blöcken zu 4 Bildpunkten, geordnet gerastert
	const BAYER := [0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5]
	var mw := bw / 4
	var mh := bh / 4
	var m_erde := Image.create(mw, mh, false, Image.FORMAT_RGBA8)
	var m_trocken := Image.create(mw, mh, false, Image.FORMAT_RGBA8)
	var m_brut := Image.create(mw, mh, false, Image.FORMAT_RGBA8)
	var schatten := Image.create(mw, mh, false, Image.FORMAT_RGBA8)
	var n1 := FastNoiseLite.new()
	n1.seed = 99
	n1.frequency = 0.035
	n1.fractal_octaves = 3
	var n2 := FastNoiseLite.new()
	n2.seed = 7
	n2.frequency = 0.06
	var voll := Color(1, 1, 1, 1)
	for by in mh:
		for bx in mw:
			var fx := (bx + 0.5) / 8.0 - m   # Blockmitte in Feldern
			var fy := (by + 0.5) / 8.0 - m
			var d := _abseits(fx, fy)
			if d <= 0.0:
				continue
			var t: float = int(BAYER[(by % 4) * 4 + bx % 4]) / 16.0 - 0.47
			var v: float = n1.get_noise_2d(bx, by) * 0.5 + 0.5 + t * 0.12
			var w := v + minf(d, 12.0) * 0.022
			if d > 1.0 and w > 0.58:
				m_trocken.set_pixel(bx, by, voll)   # trockenes Gras als Übergang zur Erde
			if d > 1.6 and w > 0.7:
				m_erde.set_pixel(bx, by, voll)
			# Brut-Gelände: links von der Zonengrenze, mit ausgefranster Kante
			# Myr-Boden: links von der Zonengrenze, läuft nach etwa 4 Feldern aus
			var rn := n2.get_noise_2d(bx, by) * 1.6 + t * 0.4
			if fx + rn < float(Werte.ZONE_SPALTEN) and fx - rn * 0.8 > -4.5 and fy > -3.0 + rn and fy < Werte.ZEILEN + 3.0 + rn:
				m_brut.set_pixel(bx, by, voll)
			# vorn: Erdböschung, wo das Gelände abfällt. 9.12. (Paul: sauberer Übergang): die Oberkante franst aus, davor ein
			# Band trockenes Gras, das in Zungen in die Erde läuft – keine gerade Kante mehr unter der Felsreihe.
			var nb := n2.get_noise_2d(bx * 1.7, by * 0.6 + 40.0)
			var erde_oben := Werte.ZEILEN + 0.6 + kante_vorn(fx) + nb * 0.18 + t * 0.2
			if fy > erde_oben - 0.3 + t * 0.15 and fy < Werte.ZEILEN + 2.6 and fx > -1.5 and fx < Werte.SPALTEN + 1.5:
				m_trocken.set_pixel(bx, by, voll)
			if fy > erde_oben and fy < Werte.ZEILEN + 2.4 + n2.get_noise_2d(bx, by) * 0.5:
				m_erde.set_pixel(bx, by, voll)
			# nach außen dunkler (in Stufen, gerastert)
			var a := clampf((d - 1.5) / 11.0, 0.0, 1.0) * 0.6 + t * 0.06
			if a > 0.0:
				schatten.set_pixel(bx, by, Color(0.02, 0.04, 0.05, snappedf(a, 0.06)))
	m_erde.resize(bw, bh, Image.INTERPOLATE_NEAREST)
	m_trocken.resize(bw, bh, Image.INTERPOLATE_NEAREST)
	m_brut.resize(bw, bh, Image.INTERPOLATE_NEAREST)
	var bild := gras
	var ganz := Rect2i(0, 0, bw, bh)
	bild.blit_rect_mask(trocken, m_trocken, ganz, Vector2i.ZERO)
	bild.blit_rect_mask(erde, m_erde, ganz, Vector2i.ZERO)
	# Flecken wie auf der Karte (gleiches Rauschen, Karten-Koordinaten): nah fein, weiter draußen gröber
	var fein := Image.create(bw / 2, bh / 2, false, Image.FORMAT_RGBA8)
	# nur der Ring 0 < Abstand <= 3 Felder um die Karte wird gemalt – vorher lief die Schleife über alle
	# 600 000 Punkte (≈ 0,5 s beim Start). Gleiches Ergebnis: außerhalb des Rahmens ist der Abstand > 3, die Karte selbst hat 0.
	var p_min := maxi(0, (m - 3) * 16)
	var px_max := mini(bw / 2 - 1, (m + Werte.SPALTEN + 3) * 16 - 1)
	var py_max := mini(bh / 2 - 1, (m + Werte.ZEILEN + 3) * 16 - 1)
	var innen_a := m * 16
	var innen_b := (m + Werte.SPALTEN) * 16 - 1
	for py in range(p_min, py_max + 1):
		var fy := (py + 0.5) / 16.0 - m
		var zeile_innen := fy >= 0.0 and fy <= float(Werte.ZEILEN)
		var px := p_min
		while px <= px_max:
			if zeile_innen and px == innen_a:
				px = innen_b + 1   # Kartenfläche überspringen (Abstand 0)
				continue
			var d := _abseits((px + 0.5) / 16.0 - m, fy)
			if d > 0.0 and d <= 3.0:
				fein.set_pixel(px, py, karte.flecken_farbe(px - m * 16, py - m * 16))
			px += 1
	var grob := Image.create(mw, mh, false, Image.FORMAT_RGBA8)
	for by in mh:
		for bx in mw:
			if _abseits((bx + 0.5) / 8.0 - m, (by + 0.5) / 8.0 - m) <= 3.0:
				continue
			grob.set_pixel(bx, by, karte.flecken_farbe(bx * 2 - m * 16, by * 2 - m * 16))
	fein.resize(bw, bh, Image.INTERPOLATE_NEAREST)
	grob.resize(bw, bh, Image.INTERPOLATE_NEAREST)
	bild.blend_rect(fein, ganz, Vector2i.ZERO)
	bild.blend_rect(grob, ganz, Vector2i.ZERO)
	# Brut-Gelände drüber, mit demselben Lila-Schleier wie die Zone auf der Karte
	var schleier := Image.create(bw, bh, false, Image.FORMAT_RGBA8)
	schleier.fill(Karte.MYR_SCHLEIER)
	bild.blit_rect_mask(brut, m_brut, ganz, Vector2i.ZERO)
	bild.blend_rect_mask(schleier, m_brut, ganz, Vector2i.ZERO)
	_felsbetten(bild, blatt, m)
	# Bewuchs: Gräser, Blumen, Steine und Büsche aus dem TC-Blatt, nur auf Gras
	var r := RandomNumberGenerator.new()
	r.seed = 1234
	var deko := [0, 1, 6, 2, 3, 35, 61, 4, 20, 0, 1, 6]
	for i in zw * zh / 2:
		var cx := r.randi_range(0, zw - 1)
		var cy := r.randi_range(0, zh - 1)
		var d := _abseits(cx + 0.5 - m, cy + 0.5 - m)
		if d < 0.7:
			continue
		var px := cx * 32 + r.randi_range(0, 16)
		var py := cy * 32 + r.randi_range(0, 16)
		if m_erde.get_pixel(px + 8, py + 8).a > 0.0 or m_brut.get_pixel(px + 8, py + 8).a > 0.0:
			continue
		var k: int = deko[r.randi() % deko.size()]
		bild.blend_rect(blatt, Rect2i((k % 32) * 32, 96 + (k / 32) * 32, 32, 32), Vector2i(px, py))
	schatten.resize(bw, bh, Image.INTERPOLATE_NEAREST)
	bild.blend_rect(schatten, ganz, Vector2i.ZERO)
	return bild


## Vorgabe Paul: Felsen nicht wie aufgeklebt – unter jedem Felsen der Felsreihe ein Bett im Umland – dunklere, gerasterte
## Erde mit Kontaktschatten und Grasbüscheln an den Seiten, damit der Brocken im Boden steckt statt auf ihm zu stehen.
func _felsbetten(bild: Image, blatt: Image, m: int) -> void:
	const BAYER := [0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5]
	var erde := Color(0.17, 0.13, 0.09)
	for e: Array in _plan:
		if e[0] != "felsen":
			continue
		var gross: float = e[3]
		var cx := (float(e[1]) + m) * 32.0
		var cy := (float(e[2]) + m) * 32.0
		var rx := gross * 0.42 * 32.0
		var ry := gross * 0.2 * 32.0
		for py in range(int(cy - ry * 1.4), int(cy + ry * 1.2)):
			for px in range(int(cx - rx * 1.3), int(cx + rx * 1.3)):
				if px < 0 or py < 0 or px >= bild.get_width() or py >= bild.get_height():
					continue
				var dx := (px - cx) / (rx * 1.3)
				var dy := (py - cy) / (ry * 1.3)
				var q := dx * dx + dy * dy
				if q > 1.0:
					continue
				var schwelle: float = int(BAYER[(py % 4) * 4 + px % 4]) / 16.0
				var a := (1.0 - q) * 0.9
				if a > schwelle:
					var c := bild.get_pixel(px, py)
					bild.set_pixel(px, py, c.lerp(erde, 0.35 + 0.3 * (1.0 - q)))
		# Grasbüschel an beiden Seiten des Betts (TC-Blatt: Gräser 0, 1, 6)
		for k in 3:
			var g: int = [0, 1, 6][k]
			var seite := -1.0 if k % 2 == 0 else 1.0
			var ox := int(cx + seite * rx * (0.8 + 0.15 * k) - 16.0)
			var oy := int(cy - ry * 0.4 - 22.0 + k * 3)
			if ox >= 0 and oy >= 0 and ox + 32 <= bild.get_width() and oy + 32 <= bild.get_height():
				bild.blend_rect(blatt, Rect2i((g % 32) * 32, 96 + (g / 32) * 32, 32, 32), Vector2i(ox, oy))


# ------------------------------------------------------------------ Kamera (wie Terrain-Conquester)

func _abstand(z: float) -> float:
	return lerpf(78.0, 9.0, z * z * 0.35 + z * 0.65)


func _neigung(z: float) -> float:
	return deg_to_rad(lerpf(64.0, 34.0, z))


## Draufsicht [V] (16.11.): die Kamera kippt fast senkrecht nach unten; Zoom und Schwenken bleiben.
## Auch über den Knopf am Zoomregler und Esc → Einstellungen (Oberfläche, 16.11.).
func draufsicht_umschalten() -> void:
	_tdrauf = 1.0 - _tdrauf
	spiel.melde(tr("Draufsicht") if _tdrauf > 0.5 else tr("Schräge Ansicht"), 1.5)


func ist_draufsicht() -> bool:
	return _tdrauf > 0.5

var _drauf := 0.0
var _tdrauf := 0.0

func _neigung_jetzt() -> float:
	return lerpf(_neigung(_z), deg_to_rad(88.0), _drauf)


func _sichtwinkel(z: float) -> float:
	return lerpf(34.0, 46.0, z)


## Zoom, bei dem die ganze Karte gerade ins Bild passt.
func _passend_z() -> float:
	var groesse := get_viewport().get_visible_rect().size
	var z := 0.0
	while z <= 1.0:
		var vh := 2.0 * tan(deg_to_rad(_sichtwinkel(z)) / 2.0) * _abstand(z)
		var vw := vh * groesse.x / groesse.y
		if vw < Werte.SPALTEN + 1.5 or vh * 0.8 < Werte.ZEILEN + 2.0:
			return maxf(0.0, z - 0.01)
		z += 0.01
	return 0.0


## Bildpunkte je Sprite-Pixel beim Zoom z.
func _pixelstufe(z: float) -> float:
	var hoehe := get_viewport().get_visible_rect().size.y
	return hoehe / (2.0 * tan(deg_to_rad(_sichtwinkel(z)) / 2.0) * _abstand(z)) / 32.0


## Einrasten: der nächste Zoom, bei dem ein Sprite-Pixel ganzzahlig viele Bildpunkte groß ist.
func _eingerastet(z: float) -> float:
	var bester := z
	var abst := INF
	for k in range(1, 13):
		var a := 0.0
		var b := 1.0
		if _pixelstufe(a) > k or _pixelstufe(b) < k:
			continue
		for i in 30:
			var m := (a + b) / 2.0
			if _pixelstufe(m) < k:
				a = m
			else:
				b = m
		var zk := (a + b) / 2.0
		if zk >= _z_min and absf(zk - z) < abst:
			abst = absf(zk - z)
			bester = zk
	return bester if abst < 0.12 else z


## Zoom-Regler: 0 = ganze Karte, 1 = ganz nah.
func zoom_anteil() -> float:
	return clampf((_tz - _z_min) / maxf(0.001, 1.0 - _z_min), 0.0, 1.0)


func setze_zoom_anteil(a: float) -> void:
	_tz = lerpf(_z_min, 1.0, a)   # kein Einrasten: der Zoom bleibt, wo der Regler steht


func _kamera_weiter(dt: float) -> void:
	var schwenk := Vector2.ZERO
	if spiel.wasd_kamera():
		# A/D/W/S schwenken, solange Brakk nicht angeklickt ist (dann steuern sie ihn)
		if Input.is_physical_key_pressed(KEY_A):
			schwenk.x -= 1.0
		if Input.is_physical_key_pressed(KEY_D):
			schwenk.x += 1.0
		if Input.is_physical_key_pressed(KEY_W):
			schwenk.y -= 1.0
		if Input.is_physical_key_pressed(KEY_S):
			schwenk.y += 1.0
	if Input.is_key_pressed(KEY_LEFT):
		schwenk.x -= 1.0
	if Input.is_key_pressed(KEY_RIGHT):
		schwenk.x += 1.0
	if Input.is_key_pressed(KEY_UP):
		schwenk.y -= 1.0
	if Input.is_key_pressed(KEY_DOWN):
		schwenk.y += 1.0
	if schwenk != Vector2.ZERO:
		schwenk = schwenk.limit_length(1.0)
		var tempo := _abstand(_z) * 0.6
		_tcx += schwenk.x * tempo * dt
		_tcz += schwenk.y * tempo * dt
	if _einrast_in > 0.0:
		_einrast_in -= dt
		if _einrast_in <= 0.0:
			_tz = _eingerastet(_tz)
	_tcx = clampf(_tcx, 0.0, float(Werte.SPALTEN))   # Blick bleibt über dem Spielfeld: ringsum ist immer Landschaft im Bild
	_tcz = clampf(_tcz, 0.0, Werte.ZEILEN + 1.0)
	var k := minf(1.0, dt * 6.0)
	_z += (_tz - _z) * k
	_cx += (_tcx - _cx) * k
	_cz += (_tcz - _cz) * k
	_drauf += (_tdrauf - _drauf) * k
	_kamera_setzen()


func _kamera_setzen() -> void:
	var neigung := _neigung_jetzt()
	var abstand := _abstand(_z)
	kamera.fov = _sichtwinkel(_z)
	kamera.position = Vector3(_cx, sin(neigung) * abstand, _cz + cos(neigung) * abstand)
	kamera.look_at(Vector3(_cx, 0.0, _cz), Vector3.UP)
	# Erschütterung bei Einschlägen (effekte.wackeln, in Bildpunkten der Karte)
	var w: float = spiel.effekte.wackeln if is_instance_valid(spiel) else 0.0
	if w > 0.0:
		kamera.position += Vector3(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0) * 0.5, 0.0) * w / Werte.ZELLE


var _links_start := Vector2.INF   # Linksklick: Startpunkt, um Ziehen (Schwenken) von einem Klick zu unterscheiden
var _links_zieht := false


## Kamera auf einen Ort der Karte richten (fährt weich hin).
func zeige_ort(p: Vector2) -> void:
	_tcx = p.x / Werte.ZELLE
	_tcz = (p.y - Werte.KARTE_OBEN) / Werte.ZELLE


func _schwenke(relativ: Vector2) -> void:
	var hoehe := get_viewport().get_visible_rect().size.y
	var pro_punkt := 2.0 * tan(deg_to_rad(_sichtwinkel(_z)) / 2.0) * _abstand(_z) / hoehe
	_tcx -= relativ.x * pro_punkt
	_tcz -= relativ.y * pro_punkt / sin(_neigung_jetzt())


func _unhandled_input(event: InputEvent) -> void:
	if ego != null:
		return   # Ego-Sicht: Maus und Tasten gehören ihr
	# Linke Maustaste ziehen schwenkt wie in der Stilprobe – aber nur ohne Bauwerkzeug und ohne Zuweisungspfeil
	# (Wälle malen und Stellungen zuweisen bleiben so wie bisher). Ein Klick ohne Ziehen geht ganz normal ans Spiel.
	if event is InputEventMouseButton and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		if event.pressed and _zuschauer_klick((event as InputEventMouseButton).position):
			get_viewport().set_input_as_handled()
			return
		if event.pressed:
			_links_start = (event as InputEventMouseButton).position
			_links_zieht = false
		else:
			_links_start = Vector2.INF
			if _links_zieht:
				_links_zieht = false
				get_viewport().set_input_as_handled()
		return
	if event is InputEventMouseMotion and (event as InputEventMouseMotion).button_mask & MOUSE_BUTTON_MASK_LEFT and _links_start != Vector2.INF:
		var frei: bool = spiel.werkzeug == Karte.FREI and not spiel.held_steuerung.haelt_maus() and spiel._zieh_von == Karte.KEINE
		if frei and not _links_zieht and (event as InputEventMouseMotion).position.distance_to(_links_start) > 6.0:
			_links_zieht = true
		if _links_zieht:
			_schwenke((event as InputEventMouseMotion).relative)
			get_viewport().set_input_as_handled()
			return
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed and (mb.button_index == MOUSE_BUTTON_WHEEL_UP or mb.button_index == MOUSE_BUTTON_WHEEL_DOWN):
			var richtung := 1.0 if mb.button_index == MOUSE_BUTTON_WHEEL_UP else -1.0
			# weniger empfindlich – feine Räder/Touchpads schicken viele kleine Schritte (factor < 1),
			# und je Bild zählt höchstens ein Rastschritt, damit ein leichtes Drehen nicht gleich ganz hineinzoomt.
			var schritt := 0.035 * clampf(mb.factor if mb.factor > 0.0 else 1.0, 0.15, 1.0)
			var frame := Engine.get_process_frames()
			if frame != _rad_bild:
				_rad_bild = frame
				_rad_summe = 0.0
			schritt = minf(schritt, 0.035 - _rad_summe)
			if schritt > 0.0:
				_rad_summe += schritt
				_tz = clampf(_tz + richtung * schritt, _z_min, 1.0)
			pass   # kein Einrasten auf Pixelstufen mehr (wirkte wie ein Autozoom)
			get_viewport().set_input_as_handled()
		elif mb.button_index == MOUSE_BUTTON_MIDDLE:
			_zieht = mb.pressed
			get_viewport().set_input_as_handled()
	elif event is InputEventMouseMotion and _zieht:
		_schwenke((event as InputEventMouseMotion).relative)
		get_viewport().set_input_as_handled()
	# Taste [M] (Mauerstil) abgeschaltet – fest Tech-Mauer (Werte.wand_stil)
	elif event is InputEventKey and event.pressed and not event.echo and (event as InputEventKey).keycode == KEY_U:
		umriss_an = not umriss_an
		spiel.melde(tr("Umrisse hinter Wällen: %s") % (tr("an") if umriss_an else tr("aus")), 1.5)
		get_viewport().set_input_as_handled()
	elif event is InputEventKey and event.pressed and not event.echo and (event as InputEventKey).keycode == KEY_V:
		draufsicht_umschalten()
		get_viewport().set_input_as_handled()
	elif event is InputEventKey and event.pressed and not event.echo and (event as InputEventKey).keycode == KEY_HOME:
		_tz = _passend_z()
		_tcx = Werte.SPALTEN / 2.0
		_tcz = Werte.ZEILEN / 2.0
		get_viewport().set_input_as_handled()


# ------------------------------------------------------------------ Maus und Bildschirm

var maus_test := Vector2.INF   # Testskripte: Bildpunkt statt des echten Zeigers


## Mausposition als Weltpunkt der 2D-Logik. Zuerst die Höhe der Mauerkronen (Klick auf einen Wall trifft ihn),
## sonst der Boden.
func maus_welt(nur_boden: bool = false) -> Vector2:
	if ego != null:
		return ego.ziel_welt(nur_boden)   # Ego-Sicht: der Punkt unter dem Fadenkreuz
	var mp := get_viewport().get_mouse_position() if maus_test == Vector2.INF else maus_test
	var von := kamera.project_ray_origin(mp)
	var r := kamera.project_ray_normal(mp)
	if absf(r.y) < 0.0001:
		return Vector2(-9999, -9999)
	var p := von + r * ((H - von.y) / r.y)
	if not nur_boden and _hoch(Vector2i(floori(p.x), floori(p.z))):
		return Vector2(p.x * Werte.ZELLE, p.z * Werte.ZELLE + Werte.KARTE_OBEN)
	p = von + r * ((0.0 - von.y) / r.y)
	return Vector2(p.x * Werte.ZELLE, p.z * Werte.ZELLE + Werte.KARTE_OBEN)


## Fabrik, Batterie oder Generator, deren Bild unter der Maus liegt – auch wenn eine Mauer davor steht (16.11.).
## Liefert Karte.KEINE, wenn keins getroffen ist; bei mehreren das, dessen Fuß der Maus am nächsten ist.
func bau_unter_maus() -> Vector2i:
	if ego != null:
		return Karte.KEINE
	var mp := get_viewport().get_mouse_position()
	var bester := Karte.KEINE
	var naechst := INF
	for z: Vector2i in _bauten:
		if not karte.feld.has(z):
			continue
		var m := karte.mitte(z)
		var fuss := kamera.unproject_position(_welt_3d(m + Vector2(0, 26), 0.0))
		var kopf := kamera.unproject_position(_welt_3d(m + Vector2(0, 26), 1.3))
		var links := kamera.unproject_position(_welt_3d(m + Vector2(-Werte.ZELLE * 0.5, 26), 0.0))
		var halb := absf(fuss.x - links.x)
		var r := Rect2(Vector2(fuss.x - halb, minf(kopf.y, fuss.y)), Vector2(halb * 2.0, absf(fuss.y - kopf.y)))
		if r.has_point(mp):
			var d := mp.distance_to(fuss)
			if d < naechst:
				naechst = d
				bester = z
	return bester


## Weltpunkt der 2D-Logik -> Bildschirmpunkt (für Menüs und Hinweise an Feldern).
## Vorgabe Paul: Schüsse aus der Mündung bzw. dem Laserkristall – Punkt in der Deckschicht (Effekte liegen dort flach auf
## y = 0,02 und werden über allem gezeichnet), der genau dort erscheint, wo am Bild einer Figur mit Fuß `fuss` der
## Bildpunkt `versatz` liegt (Weltpixel wie im 2D-Bild: x nach rechts, y nach oben negativ). Steht der Fuß auf einem Wall,
## zählt dessen Höhe mit. Ohne Kamera: fuss + versatz.
func deck_punkt(fuss: Vector2, versatz: Vector2) -> Vector2:
	if kamera == null or ego != null:
		return fuss + versatz
	var b := kamera.global_transform.basis
	var p3 := _welt_3d(fuss, H if _hoch(karte.zelle_bei(fuss)) else 0.0) + (b.x * versatz.x - b.y * versatz.y) / float(Werte.ZELLE)
	var bild := kamera.unproject_position(p3)
	var o := kamera.project_ray_origin(bild)
	var r := kamera.project_ray_normal(bild)
	if absf(r.y) < 0.0001:
		return fuss + versatz
	var t := (0.02 - o.y) / r.y
	var q := o + r * t
	return Vector2(q.x * Werte.ZELLE, q.z * Werte.ZELLE + Werte.KARTE_OBEN)


func welt_zu_bild(p: Vector2) -> Vector2:
	var z := karte.zelle_bei(p)
	return kamera.unproject_position(_welt_3d(p, H if _hoch(z) else 0.0))
