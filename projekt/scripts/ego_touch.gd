class_name EgoTouch
extends Node
## Brakk-Mode am Handy (18.11.): Steuerung wie in Mobil-Shootern und MOBAs – ohne Maus und Tastatur.
##   Links: schwebender Stick (erscheint, wo der Daumen aufsetzt) – laufen.
##   Rechts: Wischen auf freier Fläche dreht den Blick.
##   Brakk schießt selbst, sobald das Fadenkreuz auf einem Gegner liegt (EgoModus._auto_zielen) – zielen musst du; kein Überhitzen.
##   Knöpfe rechts (Variante B, jeder Held): ein großer Knopf, Sprung, Ausweichen und der goldene Kontextknopf stehen fest;
##   alles andere erscheint nur, wenn es bereit ist. Sonde 7, Irrtürmer und Paul: KIT_KNOEPFE, die Knöpfe drücken die
##   Tasten ihrer Belegung (EgoModus._aktion), Halten zählt als gehaltene Taste (gehalten()).
##   Fähigkeiten mit Ziel: kurz tippen = dort auslösen, wohin das Fadenkreuz zeigt;
##   halten und ziehen = zielen mit Vorschau am Ziel, loslassen = auslösen, auf „✕“ ziehen = abbrechen. (Paul: kein Sprung am Handy.)
## Gezeichnet wird im Bild der Ego-Sicht (EgoModus._bild, 1280×720), Eingaben kommen hier in _input an.

const Stil := preload("res://scripts/ui/ui_stil.gd")
const LICHT := Color("7fe0ff")
const ROT := Color("ff5a6e")
const BLICK := 0.0055          # Bogenmaß je Bildpunkt Wischen
const BLICK_FEIN := 0.6        # beim Zielen mit einem Knopf etwas feiner
const ZIELBREMSE := 0.55       # Fadenkreuz auf einem Gegner: so viel langsamer dreht der Blick
const STICK_ZONE_X := 520.0    # links davon (und unterhalb STICK_ZONE_Y) setzt der Daumen den Stick
const STICK_ZONE_Y := 180.0
const STICK_R := 90.0
const STICK_RUHE := Vector2(170, 560)
const ZIEH_AB := 14.0          # ab so viel Bewegung wird aus Tippen Zielen
const ABBRUCH := Vector2(880, 170)
const ABBRUCH_R := 46.0

## Knöpfe: id, Mitte, Radius, Glyphe (aus EgoModus.GLYPHEN, "" = eigenes Zeichen), Beschriftung
const KNOEPFE := [
	["lanze", Vector2(1150, 480), 62.0, "lanze", "Strahl"],
	["tumble", Vector2(1010, 560), 42.0, "tumble", "Rolle"],
	["treppe", Vector2(1052, 330), 42.0, "treppe", "Treppe"],
	["anker", Vector2(1110, 320), 42.0, "anker", "Anker"],
	["saeule", Vector2(1215, 330), 42.0, "saeule", "Säule"],
	["zeitlupe", Vector2(900, 290), 42.0, "zeitlupe", "Zeitlupe"],
	["ulti", Vector2(1000, 360), 42.0, "ulti", "Klon"],
	["ring", Vector2(1092, 222), 32.0, "", "Ring"],
	["feld", Vector2(1010, 220), 40.0, "", "Feld"],
	["aktion", Vector2(820, 560), 48.0, "", ""],
	["sprung", Vector2(905, 455), 42.0, "", "Sprung"],   # Sprung, zweimal = Doppelsprung, vom Wall = Absprung
	["weg", Vector2(688, 524), 40.0, "", "Weglegen"],   # Bauwerk weglegen / Ringfeld abbrechen
	["bauliste", Vector2(60, 140), 34.0, "", "Bauen"],
]

## Variante B für Sonde 7, Irrtürmer und Paul: id, Mitte, Radius, Taste der Belegung (Werte.ANFUEHRER_EGO), Art.
## Art: "fest" steht immer, "bereit" nur wenn bereit, gedrückt oder aktiv, "elem" Pauls Elemente im Bogen um den
## Zauberknopf (sobald frei). „aktion“ ist der goldene Kontextknopf (ohne Lage: KONTEXT_TASTE), „waffe“ wechselt die
## Waffe von Sonde 7 reihum. Plätze wie bei Brakk: der große Knopf rechts unten, darüber der Bogen der Bereit-Knöpfe.
const KIT_KNOEPFE := {
	"sonde7": [
		["haupt", Vector2(1150, 480), 62.0, "rechts", "fest"],   # Laser halten (mit Schild und Pistole: Schild hoch)
		["sprung", Vector2(905, 455), 42.0, "leertaste", "fest"],   # Schweben (halten), zweimal: fallen lassen
		["beweg", Vector2(1010, 560), 44.0, "shift", "fest"],   # Schub (mit Schild und Pistole: Schildstoß)
		["aktion", Vector2(820, 560), 48.0, "", "fest"],
		["waffe", Vector2(1000, 360), 42.0, "", "bereit"],
		["schild", Vector2(1110, 320), 42.0, "E", "bereit"],
		["luft", Vector2(1215, 330), 42.0, "R", "bereit"],
		["feld", Vector2(1010, 220), 40.0, "", "bereit"],
		["weg", Vector2(688, 524), 40.0, "", "bereit"],
		["bauliste", Vector2(60, 140), 34.0, "", "bereit"],
	],
	"irrtuermer": [
		["haupt", Vector2(1150, 480), 62.0, "rechts", "fest"],   # Hack auf einen Turm im Blick, sonst Fingerstrahl laden
		["sprung", Vector2(905, 455), 42.0, "leertaste", "fest"],
		["beweg", Vector2(1010, 560), 44.0, "shift", "fest"],   # Rolle
		["aktion", Vector2(820, 560), 48.0, "", "fest"],
		["ueberladen", Vector2(1000, 360), 42.0, "Q", "bereit"],
		["holotor", Vector2(1110, 320), 42.0, "V", "bereit"],
		["cockpit", Vector2(1215, 330), 42.0, "R", "bereit"],
		["treppe", Vector2(900, 290), 42.0, "E", "bereit"],
		["feld", Vector2(1010, 220), 40.0, "", "bereit"],
		["weg", Vector2(688, 524), 40.0, "", "bereit"],
		["bauliste", Vector2(60, 140), 34.0, "", "bereit"],
	],
	"paul": [
		["haupt", Vector2(1150, 480), 62.0, "R", "fest"],   # Zauberknopf: Zielmodus öffnen, im Zielmodus zaubern
		["elem_q", Vector2(1024, 458), 40.0, "Q", "elem"],
		["elem_x", Vector2(1086, 369), 40.0, "X", "elem"],
		["elem_v", Vector2(1194, 360), 40.0, "V", "elem"],
		["muenze", Vector2(900, 380), 46.0, "links", "fest"],   # Münzwurf halten (wirft auch selbst, wenn das Fadenkreuz trifft)
		["sprung", Vector2(880, 520), 42.0, "leertaste", "fest"],
		["beweg", Vector2(1000, 600), 44.0, "shift", "fest"],   # Blink
		["aktion", Vector2(760, 610), 48.0, "", "fest"],
		["dash", Vector2(1000, 290), 42.0, "rechts", "bereit"],   # halten = laden, loslassen = Dash
		["treppe", Vector2(900, 250), 42.0, "E", "bereit"],
		["feld", Vector2(1110, 240), 40.0, "", "bereit"],
		["weg", Vector2(650, 470), 40.0, "", "bereit"],
		["bauliste", Vector2(60, 140), 34.0, "", "bereit"],
	],
}
## Kontextknopf ohne Lage (kein Bauen, Truppe, Ringe, Setzen): diese Taste. Brakk: Treppe/Brücke (_knapp_treppe).
const KONTEXT_TASTE := {"sonde7": "Q", "irrtuermer": "X", "paul": "E"}
## Gehaltene Knöpfe mit Ziel: auf „✕“ ziehen bricht sie ab (Teleport von Sonde 7, Pauls Dash).
const ABBRUCH_TASTEN := {"sonde7": ["Q"], "paul": ["rechts"]}

