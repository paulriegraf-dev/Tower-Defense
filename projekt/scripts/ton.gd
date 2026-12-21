class_name Ton
## Kampfgeräusche (16.11.2026). Die Klänge stammen aus Terrain-Conquester (dort im Browser erzeugt, hier als OGG
## aufgenommen, assets/ton). Paul: „weniger ist mehr“ – deshalb:
##   - Geräusche aus dem Gefecht (Schüsse, Tod) nur, wenn die Quelle im Bild liegt; je näher herangezoomt, desto
##     lauter (ganz heraus NORMAL_FERN_DB leiser). Einzelne Treffer klingen gar nicht.
##   - Meldungen (Wellenstart, Bauen, Explosionen) immer.
##   - höchstens 2 gleiche Klänge zugleich, 0,09 s Abstand, insgesamt höchstens 8 Stimmen; Tonhöhe schwankt leicht.
## Lautstärke über Werte.toene in Prozent (Einstellungen, 10er-Schritte).

const ZOOM_AB := 0.0   # auf jeder Zoomstufe hörbar – leiser, je weiter weg (Lautstärke in den Einstellungen)
const GLEICHE := 2
const ABSTAND := 0.09
const STIMMEN := 8
const EGO_HOERWEITE := 12.0   # Felder – so weit hört Brakk Schüsse in der Ego-Sicht
const EGO_NAH_DB := 1.0       # direkt neben ihm
const EGO_FERN_DB := -12.0    # am Rand der Hörweite
const EGO_ROGUE_DB := 3.0     # Befehl 24: Angriffe der Verteidiger noch deutlicher
## Grundlautstärke je Klang (dB), damit kein Klang heraussticht.
const PEGEL := {
	"tc-rail": -12.0, "tc-plasma": -4.0, "tc-blaster": -6.0, "tc-grenade": -6.0, "tc-pistol": -4.0, "tc-heavy": -10.0,
	# Myriaden-Geschütz in Befehl 24 (PixelLab): satt, aber unter Funk und Alarm
	"myr_mg_anlauf": -12.0, "myr_mg_schleife": -13.0, "myr_mg_auslauf": -12.0, "myr_mg_ueberhitzt": -9.0, "myr_mg_einschlag": -13.0,   # 21.12. Paul: neue Schleife (10 Einzelschüsse/s mit Bassschlag) und Einschlag, mehr Wucht
	"myr_mg_landung": -8.0, "myr_holo_auf": -17.0, "myr_holo_treffer": -17.0, "myr_holo_bruch": -10.0,
	"tc-arc": -8.0, "myr-launch": -6.0, "hit-boom": -9.0, "hit-pboom": -6.0, "hit-thud": -4.0, "death-myr": -6.0,
	"death-tc": -3.0, "tf-earth": -8.0, "tf-stone": -6.0, "alert": -4.0, "ui-klick": -6.0,
	# Brakk-Mode (Ego-Sicht), mit PixelLab erzeugt (WAV)
	"brakk-schuss-a": -17.0, "brakk-schuss-b": -17.0, "brakk-treffer": -12.0, "brakk-kill": -9.0,   # Waffen deutlich leiser, damit die übrigen Klänge hörbar bleiben
	# eigene Klänge (PixelLab). Die Dateien sind alle auf −3 dBFS gebracht und damit 10–25 dB lauter als
	# die alten – die Pegel gleichen das aus (gemessen, siehe Bericht block-d2.md).
	"ui-hover": -17.5, "ui-klick-neu": -14.0, "ui-gesperrt": -21.0, "ui-fenster-auf": -20.0, "ui-fenster-zu": -21.0, "ui-dialog-pop": -23.0,
	"ui-tipp-a": -20.0, "ui-tipp-b": -24.0, "ui-holo-tipp-a": -21.0, "ui-holo-tipp-b": -25.5, "ui-achievement": -20.0, "reiter": -16.0, "modus_frei": -14.5, "rangliste_zeile": -19.5,
	"elo_hoch": -18.0, "elo_runter": -18.0, "gold_zaehlen": -15.0, "paul_muenzflug": -12.0, "wellenstart": -17.5, "sieg": -16.0, "niederlage": -15.5,
	"boss_auftritt": -15.5, "boss_telegraph": -20.0, "funkspruch": -21.5, "funkrauschen": -20.0,
	"tarnen": -17.0, "boss_sturzflug": -16.0, "boss_duesenstart": -17.0,   # Bosse: Scharfschütze taucht ab, Sonde 7 stürzt und startet
	"frost": -28.0, "funk": -41.0, "heil": -32.0, "lanze": -23.5, "batterie": -23.5, "schild_auf": -24.0, "schild_treffer": -26.5, "schild_bruch": -20.5,
	"minigun": -27.0, "laser": -30.5,
	# Funkturm −5,5 dB (und nur noch alle 2,7 s), Fahnenträger −3 dB, Frostturm −3 dB, Heilturm −4 dB
	"hund_biss": -31.0, "hund_bellen": -31.0, "sphaere": -29.0, "rauchwerfer": -24.5, "belagerung": -20.5, "fahne_signal": -29.0, "sprenger_ticken": -25.0,
	"zeitlupe": -11.5, "klinge": -12.5, "ladestrahl_laden": -9.0, "ladestrahl_loesen": -1.0, "saeule": -12.5, "anker": -11.5, "treppe": -11.0,
	"ringwechsel": -10.5, "ueberhitzt": -16.0, "abkuehlen": -4.5,
	"beamen": -6.0, "sprengladung_an": -17.0, "sprengladung_ticken": -16.5, "sprengladung_zuenden": -17.5, "medkit": -16.5,
	# Sonde 7, Irrtürmer, PliPlop, Cockpit (Paul, WAV, auf −3 dBFS gebracht). Pegel = Ziel „wirkt“ minus
	# gemessene Lautheit (lautester 400-ms-Moment, wie D2); Ziele im Bericht Bericht-B2. Schleifen leise.
	"sonde_mp_schuss": -12.0, "sonde_mp_salve": -15.5, "sonde_laser_schleife": -25.5, "sonde_schrot": -15.0, "sonde_sondengewehr": -15.0,
	"sonde_granatwerfer": -13.0, "sonde_granate_einschlag": -15.5, "sonde_schild_auf": -19.5, "sonde_schweben_schleife": -24.0,
	"sonde_teleport": -18.0, "sonde_schub": -18.5, "sonde_heilpuls": -18.5,
	# Vorgabe Paul: „viel zu zahm“ / „zu weich“ – MP und Fingerpistole neu und härter (PixelLab; alte als *_alt.wav), je
	# Pegel so gesetzt, dass sie rund 3 dB kräftiger wirken als vorher; Nachladen der MP (Magazin) neu
	"sonde_mp_nachladen": -16.0,
	"irr_fingerpistole": -15.0, "irr_hack_schleife": -27.0, "irr_ueberladung": -14.0, "irr_schnipp_plop": -7.5, "irr_grosser_plop": -17.0,
	"pliplop_rollen": -24.0, "pliplop_schuss": -17.0, "pliplop_stuetzen": -19.0,
	"cockpit_einstieg": -9.5, "cockpit_frost_disk": -17.5, "cockpit_geschuetz_schuss": -17.0, "cockpit_lanze_strahl": -15.5,
	"cockpit_moerser_abschuss": -17.0, "cockpit_moerser_einschlag": -15.5, "cockpit_turm_zerfall": -17.5,
	# Vorgabe Paul: „Klänge der Ulti zum Angriffstempo“ – gekürzte Einzelschüsse – die langen Dateien (1,5 s beim Geschütz)
	# liefen bei 0,1 s Takt zu einem Brei ineinander
	# Vorgabe Paul: „R intensivieren, Fingergun/Hierher anpassen, MP härter wie Klon-Blaster“ – PixelLab neu,
	# vorne Stille gekürzt, −3 dBFS; MP, Fingerpistole, Cockpit rund 2–3 dB kräftiger (alte im Git-Verlauf)
	"cockpit_geschuetz_kurz": -14.0, "cockpit_frost_kurz": -17.5, "cockpit_moerser_kurz": -17.0, "cockpit_lanze_kurz": -15.5,
	# Vorgabe Paul: „doppelte Klänge durch eigene ersetzen, Schüsse modern“ – PixelLab, Stereo, −3 dBFS; Pegel = Ziel „wirkt“
	# minus Lautheit (lautester 400-ms-Moment). Verteidiger je rund 1,5 dB kräftiger als die alten tc-*-Klänge
	# (alte bleiben als Ersatz in assets/ton), Pauls Koffer/Stempel etwa so laut wie die UI-Ereignisse.
	"paul_koffer_landet": -6.5, "paul_koffer_auf": -0.5, "paul_akten": -3.0, "paul_stempel": -4.0, "paul_marke": -5.5,
	"paul_befoerderung": -17.0, "paul_kapsel": -8.0, "paul_muenzen": -10.0, "paul_glitzer": -4.0, "paul_kasse": -9.5,
	"paul_schnipp": -15.5, "paul_schmiergeld": -7.0, "paul_muenzregen": -7.0, "paul_klammer": -3.0,
	"paul_serie": -24.0, "paul_serie_ende": -20.0,   # Glocke ab dem 4. Auftrag, Abschluss ab dem 6. (PaulNachlauf)
	"paul_agentur": -8.0, "paul_boerse": -10.0, "paul_schranke": -12.0, "paul_inkasso": 3.0, "paul_kette": -12.5,
	"paul_strafe": -17.0, "paul_aufstieg": -15.0, "paul_rang": -19.0,
	# Vorgabe Paul: „die schießen viel – nicht überlappend, nicht anstrengend“ – Schüsse auf 0,24–0,38 s gekürzt (ausgeblendet,
	# Tiefpass 9,5 kHz), Pegel 1 dB unter den alten tc-*; Abstand und Höchstzahl gleichzeitig in ABSTAND_JE / GLEICHE_JE
	"turm_geschuetz": -18.0, "truppe_blaster": -28.0, "truppe_rail": -26.5, "truppe_plasma": -29.0, "truppe_granate": -27.5,   # Paul: Geschütz, Blaster, Plasma = B; Railgun, Granate = A
	# MG-Stellung (PixelLab, −3 dBFS): Nestschuss leicht/schwer knapp über den Truppenschüssen, Einstieg und Ausbau darüber
	"mg_schuss": -28.0, "mg_schuss_schwer": -24.5, "mg_einstieg": -21.0, "mg_ausbau": -17.0,
	# Truppenturm: Stampfen und Verwandlung etwa wie eine Explosion, der Reparaturstrahl leise darunter
	"koloss_stampf": -16.0, "koloss_wandel": -21.0, "werkstatt_strahl": -20.0,
	"elite_ankuendigung": -13.0, "boss_ankuendigung": -14.5,   # Elite = Kandidat B, Boss = A
}
## Zuschlag (dB) im Normalmodus, auf PEGEL: Verteidiger und MG-Nester lagen dort 10 bis 20 dB unter Türmen und Helden
## und gingen unter. Reihenfolge der Lautheit: Truppen < MG-Nest < Geschützturm < Helden. In der Ego-Sicht gilt nur PEGEL.
const NORMAL_PLUS := {"truppe_blaster": 8.0, "truppe_plasma": 8.0, "truppe_granate": 5.0, "truppe_rail": 3.0, "minigun": 6.0, "laser": 4.0,
	"mg_schuss": 12.0, "mg_schuss_schwer": 9.0, "mg_einstieg": 4.0, "abkuehlen": -9.0, "heil": 9.0, "funk": 4.0, "hit-thud": 2.0}
