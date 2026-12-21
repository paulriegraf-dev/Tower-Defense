class_name Musik
## Hintergrundmusik (16.11.2026). Ein Spieler hängt direkt an der Wurzel und überlebt so das Neuladen der Szene.
##   Musik.spiele(baum, "menue") / "ingame" – blendet weich über, ein schon laufendes Stück startet nicht neu.
## Die Stücke sind Schleifen aus PixelLab (MP3): das Intro läuft einmal, dann wiederholt sich der Teil zwischen
## "start" und "ende" nahtlos (bei "ende" springt der Spieler zurück auf "start"), der Schluss erklingt nie.
## Die Schleife macht der Mischer selbst (`_schleife`: AudioStreamMP3 mit loop, loop_offset und einer
## „Beat“-Länge bis "ende") – auf den Punkt genau, mit kurzer Überblendung und unabhängig von der Bildrate. Vorher sprang
## _process mit seek(): Der Schlag klang kurz an, dann gut 20 ms Stille, dann noch einmal. Der Sprung in _process bleibt
## als Netz für den Browser, der die Datei am Stück abspielt und diese Schleife nicht kennt.
## Die Marken sitzen auf dem Schlag; hinter "ende" spielt die Datei noch dasselbe wie hinter "start" (Menü mindestens
## 20 s, Spiel 5 s, gemessen), ein später Sprung trifft also denselben Klang.
## Lautstärke über Werte.musik in Prozent (Einstellungen, 10er-Schritte). Im Spiel spielt die Musik leiser als im Menü.

const STUECKE := {
	"menue": {"pfad": "res://assets/Musik/td-battler-menue-take-2-loop.mp3", "db": -13.0, "start": 46.092, "ende": 132.48},
	"ingame": {"pfad": "res://assets/Musik/td-battler-ingame-lebendig-take-2-loop-take-2.mp3", "db": -19.0, "start": 46.417, "ende": 90.27},
	# Bosskampf im Brakk-Modus (Befehl 24, Herausforderer und Bossarena) – spielt nemesis_herausforderer.gd
	# (Drohne) selbst, nicht über spiele(); PixelLab-Schleife, Marken laut PixelLab
	"boss": {"pfad": "res://assets/Musik/td-brakk-bosskampf-loop.mp3", "db": -15.0, "start": 43.305, "ende": 136.902},   # Fassung B
	# 21.12. (Paul): Befehl 24 hat eigene Musik nach Phase, alle 150 BPM wie die Bossmusik – order24.gd _musik_pflegen.
	# Flucht/Sabotage (leise, angespannt), Jagd (treibend, eine Stufe unter dem Boss), Überläufer (Gegenschlag). PixelLab, je Take 2, Schleifen-Marken laut PixelLab; Pegel so, dass Flucht etwa wie die Ingame-Musik, Jagd und Gegenschlag knapp unter dem Boss liegen.
	"b24_flucht": {"pfad": "res://assets/Musik/td-befehl24-flucht-loop.mp3", "db": -21.0, "start": 47.392, "ende": 143.39},
	"b24_jagd": {"pfad": "res://assets/Musik/td-befehl24-jagd-loop.mp3", "db": -17.0, "start": 54.219, "ende": 169.428},
	"b24_gegenschlag": {"pfad": "res://assets/Musik/td-befehl24-gegenschlag-loop.mp3", "db": -16.0, "start": 44.536, "ende": 130.942},
}
const BLENDE_SEK := 1.5


## Lautstärke in dB für einen Prozentwert (0 = stumm).
static func prozent_db(prozent: int) -> float:
	return -80.0 if prozent <= 0 else linear_to_db(prozent / 100.0)

static var _aktuell := ""


## Spieler; springt selbst an der Schleifenmarke zurück, falls der Mischer es nicht getan hat (Browser).
class Spieler extends AudioStreamPlayer:
	var start := 0.0
	var ende := 0.0
	const NETZ_SEK := 0.1
	func _process(_delta: float) -> void:
		if playing and ende > start:
			var pos := get_playback_position()   # so weit ist gemischt – genau dort muss es weitergehen (nicht die Hörzeit)
			if pos >= ende + NETZ_SEK:
				seek(start + (pos - ende))


static var _s: Spieler = null
static var _blende: Tween = null


## Der eine Spieler. 2.12. (Block Q4): über die Referenz statt über den Namen gesucht – angehängt wird er erst am Ende des
## Bilds, zwei Aufrufe im selben Bild legten sonst zwei Spieler an, und beide spielten.
static func _spieler(baum: SceneTree) -> Spieler:
	if not is_instance_valid(_s):
		for n: Node in baum.root.get_children():
			if n is Spieler or "Musik" in str(n.name):
				n.queue_free()
		_s = Spieler.new()
		_s.name = "Musik"   # sprache: fest (Knotenname)
		_s.process_mode = Node.PROCESS_MODE_ALWAYS
		baum.root.add_child.call_deferred(_s)
	return _s


## Schleife im Mischer: ein „Beat“ von der Länge bis "ende", danach weiter bei "start".
static func _schleife(strom: AudioStreamMP3, e: Dictionary) -> void:
	strom.loop = true
	strom.loop_offset = float(e["start"])
	strom.beat_count = 1
	strom.bpm = 60.0 / float(e["ende"])


static func spiele(baum: SceneTree, art: String) -> void:
	if art == _aktuell or not STUECKE.has(art):
		return
	_aktuell = art
	var e: Dictionary = STUECKE[art]
	if not ResourceLoader.exists(e["pfad"]):
		return
	var strom: AudioStream = load(e["pfad"])
	_schleife(strom as AudioStreamMP3, e)
	var s := _spieler(baum)
	var ziel: float = float(e["db"]) + prozent_db(Werte.musik) + _duell_db
	if _blende != null:
		_blende.kill()   # ein schneller Wechsel: nur die letzte Überblendung gilt
	var tw := baum.create_tween()
	_blende = tw
	tw.set_process_mode(Tween.TWEEN_PROCESS_IDLE)
	tw.set_ignore_time_scale(true)
	if s.playing:
		tw.tween_property(s, "volume_db", -60.0, BLENDE_SEK * 0.5)
	tw.tween_callback(func():
		s.start = float(e.get("start", 0.0))
		s.ende = float(e.get("ende", 0.0))
		s.stream = strom
		s.volume_db = -60.0
		s.play())
	tw.tween_property(s, "volume_db", ziel, BLENDE_SEK)


## Nach dem Umstellen der Lautstärke im Menü.
static func lautstaerke(_baum: SceneTree) -> void:
	if is_instance_valid(_s) and STUECKE.has(_aktuell):
		_s.volume_db = float(STUECKE[_aktuell]["db"]) + prozent_db(Werte.musik) + _duell_db


## Befehl 24 – Herausforderung: die Musik wird dünner.
static var _duell_db := 0.0

static func duell(baum: SceneTree, an: bool) -> void:
	_duell_db = Werte.HERAUSFORDERER_MUSIK_DB if an else 0.0
	lautstaerke(baum)