var ego: EgoModus
var spiel: Node
var bau_offen := false

var _stick_finger := -1
var _stick_mitte := STICK_RUHE
var _stick_aus := Vector2.ZERO        # -1..1, y nach oben = vorwärts
var _blick_finger := -1
var _letzte := {}                      # Finger -> letzte Position; die Bewegung je Finger selbst ausrechnen
const SPRUNG_MAX := 90.0               # größere Sprünge in einem Bild sind Messfehler (anderer Finger) – verwerfen
var _knopf: Dictionary = {}           # Finger -> {id, start, pos, gezogen}
var _maus_meins := false              # nachgemachte Maus eines eigenen Fingers: nicht ans Spiel
var _leiste_bis := -1                 # Ringleiste offen bis (ms), -1 = zu
var _wisch_t := -1.0                  # Wisch-Lehre am Kontextknopf läuft (Sekunden), -1 = aus


func _init(p_ego: EgoModus) -> void:
	ego = p_ego
	spiel = p_ego.spiel
	process_mode = Node.PROCESS_MODE_ALWAYS
	if OS.get_environment("TD_TOUCH") != "":
		Input.emulate_touch_from_mouse = true   # am PC mit der Maus als Finger ausprobieren
	if not bool(Profil.einstellung(KNAPP_HINWEIS, false)):
		Profil.setze_einstellung(KNAPP_HINWEIS, true)
		spiel.melde.call_deferred(tr("Fähigkeiten erscheinen rechts, sobald sie bereit sind. Ring wechseln: Ringsymbol am goldenen Knopf antippen oder darüber wischen."), 7.0)


## Laufrichtung für EgoModus._gehen: x rechts, y vorwärts.
func stick() -> Vector2:
	return _stick_aus


func zielt() -> String:
	for f: int in _knopf:
		var k: Dictionary = _knopf[f]
		if bool(k["gezogen"]):
			return str(k["id"])
	return ""


# ------------------------------------------------------------------ Eingabe

func _frei() -> bool:
	return ego._frei() and not ego._liegt


## Gehört ein Fingerdruck an dieser Stelle der Touch-Steuerung? Nein über Knöpfen der Oberfläche (Menü, Start, Tempo)
## und wenn ein Menü offen ist – dann bekommt das Spiel den Tipp wie gewohnt.
func _gehoert_mir(p: Vector2) -> bool:
	if not _frei():
		return false
	var g := SichererRand.nach_aussen_voll(p)   # p liegt in der sicheren Fläche, die HUD-Knöpfe im Bild
	for b: Node in spiel._hud.find_children("*", "BaseButton", true, false):
		var c := b as Control
		if c.is_visible_in_tree() and c.get_global_rect().has_point(g):
			return false
	return true


func _input(event: InputEvent) -> void:
	# Fabrikmenü am Handy – ein Tipp neben die Tafel schließt sie (vorher öffnete das Spiel sie unter dem
	# Fadenkreuz sofort wieder, Blick und Stick hingen). Der Tipp zählt danach gleich für Stick und Blick.
	if (event is InputEventMouseButton or event is InputEventScreenTouch) and event.is_pressed():
		var wo: Vector2 = (event as InputEventMouseButton).position if event is InputEventMouseButton else (event as InputEventScreenTouch).position
		if _menue_zu(wo) and event is InputEventMouseButton:
			_maus_meins = true
			get_viewport().set_input_as_handled()
			return
	# Die Maus, die Godot aus dem ersten Finger macht (oder am PC die echte Maus mit TD_TOUCH), darf nicht zusätzlich
	# klicken oder schwenken, wenn der Finger der Steuerung gehört.
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed:
			_maus_meins = _gehoert_mir(SichererRand.nach_innen_voll(mb.position))
		if _maus_meins:
			if not mb.pressed:
				_maus_meins = false
			get_viewport().set_input_as_handled()
		return
	if event is InputEventMouseMotion:
		if _maus_meins:
			get_viewport().set_input_as_handled()
		return
	if event is InputEventScreenTouch:
		var t := event as InputEventScreenTouch
		var tp := SichererRand.nach_innen_voll(t.position)   # Knöpfe liegen in der sicheren Fläche
		if t.pressed:
			_letzte[t.index] = tp
			if _druck(t.index, tp):
				get_viewport().set_input_as_handled()
		else:
			_letzte.erase(t.index)
			if _los(t.index, tp):
				get_viewport().set_input_as_handled()
	elif event is InputEventScreenDrag:
		var d := event as InputEventScreenDrag
		# Nicht `d.relative` nehmen – im Browser bezieht es sich mit zwei Fingern teils auf den anderen
		# Finger, dann springt der Blick. Jeder Finger rechnet seine Bewegung aus seiner eigenen letzten Position.
		var dp := SichererRand.nach_innen_voll(d.position)
		var vorher: Vector2 = _letzte.get(d.index, dp)
		_letzte[d.index] = dp
		var rel := dp - vorher
		if rel.length() > SPRUNG_MAX:
			rel = Vector2.ZERO
		if _ziehen(d.index, dp, rel):
			get_viewport().set_input_as_handled()



func _menue_zu(p: Vector2) -> bool:
	var m: Control = spiel._fabrikmenue
	if m == null or not m.visible or m.get_global_rect().has_point(p):
		return false
	spiel._schliesse_fabrikmenue()
	return true

func _druck(f: int, p: Vector2) -> bool:
	if not _gehoert_mir(p):
		return false
	if ego._countdown >= 0.0 and Rect2((1280.0 + _d().x) / 2.0 - 150.0, 98, 300, 50).has_point(p):
		spiel.starte_welle()   # Countdown antippen: Welle jetzt
		return true
	if _leiste_offen():
		var i := _leiste_eintrag_bei(p)
		_leiste_bis = -1
		if i >= 0:
			_leiste_bis = Time.get_ticks_msec() + LEISTE_MS
			var fr := ego.brakk.fortschritt
			if i != fr.gewaehlt:
				ego.ringwerk._ring_waehlen(i - fr.gewaehlt)   # Ring aus der Leiste
			return true
	if _ringsymbol_bei(p):
		leiste_auf()
		return true
	var id := _knopf_bei(p)
	if id != "":
		if id == "bauliste":
			bau_offen = not bau_offen
			if not bau_offen:
				spiel.werkzeug = Karte.FREI
			return true
		if id == "sprung" and _knapp():
			ego._leertaste()   # sofort beim Antippen
			return true
		var taste := _kit_taste(id)
		_knopf[f] = {"id": id, "start": p, "pos": p, "gezogen": false, "taste": taste}
		if taste != "":
			ego._aktion(taste, true)   # wie die Taste der Belegung; Loslassen in _los
		if id == "lanze":
			ego._lanze_taste(true)
		return true
	if bau_offen:
		var typ := _bau_eintrag_bei(p)
		if typ != -1:
			if spiel.werkzeug == typ:
				spiel.werkzeug = Karte.FREI
			else:
				spiel.waehle(typ)
			return true
	if _stick_finger < 0 and p.x < STICK_ZONE_X and p.y > STICK_ZONE_Y + _d().y:
		_stick_finger = f
		_stick_mitte = p
		_stick_aus = Vector2.ZERO
		return true
	if _blick_finger < 0 and p.x >= STICK_ZONE_X:
		_blick_finger = f   # links laufen, rechts schauen – getrennte Hälften
		return true
	return true


func _ziehen(f: int, p: Vector2, rel: Vector2) -> bool:
	if f == _stick_finger:
		var v := (p - _stick_mitte) / STICK_R
		if v.length() > 1.0:
			_stick_mitte += (p - _stick_mitte) - v.normalized() * STICK_R   # der Stick wandert mit dem Daumen
			v = v.normalized()
		_stick_aus = Vector2(v.x, -v.y)
		return true
	if f == _blick_finger:
		_drehe(rel, 1.0)
		return true
	if _knopf.has(f):
		var k: Dictionary = _knopf[f]
		k["pos"] = p
		if not bool(k["gezogen"]) and p.distance_to(k["start"]) > ZIEH_AB:
			k["gezogen"] = true
			if str(k["id"]) == "saeule":
				ego.saeule._saeule_x()   # Marke folgt dem Fadenkreuz
		if bool(k["gezogen"]):
			_drehe(rel, BLICK_FEIN)
		return true
	return false


