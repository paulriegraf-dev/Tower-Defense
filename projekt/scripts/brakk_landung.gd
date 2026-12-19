class_name BrakkLandung
extends CanvasLayer
## Einstieg in den Brakk-Modus: eine kurze Sequenz mit festen Phasen, nachdem das Ladebild das Vorwärmen abgewartet hat
## (EinstiegBereit). Ablauf:
##  1. Blick von oben/außen auf den Landepunkt (Befehl 24: vorher ein Auftakt-Flug Myriaden-HQ → Technoclan-Lager →
##     Landepunkt, aus Kartenpunkten berechnet, mit drei kurzen Zeilen).
##  2. Vorankündigung am Boden: Ring, Staub, Summen.
##  3. Die Lichtsäule baut sich vom Himmel bis zum Boden auf.
##  4. Der Held setzt sich im Strahl aus Lichtpunkten zusammen (Silhouette → Figur).
##  5. Die Säule zieht sich zusammen, Druckwelle am Boden.
##  6. Die Kamera kreist seitlich weich in die gewählte Perspektive (Ego/Schulter), dann ist die Steuerung frei.
##     Ab UMSEHEN (70 %) dreht die Maus schon den Blick; Tasten, die man dann drückt, gelten bei Steuerung frei.
## Ab dem zweiten Mal überspringt [Leertaste]/[Enter] (oder Tippen) die Sequenz; ein fortgesetzter Lauf und der
## Heldenwechsel im Übungsgelände landen kurz (KURZ_FAKTOR). Nach dem Tod: `starten("beam")` – derselbe Strahl an der
## Basis aus den eigenen Augen, BEAM_SEK lang, ohne Kamera von außen.
## Jeder Held kommt etwas anders an (`_held_ankunft`): Brakk federt ein, Sonde 7 schwebt herab, beim Irrtürmer rollt
## der PliPlop aus dem Licht, Paul bringt seinen Koffer mit.
## Was auf die Landung wartet (Countdown, Verrat-Sequenz, Steuerung), wartet auf `laeuft()`.
## Solange Sonde 7 fragt (brakk_tutorial.gd), bleibt das Bild schwarz: erst die Antwort, dann die Landung.

const Stil := preload("res://scripts/ui/ui_stil.gd")

# Zeiten in Sekunden ab dem Ende des Auftakts (Befehl 24) bzw. ab dem Start
const SCHWARZ := 0.35                    # aus dem Schwarzen
const ANKUENDIGUNG := 0.35               # Ring, Staub, Summen am Landepunkt
const SAEULE := 1.15                     # die Säule kommt vom Himmel ...
const SAEULE_DAUER := 0.6                # ... und steht nach dieser Zeit am Boden
const FIGUR := 1.8                       # der Held setzt sich zusammen ...
const FIGUR_DAUER := 1.4                 # ... bis er ganz da ist
const ZUSAMMEN := 3.2                    # die Säule zieht sich zusammen
const DRUCK := 3.45                      # Druckwelle, Brakk federt ein
const KAMERA := 3.5                      # Fahrt in die Perspektive ...
const KAMERA_DAUER := 1.35               # ... so lange
const ENDE := 5.0                        # Steuerung frei
const KURZ_FAKTOR := 0.28                # fortgesetzter Lauf / Sequenz aus / Heldenwechsel: so viel der Zeit (1,4 s)
const BEAM_SEK := 1.1                    # Bergung nach dem Tod: die ganze Landung in dieser Zeit, aus den Augen
const UMSEHEN := 0.7                     # ab diesem Anteil der Landung dreht die Maus den Blick
const VORMERKEN_MAX := 4                 # so viele Tastendrücke werden bis zur freien Steuerung aufgehoben
const SEITE := 1.1                       # Blick von außen: so weit (Bogenmaß) seitlich vor dem Helden, nicht hinter ihm
const STOSS_WEG := 0.22                  # Kamerastoß beim Einschlag (Felder, mal „Kamerawackeln“)
const AUFTAKT := 6.0                     # Befehl 24: Flug über die Lage vor der Landung
const BILDER_VORLAUF := 3                # so viele Bilder bleibt es schwarz (die HD-Ansicht baut noch)
const UEBER_HOCH := 7.5                  # Blick von oben: Höhe über dem Landepunkt (Felder) ...
const UEBER_WEG := 8.0                   # ... und Abstand nach hinten
const FLUG_HOCH := 15.0                  # Auftakt-Flug: Höhe
const SAEULE_HOCH := 24.0                # Höhe der Lichtsäule
const SAEULE_RADIUS := 0.85
const RING_RADIUS := 1.6                 # Vorankündigung am Boden
const DRUCK_RADIUS := 5.0                # so weit läuft die Druckwelle
const MERKER := "user://brakk_landung.cfg"   # ab dem zweiten Mal überspringbar

## Lichtfarbe der Säule je Held
const FARBE := {"brakk": Color("7fe0ff"), "sonde7": Color("b46cff"), "irrtuermer": Color("7dffb0"), "paul": Color("ffd34d")}

static var _gesehen := -1                # -1 = noch nicht gelesen