const NORMAL_FERN_DB := -4.0   # ganz herausgezoomt so viel leiser als ganz nah
## eigener Mindestabstand und eigene Höchstzahl gleichzeitig je Klang (Standard ABSTAND / GLEICHE).
const ABSTAND_JE := {"myr_mg_einschlag": 0.09, "myr_holo_treffer": 0.08,
	"sonde_mp_schuss": 0.06, "cockpit_geschuetz_schuss": 0.07, "cockpit_geschuetz_kurz": 0.06,   # Cockpit-Dauerfeuer
	"turm_geschuetz": 0.08, "truppe_blaster": 0.06, "truppe_rail": 0.12, "truppe_plasma": 0.1, "truppe_granate": 0.1,
	"mg_schuss": 0.08, "mg_schuss_schwer": 0.1, "mg_einstieg": 0.25,
	"koloss_stampf": 0.3, "werkstatt_strahl": 0.5}   # Verteidiger-Schüsse
const GLEICHE_JE := {"sonde_mp_schuss": 5, "cockpit_geschuetz_schuss": 5, "cockpit_geschuetz_kurz": 3,
	"turm_geschuetz": 2, "truppe_blaster": 3, "truppe_rail": 2, "truppe_plasma": 2, "truppe_granate": 2,
	"mg_schuss": 3}