func _los(f: int, p: Vector2) -> bool:
	if f == _stick_finger:
		_stick_finger = -1
		_stick_aus = Vector2.ZERO
		_stick_mitte = _an(STICK_RUHE)
		return true
	if f == _blick_finger:
		_blick_finger = -1
		return true
	if not _knopf.has(f):
		return false
	var k: Dictionary = _knopf[f]
	_knopf.erase(f)
	var id := str(k["id"])
	var abbruch := bool(k["gezogen"]) and p.distance_to(_an(ABBRUCH)) <= ABBRUCH_R
	if id == "lanze":
		if abbruch:
			ego._lanze = -1.0
		else:
			ego._lanze_taste(false)
		return true
	var taste := str(k.get("taste", ""))
	if id == "aktion" and not abbruch:
		var d: Vector2 = p - (k["start"] as Vector2)
		var fr := ego.brakk.fortschritt
		if absf(d.x) > WISCH and absf(d.y) < absf(d.x) * 0.6 and fr != null and not fr.ringe.is_empty():
			if taste != "":
				_kit_abbrechen(taste)
				ego._aktion(taste, false)
			ego.ringwerk._ring_waehlen(1 if d.x > 0.0 else -1)   # über den Kontextknopf gewischt: Ring wechseln
			_wisch_gesehen()
			return true
	if taste != "":
		if abbruch:
			_kit_abbrechen(taste)
			Ton.spiele(spiel, "ui-klick-neu", -4.0, 0.0, "ui-klick")
		ego._aktion(taste, false)
		return true
	if id == "waffe":
		if _knopf_bei(p) == id or bool(k["gezogen"]):
			_waffe_wechseln()
		return true
	if bool(k["gezogen"]):
		if abbruch:
			if id == "saeule":
				ego.saeule._saeule_abbrechen()
			Ton.spiele(spiel, "ui-klick-neu", -4.0, 0.0, "ui-klick")
		else:
			_ausloesen(id)
	elif _knopf_bei(p) == id:
		_tippen(id)
	return true


## Blick drehen. Zielbremse (wie in Mobil-Shootern): liegt das Fadenkreuz auf einem Gegner, dreht es langsamer –
## so bleibt man leichter drauf.
func _drehe(rel: Vector2, mal: float) -> void:
	if ego._auto_ziel != null:
		mal *= ZIELBREMSE
	ego.gier -= rel.x * BLICK * mal
	ego.nick = clampf(ego.nick - rel.y * BLICK * mal, -1.25, 1.25)


# ------------------------------------------------------------------ Knöpfe

## Brakk am Handy (Variante B): rechts dauerhaft nur Sprung, Strahl, Rolle und der goldene Kontextknopf (Treppe/Brücke/
## Hinunter, Bauen, Truppe, Ringe, Setzen je Lage). Anker, Säule, Zeitlupe und Klon erscheinen nur, wenn sie bereit sind
## (oder gerade benutzt werden). Ring wechseln: über den Kontextknopf wischen. Keine Beschriftung, keine Sekunden unter
## den Knöpfen. Paul, Sonde 7 und Irrtürmer (ego.kit) behalten die alte Belegung.
const WISCH := 60.0            # so weit waagrecht über den Kontextknopf wischen = Ring wechseln
const KNAPP_HINWEIS := "touch_knapp_hinweis"


func _knapp() -> bool:
	return ego.kit == null


## Knöpfe des Helden: Brakk KNOEPFE, sonst KIT_KNOEPFE.
func _liste() -> Array:
	return KNOEPFE if _knapp() else KIT_KNOEPFE.get(ego.anfuehrer(), [])


func _kit_eintrag(id: String) -> Array:
	for k: Array in _liste():
		if str(k[0]) == id:
			return k
	return []


## Taste der Belegung, die der Knopf drückt ("" = eigene Behandlung). Der Kontextknopf drückt sie nur ohne Lage.
func _kit_taste(id: String) -> String:
	if _knapp():
		return ""
	if id == "aktion":
		return str(KONTEXT_TASTE.get(ego.anfuehrer(), "")) if _aktion_text() == "" else ""
	var e := _kit_eintrag(id)
	return str(e[3]) if e.size() > 3 else ""


## Aktion hinter einer Taste der Belegung (z. B. "rechts" -> "hand_rechts").
func _kit_was(taste: String) -> String:
	return str((Werte.ANFUEHRER_EGO[ego.anfuehrer()]["tasten"] as Dictionary).get(taste, ""))


## Ist gerade ein Finger auf einem Knopf mit dieser Taste? (EgoModus.taste_gehalten – z. B. Schweben)
func gehalten(taste: String) -> bool:
	for f: int in _knopf:
		if str(_knopf[f].get("taste", "")) == taste:
			return true
	return false


## Zustand einer Aktion: [Abklingen 0..1 (0 = bereit), frei (Stufe), läuft gerade].
func _kit_info(was: String) -> Array:
	var f := ego.brakk.fortschritt
	var offen := f == null or f.frei(was)
	match was:
		"treppe":
			return [float(_zustand("treppe")[0]), offen, ego._klettern >= 0.0]
		"tumble":
			return [ego._tumble_rest / EgoModus.TUMBLE_ABKLING, offen, ego._tumble >= 0.0]
		"sprung":
			return [0.0, true, false]
		"schweben":
			var akku := float((ego.kit as EgoSonde).akku) / float(Werte.SONDE7["schweben"]["akku"])
			return [1.0 - akku if akku < 0.98 else 0.0, true, gehalten("leertaste")]
	var i := ego.kit.leiste_info(was)
	return [clampf(float(i[0]), 0.0, 1.0), offen, bool(i[2])]


func _kit_sichtbar(id: String) -> bool:
	var f := ego.brakk.fortschritt
	match id:
		"weg":
			return spiel.werkzeug != Karte.FREI or ego.ringwerk._feld_zielt or _paul_zielt()
		"bauliste":
			return not spiel._hud.schadensliste.visible and (spiel.phase == 0 or spiel.werkzeug != Karte.FREI or bau_offen)
		"feld":
			return f != null and not f.ringe.is_empty() and spiel.phase == 0
		"waffe":
			var so := ego.kit as EgoSonde
			if so == null or so.waffe == "luftschlag" or f == null or not (f.frei("schrot") or f.frei("schildpistole")):
				return false
			return so._wechsel_rest <= 0.0 or _gedrueckt(id)
	var e := _kit_eintrag(id)
	if e.is_empty():
		return false
	var art := str(e[4])
	if art == "fest":
		return true
	var was := _kit_was(str(e[3]))
	if f != null and not f.frei(was):
		return false
	if art == "elem":
		return true
	if _gedrueckt(id):
		return true
	if was == "treppe" and not ego.brakk.oben and ego.lichtwerk._treppe_ziel().is_empty():
		return false   # Treppe nur, wenn ein Wall in Reichweite im Blick ist
	var z := _kit_info(was)
	return bool(z[2]) or float(z[0]) <= 0.0


func _gedrueckt(id: String) -> bool:
	for f: int in _knopf:
		if str(_knopf[f]["id"]) == id:
			return true
	return false


## Auf „✕“ gezogen: Teleport bzw. Dash fallen lassen, bevor das Loslassen sie auslöst.
func _kit_abbrechen(taste: String) -> void:
	match _kit_was(taste):
		"teleport":
			(ego.kit as EgoSonde)._tele_vorschau = false
		"dash":
			(ego.kit as EgoPaul)._dash_laden = -1.0


func _mit_abbruch() -> bool:
	if _knapp():
		return true
	for f: int in _knopf:
		if bool(_knopf[f]["gezogen"]) and str(_knopf[f].get("taste", "")) in ABBRUCH_TASTEN.get(ego.anfuehrer(), []):
			return true
	return false


