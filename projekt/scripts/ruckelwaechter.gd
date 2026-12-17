class_name Ruckelwaechter
extends Node
## Hänger-Test (nur mit TD_RUCKEL=<Protokolldatei>, sonst nie angelegt): Nach dem Vorwärmen ist jedes Bild über
## GRENZE_MS ein Fehler. Je Fehler ins Protokoll: Dauer, Spielzeit, welche Shader-Merkmale in diesem Bild neu
## dazukamen (= fehlen im Vorwärm-Katalog) und welche Knoten neu waren (Auslöser). Am Ende eine Zeile
## „RUCKEL OK|FEHL …“ auf der Konsole und im Protokoll.
## Benutzung: jedes Fenster-Werkzeug mit TD_RUCKEL=<datei> laufen lassen (z. B. held_fenster, brakk_effektfenster,
## leistungslauf); echte Hänger zeigt nur ein Lauf mit Fenster und ohne Shader-Cache (`doku/browser-leistung.md` → „Hänger-Test“).

const GRENZE_MS := 33.0
const RUHE_NACH_WAERMEN := 2.0   # Sekunden nach Einstieg/Vorwärmen, die noch nicht zählen (Aufbau, Ladebild blendet aus)

static var _da: Ruckelwaechter = null
static var _fehler := 0
static var _bilder := 0
static var _max := 0.0
static var _ueberspringen := 0


## Für Werkzeuge: das nächste Bild nicht werten (Bild zurücklesen und als PNG speichern kostet selbst ~200 ms).
static func ueberspringen() -> void:
	_ueberspringen = 2

var _datei := ""
var _letzte := 0
var _scharf_ab := -1.0
var _szene := 0                  # Szenenwechsel (Neuladen) zählt wie ein Einstieg: erst wieder nach dem Vorwärmen scharf
var _schluessel := {}
var _neue_knoten: Array[String] = []
var _tex_mem := 0.0
var _objekte := 0.0


## Aus main._ready: einmal je Lauf an die Wurzel hängen (überlebt das Neuladen der Szene).
static func pruefe(baum: SceneTree) -> void:
	if OS.get_environment("TD_RUCKEL") == "" or is_instance_valid(_da):
		return
	_da = Ruckelwaechter.new()
	baum.root.add_child.call_deferred(_da)


func _ready() -> void:
	_datei = OS.get_environment("TD_RUCKEL")
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = -1000
	get_tree().node_added.connect(_knoten)
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
	_schreibe("--- Start %s, Anführer %s" % [Time.get_datetime_string_from_system(), Werte.anfuehrer])


func _knoten(n: Node) -> void:
	if _neue_knoten.size() < 12:
		_neue_knoten.append("%s:%s" % [n.get_class(), n.name])


func _process(_d: float) -> void:
	var jetzt := Time.get_ticks_usec()
	var ms := (jetzt - _letzte) / 1000.0 if _letzte > 0 else 0.0
	_letzte = jetzt
	var s := Time.get_ticks_msec() / 1000.0
	var szene := get_tree().current_scene.get_instance_id() if get_tree().current_scene != null else 0
	if szene != _szene:
		_szene = szene
		_scharf_ab = -1.0
		_letzte = 0
	if ShaderHalter.laeuft() or Ladebild._aktiv != null or szene == 0:
		_scharf_ab = -1.0
	elif _scharf_ab < 0.0:
		_scharf_ab = s + RUHE_NACH_WAERMEN
		for k in ShaderHalter.schluessel():
			_schluessel[k] = true
	var neu: Array = []
	for k in ShaderHalter.schluessel():
		if not _schluessel.has(k):
			_schluessel[k] = true
			neu.append(k)
	var tex := Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED) / 1048576.0
	var obj := Performance.get_monitor(Performance.OBJECT_COUNT)
	var mehr_tex := tex - _tex_mem
	var mehr_obj := obj - _objekte
	_tex_mem = tex
	_objekte = obj
	if _ueberspringen > 0:
		_ueberspringen -= 1
		_neue_knoten.clear()
		return
	if _scharf_ab >= 0.0 and s >= _scharf_ab:
		_bilder += 1
		_max = maxf(_max, ms)
		if ms > GRENZE_MS or not neu.is_empty():
			if ms > GRENZE_MS:
				_fehler += 1
			var vp := get_viewport().get_viewport_rid()
			_schreibe("%s %.1f ms bei %.1f s | Zeichnen CPU %.1f / GPU %.1f ms | Texturen %+.1f MB | Objekte %+d | neue Shader: %s | neue Knoten: %s" % [
				"FEHL" if ms > GRENZE_MS else "NEU ", ms, s, RenderingServer.viewport_get_measured_render_time_cpu(vp),
				RenderingServer.viewport_get_measured_render_time_gpu(vp), mehr_tex, int(mehr_obj), str(neu), ", ".join(_neue_knoten)])
	_neue_knoten.clear()


func _exit_tree() -> void:
	var z := "RUCKEL %s (%d Bilder über %.0f ms von %d, längstes %.1f ms, Shader gehalten %d)" % ["OK" if _fehler == 0 else "FEHL",
		_fehler, GRENZE_MS, _bilder, _max, ShaderHalter.anzahl()]
	print(z)
	_schreibe(z)


func _schreibe(text: String) -> void:
	if _datei == "":
		return
	var f := FileAccess.open(_datei, FileAccess.READ_WRITE if FileAccess.file_exists(_datei) else FileAccess.WRITE)
	if f == null:
		return
	f.seek_end()
	f.store_line(text)
