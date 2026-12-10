class_name Sprache extends RefCounted
## Sprachwahl Deutsch / Englisch (nur statisch, kein Autoload).
##
## Der deutsche Text ist der Schlüssel: `tr("Zurück")` im Knoten, `Sprache.t("Zurück")` überall sonst. Die englischen
## Texte liegen als PO-Dateien in `res://sprache/en/` (Aufbau und Regeln: LIESMICH.md, Abschnitt „Sprache“).
##
## Falle Rückfall-Sprache: Sind englische Übersetzungen im TranslationServer und die Sprache steht auf "de", zeigt
## Godot trotzdem Englisch. Darum sind bei Deutsch gar keine Übersetzungen eingetragen, bei Englisch alle, und die
## Sprache steht auf genau "en". `paul_tafel.gd` erkennt Deutsch daran, dass es kein Übersetzungsobjekt gibt.

const ORDNER := "res://sprache/en"
const SPRACHEN: Array[String] = ["de", "en"]
const NAMEN := {"de": "Deutsch", "en": "English"}   # sprache: fest (Sprachnamen stehen immer in ihrer eigenen Sprache)

static var wahl := "de"
## Ob die Sprachwahl im Startmenü steht, hängt am Debug-Build; sprachtest.gd setzt das hier zum Prüfen auf false.
static var debug := OS.is_debug_build()

static var _aktiv := ""                         # zuletzt gesetzte Sprache ("" = noch nie gesetzt)
static var _uebersetzungen: Array[Translation] = []   # die geladenen PO-Dateien (einmal geladen, dann gemerkt)
static var _fehlt: Fehlt = null


## Stellt die Sprache um. Ein zweiter Aufruf mit derselben Sprache tut nichts (das Startmenü ruft das bei jedem Aufbau).
static func setze(code: String) -> void:
	if not code in SPRACHEN:
		code = "de"
	wahl = code
	if code == _aktiv:
		return
	_aktiv = code
	if code == "en":
		for u in _lade():
			TranslationServer.add_translation(u)
		if _fehlt != null:
			TranslationServer.add_translation(_fehlt)
	else:
		for u in _uebersetzungen:
			TranslationServer.remove_translation(u)
		if _fehlt != null:
			TranslationServer.remove_translation(_fehlt)
	TranslationServer.set_locale(code)


static func _lade() -> Array[Translation]:
	if _uebersetzungen.is_empty():
		for datei in DirAccess.get_files_at(ORDNER):
			if datei.get_extension() == "po":
				var u := load(ORDNER.path_join(datei)) as Translation
				if u != null:
					_uebersetzungen.append(u)
	return _uebersetzungen


## Übersetzt außerhalb von Knoten (statische Funktionen, Klassen ohne Knoten, Lambdas). Im Knoten: tr().
static func t(text: String, kontext: String = "") -> String:
	return String(TranslationServer.translate(text, kontext))


## Einzahl/Mehrzahl, wie tr_n().
static func tn(einzahl: String, mehrzahl: String, n: int, kontext: String = "") -> String:
	return String(TranslationServer.translate_plural(einzahl, mehrzahl, n, kontext))


## Dezimalzahl als Text: auf Deutsch mit Komma, auf Englisch mit Punkt.
static func komma(text: String) -> String:
	return text.replace(".", ",") if wahl == "de" else text


## Steht die Sprachwahl im Startmenü? Im Web-Export (Release) erst, wenn Werte.SPRACHWAHL_FREI an ist.
static func sichtbar() -> bool:
	return Werte.SPRACHWAHL_FREI or debug


## Läuft Godot mit einem Skript als Hauptschleife (-s / --script, also ein Werkzeug oder Test aus werkzeuge/)?
## Dann ist die erste Wahl Deutsch, egal welche Systemsprache (Tests vergleichen deutsche Texte). sprachtest.gd setzt das.
static var skriptlauf := _ist_skriptlauf()


static func _ist_skriptlauf() -> bool:
	for a in OS.get_cmdline_args():
		if a == "-s" or a.begins_with("--script"):
			return true
	return false


## Sprache beim Laden der Einstellungen: der gespeicherte Wert, beim ersten Start die Systemsprache
## (Deutsch → de, sonst en), bei einem Skriptlauf Deutsch. Solange die Wahl unsichtbar ist, immer Deutsch.
static func beim_laden(gespeichert: String, system: String = OS.get_locale_language()) -> String:
	if not sichtbar():
		return "de"
	if gespeichert in SPRACHEN:
		return gespeichert
	if skriptlauf:
		return "de"
	return "de" if system == "de" else "en"


# ------------------------------------------------------------------ Fehlt-Protokoll

## Schreibt ab jetzt jeden Text mit, der auf Englisch ohne Übersetzung durch tr()/Sprache.t() geht.
## Knöpfe und Labels schlagen ihren schon übersetzten Text noch einmal nach; solche Zeilen tauchen hier auch auf.
static func fehlt_mitschreiben() -> void:
	if _fehlt != null:
		return
	_fehlt = Fehlt.new()
	if _aktiv == "en":
		TranslationServer.add_translation(_fehlt)


## Die mitgeschriebenen Texte (mit Kontext als "kontext|text"), sortiert.
static func fehlt() -> PackedStringArray:
	var aus := PackedStringArray()
	if _fehlt != null:
		for k: String in _fehlt.texte:
			aus.append(k)
		aus.sort()
	return aus


## Eine weitere en-Übersetzung, die nichts übersetzt und nur mitschreibt. Sie prüft selbst, ob eine PO-Datei den
## Text kennt, damit es nicht darauf ankommt, in welcher Reihenfolge Godot die Übersetzungen fragt.
class Fehlt extends Translation:
	var texte: Dictionary = {}

	func _init() -> void:
		locale = "en"

	func _get_message(text: StringName, kontext: StringName) -> StringName:
		_merke(text, kontext)
		return &""

	func _get_plural_message(text: StringName, mehrzahl: StringName, n: int, kontext: StringName) -> StringName:
		_merke(text, kontext)
		return &""

	func _merke(text: StringName, kontext: StringName) -> void:
		if text == &"":
			return
		for u in Sprache._uebersetzungen:
			if u.get_message(text, kontext) != &"":
				return
		texte[String(text) if kontext == &"" else "%s|%s" % [kontext, text]] = true