## eigene Tonhöhe je Klang (Standard 1,0) – diese schwanken nur um ±TONHOEHE_STREUUNG, alle anderen um ±0,06.
const TONHOEHE := {"reiter": 0.75}
const TONHOEHE_STREUUNG := 0.02
## Klingt auch, wenn alle Stimmen belegt sind. 2.12. (Block D2): dazu die Klänge, die an die Stelle von „alert“ traten.
const IMMER := ["alert", "wellenstart", "sieg", "niederlage", "boss_auftritt", "saeule", "zeitlupe"]

static var _laeuft := {}        # Klang -> Array der Endzeiten
static var _stimmen: Array = []
static var _stroeme := {}


static func _jetzt() -> float:
	return Time.get_ticks_msec() / 1000.0


## Geräusch aus dem Gefecht an einem Weltpunkt: nur nah herangezoomt und im Bild.
## `ersatz`: dieser Klang, solange es zu `art` keine Datei gibt (2.12., Block D2).
static func am_ort(spiel: Node, art: String, ort: Vector2, ersatz := "") -> void:
	if spiel == null or not spiel.is_inside_tree():
		return
	# Ego-Sicht – nach Abstand zu Brakk statt nach dem Bild: auch Schüsse von hinten und der Seite sind zu
	# hören, nah deutlich lauter, mit Richtung (links/rechts). In Befehl 24 noch etwas kräftiger.
	var ego: Variant = spiel.get("ego")
	var kom: Variant = spiel.get("kommandant")
	if ego != null and kom != null and is_instance_valid(kom) and bool(spiel.get("brakk_modus")):
		var weg: Vector2 = ort - (kom as Node2D).position
		var felder := weg.length() / Werte.ZELLE
		if felder > EGO_HOERWEITE:
			return
		var rechts: Vector3 = ego._rechts()
		var seite_ego := 0.0 if felder < 0.3 else clampf(weg.normalized().dot(Vector2(rechts.x, rechts.z).normalized()), -1.0, 1.0)
		var plus := EGO_ROGUE_DB if spiel.get("order24") != null else 0.0
		spiele(spiel, art, lerpf(EGO_NAH_DB, EGO_FERN_DB, clampf(felder / EGO_HOERWEITE, 0.0, 1.0)) + plus, seite_ego * 0.8, ersatz)
		return
	var z: float = spiel.zoom_anteil() if spiel.has_method("zoom_anteil") else 1.0
	if z < ZOOM_AB:
		return
	var bild: Vector2 = spiel.welt_zu_bild(ort)
	var gr := spiel.get_viewport().get_visible_rect().size
	if bild.x < -40.0 or bild.y < -40.0 or bild.x > gr.x + 40.0 or bild.y > gr.y + 40.0:
		return
	var nah := (z - ZOOM_AB) / (1.0 - ZOOM_AB)
	spiele(spiel, art, lerpf(NORMAL_FERN_DB, 0.0, nah) + float(NORMAL_PLUS.get(art, 0.0)), (bild.x / gr.x) * 2.0 - 1.0, ersatz)