var ego: EgoModus
var _t := -1.0                           # Sekunden seit dem Ende des Schwarzen (-1 = keine Landung)
var _bilder := 0
var _warte := 0.0                        # Echtzeit, die auf EinstiegBereit gewartet wurde
var _blink := false                      # Befehl 24, Ego-Fassung: keine Landung von außen, die Ankunft zeigt der Auftakt
var _auftakt := 0.0                      # Dauer des Auftakt-Flugs (0 = keiner)
var _tempo := 1.0
var _schritte := {}                      # einmalige Ereignisse (Name → true)
var _schwarz: ColorRect
var _schein: ColorRect
var _text: Control
var _zeile := ""
var _meldung: Array = []                 # Meldung des Spiels, die während der Sequenz zurückgehalten wird
var _art := ""                           # "" Einstieg, "wechsel" Heldenwechsel, "beam" Bergung nach dem Tod
var _vorgemerkt: Array[InputEvent] = []  # Tastendrücke ab UMSEHEN, gelten bei Steuerung frei
var _stoss := 0.0                        # Kamerastoß beim Einschlag, klingt ab
var _echt := 0.0                         # Echtzeit des letzten Bilds
var _held := "brakk"
var _koffer: Sprite3D = null             # Paul: der Koffer kommt mit
var _zeile_t := 0.0
var _farbe := Color("7fe0ff")
var _ziel := Vector3.ZERO                # Landepunkt (3D)
var _ueber := Transform3D.IDENTITY       # Blick von oben auf den Landepunkt
var _flug: Array = []                    # Auftakt: je Punkt [Kamera-Ort, Blickziel]
var _zeilen: Array = []                  # Auftakt: je Zeile [Anteil 0..1, Text]
var _saeule: MeshInstance3D = null
var _saeule_mat: ShaderMaterial = null
var _ring: MeshInstance3D = null
var _ring_mat: ShaderMaterial = null
var _druck: MeshInstance3D = null
var _druck_mat: ShaderMaterial = null
var _figur: Sprite3D = null
var _figur_mat: ShaderMaterial = null


func _init(e: EgoModus) -> void:
	ego = e


func _ready() -> void:
	layer = 29                           # über der Ego-Sicht und den Inseln, unter Sonde 7 (30) und dem Pausenmenü
	_schwarz = _flaeche(Color.BLACK)
	_schein = _flaeche(Color(EgoModus.LICHT.lightened(0.35), 0.0))
	_text = Control.new()
	_text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_text.set_anchors_preset(Control.PRESET_FULL_RECT)
	_text.draw.connect(_male_text)
	add_child(_text)
	visible = false


func _flaeche(farbe: Color) -> ColorRect:
	var c := ColorRect.new()
	c.color = farbe
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(c)
	return c


## `art`: "" Einstieg (Ladebild davor), "wechsel" Heldenwechsel im Übungsgelände (kurz), "beam" Bergung nach dem Tod.
func starten(art: String = "") -> void:
	if _t >= 0.0:
		_ende()                          # eine laufende Landung erst sauber beenden
	_art = art
	_t = 0.0
	_bilder = 0
	_warte = 0.0
	_stoss = 0.0
	_schritte.clear()
	_vorgemerkt.clear()
	visible = true
	_schwarz.color.a = 0.0 if art == "beam" else 1.0
	_schein.color.a = 0.0
	if art == "":
		EinstiegBereit.ego_da(ego)
	_held = "brakk"
	if ego.brakk.fortschritt != null:
		_held = str(ego.brakk.fortschritt.anfuehrer)
	_farbe = FARBE.get(_held, EgoModus.LICHT)
	_schein.color = Color(_farbe.lightened(0.35), 0.0)
	var o: Order24 = ego.spiel.order24
	if art == "" and o != null and o.arena == null and not o.schild_mitten.is_empty():
		var zum_hq := (o.schild_mitten[0] as Vector2) - ego.brakk.position   # wie in der Verrat-Sequenz: kein Ruck danach
		ego.gier = atan2(-zum_hq.x, -zum_hq.y)
	_tempo = 1.0 / KURZ_FAKTOR if (art == "wechsel" or _fortgesetzt() or not Werte.BRAKK_EINSTIEG_SEQUENZ) else 1.0
	if art == "beam":
		_tempo = ENDE / BEAM_SEK
		ego.brakk.unverwundbar = maxf(ego.brakk.unverwundbar, BEAM_SEK + 0.5)   # im Strahl nicht gleich wieder fallen
	_auftakt = AUFTAKT if (art == "" and o != null and o.arena == null and _tempo <= 1.0) else 0.0
	_blink = false
	if _auftakt > 0.0:
		o.auftakt.waehlen()
		_blink = o.auftakt.aus_augen
		if _blink:
			_auftakt = Befehl24Auftakt.BLINK_SEK


## Ein fortgesetzter Lauf (Zwischenstand) landet nur kurz und ohne Auftakt.
func _fortgesetzt() -> bool:
	var o: Order24 = ego.spiel.order24
	if o != null:
		return o.zeit > 1.0
	return int(ego.spiel.get("welle")) > 1


func laeuft() -> bool:
	return _t >= 0.0


## Anzeigen und Waffen der Ego-Sicht erst, wenn die Kamera fast in der Perspektive angekommen ist.
func verdeckt() -> bool:
	return _t >= 0.0 and _art != "beam" and _t - _auftakt < KAMERA + KAMERA_DAUER * 0.8


## Befehl 24: nach der Landung geht es als Szene von außen weiter (befehl24_auftakt.gd).
func _szene_folgt() -> bool:
	var o: Order24 = ego.spiel.order24
	return o != null and o.auftakt != null and o.auftakt.laeuft()


## Darf die Maus schon den Blick drehen? Gegen Ende der Fahrt (UMSEHEN) und bei der Bergung von Anfang an.
func umsehen() -> bool:
	if _t <= 0.0 or _ring == null or _szene_folgt():
		return false
	return _art == "beam" or _t - _auftakt >= ENDE * UMSEHEN