## Sonde 7: Waffe reihum – MP, Schrotflinte, Schild und Pistole (nur freie), dieselbe Taste steckt sie zurück.
func _waffe_wechseln() -> void:
	var so := ego.kit as EgoSonde
	var f := ego.brakk.fortschritt
	if so == null or f == null:
		return
	var reihe: Array[String] = []
	for w: String in ["schrot", "schildpistole"]:
		if f.frei(w):
			reihe.append(w)
	var jetzt := reihe.find(so.waffe)
	var taste := ""
	if jetzt < 0:
		taste = "V" if reihe[0] == "schrot" else "X"
	elif jetzt + 1 < reihe.size():
		taste = "X"   # von der Schrotflinte weiter zu Schild und Pistole
	else:
		taste = "V" if so.waffe == "schrot" else "X"   # zurück zur MP
	ego._aktion(taste, true)
	ego._aktion(taste, false)


## Welche Waffe der Knopf als Nächstes ruft (Symbol).
func _waffe_naechste() -> String:
	var so := ego.kit as EgoSonde
	var f := ego.brakk.fortschritt
	if so.waffe == "" and f.frei("schrot"):
		return "schrot"
	if (so.waffe == "" or so.waffe == "schrot") and f.frei("schildpistole"):
		return "schildpistole"
	return "hand_links"


## Sonde 7 und Paul schießen am Handy selbst, sobald das Fadenkreuz auf einem Gegner liegt (wie Brakk); der Irrtürmer
## über EgoModus._feuer. Pauls Münzknopf wirft zusätzlich von Hand, im Zielmodus nicht.
func _auto_feuer(an: bool) -> void:
	if ego.kit is EgoSonde:
		(ego.kit as EgoSonde)._links = an
	elif ego.kit is EgoPaul:
		var pa := ego.kit as EgoPaul
		pa._links = (an or gehalten("links")) and not pa.zielt


func _knapp_sichtbar(id: String) -> bool:
	match id:
		"treppe", "ring":
			return false   # Treppe im Kontextknopf, Ring per Wischen
		"anker", "saeule", "zeitlupe", "ulti":
			for f: int in _knopf:
				if str(_knopf[f]["id"]) == id:
					return true
			if id == "saeule" and ego.saeule._saeule_zielt:
				return true
			var z := _zustand(id)
			return bool(z[1]) and float(z[0]) <= 0.0
	return true


## Treppe als Inhalt des Kontextknopfs, wenn sonst nichts ansteht.
func _knapp_treppe() -> bool:
	return _knapp() and _aktion_text() == ""


func _sichtbar(id: String) -> bool:
	if not _knapp():
		return _kit_sichtbar(id)
	if _knapp() and not _knapp_sichtbar(id):
		return false
	if _knapp() and id == "aktion":
		return true   # Kontextknopf immer da
	var f := ego.brakk.fortschritt
	match id:
		"ring":
			return f != null and not f.ringe.is_empty()
		"feld":
			return f != null and not f.ringe.is_empty() and spiel.phase == 0
		"aktion":
			return _aktion_text() != ""
		"weg":
			return spiel.werkzeug != Karte.FREI or ego.ringwerk._feld_zielt or _paul_zielt()
		"bauliste":
			return not spiel._hud.schadensliste.visible and (spiel.phase == 0 or spiel.werkzeug != Karte.FREI or bau_offen)   # nicht über der Schadensliste
	return true


func _knopf_bei(p: Vector2) -> String:
	for k: Array in _liste():
		var id: String = k[0]
		if _sichtbar(id) and p.distance_to(_an(k[1])) <= float(k[2]) + 8.0:
			return id
	return ""


func _aktion_text() -> String:
	if _paul_zielt():
		return tr("Setzen")   # Pauls Zauber bestätigen
	if ego.ringwerk._feld_zielt:
		return tr("Setzen")   # Ringfeld bestätigen
	if spiel.werkzeug != Karte.FREI:
		return tr("Bauen")
	if ego.gebaeude_im_blick() != Karte.KEINE:
		return tr("Truppe") if spiel.brakk_modus else tr("Ausbauen")   # im Brakk-Mode gibt es nur die Truppenwahl
	if spiel.tutorial is BrakkTutorial and (spiel.tutorial as BrakkTutorial)._ue != null:
		var taste := (spiel.tutorial as BrakkTutorial)._ue.f_text()   # Übungshalle: Pulttaste im Blick
		if taste != "":
			return taste
	if ego.kit is EgoPaul and (ego.kit as EgoPaul).gacha.vor_terminal():
		return tr("Automat")   # Pauls Gacha-Automat (öffnet über das Terminal)
	if ego.ringwerk._am_terminal():
		return tr("Ringe")
	return ""


## Rechtecke der Bauliste wie in EgoModus._bauliste (eine Zeile je Bauwerk außer Brakk).
func _bau_eintraege() -> Array:
	var liste: Array = []
	for k: Array in spiel._hud.KACHELN:
		if int(k[0]) != Karte.KOMMANDANT:
			liste.append(int(k[0]))
	return liste


func _bau_eintrag_bei(p: Vector2) -> int:
	var liste := _bau_eintraege()
	var oben := (720.0 + _d().y - 34.0 * liste.size()) / 2.0
	for i in liste.size():
		if Rect2(8, oben + i * 34.0 - 2.0, 222, 34).has_point(p):
			return int(liste[i])
	return -1


## Befehl 24, Flucht – die Knöpfe für Q/E/R (Anker, Ulti, Lichttreppe) sind gesperrt.
func _flucht_gesperrt(id: String) -> bool:
	if id in ["anker", "ulti", "treppe"] and spiel.order24 != null and spiel.order24.flucht_sperre():
		spiel.melde(tr("Weg hier! Erst zum Myriaden-HQ im Westen."), 1.5)
		return true
	return false


## Kurz getippt.
func _tippen(id: String) -> void:
	if _flucht_gesperrt(id):
		return
	match id:
		"tumble":
			ego._tumble_start()
		"zeitlupe":
			if spiel.brakk_modus:
				ego.saeule._zeitlupe_start()
		"ulti":
			if ego.brakk.fortschritt != null:
				ego.anzeige._ulti()
		"ring":
			ego.ringwerk._ring_waehlen(1)
		"feld":
			ego.ringwerk._wirf_feld()
		"aktion":
			if _knapp_treppe():
				_e_ausloesen()
			else:
				_aktion()
		"weg":
			if _paul_zielt():
				(ego.kit as EgoPaul).ziel_abbrechen()
			elif ego.ringwerk._feld_zielt:
				ego.ringwerk._feld_abbrechen()
			else:
				spiel.werkzeug = Karte.FREI
		"treppe":
			_e_ausloesen()
		"anker":
			ego.lichtwerk._anker_start()
		"saeule":
			_saeule_tippen()


## Nach dem Ziehen losgelassen: dort auslösen, wohin jetzt das Fadenkreuz zeigt.
func _ausloesen(id: String) -> void:
	if _flucht_gesperrt(id):
		return
	match id:
		"treppe":
			_e_ausloesen()
		"aktion":
			if _knapp_treppe():
				_e_ausloesen()   # gezielt: dort, wohin das Fadenkreuz jetzt zeigt
			else:
				_tippen(id)
		"anker":
			ego.lichtwerk._anker_start()
		"saeule":
			if ego.saeule._saeule_zielt:
				ego.saeule._saeule_bestaetigen()
		_:
			_tippen(id)


## Pauls Zielmodus ([R]) ist offen – eigene Abfrage neben der Lichtsäule.
func _paul_zielt() -> bool:
	return ego.kit is EgoPaul and (ego.kit as EgoPaul).zielt


