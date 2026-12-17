class_name Ladebild
extends CanvasLayer
## Ladebild (17.11., Paul): Statt eines eingefrorenen Bildes beim Wechsel ins Hauptmenü oder beim Neustart zeigt
## es das Titelbild; das Logo füllt sich von unten wie eine Ladeleiste. Es hängt an der Wurzel des Baums und
## überlebt so das Neuladen der Szene: erst füllt es sich ein Stück, dann wird neu geladen (das Bild steht, solange
## die neue Szene aufbaut), danach meldet main.gd „fertig“, das Logo läuft voll und das Bild blendet aus.
##
## Benutzung: Ladebild.lade(get_tree()) statt get_tree().reload_current_scene(); main.gd ruft am Ende von _ready
## Ladebild.fertig().
## In den Brakk-Modus geht es hinter Schwarz (`schwarz`) – kein Titelbild, kein harter Schnitt. Es steht,
## bis Brakks Landung übernimmt (brakk_landung.gd ruft schwarz_weg).
## Aufbau wie die Web-Ladeseite (scripts/marke.gd): Grund #140a22 mit feinen Abtastzeilen, die Marke
## hoch an ihrer festen Stelle, das Siegel füllt sich von unten, darunter Holo-Linie, Prozent und ein Tipp (je Laden einer,
## zufällig aus scripts/tipps.gd). Im Fenster am PC unten zusätzlich der Hinweis auf [F11] Vollbild (11.12.).

const Stil := preload("res://scripts/ui/ui_stil.gd")
const WELT := Vector2(640, 360)      # gezeichnet wird in der Menü-Auflösung, hochskaliert ohne Glättung
const TIPP_FARBE := Color("8b95a3")  # wie auf der Web-Ladeseite
const VOR_DEM_LADEN := 0.35          # Sekunden: so weit füllt es sich, bevor neu geladen wird ...
const STAND_VOR_DEM_LADEN := 0.6     # ... bis zu diesem Anteil
const NACH_DEM_LADEN := 0.45         # Sekunden: Rest auffüllen
const AUSBLENDEN := 0.3
const SCHWARZ_EIN := 0.15            # Einblendung ins Schwarz, bevor neu geladen wird
const SCHWARZ_MAX := 16.0            # Sicherheit: so lange wartet das Brakk-Ladebild höchstens auf die Landung (Szene + Vorwärmen)
const HELD_GROESSE := 96.0           # Brakk-Modus: Porträt des Helden über dem Tipp (Menü-Bildpunkte)
const VORWAERMEN_MAX := 12.0         # Sicherheit: so lange wartet das Ladebild höchstens auf das Vorwärmen der Shader

static var _aktiv: Ladebild = null

var _tree: SceneTree
var _flaeche: Control
var _fuellung := 0.0
var _zeit := 0.0
var _phase := 0                      # 0 = vor dem Laden, 1 = lädt (Szene baut auf), 2 = fertig, läuft voll, 3 = blendet aus
var _alpha := 1.0
var _schwarz := false
var _gesamt := 0.0                   # Echtzeit seit dem Erscheinen (Abtastzeile im Schriftzug)
var _tipp := ""


## Zeigt das Ladebild (`schwarz`: nur Schwarz, für den Brakk-Modus) und lädt die aktuelle Szene neu.
static func lade(tree: SceneTree, schwarz: bool = false) -> void:
	if _aktiv != null and is_instance_valid(_aktiv):
		return   # lädt schon
	var l := Ladebild.new()
	l._tree = tree
	l._schwarz = schwarz
	_aktiv = l
	tree.root.add_child(l)


## Schwarz ohne Neuladen (die Szene passt schon, der Brakk-Modus startet gleich darin).
static func nur_schwarz(tree: SceneTree) -> void:
	lade(tree, true)
	_aktiv._phase = 1


## Die Landung übernimmt (sie beginnt selbst im Schwarzen): das Ladebild blendet darüber aus.
static func schwarz_weg() -> void:
	if _aktiv != null and is_instance_valid(_aktiv) and _aktiv._schwarz and _aktiv._phase == 1:
		_aktiv._phase = 3
		_aktiv._zeit = 0.0


## Die neue Szene steht: Logo voll laufen lassen und ausblenden.
static func fertig() -> void:
	if _aktiv != null and is_instance_valid(_aktiv) and _aktiv._phase <= 1 and not _aktiv._schwarz:
		_aktiv._phase = 2
		_aktiv._zeit = 0.0


func _ready() -> void:
	layer = 128
	process_mode = Node.PROCESS_MODE_ALWAYS
	_tipp = Tipps.zufall()
	_flaeche = Control.new()
	_flaeche.mouse_filter = Control.MOUSE_FILTER_STOP   # solange es steht, geht kein Klick ins Spiel
	_flaeche.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_flaeche.draw.connect(_male)
	add_child(_flaeche)
	_passe_an()


func _passe_an() -> void:
	var g := get_viewport().get_visible_rect().size
	var k := minf(g.x / WELT.x, g.y / WELT.y)   # gleichmäßig (aspect expand) – Grund und Zeilen füllen den Rest
	_flaeche.size = WELT
	_flaeche.scale = Vector2(k, k)
	_flaeche.position = ((g - WELT * k) / 2.0).floor()