## Eingaben, solange die Steuerung noch gesperrt ist (von ego_modus._input): Tastendrücke ab UMSEHEN vormerken.
func vormerken(event: InputEvent) -> void:
	if not umsehen() or _vorgemerkt.size() >= VORMERKEN_MAX:
		return
	var key := event as InputEventKey
	var maus := event as InputEventMouseButton
	if (key != null and key.pressed and not key.echo and key.keycode != KEY_ESCAPE) or (maus != null and maus.pressed and
			maus.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]):
		_vorgemerkt.append(event.duplicate())


## Vorgemerkte Drücke nachreichen; ist die Taste schon wieder los, gleich mit Loslassen (keine hängende Taste).
func _nachreichen() -> void:
	for e: InputEvent in _vorgemerkt:
		Input.parse_input_event(e)
		var los := e.duplicate()
		if los is InputEventKey and not Input.is_physical_key_pressed((los as InputEventKey).physical_keycode) \
				and not Input.is_key_pressed((los as InputEventKey).keycode):
			(los as InputEventKey).pressed = false
			Input.parse_input_event(los)
		elif los is InputEventMouseButton and not Input.is_mouse_button_pressed((los as InputEventMouseButton).button_index):
			(los as InputEventMouseButton).pressed = false
			Input.parse_input_event(los)
	_vorgemerkt.clear()


## Ab dem zweiten Mal überspringbar.
static func gesehen() -> bool:
	if _gesehen < 0:
		var c := ConfigFile.new()
		_gesehen = 1 if c.load(MERKER) == OK and bool(c.get_value("landung", "gesehen", false)) else 0
	return _gesehen == 1


static func _merke_gesehen() -> void:
	_gesehen = 1
	var c := ConfigFile.new()
	c.set_value("landung", "gesehen", true)
	c.save(MERKER)


func _input(event: InputEvent) -> void:
	if _t < 0.0 or _art == "beam" or not gesehen() or _t >= _auftakt + DRUCK:
		return
	var los := false
	if event is InputEventKey and event.pressed and not event.echo:
		los = (event as InputEventKey).keycode in [KEY_SPACE, KEY_ENTER, KEY_KP_ENTER]
	elif event is InputEventScreenTouch and (event as InputEventScreenTouch).pressed:
		los = true
	if los:
		get_viewport().set_input_as_handled()
		_ueberspringen()


func _ueberspringen() -> void:
	_t = maxf(_t, _auftakt + DRUCK - 0.05)
	_tempo = 1.0 / KURZ_FAKTOR * 0.5     # der Rest (Druckwelle, Kamerafahrt) zügig
	_zeile = ""
	_schwarz.color.a = 0.0
	if _figur_mat != null:
		_figur_mat.set_shader_parameter("da", 1.0)


## Jedes Bild (Echtzeit), von der Ego-Sicht aus.
func weiter(echt: float) -> void:
	if _t < 0.0:
		_meldung_nachholen()
		return
	var tut: Variant = ego.spiel.tutorial
	if _art == "" and tut is BrakkTutorial and (tut as BrakkTutorial).braucht_maus():
		Ladebild.schwarz_weg()           # darunter liegt das eigene Schwarz
		return
	if _art == "wechsel" and _t == 0.0 and (ego.hilfe != null or (ego._terminal != null and ego._terminal.visible)):
		visible = false                  # Heldenwechsel aus Hilfe oder Lichtterminal: erst landen, wenn es zu ist
		return
	visible = true
	_bilder += 1
	if _bilder <= BILDER_VORLAUF and _art != "beam":
		return
	if _art != "beam" and _t == 0.0 and not EinstiegBereit.bereit() and _warte < EinstiegBereit.MAX_SEK:
		_warte += echt                   # das Ladebild steht, bis alles vorgewärmt ist
		return
	if _t == 0.0:
		_einrichten()
	Ladebild.schwarz_weg()
	_meldung_halten()
	_t += echt * _tempo
	_echt = echt
	_stoss = maxf(0.0, _stoss - echt * 2.5)
	if _art != "beam":
		_schwarz.color.a = 1.0 - clampf(_t / SCHWARZ, 0.0, 1.0)
	if _blink:
		if _t >= _auftakt:
			_ende()
		return
	_auftakt_zeilen(echt)
	var t := _t - _auftakt               # Zeit der Landung selbst
	# Ton im Takt: Summen (Ankündigung) → Strahl → Einschlag → Nachhall
	if _einmal("ring", t >= ANKUENDIGUNG):
		Ton.spiele(ego.spiel, "ladestrahl_laden", -6.0 if _art == "" else -10.0)
		for i in 2:
			Befehl24Objekte.funken(ego.hd, _ziel, STAUB, 1.5 + i)
	if _einmal("saeule", t >= SAEULE):
		Ton.spiele(ego.spiel, Befehl24Objekte.beam_klang())
	if _einmal("figur", t >= FIGUR):
		for i in 3:
			Befehl24Objekte.funken(ego.hd, _ziel, _farbe if i % 2 == 0 else Color.WHITE, 3.0 + i)
	if _einmal("druck", t >= DRUCK):
		_einschlag()
	if _einmal("nachhall", t >= DRUCK + 0.3 * _tempo):
		Ton.spiele(ego.spiel, "hit-thud", -12.0 if _held == "sonde7" else -7.0)
	_held_ankunft(t, echt)
	_effekte(t)
	# Schein beim Ankommen der Säule und bei der Druckwelle
	var schein := maxf(_glocke(t, SAEULE + SAEULE_DAUER, 0.35), _glocke(t, DRUCK, 0.4))
	_schein.color.a = 0.45 * schein
	_text.queue_redraw()
	if t >= ENDE:
		_ende()


func _einmal(name: String, wann: bool) -> bool:
	if not wann or _schritte.has(name):
		return false
	_schritte[name] = true
	return true


