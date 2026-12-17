class_name VorwaermenHelden
extends Node
## Bilder der Helden, die sonst erst beim ersten Einsatz aus Code gebaut oder per get_image() zurückgelesen werden
## (im Browser teuer, ein Hänger mitten im Kampf): hier gleich nach dem Einstieg, je Bild höchstens eine Aufgabe,
## damit kein einzelnes Bild lange steht. Hängt als Kind an der Ego-Sicht (ego_modus.starten).
##  - HeldWaffenbild: alle Waffen-/Handbilder (Bilder mit Ärmel, Energiezelle).
##  - Schulter-Sicht: alle Streifen des Helden (im Übungsgelände aller Helden) – sonst lädt der erste Wechsel [F9]
##    oder Heldenwechsel einige MB Texturen auf einmal; danach welche Bilder einen Mündungsblitz zeigen.
##  - Paul: die Effektbilder der Zauber.
##  - Befehl 24 im Browser: das Boss-Musikstück (Sample-Anmeldung).
##
## Bereit-Meldung für Ladebild und Beam (Einstieg in den Brakk-Modus): VorwaermenHelden.bereit() ist true, wenn das
## Shader-Vorwärmen (ShaderHalter) und dieser Pflichtteil fertig sind; fortschritt() gibt 0..1 über beides.

static var _offen := 0          # Aufgaben aller laufenden Vorwärmer (es gibt höchstens einen je Ego-Sicht)
static var _gesamt := 0

var ego: Node
var _aufgaben: Array[Callable] = []
var _gehalten: Array[Texture2D] = []   # vorgeladene Streifen bleiben im Speicher, damit load() später nichts kostet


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
		for pfad: String in HeldSchulter.streifen_pfade(h):
			_aufgaben.append(_vorladen.bind(pfad))
	if OS.has_feature("web") and p_ego.get("spiel") != null and p_ego.spiel.get("order24") != null:
		_aufgaben.append(_boss_musik)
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
	if ResourceLoader.exists(pfad):
		var t := load(pfad) as Texture2D
		if t != null:
			_gehalten.append(t)


## Browser: Godot dekodiert ein Stück beim ersten Abspielen ganz (Sample-Wiedergabe) – beim Boss-Musikstück ~300 ms mitten
## im Auftritt des Herausforderers. Hier vorab anmelden; der Strom bleibt geladen, damit die Anmeldung gilt.
var _musik: AudioStream = null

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
		return
	_schulter_muendung()


func _exit_tree() -> void:
	_offen = 0
	_gesamt = 0


## Schulter-Sicht: je Bild einen noch nicht ausgewerteten Streifen auswerten.
func _schulter_muendung() -> void:
	var s: Object = ego.get("schulter")
	if s == null or not s.has_method("_muendungs_bilder"):
		return
	var streifen: Variant = s.get("_streifen")
	var fertig: Variant = s.get("_muendung")
	if not (streifen is Dictionary and fertig is Dictionary):
		return
	for name: String in streifen:
		if not (fertig as Dictionary).has(name):
			s.call("_muendungs_bilder", name)
			return
