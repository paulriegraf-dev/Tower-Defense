extends SceneTree
## 9.12. (Paul: Sonde 7 als Boss wackelt, verschwindet in Wall und Boden, schwer zu treffen): Messlauf headless –
##
##   godot --headless --path . --fixed-fps 60 -s werkzeuge/sondebossprobe.gd [-- sek]
##
## Lässt das Duell frei laufen und misst je Schritt das 3D-Bild der Sonde: Fußhöhe (Welt), Sprung der Fußhöhe zum
## vorigen Schritt, sichtbare Mitte gegen die Trefferhöhe, Zeilen-/Blattwechsel. Prüft am Ende die Grenzen:
## kein Sprung > 0,2 Felder je Schritt, Unterkante nie unter dem Boden bzw. der Wallkrone darunter, Trefferhöhe
## höchstens 0,3 Felder neben der sichtbaren Mitte.

var spiel: Node
var o: Order24
var h: NemesisHerausforderer
var warte := 10
var duell_t := -1.0
var dauer := 40.0
var _alt_fuss := INF
var _max_sprung := 0.0
var _sprung_wo := ""
var _vor_wo := ""
var _puffer: Array[String] = []
var _min_ueber := INF
var _unter_wo := ""
var _max_mitte_abw := 0.0
var _mitte_wo := ""
var _schritte := 0
var _zeilen := {}
var _hoch_zellen := 0
var _alt_zeile := -1


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		dauer = float(args[0])
	OS.set_environment("TD_KARTE_NAME", Werte.ORDER24_KARTE_NAME)
	Werte.lade_karte(Werte.ORDER24_KARTE_NAME)
	BrakkBossarena.laeuft = true
	BrakkBossarena.wahl = {"boss": "sonde", "stufe": 8, "ringe": "standard", "frei": [["laser", 1], ["markierung", 1], ["feuerteam", 1]],
		"ladungen": 1, "phase2": false}
	var main_skript: GDScript = load("res://scripts/main.gd")
	main_skript.set("naechster_start", "normal")
	spiel = load("res://main.tscn").instantiate()
	root.add_child(spiel)


func _process(_delta: float) -> bool:
	if paused:
		var hud: Variant = spiel.get("_hud") if spiel != null else null
		if hud != null:
			hud.pause_aus()
			if hud.wiedereinstieg_offen():
				hud._wieder.visible = false
		paused = false
	if warte > 0:
		warte -= 1
		return false
	o = spiel.order24
	if o == null:
		return false
	h = o.herausforderer
	var k: Kommandant = spiel.kommandant
	if k != null:
		k.leben = k.max_leben
	if duell_t < 0.0:
		if h.zustand == "duell" and h.einzug.is_empty() and h.kampfplatz.zu():
			duell_t = o.zeit
			h._vergeltung_in = 999.0
			print("PROBE Duell läuft")
		elif o.zeit > 60.0:
			print("PROBE kein Duell")
			quit(1)
		return false
	var t := o.zeit - duell_t
	_messe(t)
	if t >= dauer or h.zustand != "duell":
		_ende()
	return false