## Meldungen (Steuerungshilfe, Start von Befehl 24) erst nach der Landung, sonst liegen sie über dem Bild.
func _meldung_halten() -> void:
	var m := str(ego.spiel.get("_meldung"))
	if m != "":
		_meldung = [m, float(ego.spiel.get("_meldung_zeit")), str(ego.spiel.get("_meldung_art"))]
		ego.spiel.set("_meldung", "")


## Nach der Landung: die zurückgehaltene Meldung erst, wenn keine andere mehr steht und Befehl 24 nicht gerade seine
## Verrat-Sequenz zeigt – so kommen Steuerungshilfe und Lage nacheinander statt übereinander.
func _meldung_nachholen() -> void:
	if _meldung.is_empty():
		return
	var o: Order24 = ego.spiel.order24
	if o != null and not o.laeuft and o.arena == null and not o.vorbei:
		return
	if str(ego.spiel.get("_meldung")) != "" and float(ego.spiel.get("_meldung_zeit")) > 0.0:
		return
	ego.spiel.melde(str(_meldung[0]), maxf(6.0, float(_meldung[1])), str(_meldung[2]))
	_meldung = []


func _ende() -> void:
	_t = -1.0
	visible = false
	_meldung_nachholen()
	if not gesehen() and _art == "":
		_merke_gesehen()
	if _held == "irrtuermer":
		_pliplop_frei()
	for n: Node in [_saeule, _ring, _druck, _figur, _koffer]:
		if n != null and is_instance_valid(n):
			n.queue_free()
	_saeule = null
	_ring = null
	_druck = null
	_figur = null
	_koffer = null
	_nachreichen()


# ------------------------------------------------------------------ Einschlag und Ankunft je Held

const STAUB := Color(0.75, 0.68, 0.55)


## Druckwelle: Staub, Ton, Kamerastoß (von außen hier, in der Perspektive über die Ego-Sicht; beides nach „Kamerawackeln“).
func _einschlag() -> void:
	var sanft := _held == "sonde7"     # Sonde 7 setzt schwebend auf
	Ton.spiele(ego.spiel, "hit-boom", -9.0 if sanft else -4.0)
	Befehl24Objekte.funken(ego.hd, _ziel, _farbe, 6.0)
	for i in 2:
		Befehl24Objekte.funken(ego.hd, _ziel, STAUB, 4.0 + 2.0 * i)
	_stoss = 0.5 if sanft else 1.0
	ego._delle = 0.5 if sanft else 1.0
	ego._trauma = minf(1.0, ego._trauma + (0.2 if sanft else 0.35))
	ego._rueckstoss[0] = 0.9
	ego._rueckstoss[1] = 0.9
	if _held == "irrtuermer":
		_pliplop_frei()
		Ton.spiele(ego.spiel, "pliplop_rollen", -6.0)


## Kleine eigene Ankunft je Held, mit den vorhandenen Bildern (Figur und Koffer folgen in `_effekte`).
func _held_ankunft(t: float, _echt: float) -> void:
	if _held == "irrtuermer" and t < DRUCK:
		var pp := _pliplop()
		if pp != null:                   # der PliPlop wartet unsichtbar im Licht und rollt beim Einschlag heraus
			pp.position = ego._fuss2d()
			pp.visible = false


func _pliplop() -> PliPlop:
	var kit: Variant = ego.kit
	if kit is EgoIrrtuermer and is_instance_valid((kit as EgoIrrtuermer).pp):
		return (kit as EgoIrrtuermer).pp
	return null


func _pliplop_frei() -> void:
	var pp := _pliplop()
	if pp != null:
		pp.visible = true


## Höhe der Figur über dem Boden (Felder): Sonde 7 schwebt herab, die anderen stehen.
func _figur_hoehe(t: float) -> float:
	if _held != "sonde7":
		return 0.0
	var ab := clampf((t - FIGUR) / (DRUCK - FIGUR), 0.0, 1.0)
	return 1.3 * (1.0 - _glatt(ab)) + 0.08 * sin(t * 5.0) * (1.0 - ab)


## Stauchung beim Einschlag (1 = keine): Brakk und Paul federn ein, Irrtürmer etwas, Sonde 7 kaum.
func _figur_stauchung(t: float) -> float:
	var tief := {"brakk": 0.22, "paul": 0.16, "irrtuermer": 0.12}.get(_held, 0.04) as float
	var d := (t - DRUCK) / 0.35
	if d < 0.0 or d > 1.0:
		return 1.0
	return 1.0 - tief * sin(d * PI) * (1.0 - d * 0.5)


## Paul: zuerst fällt sein Koffer durch den Strahl und landet neben dem Landepunkt; Paul setzt sich daneben zusammen
## und hat ihn beim Einschlag in der Hand (die Figur trägt ihn schon).
func _koffer_bauen() -> void:
	const PFAD := "res://assets/neu/anfuehrer/paul_koffer/zu.png"
	if _held != "paul" or not ResourceLoader.exists(PFAD):
		return
	_koffer = Sprite3D.new()
	_koffer.texture = load(PFAD)
	_koffer.pixel_size = 0.0065
	_koffer.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	_koffer.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	_koffer.shaded = false
	_koffer.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	_koffer.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_koffer.visible = false
	ego.hd.add_child(_koffer)


