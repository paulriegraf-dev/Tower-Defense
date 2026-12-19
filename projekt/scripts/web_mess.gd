class_name WebMess
extends Node
## Leistung im Browser messen, nur mit „?mess“ in der Adresse (sonst passiert nichts). Aus der Browser-Konsole:
## tdMess("stat") – Ergebnis in window.tdMessErg. Befehle schalten Teile probeweise ab: glow, fog, vig, hud, vp,
## kulisse, karte, skala=<0.5>; tdMess("lauf") läuft ohne Mausfang; tdMess("halter") zählt gehaltene Shader.
## Direktstart ohne Menü: ?mess=<szene>[&held=<anführer>][&ansicht=hd|neu|klassisch]
##   brakktut (Übungsgelände/Tutorial) · brakk (Classic) · befehl24 · bossarena · normal · sandbox · tutorial
##   bossarena: held = scharf, gunner, plasma, sonde (der Boss) · sonst held: brakk, sonde7, irrtuermer, paul … (Brakk-Modus und Normalmodus); ansicht gilt für Normal/Sandbox.
const SZENEN := ["brakktut", "brakk", "befehl24", "bossarena", "normal", "sandbox", "tutorial"]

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


static func parameter(name: String = "mess") -> String:
	if not OS.has_feature("web"):
		return ""
	var s: Variant = JavaScriptBridge.eval("new URLSearchParams(location.search).get('%s') || (location.search.indexOf('%s') >= 0 ? 'an' : '')" % [name, name], true)
	return str(s) if s != null else ""


## Aus main._ready (vor dem Aufbau der Karte): Messung einrichten und ggf. gleich in eine Szene starten (nur beim
## ersten Laden der Seite; danach entscheidet wieder das Menü).
static func pruefe(baum: SceneTree, spiel: Node) -> void:
	var p := parameter()
	if p == "" or is_instance_valid(_da):
		return
	_da = WebMess.new()
	baum.root.add_child.call_deferred(_da)
	WebAblauf.pruefe(baum, spiel)   # &ablauf: Erst-Einsatz-Test (werkzeuge/web_ersteinsatz.mjs)
	if not p in SZENEN:
		return
	var held := parameter("held")
	_ansicht = parameter("ansicht")
	Werte.setze_anfuehrer(held if held != "" and held != "an" and p != "bossarena" else "brakk")   # Bossarena: held = Boss
	var art := p
	var karte := "paulland"
	match p:
		"brakktut":
			art = "brakk"
			BrakkTutorial.direkt = true
		"befehl24", "bossarena":
			art = "normal"   # die Rogue-Karte bringt ihr Regelpaket mit (wie startmenue._rogue_los)
			karte = Werte.ORDER24_KARTE_NAME
			BrakkBossarena.laeuft = p == "bossarena"
			if p == "bossarena":
				BossAblauf.waehle(held)
			Werte.setze_anfuehrer("brakk")
	spiel.set("naechster_start", art)
	if not Werte.karte_gross or Werte.karte_name != karte:
		# andere Karte: wie im Startmenü umstellen und neu laden (main startet dann über naechster_start)
		Werte.karte_name = karte
		Werte.setze_karte(true)
		Werte.speichere_einstellungen()
		Ladebild.lade(baum, art == "brakk")


static var _ansicht := ""


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_win = JavaScriptBridge.get_interface("window")
	_cb = JavaScriptBridge.create_callback(_js)
	_win.tdMess = _cb
	if _ansicht in ["hd", "neu", "klassisch"]:
		Werte.setze_grafik(_ansicht)   # nach main.lade_einstellungen; main baut die Ansicht im nächsten Bild um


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
		"halter":
			return "gehalten %d, vorwärmen offen: %s" % [ShaderHalter.anzahl(), str(ShaderHalter.laeuft())]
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