## Meldung (Wellenstart, Bauen …): klingt immer. Fehlt die Datei zu `art`, klingt `ersatz`; fehlt auch die, bleibt es still.
## `ab` = Startstelle in Sekunden (nur für `art` selbst, der Ersatz beginnt vorn).
## `hoehe` > 0: genau diese Tonhöhe, ohne die zufällige Streuung (z. B. steigende Reihe in Halbtönen).
static func spiele(spiel: Node, art: String, db := 0.0, seite := 0.0, ersatz := "", ab := 0.0, hoehe := 0.0) -> void:
	if Werte.toene <= 0 or spiel == null or not spiel.is_inside_tree():
		return
	var gewollt := art
	art = _vorhanden(art, ersatz)
	if art == "":
		return
	if art != gewollt:
		ab = 0.0
	if art in UI_KLANG:
		var bild_nr := Engine.get_process_frames()
		if art in UI_WEICH and bild_nr - _ui_bild <= 1:
			return
		_ui_bild = bild_nr
		_ui_ms = Time.get_ticks_msec()
	var t := _jetzt()
	var liste: Array = (_laeuft.get(art, []) as Array).filter(func(e: float): return e > t)
	_stimmen = _stimmen.filter(func(e: float): return e > t)
	if _stimmen.size() >= STIMMEN and not art in IMMER:
		return
	if liste.size() >= int(GLEICHE_JE.get(art, GLEICHE)) or (not liste.is_empty() and t - (float(liste[-1]) - _laenge(art)) < float(ABSTAND_JE.get(art, ABSTAND))):
		return
	var strom := _strom(art)
	if strom == null:
		return
	var s := AudioStreamPlayer.new()
	s.stream = strom
	s.volume_db = float(PEGEL.get(art, -6.0)) + db + Musik.prozent_db(Werte.toene) + randf_range(-1.0, 1.0)
	s.pitch_scale = hoehe if hoehe > 0.0 else _tonhoehe(art)
	s.process_mode = Node.PROCESS_MODE_ALWAYS
	s.finished.connect(s.queue_free)
	if ab > 0.0:
		s.tree_entered.connect(s.play.bind(ab))
	else:
		s.autoplay = true
	spiel.get_tree().root.add_child.call_deferred(s)   # auch, während die Szene noch aufgebaut wird (z. B. Tutorial-Frage beim Start)
	var ende := t + _laenge(art) - ab
	liste.append(ende)
	_laeuft[art] = liste
	_stimmen.append(ende)