func _koffer_weiter(t: float) -> void:
	if _koffer == null:
		return
	const FALL_AB := SAEULE + 0.3
	const UNTEN := FIGUR + 0.2
	var seite := _ueber.basis.x * 0.45   # rechts neben Paul, vom Blick von außen gesehen
	var fall := clampf((t - FALL_AB) / (UNTEN - FALL_AB), 0.0, 1.0)
	var hoch := 2.6 * (1.0 - fall * fall)
	var aufprall := clampf((t - UNTEN) / 0.25, 0.0, 1.0)
	hoch += 0.1 * sin(aufprall * PI) * (1.0 - aufprall)   # ein kleiner Hüpfer
	_koffer.position = _ziel + seite + Vector3(0, 0.15 + hoch, 0)
	_koffer.visible = t >= FALL_AB and t < DRUCK
	if _einmal("koffer", t >= UNTEN):
		Ton.spiele(ego.spiel, "paul_koffer_landet", -4.0)
		Befehl24Objekte.funken(ego.hd, _koffer.position - Vector3(0, 0.15, 0), STAUB, 1.0)


# ------------------------------------------------------------------ Aufbau

## Steht der Held ganz da (die Figur der Landung ist schon weg)?
func figur_fertig() -> bool:
	return _ring != null and (_figur == null or not _figur.visible) and _t - _auftakt >= KAMERA


func _einrichten() -> void:
	if _auftakt > 0.0:
		(ego.spiel.order24 as Order24).auftakt.aufstellen()   # Landepunkt vor dem Appellplatz, die Drei stehen schon
	if _blink:
		return
	_ziel = ego._fuss3d()
	var vorn := ego._vorne()
	# seitlich vor dem Helden statt hinter ihm: man sieht ihn ankommen, die Basis steht im Hintergrund, und die Fahrt
	# in die Perspektive kreist um ihn herum statt durch das HQ hinter ihm
	# auf der Seite, auf der das eigene HQ nicht steht (es steht oft direkt neben dem Startfeld)
	var hq := ego._zu3d(ego.karte.mitte(ego.karte.basis), 0.0) - _ziel
	hq.y = 0.0
	var seite := SEITE if vorn.rotated(Vector3.UP, SEITE).dot(hq) <= vorn.rotated(Vector3.UP, -SEITE).dot(hq) else -SEITE
	var weg := vorn.rotated(Vector3.UP, seite) * UEBER_WEG
	var auge := _in_halle(_ziel + weg + Vector3(0, UEBER_HOCH, 0))
	_ueber = Transform3D.IDENTITY.translated(auge).looking_at(_ziel + Vector3(0, 0.8, 0), Vector3.UP)
	if _auftakt > 0.0:
		_auftakt_planen()
	_ring_mat = _material(RING_SHADER)
	_ring = _scheibe(_ring_mat, RING_RADIUS * 2.0)
	_druck_mat = _material(RING_SHADER)
	_druck = _scheibe(_druck_mat, 1.0)
	_saeule_mat = _material(SAEULE_SHADER)
	_saeule_mat.set_shader_parameter("farbe2", Order24.TECHNO_FARBE if _farbe == EgoModus.LICHT else Color.WHITE)
	var zyl := CylinderMesh.new()
	zyl.top_radius = SAEULE_RADIUS
	zyl.bottom_radius = SAEULE_RADIUS
	var hoch := SAEULE_HOCH
	var halle := _halle()
	if halle != null:   # Übungshalle: die Säule kommt durch eine Deckenluke
		hoch = BrakkHangar.DECKE_HOEHE - _ziel.y
		halle.deckenluke(Vector2(_ziel.x, _ziel.z), _farbe)
	zyl.height = hoch
	zyl.radial_segments = 24
	zyl.rings = 0
	zyl.cap_top = false
	zyl.cap_bottom = false
	_saeule = MeshInstance3D.new()
	_saeule.mesh = zyl
	_saeule.material_override = _saeule_mat
	_saeule.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ego.hd.add_child(_saeule)
	_saeule.position = _ziel + Vector3(0, hoch / 2.0, 0)
	if _art != "beam" or ego.schulter_an():
		_figur_bauen()                   # in den eigenen Augen (Bergung) sieht man sich nicht selbst
	_koffer_bauen()


## Übungshalle (brakk_tutorial.gd), sonst null.
func _halle() -> BrakkHangar:
	var tut: Variant = ego.spiel.tutorial
	return (tut as BrakkTutorial).halle() if tut is BrakkTutorial else null


## In der Übungshalle bleibt die Kamera innen: unter der Decke und vor den Wänden.
func _in_halle(ort: Vector3) -> Vector3:
	if _halle() == null:
		return ort
	const RAND_INNEN := 0.6
	return Vector3(clampf(ort.x, RAND_INNEN, float(Werte.SPALTEN) - RAND_INNEN),
		minf(ort.y, BrakkHangar.DECKE_HOEHE - 1.0),
		clampf(ort.z, RAND_INNEN, float(Werte.ZEILEN) - RAND_INNEN))


func _material(code: String) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = _shader(code)
	m.set_shader_parameter("farbe", _farbe)
	return m


static var _shader_cache := {}

static func _shader(code: String) -> Shader:
	if not _shader_cache.has(code):
		var s := ShaderHalter.shader(code)
		_shader_cache[code] = s
	return _shader_cache[code]


func _scheibe(mat: ShaderMaterial, groesse: float) -> MeshInstance3D:
	var q := QuadMesh.new()
	q.size = Vector2(groesse, groesse)
	q.orientation = PlaneMesh.FACE_Y
	var m := MeshInstance3D.new()
	m.mesh = q
	m.material_override = mat
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ego.hd.add_child(m)
	m.position = _ziel + Vector3(0, 0.03, 0)
	return m