func _aktion() -> void:
	if _paul_zielt():
		(ego.kit as EgoPaul).zauber_setzen()
		return
	if ego.ringwerk._feld_zielt:
		ego.ringwerk._feld_bestaetigen()
		return
	if spiel.werkzeug != Karte.FREI:
		var z: Vector2i = spiel.karte.zelle_bei(ego.ziel_welt())
		if not ego._in_reichweite(z):
			spiel.melde(tr("Zu weit weg – geh näher heran (höchstens %d Felder).") % int(EgoModus.BAU_REICHWEITE), 2.5)
			return
		spiel.baue(z, spiel.werkzeug)
		return
	var g := ego.gebaeude_im_blick()
	if g != Karte.KEINE:
		spiel._oeffne_fabrikmenue(g)
	elif spiel.tutorial is BrakkTutorial and (spiel.tutorial as BrakkTutorial).pult_f():
		pass   # Übungshalle: Pulttaste gedrückt
	elif ego.ringwerk._am_terminal():
		ego.ringwerk.am_terminal_f()


## [E] wie am PC: unten Treppe hinauf, oben Brücke (Blick auf einen anderen Wall) oder hinunter.
func _e_ausloesen() -> void:
	if ego._klettern >= 0.0:
		return
	if ego.brakk.oben:
		if not ego.lichtwerk._versuche_bruecke():
			ego.lichtwerk._versuche_absteigen(true)
	else:
		ego.lichtwerk._versuche_klettern(true)


## Lichtsäule antippen: dort, wo das Fadenkreuz den Boden trifft (zu weit: Meldung, kein Hängenbleiben im Zielen).
func _saeule_tippen() -> void:
	if not ego._darf("saeule") or ego.saeule._saeule_ziel != Vector2.INF:
		return
	ego.saeule._saeule_x()
	if ego.saeule._saeule_zielt:
		ego.saeule._saeule_bestaetigen()
		if ego.saeule._saeule_zielt:
			ego.saeule._saeule_abbrechen()


func _process(delta: float) -> void:
	if not _frei():
		# Menü offen, Pause, Brakk liegt: alles loslassen
		_stick_finger = -1
		_stick_aus = Vector2.ZERO
		_stick_mitte = _an(STICK_RUHE)
		_blick_finger = -1
		if not _knopf.is_empty() and ego.saeule._saeule_zielt:
			ego.saeule._saeule_abbrechen()
		for f: int in _knopf:
			if str(_knopf[f].get("taste", "")) != "":
				ego._aktion(str(_knopf[f]["taste"]), false)   # gehaltene Taste loslassen
		_knopf.clear()
		_auto_feuer(false)
		_leiste_bis = -1
		return
	_auto_feuer(ego._feuer)
	if _leiste_bis >= 0 and Time.get_ticks_msec() > _leiste_bis:
		_leiste_bis = -1
	_wisch_lehre(delta)
	if spiel.phase != 0 and spiel.werkzeug == Karte.FREI:
		bau_offen = false


# ------------------------------------------------------------------ Zeichnen

func male(ci: Control) -> void:
	if not _frei():
		return
	_male_auto_ziel(ci)
	var zid := zielt()
	if zid != "":
		_male_vorschau(ci, zid)
	_male_bau_hinweis(ci)
	# ab hier in der sicheren Fläche (iPhone: Notch, Home-Balken); Eingaben rechnet _input mit nach_innen um
	var t := Transform2D(0.0, Vector2.ONE * SichererRand.faktor(), 0.0, SichererRand.sicher().position.floor())
	Stil.ebene = t
	ci.draw_set_transform_matrix(t)
	_male_stick(ci)
	for k: Array in _liste():
		if _sichtbar(str(k[0])):
			if _knapp():
				_male_knopf(ci, k)
			else:
				_male_kit_knopf(ci, k)
	_male_ringsymbol(ci)
	_male_leiste(ci)
	_male_wisch(ci)
	if zid != "" and _mit_abbruch():
		var nah := false
		for f: int in _knopf:
			nah = nah or (_knopf[f]["pos"] as Vector2).distance_to(_an(ABBRUCH)) <= ABBRUCH_R
		ci.draw_circle(_an(ABBRUCH), ABBRUCH_R, Color(ROT, 0.45 if nah else 0.18))
		ci.draw_arc(_an(ABBRUCH), ABBRUCH_R, 0.0, TAU, 40, ROT, 3.0)
		var s := 14.0
		ci.draw_line(_an(ABBRUCH) - Vector2(s, s), _an(ABBRUCH) + Vector2(s, s), Color.WHITE, 4.0)
		ci.draw_line(_an(ABBRUCH) + Vector2(-s, s), _an(ABBRUCH) + Vector2(s, -s), Color.WHITE, 4.0)
		_text(ci, _an(ABBRUCH) + Vector2(0, ABBRUCH_R + 16.0), tr("Abbrechen"), 18, ROT)
		_text(ci, Vector2(640, 214), tr("Ziehen zum Zielen · loslassen: auslösen"), 20, Color.WHITE)
	Stil.ebene = Transform2D.IDENTITY
	ci.draw_set_transform_matrix(Transform2D.IDENTITY)


## Handy: Leben als schmale Leiste oben unter der Rundenanzeige, Stufe klein davor, Erfahrung als Strich darunter.
## Kein Schadensfeld, keine Schadenszeile (BrakkAnzeige._male_leisten). Gezeichnet in der sicheren Fläche.
func male_leben(g: Vector2) -> void:
	var f := ego.brakk.fortschritt
	if f == null:
		return
	var ci := ego._bild
	var br := 300.0
	var lb := Rect2(roundf((g.x - br) / 2.0), 98.0 if ego._countdown < 0.0 else 160.0, br, 10.0)   # unter dem Countdown
	var anteil := clampf(ego.brakk.leben / maxf(1.0, ego.brakk.max_leben), 0.0, 1.0)
	ci.draw_rect(lb.grow(2.0), Color(0.04, 0.05, 0.08, 0.8))
	if ego._leben_spur > ego.brakk.leben:
		ci.draw_rect(Rect2(lb.position, Vector2(br * clampf(ego._leben_spur / maxf(1.0, ego.brakk.max_leben), 0.0, 1.0), lb.size.y)), Color(1.0, 0.9, 0.75, 0.85))
	ci.draw_rect(Rect2(lb.position, Vector2(br * anteil, lb.size.y)), Color("8fe39a") if anteil > 0.35 else ROT)
	ci.draw_rect(lb.grow(2.0), Color(1.0, 0.35, 0.35, ego._treffer_rot) if ego._treffer_rot > 0.05 else Color(1, 1, 1, 0.25), false, 1.0)
	ci.draw_rect(Rect2(lb.position + Vector2(0, 13.0), Vector2(br * f.anteil(), 3.0)), Stil.GOLD)
	_text(ci, Vector2(lb.position.x - 30.0, lb.get_center().y + 2.0), tr("St.%d", "erfahrung") % f.stufe, 16, Stil.GOLD)
	ego._aufstieg_banner(g)


## Bauen am Handy deutlicher – unter dem Fadenkreuz steht, was der Knopf „Bauen“ jetzt tut: grün „Erdwall
## hier bauen“ oder rot, warum nicht (Stellungen rasten dabei auf den nächsten passenden Wall ein).
func _male_bau_hinweis(ci: Control) -> void:
	if spiel.werkzeug == Karte.FREI or ego.ringwerk._feld_zielt:
		return
	var p := ego.ziel_welt()
	var text := ""
	var ok := false
	if p.x < -9000.0:
		text = tr("Auf den Boden oder einen Wall schauen")
	else:
		var z: Vector2i = spiel.karte.zelle_bei(p)
		var grund: String = spiel.bau_hindernis(z, spiel.werkzeug)
		if not ego._in_reichweite(z):
			grund = tr("Zu weit – höchstens %d Felder") % int(EgoModus.BAU_REICHWEITE)
		ok = grund == ""
		var name := tr(str(spiel.BAUTEN[spiel.werkzeug][1])) if spiel.BAUTEN.has(spiel.werkzeug) else tr("Bauwerk")
		text = tr("%s hier bauen – „Bauen“ tippen") % name if ok else grund
	_text(ci, Vector2(640, 410), text, 20, Color("7dffa0") if ok else ROT)