## Gibt es die Datei zu `art`?
static func da(art: String) -> bool:
	return _strom(art) != null


## gehaltener Klang (Schleifen wie Laser, Schweben, Hack; auch ein Einzelklang, der abbrechen soll).
## Jedes Bild (oder bei Beginn/Ende) mit `an` aufrufen: wird `an` wahr, startet er (ab `ab` Sekunden), wird es falsch,
## endet er sofort. Schleifen laufen nahtlos (Import „Forward“), ein Einzelklang einmal. `kennung` trennt zwei Rollen
## desselben Klangs. Ohne Datei bleibt es still (Rückfall regelt der Aufrufer). Pausiert mit dem Spiel.
static var _gehalten := {}      # Kennung -> AudioStreamPlayer
static func halte(spiel: Node, art: String, an: bool, db := 0.0, ab := 0.0, kennung := "") -> void:
	var k := kennung if kennung != "" else art
	var s: Variant = _gehalten.get(k)
	if not an or Werte.toene <= 0 or spiel == null or not spiel.is_inside_tree():
		if _gehalten.has(k):
			if is_instance_valid(s):
				(s as Node).queue_free()
			_gehalten.erase(k)
		return
	var pegel := float(PEGEL.get(art, -6.0)) + db + Musik.prozent_db(Werte.toene)
	if _gehalten.has(k):
		if is_instance_valid(s):
			(s as AudioStreamPlayer).volume_db = pegel
		return   # läuft schon (oder ist als Einzelklang schon durch)
	var strom := _strom(art)
	if strom == null:
		return
	var p := AudioStreamPlayer.new()
	p.stream = strom
	p.volume_db = pegel
	p.finished.connect(p.queue_free)
	p.tree_entered.connect(p.play.bind(ab))
	spiel.get_tree().root.add_child.call_deferred(p)
	_gehalten[k] = p


## Läuft der gehaltene Klang gerade (für Tests)?
static func haelt(kennung: String) -> bool:
	return _gehalten.has(kennung) and is_instance_valid(_gehalten[kennung])


static func _tonhoehe(art: String) -> float:
	var streuung := TONHOEHE_STREUUNG if TONHOEHE.has(art) else 0.06
	return float(TONHOEHE.get(art, 1.0)) + randf_range(-streuung, streuung)


## 16.12.: alle Klangdateien beim Spielstart laden (sonst lädt der erste Schuss, Sprung oder Spell seine Datei im Spiel).
static func alle_laden() -> void:
	for art: String in namen():
		_strom(art)


## Namen aller Klangdateien.
static func namen() -> PackedStringArray:
	var aus := PackedStringArray()
	var d := DirAccess.open("res://assets/ton")
	if d == null:
		return aus
	for datei in d.get_files():
		var f := datei.trim_suffix(".import").trim_suffix(".remap")
		if (f.ends_with(".ogg") or f.ends_with(".wav")) and not aus.has(f.get_basename()):
			aus.append(f.get_basename())
	return aus


static func _strom(art: String) -> AudioStream:
	if not _stroeme.has(art):
		var pfad := "res://assets/ton/%s.ogg" % art
		if not ResourceLoader.exists(pfad):
			pfad = "res://assets/ton/%s.wav" % art   # auch WAV (PixelLab-Klänge)
		_stroeme[art] = load(pfad) if ResourceLoader.exists(pfad) else null
	return _stroeme[art]


## `art`, wenn es die Datei gibt, sonst `ersatz`, sonst "". Je fehlendem Namen eine Warnung (nur Editor/Debug).
static var _fehlt := {}
static func _vorhanden(art: String, ersatz := "") -> String:
	if _strom(art) != null:
		return art
	if not _fehlt.has(art):
		_fehlt[art] = true
		if OS.is_debug_build():
			push_warning("Klang „%s“ fehlt (assets/ton/%s.ogg) – %s." % [art, art, "Ersatz „%s“" % ersatz if ersatz != "" else "bleibt still"])
	return _vorhanden(ersatz) if ersatz != "" else ""


static func _laenge(art: String) -> float:
	var s := _strom(art)
	return s.get_length() if s != null else 0.2


## Abschussklang je Truppe (nach ihrem Bildblatt).
static func fuer_truppe(daten: Dictionary, typ: String = "") -> String:
	# Nach der Truppenart (Einheit.typ): ab Stufe 2 heißen die Blätter gun_*/sni_*/pla_*, am Dateinamen war die Art
	# dann nicht mehr zu erkennen. Ohne Typ wie bisher nach dem Blatt.
	var b := typ if typ != "" else str(daten.get("blatt", ""))
	if "scharfschuetze" in b:
		return _vorhanden("truppe_rail", "tc-rail")   # neue, modernere Schüsse (alte tc-* als Ersatz)
	if "plasmawerfer" in b:
		return _vorhanden("truppe_plasma", "tc-plasma")
	if "technogunner" in b:
		return _vorhanden("truppe_blaster", "tc-blaster")
	if "pilot" in b:
		return _vorhanden("truppe_granate", "tc-grenade")
	return _vorhanden("truppe_blaster", "tc-blaster")


# ------------------------------------------------------------------ Oberfläche (2.12., Block D2)
## Höchstens ein Klang je Klick: Öffnet, schließt oder sperrt ein Klick etwas, klingt nur das – nicht noch der Klick.
## Echte Knöpfe (Button) bekommen Klick, Überfahren und „gesperrt“ von selbst (`knoepfe`, einmal aus main.gd), gezeichnete
## Menüs rufen `klick` und `drueber` selbst.

const UI_KLANG := ["ui-klick", "ui-klick-neu", "ui-fenster-auf", "ui-fenster-zu", "ui-gesperrt", "ui-dialog-pop", "funkspruch", "funkrauschen", "reiter", "rangliste_zeile",
	"modus_frei", "wellenstart", "sieg", "niederlage"]
const UI_WEICH := ["ui-klick", "ui-klick-neu", "ui-fenster-auf", "ui-fenster-zu"]   # treten zurück, wenn im selben Bild schon ein UI-Klang kam
const HOVER_MS := 80        # höchstens ein Überfahr-Klang je 0,08 s
static var _ui_bild := -10
static var _ui_ms := -1000
static var _hover_ms := -1000
static var _hover_maus := Vector2(-1, -1)


## Knopf-Klick. Erst nach der Aktion: Was sie selbst an UI-Klang spielt, geht vor. `spiel` darf dabei verschwinden.
## wieder der alte Klang; „ui-klick-neu“ bleibt für die direkten Aufrufe (Countdown, Säule …).
static func klick(spiel: Node, db := 0.0) -> void:
	if spiel != null and spiel.is_inside_tree():
		spiele.call_deferred(spiel.get_tree().root, "ui-klick", db)