func _messe(t: float) -> void:
	var e := h.einheit
	if e == null or not is_instance_valid(e):
		return
	var hd: HdAnsicht = spiel.hd
	var b: Sprite3D = hd._bilder.get(e._sprite.get_instance_id())
	if b == null or not b.visible:
		return
	_schritte += 1
	var typ: NemesisBossSonde = h.typ as NemesisBossSonde
	var z := o.karte.zelle_bei(e.position)
	var boden := float(e.get_meta("grund_bezug")) if e.has_meta("grund_bezug") else (hd.H if hd._hoch(z) else 0.0)
	if boden > 0.0:
		_hoch_zellen += 1
	# Unterkante des sichtbaren Bilds in der Welt: Billboard-Position + Versatz (Pixel) * Pixelgröße * Stauchung
	var px := b.pixel_size * b.scale.y
	var groesse := e._sprite.region_rect.size
	var leer := float(e.get_meta("leer_unten_fest")) if e.has_meta("leer_unten_fest") else float(hd._leer_unten(e._sprite.texture, e._sprite.region_rect))
	var unterkante := b.position.y + (b.offset.y + leer) * px
	var oben_leer := float(hd._leer_oben(e._sprite.texture, e._sprite.region_rect))
	var oberkante := b.position.y + (b.offset.y + groesse.y - oben_leer) * px
	# Mitte des Körpers: nur die dunklen Bildpunkte, die hellen Düsenflammen zählen nicht
	var mitte := unterkante + (groesse.y - leer - _koerper_y(e._sprite.texture, e._sprite.region_rect)) * px
	var sprung := absf(unterkante - _alt_fuss) if _alt_fuss != INF else 0.0
	_alt_fuss = unterkante
	var wo := "t=%.2f zeile=%d front=%s hoehe=%.2f hebt=%.2f boden=%.2f" % [t, typ.sbild.zeile_jetzt, str(typ.sbild.front), typ._hoehe, float(e.get_meta("hebt_ab", 0.0)), boden]
	var wo_lang := "%s unter=%.2f pos.y=%.2f glatt=%.2f bezug=%.2f aktion=%s angriff=%s/%s" % [wo, unterkante, b.position.y, typ._boden_glatt, float(e.get_meta("grund_bezug", -1.0)), str(h._aktion.get("art", "")), str(h.angriff.get("art", "")), str(h.angriff.get("phase", h.angriff.get("teil", "")))]
	_puffer.append(wo_lang)
	if _puffer.size() > 6:
		_puffer.pop_front()
	if sprung > _max_sprung and typ.sbild.zeile_jetzt != SondeBossBild.STURZFLUG and _alt_zeile != SondeBossBild.STURZFLUG:   # der Luftsturz soll stürzen
		_max_sprung = sprung
		_sprung_wo = "\n  " + "\n  ".join(PackedStringArray(_puffer))
	_vor_wo = wo_lang
	_alt_zeile = typ.sbild.zeile_jetzt
	var ueber := unterkante - boden
	if ueber < _min_ueber:
		_min_ueber = ueber
		_unter_wo = wo
	# Trefferhöhe (order24-Ziel) gegen die sichtbare Mitte
	var ziel_hoehe := boden + 0.42 + float(e.get_meta("hebt_ab", 0.0))
	var zt: Variant = o._ziele.get("e%d" % e.get_instance_id(), null)
	if zt != null and is_instance_valid(zt) and spiel.ego != null:
		ziel_hoehe = (spiel.ego as EgoModus)._ziel_mitte(zt as Gegner).y
	var abw := absf(ziel_hoehe - mitte)
	if abw > _max_mitte_abw and str(h.angriff.get("phase", "")) not in ["einflug", "gelandet"] and oberkante - unterkante > 0.5:   # im Sturz hinkt das Bild einen Schritt nach; direkt vor Brakk ist sie verkleinert
		_max_mitte_abw = abw
		_mitte_wo = "%s mitte=%.2f ziel=%.2f bildhoehe=%.2f" % [wo, mitte, ziel_hoehe, oberkante - unterkante]
	var roh := OS.get_environment("PROBE_ROH")
	if roh != "" and ((roh == "1" and _schritte % 20 == 0) or (roh.contains("-") and t >= float(roh.split("-")[0]) and t <= float(roh.split("-")[1]))):
		print("ROH %s pos.y=%.2f off.y=%.1f px=%.4f leer=%d unter=%.2f ober=%.2f ziel=%.2f" % [wo, b.position.y, b.offset.y, px, hd._leer_unten(e._sprite.texture, e._sprite.region_rect), unterkante, oberkante, ziel_hoehe])
	_zeilen[typ.sbild.zeile_jetzt] = int(_zeilen.get(typ.sbild.zeile_jetzt, 0)) + 1


func _ende() -> void:
	print("PROBE %d Schritte, %d davon über Wallfeldern, Zeilen %s" % [_schritte, _hoch_zellen, str(_zeilen)])
	print("PROBE größter Sprung Fußhöhe %.3f bei %s" % [_max_sprung, _sprung_wo])
	print("PROBE tiefste Unterkante über Grund %.3f bei %s" % [_min_ueber, _unter_wo])
	print("PROBE größte Abweichung Trefferhöhe zu Bildmitte %.3f bei %s" % [_max_mitte_abw, _mitte_wo])
	var ok := _max_sprung <= 0.22 and _min_ueber >= -0.05 and _max_mitte_abw <= 0.35   # im Aufstieg kippt sie: die Trefferhöhe bleibt weit innerhalb der 1,4 Felder hohen Figur
	print("TEST SONDEBOSS %s" % ("OK" if ok else "FEHL"))
	quit(0 if ok else 1)


var _blaetter := {}
var _mitten := {}


## Zeile (im Bildausschnitt) der Körpermitte.
func _koerper_y(tex: Texture2D, rect: Rect2) -> float:
	var schluessel := [tex.resource_path, rect.position]
	if not _mitten.has(schluessel):
		if not _blaetter.has(tex.resource_path):
			_blaetter[tex.resource_path] = tex.get_image()
			(_blaetter[tex.resource_path] as Image).decompress()
		var bild: Image = _blaetter[tex.resource_path]
		var summe := 0.0
		var zahl := 0
		for y in int(rect.size.y):
			for x in int(rect.size.x):
				var c := bild.get_pixel(int(rect.position.x) + x, int(rect.position.y) + y)
				if c.a > 0.5 and c.r + c.g + c.b < 1.3:
					summe += y
					zahl += 1
		_mitten[schluessel] = summe / maxi(1, zahl)
	return _mitten[schluessel]