func _male_stick(ci: Control) -> void:
	var aktiv := _stick_finger >= 0
	ci.draw_circle(_stick_mitte, STICK_R, Color(0.03, 0.04, 0.07, 0.5 if aktiv else 0.32))
	ci.draw_arc(_stick_mitte, STICK_R, 0.0, TAU, 56, Color(LICHT, 0.9 if aktiv else 0.55), 4.0)
	var knopf := _stick_mitte + Vector2(_stick_aus.x, -_stick_aus.y) * STICK_R
	ci.draw_circle(knopf + Vector2(0, 3), 38.0, Color(0, 0, 0, 0.35))
	ci.draw_circle(knopf, 38.0, Color(LICHT, 0.6 if aktiv else 0.32))
	ci.draw_arc(knopf, 38.0, 0.0, TAU, 40, Color(Color.WHITE, 0.95 if aktiv else 0.6), 3.0)


## Klammern um den Gegner, auf den Brakk gerade selbst schießt.
func _male_auto_ziel(ci: Control) -> void:
	var g := ego._auto_ziel
	if g == null or not is_instance_valid(g):
		return
	var kam := ego.hd.kamera
	var c := ego._ziel_mitte(g)
	if kam.is_position_behind(c):
		return
	var m := kam.unproject_position(c)
	var r := clampf(260.0 / maxf(1.0, kam.global_position.distance_to(c)), 16.0, 48.0)
	var farbe := Color("ffb347")
	for ecke: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		var p := m + ecke * r
		ci.draw_line(p, p - Vector2(ecke.x * r * 0.45, 0), farbe, 3.0)
		ci.draw_line(p, p - Vector2(0, ecke.y * r * 0.45), farbe, 3.0)


## Vorschau beim Zielen: Ziel am Ort (leuchtende Raute) oder rotes Kreuz mit Grund in der Mitte.
func _male_vorschau(ci: Control, id: String) -> void:
	var kam := ego.hd.kamera
	var ziel := Vector3.INF
	var name := ""
	var fehlt := ""
	var f := ego.brakk.fortschritt
	var farbe := ego._ring_farbe(f.aktiv()) if f != null and f.aktiv() != "" else LICHT
	match id:
		"treppe":
			if ego.brakk.oben:
				var b := ego.lichtwerk._bruecke_ziel()
				if not b.is_empty():
					ziel = ego._zu3d(b[2], ego.hd.H)
					name = tr("Lichtbrücke")
				else:
					name = tr("Hinunter")
			else:
				var t := ego.lichtwerk._treppe_ziel()
				if not t.is_empty():
					ziel = ego._zu3d(spiel.karte.mitte(t[0]), ego.hd.H)
					name = tr("Lichttreppe")
				else:
					fehlt = tr("Auf einen Erdwall zielen (bis %d Felder)") % int(EgoModus.TREPPE_WEITE)
		"anker":
			var a := [ego.lichtwerk._haken_p, Karte.KEINE] if ego.lichtwerk._haken >= 0.0 else ego.lichtwerk._anker_ziel()   # hängt er, zeigt der Knopf zum Haken
			if not a.is_empty():
				ziel = a[0]
				name = tr("Lichtanker")
			else:
				fehlt = tr("Mauerkrone oder Boden (bis %d Felder)") % int(EgoModus.ANKER_WEITE)
		"saeule":
			var p := ego.ziel_welt()
			if p.x < -9000.0 or p.distance_to(ego._fuss2d()) > EgoModus.SAEULE_WEITE * Werte.ZELLE:
				fehlt = tr("Zu weit (bis %d Felder)") % int(EgoModus.SAEULE_WEITE)
			else:
				name = tr("Lichtsäule")
	var mitte := ego._bild.size / 2.0   # Bildmitte = Fadenkreuz
	if ziel != Vector3.INF and not kam.is_position_behind(ziel):
		var m := kam.unproject_position(ziel)
		var t := Time.get_ticks_msec() / 1000.0
		var r := 22.0 + 4.0 * sin(t * 8.0)
		var raute := PackedVector2Array([m + Vector2(0, -r), m + Vector2(r, 0), m + Vector2(0, r), m + Vector2(-r, 0), m + Vector2(0, -r)])
		ci.draw_polyline(raute, farbe, 4.0)
		ci.draw_circle(m, 6.0, Color(farbe, 0.8))
		_gestrichelt(ci, Vector2(640, 700), m, Color(farbe, 0.55))
		_text(ci, m + Vector2(0, -r - 16.0), name, 20, Color.WHITE)
	elif fehlt != "":
		ci.draw_line(mitte + Vector2(-14, -14), mitte + Vector2(14, 14), ROT, 4.0)
		ci.draw_line(mitte + Vector2(-14, 14), mitte + Vector2(14, -14), ROT, 4.0)
		_text(ci, mitte + Vector2(0, 44), fehlt, 20, ROT)
	elif name != "":
		_text(ci, mitte + Vector2(0, 44), name, 20, Color.WHITE)


func _gestrichelt(ci: Control, a: Vector2, b: Vector2, farbe: Color) -> void:
	var lang := a.distance_to(b)
	var schritt := 18.0
	var i := 0.0
	var phase := fmod(Time.get_ticks_msec() / 1000.0 * 60.0, schritt)
	while i + phase < lang:
		var von := a.lerp(b, (i + phase) / lang)
		var bis := a.lerp(b, minf(i + phase + schritt * 0.5, lang) / lang)
		ci.draw_line(von, bis, farbe, 3.0)
		i += schritt


## Abklingen (0 = bereit) und ob die Fähigkeit schon frei ist.
func _zustand(id: String) -> Array:
	var f := ego.brakk.fortschritt
	match id:
		"lanze":
			return [ego._lanze_rest / EgoModus.LANZE_ABKLING, f == null or f.frei("lanze")]
		"tumble":
			return [ego._tumble_rest / EgoModus.TUMBLE_ABKLING, f == null or f.frei("tumble")]
		"anker":
			return [ego.lichtwerk._anker_rest / EgoModus.ANKER_ABKLING, f == null or f.frei("anker")]
		"saeule":
			return [ego.saeule._saeule_rest / EgoModus.SAEULE_ABKLING, f == null or f.frei("saeule")]
		"zeitlupe":
			return [ego.saeule._zeitlupe_rest / EgoModus.ZEITLUPE_ABKLING, f == null or f.frei("zeitlupe")]
		"ulti":
			return [ego.anzeige._ulti_rest(), f == null or f.frei("ulti")]
		"aktion":
			if _knapp_treppe():
				return _zustand("treppe")
		"treppe":
			var cd := ego.lichtwerk._bruecke_cd / EgoModus.BRUECKE_ABKLING if ego.brakk.oben else ego.brakk.e_rest / maxf(1.0, float(ego.brakk.daten["kletter_abklingzeit"]))
			return [cd, true]
	return [0.0, true]


## Knopf zeichnen – am Handy kräftig (18.11., Paul): dunkler Grund, Leuchtrand, große Glyphe mit Schatten, Beschriftung
## mit Schatten. Bereit leuchtet, Abklingen läuft als dunkler Kreisbogen mit Sekunden, gesperrt grau mit Stufe.
func _male_knopf(ci: Control, k: Array) -> void:
	var id: String = k[0]
	var m: Vector2 = _an(k[1])
	var r: float = k[2]
	var z := _zustand(id)
	var rest := clampf(float(z[0]), 0.0, 1.0)
	var offen := bool(z[1])
	var bereit := offen and rest <= 0.0
	var gedrueckt := false
	for f: int in _knopf:
		gedrueckt = gedrueckt or str(_knopf[f]["id"]) == id
	var farbe := LICHT if bereit else (Color(0.78, 0.82, 0.88) if offen else Color(0.52, 0.55, 0.6))
	if id == "ulti" and bereit:
		farbe = Color("c9a6ff")
	if id == "aktion" or id == "bauliste":
		farbe = Stil.GOLD
	if id == "lanze" and ego._lanze >= 0.0:
		farbe = Color("ffb347")
	if gedrueckt:
		m += Vector2(0, 2)
	# Schatten, Grund, Innenschein
	ci.draw_circle(m + Vector2(0, 4), r, Color(0, 0, 0, 0.45))
	ci.draw_circle(m, r, Color(0.03, 0.04, 0.07, 0.86 if gedrueckt else 0.78))
	if bereit:
		ci.draw_circle(m, r * 0.86, Color(farbe, 0.16 if not gedrueckt else 0.3))
		var puls := 0.5 + 0.5 * sin(Time.get_ticks_msec() / 260.0)
		ci.draw_arc(m, r + 4.0, 0.0, TAU, 56, Color(farbe, 0.22 + 0.18 * puls), 6.0)   # Leuchten: bereit
	if offen and rest > 0.0:
		ci.draw_arc(m, r - 6.0, -PI / 2.0, -PI / 2.0 + TAU * rest, 48, Color(0, 0, 0, 0.7), 10.0)
	if id == "lanze" and ego._lanze >= 0.0:
		ci.draw_arc(m, r + 7.0, -PI / 2.0, -PI / 2.0 + TAU * ego._glut(), 56, Color("ffb347"), 8.0)   # lädt
	ci.draw_arc(m, r, 0.0, TAU, 56, Color(farbe, 1.0 if offen else 0.7), 6.0 if gedrueckt else 4.0)
	# Symbol
	var glyphe: String = k[3]
	var px := 8.0 if r >= 55.0 else (6.0 if r >= 40.0 else 5.0)
	var sym := m - Vector2(0, 2)
	if glyphe != "":
		ego.anzeige._glyphe(glyphe, sym + Vector2(2, 3), px, Color(0, 0, 0, 0.75))
		ego.anzeige._glyphe(glyphe, sym, px, farbe.lightened(0.15) if bereit else farbe)
	elif id == "ring":
		var f := ego.brakk.fortschritt
		ego._male_ring(ci, m, 17.0, f.ringe[clampi(f.gewaehlt, 0, f.ringe.size() - 1)])
	if _knapp():
		if id == "aktion":
			_text(ci, m, _aktion_text() if not _knapp_treppe() else _treppe_text(), 20, Color.WHITE)   # gewählter Ring: _male_ringsymbol
		elif id == "sprung" or id == "feld" or id == "bauliste":
			_text(ci, m, tr(str(k[4]), "touch"), 18, Color.WHITE)
		elif id == "weg":
			_text(ci, m, tr("Abbruch") if ego.ringwerk._feld_zielt else tr("Weglegen", "touch"), 16, Color.WHITE)
		return   # keine Sekunden, keine Beschriftung unter den Knöpfen
	if offen and rest > 0.0 and _sek_rest(id) > 0.0:
		_text(ci, m + Vector2(0, r * 0.5), "%d" % ceili(_sek_rest(id)), 20, Color.WHITE)
	# Beschriftung
	if id == "aktion":
		_text(ci, m, _aktion_text(), 20, Color.WHITE)
	elif id == "weg":
		_text(ci, m, tr("Abbruch") if ego.ringwerk._feld_zielt else tr("Weglegen", "touch"), 16, Color.WHITE)
	elif id == "feld" or id == "bauliste" or id == "sprung":
		_text(ci, m, tr(str(k[4]), "touch"), 18, Color.WHITE)
	elif not offen:
		_text(ci, m + Vector2(0, r + 14.0), tr("ab St.%d", "erfahrung") % int(BrakkFortschritt.AB[id]), 16, Color(0.75, 0.78, 0.84))
	else:
		_text(ci, m + Vector2(0, r + 14.0), (tr("Ziehen") if id == "anker" and ego.lichtwerk._haken >= 0.0 else tr(str(k[4]), "touch")) if not (id == "treppe" and ego.brakk.oben) else (tr("Brücke") if not ego.lichtwerk._bruecke_ziel().is_empty() else tr("Hinunter")), 16, Color.WHITE)


## Knopf eines Helden mit Kit (Variante B): wie Brakks Knöpfe, aber mit dem Symbol der Aktion aus seiner Leiste,
## Abklingen nur als Bogen. Pauls Zauberknopf zeigt die eingelegten Elemente als Punkte.
func _male_kit_knopf(ci: Control, k: Array) -> void:
	var id: String = k[0]
	var m: Vector2 = _an(k[1])
	var r: float = k[2]
	var taste := _kit_taste(id) if id == "aktion" else (str(k[3]) if k.size() > 3 else "")
	var was := _kit_was(taste) if taste != "" else ""
	if id == "aktion" and taste == "":
		_male_knopf(ci, ["aktion", k[1], r, "", ""])   # Lage (Bauen, Truppe, Ringe, Setzen): goldener Knopf mit Wort
		return
	if id in ["weg", "feld", "bauliste"]:
		_male_knopf(ci, [id, k[1], r, "", tr(str({"weg": "Weglegen", "feld": "Feld", "bauliste": "Bauen"}[id]), "touch")])
		return
	var z := [0.0, true, false]
	if id == "waffe":
		was = _waffe_naechste()
		z = [float((ego.kit as EgoSonde)._wechsel_rest), true, false]
	elif was != "":
		z = _kit_info(was)
	var rest := clampf(float(z[0]), 0.0, 1.0)
	var offen := bool(z[1])
	var laeuft := bool(z[2])
	var bereit := offen and rest <= 0.0
	var gedrueckt := _gedrueckt(id)
	var farbe := LICHT if bereit else (Color(0.78, 0.82, 0.88) if offen else Color(0.52, 0.55, 0.6))
	if id == "aktion":
		farbe = Stil.GOLD
	elif str(k[4]) == "elem":
		farbe = PaulZauber.FARBE[taste]
	elif laeuft:
		farbe = ego.kit.leiste_farbe()
	if gedrueckt:
		m += Vector2(0, 2)
	ci.draw_circle(m + Vector2(0, 4), r, Color(0, 0, 0, 0.45))
	ci.draw_circle(m, r, Color(0.03, 0.04, 0.07, 0.86 if gedrueckt else 0.78))
	if bereit or laeuft:
		ci.draw_circle(m, r * 0.86, Color(farbe, 0.16 if not (gedrueckt or laeuft) else 0.3))
	if bereit and str(k[4]) == "bereit":
		var puls := 0.5 + 0.5 * sin(Time.get_ticks_msec() / 260.0)
		ci.draw_arc(m, r + 4.0, 0.0, TAU, 56, Color(farbe, 0.22 + 0.18 * puls), 6.0)   # erscheint: jetzt einsetzen
	if offen and rest > 0.0:
		ci.draw_arc(m, r - 6.0, -PI / 2.0, -PI / 2.0 + TAU * rest, 48, Color(0, 0, 0, 0.7), 10.0)
	ci.draw_arc(m, r, 0.0, TAU, 56, Color(farbe, 1.0 if offen else 0.7), 6.0 if gedrueckt else 4.0)
	_male_kit_symbol(ci, id, was, m, r, farbe.lightened(0.2) if bereit else farbe)
	if id == "haupt" and ego.kit is EgoPaul:
		var slots: Array[String] = (ego.kit as EgoPaul).zauber.slots
		for i in slots.size():   # eingelegte Elemente als Punkte unten im Knopf
			var p := m + Vector2((i - (slots.size() - 1) / 2.0) * 18.0, r * 0.62)
			ci.draw_circle(p, 7.0, Color(0, 0, 0, 0.8))
			ci.draw_circle(p, 5.0, PaulZauber.FARBE[slots[i]])


func _male_kit_symbol(ci: Control, id: String, was: String, m: Vector2, r: float, farbe: Color) -> void:
	var k := 2.0 if r >= 55.0 else 1.5
	var ton := Color.WHITE.lerp(farbe, 0.35)
	if id == "aktion" and was == "treppe":
		_text(ci, m, _treppe_text(), 18, Color.WHITE)   # Paul: Treppe/Brücke/Hinunter als Wort wie bei Brakk
		return
	if ego.kit is EgoPaul:
		var art := (ego.kit as EgoPaul).leiste_symbol(was)
		if was == "sprung":
			art = ""
		if art != "" and PaulSymbole.zeichne(ci, art, m, k, ton):
			return
	if HeldSymbole.zeichne(ci, was, m, k, ton):
		return
	if HeldSymbole.glyphe(ci, was, m, 4.0 if r >= 55.0 else 3.0, farbe):
		return
	if was == "sprung" or was == "schweben":
		_text(ci, m, tr("Sprung", "touch"), 18, Color.WHITE)
		return
	ego.anzeige._glyphe(was, m, 5.0, farbe)