## Bild des Helden (Schulter-Figur, sonst sein HD-Bild) als eigene Figur, die sich im Strahl zusammensetzt.
func _figur_bauen() -> void:
	var quelle: Sprite3D = null
	if ego.schulter_an() and ego.schulter._bild != null and not _szene_folgt():
		quelle = ego.schulter._bild
	elif ego.brakk._sprite != null:
		quelle = ego.hd._bilder.get(ego.brakk._sprite.get_instance_id())
	if quelle == null or quelle.texture == null:
		return
	_figur = quelle.duplicate(0) as Sprite3D
	_figur.visible = true
	_figur_mat = _material(FIGUR_SHADER)
	_eigenes_bild = false
	var blatt: Dictionary = {"sonde7": Werte.FIGUR_SONDE7, "irrtuermer": Werte.FIGUR_IRRTUERMER}.get(_held, {})
	if not ego.schulter_an() and not blatt.is_empty() and ResourceLoader.exists(str(blatt["blatt"])):
		# In der Ego-Sicht trägt die Figur im Spiel Brakks Bild – für die Landung das eigene Blatt (Stehen, Bild 1)
		var zelle := float(blatt["zelle"])
		var hoch := quelle.region_rect.size.y if quelle.region_enabled else float(quelle.texture.get_height()) / float(quelle.vframes)
		_figur.texture = load(str(blatt["blatt"]))
		_figur.hframes = 1
		_figur.vframes = 1
		_figur.frame = 0
		_figur.region_enabled = true
		_figur.region_rect = Rect2(0, 0, zelle, zelle)
		_figur.pixel_size = quelle.pixel_size * hoch / zelle * 1.1
		_eigenes_bild = true
	_figur_mat.set_shader_parameter("bild", _figur.texture)
	_figur_mat.set_shader_parameter("da", 0.0)
	_figur.material_override = _figur_mat
	ego.hd.add_child(_figur)
	_figur.global_transform = quelle.global_transform
	_quelle = quelle


var _quelle: Sprite3D = null
var _eigenes_bild := false               # Figur aus dem Blatt des Helden statt aus dem Spielbild


# ------------------------------------------------------------------ Befehl 24: Auftakt

## Flug aus Kartenpunkten: Myriaden-HQ (Westen) → Mitte der Technoclan-Fabriken → Blick von oben auf den Landepunkt.
func _auftakt_planen() -> void:
	var o: Order24 = ego.spiel.order24
	var karte: Karte = ego.karte
	var myr := ego._zu3d(karte.mitte(Werte.ANGRIFFS_ZELLE), 0.0)
	var lager := Vector2.ZERO
	var n := 0
	for z: Vector2i in o.fabrik_hp:
		lager += karte.mitte(z)
		n += 1
	var mitte := ego._zu3d(lager / float(n), 0.0) if n > 0 else myr.lerp(_ziel, 0.5)
	var richtung := (_ziel - myr)
	richtung.y = 0.0
	richtung = richtung.normalized() if richtung.length() > 0.01 else Vector3.RIGHT
	_flug = [
		[myr - richtung * 6.0 + Vector3(0, FLUG_HOCH * 0.7, 0), myr],
		[mitte - richtung * 7.0 + Vector3(0, FLUG_HOCH, 0), mitte],
		[_ueber.origin, _ziel + Vector3(0, 0.8, 0)],
	]
	_zeilen = [   # eine Zeile während der ganzen Szene; Lage und Steuerung folgen nach der Landung
		[0.12, tr("Einsatzort: das Technoclan-HQ – die Ruine im Westen ist deine Zuflucht.")],
	]


func _auftakt_zeilen(echt: float) -> void:
	if _auftakt <= 0.0 or _t >= _auftakt:
		if _zeile != "" and _t >= _auftakt + 0.6:
			_zeile = ""
		return
	var a := _t / _auftakt
	var jetzt := ""
	for z: Array in _zeilen:
		if a >= float(z[0]):
			jetzt = str(z[1])
	if jetzt != _zeile:
		_zeile = jetzt
		_zeile_t = 0.0
	_zeile_t += echt


func _male_text() -> void:
	if _zeile == "":
		return
	var g := _text.size
	var sichtbar := mini(_zeile.length(), int(_zeile_t * 60.0))   # tippt schnell
	var s := _zeile.substr(0, sichtbar)
	var mitte := Vector2(g.x / 2.0, g.y * 0.82)
	Stil.schreibe_mittig(_text, mitte + Vector2(2, 2), s, 26, Color(0, 0, 0, 0.7))
	Stil.schreibe_mittig(_text, mitte, s, 26, Stil.HOLO_TEXT)


# ------------------------------------------------------------------ Kamera und Effekte

## Nach ego._kamera(): die Kamera der Sequenz (von außen, am Ende weich in die Perspektive).
func kamera(k: Camera3D) -> void:
	if _t <= 0.0 or _ring == null or _art == "beam":
		return                           # Bergung: die Ego-Sicht bleibt in den Augen (Stoß über ego._trauma)
	var ziel_t := k.global_transform    # die Perspektive des Spiels (Ego/Schulter), schon gesetzt
	var t := _t - _auftakt
	var aussen := _ueber
	if _auftakt > 0.0 and _t < _auftakt:
		aussen = _flug_bei(_t / _auftakt)
	else:
		# leicht kreisen, damit das Bild lebt
		var dreh := Basis(Vector3.UP, 0.05 * maxf(0.0, t))
		var ort := _in_halle(_ziel + dreh * (_ueber.origin - _ziel))
		aussen = Transform3D.IDENTITY.translated(ort).looking_at(_ziel + Vector3(0, 0.8 + 0.3 * _glatt(t / KAMERA), 0), Vector3.UP)
	var e := _glatt(clampf((t - KAMERA) / KAMERA_DAUER, 0.0, 1.0))
	k.global_transform = _bogen(aussen, ziel_t, e) if e > 0.0 else aussen
	if _stoss > 0.0 and e < 1.0:   # Kamerastoß beim Einschlag, auch im Blick von außen
		var w := _stoss * _stoss * EgoLebendig.wackeln() * STOSS_WEG * (1.0 - e)
		var z := Time.get_ticks_msec() * 0.001
		k.global_position += Vector3(sin(z * 61.0), sin(z * 47.0 + 1.3) * 1.4, sin(z * 53.0 + 2.1)) * w
	if _halle() != null:   # Übungshalle: auch auf der Fahrt nie hinter Wand oder Decke
		var o := k.global_position
		k.global_position = Vector3(clampf(o.x, 0.05, float(Werte.SPALTEN) - 0.05), minf(o.y, BrakkHangar.DECKE_HOEHE - 0.25),
			clampf(o.z, 0.05, float(Werte.ZEILEN) - 0.05))
	k.fov = lerpf(55.0, k.fov, e)


