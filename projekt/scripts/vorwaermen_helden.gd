class_name VorwaermenHelden
extends Node
## Bilder der Helden, die sonst erst beim ersten Einsatz aus Code gebaut oder per get_image() zurückgelesen werden
## (im Browser teuer, ein Hänger mitten im Kampf): hier gleich nach dem Einstieg, je Bild höchstens eine Aufgabe,
## damit kein einzelnes Bild lange steht. Hängt als Kind an der Ego-Sicht (ego_modus.starten).
##  - HeldWaffenbild: alle Waffen-/Handbilder (Bilder mit Ärmel, Energiezelle).
##  - Schulter-Sicht: alle Streifen des Helden (im Übungsgelände aller Helden) – sonst lädt der erste Wechsel [F9]
##    oder Heldenwechsel einige MB Texturen auf einmal; dazu Fußlinie und Mündungsblitze.
##  - Paul: die Effektbilder der Zauber.
##  - Im Browser die Klänge des Helden, in Befehl 24 auch die des Gefechts und das Boss-Musikstück (Sample-Anmeldung).
##
## Bereit-Meldung für Ladebild und Beam (Einstieg in den Brakk-Modus): VorwaermenHelden.bereit() ist true, wenn das
## Shader-Vorwärmen (ShaderHalter) und dieser Pflichtteil fertig sind; fortschritt() gibt 0..1 über beides.

static var _offen := 0          # Aufgaben aller laufenden Vorwärmer (es gibt höchstens einen je Ego-Sicht)
static var _gesamt := 0

var ego: Node
var _aufgaben: Array[Callable] = []


## Shader vorgewärmt und Helden-Bilder vorbereitet? (Ladebild/Beam warten darauf.)
static func bereit() -> bool:
	return not ShaderHalter.laeuft() and _offen <= 0


## 0..1 über Shader-Vorwärmen und Helden-Bilder zusammen.
static func fortschritt() -> float:
	var h := 1.0 if _gesamt <= 0 or _offen <= 0 else 1.0 - float(_offen) / float(_gesamt)
	return minf(ShaderHalter.fortschritt(), h) if ShaderHalter.laeuft() else h


func _init(p_ego: Node) -> void:
	ego = p_ego
	name = "VorwaermenHelden"
	process_mode = Node.PROCESS_MODE_ALWAYS
	for n: String in HeldWaffenbild.BILDER:
		_aufgaben.append(HeldWaffenbild.bilder.bind(n))
	var helden: Array = [Werte.anfuehrer]
	if p_ego.get("spiel") != null and p_ego.spiel.get("tutorial") is BrakkTutorial:
		helden = Werte.SCHULTER_BILDER.keys()   # Übungsgelände: Heldenwechsel jederzeit
	for h: String in helden:
		for pfad: String in HeldSchulter.streifen_pfade(h, true):
			_aufgaben.append(_vorladen.bind(pfad))
	if OS.has_feature("web") and p_ego.get("spiel") != null and p_ego.spiel.get("order24") != null:
		_aufgaben.append(_boss_musik)
	if OS.has_feature("web"):
		var vorn: Array = KLAENGE.get(Werte.anfuehrer, []).duplicate()
		if p_ego.get("spiel") != null and p_ego.spiel.get("order24") != null:
			vorn.append_array(KLAENGE_B24)
		for art: String in Ton.namen():
			if vorn.any(func(v: String) -> bool: return art.begins_with(v)):
				_aufgaben.append(_klang.bind(art))
	if Werte.anfuehrer == "paul":
		var d := DirAccess.open(PaulZauber.FX)
		if d != null:
			for f: String in d.get_files():
				f = f.trim_suffix(".import").trim_suffix(".remap")
				if f.ends_with(".png"):
					_aufgaben.append(PaulZauber.bild.bind(f.get_basename()))
	_offen = _aufgaben.size()
	_gesamt = _aufgaben.size()


func _vorladen(pfad: String) -> void:
	var t := HeldSchulter._lade(pfad)
	HeldSchulter.vorrat[pfad] = t
	if t != null:
		HeldSchulter.fusslinie(t)
		HeldSchulter.muendungen(t)


## Browser: Godot dekodiert ein Stück beim ersten Abspielen ganz (Sample-Wiedergabe) – beim Boss-Musikstück ~300 ms mitten
## im Auftritt des Herausforderers. Hier vorab anmelden; der Strom bleibt geladen, damit die Anmeldung gilt.
var _musik: AudioStream = null

## Anfänge der Klangnamen, die vorab angemeldet werden (bei längeren Klängen hält das erste Abspielen das Bild 50 ms und mehr an).
const KLAENGE := {"paul": ["paul_"], "sonde7": ["sonde_"], "irrtuermer": ["irr_", "cockpit_", "pliplop_"],
	"brakk": ["brakk", "saeule", "anker", "treppe", "zeitlupe", "klinge", "ladestrahl"]}
const KLAENGE_B24 := ["hit-", "death", "truppe_", "turm_", "schild_", "sprengladung", "elite_", "boss_", "wellenstart", "alert", "ui-achievement", "funkrauschen", "beamen", "tarnen", "tf-stone", "myr_"]

func _klang(art: String) -> void:
	var strom := Ton._strom(art)
	if strom != null and not AudioServer.is_stream_registered_as_sample(strom):
		AudioServer.register_stream_as_sample(strom)


func _boss_musik() -> void:
	var e: Dictionary = Musik.STUECKE.get("boss", {})
	if e.is_empty() or not ResourceLoader.exists(str(e["pfad"])):
		return
	_musik = load(str(e["pfad"]))
	Musik._schleife(_musik as AudioStreamMP3, e)   # Schleife vor der Anmeldung setzen – das Sample übernimmt sie
	if not AudioServer.is_stream_registered_as_sample(_musik):
		AudioServer.register_stream_as_sample(_musik)


## Die Ego-Sicht kann die Umgebung nach dem ersten Vorwärmen der HD-Ansicht noch ändern (Pauls Spielautomat bringt
## ein Punktlicht mit – andere Shader-Varianten). Dann noch einmal vorwärmen, solange das Ladebild steht;
## bei gleicher Umgebung tut ShaderHalter.vorwaermen nichts.
func _ready() -> void:
	var hd: Variant = ego.get("hd")
	if hd is Node3D and (hd as Node).get("kamera") is Camera3D:
		ShaderHalter.vorwaermen.call_deferred(hd, (hd as Node).get("kamera"), BrakkFx.alle_sheets())
	if ego is EgoModus:
		Trockenlauf.starten.call_deferred(ego as EgoModus)   # Fähigkeiten einmal bildlich hinter dem Ladebild


func _process(_d: float) -> void:
	if not _aufgaben.is_empty():
		_aufgaben.pop_front().call()
		_offen = _aufgaben.size()


func _exit_tree() -> void:
	HeldSchulter.vorrat.clear()
	_offen = 0
	_gesamt = 0