# ------------------------------------------------------------------ Ringleiste und Wisch-Lehre

const LEISTE_MS := 2000                # so lange bleibt die Ringleiste offen (nach dem letzten Tipp)
const LEISTE_R := 40.0
const LEISTE_ABSTAND := 92.0
const WISCH_HINWEIS := "touch_ring_wisch"


func _ringe_da() -> bool:
	var f := ego.brakk.fortschritt
	return f != null and not f.ringe.is_empty() and _sichtbar("aktion")


## Kleines Ringsymbol oben rechts am Kontextknopf: antippen öffnet die Ringleiste.
func _ringsymbol_mitte() -> Vector2:
	var k := _kit_eintrag("aktion")
	return _an(k[1]) + Vector2(1, -1) * float(k[2]) * 0.8


func _ringsymbol_bei(p: Vector2) -> bool:
	return _ringe_da() and p.distance_to(_ringsymbol_mitte()) <= 26.0


func leiste_auf() -> void:
	if _ringe_da():
		_leiste_bis = Time.get_ticks_msec() + LEISTE_MS
		_wisch_gesehen()


func _leiste_offen() -> bool:
	return _leiste_bis >= 0 and _ringe_da()


## Mitten der Ringe in der Leiste über dem Kontextknopf (eine Zeile, ab sechs Ringen zwei).
func _leiste_mitten() -> Array:
	var f := ego.brakk.fortschritt
	var n := f.ringe.size()
	var je := n if n <= 5 else ceili(n / 2.0)
	var unten := _ringsymbol_mitte() + Vector2(0, -LEISTE_R - 34.0)
	var liste: Array = []
	for i in n:
		var zeile := i / je
		var spalte := i % je
		var in_zeile := je if zeile == 0 else n - je
		var x := unten.x + (spalte - (in_zeile - 1) / 2.0) * LEISTE_ABSTAND
		liste.append(Vector2(x, unten.y - zeile * LEISTE_ABSTAND))
	var rechts := 1280.0 + _d().x - 21.0 - LEISTE_R   # 12 Bildpunkte Abstand zum Rand
	var ueber := 0.0
	for m: Vector2 in liste:
		ueber = maxf(ueber, m.x - rechts)
	for i in liste.size():
		liste[i] = (liste[i] as Vector2) - Vector2(ueber, 0)
	return liste


func _leiste_eintrag_bei(p: Vector2) -> int:
	var mitten := _leiste_mitten()
	for i in mitten.size():
		if p.distance_to(mitten[i]) <= LEISTE_R + 6.0:
			return i
	return -1


func _male_ringsymbol(ci: Control) -> void:
	if not _ringe_da():
		return
	var f := ego.brakk.fortschritt
	var m := _ringsymbol_mitte()
	ci.draw_circle(m, 17.0, Color(0.03, 0.04, 0.07, 0.9))
	ci.draw_arc(m, 17.0, 0.0, TAU, 32, Color(Stil.GOLD, 0.9), 2.0)
	ego._male_ring(ci, m, 12.0, f.ringe[clampi(f.gewaehlt, 0, f.ringe.size() - 1)])


func _male_leiste(ci: Control) -> void:
	if not _leiste_offen():
		return
	var f := ego.brakk.fortschritt
	var mitten := _leiste_mitten()
	var box := Rect2(mitten[0], Vector2.ZERO)
	for m: Vector2 in mitten:
		box = box.expand(m)
	box = box.grow(LEISTE_R + 10.0)
	ci.draw_rect(box, Color(0.03, 0.04, 0.07, 0.82))
	ci.draw_rect(box, Color(Stil.GOLD, 0.8), false, 2.0)
	for i in mitten.size():
		var m: Vector2 = mitten[i]
		var an := i == f.gewaehlt
		var farbe := ego._ring_farbe(f.ringe[i])
		ci.draw_circle(m, LEISTE_R, Color(farbe, 0.28 if an else 0.1))
		ci.draw_arc(m, LEISTE_R, 0.0, TAU, 48, Color(farbe, 1.0 if an else 0.55), 5.0 if an else 3.0)
		ego._male_ring(ci, m, 24.0, f.ringe[i])
	var name := tr(str(BrakkFortschritt.RINGE.get(f.ringe[f.gewaehlt], {}).get("name", "")))
	_text(ci, Vector2(box.get_center().x, box.position.y - 16.0), name, 18, ego._ring_farbe(f.ringe[f.gewaehlt]))


## Erstes Mal mit Ringen: ein Finger wischt über den Kontextknopf (einmal je Profil).
func _wisch_lehre(delta: float) -> void:
	if _wisch_t >= 0.0:
		_wisch_t += delta
		if _wisch_t > 3.2:
			_wisch_gesehen()
		return
	if _ringe_da() and not bool(Profil.einstellung(WISCH_HINWEIS, false)):
		_wisch_t = 0.0


func _wisch_gesehen() -> void:
	_wisch_t = -1.0
	if not bool(Profil.einstellung(WISCH_HINWEIS, false)):
		Profil.setze_einstellung(WISCH_HINWEIS, true)


func _male_wisch(ci: Control) -> void:
	if _wisch_t < 0.0:
		return
	var k := _kit_eintrag("aktion")
	var m := _an(k[1])
	var t := fmod(_wisch_t, 1.6) / 1.2   # zweimal hin und her
	var a := clampf(minf(t * 5.0, (1.0 - t) * 5.0), 0.0, 1.0) if t <= 1.0 else 0.0
	var x := lerpf(-70.0, 70.0, ease(clampf(t, 0.0, 1.0), -2.0))
	for i in 5:   # Spur
		var sp := m + Vector2(x - i * 14.0, 0)
		ci.draw_circle(sp, 14.0 - i * 2.0, Color(1, 1, 1, 0.16 * a * (1.0 - i / 5.0)))
	ci.draw_circle(m + Vector2(x, 0), 18.0, Color(1, 1, 1, 0.55 * a))
	ci.draw_arc(m + Vector2(x, 0), 18.0, 0.0, TAU, 32, Color(1, 1, 1, 0.9 * a), 3.0)
	_text(ci, m + Vector2(0, -float(k[2]) - 64.0), tr("Wischen oder Ringsymbol: Ring wechseln"), 18, Color(Stil.GOLD, maxf(a, 0.6)))


## Text mit dunklem Schatten – auf hellem Gras und Himmel lesbar.
func _text(ci: Control, mitte: Vector2, text: String, groesse: int, farbe: Color) -> void:
	Stil.schreibe_mittig(ci, mitte + Vector2(2, 2), text, groesse, Color(0, 0, 0, 0.85))
	Stil.schreibe_mittig(ci, mitte, text, groesse, farbe)


func _sek_rest(id: String) -> float:
	match id:
		"lanze":
			return ego._lanze_rest
		"tumble":
			return ego._tumble_rest
		"anker":
			return ego.lichtwerk._anker_rest
		"saeule":
			return ego.saeule._saeule_rest
		"zeitlupe":
			return ego.saeule._zeitlupe_rest
		"treppe":
			return ego.lichtwerk._bruecke_cd if ego.brakk.oben else ego.brakk.e_rest
	return 0.0


## Überstand der sicheren Fläche gegenüber 1280×720 (aspect expand, in Knopf-Einheiten).
func _d() -> Vector2:
	return (SichererRand.sicher().size / SichererRand.faktor() - Vector2(1280.0, 720.0)).max(Vector2.ZERO)


## Knopf-Ort aus dem 1280×720-Entwurf an die Kante: rechte Hälfte an die rechte, alles an die untere Kante.
func _an(p: Vector2) -> Vector2:
	var d := _d()
	return p + Vector2(d.x if p.x > 640.0 else 0.0, d.y)



func _treppe_text() -> String:
	if not ego.brakk.oben:
		return tr("Treppe", "touch")
	return tr("Brücke") if not ego.lichtwerk._bruecke_ziel().is_empty() else tr("Hinunter")