## Fahrt in die Perspektive als Bogen um den Landepunkt: Winkel, Abstand und Höhe werden getrennt überblendet, so
## schneidet die Kamera keine Gebäude zwischen Außenblick und Held (vorher fuhr sie gerade durch das HQ).
func _bogen(von: Transform3D, nach: Transform3D, e: float) -> Transform3D:
	var a := von.origin - _ziel
	var b := nach.origin - _ziel
	var w0 := atan2(a.x, a.z)
	# Ego: von vorn-seitlich direkt in die Augen (der Winkel bleibt, hinter dem Helden steht oft das HQ);
	# Schulter: auf der Seite herum hinter den Helden
	var w1 := atan2(b.x, b.z) if Vector2(b.x, b.z).length() > 0.3 else w0
	var r := lerpf(Vector2(a.x, a.z).length(), Vector2(b.x, b.z).length(), 1.0 - pow(1.0 - e, 1.6))
	var w := lerp_angle(w0, w1, _glatt(minf(e / 0.8, 1.0)))
	var h := lerpf(a.y, b.y, e)
	var ort := _ziel + Vector3(sin(w) * r, h, cos(w) * r)
	var blick := (_ziel + Vector3(0, 0.8, 0)).lerp(nach.origin - nach.basis.z * 8.0, _glatt(e))
	var tr_ := Transform3D.IDENTITY.translated(ort)
	if (blick - ort).length() > 0.05:
		tr_ = tr_.looking_at(blick, Vector3.UP)
	return tr_.interpolate_with(nach, _glatt(clampf((e - 0.7) / 0.3, 0.0, 1.0)))


func _flug_bei(a: float) -> Transform3D:
	var stueck := _glatt(a) * float(_flug.size() - 1)   # ein Zug: sanft an, sanft aus, kein Halt an den Punkten dazwischen
	var i := mini(int(stueck), _flug.size() - 2)
	var f := stueck - float(i)
	var vor := maxi(i - 1, 0)
	var nach := mini(i + 2, _flug.size() - 1)
	var ort: Vector3 = (_flug[i][0] as Vector3).cubic_interpolate(_flug[i + 1][0], _flug[vor][0], _flug[nach][0], f)
	var blick: Vector3 = (_flug[i][1] as Vector3).cubic_interpolate(_flug[i + 1][1], _flug[vor][1], _flug[nach][1], f)
	return Transform3D.IDENTITY.translated(ort).looking_at(blick, Vector3.UP)


func _effekte(t: float) -> void:
	if _ring != null:
		var an := clampf((t - ANKUENDIGUNG) / 0.4, 0.0, 1.0) * (1.0 - clampf((t - DRUCK) / 0.3, 0.0, 1.0))
		_ring_mat.set_shader_parameter("staerke", an)
		_ring_mat.set_shader_parameter("lauf", t)
		_ring_mat.set_shader_parameter("breite", 0.18)
	if _druck != null:
		var d := clampf((t - DRUCK) / 0.7, 0.0, 1.0)
		var r := lerpf(0.5, DRUCK_RADIUS, 1.0 - pow(1.0 - d, 3.0))
		_druck.scale = Vector3(r * 2.0, 1.0, r * 2.0)
		_druck_mat.set_shader_parameter("staerke", (1.0 - d) if t >= DRUCK else 0.0)
		_druck_mat.set_shader_parameter("breite", 0.08)
		_druck_mat.set_shader_parameter("lauf", t)
	if _saeule != null:
		var runter := clampf((t - SAEULE) / SAEULE_DAUER, 0.0, 1.0)
		var eng := clampf((t - ZUSAMMEN) / (DRUCK - ZUSAMMEN), 0.0, 1.0)
		_saeule.scale = Vector3(1.0 - 0.9 * eng, 1.0, 1.0 - 0.9 * eng)
		_saeule_mat.set_shader_parameter("lauf", t)
		_saeule_mat.set_shader_parameter("unten", 1.0 - runter * runter)
		_saeule_mat.set_shader_parameter("staerke", clampf((t - SAEULE) / 0.15, 0.0, 1.0) * (1.0 - clampf((t - DRUCK) / 0.25, 0.0, 1.0)))
	_koffer_weiter(t)
	if _figur != null:
		var da := clampf((t - FIGUR) / FIGUR_DAUER, 0.0, 1.0)
		_figur_mat.set_shader_parameter("da", da)
		_figur_mat.set_shader_parameter("lauf", t)
		_figur.visible = t >= FIGUR - 0.1 and t < KAMERA + KAMERA_DAUER * 0.6
		if _quelle != null and is_instance_valid(_quelle):
			_figur.global_transform = _quelle.global_transform
			var stauch := _figur_stauchung(t)
			_figur.global_transform.basis = _figur.global_transform.basis.scaled_local(Vector3(2.0 - stauch, stauch, 1.0))
			_figur.global_position += Vector3(0, _figur_hoehe(t), 0)
			if _eigenes_bild:
				pass
			elif _figur.texture != _quelle.texture:
				_figur.texture = _quelle.texture
				_figur_mat.set_shader_parameter("bild", _quelle.texture)
			if not _eigenes_bild:
				_figur.region_rect = _quelle.region_rect
				_figur.flip_h = _quelle.flip_h
				if _quelle.hframes == _figur.hframes and _quelle.vframes == _figur.vframes:
					_figur.frame = _quelle.frame
	if ego.schulter != null and t < KAMERA + KAMERA_DAUER * 0.6:
		ego.schulter.verbergen(maxf(0.05, _echt * 1.5))   # die Figur der Schulter-Sicht übernimmt erst am Ende