func _process(delta: float) -> void:
	var echt := delta / maxf(Engine.time_scale, 0.01)
	_zeit += echt
	_gesamt += echt
	match _phase:
		0:
			_fuellung = STAND_VOR_DEM_LADEN * clampf(_zeit / VOR_DEM_LADEN, 0.0, 1.0)
			if _schwarz:
				_alpha = clampf(_zeit / SCHWARZ_EIN, 0.0, 1.0)
			if _zeit >= (SCHWARZ_EIN + 0.05 if _schwarz else VOR_DEM_LADEN):
				_phase = 1
				_zeit = 0.0
				_tree.reload_current_scene.call_deferred()
		1:
			# Szene baut auf: langsam weiter, aber nie voll, bevor sie fertig ist
			_fuellung = lerpf(_fuellung, 0.9, clampf(echt * 0.8, 0.0, 1.0))
			_alpha = 1.0
			if _schwarz:
				# Brakk-Modus: die Landung wartet auf EinstiegBereit – das Siegel zeigt, wie weit vorgewärmt ist
				if EinstiegBereit.gestartet():
					_fuellung = maxf(_fuellung, lerpf(STAND_VOR_DEM_LADEN, 0.97, EinstiegBereit.fortschritt()))
				if _zeit > SCHWARZ_MAX:
					_phase = 3
					_zeit = 0.0
			elif _zeit > 6.0:
				fertig()   # Sicherheit, falls „fertig“ nie kommt
		2:
			var start := _fuellung
			if ShaderHalter.laeuft() and _zeit < VORWAERMEN_MAX:
				# Shader werden noch vorgewärmt (ShaderHalter): das Logo zeigt den Fortschritt, das Bild bleibt stehen
				_fuellung = maxf(start, lerpf(STAND_VOR_DEM_LADEN, 0.97, ShaderHalter.fortschritt()))
			else:
				_fuellung = minf(1.0, start + echt * (1.0 - STAND_VOR_DEM_LADEN) / NACH_DEM_LADEN * 1.6)
			if _fuellung >= 1.0 and _zeit > 0.15:
				_phase = 3
				_zeit = 0.0
		3:
			_alpha = 1.0 - clampf(_zeit / AUSBLENDEN, 0.0, 1.0)
			_flaeche.mouse_filter = Control.MOUSE_FILTER_IGNORE
			if _alpha <= 0.0:
				if _aktiv == self:
					_aktiv = null
				queue_free()
				return
	_flaeche.modulate.a = _alpha
	_passe_an()
	_flaeche.queue_redraw()


func _male() -> void:
	var ci := _flaeche
	ci.draw_rect(Bildflaeche.ganz(ci), Marke.GRUND)
	Marke.abtastzeilen(ci, Bildflaeche.ganz(ci), 1.0)
	Marke.hoch(ci, _fuellung, 1.0, _gesamt)
	Marke.linie(ci, _fuellung, 1.0, _gesamt)
	var mx := WELT.x / 2.0
	Stil.schreibe_mittig(ci, Vector2(mx, Marke.PROZENT_Y), tr("%d %%") % floori(_fuellung * 100.0), Stil.NORMAL, Stil.HOLO_TEXT)
	Stil.schreibe_mittig(ci, Vector2(mx, Marke.TIPP_Y), tr(_tipp), Stil.NORMAL, TIPP_FARBE)
	if _schwarz:
		_male_held(ci)
	# 11.12. (Paul): im Fenster (am PC) zusätzlich ein Hinweis auf Vollbild – wie unten rechts im Startmenü
	if _im_fenster() and not _tipp.begins_with("[F11]"):
		var text := tr("[F11] Vollbild – im Fenster wird es eng")
		var w := Stil.breite(text, Stil.KLEIN) + 12.0
		var r := Rect2(Vector2(roundf(mx - w / 2.0), 326.0), Vector2(w, 14.0))
		Stil.holo_pille(ci, r, Stil.GOLD, 0.55 + 0.2 * sin(_gesamt * 2.5))
		Stil.schreibe_mittig(ci, r.get_center(), text, Stil.KLEIN, Color(Stil.HOLO_TEXT, 0.9))


## Brakk-Modus: Porträt des gewählten Helden links neben dem Siegel, mit Holo-Rahmen.
func _male_held(ci: Control) -> void:
	var held := Werte.anfuehrer if Werte.ego_hat(Werte.anfuehrer) else "brakk"
	var bild := Anfuehrer.portraet(held)
	if bild == null:
		return
	var r := Rect2(Vector2(36.0, WELT.y / 2.0 - HELD_GROESSE / 2.0 - 20.0), Vector2(HELD_GROESSE, HELD_GROESSE))
	ci.draw_rect(r.grow(3.0), Color(Marke.GRUND.darkened(0.3), 0.9))
	ci.draw_texture_rect(bild, r, false)
	ci.draw_rect(r.grow(3.0), Color(Stil.HOLO_TEXT, 0.55 + 0.2 * sin(_gesamt * 2.0)), false, 1.0)
	Stil.schreibe_mittig(ci, Vector2(r.get_center().x, r.end.y + 14.0), Anfuehrer.name(held), Stil.KLEIN, Stil.HOLO_TEXT)


static func _im_fenster() -> bool:
	if Werte.vollbild or Touch.ohne_maus() or DisplayServer.get_name() == "headless":
		return false
	return DisplayServer.window_get_mode() != DisplayServer.WINDOW_MODE_FULLSCREEN \
		and DisplayServer.window_get_mode() != DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN
