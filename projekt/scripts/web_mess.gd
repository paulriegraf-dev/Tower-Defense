class_name WebMess
extends Node
## 12.12.: Leistung im Browser messen, nur mit „?mess“ in der Adresse (sonst passiert nichts).
## ?mess=brakktut startet gleich das Brakk-Tutorial. Aus der Browser-Konsole: tdMess("stat") – Ergebnis in
## window.tdMessErg. Befehle schalten Teile probeweise ab: glow, fog, vig, hud, vp, kulisse, karte, skala=<0.5>.

static var _da: WebMess = null
static var vp_aus := false
static var ohne_fang := false
static var _dauer := {}
static var _bilder := 0


static func zeit(name: String, usec: int) -> void:
	_dauer[name] = int(_dauer.get(name, 0)) + usec
var _zeiten := PackedFloat64Array()
var _letzte := 0
var _cb: JavaScriptObject
var _win: JavaScriptObject


static func parameter() -> String:
	if not OS.has_feature("web"):
		return ""
	var s: Variant = JavaScriptBridge.eval("new URLSearchParams(location.search).get('mess') || (location.search.indexOf('mess') >= 0 ? 'an' : '')", true)
	return str(s) if s != null else ""


## Aus main._ready: Messung einrichten; true = gleich ins Brakk-Tutorial (nur beim ersten Mal).
static func pruefe(baum: SceneTree) -> bool:
	var p := parameter()
	if p == "" or is_instance_valid(_da):
		return false
	_da = WebMess.new()
	baum.root.add_child.call_deferred(_da)
	return p == "brakktut"


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_win = JavaScriptBridge.get_interface("window")
	_cb = JavaScriptBridge.create_callback(_js)
	_win.tdMess = _cb


func _process(_d: float) -> void:
	var jetzt := Time.get_ticks_usec()
	if _letzte > 0:
		_zeiten.append((jetzt - _letzte) / 1000.0)
		if _zeiten.size() > 240:
			_zeiten = _zeiten.slice(_zeiten.size() - 240)
	_letzte = jetzt
	_bilder += 1


func _js(args: Array) -> void:
	_win.tdMessErg = _befehl(str(args[0]) if args.size() > 0 else "stat")


func _befehl(cmd: String) -> String:
	var spiel: Node = get_tree().current_scene
	var hd: Node = spiel.get("hd") if spiel != null else null
	var ego: Node = spiel.get("ego") if spiel != null else null
	var teil := cmd.split("=")
	var an := not cmd.ends_with("0")
	match teil[0].trim_suffix("0").trim_suffix("1"):
		"stat":
			var z := _zeiten.duplicate()
			z.sort()
			if z.is_empty():
				return "keine Bilder"
			var teile := []
			for k in _dauer: teile.append("%s %.2f" % [k, _dauer[k] / 1000.0 / maxf(1.0, _bilder)])
			_dauer.clear()
			_bilder = 0
			return "bild median %.1f ms, 90%% %.1f, max %.1f, n %d | proc %.1f ms | calls %d obj %d" % [z[z.size() / 2], z[int(z.size() * 0.9)], z[-1], z.size(),
				Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0, Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME)] + " | ms/Bild: " + ", ".join(teile)
		"glow":
			if hd: hd._umgebung.glow_enabled = an
		"fog":
			if hd: hd._umgebung.fog_enabled = an
		"vig":
			if hd and is_instance_valid(hd._vignette_ebene): hd._vignette_ebene.visible = an
		"bild":
			if ego: ego._bild.visible = an
		"mini":
			if ego: ego._karte_klein.visible = an
		"lauf":
			ohne_fang = true
			if spiel and spiel._hud._wieder != null: spiel._hud._wieder.visible = false
			get_tree().paused = false
		"vp":
			vp_aus = not an
		"hud":
			if ego:
				ego._bild.visible = an
				ego._karte_klein.visible = an
		"kulisse":
			if hd:
				for s in hd.find_children("*", "Sprite3D", true, false): (s as Sprite3D).visible = an
		"karte":
			if spiel: spiel.karte.set_process(an)
		"skala":
			get_viewport().scaling_3d_scale = float(teil[1]) if teil.size() > 1 else 1.0
		_:
			return "unbekannt: " + cmd
	_zeiten.clear()
	return "ok " + cmd