static func _glatt(x: float) -> float:
	x = clampf(x, 0.0, 1.0)
	return x * x * (3.0 - 2.0 * x)


static func _glocke(t: float, mitte: float, breite: float) -> float:
	var d := absf(t - mitte) / breite
	return clampf(1.0 - d, 0.0, 1.0) ** 2


# ------------------------------------------------------------------ Shader

## Die Säule: grobe Lichtstreifen laufen von oben herab; `unten` (1 = noch oben, 0 = am Boden) schneidet sie ab.
const SAEULE_SHADER := """
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, fog_disabled, shadows_disabled;
uniform vec4 farbe : source_color = vec4(1.0);
uniform vec4 farbe2 : source_color = vec4(1.0);
uniform float lauf = 0.0;
uniform float staerke = 0.0;
uniform float unten = 1.0;
float zufall(float x) {
	return fract(sin(x * 91.17) * 43758.5453);
}
void fragment() {
	float spalte = floor(UV.x * 160.0);
	float y = UV.y;   // 0 oben, 1 unten
	if (y > 1.0 - unten) {
		discard;
	}
	float tempo = 1.2 + 2.0 * zufall(spalte);
	float lang = 18.0 + 40.0 * zufall(spalte + 2.0);
	float zeile = floor((y - lauf * tempo * 0.25) * lang);
	float an = step(0.55, zufall(zeile * 7.0 + spalte * 3.0));
	float kante = smoothstep(0.0, 0.04, (1.0 - unten) - y);   // die Spitze unten leuchtet hell
	vec3 c = mix(farbe2.rgb, farbe.rgb, step(0.4, zufall(spalte + 4.0)));
	float kern = 0.25 + 0.75 * an * (0.35 + 0.65 * zufall(spalte + 8.0));
	ALBEDO = c * kern * staerke * (0.6 + 0.4 * (1.0 - kante) * 3.0);
}
"""

## Ring am Boden (Vorankündigung und Druckwelle): ein heller Rand, der pulst, darin Abtastlinien.
const RING_SHADER := """
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, fog_disabled, shadows_disabled;
uniform vec4 farbe : source_color = vec4(1.0);
uniform float staerke = 0.0;
uniform float lauf = 0.0;
uniform float breite = 0.15;
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	if (r > 1.0) {
		discard;
	}
	float rand = smoothstep(1.0 - breite, 1.0 - breite * 0.4, r) * (1.0 - smoothstep(0.97, 1.0, r));
	float innen = (1.0 - r) * 0.25 * (0.5 + 0.5 * sin(r * 40.0 - lauf * 12.0));
	float puls = 0.75 + 0.25 * sin(lauf * 9.0);
	ALBEDO = farbe.rgb * (rand * 1.6 + innen) * puls * staerke;
}
"""

## Der Held im Strahl: Bildpunkte erscheinen zufällig und von unten nach oben, an der Grenze glühen sie in der
## Lichtfarbe; vorher steht nur eine flackernde Silhouette. Billboard wie die Figuren der HD-Ansicht.
const FIGUR_SHADER := """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_opaque, fog_disabled, shadows_disabled;
uniform sampler2D bild : source_color, filter_nearest;
uniform vec4 farbe : source_color = vec4(1.0);
uniform float da = 0.0;
uniform float lauf = 0.0;
float zufall(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}
void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0] * length(MODEL_MATRIX[0].xyz),
		INV_VIEW_MATRIX[1] * length(MODEL_MATRIX[1].xyz), INV_VIEW_MATRIX[2] * length(MODEL_MATRIX[2].xyz), MODEL_MATRIX[3]);
}
void fragment() {
	vec4 t = texture(bild, UV);
	if (t.a < 0.5) {
		discard;
	}
	vec2 punkt = floor(UV * vec2(textureSize(bild, 0)));
	float schwelle = 0.55 * zufall(punkt) + 0.45 * (1.0 - UV.y);   // unten zuerst (UV.y 1 = unten)
	float wert = da * 1.25 - 0.1;
	float sichtbar = step(schwelle, wert);
	float glut = step(schwelle, wert + 0.12) * (1.0 - sichtbar);
	float flacker = 0.55 + 0.45 * step(0.5, fract(lauf * 11.0 + zufall(punkt) * 3.0));
	vec3 farbig = t.rgb * COLOR.rgb;
	vec3 silhouette = farbe.rgb * 0.9 * flacker;
	vec3 c = mix(silhouette, farbig, sichtbar);
	c = mix(c, vec3(1.0), glut * 0.85);
	float alpha = max(sichtbar, max(glut, 0.55 * flacker * step(0.001, da)));
	if (alpha < 0.5) {
		discard;
	}
	ALBEDO = c;
}
"""