## Maus fährt auf einen Knopf: nur bei bewegter Maus (Menüs bauen ihre Knöpfe unter der Maus neu) und nicht am Touchgerät.
static func drueber(spiel: Node) -> void:
	var jetzt := Time.get_ticks_msec()
	if spiel == null or not spiel.is_inside_tree() or jetzt - _hover_ms < HOVER_MS or jetzt - _ui_ms < HOVER_MS or Touch.ohne_maus():
		return
	var maus := spiel.get_tree().root.get_mouse_position()
	if maus.distance_to(_hover_maus) < 1.0:
		return
	_hover_maus = maus
	_hover_ms = jetzt
	spiele(spiel, "ui-hover")


## Alle echten Knöpfe, auch die, die später dazukommen.
static func knoepfe(baum: SceneTree) -> void:
	if baum.has_meta("ton_knoepfe"):
		return
	baum.set_meta("ton_knoepfe", true)
	baum.node_added.connect(_neuer_knoten)
	for b: Node in baum.root.find_children("*", "BaseButton", true, false):
		_neuer_knoten(b)


static func _neuer_knoten(n: Node) -> void:
	if not (n is BaseButton) or n.has_meta("ton"):
		return
	n.set_meta("ton", true)
	var b := n as BaseButton
	b.pressed.connect(klick.bind(b))
	b.mouse_entered.connect(_knopf_drueber.bind(b))
	b.gui_input.connect(_knopf_eingabe.bind(b))


static func _knopf_drueber(b: BaseButton) -> void:
	if not b.disabled and not b is Fabrikmenue.Feld:   # im Fabrik- und Turmmenü kein Überfahr-Klang
		drueber(b)


static func _knopf_eingabe(event: InputEvent, b: BaseButton) -> void:
	if b.disabled and event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		spiele(b, "ui-gesperrt")


# ------------------------------------------------------------------ Tippen (2.12., Block D2)
## Text, der Zeichen für Zeichen erscheint: je 2. Zeichen ein Tick (ui-holo-tipp-a/-b im Wechsel), Leerzeichen still, Satzende
## einen Halbton tiefer. Eigener Spieler: zählt nicht zu den Stimmen und ohne die Sperre für gleiche Klänge.

const TIPP_SATZENDE := 0.944
const TIPP_SPRUNG := 6      # mehr neue Zeichen in einem Bild: übersprungen – sofort still
const TIPP_HOEHE := {"sonde": 1.15, "brakk": 0.9}
static var _tipp: AudioStreamPlayer = null
static var _tipp_nr := 0


## `vorher`/`jetzt`: Zahl der sichtbaren Zeichen vor und nach diesem Bild (wie Label.visible_characters, -1 = alle).
static func tippe(spiel: Node, text: String, vorher: int, jetzt: int, sprecher := "sonde") -> void:
	if jetzt < 0:
		jetzt = text.length()
	if vorher < 0 or jetzt <= vorher or spiel == null or not spiel.is_inside_tree():
		return
	if jetzt - vorher > TIPP_SPRUNG:
		if is_instance_valid(_tipp):
			_tipp.stop()
		return
	if vorher == 0:
		_tipp_nr = 0
	var klang := ""
	var satzende := false
	for z in text.substr(vorher, jetzt - vorher):
		if z.strip_edges() == "":
			continue
		_tipp_nr += 1
		satzende = z in [".", "!", "?"]
		if satzende or _tipp_nr % 2 == 1:
			klang = "ui-holo-tipp-a" if _tipp_nr % 4 < 2 else "ui-holo-tipp-b"
	if klang == "" or Werte.toene <= 0 or _vorhanden(klang) == "":
		return
	if not is_instance_valid(_tipp):
		_tipp = AudioStreamPlayer.new()
		_tipp.process_mode = Node.PROCESS_MODE_ALWAYS
		_tipp.max_polyphony = 2   # der neue Tick schneidet den vorigen nicht hart ab (kein Knacken bei 55 Zeichen/s)
		spiel.get_tree().root.add_child(_tipp)
	_tipp.stream = _strom(klang)
	_tipp.volume_db = float(PEGEL[klang]) + Musik.prozent_db(Werte.toene)
	_tipp.pitch_scale = float(TIPP_HOEHE.get(sprecher, 1.0)) * (TIPP_SATZENDE if satzende else 1.0)
	_tipp.play()
