class_name Startmenue extends CanvasLayer
## Startmenü (16.11.2026, schlicht wie bei anderen Tower-Defense-Spielen): Titel, darunter eine senkrechte Liste.
##   Spielen        → Los, Karte normal/groß, Tutorial an/aus
##   Sandbox        → Sandbox spielen / Szenario bauen (18.11.)
##   Phantom-Modus  → Angreifen / Verteidigen
##   Einstellungen  → Grafik, Vollbild, Mauern, Übersicht
##   Beenden
## Oben rechts das Profil (18.11.): Spitzname und Statistiken. Im Phantom-Modus rechts die Rangliste (online, Elo).
## Maus oder Tasten (↑ ↓ wählen, Enter bestätigt, Esc zurück). Gezeichnet im UI-Raster 640×360 (zweifach skaliert).
## Hintergrund ist eine kleine 3D-Bühne (startmenue.tscn, scripts/ui/menue_buehne.gd)
## im eigenen SubViewport – Brakk und die Truppen auf dem Wall, Blick ins Tal. Hauptmenü: Logo groß oben links, Liste
## mit Symbolen rechts, Infofeld unten links (statt Kleinzeilen), oben rechts Symbolknöpfe (Profil, Übersicht,
## Einstellungen, Beenden; auch mit ← →). Unterseiten: schneller Schnitt in die dunkle Tusche-Szene, die Tafel blendet
## ein; Phantom-Menü bei Nacht; Anführer als hängende Banner. Zeiten in scripts/ui/ui_bewegung.gd.
## Frühere Fassungen: _vor_startmenue/ (Knopfliste, Basislager, Basisstraße), _vor_startmenue_2/ (Liste über der Kaserne).

signal gewaehlt(sandbox: bool)
signal phantom_gewaehlt(art: String, pfad: String)
signal tutorial_gewaehlt
signal uebersicht_gewaehlt
signal brakk_gewaehlt   # Brakk-Mode

const Stil := preload("res://scripts/ui/ui_stil.gd")
const LICHT := Color("7fe0ff")
const KUPFER_HELL := Color("ffb070")
const LISTE_X := 56.0              # Unterseiten: Liste links auf einer Tafel (26.11.: ohne Kleinzeilen, enger)
const LISTE_Y := 80.0
const ZEILE_H := 20.0
const BREITE := 300.0
const HAUPT_X := 416.0             # Hauptmenü – Liste rechts mittig
const HAUPT_Y := 118.0
const HAUPT_B := 208.0
const HAUPT_H := 26.0
const HANDY_ZEILE := 36.0          # Zeilenhöhe am Handy (Tippfläche), dort beginnt die Liste der Unterseiten höher
const HANDY_LISTE_Y := 44.0
const INFO_X := 16.0               # Infofeld unten links (wächst nach oben)
const INFO_UNTEN := 344.0
const INFO_B := 300.0
const TUSCHE := Color("c9b48a")    # Tafelstil „Platte“: Rahmen und Titel (passt zum Tusche-Ton der Bühne)
const TUSCHE_HELL := Color("f0dcb0")
const ALT_Y := 128.0               # altes Startmenü (Vergleich): Liste links mit Kleinzeilen
const ALT_H := 24.0
## Symbolknöpfe oben rechts im Hauptmenü: [id, Symbol, Name]
const KNOEPFE := [["profil", "kopf", "Profil"], ["uebersicht", "buch_offen", "Übersicht"], ["einstellungen", "zahnrad", "Einstellungen"], ["beenden", "tuer", "Beenden"]]   # sprache: fest (Kennung, übersetzt beim Zeichnen)
const BUEHNE := preload("res://startmenue.tscn")
## Tafeln der Unterseiten = Hologramm aus Brakks Handschuh (nur im Startmenü).
const SZENE := "res://assets/neu/menue/szene/"
const HOLO := Color("8a5cff")          # Technoclan-Lila
const HOLO_HELL := Color("c9a8ff")
const HOLO_TEXT := Color("c8f4ff")     # Text: Cyan/Weiß
const HOLO_ARM := 0.15                 # Brakk hebt den linken Arm, der Handschuh leuchtet auf …
const HOLO_STRAHL := 0.2               # … der Strahl wächst von der Handfläche zur Tafel …
const HOLO_BREITE := 0.1               # … die Tafel entfaltet sich: erst die Breite …
const HOLO_HOEHE := 0.1                # … dann die Höhe
const HOLO_ZU := 0.3                   # Zurück: Tafel fällt in den Strahl, die Hand verglimmt
## Adresse von Terrain Conquester für das Emblem unten rechts. Leer = Emblem ausgeblendet (TC noch nicht öffentlich).
const TC_ADRESSE := "https://paulriegraf-dev.github.io/Terrain-Conquester/"

var spiel: Node                    # setzt main.gd
var _welt: Flaeche
var _bilder := {}
var _seite := "haupt"              # haupt, spielen, phantom, einstellungen
var _wahl := 0
var _maus := Vector2(-100, -100)
var _zeit := 0.0
var _tutorial := false
var _elitewellen := bool(Profil.einstellung("elitewellen", false))   # Spielen → „Elitewellen (Beta)“, Standard aus, bleibt gemerkt
var _wahl_karte := "felsenpass"    # Karte auf der Seite „Herausforderungen“
var _wahl_herausforderung := ""      # Herausforderung auf derselben Seite ("" = keine)
var _meldung := ""
var _meldung_gold := false          # Hinweis statt Warnung (Phantom-Bericht)
var _karte_profil := ""                # offene Spielerkarte (Profil-ID), "" = zu
var _rang_treffer: Array = []        # [Rechteck, Profil-ID] der Ranglistenzeilen (Klick öffnet die Spielerkarte)
var _bilanz_rect := Rect2()          # eigene Bilanz im Phantom-Menü (klickbar)
var _funk: Funkfenster              # Sonde 7 im Phantom-Menü (Einführung)
var _eintraege: Array = []         # [Text, Aktion, Untertitel, Farbe]
# Titelbild: nur beim ersten Öffnen nach Programmstart, eine Taste/ein Klick führt zur Liste.
# die echte Bühne stark weich, darüber die Marke hoch; nach „Start“ lässt Brakk die Unschärfe mit
# einer Abtastwelle von seiner Konsole verschwinden, die Marke setzt sich als Marke quer oben links (siehe „Titelbild“ unten).
static var _titel_gesehen := false
var _titel_tipp_start := randi() % 7   # Grundlagen-Tipp im Titelbild – mit welchem es beginnt
var _grund: ColorRect
var _titel := false
var _titel_klick := -1.0            # _echt beim Klick auf „Start“ (-1 = Titel wartet)
var _titel_ende := -10.0            # _echt, als der Titel in die Hauptliste überging
var _deck: ColorRect                # #140a22 über der Bühne: sie blendet daraus ein
var _weich_a: SubViewport           # Bühne in 1/4 und 1/16 der Größe (Titel-Unschärfe, nur am PC)
var _weich_b: SubViewport
var _marke_vp: SubViewport          # Marke hoch und quer als ein Bild (Bildschirmpixel), zum Auflösen in Abtastzeilen
var _titel_licht := 0.0             # Brakks Handschuh im Titel (an _male_holo_ebene)
var _web_gemeldet := 0              # Web: Bilder bis zur Meldung an die Ladeseite (window.tdGestartet)
# Profil und Rangliste (18.11.)
const TAFEL := Rect2(372, 60, 252, 276)
var _eingabe: LineEdit              # unsichtbares Eingabefeld für den Spitznamen (gezeichnet wird selbst)
var _code_modus := false            # das Eingabefeld nimmt gerade einen Entwicklercode auf (Einstellungen)
var _code := ""                     # getippter Code, solange das Feld nicht aktiv ist
## Der Code hat keine Zeile mehr in den Einstellungen. 5 Klicks auf „Version N“ unten innerhalb von
## 3 s öffnen eine kleine Holo-Tafel mit Eingabefeld und „Einlösen“. Kein Hinweis darauf im Spiel.
var _code_tafel := false
var _code_tafel_ab := 0.0
var _version_klicks: Array[float] = []
const VERSION_RECT := Rect2(280, 346, 80, 14)
const CODE_TAFEL := Rect2(210, 132, 220, 84)
var _erststart := false             # erster Start: nach dem Namen fragen
var _laedt := false                 # ein Online-Phantom wird gerade geladen
var _online_stand := -1
# Bühne und Bewegung
var _buehne: MenueBuehne
var _buehne_vp: SubViewport
var _buehne_bild: TextureRect
var _echt := 0.0                    # Sekunden in Echtzeit (das Spiel dahinter läuft mit Engine.time_scale)
var _seite_seit := 0.0              # seit wann die Seite offen ist (Echtzeit; Einblenden, Banner)
var _zeile_t := {}                  # Index -> 0..1, wie weit die Zeile eingerückt ist
var _knopf_wahl := -1               # Symbolknopf oben rechts, der mit ← → gewählt ist (-1 = keiner)
var _holo: Flaeche                  # Ebene unter der Oberfläche: Handschuh, Strahl, Hologramm-Rahmen
# Pixelsauber: _holo und _welt nehmen nur die Eingabe; gezeichnet wird in _ui_vp mit ganzzahligem Faktor, das Bild
# wird „sharp bilinear“ (ganzzahlig nearest, nur der Rest weich) auf die Zielgröße gezogen.
var _ui_vp: SubViewport
var _ui_bild: TextureRect
var _holo_bild: Flaeche
var _welt_bild: Flaeche
var _rand := Rect2(0, 0, 640, 360)  # sichtbare Fläche in UI-Pixeln (Ursprung = Ecke der 640×360-Tafelfläche)
const SCHARF_SHADER := """
shader_type canvas_item;
render_mode blend_premul_alpha;
uniform vec2 tex_groesse = vec2(1.0);
uniform float faktor = 1.0;   // Bildschirmpixel je Texel
void fragment() {
	vec2 texel = UV * tex_groesse;
	vec2 bereich = vec2(0.5 - 0.5 / max(faktor, 1.0));
	vec2 d = fract(texel) - 0.5;
	vec2 f = (d - clamp(d, -bereich, bereich)) * max(faktor, 1.0) + 0.5;
	COLOR = texture(TEXTURE, (floor(texel) + f) / tex_groesse);
}
"""
var _holo_box: StyleBoxTexture
var _zu_rect := Rect2()             # Tafel, die gerade in den Strahl zurückfällt
var _zu_seit := -10.0
## zum Vergleichen zwischen neuem und altem Startmenü umschalten (Einstellungen oder [F2])
var _alt := false
## Entwicklerschalter „Tafelstil: Platte / Hologramm“ – Standard Hologramm, die Platte bleibt zum Vergleich
var _holo_stil := true
## Ansicht „Klippe 2“ = Bühne Klippe, beim Öffnen bleibt Brakk links scharf, die Tafel steht rechts
var _projektion := false
var _haupt_weg: Array = []          # Hauptmenü-Zeilen [Text, Rechteck, Farbe], die beim Öffnen ausblenden („Klippe 2“)
const HAUPT_AUS := 0.2
## Große Unterseiten: eigener Aufbau über die ganze Breite (Anführerkacheln bzw. zweite Tafel rechts) – „Klippe 2“ zeigt
## Brakk dort klein am linken Rand.
const BREITE_SEITEN := ["anfuehrer", "phantom", "herausforderung", "szenarien", "profil", "avatar"]


class Flaeche extends Control:
	var malen: Callable
	var eingabe: Callable
	var ueberall := false   # nimmt Klicks auf der ganzen sichtbaren Fläche an (Kanten-Elemente liegen außerhalb 640×360)
	func _has_point(p: Vector2) -> bool:
		return ueberall or Rect2(Vector2.ZERO, size).has_point(p)
	func _draw() -> void:
		if malen.is_valid():
			malen.call(self)
	func _gui_input(event: InputEvent) -> void:
		if eingabe.is_valid():
			eingabe.call(event)


func _init() -> void:
	layer = 100
	process_mode = Node.PROCESS_MODE_ALWAYS   # die Übersicht pausiert das Spiel – das Menü muss sich trotzdem ausblenden (sonst „friert“ es ein)
	# Hintergrund hinter der Menüfläche – mit sicheren Rändern (iPhone) ist sie etwas kleiner als das Bild
	_grund = ColorRect.new()
	_grund.color = Color("0b0e14")
	_grund.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_grund.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_grund)
	# Bühne „Ausblick“ in einem eigenen SubViewport (eigene 3D-Welt) hinter der Menüfläche
	_buehne_vp = SubViewport.new()
	_buehne_vp.own_world_3d = true
	_buehne_vp.size = Vector2i(1280, 720)
	_buehne_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_buehne = BUEHNE.instantiate() as MenueBuehne
	_buehne.einfach = Touch.ohne_maus()
	var buehne := "klippe2"   # feste Ansicht „Klippe 2“ (Entwickler: Profil-Einstellung „buehne_dev“ überschreibt)
	if str(Profil.einstellung("buehne_dev", "")) != "":
		buehne = str(Profil.einstellung("buehne_dev", ""))
	_projektion = buehne == "klippe2"
	_buehne.szene = buehne   # „Klippe 2“ hat eine eigene, gefüllte Bühne
	_buehne_vp.add_child(_buehne)
	add_child(_buehne_vp)
	_buehne_bild = TextureRect.new()
	_buehne_bild.texture = _buehne_vp.get_texture()
	_buehne_bild.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_buehne_bild.stretch_mode = TextureRect.STRETCH_SCALE
	_buehne_bild.set_anchors_preset(Control.PRESET_FULL_RECT)
	_buehne_bild.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_buehne_bild.material = _buehne.post
	if _buehne.einfach:
		_buehne_bild.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR   # für „sharp bilinear“ (scharf im Post-Shader)
	add_child(_buehne_bild)
	_alt = false   # nur noch die Ansicht „Klippe 2“ – alte Ansichten bleiben im Code, sind aber abgeschaltet
	_holo_stil = str(Profil.einstellung("tafelstil", "hologramm")) != "platte"
	_holo = Flaeche.new()
	_holo.size = Vector2(640, 360)
	_holo.scale = Vector2(Stil.UI_SKALA, Stil.UI_SKALA)
	_holo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_holo.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_holo.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	add_child(_holo)
	_welt = Flaeche.new()
	_welt.size = Vector2(640, 360)
	_welt.scale = Vector2(Stil.UI_SKALA, Stil.UI_SKALA)
	_welt.mouse_filter = Control.MOUSE_FILTER_STOP
	_welt.eingabe = _maus_eingabe
	_welt.ueberall = true
	add_child(_welt)
	_ui_vp = SubViewport.new()
	_ui_vp.transparent_bg = true
	_ui_vp.disable_3d = true
	_ui_vp.gui_disable_input = true
	_ui_vp.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	_ui_vp.size = Vector2i(1920, 1080)
	_holo_bild = Flaeche.new()
	_holo_bild.size = Vector2(640, 360)
	_holo_bild.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_holo_bild.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	_holo_bild.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_holo_bild.malen = _male_holo_ebene
	_ui_vp.add_child(_holo_bild)
	_welt_bild = Flaeche.new()
	_welt_bild.size = Vector2(640, 360)
	_welt_bild.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_welt_bild.malen = _male
	_ui_vp.add_child(_welt_bild)
	add_child(_ui_vp)
	_ui_bild = TextureRect.new()
	_ui_bild.texture = _ui_vp.get_texture()
	_ui_bild.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_ui_bild.stretch_mode = TextureRect.STRETCH_SCALE
	_ui_bild.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var scharf := ShaderMaterial.new()
	scharf.shader = Shader.new()
	scharf.shader.code = SCHARF_SHADER
	_ui_bild.material = scharf
	add_child(_ui_bild)
	_zeige("haupt")
	# am PC fest HD-2D – eine gespeicherte Vogelperspektive/Klassisch wird beim Start auf HD-2D gesetzt
	if not Touch.ohne_maus() and Werte.grafik != "hd" and OS.get_environment("TD_GRAFIK") == "":
		Werte.setze_grafik("hd")
		Werte.speichere_einstellungen()
	_titel = not _titel_gesehen
	_titel_gesehen = true
	if _titel:
		_titel_an()
	_eingabe = LineEdit.new()
	_eingabe.max_length = Profil.NAME_MAX
	_eingabe.modulate = Color(1, 1, 1, 0)
	_eingabe.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_eingabe.position = Vector2(-400, -400)
	_eingabe.size = Vector2(200, 30)
	_eingabe.context_menu_enabled = false
	add_child(_eingabe)
	Online.lade_listen()   # Phantom-Liste und Rangliste schon vorab holen
	Online.erneut()   # nicht angekommene Läufe noch einmal melden
	if Profil.phantom_frei():
		Online.lade_bericht(str(Profil.einstellung("phantom_bericht_seit", "")))   # Phantom-Bericht (was seit dem letzten Besuch geschah)
	if not _titel:
		_frage_namen_beim_ersten_mal()



func _bild(pfad: String) -> Texture2D:
	if not _bilder.has(pfad):
		_bilder[pfad] = load(pfad) if ResourceLoader.exists(pfad) else null
	return _bilder[pfad]


# ------------------------------------------------------------------ Seiten

func _zeige(seite: String) -> void:
	_code_merken()
	if _tippt():
		_eingabe.release_focus()
	if seite == "phantom":
		Online.lade_listen()   # Rangliste auffrischen
	if seite == "profil" and _seite != "profil" and _seite != "avatar":
		_profil_brakk = false   # das Profil öffnet in der Gesamtübersicht
	if seite == "haupt" and _seite != "haupt" and _seite != "anfuehrer":
		_zu_rect = _tafel_rect()   # diese Tafel fällt gleich in den Strahl zurück
		_zu_seit = _echt
	if seite != "haupt" and _seite == "haupt":   # „Klippe 2“ – die Hauptliste blendet aus
		_haupt_weg = []
		for i in _eintraege.size():
			_haupt_weg.append([str(_eintraege[i][0]), _zeile(i), _eintraege[i][3]])
	if is_inside_tree() and seite != _seite and (seite == "haupt" or _seite == "haupt"):
		Ton.spiele(self, "ui-fenster-zu" if seite == "haupt" else "ui-fenster-auf")
	_seite = seite
	_seite_seit = _echt   # Tafel blendet ein, Banner fallen
	_knopf_wahl = -1
	_zeile_t.clear()
	_kartenbild_daten.clear()   # Karten können sich geändert haben (Import, Editor)
	_wahl = 0
	_meldung = ""
	_meldung_gold = false
	if seite != "phantom" and is_instance_valid(_funk):
		_funk.schliessen()
	_baue()
	if seite == "phantom":
		_phantom_einfuehrung()


func _baue() -> void:
	Werte.lade_einstellungen()
	_eintraege = []
	match _seite:
		"haupt":
			# Kurztexte stehen im Infofeld; Einstellungen und Beenden sind Symbolknöpfe oben rechts
			var phantom_text := tr("Deine Verteidigung bleibt als Phantom zurück. Greife die der anderen an.")
			_eintraege = [
				# Reihenfolge nach Wichtigkeit
				[tr("Spielen"), _zeige.bind("spielen"), tr("Verteidige das HQ. 20 Runden."), LICHT],
				["Phantom-Modus", _zeige.bind("phantom"), phantom_text + ("\n" + tr("Neuer Bericht: dein Phantom war im Einsatz.") if Online.bericht_text() != "" else ""), Stil.TEXT] if Profil.phantom_frei() else ["Phantom-Modus", _tafel_auf.bind("phantom"), phantom_text + "\n" + tr(str(SPERR_TAFEL["phantom"]["bedingung"])), GESPERRT],   # erst nach einem Sieg; # sprache: fest („Phantom-Modus“ ist Kennung, übersetzt beim Zeichnen)
				[tr("Brakk-Modus"), _zeige.bind("brakk"), tr("Der Krieg aus Brakks Augen. Classic: 20 Runden. Befehl 24: allein überleben."), Stil.TEXT] if Profil.brakk_modus_frei() else [tr("Brakk-Modus"), _tafel_auf.bind("brakk"), tr("Der Krieg aus Brakks Augen.") + "\n" + tr(str(SPERR_TAFEL["brakk"]["bedingung"])), GESPERRT],   # Unterseite Classic / Befehl 24; 21.11.: erst nach dem ersten Brakk
				["Sandbox", _zeige.bind("sandbox"), tr("Alles frei, nichts zählt. Oder bau ein eigenes Szenario."), Stil.TEXT],   # sprache: fest (Eigenname)
				[tr("Herausforderungen"), _zeige.bind("herausforderung"), tr("Andere Karten, Modifikatoren, fünf besondere Lagen."), Stil.TEXT],
			]
			# Tutorial im Hauptmenü bis zum ersten Sieg, danach unter Spielen als „Tutorial: an/aus“
			if not Profil.phantom_frei():
				_eintraege.insert(1, [tr("Tutorial"), _tutorial_los, tr("Sonde 7 zeigt dir alles. Am Ende geht es direkt ins echte Spiel."), Stil.TEXT])
			if _alt:   # altes Startmenü (Vergleich): Einstellungen und Beenden stehen in der Liste
				_eintraege.append([tr("Einstellungen"), _zeige.bind("einstellungen"), "", Stil.TEXT])
				_eintraege.append([tr("Beenden"), _beenden, "", Stil.TEXT_BLASS])
			# unterbrochene Partie (Seite neu geladen, Spiel geschlossen) ganz oben anbieten
			var runde: int = spiel.zwischenstand_runde() if spiel != null else 0
			if runde > 0:
				var zs: Dictionary = spiel.lies_zwischenstand()
				var lauf_text := PhantomPartie.fortsetzen_text(zs)   # offener Phantom-Lauf: gegen wen, und was „anderes starten“ kostet
				_eintraege.push_front([tr("Fortsetzen") + " · " + tr("Runde %d") % runde, _fortsetzen, lauf_text if lauf_text != "" else tr("Deine unterbrochene Partie") + (" " + tr("im Brakk-Modus") if bool(zs.get("brakk_modus", false)) else "") + ".", KUPFER_HELL])   # auch Brakk-Modus
				_eintraege[1][3] = Stil.TEXT
		"brakk":
			# Classic = der bisherige Brakk-Modus, Befehl 24 = Order 24 (26.11.: ohne „Rogue“ im Namen)
			_eintraege = [
				["Classic", _brakk_mode, tr("20 Runden gegen die Myriaden in der Ego-Sicht."), LICHT],   # sprache: fest (Eigenname)
				[tr("Befehl 24"), _zeige.bind("rogue"), tr("Der Technoclan hat sich gegen Brakk gewandt: allein überleben."), KUPFER_HELL] if Profil.rogue_frei() else [tr("Befehl 24"), _rogue_gesperrt, tr("Erst Classic gewinnen (Runde 20) – dann geht es weiter …"), GESPERRT],
				["Zurück", _zeige.bind("haupt"), "", Stil.TEXT_BLASS],   # sprache: fest (Kennung, übersetzt beim Zeichnen)
			]
			if Profil.rogue_frei():
				_eintraege.insert(2, ["Hangar", _hangar_oeffnen, tr("Deine Jäger aus Befehl 24"), KUPFER_HELL])   # sprache: fest (Eigenname, Kennung); statt der Liste „Meistgesuchte“; 02.12. (N7): gehört zu Befehl 24 (eingerückt, gleiche Farbe)
			if BrakkBossarena.frei():
				_eintraege.insert(_eintraege.size() - 1, [tr("Boss-Arena (Beta-Test)"), _zeige.bind("bossarena"), tr("Testmodus: ein Boss, direkt im Kampfplatz"), Stil.TEXT])   # G2 (27.11., Paul): nur mit Entwicklercode
		"bossarena":
			_eintraege = BrakkBossarena.menue(_baue, _bossarena_los, _zeige.bind("brakk"))   # G2: Inhalt in brakk_bossarena.gd
		"rogue":
			# Order 24 mit Standardwerten oder eine eigene Rogue-Karte aus dem Editor
			_eintraege = [[tr("Befehl 24 · Standardwerte"), _rogue_los.bind(Werte.ORDER24_KARTE_NAME), _karten_text("szenario_order24"), LICHT]]
			for kname: String in Werte.eigene_karten():
				var rg: Variant = Werte.karten_daten(kname).get("regeln", {})
				if rg is Dictionary and str((rg as Dictionary).get("modus", "")) == "rogue":
					_eintraege.append([tr("Eigene: %s") % _karten_titel(kname), _rogue_los.bind(kname), _karten_text(kname), Stil.TEXT])
			if _eintraege.size() == 1:
				_eintraege.append([tr("Eigene Karte laden"), _zeige.bind("rogue"), tr("Noch keine – im Editor (Sandbox → Szenario bauen → Szenarien) aus der Vorlage Befehl 24 speichern."), Stil.TEXT_BLASS])
			_eintraege.append(["Zurück", _zeige.bind("brakk"), "", Stil.TEXT_BLASS])   # sprache: fest (Kennung)
		"sandbox":
			# Sandbox als Unterseite – spielen wie bisher oder eigene Karte bauen
			_eintraege = [
				[tr("Sandbox spielen"), _starte.bind(true, "sandbox"), tr("unendlich Budget, alle Bauwerke ab Runde 1"), LICHT],
				[tr("Szenario bauen"), _szenario_bauen, tr("eigene Karte mit Gelände, Regeln und Wellen"), Stil.TEXT],
				["Zurück", _zeige.bind("haupt"), "", Stil.TEXT_BLASS],   # sprache: fest (Kennung)
			]
		"herausforderung":
			# weitere Karten und Herausforderungen – zählt nicht für Rangliste und Phantome (außer PaulLand ohne Herausforderung)
			var haupt := _wahl_karte == "paulland" and _wahl_herausforderung == ""
			var vorgabe := _karten_anfuehrer(_wahl_karte)   # Szenario gibt den Anführer vor
			_eintraege = [
				[tr("Los geht's"), _herausforderung_los, (tr("wie „Spielen“ – zählt für Rangliste und Phantome") if haupt else tr("zählt nicht für Rangliste und Phantome")) + (" · " + tr("Anführer: %s") % Anfuehrer.name(vorgabe) if vorgabe != "" else ""), LICHT],
				[tr("Karte: %s") % _karten_titel(_wahl_karte), _naechste_karte, _karten_text(_wahl_karte), Stil.TEXT],
				[tr("Herausforderung: %s") % tr(Werte.herausforderung_name(_wahl_herausforderung)), _naechste_herausforderung, tr(Werte.herausforderung_text(_wahl_herausforderung)), Stil.TEXT],
				[tr("Szenarien"), _zeige.bind("szenarien"), tr("fünf besondere Lagen (Belagert, Zange, Alarmstart …)"), Stil.TEXT],   # unter Herausforderungen, nicht unter Spielen
				["Zurück", _zeige.bind("haupt"), "", Stil.TEXT_BLASS],   # sprache: fest (Kennung)
			]
		"anfuehrer":
			# je Anführer ein Eintrag (gezeichnet als Kachel, siehe _male_anfuehrer), dazu „Zurück“
			for a: Dictionary in _af_liste():
				_eintraege.append([str(a["name"]), _anfuehrer_gewaehlt.bind(str(a["id"])), "", Stil.TEXT, _af_schieben])
			_eintraege.append(["Zurück", func() -> void: _zeige(_af_zurueck), "", Stil.TEXT_BLASS])   # sprache: fest (Kennung)
		"spielen":
			_eintraege = [
				[tr("Los geht's"), _los, tr("Verteidige das HQ. 20 Runden.") + (" " + tr("Mit Tutorial.") if _tutorial else (" " + tr("Mit Elitewellen (Beta) – zählt nicht für Rangliste und Phantome.") if _elitewellen else "")), LICHT],
				# Elitewellen als Beta-Test zum Zuschalten (technisch die Herausforderung „elitewellen“)
				[tr("Elitewellen (Beta)") + ": " + (tr("an") if _elitewellen else tr("aus")), _elitewellen_umschalten, tr("Beta-Test: zwei Akte ab Runde 11 mit je einer Elite-Gegnerart, Zusatztrupps und einem Boss am Aktende – kommt er durch, ist die Partie verloren. Zählt nicht für Rangliste und Phantome."), Stil.TEXT],
				["Zurück", _zeige.bind("haupt"), "", Stil.TEXT_BLASS],   # sprache: fest (Kennung)
			]
			if Profil.phantom_frei():   # vor dem ersten Sieg steht das Tutorial im Hauptmenü
				_eintraege.insert(1, [tr("Tutorial") + ": " + (tr("an") if _tutorial else tr("aus")), _tutorial_umschalten, tr("Sonde 7 zeigt dir alles. Am Ende geht es direkt ins echte Spiel."), Stil.TEXT])
		"szenarien":
			# mitgelieferte Szenarien; rechts der Steckbrief der gewählten Karte
			for kname: String in Werte.SZENARIEN:
				_eintraege.append([_karten_titel(kname), _szenario_los.bind(kname), "", Stil.TEXT])   # Beschreibung steht rechts im Steckbrief
			_eintraege.append(["Zurück", _zeige.bind("herausforderung"), "", Stil.TEXT_BLASS])   # sprache: fest (Kennung)
		"phantom":
			var on := Online.bereit()
			var nv := (Online.listen["verteidigung"] as Array).size() if on else Phantom.liste("verteidigung", true).size()
			var na := (Online.listen["angriff"] as Array).size() if on else Phantom.liste("angriff").size()
			var staerkste := str(Profil.einstellung("phantom_wahl", "zufall")) == "staerkste"
			_eintraege = [
				[tr("Angreifen") + " · " + tr("%d online") % nv if on else tr("Angreifen"), _phantom.bind("verteidigung"), tr("Greife den Bau eines anderen Spielers an") + " · " + ((tr_n("%d Phantom online hinterlegt", "%d Phantome online hinterlegt", nv) if on else tr_n("%d Phantom hinterlegt", "%d Phantome hinterlegt", nv)) % nv if nv > 0 else tr("noch keine Phantome hinterlegt")), KUPFER_HELL],   # Anzahl rechts in der Zeile
				[tr("Verteidigen") + " · " + tr("%d online") % na if on else tr("Verteidigen"), _phantom.bind("angriff"), tr("Tritt gegen den Angriff eines anderen Spielers an") + " · " + ((tr_n("%d Angriff online hinterlegt", "%d Angriffe online hinterlegt", na) if on else tr_n("%d Angriff hinterlegt", "%d Angriffe hinterlegt", na)) % na if na > 0 else tr("noch keine Angriffe hinterlegt")), LICHT],
				[tr("Gegner: %s") % (tr("Stärkste") if staerkste else tr("Zufall")), _wahl_umschalten, tr("die fünf Besten der Rangliste") if staerkste else tr("irgendein Phantom aus dem Pool"), Stil.TEXT],
				[tr("So funktioniert's"), _phantom_erklaeren, tr("Phantome, Elo und Rangliste in 20 Sekunden"), Stil.TEXT_BLASS],   # „?“ der Einführung
				["Zurück", _zeige.bind("haupt"), "", Stil.TEXT_BLASS],   # sprache: fest (Kennung)
			]
		"profil":
			if _erststart:
				# beim ersten Start Pflicht – kein „Später“; bestätigen per Knopf, Klick oder Enter
				_eintraege = [
					[tr("Name: %s") % _name_text(), _starte_eingabe, tr("bis 16 Zeichen · Buchstaben oder Ziffern"), LICHT],
					[tr("Bestätigen"), _bestaetige_namen, tr("oder Enter drücken"), KUPFER_HELL],
				]
			else:
				_eintraege = [
					[tr("Name: %s") % _name_text(), _starte_eingabe, tr("Enter bestätigt · bis 16 Zeichen") if _tippt() else tr("zum Ändern klicken"), LICHT],
				]
				if _tippt():
					_eintraege.append([tr("Übernehmen"), _bestaetige_namen, tr("oder Enter drücken"), KUPFER_HELL])
				# Ansicht und Held getrennt – „Ansicht“ wechselt nur zwischen Gesamtübersicht und
				# Brakk-Modus, „Held“ (nur in der Brakk-Modus-Ansicht) nur zwischen den freigeschalteten Helden.
				_eintraege.append([tr("Ansicht") + ": " + (tr("Brakk-Modus") if _profil_brakk else tr("Gesamtübersicht")), _profil_ansicht_umschalten,
					tr("Gesamtübersicht oder Brakk-Modus"), Stil.TEXT, _profil_ansicht_umschalten])
				if _profil_brakk:
					_eintraege.append([tr("Held") + ": " + Anfuehrer.name(_profil_af), _profil_held, tr("Klick: weiter · Rechtsklick: zurück"), Stil.TEXT, _profil_held])
				_eintraege.append(["Zurück", _zeige.bind("haupt"), "", Stil.TEXT_BLASS])   # sprache: fest (Kennung)
		"avatar":   # Avatar-Baukasten – Klick blättert vor, Rechtsklick zurück
			_eintraege = []
			for slot: String in ["kopf", "gesicht", "koerper"]:
				var titel: String = {"kopf": tr("Kopf"), "gesicht": tr("Gesicht"), "koerper": tr("Körper")}[slot]
				_eintraege.append([titel + ": " + tr(str(Profil.AVATAR_NAMEN[slot][Profil.avatar_teil(slot)])), _avatar_teil.bind(slot, 1),
					tr("Klick: weiter · Rechtsklick: zurück"), Stil.TEXT, _avatar_teil.bind(slot, -1)])
			_eintraege.append([tr("Würfeln"), _avatar_wuerfeln, tr("zufällige Kombination"), KUPFER_HELL])
			_eintraege.append(["Zurück", _zeige.bind("profil"), "", Stil.TEXT_BLASS])   # sprache: fest (Kennung)
		"grafik":
			_eintraege = [
				[tr("Vogelperspektive (empfohlen)"), _grafik_antwort.bind("neu"), tr("läuft am Handy flüssig und braucht wenig Speicher"), LICHT],
				["HD-2D", _grafik_antwort.bind("hd"), tr("schöner, braucht mehr Leistung"), Stil.TEXT],   # sprache: fest (HD-2D ist ein Name)
			]
		"einstellungen":
			# am PC fest HD-2D – „Grafik“ nur noch am Handy/Tablet (Vogelperspektive als Vorschlag);
			# „Mauern“ ist fest Tech-Mauer; der Code hat keine Zeile mehr (5× auf „Version N“ öffnet die Code-Tafel).
			_eintraege = []
			if Touch.ohne_maus():
				var namen := {"klassisch": "Klassisch", "neu": "Vogelperspektive (empfohlen)", "hd": "HD-2D"}   # sprache: fest (übersetzt beim Zeichnen)
				_eintraege.append([tr("Grafik") + ": " + tr(str(namen.get(Werte.grafik, "?"))), _naechste_grafik, tr("gilt ab der nächsten Partie"), Stil.TEXT])
			_eintraege.append([tr("Vollbild: %s") % (tr("an") if Werte.vollbild else tr("aus")), _vollbild, tr("auch mit [F11]"), Stil.TEXT])
			_eintraege.append([tr("Musik: %s") % _prozent_text(Werte.musik), _naechste_musik.bind(10), tr("Klick lauter, Rechtsklick leiser · auch ← →"), Stil.TEXT, _naechste_musik])
			_eintraege.append([tr("Geräusche: %s") % _prozent_text(Werte.toene), _naechste_toene.bind(10), tr("Schüsse nur nah herangezoomt · ← →"), Stil.TEXT, _naechste_toene])
			# Übersicht ist ein Symbolknopf im Hauptmenü; Steuerung und Sprache als Platzhalter; Code in einer Zeile
			_eintraege.append([tr("Steuerung"), _tafel_auf.bind("steuerung"), tr("Tasten und Maus im Überblick."), Stil.TEXT])
			if Profil.brakk_modus_frei() and not Touch.ohne_maus():   # Brakk-HUD am PC
				_eintraege.append([BrakkHolo.hud_text(), _brakk_hud, tr("Brakk-Modus: Leben, Fähigkeiten und Schaden unten als Konsole oder an Brakks Händen."), Stil.TEXT])
			if Sprache.sichtbar():   # Sprachnamen immer in ihrer eigenen Sprache, darum ohne tr()
				_eintraege.append([tr("Sprache") + ": " + str(Sprache.NAMEN[Sprache.wahl]), _sprache, "Deutsch / English", Stil.TEXT])   # sprache: fest
			else:
				_eintraege.append([tr("Sprache") + ": " + str(Sprache.NAMEN["de"]), _sprache, tr("Weitere Sprachen folgen."), Stil.TEXT])
			# „Meistgesuchte zurücksetzen“ steht jetzt im Hangar (hangar.gd)
			# Startmenü-/Tafelstil-/Bühnen-Umschalter entfernt – „Klippe 2“ mit Hologramm ist die Ansicht
			_eintraege.append(["Zurück", _zeige.bind("haupt"), "", Stil.TEXT_BLASS])   # sprache: fest (Kennung)
	_wahl = clampi(_wahl, 0, _eintraege.size() - 1)
	if _seite == "brakk":   # Brakk-Tutorial jederzeit wiederholen (brakk_tutorial.gd)
		_eintraege.insert(1, [tr("Tutorial"), func() -> void: BrakkTutorial.aus_menue(self), tr("Übungsgelände: alles ausprobieren, ohne Risiko – Hilfe am Lichtterminal"), Stil.TEXT])


## Hauptmenü → Tutorial (bis zum ersten Sieg): gleich los, mit Brakk.
func _tutorial_los() -> void:
	_tutorial = true
	_los()


## zwischen neuem und altem Startmenü wechseln (zum Vergleichen); gemerkt im Profil.
func _stil_umschalten() -> void:
	_alt = not _alt
	Profil.setze_einstellung("startmenue_alt", _alt)
	_seite_seit = _echt
	_zu_seit = -10.0
	var w := _wahl
	_baue()
	_wahl = clampi(w, 0, _eintraege.size() - 1)


## Tafelstil Hologramm ↔ Platte (Entwicklerschalter, gemerkt im Profil).
func _tafelstil_umschalten() -> void:
	_holo_stil = not _holo_stil
	Profil.setze_einstellung("tafelstil", "hologramm" if _holo_stil else "platte")
	var w := _wahl
	_baue()
	_wahl = clampi(w, 0, _eintraege.size() - 1)


## Bühne reihum „Ausblick“ → „Klippe“ → „Klippe 2“ (27.11.) oder direkt `ziel` (Entwicklerschalter, gemerkt
## im Profil). Neu aufgebaut wird die Bühne nur zwischen Ausblick und Klippe – „Klippe 2“ ist dieselbe Klippe.
func _buehne_umschalten(ziel: String = "") -> void:
	var neu: String = ziel if ziel != "" else str({"ausblick": "klippe", "klippe": "klippe2"}.get(_buehne_name(), "ausblick"))
	Profil.setze_einstellung("buehne", neu)
	_projektion = neu == "klippe2"
	var szene := neu
	if _buehne.szene != szene:
		_buehne.queue_free()
		_buehne_vp.remove_child(_buehne)
		_buehne = BUEHNE.instantiate() as MenueBuehne
		_buehne.einfach = Touch.ohne_maus()
		_buehne.szene = szene
		_buehne_vp.add_child(_buehne)
		_buehne_bild.material = _buehne.post
		_buehne.post.set_shader_parameter("scharf", 2.0 if _buehne.einfach else 0.0)
	var w := _wahl
	_baue()
	_wahl = clampi(w, 0, _eintraege.size() - 1)


## Sprache: Deutsch ↔ English (nur wenn Sprache.sichtbar(), sonst Platzhalter wie bisher).
func _sprache() -> void:
	if not Sprache.sichtbar():
		_meldung = tr("Weitere Sprachen folgen.")
		_meldung_gold = true
		return
	Sprache.setze("en" if Sprache.wahl == "de" else "de")
	Werte.speichere_einstellungen()
	_baue()


## Kartenwahl auf der Seite „Herausforderungen“ (Titel und Beschreibung stehen in karten/<name>.json).
static func _karten_titel(name: String) -> String:
	var titel := str(Werte.karten_daten(name).get("name", name))
	return Sprache.t("%s (eigene)") % titel if Werte.ist_eigene_karte(name) else Sprache.t(titel)   # eigene Karten: Name des Spielers


static func _karten_text(name: String) -> String:
	var text := str(Werte.karten_daten(name).get("beschreibung", ""))
	return text if Werte.ist_eigene_karte(name) else Sprache.t(text)   # eigene Karten: Text des Spielers


func _naechste_herausforderung() -> void:
	var schluessel: Array = Werte.HERAUSFORDERUNGEN.map(func(h: Array) -> String: return str(h[0])).filter(func(k: String) -> bool: return k != "elitewellen")   # Elitewellen stehen unter Spielen (Beta)
	var i := schluessel.find(_wahl_herausforderung)
	_wahl_herausforderung = str(schluessel[(i + 1) % schluessel.size()])
	_baue()


func _naechste_karte() -> void:
	var alle: Array[String] = Werte.KARTEN.duplicate()
	alle.append_array(Werte.eigene_karten())   # eigene Szenarien aus dem Editor
	var i := alle.find(_wahl_karte)
	_wahl_karte = alle[(i + 1) % alle.size()]
	# ein Szenario bringt seine Herausforderung mit (umstellen geht weiterhin)
	var regeln: Variant = Werte.karten_daten(_wahl_karte).get("regeln", {})
	_wahl_herausforderung = str((regeln as Dictionary).get("herausforderung", "")) if regeln is Dictionary else ""
	_baue()


## Szenario-Editor – baut die Szene neu auf (main.gd startet über naechster_start in den Editor).
func _szenario_bauen() -> void:
	Werte.herausforderung = ""
	spiel.herausforderung = ""
	spiel.naechster_start = "editor"
	Ladebild.lade(_welt.get_tree())


## Eine exportierte Karte ins Fenster ziehen = importieren (PC und Browser). Danach steht sie in der Kartenwahl.
func _dateien_fallen(pfade: PackedStringArray) -> void:
	for p: String in pfade:
		var grund: Array = []
		var kname := SzenarioEditor.importiere(p, grund)
		if kname == "":
			_meldung = tr(str(grund[0]))
			continue
		_wahl_karte = kname
		_zeige("herausforderung")
		_meldung = tr("Importiert: %s") % _karten_titel(kname)
		return


func _los() -> void:
	if _tutorial:
		Werte.setze_anfuehrer("brakk")   # das Tutorial läuft immer mit Brakk
		_starte(true, "tutorial")
		return
	_zeige_anfuehrer("spielen", _starte.bind(true, "normal", "paulland", "elitewellen" if _elitewellen else ""))   # erst den Anführer wählen; 9.12.: Elitewellen (Beta)


## Herausforderungen → Los: gibt das Szenario den Anführer vor, gleich los, sonst erst wählen.
func _herausforderung_los() -> void:
	var start := _starte.bind(true, "normal", _wahl_karte, _wahl_herausforderung)
	var vorgabe := _karten_anfuehrer(_wahl_karte)
	if vorgabe != "":
		Werte.setze_anfuehrer(vorgabe)
		start.call()
		return
	_zeige_anfuehrer("herausforderung", start)


## Szenario starten – mit seiner Herausforderung; Anführer wie bei den Herausforderungen (vorgegeben oder Wahl).
func _szenario_los(kname: String) -> void:
	var regeln: Variant = Werte.karten_daten(kname).get("regeln", {})
	var hf := str((regeln as Dictionary).get("herausforderung", "")) if regeln is Dictionary else ""
	var start := _starte.bind(true, "normal", kname, hf)
	var vorgabe := _karten_anfuehrer(kname)
	if vorgabe != "":
		Werte.setze_anfuehrer(vorgabe)
		start.call()
		return
	_zeige_anfuehrer("szenarien", start)


## Anführer, den eine Karte im Regelpaket vorgibt ("" = frei wählbar).
static func _karten_anfuehrer(kname: String) -> String:
	var regeln: Variant = Werte.karten_daten(kname).get("regeln", {})
	if regeln is Dictionary and str((regeln as Dictionary).get("modus", "normal")) == "brakk":
		return "brakk"   # Szenario im Brakk-Mode – Brakk ist der Anführer
	var id := str((regeln as Dictionary).get("anfuehrer", "")) if regeln is Dictionary else ""
	return Anfuehrer.gueltig(id) if id != "" else ""


# ------------------------------------------------------------------ Anführerwahl (19.11.)

## Spielen → Los (und Herausforderungen → Los): vier Kacheln mit Porträt, Perks und Nachteilen. Gesperrte zeigen ein
## Fragezeichen und den Erfolg, der sie freischaltet (beim versteckten nur den Tipp). Die Wahl merkt sich das Profil.
const AF_Y := 66.0
const AF_H := 238.0
const AF_ZURUECK := Rect2(20, 314, 110, 20)
const AF_HANDY := Rect2(0, 38, 0, 276)               # am Handy höhere Kacheln (nur y und Höhe) für die größere Schrift
const AF_ZURUECK_HANDY := Rect2(20, 320, 130, 36)
var _af_zurueck := "spielen"     # Seite, auf die „Zurück“ führt
var _af_start: Callable          # startet die Partie, sobald ein Anführer gewählt ist
var _af_ego := false             # Auswahl vor dem Brakk-Mode (nur Anführer mit Ego-Kit)


## Anführer dieser Auswahl – vor dem Brakk-Mode nur die mit Ego-Kit (Werte.ANFUEHRER_EGO).
func _af_liste() -> Array:
	if not _af_ego:
		return Anfuehrer.LISTE
	var liste: Array = []
	for a: Dictionary in Anfuehrer.LISTE:
		if Werte.ego_hat(str(a["id"])):
			liste.append(a)
	return liste


## Wählbar? Freigeschaltet über den Erfolg; vor dem Brakk-Mode am Handy vorerst nur Brakk (20.11.).
func _af_frei(id: String) -> bool:
	return Anfuehrer.frei(id) and not _af_handy_gesperrt(id)


func _af_handy_gesperrt(id: String) -> bool:
	return _af_ego and id != "brakk" and Touch.ohne_maus()


func _zeige_anfuehrer(zurueck: String, start: Callable, ego: bool = false) -> void:
	_af_zurueck = zurueck
	_af_start = start
	_af_ego = ego
	_zeige("anfuehrer")
	var letzter := Anfuehrer.gueltig(str(Profil.einstellung("anfuehrer_ego" if ego else "anfuehrer", "brakk")))
	for i in _af_liste().size():
		if str(_af_liste()[i]["id"]) == letzter and _af_frei(letzter):
			_wahl = i


func _af_kachel(i: int) -> Rect2:
	var n := maxi(1, _af_liste().size())   # vor dem Brakk-Mode drei breitere Kacheln
	var x0 := 56.0 if _projektion and _holo_stil and not _alt else 20.0   # „Klippe 2“ – links steht Brakk
	var w := (620.0 - x0 - float(n - 1) * 8.0) / float(n)
	if Touch.ohne_maus():
		return Rect2(roundf(x0 + i * (w + 8.0)), AF_HANDY.position.y, roundf(w), AF_HANDY.size.y)
	return Rect2(roundf(x0 + i * (w + 8.0)), AF_Y, roundf(w), AF_H)


func _af_zurueck_rect() -> Rect2:
	return AF_ZURUECK_HANDY if Touch.ohne_maus() else AF_ZURUECK


func _anfuehrer_gewaehlt(id: String) -> void:
	if _af_handy_gesperrt(id):
		_meldung = tr("%s: Am Handy noch nicht spielbar.") % tr(Anfuehrer.name(id))
		return
	if not _af_frei(id):
		_meldung = tr("Dieser Held ist noch gesperrt") + " – %s." % tr(Anfuehrer.freischalt_text(id))   # ohne Namen
		return
	Werte.setze_anfuehrer(id)
	Profil.setze_einstellung("anfuehrer_ego" if _af_ego else "anfuehrer", id)
	if _af_start.is_valid():
		_af_start.call()


## ← → wechseln die Kachel (die Liste kennt sonst nur ↑ ↓).
func _af_schieben(d: int, _umlauf: bool) -> void:
	var n := _af_liste().size()
	if _wahl < n:
		_wahl = posmod(_wahl + (1 if d > 0 else -1), n)


func _male_anfuehrer(ci: Control) -> void:
	var handy := Touch.ohne_maus()
	Stil.holo = not _alt   # Titel und Namen in Brakk Holo
	Stil.schreibe(ci, Vector2(20, 12 if handy else 30), tr("ANFÜHRER FÜR DEN BRAKK-MODUS") if _af_ego else tr("ANFÜHRER WÄHLEN"), Stil.GROSS, LICHT)
	Stil.holo = false
	if _af_ego:   # vor dem Brakk-Mode
		Stil.schreibe(ci, Vector2(20, 27 if handy else 48), tr("Du spielst ihn selbst in der Ego-Sicht. Ringe sind für alle das Build-System."), Stil.KLEIN, Stil.TEXT_BLASS)
	else:
		Stil.schreibe(ci, Vector2(20, 27 if handy else 48), tr("Die Perks gelten ab Runde 1."), Stil.KLEIN, Stil.TEXT_BLASS)
	# Lichtschächte von oben, in denen die Banner hängen
	var licht := 0.0 if _alt else UiBewegung.weich((_echt - _seite_seit) / 0.5)
	if _alt:
		ci.draw_rect(Rect2(0, 0, 640, 360), Color(0.03, 0.04, 0.06, 0.72))
	for i in _af_liste().size():
		var k := _af_kachel(i)
		var c := k.get_center().x
		ci.draw_colored_polygon(PackedVector2Array([Vector2(c - 18.0, 0), Vector2(c + 18.0, 0), Vector2(c + k.size.x * 0.62, 360),
			Vector2(c - k.size.x * 0.62, 360)]), Color(1.0, 0.92, 0.74, (0.09 if i == _wahl else 0.05) * licht))
	for i in _af_liste().size():
		_male_af_kachel(ci, i, _af_liste()[i])
	var zr := _af_zurueck_rect()
	var an := _wahl == _af_liste().size()
	if _alt:
		Stil.platte(ci, zr, 3.0, Color(LICHT, 0.12) if an else Color(0.05, 0.06, 0.09, 0.85), LICHT if an else Stil.RAHMEN)
	else:   # Holo-Knopf wie „Verstanden“
		ci.draw_colored_polygon(Stil.holo_umriss(zr, 4.0), Color(0.04, 0.02, 0.1, 0.7))
		Stil.holo_feld(ci, zr, an)
		Stil.holo_doppelkante(ci, zr, HOLO_TEXT, 0.9 if an else 0.4)
	Stil.holo = not _alt
	Stil.schreibe_mittig(ci, zr.get_center(), tr("Zurück"), Stil.NORMAL, Color.WHITE if an else Color(HOLO_TEXT, 0.75))
	Stil.holo = false
	if _meldung != "":
		var bis := _vollbild_hinweis_rect().position.x - 6.0 if _vollbild_hinweis_rect().has_area() else 620.0
		var mx := zr.end.x + 14.0
		Stil.absatz(ci, Vector2(mx, 318), _meldung, bis - mx, Stil.KLEIN, Stil.WARN)


func _male_af_kachel(ci: Control, i: int, a: Dictionary) -> void:
	var r := _af_kachel(i)
	var id := str(a["id"])
	var frei := _af_frei(id)
	var an := i == _wahl
	var farbe: Color = a["farbe"]
	if _alt:
		Stil.platte(ci, r, 4.0, Color(0.05, 0.06, 0.09, 0.92), (LICHT if frei else Stil.RAHMEN_HELL) if an else Stil.RAHMEN)
	elif not _holo_stil:
		# Tafelstil „Platte“: hängendes Banner mit Tuch (Stand vor dem Hologramm)
		r.position.y += UiBewegung.banner_fall(_echt - _seite_seit, i, 320.0)
		var rahmen := (LICHT if frei else Stil.RAHMEN_HELL) if an else TUSCHE
		ci.draw_rect(Rect2(r.position.x - 6.0, r.position.y - 4.0, r.size.x + 12.0, 4.0), Color("8a6a3a"))
		var tuch := PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), Vector2(r.end.x, r.end.y - 10.0),
			Vector2(r.get_center().x, r.end.y + 8.0), Vector2(r.position.x, r.end.y - 10.0)])
		ci.draw_colored_polygon(tuch, Color(0.05, 0.06, 0.09, 0.94))
		ci.draw_polyline(tuch + PackedVector2Array([tuch[0]]), rahmen, 1.0)
	else:
		# Banner fallen nacheinander von oben; Rahmen wie die Hologramm-Tafeln (Paul 20:22: statt Tuch)
		r.position.y += UiBewegung.banner_fall(_echt - _seite_seit, i, 320.0)
		_male_holo(ci, r, 1.0)
		if an:
			ci.draw_rect(r.grow(2.0), Color(LICHT if frei else Stil.RAHMEN_HELL, 0.8), false, 1.0)
	if an:
		ci.draw_rect(Rect2(r.position.x + 10.0, r.position.y + 2.0, r.size.x - 20.0, 1.0), LICHT)   # Lichtkante oben
	var x := r.position.x + 8.0
	var weite := r.size.x - 16.0
	# Porträt (Platzhalter): Initiale auf einer Metallplatte mit Nieten
	var handy := Touch.ohne_maus()
	var pg := 40.0 if handy else 56.0   # am Handy kleiner, der Platz geht an die Schrift
	var p := Rect2(roundf(r.get_center().x - pg / 2.0), r.position.y + (8.0 if handy else 10.0), pg, pg)
	Stil.platte(ci, p, 4.0, Stil.METALL, Stil.RAHMEN_HELL)
	ci.draw_rect(Rect2(p.position + Vector2(4, 4), p.size - Vector2(8, 8)), Color(farbe, 0.08 if frei else 0.03))
	for ecke: Vector2 in [Vector2(5, 5), Vector2(p.size.x - 7, 5), Vector2(5, p.size.y - 7), Vector2(p.size.x - 7, p.size.y - 7)]:
		ci.draw_rect(Rect2(p.position + ecke, Vector2(2, 2)), Stil.RAHMEN_HELL)
	# echtes Porträt, wo es eins gibt (Brakk) – 32er-Bild dreifach auf dem Schirm, die Initiale sonst
	# gesperrt – verschlüsseltes Porträt (Anfuehrer.verdeckt), Name und Werte verborgen, nur das Thema
	var portraet: Texture2D = Anfuehrer.portraet(id) if frei else Anfuehrer.verdeckt(id)
	if portraet != null:
		var ps := Vector2(32, 32) if handy else Vector2(48, 48)
		ci.draw_rect(Rect2(p.position + Vector2(4, 4), p.size - Vector2(8, 8)), Color(farbe, 0.16) if frei else Color(HOLO, 0.12))
		ci.draw_texture_rect(portraet, Rect2((p.get_center() - ps / 2.0).round(), ps), false)
		if an and frei:
			ci.draw_rect(Rect2(p.position + Vector2(2, 2), p.size - Vector2(4, 4)), farbe, false, 1.0)
		if not frei:
			Stil.schreibe_mittig(ci, p.get_center() + Vector2(0, 1), "?", 28, Stil.TEXT)   # gesperrt – Fragezeichen über dem abgedunkelten Porträt
	elif frei:
		Stil.schreibe_mittig(ci, p.get_center() + Vector2(0, 1), str(a["initiale"]), 28, farbe)
	else:
		Stil.schreibe_mittig(ci, p.get_center() + Vector2(0, 1), str(a["initiale"]), 28, Color(Stil.TEXT_BLASS, 0.25))
		ci.draw_rect(Rect2(p.position + Vector2(3, 3), p.size - Vector2(6, 6)), Color(0.02, 0.03, 0.05, 0.55))
		Stil.schreibe_mittig(ci, p.get_center() + Vector2(0, 1), "?", 28, Stil.TEXT)
	var y := p.end.y + (10.0 if _alt else 13.0)
	Stil.holo = not _alt
	Stil.schreibe_mittig(ci, Vector2(r.get_center().x, y), tr(str(a["name"])).to_upper() if frei else "? ? ?", Stil.NORMAL if _alt else Stil.GROSS, farbe if frei else Stil.TEXT_BLASS)
	Stil.holo = false
	y += 10.0 if _alt else 15.0
	if _af_handy_gesperrt(id):
		Stil.schreibe_mittig(ci, Vector2(r.get_center().x, y), tr("Am Handy noch nicht spielbar"), Stil.KLEIN, Stil.WARN)
		y += 10.0
	elif not frei:
		# nur das grobe Thema – Wesen und Spielstil –, die ganze Karte ist von einem Holo-Schloss abgeriegelt
		y += 8.0
		Stil.schreibe_mittig(ci, Vector2(r.get_center().x, y), tr("THEMA"), Stil.KLEIN, Color(HOLO_TEXT, 0.55))
		y += 4.0
		for zeile: String in _zeilen_mittig(tr(Anfuehrer.thema(id)), weite):
			y += 10.0
			Stil.schreibe_mittig(ci, Vector2(r.get_center().x, y), zeile, Stil.NORMAL, HOLO_TEXT)
		_male_holo_schloss(ci, r, Vector2(r.get_center().x, maxf(y + 46.0, r.end.y - 70.0)), tr(Anfuehrer.freischalt_text(id)), i)
		return
	if _af_ego:
		# vor dem Brakk-Mode – drei Zeilen Kit aus Werte.ANFUEHRER_EGO statt Perks und Nachteilen
		Stil.schreibe(ci, Vector2(x, y + 3.0), tr("KIT"), Stil.KLEIN, LICHT)
		y += 9.0
		for t: String in Werte.ANFUEHRER_EGO[id]["kit"]:
			y = _af_absatz(ci, x, y, "+ " + tr(t), weite, Stil.TEXT)
		return
	if not handy:   # am Handy zugunsten größerer Schrift nur Perks und Nachteile
		y = _af_absatz(ci, x, y, tr(str(a["kurz"])), weite, Stil.TEXT_BLASS) + 4.0
	Stil.schreibe(ci, Vector2(x, y + 3.0), tr("PERKS"), Stil.KLEIN, LICHT)
	y += 9.0
	for t: String in a["perks"]:
		y = _af_absatz(ci, x, y, "+ " + tr(t), weite, Stil.TEXT)
	y += 4.0
	Stil.schreibe(ci, Vector2(x, y + 3.0), tr("NACHTEILE"), Stil.KLEIN, Stil.WARN)
	y += 9.0
	for t: String in a["nachteile"]:
		y = _af_absatz(ci, x, y, "– " + tr(t), weite, Stil.TEXT_BLASS)
	if not bool(a["rangliste"]):
		Stil.schreibe_mittig(ci, Vector2(r.get_center().x, r.end.y - 9.0), tr("Ohne Rangliste und Phantome"), Stil.KLEIN, KUPFER_HELL)


## Vorgabe Paul: „die ganze Holokarte abgeriegelt, von einem Holo-Schloss umhüllt“ – Sperrfeld über der Kachel – ein
## pulsierendes Punktgitter in Gold, eine goldene Hülle um den Umriss, zwei Sperrbänder mit Schrägstrichen und mittig ein
## Schloss in einem Sechseck, um das zwei Ringbögen kreisen. Darunter der Erfolg, der das Schloss öffnet.
func _male_holo_schloss(ci: Control, r: Rect2, mitte: Vector2, bedingung: String, nr: int) -> void:
	var gold := Stil.GOLD
	var puls := 0.5 + 0.5 * sin(_echt * 2.2 + nr * 1.3)
	var u := Stil.holo_umriss(r, 12.0)
	ci.draw_colored_polygon(u, Color(0.06, 0.03, 0.0, 0.16))
	# Punktgitter (versetzte Reihen = Wabenmuster), innerhalb der Schrägen
	var yy := r.position.y + 6.0
	var reihe := 0
	while yy < r.end.y - 4.0:
		var xx := r.position.x + 5.0 + (4.0 if reihe % 2 == 1 else 0.0)
		while xx < r.end.x - 4.0:
			var innen := (xx - r.position.x) + (yy - r.position.y) > 12.0 and (r.end.x - xx) + (r.end.y - yy) > 12.0
			if innen:
				var welle := 0.5 + 0.5 * sin(_echt * 3.0 - (yy - r.position.y) * 0.06 + nr)
				ci.draw_rect(Rect2(xx, yy, 1.0, 1.0), Color(gold, 0.10 + 0.16 * welle))
			xx += 8.0
		yy += 7.0
		reihe += 1
	# goldene Hülle um den Umriss
	var k := u.duplicate()
	k.append(u[0])
	ci.draw_polyline(k, Color(gold, 0.35 + 0.3 * puls), 1.0)
	var g := PackedVector2Array()
	for q: Vector2 in u:
		g.append(q + (q - r.get_center()).sign() * 2.0)
	g.append(g[0])
	ci.draw_polyline(g, Color(gold, 0.12 + 0.1 * puls), 1.0)
	# zwei Sperrbänder quer über die Kachel
	for by: float in [mitte.y - 22.0, mitte.y + 16.0]:
		var band := Rect2(r.position.x + 3.0, by, r.size.x - 6.0, 5.0)
		ci.draw_rect(band, Color(0.08, 0.05, 0.0, 0.55))
		var sx := band.position.x + fposmod(_echt * 10.0, 8.0) - 8.0
		while sx < band.end.x:
			var a := maxf(sx, band.position.x)
			var b := minf(sx + 4.0, band.end.x)
			if b > a:
				ci.draw_line(Vector2(a, band.end.y), Vector2(minf(a + 4.0, band.end.x), band.position.y), Color(gold, 0.55), 1.0)
			sx += 8.0
		ci.draw_rect(Rect2(band.position.x, band.position.y, band.size.x, 1.0), Color(gold, 0.7))
		ci.draw_rect(Rect2(band.position.x, band.end.y - 1.0, band.size.x, 1.0), Color(gold, 0.7))
	# Schloss im Sechseck, zwei kreisende Ringbögen
	var hx := Stil.sechseck(mitte, 34.0, 30.0)
	ci.draw_colored_polygon(hx, Color(0.07, 0.04, 0.0, 0.92))
	var hk := hx.duplicate()
	hk.append(hx[0])
	ci.draw_polyline(hk, Color(gold, 0.85), 1.0)
	var w := _echt * 1.6 + nr
	ci.draw_arc(mitte, 22.0, w, w + 1.6, 16, Color(gold, 0.55 + 0.3 * puls), 1.0)
	ci.draw_arc(mitte, 22.0, w + PI, w + PI + 1.6, 16, Color(gold, 0.55 + 0.3 * puls), 1.0)
	ci.draw_arc(mitte, 25.0, -w * 0.7, -w * 0.7 + 0.9, 12, Color(gold, 0.3), 1.0)
	Stil.symbol(ci, "schloss", mitte, 2.0, gold.lightened(0.15 + 0.2 * puls))
	# Erfolg darunter
	Stil.schreibe_mittig(ci, Vector2(mitte.x, mitte.y + 32.0), bedingung, Stil.KLEIN, gold)


## Text in Zeilen für mittige Schrift (NORMAL) umbrechen.
func _zeilen_mittig(text: String, weite: float) -> Array[String]:
	var zeilen: Array[String] = []
	var z := ""
	for wort: String in text.split(" "):
		var neu := wort if z == "" else z + " " + wort
		if Stil.breite(neu, Stil.NORMAL) > weite and z != "":
			zeilen.append(z)
			z = wort
		else:
			z = neu
	if z != "":
		zeilen.append(z)
	return zeilen


## Absatz in einer Kachel; gibt das y darunter zurück.
func _af_absatz(ci: Control, x: float, y: float, text: String, weite: float, farbe: Color) -> float:
	Stil.absatz(ci, Vector2(x, y), text, weite, Stil.KLEIN, farbe)
	return y + Stil.absatz_groesse(text, weite, Stil.KLEIN).y + 1.0


## Brakk-Mode – am PC mit Maus und Tastatur, am Handy mit Touch-Steuerung (ego_touch.gd).
func _brakk_mode() -> void:
	_zeige_anfuehrer("brakk", _starte.bind(true, "brakk"), true)   # erst den Anführer wählen (Brakk, Irrtürmer, Sonde 7)


## Rogue ist gesperrt, bis Classic einmal gewonnen wurde.
## gesperrte Modi im Hauptmenü – grau mit Schloss; ein Klick öffnet eine kleine Tafel mit Teaser
## (Bild, zwei Sätze, Bedingung) und „Verstanden“. Sie rüttelt beim Öffnen kurz wie an einem Schloss.
const GESPERRT := Color(0.42, 0.44, 0.5)
const SPERR_TAFEL := {
	"brakk": {"titel": "BRAKK-MODUS", "bedingung": "Stelle Brakk einmal in einer Partie auf",
		"text": "Nimm selbst das Gewehr in die Hand – der Krieg aus Brakks Augen. In Classic hältst du 20 Runden in der Ego-Sicht, in Befehl 24 kämpfst du allein ums Überleben."},
	"phantom": {"titel": "PHANTOM-MODUS", "bedingung": "Überstehe Runde 20",
		"text": "Deine Verteidigung bleibt als Phantom zurück. Greife die der anderen an."},
	# keine Sperre, eigene Tafeln (gezeichnet in menue_tafeln.gd)
	"steuerung": {"bedingung": "", "info": true},
	"rang": {"bedingung": "", "info": true},
}
const TAFEL_RECHT := Rect2(150, 105, 340, 150)
const TAFEL_KNOPF := Rect2(260, 225, 120, 20)
var _tafel := ""
var _tafel_ab := 0.0
var _steuer_reiter := 0


## Fläche der offenen Tafel (Klick daneben schließt).
func _tafel_flaeche() -> Rect2:
	match _tafel:
		"steuerung": return MenueTafeln.STEUER_TAFEL
		"rang": return MenueTafeln.RANG_TAFEL
	return TAFEL_RECHT


func _tafel_auf(art: String) -> void:
	_tafel = art
	_tafel_ab = _zeit
	if bool(SPERR_TAFEL[art].get("info", false)):
		Ton.spiele(self, "ui-fenster-auf")   # Info-Tafel – kein Rütteln am Schloss
		_tafel_ab = -10.0
	else:
		Ton.spiele(self, "ui-gesperrt", 0.0, 0.0, "hit-thud")


func _tafel_zu() -> void:
	TafelKlick.zu()
	_tafel = ""
	Ton.spiele(self, "ui-fenster-zu")


## Vorgabe Paul: an Spiel- und Art-Stil angleichen – Sperr- und Info-Tafel als Holo-Insel wie die übrigen Tafeln – Bild
## in einem Holo-Feld mit Abtastzeilen (gesperrt leicht entsättigt), Titel in Brakk Holo, Bedingung als kupferne Pille
## mit Schloss, „Verstanden“ als Holo-Knopf. Rütteln am Schloss wie bisher.
func _male_tafel(ci: Control) -> void:
	if _tafel == "steuerung":
		MenueTafeln.male_steuerung(ci, _steuer_reiter, _maus, _echt, Touch.noetig())
		return
	if _tafel == "rang":
		MenueTafeln.male_rangleiter(ci, Profil.stat("siege"), _echt, UiBewegung.auf((_zeit - _tafel_ab) * 1.5))
		return
	var d: Dictionary = SPERR_TAFEL[_tafel]
	var t := _zeit - _tafel_ab
	var wackeln := Vector2(roundf(sin(t * 70.0) * 4.0 * maxf(0.0, 1.0 - t / 0.35)), 0.0)   # Rütteln am Schloss
	var info := bool(d.get("info", false))
	var auf := UiBewegung.auf(maxf(t, 0.0) * 1.5) if not info else 1.0
	ci.draw_rect(Rect2(0, 0, 640, 360), Color(0.02, 0.01, 0.05, 0.62))
	var r := Rect2(TAFEL_RECHT.position + wackeln, TAFEL_RECHT.size)
	Stil.holo_insel(ci, r, _echt, maxf(auf, 0.3))
	# Kopfzeile: Art der Tafel klein, rechts das Schloss
	Stil.schreibe(ci, Vector2(r.position.x + 14.0, r.position.y + 12.0), tr("INFO") if info else tr("GESPERRT"), Stil.KLEIN, Color(HOLO_TEXT, 0.55) if info else KUPFER_HELL)
	if not info:
		Stil.symbol(ci, "schloss", Vector2(r.end.x - 18.0, r.position.y + 12.0), 1.0, KUPFER_HELL)
	# Bild links in einem Holo-Feld
	var bild := Rect2(r.position + Vector2(14, 22), Vector2(88, 88))
	Stil.holo_feld(ci, bild.grow(2.0), false)
	ci.draw_rect(bild, Color(0.05, 0.03, 0.12, 0.9))
	var grau := Color(0.72, 0.72, 0.8) if not info else Color.WHITE
	if info:
		Stil.symbol(ci, "raster", bild.get_center(), 3.0, HOLO_TEXT)   # Platzhalter-Bild
	elif _tafel == "brakk":
		var p: Texture2D = Anfuehrer.portraet("brakk")
		if p != null:
			ci.draw_texture_rect(p, bild, false, grau)
	else:
		_phantom_bild(ci, bild)
	var sy := bild.position.y + 1.0
	while sy < bild.end.y:   # Abtastzeilen über dem Bild: es ist eine Übertragung
		ci.draw_rect(Rect2(bild.position.x, sy, bild.size.x, 1.0), Color(0.04, 0.02, 0.1, 0.22))
		sy += 3.0
	var band := bild.position.y + fposmod(_echt * 30.0, bild.size.y)
	ci.draw_rect(Rect2(bild.position.x, band, bild.size.x, 2.0), Color(HOLO_HELL, 0.12))
	# Text rechts
	var x := bild.end.x + 14.0
	var weite := r.end.x - 14.0 - x
	var tw := Stil.titel(ci, Vector2(x, r.position.y + 30.0), tr(str(d["titel"])), Stil.GROSS, Color.WHITE)
	ci.draw_rect(Rect2(x, r.position.y + 38.0, minf(tw + 14.0, weite), 1.0), Color(HOLO_TEXT, 0.9))
	ci.draw_rect(Rect2(x, r.position.y + 39.0, minf(tw + 14.0, weite), 2.0), Color(HOLO_HELL, 0.25))
	Stil.absatz(ci, Vector2(x, r.position.y + 46.0), tr(str(d["text"])), weite, Stil.KLEIN, Color(HOLO_TEXT, 0.85))
	var bedingung := tr(str(d["bedingung"]))
	if _tafel == "phantom" and int(Profil.stat("beste_runde")) > 0:
		bedingung += "\n" + tr("Bisher: Runde %d von %d") % [mini(int(Profil.stat("beste_runde")), Werte.LETZTE_RUNDE), Werte.LETZTE_RUNDE]
	if not info and bedingung != "":
		var bh := Stil.absatz_groesse(bedingung, weite - 22.0, Stil.KLEIN).y + 8.0
		var br := Rect2(x, bild.end.y - bh, weite, bh)
		Stil.holo_pille(ci, br, KUPFER_HELL)
		Stil.symbol(ci, "schloss", Vector2(br.position.x + 9.0, br.position.y + 9.0), 1.0, KUPFER_HELL)
		Stil.absatz(ci, Vector2(br.position.x + 18.0, br.position.y + 4.0), bedingung, weite - 22.0, Stil.KLEIN, KUPFER_HELL.lightened(0.2))
	# Knopf
	var k := Rect2(TAFEL_KNOPF.position + wackeln, TAFEL_KNOPF.size)
	var an := k.has_point(_maus)
	Stil.holo_feld(ci, k, an)
	Stil.holo_doppelkante(ci, k, HOLO_TEXT, 0.9 if an else 0.5)
	Stil.holo = true
	Stil.schreibe_mittig(ci, k.get_center() + Vector2(0, 1), tr("Verstanden"), Stil.NORMAL, Color.WHITE if an else HOLO_TEXT)
	Stil.holo = false


## 11.12. (Paul: „Phantom-Sperre auf den aktuellen Grafikstand“): statt der Kästchen-Silhouette eine Verteidigung aus
## den echten Spielbildern – Fabrik und zwei MG-Nester auf einem Holo-Raster – als Phantom: geisterhaft cyan, leicht
## flackernd, mit einem lila Nachbild, das hinter dem Bild herzieht.
func _phantom_bild(ci: Control, bild: Rect2) -> void:
	var geist := Color(0.55, 0.92, 1.0)
	var boden := bild.end.y - 12.0
	# Holo-Raster als Boden (perspektivisch: Linien laufen zur Mitte hin zusammen)
	for i in 4:
		var y := boden + i * 3.0 + float(i * i)
		if y >= bild.end.y - 1.0:
			break
		ci.draw_rect(Rect2(bild.position.x + 2.0, y, bild.size.x - 4.0, 1.0), Color(geist, 0.16 - i * 0.03))
	for i in 7:
		var x0 := bild.position.x + 8.0 + i * 12.0
		var mitte := bild.get_center().x
		ci.draw_line(Vector2(x0, bild.end.y - 2.0), Vector2(lerpf(x0, mitte, 0.35), boden), Color(geist, 0.1), 1.0)
	# zwei MG-Nester weiter hinten (halbe Größe), vorn die Fabrik (ganze Größe, 1 Bildpunkt = 1 UI-Pixel)
	var nest := _bild(Werte.NEU + "tuerme/mg_nest_offen.png")
	var fabrik := _bild(Werte.NEU + "gebaeude/fabrik_grund.png")
	var teile: Array = []   # [Textur, Ziel]
	if nest != null:
		for x: float in [bild.position.x + 2.0, bild.end.x - 34.0]:
			teile.append([nest, Rect2(x, boden - 34.0, 32.0, 32.0)])
	if fabrik != null:
		teile.append([fabrik, Rect2(roundf(bild.get_center().x - 32.0), boden - 58.0, 64.0, 64.0)])
	PunktBild.male_phantom(ci, teile, _echt)
	# kurzer Aussetzer: alle ~3 s verrutscht ein schmaler Streifen
	var takt := fmod(_echt, 3.1)
	if takt < 0.12:
		var sy := bild.position.y + 20.0 + fmod(floorf(_echt / 3.1) * 23.0, bild.size.y - 40.0)
		ci.draw_rect(Rect2(bild.position.x, sy, bild.size.x, 3.0), Color(geist, 0.28))
		ci.draw_rect(Rect2(bild.position.x + 4.0, sy + 3.0, bild.size.x - 8.0, 1.0), Color(1.0, 0.45, 0.95, 0.3))


func _rogue_gesperrt() -> void:
	_meldung = tr("Befehl 24 schaltest du frei, wenn du Classic bis Runde 20 gewinnst.")


## Order 24 auf einer Rogue-Karte (Regelpaket modus "rogue" – main.gd startet dann Order24).
func _rogue_los(kname: String) -> void:
	Werte.setze_anfuehrer("brakk")   # Befehl 24 gilt nur Brakk – keine Anführerwahl
	_starte(true, "normal", kname, "")


## G2 (27.11., Paul): Bossarena – Befehl 24 auf der großen Karte, Order24 baut dann nur den Kampfplatz.
func _bossarena_los() -> void:
	BrakkBossarena.laeuft = true
	_rogue_los(Werte.ORDER24_KARTE_NAME)


## Startet einen Modus. Gespielt wird auf der großen Karte (Paul 16.11.); nur aufgezeichnete Bauten (Phantom
## angreifen) bringen ihre eigene Kartengröße mit. Passt die Größe nicht, wird umgestellt und die Szene neu geladen –
## main.gd startet dann über naechster_start gleich in den Modus.
## Ebenso die Karte – alles außer „Herausforderungen“ spielt auf der Hauptkarte PaulLand.
## Herausforderung: "" für alle anderen Modi – so bleibt keine aus einer früheren Partie hängen.
func _starte(gross: bool, art: String, karte: String = "paulland", herausforderung: String = "") -> void:
	Werte.herausforderung = herausforderung
	spiel.herausforderung = herausforderung
	if Werte.karte_gross != gross or (gross and Werte.karte_name != karte):
		Werte.karte_name = karte
		Werte.setze_karte(gross)
		Werte.speichere_einstellungen()
		spiel.naechster_start = art
		Ladebild.lade(_welt.get_tree(), _in_ego(art))   # Ladebild statt eingefrorenem Bild; 2.12. (Block L3): Brakk-Modus hinter Schwarz
		return
	if _in_ego(art):
		Ladebild.nur_schwarz(_welt.get_tree())   # aus dem Schwarzen landet Brakk
	if art == "normal":
		gewaehlt.emit(false)
	elif art == "sandbox":
		gewaehlt.emit(true)
	elif art == "tutorial":
		tutorial_gewaehlt.emit()
	elif art == "brakk":
		brakk_gewaehlt.emit()
	elif art.begins_with("angriff:"):
		phantom_gewaehlt.emit("verteidigung", art.trim_prefix("angriff:"))
	elif art.begins_with("verteidigt:"):
		phantom_gewaehlt.emit("angriff", art.trim_prefix("verteidigt:"))


## Startet `art` auf der eingestellten Karte in der Ego-Sicht (Classic, Befehl 24, Bossarena, Tutorial)?
func _in_ego(art: String) -> bool:
	var regeln: Variant = Werte.karten_daten(Werte.karte_name).get("regeln", {})   # nicht Werte.modus(): das gilt erst nach dem Neuladen
	return art == "brakk" or (art == "normal" and regeln is Dictionary and str((regeln as Dictionary).get("modus", "normal")) in ["brakk", "rogue"])


## `spiel` steht erst jetzt fest – Liste neu aufbauen (für „Fortsetzen“) und einmal pro Programmstart melden,
## dass eine Partie ohne Ende lief (Diagnose für die Abstürze am Handy).
static var _unterbrochen_gemeldet := false

func _ready() -> void:
	for af: Dictionary in Anfuehrer.LISTE:
		Anfuehrer.portraet(str(af["id"]))   # Porträts vorladen (sonst erscheint das Bild beim ersten Zeichnen weiß)
	if not _welt.get_window().files_dropped.is_connected(_dateien_fallen):
		_welt.get_window().files_dropped.connect(_dateien_fallen)   # Import eigener Karten
	BrakkBossarena.laeuft = false   # G2: im Menü läuft keine Bossarena mehr
	if not Touch.noetig():
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE   # aus Ego-Sicht/Boss-Arena kommend war die Maus noch gefangen
	if BrakkBossarena.menue_seite != "":
		_zeige(BrakkBossarena.menue_seite)   # G2: „Anderer Boss“
		BrakkBossarena.menue_seite = ""
	if _seite != "haupt":
		return
	_baue()
	var runde: int = spiel.zwischenstand_runde() if spiel != null else 0
	if runde > 0 and not _unterbrochen_gemeldet:
		_unterbrochen_gemeldet = true
		print("Zwischenstand gefunden: Partie in Runde %d lief ohne Ende." % runde)
		_meldung = tr("Die Seite wurde neu geladen – deine Partie kannst du fortsetzen.") if OS.has_feature("web") else tr("Deine letzte Partie ist nicht beendet – du kannst sie fortsetzen.")
	# Diagnose – brach die letzte Sitzung ohne reguläres Ende ab? Einmal melden, mit Modus und Runde.
	var ab: Dictionary = spiel.abgebrochene_sitzung() if spiel != null else {}
	if not ab.is_empty():
		var wo := tr("%s, Runde %d (%s)") % [str(ab.get("modus", "?")), int(ab.get("runde", 0)), str(ab.get("abschnitt", "?"))]
		print("Abgebrochene Sitzung: ", wo, " seit ", ab.get("zeit", "?"))
		_meldung = (tr("Die letzte Partie brach ohne Ende ab: %s – die Seite wurde neu geladen.") if OS.has_feature("web") else tr("Die letzte Partie brach ohne Ende ab: %s.")) % wo
		if runde > 0:
			_meldung += " " + tr("Fortsetzen ganz oben.")
		# Abbruch und passender Zwischenstand – gleich fortsetzen (ein Tipp, am Handy ohnehin für den Ton nötig).
		# Schutz vor einer Absturzschleife: brach es schon zweimal kurz nach dem Fortsetzen ab, normal ins Startmenü.
		if runde > 0:
			if _auto_folge() >= 2:
				_auto_folge_loeschen()
				_meldung = tr("Die Partie brach zweimal kurz nach dem Fortsetzen ab – bitte selbst wählen (Fortsetzen ganz oben).")
			else:
				_auto = runde
				_auto_modus = str(ab.get("modus", ""))
				_titel = false
				_titel_aus()   # kein Titelbild vor dem Fortsetzen-Bild


# ------------------------------------------------------------------ Automatisch fortsetzen (19.11.)

## Brach die letzte Sitzung ab (am Handy lädt der Browser die Seite neu) und gibt es einen Zwischenstand, zeigt das Menü
## statt Titelbild und Liste ein Bild „Partie wird fortgesetzt“ – ein Tipp setzt fort, „Zum Hauptmenü“ nicht.
## In user://auto_fortsetzen.json zählt „folge“ die Fortsetzungen, die innerhalb von AUTO_HALTEN Sekunden wieder
## abbrachen; ab 2 geht es normal ins Startmenü. Läuft die Partie länger, löscht ein Zeitgeber den Zähler.
const AUTO_DATEI := "user://auto_fortsetzen.json"
const AUTO_HALTEN := 60.0
const AUTO_KNOPF := Rect2(256, 314, 128, 20)
var _auto := 0                    # Runde, die gleich fortgesetzt wird (0 = nein)
var _auto_modus := ""


static func _auto_folge() -> int:
	if not FileAccess.file_exists(AUTO_DATEI):
		return 0
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(AUTO_DATEI))
	return int((d as Dictionary).get("folge", 0)) if d is Dictionary else 0


static func _auto_folge_loeschen() -> void:
	if FileAccess.file_exists(AUTO_DATEI):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(AUTO_DATEI))


func _auto_los() -> void:
	var folge := _auto_folge() + 1   # vor dem Öffnen lesen – WRITE leert die Datei
	var datei := FileAccess.open(AUTO_DATEI, FileAccess.WRITE)
	if datei != null:
		datei.store_string(JSON.stringify({"folge": folge}))
		datei.close()
	# Läuft die Partie länger als AUTO_HALTEN (dazu die Ladezeit), war es keine Absturzschleife. Der Zeitgeber gehört dem
	# SceneTree und überlebt den Szenenwechsel; Echtzeit, auch in der Pause.
	_welt.get_tree().create_timer(AUTO_HALTEN + 15.0, true, false, true).timeout.connect(Startmenue._auto_folge_loeschen)
	_auto = 0
	_fortsetzen()


func _auto_abbrechen() -> void:
	_auto = 0
	_auto_folge_loeschen()
	_frage_namen_beim_ersten_mal()


## 11.12. (Paul: „auf den aktuellen Stil bringen“): wie Ladebild und Web-Ladeseite – lila Grund mit Abtastzeilen, die
## Marke hoch (Siegel voll), die Holo-Linie pulsiert; darunter Titel in Brakk Holo, Runde und Modus als kupferne Pille,
## die Aufforderung pulsierend und „Zum Hauptmenü“ als Holo-Knopf. Ein Tipp setzt fort; das Ladebild danach sieht gleich
## aus und füllt das Siegel.
func _male_auto(ci: Control) -> void:
	ci.draw_rect(Rect2(0, 0, 640, 360), Marke.GRUND)
	Marke.abtastzeilen(ci, Rect2(0, 0, 640, 360), 1.0)
	Marke.hoch(ci, 1.0, 1.0, _echt)
	Marke.linie(ci, 1.0, 1.0, _echt, true)
	var mx := 320.0
	var titel := tr("Partie wird fortgesetzt").to_upper()
	var tw := Stil.titel_breite(titel, Stil.GROSS)
	Stil.titel(ci, Vector2(roundf(mx - tw / 2.0), 252.0), titel, Stil.GROSS, Color.WHITE)
	var info := (tr("Runde %d") % _auto) + (" · " + _auto_modus if _auto_modus != "" else "")
	var pw := Stil.breite(info, Stil.KLEIN) + 24.0
	var pille := Rect2(roundf(mx - pw / 2.0), 266.0, roundf(pw), 16.0)
	Stil.holo_pille(ci, pille, KUPFER_HELL)
	Stil.schreibe_mittig(ci, pille.get_center() + Vector2(0, 1), info, Stil.KLEIN, KUPFER_HELL.lightened(0.2))
	var puls := 0.6 + 0.4 * (0.5 + 0.5 * sin(_echt * 3.2))
	var auf := (tr("TIPPEN ZUM WEITERSPIELEN") if Touch.ohne_maus() else tr("KLICKEN ZUM WEITERSPIELEN"))
	var aw := Stil.titel_breite(auf, Stil.NORMAL)
	Stil.titel(ci, Vector2(roundf(mx - aw / 2.0), 296.0), auf, Stil.NORMAL, Color(HOLO_TEXT, puls))
	var an := AUTO_KNOPF.has_point(_maus)
	Stil.holo_feld(ci, AUTO_KNOPF, an)
	Stil.holo_doppelkante(ci, AUTO_KNOPF, HOLO_TEXT, 0.9 if an else 0.5)
	Stil.holo = true
	Stil.schreibe_mittig(ci, AUTO_KNOPF.get_center() + Vector2(0, 1), tr("Zum Hauptmenü"), Stil.NORMAL, Color.WHITE if an else HOLO_TEXT)
	Stil.holo = false


## Zwischenstand laden – main.gd setzt ihn beim Neuaufbau der Szene hin.
func _fortsetzen() -> void:
	var karte: String = str(spiel.lies_zwischenstand().get("karte", "paulland"))   # auf der Karte der Partie
	var gross := int(spiel.lies_zwischenstand().get("spalten", Werte.SPALTEN)) == 28   # Phantom-Angriff: Größe des Phantoms
	if karte != Werte.karte_name or Werte.karte_gross != gross:
		Werte.karte_name = karte
		if Werte.karte_gross != gross:
			Werte.setze_karte(gross)
		Werte.speichere_einstellungen()
	Werte.herausforderung = str(spiel.lies_zwischenstand().get("herausforderung", ""))
	spiel.naechster_start = "fortsetzen"
	Ladebild.lade(_welt.get_tree())


func _tutorial_umschalten() -> void:
	_tutorial = not _tutorial
	_baue()


## Spielen → Elitewellen (Beta) an/aus (gemerkt im Profil).
func _elitewellen_umschalten() -> void:
	_elitewellen = not _elitewellen
	Profil.setze_einstellung("elitewellen", _elitewellen)
	_baue()


func _beenden() -> void:
	_welt.get_tree().quit()


func _phantom(art: String) -> void:
	if _laedt:
		return
	var wie := str(Profil.einstellung("phantom_wahl", "zufall"))
	# Lädt die Liste noch, kurz warten – sonst käme ein eingebautes Phantom, obwohl der Pool gleich da ist
	if Online.zustand == "laedt":
		_laedt = true
		_meldung = tr("Phantom wird geladen …")
		while Online.zustand == "laedt":
			await _welt.get_tree().process_frame
		_laedt = false
		_meldung = ""
	# zuerst online (der aktuelle Pool aller Spieler), sonst die eingebauten Phantome
	if Online.bereit() and not (Online.listen[art] as Array).is_empty():
		_laedt = true
		_meldung = tr("Phantom wird geladen …")
		var e := Online.waehle(art, wie)
		var pfad := "" if e.is_empty() else await Online.hole(e)
		if pfad != "" and art == "verteidigung":
			var ersatz: Array = []
			var ohne: Array = [str(e["id"])]
			for i in 6:   # der Angriff läuft immer bis Runde 20 – genug Ersatz holen (sonst springt der eingebaute Pool ein)
				var x := Online.waehle("verteidigung", "zufall", ohne)
				if x.is_empty():
					break
				ohne.append(str(x["id"]))
				var p := await Online.hole(x)
				if p != "":
					ersatz.append(p)
			Online.ersatz_pfade = ersatz
			_starte(int(e.get("spalten", 28)) == 28, "angriff:" + pfad)
			return
		if pfad != "":
			_starte(true, "verteidigt:" + pfad)
			return
		_laedt = false
		_meldung = ""
	var funde := Phantom.liste(art, true)
	if funde.is_empty():
		_meldung = tr("Noch kein Phantom da: Gewinne eine Partie, dann wird dein Bau zum ersten Phantom.") if art == "verteidigung" else tr("Noch kein Angriff da: Greife zuerst selbst einmal als Angreifer an.")
		return
	if wie == "staerkste":
		funde.sort_custom(func(a, b): return int(a["wert"]) > int(b["wert"]))
		funde = funde.slice(0, 5)
	var f: Dictionary = funde.pick_random()
	if art == "verteidigung":
		_starte(int(f.get("spalten", 20)) == 28, "angriff:" + str(f["pfad"]))   # der Bau bringt seine Kartengröße mit
	else:
		_starte(true, "verteidigt:" + str(f["pfad"]))


## erster Besuch im Phantom-Menü – Sonde 7 erklärt in drei Sätzen; „So funktioniert's“ ruft sie wieder auf.
## Danach, falls vorhanden, der Phantom-Bericht (G): was seit dem letzten Besuch mit deinen Phantomen geschah.
func _phantom_einfuehrung() -> void:
	var bt := Online.bericht_text()
	if bt != "":
		_meldung = bt
		_meldung_gold = true
		Profil.setze_einstellung("phantom_bericht_seit", Time.get_datetime_string_from_system(true) + "Z")
		Online.bericht = {}
	if not bool(Profil.einstellung("pe_menue", false)):
		Profil.setze_einstellung("pe_menue", true)
		_phantom_erklaeren()


func _phantom_erklaeren() -> void:
	if is_instance_valid(_funk):
		_funk.schliessen()
	_funk = Funkfenster.zeige(self, [
		{"text": tr("Ein Phantom ist die Aufzeichnung eines echten Spielers: Dein Bau bleibt zurück, andere greifen ihn an – und du greifst ihre an.")},
		{"text": tr("Angreifen: Du planst Wellen gegen einen fremden Bau. Verteidigen: Du hältst gegen einen fremden Angriff.")},
		{"text": tr("Dein Angriff beginnt in Runde %d – die Verteidigung steht dann schon.") % Phantom.ANGRIFF_AB_RUNDE},
		{"text": tr("Jeder Lauf zählt für deine Elo: gegen Stärkere zu gewinnen bringt mehr. Die ersten 5 Läufe sind deine Einstufung – so lange ist dein Rang vorläufig.")},
	])
	_funk.unten = 716.0
	_funk.layer = 101   # das Startmenü selbst liegt auf Ebene 100


## Phantom direkt starten (main.gd: „Nochmal angreifen“).
func zeige_phantome(art: String) -> void:
	_zeige("phantom")
	_phantom(art)


func _wahl_umschalten() -> void:
	Profil.setze_einstellung("phantom_wahl", "zufall" if str(Profil.einstellung("phantom_wahl", "zufall")) == "staerkste" else "staerkste")
	_baue()


# ------------------------------------------------------------------ Profil (18.11.)

func _tippt() -> bool:
	return _eingabe != null and _eingabe.has_focus()


func _name_text() -> String:
	if _tippt():
		return _eingabe.text + ("_" if fmod(_zeit, 1.0) < 0.55 else " ")
	return Profil.name() if Profil.hat_namen() else tr("(noch keiner)")


## Entwicklercode – dasselbe unsichtbare Eingabefeld wie beim Namen, Enter oder „Einlösen“ löst ein.
func _code_text() -> String:
	if _tippt() and _code_modus:
		return _eingabe.text + ("_" if fmod(_zeit, 1.0) < 0.55 else " ")
	return _code if _code != "" else "–"


func _starte_code() -> void:
	if _tippt():
		return
	if OS.has_feature("web") and DisplayServer.is_touchscreen_available():
		var antwort: Variant = JavaScriptBridge.eval("window.prompt(%s, %s)" % [JSON.stringify(tr("Code:")), JSON.stringify(_code)], true)
		if antwort is String:
			_code = (antwort as String).strip_edges()
			_baue()
		return
	_code_modus = true
	_eingabe.max_length = 32
	_eingabe.text = _code
	_eingabe.grab_focus()
	_eingabe.caret_column = _eingabe.text.length()
	_meldung = ""
	_baue()


## Feld verlassen, Getipptes behalten.
func _code_merken() -> void:
	if _tippt() and _code_modus:
		_code = _eingabe.text.strip_edges()
		_eingabe.release_focus()


func _loese_code() -> void:
	_code_merken()
	if Profil.code_einloesen(_code):
		_code = ""
		_code_tafel = false   # eingelöst – die Tafel geht zu (die Einblendung meldet die Wirkung)
	_baue()


## Klick auf „Version N“ – der fünfte innerhalb von 3 s öffnet die Code-Tafel.
func _version_klick() -> void:
	_version_klicks.append(_echt)
	while not _version_klicks.is_empty() and _echt - _version_klicks[0] > 3.0:
		_version_klicks.pop_front()
	if _version_klicks.size() >= 5:
		_version_klicks.clear()
		_code_tafel = true
		_code_tafel_ab = _echt
		Ton.spiele(self, "ui-fenster-auf")
		_starte_code()


func _code_tafel_zu() -> void:
	_code_merken()
	_code_tafel = false
	Ton.spiele(self, "ui-fenster-zu")
	_baue()


func _code_feld() -> Rect2:
	return Rect2(CODE_TAFEL.position + Vector2(14, 30), Vector2(CODE_TAFEL.size.x - 28.0, 18))


func _code_knopf(rechts: bool) -> Rect2:
	return Rect2(CODE_TAFEL.position + Vector2(CODE_TAFEL.size.x - 14.0 - 90.0 if rechts else 14.0, 58), Vector2(90, 16))


func _male_code_tafel(ci: Control) -> void:
	var w := UiBewegung.auf(_echt - _code_tafel_ab)
	ci.draw_rect(Rect2(0, 0, 640, 360), Color(0.02, 0.01, 0.05, 0.7 * w))
	var r := CODE_TAFEL
	var rr := _entfaltet(r, 1.0, maxf(w, 0.05))
	ci.draw_colored_polygon(Stil.holo_umriss(rr, 12.0), Color(0.04, 0.02, 0.1, 0.85 * w))   # dicht, damit die Tafel dahinter nicht durchscheint
	Stil.holo_tafel(ci, rr, w, _echt, false)
	if w < 1.0:
		return
	Stil.holo = true
	Stil.schreibe(ci, r.position + Vector2(16, 14), tr("Code").to_upper(), Stil.GROSS, Color.WHITE)
	Stil.holo = false
	var f := _code_feld()
	Stil.holo_feld(ci, f, _tippt())
	Stil.schreibe(ci, Vector2(f.position.x + 6.0, f.get_center().y), _code_text(), Stil.NORMAL, Stil.HOLO_TEXT)
	for rechts: bool in [false, true]:
		var k := _code_knopf(rechts)
		var an := k.has_point(_maus)
		Stil.holo_feld(ci, k, an)
		Stil.schreibe_mittig(ci, k.get_center(), tr("Schließen") if rechts else tr("Einlösen"), Stil.NORMAL, Color.WHITE if an else Stil.HOLO_TEXT)


func _starte_eingabe() -> void:
	if _tippt():
		return
	_code_modus = false
	_eingabe.max_length = Profil.NAME_MAX
	if OS.has_feature("web") and DisplayServer.is_touchscreen_available():
		# am Handy öffnet das unsichtbare Feld keine Bildschirmtastatur – dort das Eingabefenster des Browsers
		var alt := Profil.name() if Profil.hat_namen() else ""
		var antwort: Variant = JavaScriptBridge.eval("window.prompt(%s, %s)" % [JSON.stringify(tr("Dein Spitzname (bis %d Zeichen):") % Profil.NAME_MAX), JSON.stringify(alt)], true)
		if antwort is String:
			_eingabe.text = (antwort as String).strip_edges().substr(0, Profil.NAME_MAX)
			_bestaetige_namen()
			_baue()
		return
	_eingabe.text = Profil.name() if Profil.hat_namen() else ""
	_eingabe.grab_focus()
	_eingabe.caret_column = _eingabe.text.length()
	_wahl = 0
	_meldung = ""
	_baue()


func _bestaetige_namen() -> void:
	if Profil.setze_name(_eingabe.text):
		_eingabe.release_focus()
		if _erststart:
			_erststart = false
			_zeige("grafik" if _grafik_frage_offen() else "haupt")
		else:
			_baue()
	else:
		_meldung = tr("Bitte einen Namen mit Buchstaben oder Ziffern.")


func _spaeter() -> void:
	Profil.setze_gefragt()
	_erststart = false
	_zeige("grafik" if _grafik_frage_offen() else "haupt")


## Handy/Tablet beim allerersten Start: Vogelperspektive vorschlagen. HD-2D braucht viel WebGL-Speicher –
## der wahrscheinlichste Grund für die Abstürze am Handy. Gefragt wird einmal (Werte.grafik_gefragt).
func _grafik_frage_offen() -> bool:
	Werte.lade_einstellungen()
	return Touch.ohne_maus() and not Werte.grafik_gefragt   # nur Handy/Tablet, nicht Laptop mit Touchscreen


func _grafik_antwort(modus: String) -> void:
	Werte.setze_grafik(modus)
	Werte.grafik_gefragt = true
	Werte.speichere_einstellungen()
	_zeige("haupt")


func _frage_namen_beim_ersten_mal() -> void:
	if Profil.hat_namen():   # Pflicht – auch wer früher „Später“ gewählt hat, wird jetzt gefragt
		if _grafik_frage_offen():
			_zeige("grafik")
		return
	_erststart = true
	_zeige("profil")
	_starte_eingabe()


## Emblem „Terrain Conquester“ unten rechts – Platzhalter aus Stil-Mitteln (Kupferschrift auf Metallplatte),
## bis das Logo kommt. Leuchtet beim Überfahren, ein Klick öffnet die Seite.
func _tc_rect() -> Rect2:
	var w := Stil.breite("Terrain Conquester", Stil.lesbar(Stil.NORMAL)) + 22.0   # sprache: fest (Eigenname)
	return Rect2(_rand.end.x - 12.0 - w, 341.0 + _rand.end.y - 360.0, w, 14.0)   # unter den Tafeln (enden bei 336), an der Ecke unten rechts


## sichtbarer Umschalter im Hauptmenü, links neben dem Emblem – Alt · Ausblick · Klippe (zum Vergleichen).
const ANSICHTEN := [["alt", "Alt"], ["ausblick", "Ausblick"], ["klippe", "Klippe"], ["klippe2", "Klippe 2"]]   # sprache: fest (übersetzt beim Zeichnen)


func _ansicht() -> String:
	return "alt" if _alt else _buehne_name()


## Gewählte Bühne: „ausblick“, „klippe“ oder „klippe2“.
func _buehne_name() -> String:
	return _buehne.szene


## „Klippe 2“ mit Hologramm – schmale Unterseiten stehen rechts im weichen Bereich (links bleibt Brakk scharf).
func _rechts() -> bool:
	return _projektion and _holo_stil and not _alt and _seite not in BREITE_SEITEN


func _liste_x() -> float:
	return 640.0 - 26.0 - BREITE if _rechts() else LISTE_X


func _ansicht_rects() -> Array:
	var rs: Array = []
	var x := (_tc_rect().position.x if TC_ADRESSE != "" else 628.0) - 8.0
	for i in range(ANSICHTEN.size() - 1, -1, -1):
		var w := Stil.breite(tr(str(ANSICHTEN[i][1])), Stil.NORMAL) + 14.0
		x -= w
		rs.push_front(Rect2(x, 341.0, w, 14.0))
	return rs


func _ansicht_setzen(id: String) -> void:
	if id == "alt":
		if not _alt:
			_stil_umschalten()
		return
	if _alt:
		_stil_umschalten()
	if _buehne_name() != id:
		_buehne_umschalten(id)


func _male_ansicht(ci: Control) -> void:
	var rs := _ansicht_rects()
	var jetzt := _ansicht()
	for i in rs.size():
		var r: Rect2 = rs[i]
		var aktiv: bool = ANSICHTEN[i][0] == jetzt
		var an := r.has_point(_maus)
		Stil.platte(ci, r, 3.0, Color(LICHT, 0.22) if aktiv else (Color(LICHT, 0.1) if an else Stil.METALL_DUNKEL), LICHT if aktiv or an else Stil.RAHMEN)
		Stil.schreibe(ci, Vector2(r.position.x + 7.0, r.get_center().y), tr(str(ANSICHTEN[i][1])), Stil.NORMAL, Color.WHITE if aktiv else (LICHT if an else Stil.TEXT_BLASS))


func _male_tc_emblem(ci: Control) -> void:
	if TC_ADRESSE == "":
		return
	var r := _tc_rect()
	var an := r.has_point(_maus)
	# Holo-Feld wie die übrige Oberfläche (statt Pixel-Metall in Kupfer – Kupfer heißt „Gegner“)
	ci.draw_colored_polygon(Stil.holo_umriss(r, 4.0), Color(0.04, 0.02, 0.1, 0.7))
	Stil.holo_feld(ci, r, an)
	var farbe := Color.WHITE if an else Color(Stil.HOLO_TEXT, 0.8)
	Stil.schreibe(ci, Vector2(r.position.x + 7.0, r.get_center().y), "Terrain Conquester", Stil.NORMAL, farbe)   # sprache: fest (Eigenname)
	# kleiner Pfeil nach rechts oben: führt aus dem Spiel hinaus
	var p := Vector2(r.end.x - 9.0, r.get_center().y)
	ci.draw_line(p + Vector2(-3, 3), p + Vector2(3, -3), farbe, 1.0)
	ci.draw_line(p + Vector2(0, -3), p + Vector2(3, -3), farbe, 1.0)
	ci.draw_line(p + Vector2(3, -3), p + Vector2(3, 0), farbe, 1.0)


func _oeffne_tc() -> void:
	if OS.has_feature("web"):
		JavaScriptBridge.eval("window.open(%s, '_blank')" % JSON.stringify(TC_ADRESSE))
	else:
		OS.shell_open(TC_ADRESSE)


## Profil-Statistik neu gegliedert – Dienstgrad, Kacheln, Abschnitte Verteidigung (Leuchtblau) und
## Phantom-Modus (Kupfer). 01.12. (Block B2): weniger, aber klarere Zahlen, alles im Holo-Stil – Kacheln Partien,
## Siege, Spielzeit; Lieblinge ohne Kill-Zahl; Phantom-Modus mit Quoten statt Bestwerten.
const DIENSTGRADE := MenueTafeln.DIENSTGRADE
const SIGNAL_GELB := Color("f0c040")   # STIL.md – Signalgelb nur für Ziel/Interaktion und die Rang-Pille
const PROFIL_KACHEL_H := 34.0

func _male_profil_tafel(ci: Control) -> void:
	_profil_rahmen(ci)
	var x := TAFEL.position.x + 12.0
	var rechts := TAFEL.end.x - 12.0
	var y := TAFEL.position.y + 26.0
	var siege := Profil.stat("siege")
	# Kacheln
	y = _profil_kacheln(ci, x, rechts, y, Stil.HOLO_HELL, [
		[tr("PARTIEN"), str(Profil.stat("partien")), Color.WHITE],
		[tr("SIEGE"), str(siege), Color.WHITE],
		[tr("GESAMTSPIELZEIT"), _spielzeit_text(Profil.stat("spielzeit")), Color.WHITE]])
	# Abschnitt Verteidigung
	var e := Profil.liebling("einheit:")
	var t := Profil.liebling("turm:")
	y = _profil_abschnitt(ci, x, rechts, y + 8.0, tr("Verteidigung"), LICHT)
	y = _profil_kacheln(ci, x, rechts, y, LICHT, [
		[tr("GEGNER BESIEGT"), str(Profil.stat("kills")), Color.WHITE],
		[tr("LIEBLINGSEINHEIT"), tr(str(Werte.EINHEITEN.get(e[0], {}).get("name", e[0]))) if not e.is_empty() else "–", Color.WHITE],
		[tr("LIEBLINGSTURM"), tr(str(Werte.TURMARTEN.get(t[0], {}).get("name", t[0]))) if not t.is_empty() else "–", Color.WHITE]])
	# Abschnitt Phantom-Modus (Season 1 aus den geladenen Online-Listen; offline oder ohne Lauf „–“)
	var za := _zahlen(Profil.id(), "angriff")
	var zv := _zahlen(Profil.id(), "verteidigung")
	y = _profil_abschnitt(ci, x, rechts, y + 8.0, tr("Phantom-Modus"), KUPFER_HELL)
	_profil_kacheln(ci, x, rechts, y, KUPFER_HELL, [
		[tr("ANGRIFFE"), str(za["spiele"]) if za["da"] else str(Profil.stat("angriffe")), Color.WHITE, tr("Duelle gewonnen") + " " + _quote_text(za)],
		[tr("VERTEIDIGUNGEN"), str(zv["spiele"]) if zv["da"] else "–", Color.WHITE, tr("gehalten") + " " + _quote_text(zv)],
		[tr("ANGRIFFS-ELO"), _elo_wert(za), KUPFER_HELL, _elo_zusatz(za)],
		[tr("VERTEIDIGUNGS-ELO"), _elo_wert(zv), LICHT, _elo_zusatz(zv)]], 2)
	_male_rang_pille(ci, siege)
	_male_erfolge(ci)


## Holo-Rahmen der rechten Profiltafel (Gesamtübersicht und Brakk-Modus).
func _profil_rahmen(ci: Control) -> void:
	ci.draw_colored_polygon(Stil.holo_umriss(TAFEL, 12.0), Color(0.04, 0.02, 0.1, 0.7))
	Stil.holo_tafel(ci, TAFEL, UiBewegung.auf(_echt - _seite_seit), _echt, false)


## Abschnittstitel in der Holo-Schrift mit feiner Linie in der Abschnittsfarbe; gibt das y der Kacheln zurück.
func _profil_abschnitt(ci: Control, x: float, rechts: float, y: float, titel: String, farbe: Color) -> float:
	Stil.holo = true
	var tw := Stil.schreibe(ci, Vector2(x, y), titel.to_upper(), Stil.NORMAL, farbe)
	Stil.holo = false
	ci.draw_rect(Rect2(x + tw + 6.0, y, rechts - x - tw - 6.0, 1.0), Color(farbe, 0.35))
	return y + 13.0


## Eine Reihe Holo-Kacheln mit Doppelkante in der Abschnittsfarbe: [Name, Wert, Wertfarbe(, Zusatz)]. `spalten` = 0:
## so viele wie Kacheln. Gibt das y unter der Reihe zurück.
func _profil_kacheln(ci: Control, x: float, rechts: float, y: float, kante: Color, kacheln: Array, spalten: int = 0) -> float:
	var n := kacheln.size() if spalten <= 0 else spalten
	var kb := floorf((rechts - x - 4.0 * (n - 1)) / n)
	var h := PROFIL_KACHEL_H + (8.0 if kacheln.any(func(k: Array) -> bool: return k.size() > 3) else 0.0)
	for i in kacheln.size():
		var k: Array = kacheln[i]
		var kr := Rect2(x + (i % n) * (kb + 4.0), y + int(i / n) * (h + 8.0), kb, h)
		Stil.holo_feld(ci, kr, false)
		Stil.holo_doppelkante(ci, kr, kante)
		Stil.schreibe_mittig(ci, Vector2(kr.get_center().x, kr.position.y + 8.0), str(k[0]), Stil.KLEIN, Color(Stil.HOLO_TEXT, 0.6))
		var wert := str(k[1])
		var g := Stil.GROSS
		for gr: int in [Stil.GROSS, Stil.NORMAL, Stil.KLEIN]:
			g = gr
			if Stil.breite(wert, gr) <= kb - 8.0:
				break
		while wert.length() > 3 and Stil.breite(wert, g) > kb - 8.0:
			wert = wert.left(-2) + "…"
		Stil.schreibe_mittig(ci, Vector2(kr.get_center().x, kr.position.y + 21.0), wert, g, k[2])
		if k.size() > 3:
			Stil.schreibe_mittig(ci, Vector2(kr.get_center().x, kr.position.y + 33.0), str(k[3]), Stil.KLEIN, Color(Stil.HOLO_TEXT, 0.7))
	return y + ceilf(kacheln.size() / float(n)) * (h + 8.0) - 8.0


## Spielzeit „12 h 34 min“ bzw. „34 min“.
static func _spielzeit_text(sek: int) -> String:
	var m := sek / 60
	return "%d h %02d min" % [m / 60, m % 60] if m >= 60 else "%d min" % m   # sprache: fest (Einheiten gelten auch im Englischen)


## Quote einer Seite (Angriff: Duelle gewonnen, Verteidigung: gehalten) – ohne Lauf oder offline „–“.
func _quote_text(z: Dictionary) -> String:
	if not z["da"] or int(z["duelle"]) <= 0:
		return "–"
	return tr("%d %%") % roundi(100.0 * float(z["siege"]) / float(z["duelle"]))


## Elo auf der Profilseite – vorläufige mit „?“ und Zähler statt der besten.
func _elo_wert(z: Dictionary) -> String:
	if not z["da"]:
		return "–"
	return str(z["elo"]) + ("?" if Online.vorlaeufig(int(z["spiele"])) else "")


func _elo_zusatz(z: Dictionary) -> String:
	if not z["da"]:
		return tr("noch kein Lauf")
	if Online.vorlaeufig(int(z["spiele"])):
		return Online.vorlaeufig_text(int(z["spiele"]))
	return tr("beste %d") % z["elo_max"]


## Rang-Pille oben rechts in Signalgelb (Dienstgrad nach Siegen); Tooltip mit dem nächsten Rang.
## [Dienstgrad, nächster Eintrag aus DIENSTGRADE oder []].
func _dienstgrad(siege: int) -> Array:
	var grad := "Rekrut"   # sprache: fest (übersetzt unten)
	var naechster: Array = []
	for d: Array in DIENSTGRADE:
		if siege >= int(d[0]):
			grad = str(d[1])
		elif naechster.is_empty():
			naechster = d
	return [tr(grad).to_upper(), naechster]


func _rang_pille_rect_fuer(siege: int) -> Rect2:
	Stil.holo = true
	var gw := Stil.breite(str(_dienstgrad(siege)[0]), Stil.NORMAL)
	Stil.holo = false
	return Rect2(roundf(TAFEL.end.x - 12.0 - gw - 30.0), TAFEL.position.y + 5.0, ceilf(gw + 30.0), 14.0)


## Rang-Pille: links das Abzeichen, rechts der Dienstgrad; darunter ein schmaler Balken zum nächsten Rang, links davon
## „14/20 Siege“. Klick öffnet die Rangleiter.
func _male_rang_pille(ci: Control, siege: int) -> void:
	var dg := _dienstgrad(siege)
	var naechster: Array = dg[1]
	var r := _rang_pille_rect_fuer(siege)
	var an := r.has_point(_maus) and _karte_profil == "" and _tafel == ""
	Stil.holo_feld(ci, r, an, SIGNAL_GELB, SIGNAL_GELB)
	ci.draw_rect(Rect2(r.position + Vector2(2, 2), Vector2(20, r.size.y - 4.0)), MenueTafeln.GRUND)
	MenueTafeln.abzeichen(ci, MenueTafeln.rang(siege), r.position + Vector2(12, 7), 2)
	Stil.holo = true
	Stil.schreibe(ci, Vector2(r.position.x + 25.0, r.get_center().y), str(dg[0]), Stil.NORMAL, SIGNAL_GELB)
	Stil.holo = false
	# Fortschritt zum nächsten Rang
	var balken := Rect2(r.position.x, r.end.y + 2.0, r.size.x, 2.0)
	ci.draw_rect(balken, Color(SIGNAL_GELB, 0.18))
	var text := tr("Höchster Rang")
	if not naechster.is_empty():
		var von := int(DIENSTGRADE[MenueTafeln.rang(siege)][0])
		var anteil := clampf(float(siege - von) / float(int(naechster[0]) - von), 0.0, 1.0)
		ci.draw_rect(Rect2(balken.position, Vector2(roundf(balken.size.x * anteil), balken.size.y)), SIGNAL_GELB)
		text = tr("%d/%d Siege") % [siege, int(naechster[0])]
	var tw := Stil.breite(text, Stil.KLEIN)
	Stil.schreibe(ci, Vector2(r.position.x - 6.0 - tw, r.get_center().y), text, Stil.KLEIN, Color(SIGNAL_GELB, 0.8))


## Avatar-Baukasten – ein Teil weiter/zurück bzw. alles würfeln; danach die Seite neu aufbauen.
func _avatar_teil(slot: String, d: int) -> void:
	if Profil.portrait() < Profil.AVATAR_CODE:
		Profil.setze_portrait(Profil.AVATAR_CODE)   # von den alten Bildern auf den Baukasten wechseln
	Profil.setze_avatar_teil(slot, Profil.avatar_teil(slot) + d)
	_baue()


func _avatar_wuerfeln() -> void:
	Profil.wuerfle_avatar()
	_baue()


## Portrait-Auswahl rechts neben den Einträgen der Profilseite – ein Klick blättert weiter.
## 14 Pixel tiefer – in der Brakk-Modus-Ansicht steht in der dritten Zeile der Held.
const PORTRAIT_FELD := Rect2(306, 140, 48, 54)


## auf der Avatar-Seite steht das Bild rechts neben der Tafel (sonst deckt es die Werte zu).
func _portrait_feld() -> Rect2:
	if _seite == "avatar":
		var t := _tafel_rect()
		return Rect2(t.end.x + 10.0, t.position.y + 4.0, 48.0, 54.0)
	return PORTRAIT_FELD


func _male_portrait_wahl(ci: Control) -> void:
	var r := _portrait_feld()
	var drueber := r.has_point(_maus)
	# Holo-Rahmen wie die Profiltafel (statt Metallplatte)
	ci.draw_colored_polygon(Stil.holo_umriss(r, 8.0), Color(0.04, 0.02, 0.1, 0.75))
	Stil.holo_tafel(ci, r, 1.0, _echt, false)
	if drueber:
		Stil.holo_feld(ci, r.grow(-2.0), true)
	ci.draw_texture_rect(Profil.portrait_bild(Profil.portrait()), Rect2(r.position + Vector2(8.0, 5.0), Vector2(32.0, 32.0)), false)
	RangVerzierung.male(ci, Rect2(r.position + Vector2(8.0, 5.0), Vector2(32.0, 32.0)), Profil.id(), _echt)   # Platz 1 einer Rangliste
	var tipp := RangVerzierung.tipp(r, _maus, Profil.id())
	Stil.schreibe_mittig(ci, Vector2(r.get_center().x, r.position.y + 45.0), tipp if tipp != "" else (tr("Bild %d/%d") % [Profil.portrait() + 1, Werte.PORTRAITS.size()] if Profil.portrait() < Profil.AVATAR_CODE else tr("Avatar")), Stil.KLEIN, Stil.GOLD if tipp != "" else (Color.WHITE if drueber else Color(Stil.HOLO_TEXT, 0.6)))


## Zweite Tafel im Profil – Erfolge als Raster aus Symbolen. Nicht freigeschaltet grau, versteckte als „???“.
## Maus über einem Symbol: Name und Bedingung unten in der Tafel.
## Felder 32×32 für die Abzeichen (Motiv 24 UI-Pixel); breiter geht bei 9 Spalten nicht – rechts beginnt
## bei x = 372 die Profiltafel. Die Tafel wächst dafür nach unten (bis knapp über die Versionszeile).
const ERFOLGE_TAFEL := Rect2(LISTE_X - 6.0, 200, 316, 146)
const ERFOLGE_SPALTEN := 9   # 8 statt 7 Spalten; 01.12. (Block B2): 9 – inzwischen 25 Erfolge, die 25. ragte in den Text

func _erfolg_feld(i: int) -> Rect2:
	var p := ERFOLGE_TAFEL.position + Vector2(6.0 + (i % ERFOLGE_SPALTEN) * 34.0, 22.0 + (i / ERFOLGE_SPALTEN) * 34.0)
	return Rect2(p, Vector2(32, 32))


func _male_erfolge(ci: Control) -> void:
	var r := ERFOLGE_TAFEL
	# Holo-Rahmen wie die Profiltafel; Symbole auf Holo-Feldern, verdiente mit Goldkante
	ci.draw_colored_polygon(Stil.holo_umriss(r, 12.0), Color(0.04, 0.02, 0.1, 0.7))
	Stil.holo_tafel(ci, r, 1.0, _echt, false)
	Stil.holo = true
	Stil.schreibe(ci, Vector2(r.position.x + 12.0, r.position.y + 13.0), tr("Erfolge").to_upper() + " %d/%d" % [Erfolge.freigeschaltet(), Erfolge.anzahl()], Stil.NORMAL, Color.WHITE)
	Stil.holo = false
	var info := tr("Zeig auf ein Symbol.")
	for i in Erfolge.LISTE.size():
		var e: Dictionary = Erfolge.LISTE[i]
		var an := Profil.hat_erfolg(str(e["id"]))
		var f := _erfolg_feld(i)
		var drueber := f.has_point(_maus)
		Stil.holo_feld(ci, f, drueber, Stil.GOLD if an else Stil.HOLO, Stil.GOLD if an else Color(0, 0, 0, 0))
		Erfolge.male_abzeichen(ci, e, f.get_center(), 1.0, 30.0, an, 24.0)   # Abzeichen; ohne Bild das Bausymbol wie bisher
		if drueber:
			if an or not bool(e["versteckt"]):
				info = "%s – %s" % [tr(str(e["name"])), tr(str(e["text"]))]
				if str(e.get("belohnung", "")) != "":
					info += " · " + tr("Belohnung: %s") % tr(str(e["belohnung"]))
			else:
				info = "??? – " + (tr(str(e["tipp"])) if e.has("tipp") else tr("ein versteckter Erfolg."))   # manche verraten eine Anspielung
	Stil.absatz(ci, Vector2(r.position.x + 12.0, r.end.y - 22.0), info, r.size.x - 24.0, Stil.KLEIN, Color(Stil.HOLO_TEXT, 0.65))


## Rangliste im Phantom-Menü: beste Angriffe und stärkste Verteidigungen (Elo). Ohne Verbindung der eingebaute Pool.
## neue Darstellung nach dem Prinzip der Star-Fox-Tafel – Konzept unverändert (eine Liste,
## Elo-Reihenfolge, Punkte bzw. gehaltene Duelle + Elo). Reiter Angriff / Verteidigung statt zwei Abschnitten, feste
## Spalten mit dunklen Ziffernfeldern, die Spaltenfarbe trägt die Bedeutung (Name Cyan, Punkte Gold, Elo Kupfer),
## Anführer als Text hinter dem Namen, Top 10 und darunter der eigene Platz fest („DU“), auch außerhalb der Top 10.
const SILBER := Color("c9d4e0")
const RANG_ZEILE := 16.0
const RANG_ZAHL := 10
var _rang_reiter := "angriff"       # angriff | verteidigung
var _rang_zustand := ""            # letzter Stand von Online.zustand (Klang, wenn die Zeilen erscheinen)
var _rang_ansicht := "spieler"      # spieler (Spieler-Elo) | phantome (Phantom-Elo)


## Reiterflächen (für Zeichnen und Klick): [art, Rechteck].
func _rang_reiter_rects() -> Array:
	var x := TAFEL.position.x + 12.0
	var b := (TAFEL.size.x - 24.0 - 4.0) / 2.0
	var y := TAFEL.position.y + 31.0   # Platz für die Doppelkante
	return [["angriff", Rect2(x, y, b, 14.0)], ["verteidigung", Rect2(x + b + 4.0, y, b, 14.0)]]


## Umschalter Spieler / Phantome oben neben dem Titel: [ansicht, Rechteck].
## Platz für die Doppelkante darüber; beginnt hinter dem Titel in der Holo-Schrift.
func _rang_ansicht_rects() -> Array:
	var b := 46.0
	Stil.holo = true
	var x := roundf(TAFEL.position.x + 12.0 + Stil.breite(tr("RANGLISTE"), Stil.GROSS) + 10.0)
	Stil.holo = false
	var y := TAFEL.position.y + 12.0
	return [["spieler", Rect2(x, y, b, 12.0)], ["phantome", Rect2(x + b + 2.0, y, b, 12.0)]]


## Klick auf einen Reiter: true, wenn der Klick verbraucht ist.
func _rang_klick(p: Vector2) -> bool:
	if _seite != "phantom":
		return false
	for r: Array in _rang_ansicht_rects():
		if (r[1] as Rect2).has_point(p):
			if _rang_ansicht != str(r[0]):
				_rang_ansicht = str(r[0])
				Ton.spiele(_welt, "reiter", 0.0, 0.0, "ui-klick")
			return true
	for r: Array in _rang_reiter_rects():
		if (r[1] as Rect2).has_point(p):
			if _rang_reiter != str(r[0]):
				_rang_reiter = str(r[0])
				Ton.spiele(_welt, "reiter", 0.0, 0.0, "ui-klick")
			return true
	# Klick auf eine Zeile öffnet die Spielerkarte; Klick auf die eigene Bilanz die eigene
	for t: Array in _rang_treffer:
		if (t[0] as Rect2).has_point(p):
			_karte_profil = str(t[1])
			Ton.spiele(_welt, "rangliste_zeile", 0.0, 0.0, "ui-klick")
			return true
	if _bilanz_rect.has_point(p) and Profil.id() != "":
		_karte_profil = Profil.id()
		Ton.spiele(_welt, "rangliste_zeile", 0.0, 0.0, "ui-klick")
		return true
	return false


func _male_rangliste(ci: Control) -> void:
	_rang_treffer = []
	# Holo-Tafel statt Metallplatte; Reiter mit Doppelkante, Spaltenköpfe als Holo-Felder, Zeilen ohne
	# Kästen mit feiner Trennlinie, eigene Zeile „DU“ als Holo-Feld. Spaltenfarben wie bisher (Gold Punkte, Kupfer Elo).
	ci.draw_colored_polygon(Stil.holo_umriss(TAFEL, 12.0), Color(0.04, 0.02, 0.1, 0.7))
	Stil.holo_tafel(ci, TAFEL, UiBewegung.auf(_echt - _seite_seit), _echt, false)
	var x := TAFEL.position.x + 12.0
	var rechts := TAFEL.end.x - 12.0
	var y := TAFEL.position.y + 16.0
	Stil.holo = true
	Stil.schreibe(ci, Vector2(x, y), tr("RANGLISTE"), Stil.GROSS, Color.WHITE)
	Stil.holo = false
	# Stand als Holo-Pille: grüner Punkt pulsiert, solange online
	var stand: String = {"laedt": tr("lädt …"), "online": "online", "offline": "offline", "unbekannt": "…"}.get(Online.zustand, "")
	if Online.zustand == "online" and not Online.bereit():
		stand = tr("noch leer")
	var gruen := Online.zustand == "online"
	var sf: Color = Color("8fe39a") if gruen else Color(Stil.HOLO_TEXT, 0.6)
	var pw := ceilf(Stil.breite(stand, Stil.KLEIN) + 20.0)
	var pille := Rect2(rechts - pw, y - 6.0, pw, 12.0)
	Stil.holo_feld(ci, pille, false, sf if gruen else Stil.HOLO, Color(sf, 0.8))
	ci.draw_circle(pille.position + Vector2(8.0, 6.0), 2.0, Color(sf, 0.55 + 0.45 * absf(sin(_zeit * 3.0))) if gruen else Color(sf, 0.7))
	Stil.schreibe(ci, pille.position + Vector2(13.0, 6.0), stand, Stil.KLEIN, sf)
	# Umschalter Spieler / Phantome
	for r: Array in _rang_ansicht_rects():
		var rr: Rect2 = r[1]
		var an := str(r[0]) == _rang_ansicht
		_rang_holo_reiter(ci, rr, an, rr.has_point(_maus), LICHT)
		Stil.schreibe_mittig(ci, rr.get_center(), tr("SPIELER") if str(r[0]) == "spieler" else tr("PHANTOME"), Stil.KLEIN, Color.WHITE if an else Color(Stil.HOLO_TEXT, 0.6))
	# Reiter
	for r: Array in _rang_reiter_rects():
		var art := str(r[0])
		var rr: Rect2 = r[1]
		var farbe: Color = KUPFER_HELL if art == "angriff" else LICHT
		var an := art == _rang_reiter
		_rang_holo_reiter(ci, rr, an, rr.has_point(_maus), farbe)
		var titel := tr("BESTE ANGRIFFE") if art == "angriff" else tr("VERTEIDIGUNG")
		Stil.symbol(ci, "panzer" if art == "angriff" else "wall", Vector2(rr.position.x + 10.0, rr.get_center().y), 1.0, farbe if an else Color(farbe, 0.6))
		Stil.schreibe(ci, Vector2(rr.position.x + 18.0, rr.get_center().y), titel, Stil.KLEIN, farbe if an else Color(Stil.HOLO_TEXT, 0.6))
	y = TAFEL.position.y + 56.0
	var farbe_art: Color = KUPFER_HELL if _rang_reiter == "angriff" else LICHT
	# Spaltenköpfe als Holo-Felder
	var sp := _rang_spalten(x, rechts)
	var wert_kopf := "LÄUFE" if _rang_ansicht == "spieler" else ("BESTER" if _rang_reiter == "angriff" else "GEHALTEN")   # sprache: fest (Kennung für _KOPF_HINWEISE, übersetzt beim Zeichnen)
	var koepfe := [["#", sp["rang"]], ["NAME", sp["name"]], [wert_kopf, sp["wert"]], ["ELO", sp["elo"]]]   # sprache: fest (Kennung)
	if sp.has("duelle"):
		koepfe.insert(3, ["DUELLE", sp["duelle"]])   # sprache: fest (Kennung)
	for k: Array in koepfe:
		var kr := Rect2((k[1] as Vector2).x, y - 5.0, (k[1] as Vector2).y, 10.0)
		Stil.holo_feld(ci, kr, kr.has_point(_maus))
		Stil.schreibe_mittig(ci, kr.get_center(), tr(str(k[0])), Stil.KLEIN, Color(Stil.HOLO_TEXT, 0.75))
	var kopf_hinweis := ""
	var kopf_rect := Rect2()
	for k: Array in koepfe:
		var kr2 := Rect2((k[1] as Vector2).x, y - 5.0, (k[1] as Vector2).y, 10.0)
		if kr2.has_point(_maus):
			kopf_hinweis = tr(str(_KOPF_HINWEISE.get(str(k[0]), "")))
			kopf_rect = kr2
	y += 9.0
	var alle := _ranglisten_zeilen(_rang_reiter)
	var mein := Profil.id()
	var mein_platz := -1
	for i in alle.size():
		if mein != "" and str(alle[i][3]) == mein:
			mein_platz = i
			break
	if alle.is_empty():
		Stil.schreibe(ci, Vector2(x + 8.0, y + 7.0), tr("noch niemand – sei der Erste"), Stil.KLEIN, Color(Stil.HOLO_TEXT, 0.6))
		ci.draw_rect(Rect2(x, y + RANG_ZEILE - 2.0, rechts - x, 1.0), Color(Stil.HOLO_HELL, 0.14))
	for i in mini(alle.size(), RANG_ZAHL):
		_rang_zeile(ci, y + i * RANG_ZEILE, sp, i, alle[i], i == mein_platz, farbe_art)
		var zr := Rect2(x, y + i * RANG_ZEILE, rechts - x, RANG_ZEILE - 2.0)
		var vz := Vector2((sp["name"] as Vector2).x + (sp["name"] as Vector2).y - 36.0, zr.get_center().y)   # Rang-1-Verzierung am Ende der Namensspalte
		var vb := RangVerzierung.male_klein(ci, vz.x, vz.y, str(alle[i][3]), _echt)
		if vb > 0.0 and Rect2(vz.x, vz.y - 4.0, vb, 8.0).has_point(_maus):
			kopf_hinweis = RangVerzierung.tipp(zr, _maus, str(alle[i][3]))
			kopf_rect = zr
		_rang_klickbar(ci, zr, str(alle[i][3]))
		if _vorlaeufig_n(alle[i]) >= 0 and zr.has_point(_maus) and _karte_profil == "":
			kopf_hinweis = tr("vorläufig – %d von %d Läufen") % [_vorlaeufig_n(alle[i]), Online.LISTE_AB]
			kopf_rect = zr
	# eigener Platz, fest unten
	var unten := TAFEL.end.y - 12.0 - (RANG_ZEILE - 2.0)
	ci.draw_rect(Rect2(x, unten - 5.0, rechts - x, 1.0), Color(farbe_art, 0.3))
	var du_r := Rect2(x, unten, rechts - x, RANG_ZEILE - 2.0)
	if mein_platz >= 0:
		_rang_zeile(ci, unten, sp, mein_platz, alle[mein_platz], true, farbe_art)   # eigene Zeile zeichnet ihr Holo-Feld selbst
		_rang_klickbar(ci, du_r, mein)
	else:
		Stil.holo_feld(ci, du_r, false, Stil.HOLO, Color(LICHT, 0.8))   # eigene Zeile als Holo-Feld
		_rang_klickbar(ci, du_r, mein)
		Stil.schreibe(ci, Vector2(x + 7.0, du_r.get_center().y), tr("DU"), Stil.NORMAL, LICHT)
		Stil.schreibe(ci, Vector2(x + 26.0, du_r.get_center().y), _rang_du_text(), Stil.KLEIN, Color(Stil.HOLO_TEXT, 0.6))
	if kopf_hinweis != "":
		# kleine Erklärung beim Darüberfahren – 01.12. (Block B1): als Holo-Feld
		var tb := minf(Stil.breite(kopf_hinweis, Stil.KLEIN) + 12.0, TAFEL.size.x - 24.0)
		var tr := Rect2(clampf(kopf_rect.get_center().x - tb / 2.0, TAFEL.position.x + 8.0, TAFEL.end.x - tb - 8.0), kopf_rect.end.y + 3.0, tb, 14.0)
		ci.draw_colored_polygon(Stil.holo_umriss(tr, 4.0), Color(0.04, 0.02, 0.1, 0.95))
		Stil.holo_feld(ci, tr, false, Stil.HOLO, Color(LICHT, 0.8))
		Stil.schreibe_mittig(ci, tr.get_center(), kopf_hinweis, Stil.KLEIN, Stil.HOLO_TEXT)


## Reiter der Rangliste – Holo-Feld, gewählt mit Doppelkante in der Akzentfarbe und Linie unten.
func _rang_holo_reiter(ci: Control, r: Rect2, an: bool, drueber: bool, farbe: Color) -> void:
	Stil.holo_feld(ci, r, an or drueber, Stil.HOLO, Color(farbe, 0.8) if an else Color(0, 0, 0, 0))
	if an:
		Stil.holo_doppelkante(ci, r, farbe)
		ci.draw_rect(Rect2(r.position.x + 4.0, r.end.y - 2.0, r.size.x - 8.0, 1.0), farbe)


## Zeile der Rangliste klickbar machen (Spielerkarte); Hover hebt sie hervor. Eingebaute Pool-Phantome haben keine Karte.
func _rang_klickbar(ci: Control, r: Rect2, profil: String) -> void:
	if profil == "" or profil == "pool":
		return
	_rang_treffer.append([r, profil])
	if r.has_point(_maus) and _karte_profil == "":
		var k := Stil.holo_umriss(r, 3.0)   # Holo-Kontur statt Rechteck
		k.append(k[0])
		ci.draw_polyline(k, Color(Stil.HOLO_TEXT, 0.8), 1.0)


const _KOPF_HINWEISE := {   # Werte werden beim Zeichnen übersetzt
	"#": "Platz nach Elo",   # sprache: fest
	"NAME": "Wer dahintersteckt (bei Phantomen mit Anführer)",   # sprache: fest
	"LÄUFE": "Gespielte Phantom-Läufe – bis 5 ist der Platz vorläufig",   # sprache: fest
	"BESTER": "Beste Wertung dieses Angriffs",   # sprache: fest
	"GEHALTEN": "So oft hat die Verteidigung gehalten",   # sprache: fest
	"DUELLE": "Duelle gegen echte Spieler – ab 5 in der Liste",   # sprache: fest
	"ELO": "Stärke: gegen Stärkere gewinnen bringt mehr",   # sprache: fest
}


## Spalten: Name -> Vector2(x, breite).
func _rang_spalten(x: float, rechts: float) -> Dictionary:
	var elo_b := 34.0 if _rang_ansicht == "spieler" else 30.0   # Platz für das „?“ vorläufiger Elo
	var wert_b := 42.0
	var rang_b := 16.0
	var elo_x := rechts - elo_b
	var aus := {"rang": Vector2(x, rang_b), "elo": Vector2(elo_x, elo_b)}
	var vor_elo := elo_x
	if _rang_ansicht == "phantome" and Online.bereit():
		var duell_b := 28.0   # Zahl der Duelle
		vor_elo = elo_x - 3.0 - duell_b
		aus["duelle"] = Vector2(vor_elo, duell_b)
	var wert_x := vor_elo - 3.0 - wert_b
	var name_x := x + rang_b + 3.0
	aus["name"] = Vector2(name_x, wert_x - 3.0 - name_x)
	aus["wert"] = Vector2(wert_x, wert_b)
	return aus


## Eine Zeile: Platzziffer, Name (+ Anführer), Wert (Gold) und Elo (Kupfer).
## ohne dunkle Kästen – feine Trennlinie darunter, die eigene Zeile als Holo-Feld.
func _rang_zeile(ci: Control, y: float, sp: Dictionary, i: int, z: Array, eigen: bool, farbe: Color) -> void:
	var h := RANG_ZEILE - 2.0
	var m := y + h * 0.5
	var vorl := _vorlaeufig_n(z)   # vorläufige Zeilen gedämpft, ohne Medaille
	var medaille: Color = [Stil.GOLD, SILBER, Stil.KUPFER][i] if i < 3 and vorl < 0 else Color(Stil.HOLO_TEXT, 0.6)
	var rs: Vector2 = sp["rang"]
	var es0: Vector2 = sp["elo"]
	if eigen:
		Stil.holo_feld(ci, Rect2(rs.x, y, es0.x + es0.y - rs.x, h), false, Stil.HOLO, Color(LICHT, 0.8))
	else:
		ci.draw_rect(Rect2(rs.x, y + h + 0.5, es0.x + es0.y - rs.x, 1.0), Color(Stil.HOLO_HELL, 0.14))
	# Platz: große Ziffer, die ersten drei in Medaillenfarbe
	Stil.schreibe_mittig(ci, Vector2(rs.x + rs.y * 0.5, m), "%d" % (i + 1), Stil.GROSS if i < 9 else Stil.NORMAL, medaille)
	# Name
	var ns: Vector2 = sp["name"]
	var nr := Rect2(ns.x, y, ns.y, h)
	var name := str(z[0])
	var name_farbe: Color = Color.WHITE if eigen else (Color(Stil.HOLO_TEXT, 0.6) if vorl >= 0 else LICHT)
	var nw := Stil.schreibe(ci, Vector2(nr.position.x + 5.0, m), name, Stil.NORMAL, name_farbe)
	var zusatz := ""
	if eigen:
		zusatz = tr("du")
	if str(z[4]) != "":
		zusatz = (zusatz + " · " if zusatz != "" else "") + str(z[4])
	var versuche: Array = [zusatz]
	if eigen and vorl >= 0:   # die eigene Zeile nennt den Stand – so ausführlich, wie Platz ist
		versuche = [zusatz + " · " + Online.vorlaeufig_text(vorl), Online.vorlaeufig_text(vorl), "%d/%d" % [vorl, Online.LISTE_AB]]
	var platz := nr.end.x - (nr.position.x + 5.0 + nw + 4.0) - 4.0
	for t: String in versuche:
		if t != "" and Stil.breite(t, Stil.KLEIN) <= platz:
			Stil.schreibe(ci, Vector2(nr.position.x + 5.0 + nw + 4.0, m), t, Stil.KLEIN, LICHT if eigen else Color(Stil.HOLO_TEXT, 0.6))
			break
	# Wert (Gold) – führende Nullen gedimmt wie auf einer Anzeigetafel
	var ws: Vector2 = sp["wert"]
	var wr := Rect2(ws.x, y, ws.y, h)
	_rang_ziffern(ci, wr, str(z[1]), Color(Stil.GOLD, 0.5) if vorl >= 0 else Stil.GOLD, 5)
	# Duelle (Silber)
	if sp.has("duelle") and z.size() > 5:
		var ds: Vector2 = sp["duelle"]
		var dr := Rect2(ds.x, y, ds.y, h)
		_rang_ziffern(ci, dr, str(z[5]), SILBER, 3)
	# Elo (Kupfer)
	var es: Vector2 = sp["elo"]
	var er := Rect2(es.x, y, es.y, h)
	_rang_ziffern(ci, er, str(z[2]), Color(KUPFER_HELL, 0.55) if vorl >= 0 else KUPFER_HELL, 4)


## Läufe einer vorläufigen Spielerzeile (z[5]), -1 = fester Rang oder Phantom-Zeile.
func _vorlaeufig_n(z: Array) -> int:
	return int(z[5]) if _rang_ansicht == "spieler" and z.size() > 5 else -1


## Ziffern rechtsbündig ins Feld; reine Zahlen bekommen gedimmte führende Nullen bis `stellen`.
func _rang_ziffern(ci: Control, r: Rect2, text: String, farbe: Color, stellen: int) -> void:
	var m := r.get_center().y
	var ende := r.end.x - 4.0
	if text.is_valid_int() and text.length() < stellen:
		var null_teil := "0".repeat(stellen - text.length())
		var tw := Stil.breite(text, Stil.NORMAL)
		var nw := Stil.breite(null_teil, Stil.NORMAL)
		Stil.schreibe(ci, Vector2(ende - tw - nw, m), null_teil, Stil.NORMAL, Color(farbe, 0.22))
		Stil.schreibe(ci, Vector2(ende - tw, m), text, Stil.NORMAL, farbe)
		return
	Stil.schreibe(ci, Vector2(ende - Stil.breite(text, Stil.NORMAL), m), text, Stil.NORMAL, farbe)


## [Name, Wert, Elo-Text, Profil-ID, Anführer] für die ganze Liste einer Art (Elo-Reihenfolge wie bisher).
func _ranglisten_zeilen(art: String) -> Array:
	var aus: Array = []
	if Online.bereit() and _rang_ansicht == "spieler":
		# Spieler-Elo ab dem ersten Lauf; bis Online.LISTE_AB Läufe vorläufig („?“, z[5] = Läufe)
		for e: Dictionary in (Online.spieler_listen[art] as Array):
			var n := int(e.get("spiele", 0))
			if n < 1:
				continue
			var vorl := Online.vorlaeufig(n)
			aus.append([str(e.get("spieler", "?")).left(12), "%d" % n, "%d%s" % [roundi(float(e.get("elo", 1000))), "?" if vorl else ""], str(e.get("profil", "")), "", n if vorl else -1])
		return aus
	if Online.bereit():
		for e: Dictionary in (Online.listen[art] as Array):
			if int(e.get("spiele", 0)) < Online.LISTE_AB:
				continue   # Phantome erst ab LISTE_AB Duellen
			var wert := ""
			if art == "angriff":
				wert = "%d" % int(e.get("wertung", 0))
			else:
				var sp := int(e.get("spiele", 0))
				wert = "%d/%d" % [int(e.get("siege", 0)), sp] if sp > 0 else tr("neu")
			var af := ""
			if art == "verteidigung":
				af = tr(Anfuehrer.name(Anfuehrer.gueltig(str(e.get("anfuehrer", "brakk")) if e.get("anfuehrer") != null else "brakk")))
			aus.append([str(e.get("spieler", "?")).left(12), wert, "%d" % roundi(float(e.get("elo", 1000))), str(e.get("profil", "")), af, "%d" % int(e.get("spiele", 0))])
		return aus
	var funde := Phantom.liste(art, true)
	funde.sort_custom(func(a, b): return int(a["wert"]) > int(b["wert"]))
	for f: Dictionary in funde:
		aus.append([str(f.get("spieler", "?")).left(12), "%d" % int(f["wert"]) if art == "angriff" else "–", "–", "", ""])
	return aus


## Text in der „DU“-Zeile, wenn man (noch) nicht in der Liste steht – mit dem Weg dorthin.
func _rang_du_text() -> String:
	var mein := Profil.id()
	var spieler := _rang_ansicht == "spieler"
	if Online.bereit() and mein != "":
		var beste := -1
		for e: Dictionary in ((Online.spieler_listen if spieler else Online.listen)[_rang_reiter] as Array):
			if str(e.get("profil", "")) == mein:
				beste = maxi(beste, int(e.get("spiele", 0)))
		if not spieler and beste >= 0 and beste < Online.LISTE_AB:   # Spieler stehen sofort in der Liste
			var rest := Online.LISTE_AB - beste
			return tr_n("dein Phantom ist neu – noch %d Duell bis zur Liste", "dein Phantom ist neu – noch %d Duelle bis zur Liste", rest) % rest
	if spieler:
		return tr("noch kein Lauf als Angreifer") if _rang_reiter == "angriff" else tr("noch kein Lauf als Verteidiger")
	return tr("noch kein Angriff in der Liste") if _rang_reiter == "angriff" else tr("noch keine Verteidigung in der Liste")


func _naechste_grafik() -> void:
	var folge := {"klassisch": "neu", "neu": "hd", "hd": "klassisch"}
	Werte.setze_grafik(str(folge.get(Werte.grafik, "hd")))
	Werte.speichere_einstellungen()
	_baue()


func _vollbild() -> void:
	Werte.setze_vollbild(not Werte.vollbild)
	Werte.speichere_einstellungen()
	_baue()


## Brakk-HUD Konsole ↔ an den Händen.
func _brakk_hud() -> void:
	BrakkHolo.hud_wechseln()
	_baue()


static func _prozent_text(p: int) -> String:
	return Sprache.t("aus") if p <= 0 else Sprache.t("%d %%") % p


## Lautstärke in 10er-Schritten; über 100 % geht es wieder bei 0 los (nur mit Klick, mit ← → bleibt es am Rand).
func _naechste_musik(d: int, umlauf: bool = true) -> void:
	Werte.musik = _schritt_prozent(Werte.musik, d, umlauf)
	Werte.speichere_einstellungen()
	Musik.lautstaerke(_welt.get_tree())
	_baue()


static func _schritt_prozent(p: int, d: int, umlauf: bool) -> int:
	var n := p + d
	if umlauf and n > 100:
		return 0
	if umlauf and n < 0:
		return 100
	return clampi(n, 0, 100)


func _naechste_toene(d: int, umlauf: bool = true) -> void:
	Werte.toene = _schritt_prozent(Werte.toene, d, umlauf)
	Werte.speichere_einstellungen()
	_baue()


# ------------------------------------------------------------------ Eingabe

var maus_test := Vector2.INF   # Bildskripte setzen hier eine Mausposition (UI-Raster), ohne den echten Zeiger zu bewegen

func _process(delta: float) -> void:
	_zeit += delta
	if _web_gemeldet >= 0:   # das zweite Bild steht – die Web-Ladeseite blendet aus (web/shell.html)
		_web_gemeldet += 1
		if _web_gemeldet >= 2:
			_web_gemeldet = -1
			if OS.has_feature("web"):
				JavaScriptBridge.eval("window.tdGestartet && window.tdGestartet()", true)
	_maus =_welt.get_local_mouse_position() if maus_test.x == INF else maus_test
	if Online.geaendert != _online_stand:
		_online_stand = Online.geaendert
		if _seite == "phantom" and Online.zustand == "online" and _rang_zustand == "laedt":
			Ton.spiele(self, "rangliste_zeile", -6.0)   # die Zeilen der Rangliste sind da
		_rang_zustand = Online.zustand
		if not _laedt:
			_baue()
	if _tippt() and _seite == "profil" and not _code_modus:
		_eintraege[0][0] = tr("Name: %s") % _name_text()
	# Übersicht oder Hangar offen: das Menü wartet unsichtbar
	_welt.visible = not is_instance_valid(_hangar) and not (spiel != null and spiel.get("_lexikon") != null and spiel._lexikon.visible)
	SichererRand.einpassen(_welt, Stil.UI_SKALA)   # iPhone – sichere Ränder (am PC unverändert)
	_grund.visible = _welt.visible and SichererRand.faktor() < 1.0
	_buehne_weiter(delta)


## Bühne – so groß wie das Fenster (Handy/Tablet: halb), Abend oder Nacht, Hauptmenü oder Unterseite. Sie ruht,
## solange Titelbild, Fortsetzen-Bild, Hangar oder Übersicht davor liegen. Das Spiel dahinter zeichnet dann kein 3D.
const BEWEGT_SEK := 1.6      # so lange nach einem Seitenwechsel läuft alles mit voller Bildrate (Tafel, Kamera, Brakks Arm)
var _ruhe_takt := 0.0
var _buehne_zeit := 0.0
var _eingabe_seit := -10.0

func _buehne_weiter(delta: float) -> void:
	delta /= maxf(Engine.time_scale, 0.01)   # Echtzeit
	if _titel:
		delta = minf(delta, 0.05)   # ein langes Bild (Laden, Shader) überspringt im Titelablauf nichts
	_echt += delta
	var an := _welt.visible and _auto == 0 and not _alt   # auch im Titelbild (dort weich)
	_buehne_bild.visible = _welt.visible and not _alt
	_holo.visible = _buehne_bild.visible
	SichererRand.einpassen(_holo, Stil.UI_SKALA)
	_ui_anordnen()
	# In Ruhe genügen der langsamen Bühne und der Oberfläche 30 Bilder/s; beim Seitenwechsel, beim Überfahren
	# und nach jeder Eingabe läuft alles mit voller Bildrate.
	_ruhe_takt -= delta
	_buehne_zeit += delta
	var bewegt := _echt - _seite_seit < BEWEGT_SEK or _echt - _zu_seit < BEWEGT_SEK or _echt - _eingabe_seit < 0.4
	bewegt = bewegt or (_titel and _titel_klick >= 0.0)   # die Abtastwelle mit voller Bildrate
	if bewegt or _ruhe_takt <= 0.0 or not an:
		_ruhe_takt = 1.0 / 30.0 if _ruhe_takt < -0.05 else _ruhe_takt + 1.0 / 30.0
		if bewegt:
			_ruhe_takt = 0.0
		_holo_bild.queue_redraw()
		_welt_bild.queue_redraw()
		if _ui_bild.visible:
			_ui_vp.render_target_update_mode = SubViewport.UPDATE_ONCE   # Oberfläche nur mit dem Takt der Zeichnungen
		_buehne_vp.render_target_update_mode = SubViewport.UPDATE_ONCE if an else SubViewport.UPDATE_DISABLED
		if _weich_a != null:
			_weich_a.render_target_update_mode = _buehne_vp.render_target_update_mode
			_weich_b.render_target_update_mode = _buehne_vp.render_target_update_mode
		if an:
			_buehne._weiter(_buehne_zeit)
		_buehne_zeit = 0.0
	_buehne.set_process(false)
	get_viewport().disable_3d = _welt.visible and not get_viewport().get_meta("hd_vorwaermen", false)   # 11.12.: HD-Ansicht wärmt Shader vor
	var soll := Vector2i((Bildflaeche.groesse() * Bildflaeche.bildschirm_faktor() * (0.5 if _buehne.einfach else 1.0)).round())   # sichtbare Fläche in Bildschirmpixeln (ohne Balken)
	if soll.x > 0 and soll.y > 0 and _buehne_vp.size != soll:
		_buehne_vp.size = soll
		_buehne.post.set_shader_parameter("scharf", 2.0 if _buehne.einfach else 0.0)   # Handy: halbe Auflösung scharf hochziehen
	if _weich_a != null and _weich_a.size != (soll / 4).maxi(1):
		_weich_a.size = (soll / 4).maxi(1)
		_weich_b.size = (soll / 16).maxi(1)
	_buehne.nacht_ziel = 1.0 if _seite == "phantom" else 0.0
	_buehne.unter_ziel = 0.0 if _seite == "haupt" else 1.0
	_buehne.projektion = _projektion and _holo_stil   # „Klippe 2“ (mit Platte: Vollbild weich wie bisher)
	_buehne.breit = _seite in BREITE_SEITEN
	# Inhalt blendet ein (nur Alpha): Unterseiten erst, wenn das Hologramm entfaltet ist; das Hauptmenü, während die
	# Tafel in den Strahl zurückfällt
	var t := _echt - _seite_seit
	var ab := UiBewegung.UEBERBLENDUNG * 0.5
	var dauer := UiBewegung.EINBLENDEN
	if _holo_stil:
		if _seite == "anfuehrer":
			ab = 0.0
		elif _seite != "haupt":
			ab = HOLO_ARM + HOLO_STRAHL + HOLO_BREITE + HOLO_HOEHE - 0.04
			dauer = 0.12
		elif _echt - _zu_seit < HOLO_ZU + 0.1:
			ab = HOLO_ZU * 0.5
	if _seite == "haupt" and _echt - _titel_ende < TITEL_LISTE:
		ab = 0.0   # nach dem Titelbild, während Brakks Arm unten ankommt
		dauer = TITEL_LISTE
	_welt.modulate.a = 1.0 if _titel or _auto > 0 or _alt else UiBewegung.weich((t - ab) / dauer)
	# Brakk: Arm hoch, solange eine Hologramm-Tafel offen ist (und während sie zurückfällt)
	_buehne.arm_ziel = 1.0 if _holo_stil and (_seite != "haupt" or _echt - _zu_seit < HOLO_ZU) else 0.0
	if _titel:
		_titel_schritt()   # Arm, Licht, Unschärfe und Welle des Titelbilds
	elif _deck != null:
		_titel_aus()   # Titel von außen beendet (Prüfskripte setzen _titel = false)
	for i in _eintraege.size():
		_zeile_t[i] = UiBewegung.naeher(float(_zeile_t.get(i, 0.0)), 1.0 if i == _wahl and _knopf_wahl < 0 else 0.0, delta, UiBewegung.ZEILE)


func _exit_tree() -> void:
	get_viewport().disable_3d = false   # das Spiel zeichnet wieder 3D


func _zeile(i: int) -> Rect2:
	if _seite == "anfuehrer":   # Kacheln statt Zeilen
		return _af_kachel(i) if i < _af_liste().size() else _af_zurueck_rect()
	if _alt:   # altes Startmenü: Liste links mit Kleinzeilen
		return Rect2(LISTE_X, ALT_Y + i * ALT_H, BREITE, ALT_H - 4.0)
	if _seite == "haupt":   # Hauptmenü rechts mittig
		if Touch.ohne_maus():   # Zeilen so hoch wie eine Fingerkuppe, lückenlos bis über das Emblem
			return Rect2(HAUPT_X, minf(HAUPT_Y, 334.0 - _eintraege.size() * HANDY_ZEILE) + i * HANDY_ZEILE, HAUPT_B, HANDY_ZEILE)
		return Rect2(HAUPT_X, HAUPT_Y + i * HAUPT_H, HAUPT_B, HAUPT_H - 4.0)
	return Rect2(_liste_x(), _liste_y() + i * _zeile_h(), BREITE, _zeile_h() - (0.0 if Touch.ohne_maus() else 2.0))


## Oberkante der ersten Zeile einer Unterseite – am Handy höher, damit die größeren Zeilen Platz haben.
func _liste_y() -> float:
	return HANDY_LISTE_Y if Touch.ohne_maus() and not _alt else LISTE_Y


## Zeilenhöhe der Unterseiten – lange Listen (Einstellungen) rücken enger zusammen, damit die Tafel ins Bild passt.
func _zeile_h() -> float:
	if Touch.ohne_maus() and not _alt:
		var platz := 94.0 if _seite == "profil" and not _erststart else 286.0   # im Profil liegt darunter das Porträt
		return minf(HANDY_ZEILE, floorf(platz / maxf(1.0, _eintraege.size())))
	return minf(ZEILE_H, floorf(266.0 / maxf(1.0, _eintraege.size())))


## Symbolknöpfe oben rechts (nur im Hauptmenü).
func _knopf_rect(i: int) -> Rect2:
	return Rect2(_rand.end.x - 12.0 - (KNOEPFE.size() - i) * 24.0, 10.0 + _rand.position.y, 20.0, 20.0)   # an der Ecke oben rechts


func _knopf(id: String) -> void:
	_klick()
	match id:
		"profil":
			_zeige("profil")
		"uebersicht":
			uebersicht_gewaehlt.emit()
		"einstellungen":
			_zeige("einstellungen")
		"beenden":
			_beenden()


## Esc / Rechtsklick – von der Anführerwahl zurück auf die Seite davor, sonst ins Hauptmenü.
func _zurueck() -> void:
	_zeige(_af_zurueck if _seite == "anfuehrer" else "haupt")


func _input(event: InputEvent) -> void:
	_eingabe_seit = _echt
	if _welt.visible and event is InputEventMouseButton and event.pressed and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT \
			and _vollbild_rect.size.x > 0.0 and _vollbild_rect.has_point(_vollbild_maus()) and not Werte.vollbild:
		Werte.setze_vollbild(true)   # Klick auf den Hinweis schaltet ins Vollbild
		_vollbild_rect = Rect2()
		get_viewport().set_input_as_handled()
		return
	if not _welt.visible or not (event is InputEventKey and event.pressed):
		return
	if _karte_profil != "":
		if not event.echo and (event as InputEventKey).keycode in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE, KEY_ESCAPE, KEY_BACKSPACE]:
			_karte_profil = ""   # Spielerkarte schließen
			Ton.spiele(self, "ui-fenster-zu")
		get_viewport().set_input_as_handled()
		return
	if _tafel != "":
		var kt: int = (event as InputEventKey).keycode
		if _tafel == "steuerung" and kt in [KEY_LEFT, KEY_RIGHT]:
			_steuer_reiter = posmod(_steuer_reiter + (1 if kt == KEY_RIGHT else -1), MenueTafeln.STEUER_REITER.size())
			_klick()
		elif not event.echo and kt in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE, KEY_ESCAPE, KEY_BACKSPACE]:
			_tafel_zu()   # Teaser-Tafel eines gesperrten Modus
		get_viewport().set_input_as_handled()
		return
	if _code_tafel:   # Code-Tafel – Tippen geht ins Eingabefeld, Enter löst ein, Esc schließt
		var kc: int = (event as InputEventKey).keycode
		if kc == KEY_ESCAPE and not event.echo:
			_code_tafel_zu()
		elif kc in [KEY_ENTER, KEY_KP_ENTER] and not event.echo:
			_loese_code()
		elif _tippt():
			return   # alles andere geht ins Eingabefeld
		get_viewport().set_input_as_handled()
		return
	if _auto > 0:
		if not event.echo:
			if (event as InputEventKey).keycode == KEY_ESCAPE:
				_auto_abbrechen()
			else:
				_auto_los()
		get_viewport().set_input_as_handled()
		return
	if _titel:
		if not event.echo:
			_klick()
			_titel_weiter()
			if not _titel:
				_frage_namen_beim_ersten_mal()
		get_viewport().set_input_as_handled()
		return
	var k: int = (event as InputEventKey).keycode
	if _tippt():
		if k in [KEY_ENTER, KEY_KP_ENTER]:
			if _code_modus:
				_loese_code()
			else:
				_bestaetige_namen()
			get_viewport().set_input_as_handled()
		elif k == KEY_ESCAPE:
			if _code_modus:
				_code_merken()
				_baue()
				get_viewport().set_input_as_handled()
				return
			if _erststart:
				_meldung = tr("Bitte gib zuerst einen Namen ein.")   # Pflicht beim ersten Start
				get_viewport().set_input_as_handled()
				return
			_eingabe.release_focus()
			_baue()
			get_viewport().set_input_as_handled()
		return   # alles andere geht ins Eingabefeld
	if _laedt:
		get_viewport().set_input_as_handled()
		return
	if false and k == KEY_F2 and not event.echo:   # Umschalter abgeschaltet (Klippe 2 ist die Ansicht)
		_klick()
		_stil_umschalten()   # neues ↔ altes Startmenü
		get_viewport().set_input_as_handled()
		return
	if false and k == KEY_F3 and not event.echo and not _alt:
		_klick()
		_buehne_umschalten()   # Bühne Ausblick → Klippe → Klippe 2
		get_viewport().set_input_as_handled()
		return
	match k:
		KEY_UP, KEY_W:
			_knopf_wahl = -1
			_wahl = posmod(_wahl - 1, _eintraege.size())
		KEY_DOWN, KEY_S:
			_knopf_wahl = -1
			_wahl = posmod(_wahl + 1, _eintraege.size())
		KEY_LEFT, KEY_RIGHT, KEY_A, KEY_D:
			if _seite == "haupt" and not _alt:
				# ← → führen zu den Symbolknöpfen oben rechts (und zurück in die Liste)
				var d := -1 if k in [KEY_LEFT, KEY_A] else 1
				_knopf_wahl = (KNOEPFE.size() - 1 if d < 0 else 0) if _knopf_wahl < 0 else _knopf_wahl + d
				if _knopf_wahl >= KNOEPFE.size():
					_knopf_wahl = -1
			else:
				var e: Array = _eintraege[_wahl]
				if e.size() > 4 and (e[4] as Callable).is_valid():
					(e[4] as Callable).call(-10 if k in [KEY_LEFT, KEY_A] else 10, false)
		KEY_ENTER, KEY_KP_ENTER, KEY_SPACE:
			if not event.echo:
				if _seite == "haupt" and _knopf_wahl >= 0:
					_knopf(str(KNOEPFE[_knopf_wahl][0]))
				else:
					_klick()
					(_eintraege[_wahl][1] as Callable).call()
		KEY_ESCAPE, KEY_BACKSPACE:
			if _seite != "haupt" and not event.echo and not _erststart:   # beim ersten Start kein Weg am Namen vorbei
				_zurueck()
		_:
			return
	get_viewport().set_input_as_handled()


## Klickgeräusch im Startmenü (17.11., Paul: mehr Rückmeldung beim Klicken).
func _klick() -> void:
	Ton.klick(self)


func _maus_eingabe(event: InputEvent) -> void:
	event = TafelKlick.beim_loslassen(event)
	if _karte_profil != "":
		# „Schließen“ oder ein Klick neben die Karte schließt sie
		if event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
			var pk := (event as InputEventMouseButton).position
			if KARTE_KNOPF.has_point(pk) or not KARTE_R.has_point(pk) or event.button_index == MOUSE_BUTTON_RIGHT:
				_karte_profil = ""
				Ton.spiele(self, "ui-fenster-zu")
		return
	if _tafel != "":
		# „Verstanden“ oder ein Klick neben die Tafel schließt sie
		if event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
			var p := (event as InputEventMouseButton).position
			if _tafel == "steuerung" and event.button_index == MOUSE_BUTTON_LEFT:
				for i in MenueTafeln.STEUER_REITER.size():
					if MenueTafeln.reiter_rect(i).has_point(p):
						_steuer_reiter = i
						_klick()
						return
			var eigene := _tafel in ["steuerung", "rang"]
			if (not eigene and TAFEL_KNOPF.has_point(p)) or not _tafel_flaeche().has_point(p) or event.button_index == MOUSE_BUTTON_RIGHT:
				_tafel_zu()
		return
	if _code_tafel:   # Code-Tafel – Feld, „Einlösen“, „Schließen“; Klick daneben oder Rechtsklick schließt
		if event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
			var pc := (event as InputEventMouseButton).position
			if event.button_index == MOUSE_BUTTON_RIGHT or not CODE_TAFEL.has_point(pc) or _code_knopf(true).has_point(pc):
				_code_tafel_zu()
			elif _code_knopf(false).has_point(pc):
				_klick()
				_loese_code()
			elif _code_feld().has_point(pc):
				_klick()
				_starte_code()
		return
	if _auto > 0:
		if event is InputEventMouseButton and event.pressed:
			_klick()
			if AUTO_KNOPF.has_point((event as InputEventMouseButton).position):
				_auto_abbrechen()
			else:
				_auto_los()
		return
	if _titel:
		if event is InputEventMouseButton and event.pressed:
			_klick()
			_titel_weiter()
			if not _titel:
				_frage_namen_beim_ersten_mal()
		return
	if _laedt:
		return
	if event is InputEventMouseMotion:
		for i in _eintraege.size():
			if _zeile(i).has_point(_maus):
				if _wahl != i or _knopf_wahl >= 0:
					Ton.drueber(self)
				_wahl = i
				_knopf_wahl = -1
		if _seite == "haupt" and not _alt:
			for i in KNOEPFE.size():
				if _knopf_rect(i).has_point(_maus):
					if _knopf_wahl != i:
						Ton.drueber(self)
					_knopf_wahl = i
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_LEFT and VERSION_RECT.has_point((event as InputEventMouseButton).position):
			_version_klick()   # 5× in 3 s öffnet die Code-Tafel
			return
		if event.button_index == MOUSE_BUTTON_LEFT and _rang_klick((event as InputEventMouseButton).position):
			return   # Reiter der Rangliste
		if event.button_index == MOUSE_BUTTON_LEFT and _seite == "profil" and not _profil_brakk and not _erststart and _karte_profil == "" \
				and _rang_pille_rect_fuer(Profil.stat("siege")).has_point((event as InputEventMouseButton).position):
			_tafel_auf("rang")   # Rangleiter
			return
		if event.button_index == MOUSE_BUTTON_LEFT and (_seite == "profil" or _seite == "avatar") and not _erststart and _portrait_feld().has_point((event as InputEventMouseButton).position):
			# wieder feste Bilder, ein Klick blättert weiter (Baukasten ruht, Code bleibt in profil.gd)
			var p := Profil.portrait()
			Profil.setze_portrait(0 if p >= Profil.AVATAR_CODE else p + 1)
			Ton.klick(_welt)
			return
		if false and event.button_index == MOUSE_BUTTON_LEFT and _seite == "haupt" and _tafel == "" and _karte_profil == "":   # Umschalter abgeschaltet
			var rs := _ansicht_rects()
			for i in rs.size():
				if (rs[i] as Rect2).has_point((event as InputEventMouseButton).position):
					_klick()
					_ansicht_setzen(str(ANSICHTEN[i][0]))   # Umschalter Alt · Ausblick · Klippe
					return
		if event.button_index == MOUSE_BUTTON_LEFT and _seite == "haupt" and not _alt:
			for i in KNOEPFE.size():
				if _knopf_rect(i).has_point((event as InputEventMouseButton).position):
					_knopf(str(KNOEPFE[i][0]))   # Symbolknöpfe oben rechts
					return
		if event.button_index == MOUSE_BUTTON_LEFT and _alt and _seite != "profil" and _seite != "anfuehrer" and _alt_profil_rect().has_point((event as InputEventMouseButton).position):
			_klick()
			_zeige("profil")   # altes Startmenü: Profil-Schild oben rechts
			return
		if event.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
			_klick()
		if event.button_index == MOUSE_BUTTON_LEFT and TC_ADRESSE != "" and _seite != "anfuehrer" and _tc_rect().has_point((event as InputEventMouseButton).position):
			_oeffne_tc()
			return
		if _tippt() and _code_modus and event.button_index == MOUSE_BUTTON_LEFT:
			_code_merken()   # Klick daneben behält den Code („Einlösen“ löst ihn dann ein)
		elif _tippt() and event.button_index == MOUSE_BUTTON_LEFT and not _zeile(0).has_point((event as InputEventMouseButton).position):
			_bestaetige_namen()   # Klick daneben übernimmt den Namen
			if not _tippt():
				return   # übernommen: der Klick ist damit verbraucht (sonst löst er auf der neuen Seite gleich etwas aus)
		if event.button_index == MOUSE_BUTTON_RIGHT and _erststart:
			return   # beim ersten Start führt kein Weg am Namen vorbei
		if event.button_index == MOUSE_BUTTON_RIGHT and _seite != "haupt":
			for i in _eintraege.size():
				var e: Array = _eintraege[i]
				if _zeile(i).has_point((event as InputEventMouseButton).position) and e.size() > 4 and _seite != "anfuehrer":
					(e[4] as Callable).call(-10, true)   # Rechtsklick auf eine Lautstärke: leiser
					return
			_zurueck()
		elif event.button_index == MOUSE_BUTTON_LEFT:
			for i in _eintraege.size():
				if _zeile(i).has_point((event as InputEventMouseButton).position):
					_wahl = i
					(_eintraege[i][1] as Callable).call()
					return


# ------------------------------------------------------------------ Zeichnen

func _male(ci: Control) -> void:
	_vollbild_rect = Rect2()   # nur, wo der Hinweis gerade gezeichnet wird, ist er anklickbar
	if _auto > 0:
		_male_auto(ci)
		return
	if _titel:
		_male_titel(ci)
		return
	if _alt:
		_male_alt(ci)   # altes Startmenü zum Vergleich
		return
	Stil.mindest = Stil.lesbar(0)   # am Handy größere Schrift; feste Tabellen (Rangliste, Profil) bleiben wie sie sind
	_male_seite(ci)
	Stil.mindest = 0


func _male_seite(ci: Control) -> void:
	# Hintergrund ist die Bühne (menue_buehne.gd) – hier nur die Oberfläche
	if _seite == "anfuehrer":   # eigene Seite – 26.11.: hängende Banner über der dunklen Szene
		_male_anfuehrer(ci)
		Stil.schreibe_mittig(ci, Vector2(320, 353 + _rand.end.y - 360.0), Werte.VERSION_NAME, Stil.KLEIN, Color(Stil.TEXT_BLASS, 0.7))
		_male_vollbild_hinweis(ci)
		if _code_tafel:
			_male_code_tafel(ci)
		return
	if _seite == "haupt":
		Marke.quer(ci, _quer_ort(), 1.0, _echt)   # Marke quer statt szene/logo.png, schwebt sacht
		for i in _eintraege.size():
			_male_hauptzeile(ci, i)
		_male_knoepfe(ci)
	else:
		_male_unterseite(ci)
	Stil.mindest = 0
	if _seite == "phantom":
		_male_rangliste(ci)
		_male_bilanz(ci)
	elif _seite == "herausforderung":
		_male_kartenbild(ci, _wahl_karte)
	elif _seite == "szenarien" and _wahl < Werte.SZENARIEN.size():
		_male_kartenbild(ci, Werte.SZENARIEN[_wahl])
	elif _seite == "profil" and not _erststart:
		if _profil_brakk:
			_male_profil_brakk(ci)
		else:
			_male_profil_tafel(ci)
		_male_portrait_wahl(ci)
	elif _seite == "avatar":
		_male_portrait_wahl(ci)   # Baukasten – Vorschau an derselben Stelle
	Stil.mindest = Stil.lesbar(0)
	if _seite != "profil" or _erststart:
		_male_info(ci)   # Infofeld unten links statt Kleinzeilen (im Profil liegen dort die Erfolge)
	elif _meldung != "":
		Stil.absatz(ci, Vector2(LISTE_X, _liste_y() + _eintraege.size() * _zeile_h() + 4.0), _meldung, BREITE, Stil.KLEIN, Stil.GOLD if _meldung_gold else Stil.WARN)
	_male_tc_emblem(ci)
	Stil.schreibe_mittig(ci, Vector2(320, 353 + _rand.end.y - 360.0), Werte.VERSION_NAME, Stil.KLEIN, Color(Stil.TEXT_BLASS, 0.7))   # welcher Stand läuft (Handy)
	_male_vollbild_hinweis(ci)
	Stil.mindest = 0
	if _tafel != "":
		_male_tafel(ci)
	if _karte_profil != "":
		_male_spielerkarte(ci)
	if _code_tafel:
		_male_code_tafel(ci)


## das alte Startmenü zum Vergleich – Kaserne als Bild, Liste links mit Kleinzeilen, kleines Logo,
## Profil-Schild oben rechts (Stand vor dem Umbau, siehe _vor_startmenue_2/). Inhalte und Aktionen sind dieselben.
func _male_alt(ci: Control) -> void:
	var hg := _bild("res://assets/neu/menue/kaserne.png")
	if hg != null:
		ci.draw_texture_rect(hg, Rect2(0, 0, 640, 360), false)
	else:
		ci.draw_rect(Rect2(0, 0, 640, 360), Color("10141c"))
	if _seite == "anfuehrer":
		_male_anfuehrer(ci)
		Stil.schreibe_mittig(ci, Vector2(320, 353 + _rand.end.y - 360.0), Werte.VERSION_NAME, Stil.KLEIN, Color(Stil.TEXT_BLASS, 0.7))
		return
	for k in 40:   # links abdunkeln, damit die Liste gut lesbar ist
		ci.draw_rect(Rect2(k * 8.0, 0, 8, 360), Color(0.03, 0.04, 0.06, 0.8 * (1.0 - k / 40.0)))
	var logo := _bild("res://assets/neu/menue/logo.png")
	if logo != null:
		ci.draw_texture_rect(logo, Rect2(Vector2(LISTE_X - 6.0, 26), Vector2(logo.get_size()) * (2.0 / 3.0)), false)
	if _seite != "haupt":
		Stil.schreibe(ci, Vector2(LISTE_X, 110), tr(str(SEITEN_TITEL.get(_seite, ""))), Stil.NORMAL, Stil.TEXT_BLASS)
	for i in _eintraege.size():
		var e: Array = _eintraege[i]
		var r := _zeile(i)
		var an := i == _wahl
		var farbe: Color = e[3]
		if an:
			Stil.platte(ci, r, 3.0, Color(LICHT, 0.12), LICHT)
			var m := Vector2(r.position.x - 6.0 - 1.5 * absf(sin(_zeit * 4.0)), r.get_center().y)
			ci.draw_colored_polygon(PackedVector2Array([m + Vector2(-5, -4), m + Vector2(0, 0), m + Vector2(-5, 4)]), LICHT)
			if farbe == Stil.TEXT_BLASS or farbe == Stil.TEXT:
				farbe = Color.WHITE
		if e[3] == GESPERRT:
			Stil.symbol(ci, "schloss", Vector2(r.end.x - 14.0, r.get_center().y), 1.0, GESPERRT.lightened(0.25 if an else 0.0))
		var unter := str(e[2]).split("\n")[0]
		Stil.schreibe(ci, Vector2(r.position.x + 8.0, r.position.y + (6.0 if unter != "" else 10.0)), tr(str(e[0])), Stil.NORMAL, farbe)
		if unter != "":
			Stil.schreibe(ci, Vector2(r.position.x + 8.0, r.position.y + 15.0), unter, Stil.KLEIN, Stil.TEXT_BLASS)
	if _meldung != "":
		Stil.absatz(ci, Vector2(LISTE_X, ALT_Y + _eintraege.size() * ALT_H + 4.0), _meldung, BREITE, Stil.KLEIN, LICHT if _laedt else (Stil.GOLD if _meldung_gold else Stil.WARN))
	if _seite == "phantom":
		_male_rangliste(ci)
		_male_bilanz(ci)
	elif _seite == "herausforderung":
		_male_kartenbild(ci, _wahl_karte)
	elif _seite == "szenarien" and _wahl < Werte.SZENARIEN.size():
		_male_kartenbild(ci, Werte.SZENARIEN[_wahl])
	elif _seite == "grafik" or (_seite == "profil" and _erststart):
		Stil.absatz(ci, Vector2(LISTE_X, ALT_Y - 2.0 + _eintraege.size() * ALT_H + 6.0), _seiten_hinweis(), BREITE, Stil.KLEIN, Stil.TEXT_BLASS)
	elif _seite == "profil":
		if _profil_brakk:
			_male_profil_brakk(ci)
		else:
			_male_profil_tafel(ci)
		_male_portrait_wahl(ci)
	if _seite != "profil":   # Profil-Schild oben rechts
		var r := _alt_profil_rect()
		var an := r.has_point(_maus)
		Stil.platte(ci, r, 3.0, Color(LICHT, 0.14) if an else Stil.METALL_DUNKEL, LICHT if an else Stil.RAHMEN)
		Stil.symbol(ci, "brakk", Vector2(r.position.x + 11.0, r.get_center().y), 1.0, LICHT)
		Stil.schreibe(ci, Vector2(r.position.x + 21.0, r.get_center().y), (Profil.name() if Profil.hat_namen() else tr("Gast")), Stil.NORMAL, Color.WHITE if an else Stil.TEXT)
	_male_tc_emblem(ci)
	Stil.schreibe_mittig(ci, Vector2(320, 353 + _rand.end.y - 360.0), Werte.VERSION_NAME, Stil.KLEIN, Color(Stil.TEXT_BLASS, 0.7))
	if _tafel != "":
		_male_tafel(ci)
	if _karte_profil != "":
		_male_spielerkarte(ci)


func _alt_profil_rect() -> Rect2:
	var w := Stil.breite((Profil.name() if Profil.hat_namen() else tr("Gast")), Stil.NORMAL) + 30.0
	return Rect2(640.0 - 12.0 - w, 10.0, w, 18.0)


## „Name: Wert“ bzw. „Name · Wert“ → [Name, Wert]; der Wert steht rechtsbündig in der Zeile.
static func _teile(text: String) -> PackedStringArray:
	var i := text.find(": ")
	if i > 0:
		return PackedStringArray([text.substr(0, i), text.substr(i + 2)])
	i = text.rfind(" · ")
	if i > 0:
		return PackedStringArray([text.substr(0, i), text.substr(i + 3)])
	return PackedStringArray([text, ""])


## Symbol vor einem Eintrag des Hauptmenüs (Platzhalter aus Stil.SYMBOLE, die echten Symbole kommen am 30.11.).
static func _symbol_fuer(text: String) -> String:
	for paar: Array in [["Fortsetzen", "play"], ["Spielen", "play"], ["Tutorial", "buch"], ["Phantom", "band"], ["Brakk", "brakk"],   # sprache: fest (Kennung)
			["Sandbox", "fabrik"], ["Herausforderungen", "turm"]]:   # sprache: fest (Kennung)
		if text.begins_with(str(paar[0])):
			return str(paar[1])
	return "raster"


## Hauptmenü: Symbol, Name, kurzer Wert rechtsbündig; die gewählte Zeile rückt ein und leuchtet.
func _male_hauptzeile(ci: Control, i: int) -> void:
	var e: Array = _eintraege[i]
	var r := _zeile(i)
	var t := UiBewegung.weich(float(_zeile_t.get(i, 0.0)))
	var x := r.position.x + 6.0 * t
	var cy := r.get_center().y
	var gesperrt: bool = e[3] == GESPERRT
	# Variante A: die Hauptliste ist selbst Hologramm – keine Balken, nur Leuchtschrift auf weichem Dunkel.
	_holo_grund(ci, Rect2(x - 4.0, r.position.y, r.size.x, r.size.y), 0.24, Color(0, 0, 0))
	if t > 0.01:
		var flackern := 0.92 + 0.08 * sin(_echt * 23.0 + float(i))
		_holo_grund(ci, Rect2(x - 4.0, r.position.y, r.size.x, r.size.y), 0.22 * t * flackern, HOLO)
		ci.draw_rect(Rect2(x - 4.0, r.end.y - 1.0, r.size.x * t, 1.0), Color(HOLO_TEXT, 0.85 * t))
		ci.draw_rect(Rect2(x - 4.0, r.end.y, r.size.x * t, 1.0), Color(HOLO_HELL, 0.25 * t))
		ci.draw_rect(Rect2(x - 4.0, r.position.y + 3.0, 2.0, r.size.y - 6.0), Color(HOLO_TEXT, t))
	var farbe: Color = e[3]
	if not gesperrt and farbe == Stil.TEXT:
		farbe = Color(HOLO_TEXT, 0.82).lerp(Color.WHITE, t)
	var teile := _teile(tr(str(e[0])))   # Kennungen („Phantom-Modus“) stehen deutsch in _eintraege
	# keine Symbole mehr vor den Hauptmenü-Zeilen (Paul); nur das Schloss bei gesperrten Einträgen bleibt.
	if gesperrt:
		Stil.symbol(ci, "schloss", Vector2(x + 9.0, cy), 1.0, GESPERRT)
	Stil.holo = true   # Menüeinträge in der Hologramm-Schrift
	Stil.schreibe(ci, Vector2(x + (22.0 if gesperrt else 8.0), cy), teile[0], Stil.GROSS, farbe)
	Stil.holo = false
	if teile[1] != "":
		Stil.schreibe(ci, Vector2(r.end.x - 8.0 - Stil.breite(teile[1], Stil.KLEIN), cy + 1.0), teile[1], Stil.KLEIN, Stil.TEXT_BLASS)
	if str(e[0]) == "Phantom-Modus" and not gesperrt and Online.bericht_text() != "":
		ci.draw_circle(Vector2(x + 16.0, r.position.y + 5.0), 2.5, KUPFER_HELL)   # Phantom-Bericht: Kupferpunkt


## weicher Hologramm-Grund einer Zeile – links kräftig, nach rechts auslaufend (statt Balken).
func _holo_grund(ci: CanvasItem, r: Rect2, a: float, farbe: Color) -> void:
	var c0 := Color(farbe, a)
	var c1 := Color(farbe, 0.0)
	ci.draw_polygon(PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]),
		PackedColorArray([c0, c1, c1, c0]))


## Unterseite: Tafel links mit Titel; Zeilen ohne Kleinzeile, Werte rechtsbündig.
const SEITEN_TITEL := {"spielen": "Spielen", "phantom": "Phantom-Modus", "einstellungen": "Einstellungen", "profil": "Dein Profil",   # sprache: fest (übersetzt beim Zeichnen)
	"grafik": "Grafik für dein Gerät", "herausforderung": "Herausforderungen", "sandbox": "Sandbox", "szenarien": "Szenarien",   # sprache: fest (übersetzt beim Zeichnen)
	"brakk": "Brakk-Modus", "rogue": "Befehl 24", "bossarena": "Boss-Arena (Beta-Test)", "avatar": "Dein Avatar"}   # sprache: fest (übersetzt beim Zeichnen)

## Rechteck der Hologramm-Tafel einer Unterseite (nach der Zahl der Einträge).
func _tafel_rect() -> Rect2:
	return Rect2(_liste_x() - 10.0, _liste_y() - 30.0, BREITE + 20.0, _eintraege.size() * _zeile_h() + 36.0)


## Inhalt der Unterseite; Rahmen und Grund zeichnet die Hologramm-Ebene darunter (_male_holo_ebene).
func _male_unterseite(ci: Control) -> void:
	var n := _eintraege.size()
	var titel := tr(str(SEITEN_TITEL.get(_seite, ""))).to_upper()
	if not _holo_stil:
		# Tafelstil „Platte“ (Stand vor dem Hologramm, zum Vergleich): dunkle Platte mit Tusche-Rahmen
		Stil.platte(ci, _tafel_rect(), 4.0, Color(Stil.METALL_DUNKEL, 0.92), TUSCHE)
		Stil.schreibe(ci, Vector2(LISTE_X, _liste_y() - 15.0), titel, Stil.GROSS, TUSCHE_HELL)
	else:
		# Überschrift als Leuchtzeile
		var lx := _liste_x()
		Stil.holo = true
		Stil.schreibe(ci, Vector2(lx, _liste_y() - 15.0), titel, Stil.GROSS, Color.WHITE)
		var tw := Stil.breite(titel, Stil.GROSS)
		Stil.holo = false
		ci.draw_rect(Rect2(lx, _liste_y() - 6.0, tw + 20.0, 1.0), Color(HOLO_TEXT, 0.9))
		ci.draw_rect(Rect2(lx, _liste_y() - 5.0, tw + 20.0, 2.0), Color(HOLO_HELL, 0.25))
	for i in n:
		var e: Array = _eintraege[i]
		var r := _zeile(i)
		var an := i == _wahl
		var t := UiBewegung.weich(float(_zeile_t.get(i, 0.0)))
		var gesperrt: bool = e[3] == GESPERRT
		if t > 0.01:   # wie die Hauptliste – lila Schein nach rechts auslaufend, Linie darunter
			_holo_grund(ci, r, 0.3 * t, HOLO)
			ci.draw_rect(Rect2(r.position.x, r.end.y - 1.0, r.size.x * t, 1.0), Color(HOLO_TEXT, 0.6 * t))
			ci.draw_rect(Rect2(r.position, Vector2(2.0, r.size.y)), Color(HOLO_TEXT, t))
		var farbe: Color = e[3]
		if farbe == Stil.TEXT and _holo_stil:
			farbe = HOLO_TEXT   # Hologramm: Cyan/Weiß
		elif farbe == Stil.TEXT_BLASS and _holo_stil:
			farbe = Color(HOLO_TEXT, 0.6)
		if an and not gesperrt and farbe != LICHT and farbe != KUPFER_HELL:
			farbe = Color.WHITE
		var x := r.position.x + (22.0 if str(e[0]) == "Hangar" else 8.0) + 3.0 * t   # unter „Befehl 24“ eingerückt
		var cy := r.get_center().y
		var rechts := r.end.x - 8.0
		var teile := _teile(tr(str(e[0])))   # Kennungen („Zurück“, „Hangar“) stehen deutsch in _eintraege
		Stil.holo = _holo_stil
		Stil.schreibe(ci, Vector2(x, cy), teile[0], Stil.NORMAL if str(e[0]) == "Zurück" else Stil.GROSS, farbe)
		Stil.holo = false
		if gesperrt:
			Stil.symbol(ci, "schloss", Vector2(rechts - 4.0, cy), 1.0, GESPERRT.lightened(0.25 if an else 0.0))
			rechts -= 14.0
		if teile[1] != "":
			Stil.schreibe(ci, Vector2(rechts - Stil.breite(teile[1], Stil.NORMAL), cy), teile[1], Stil.NORMAL, LICHT if an else Color(HOLO_TEXT, 0.65))


## Hologramm-Ebene (unter der Oberfläche): Brakks Handschuh leuchtet, ein lila Strahl wächst zur Tafel, die Tafel
## entfaltet sich (erst Breite, dann Höhe). Zurück: die Tafel fällt in den Strahl zurück, die Hand verglimmt.
func _male_holo_ebene(ci: Control) -> void:
	var glimmen := 0.0
	if _titel:
		_buehne.hand_leuchten = _titel_licht   # Titelbild
		return
	if _seite == "haupt" and _echt - _titel_ende < TITEL_LISTE + 0.1:
		Marke.quer(ci, _quer_ort(), 1.0, _echt)   # die Marke quer steht schon, während die Hauptliste einblendet
	if _auto > 0 or not _holo_stil:
		_buehne.hand_leuchten = 0.0
		return
	# Ursprung ist das Mini-Hologramm über Brakks Konsole; die große Tafel ist „was er sieht“, vergrößert.
	var hand := _buehne.holo_bildpunkt() * Vector2(640.0, 360.0)
	var t := _echt - _seite_seit
	if _seite != "haupt":
		# Konsole leuchtet lila auf, das Mini-Hologramm ploppt auf, dann wächst die Tafel aus ihm heraus
		glimmen = clampf((t - HOLO_ARM * 0.6) / 0.1, 0.0, 1.0)
		if _projektion and t < HAUPT_AUS:
			_male_haupt_weg(ci, 1.0 - t / HAUPT_AUS)
		if _seite != "anfuehrer":
			var r := _tafel_rect()
			var ts := t - HOLO_ARM - 0.1   # kurz nach dem Aufploppen
			var s := clampf(ts / HOLO_STRAHL, 0.0, 1.0)
			var w := UiBewegung.weich((ts - HOLO_STRAHL * 0.5) / (HOLO_BREITE + HOLO_HOEHE))
			var rr := _aus_hand(hand, r, w)
			_male_strahl(ci, hand, rr, s, 0.9 if w < 1.0 else 0.35)
			if w > 0.0:
				_male_holo(ci, rr, w)
				if w >= 1.0 and ts - HOLO_STRAHL * 0.5 - HOLO_BREITE - HOLO_HOEHE < 0.35:   # Abtastlinie läuft einmal von oben nach unten
					var sy := r.position.y + r.size.y * (ts - HOLO_STRAHL * 0.5 - HOLO_BREITE - HOLO_HOEHE) / 0.35
					ci.draw_rect(Rect2(r.position.x, sy - 1.0, r.size.x, 2.0), Color(HOLO_HELL, 0.35))
					ci.draw_rect(Rect2(r.position.x, sy - 8.0, r.size.x, 7.0), Color(HOLO_HELL, 0.08))
	else:
		var tz := _echt - _zu_seit
		if tz < HOLO_ZU:
			# zurück: die Tafel fällt ins Mini-Hologramm zurück, dann erlischt die Konsole
			var k := 1.0 - tz / HOLO_ZU
			glimmen = clampf(k * 1.5, 0.0, 1.0)
			var rr := _aus_hand(hand, _zu_rect, UiBewegung.weich(k))
			_male_holo(ci, rr, k)
			_male_strahl(ci, hand, rr, k, 0.6 * k)
	_buehne.hand_leuchten = glimmen


## Rechteck zwischen dem Mini-Hologramm (w = 0: winzig an der Hand) und der fertigen Tafel (w = 1).
static func _aus_hand(hand: Vector2, r: Rect2, w: float) -> Rect2:
	var klein := Rect2(hand - Vector2(6.0, 4.0), Vector2(12.0, 8.0))
	return Rect2(klein.position.lerp(r.position, w), klein.size.lerp(r.size, w))


## „Klippe 2“ – die Hauptliste blendet beim Öffnen einer Tafel aus und gleitet dabei leicht nach rechts.
func _male_haupt_weg(ci: Control, a: float) -> void:
	for z: Array in _haupt_weg:
		var r: Rect2 = z[1]
		var x := r.position.x + 12.0 * (1.0 - a)
		var cy := r.get_center().y
		var farbe: Color = z[2]
		var gesp := farbe == GESPERRT
		if gesp:
			Stil.symbol(ci, "schloss", Vector2(x + 9.0, cy), 1.0, Color(Stil.TEXT_BLASS, a))
		Stil.holo = true
		Stil.schreibe(ci, Vector2(x + (22.0 if gesp else 8.0), cy), _teile(tr(str(z[0])))[0], Stil.GROSS, Color(farbe, a))
		Stil.holo = false


## Rechteck beim Entfalten: Breite (bw) von der Mitte aus, Höhe (bh) von einer Linie aus.
static func _entfaltet(r: Rect2, bw: float, bh: float) -> Rect2:
	var m := r.get_center()
	var g := Vector2(maxf(2.0, r.size.x * bw), maxf(2.0, r.size.y * bh))
	return Rect2(m - g / 2.0, g)


## Strahl vom Mini-Hologramm zur Tafel. 30.11.: beim Aufbau ein schmaler lila Kegel; steht die Tafel, bleibt nur eine
## feine Linie, auf der kleine Lichtpunkte zur Tafel wandern (die Übertragung) – kein breiter rosa Kegel wie ein Sonnenstrahl.
func _male_strahl(ci: Control, hand: Vector2, r: Rect2, s: float, staerke: float) -> void:
	if s <= 0.02:
		return
	var ziel := _holo_knoten(r)
	var ende := hand.lerp(ziel, s)
	var n := (ende - hand).orthogonal().normalized()
	var aufbau := clampf((staerke - 0.35) / 0.55, 0.0, 1.0)   # 1 = Tafel entfaltet sich gerade, 0 = steht
	if aufbau > 0.0:
		var w := 1.0 + r.size.y * 0.22 * s
		ci.draw_colored_polygon(PackedVector2Array([hand + n * 0.5, ende + n * w, ende - n * w, hand - n * 0.5]), Color(HOLO, 0.10 * aufbau))
	ci.draw_line(hand, ende, Color(HOLO, 0.35 * staerke), 1.0)
	for k in 4:   # wandernde Lichtpunkte
		var f := fposmod(_echt * 0.55 + k * 0.25, 1.0)
		if f < s:
			var p := hand.lerp(ziel, f).round()
			ci.draw_rect(Rect2(p - Vector2(1, 0), Vector2(2, 1)), Color(HOLO_HELL, 0.7 * staerke * sin(f * PI)))


## Hologramm-Tafel. 30.11. überarbeitet (Vorbild: Sci-Fi-HUD-Rahmen): abgeschrägte Ecken oben links und unten rechts,
## durchscheinender Verlauf mit Abtastzeilen, Doppelkante oben mit hellem Reiter, Schraffur-Striche, ein Anschlussknoten
## links (dort kommt der Strahl an) und ab und zu ein kurzer Bildfehler.
func _male_holo(ci: Control, r: Rect2, alpha: float) -> void:
	Stil.holo_tafel(ci, r, alpha, _echt)   # Rahmen liegt jetzt in ui_stil.gd (auch für Tafeln im Spiel)


## Anschlussknoten links an der Tafel – hier endet der Strahl.
static func _holo_knoten(r: Rect2) -> Vector2:
	return Stil.holo_knoten(r)


## Symbolknöpfe oben rechts (Profil = Kopf, Übersicht = Buch, Einstellungen = Zahnrad, Beenden = Tür); beim
## Darüberfahren ein Tipp darunter.
var _tipp_knopf := -1               # Knopf, dessen Tooltip gerade aufblendet
var _tipp_seit := 0.0
const KNOPF_TIPP := {"profil": "Name, Statistik und Erfolge", "uebersicht": "Gegner, Truppen, Bauten, Regeln",   # sprache: fest (übersetzt beim Zeichnen)
	"einstellungen": "Vollbild, Ton, Steuerung, Sprache", "beenden": "Spiel schließen"}   # sprache: fest (übersetzt beim Zeichnen)

func _male_knoepfe(ci: Control) -> void:
	for i in KNOEPFE.size():
		var r := _knopf_rect(i)
		var an := i == _knopf_wahl
		# Variante A: Hologramm-Glyphen ohne Platte – weicher Lila-Schein, gewählt weiß mit Linie darunter.
		ci.draw_circle(r.get_center(), 11.0, Color(HOLO, 0.2 if an else 0.08))
		_glyphe(ci, str(KNOEPFE[i][0]), r.get_center(), Color.WHITE if an else Color(HOLO_TEXT, 0.85))
		if an:
			ci.draw_rect(Rect2(r.position.x + 3.0, r.end.y + 1.0, r.size.x - 6.0, 1.0), Color(HOLO_TEXT, 0.9))
	if _knopf_wahl >= 0:
		var id := str(KNOEPFE[_knopf_wahl][0])
		var name := tr(str(KNOEPFE[_knopf_wahl][2])) + (" · " + (Profil.name() if Profil.hat_namen() else tr("Gast")) if id == "profil" else "")
		var tipp := tr(str(KNOPF_TIPP[id]))
		# Tooltip als kleine Holo-Tafel (statt Pixel-Metall) – Name in Brakk Holo, Tipp in VT323, eine
		# feine Leitung vom Knopf zur Tafel; blendet in UiBewegung.AUF auf.
		if _knopf_wahl != _tipp_knopf:
			_tipp_knopf = _knopf_wahl
			_tipp_seit = _echt
		var auf := UiBewegung.auf(_echt - _tipp_seit)
		Stil.holo = true
		var nb := Stil.breite(name, Stil.NORMAL)
		Stil.holo = false
		var w := ceilf(maxf(nb, Stil.breite(tipp, Stil.KLEIN)) + 18.0)
		var k := _knopf_rect(_knopf_wahl)
		var tr_ := Rect2(roundf(minf(k.get_center().x - w / 2.0, 640.0 - 8.0 - w)), k.end.y + 7.0, w, 30.0)
		var kx := roundf(k.get_center().x)
		ci.draw_rect(Rect2(kx, k.end.y + 2.0, 1.0, tr_.position.y - k.end.y - 2.0), Color(Stil.HOLO_HELL, 0.8 * auf))   # Leitung
		ci.draw_rect(Rect2(kx - 1.0, k.end.y + 2.0, 3.0, 1.0), Color(Stil.HOLO_TEXT, auf))
		ci.draw_colored_polygon(Stil.holo_umriss(tr_, 6.0), Color(0.04, 0.02, 0.1, 0.85 * auf))
		Stil.holo_tafel(ci, tr_, auf, _echt, false)
		Stil.holo = true
		Stil.schreibe(ci, tr_.position + Vector2(9, 10), name, Stil.NORMAL, Color(Color.WHITE, auf))
		Stil.holo = false
		Stil.schreibe(ci, tr_.position + Vector2(9, 21), tipp, Stil.KLEIN, Color(Stil.HOLO_TEXT, 0.7 * auf))


## Hologramm-Glyphen oben rechts (13×12 Pixel, von Hand gesetzt; Farbe kommt vom Aufrufer).
const GLYPHEN := {
	"profil": ["....#####....", "...#######...", "...#######...", "...#######...", "...#######...", "....#####....",
		".............", "..#########..", ".###########.", ".###########.", ".###########.", ".###########."],
	"uebersicht": [".####...####.", "#....#.#....#", "#.##.#.#.##.#", "#....#.#....#", "#.##.#.#.##.#", "#....#.#....#",
		"#.##.#.#.##.#", "#....#.#....#", "#....#.#....#", ".####.#.####.", "......#......", "............."],
	"einstellungen": [".....###.....", "..#..###..#..", ".###########.", "..####.####..", "####.....####", "####.....####",
		"####.....####", "..####.####..", ".###########.", "..#..###..#..", ".....###.....", "............."],
	"beenden": ["......#......", "..#...#...#..", ".##...#...##.", "##....#....##", "#.....#.....#", "#...........#",
		"#...........#", "##.........##", ".##.......##.", "..#########..", ".............", "............."],
}


func _glyphe(ci: CanvasItem, id: String, mitte: Vector2, farbe: Color) -> void:
	var zeilen: Array = GLYPHEN.get(id, [])
	var o := (mitte - Vector2(6.5, 6.0)).floor()
	for y in zeilen.size():
		var z: String = zeilen[y]
		for x in z.length():
			if z[x] == "#":
				ci.draw_rect(Rect2(o + Vector2(x, y), Vector2.ONE), farbe)


## Erklärung zur ganzen Seite (lange Sätze stehen im Infofeld, nicht unter den Zeilen).
func _seiten_hinweis() -> String:
	if _seite == "grafik":
		return tr("Du spielst auf einem Touchgerät. Ändern kannst du das jederzeit unter Einstellungen → Grafik.")
	if _seite == "profil" and _erststart:
		return tr("Wie sollen dich andere Spieler sehen? Der Name steht an deinen Phantomen und in der Rangliste.")
	return ""


## Infofeld unten links: dunkle Platte mit zwei, drei Zeilen zum markierten Eintrag (oder Meldung). Wächst nach oben.
func _male_info(ci: Control) -> void:
	var titel := ""
	var text := ""
	var farbe := Stil.TEXT
	if _meldung != "":
		text = _meldung
		farbe = LICHT if _laedt else (Stil.GOLD if _meldung_gold else Stil.WARN)
	elif _seite == "haupt" and _knopf_wahl >= 0:
		titel = tr(str(KNOEPFE[_knopf_wahl][2]))
		text = tr({"profil": "Name, Statistik und Erfolge.", "uebersicht": "Gegner, Truppen, Bauten und Regeln.",   # sprache: fest (Schlüssel für tr)
			"einstellungen": "Vollbild, Ton, Steuerung und Sprache.", "beenden": "Das Spiel schließen."}[KNOEPFE[_knopf_wahl][0]])   # sprache: fest (Schlüssel für tr)
	elif _wahl < _eintraege.size():
		titel = _teile(str(_eintraege[_wahl][0]))[0]
		text = str(_eintraege[_wahl][2])
	if Touch.ohne_maus() and _seite == "phantom":
		titel = ""   # zwischen Bilanz und Bildkante ist nur Platz für den Text
	var hinweis := _seiten_hinweis()
	if hinweis != "":
		text += ("\n" if text != "" else "") + hinweis
	if text == "":
		return
	var weite := INFO_B - 16.0
	var h := ceilf(Stil.absatz_groesse(text, weite, Stil.NORMAL).y) + (25.0 if titel != "" else 12.0)
	var r := Rect2(INFO_X + _rand.position.x, INFO_UNTEN - h + _rand.end.y - 360.0, INFO_B, h)   # an der Ecke unten links
	var tafel := _tafel_rect()
	if _rechts() and _seite != "haupt":
		# „Klippe 2“ – Infofeld unter der Tafel rechts (links steht Brakk); lange Tafel: links oben neben ihr
		var hoehe := func(b: float) -> float: return ceilf(Stil.absatz_groesse(text, b - 16.0, Stil.NORMAL).y) + (25.0 if titel != "" else 12.0)
		var unten := _tc_rect().position.y - 4.0 if TC_ADRESSE != "" else INFO_UNTEN   # rechts unten liegt das Emblem
		if _vollbild_hinweis_rect().has_area():   # … und darüber im Fenster der Vollbild-Hinweis
			unten = minf(unten, _vollbild_hinweis_rect().position.y - 4.0)
		r = Rect2(tafel.position.x, unten - hoehe.call(tafel.size.x), tafel.size.x, hoehe.call(tafel.size.x))
		if tafel.end.y > r.position.y - 4.0:
			var b := tafel.position.x - 10.0 - INFO_X
			r = Rect2(INFO_X, tafel.position.y, b, hoehe.call(b))
		weite = r.size.x - 16.0
	elif not _alt and _seite != "haupt" and _seite != "anfuehrer" and tafel.end.y > r.position.y - 4.0:
		# lange Tafel (Einstellungen) – das Infofeld steht oben rechts neben der Tafel
		r.position = Vector2(tafel.end.x + 10.0, tafel.position.y)
		r.size.x = 640.0 - INFO_X - r.position.x
		weite = r.size.x - 16.0
		r.size.y = ceilf(Stil.absatz_groesse(text, weite, Stil.NORMAL).y) + (25.0 if titel != "" else 12.0)
	# Holo-Rahmen wie die Tafeln (statt Pixel-Metall), Titel in Brakk Holo, Text in VT323
	Stil.holo_tafel(ci, r, 1.0, _echt, false)
	var y := r.position.y + 6.0
	if titel != "":
		Stil.holo = true
		var tw := Stil.schreibe(ci, Vector2(r.position.x + 9.0, r.position.y + 11.0), tr(titel).to_upper(), Stil.NORMAL, Color.WHITE)
		Stil.holo = false
		ci.draw_rect(Rect2(r.position.x + 9.0, r.position.y + 18.0, tw + 12.0, 1.0), Color(Stil.HOLO_TEXT, 0.8))
		y += 13.0
	if farbe == Stil.TEXT:
		farbe = Stil.HOLO_TEXT
	Stil.absatz(ci, Vector2(r.position.x + 9.0, y), text, weite, Stil.NORMAL, farbe)
	if titel == "Phantom-Modus" and Online.bericht_text() != "" and Profil.phantom_frei():
		ci.draw_circle(Vector2(r.end.x - 10.0, r.position.y + 10.0), 2.5, KUPFER_HELL)


## Zahlen eines Spielers für eine Seite aus den geladenen Online-Listen.
## da = false: noch keine Läufe (oder offline) – dann „–“ anzeigen.
func _zahlen(profil: String, art: String) -> Dictionary:
	var e: Dictionary = Online.spieler_daten(profil).get(art, {})
	if e.is_empty():
		return {"da": false, "elo": 1000, "elo_max": 1000, "spiele": 0, "siege": 0, "duelle": 0}
	var elo := roundi(float(e.get("elo", 1000)))
	return {"da": true, "elo": elo, "elo_max": maxi(elo, roundi(float(e.get("elo_max", elo)))), "spiele": int(e.get("spiele", 0)), "siege": int(e.get("siege", 0)),
		"duelle": int(e.get("duelle", e.get("spiele", 0)))}   # spiele = Läufe, duelle = einzelne Verteidigungen/Angriffe


## Kleine Bilanz im Phantom-Menü unter der Liste: beide Elo-Werte mit bester Elo und Zählern; Klick öffnet die eigene Karte.
func _male_bilanz(ci: Control) -> void:
	var r := Rect2(LISTE_X - 10.0, _liste_y() + _eintraege.size() * _zeile_h() + (8.0 if Touch.ohne_maus() else 14.0), BREITE + 20.0, 52.0)   # unter der Tafel (unten links liegt das Infofeld)
	if _alt:
		r = Rect2(LISTE_X, 290.0, BREITE, 52.0)   # altes Startmenü
	_bilanz_rect = r
	var an := r.has_point(_maus) and _karte_profil == ""
	# Holo-Rahmen; unter der Elo die Quote wie im Profil (Duelle gewonnen / gehalten)
	ci.draw_colored_polygon(Stil.holo_umriss(r, 10.0), Color(0.04, 0.02, 0.1, 0.7))
	Stil.holo_tafel(ci, r, 1.0, _echt, false)
	if an:
		var k := Stil.holo_umriss(r, minf(12.0, r.size.y * 0.25))
		k.append(k[0])
		ci.draw_polyline(k, Color(Stil.HOLO_TEXT, 0.8), 1.0)
	Stil.holo = true
	Stil.schreibe(ci, Vector2(r.position.x + 10.0, r.position.y + 9.0), tr("Deine Bilanz").to_upper(), Stil.NORMAL, Color.WHITE)
	Stil.holo = false
	var hint := tr("Karte öffnen ▸")
	Stil.schreibe(ci, Vector2(r.end.x - 10.0 - Stil.breite(hint, Stil.KLEIN), r.position.y + 9.0), hint, Stil.KLEIN, Color(Stil.HOLO_TEXT, 1.0 if an else 0.6))
	var mein := Profil.id()
	for i in 2:
		var art: String = ["angriff", "verteidigung"][i]
		var farbe: Color = KUPFER_HELL if i == 0 else LICHT
		var z := _zahlen(mein, art)
		var x := r.position.x + 10.0 + i * (BREITE / 2.0)
		Stil.schreibe(ci, Vector2(x, r.position.y + 20.0), tr("ANGRIFFS-ELO") if i == 0 else tr("VERTEIDIGUNGS-ELO"), Stil.KLEIN, Color(Stil.HOLO_TEXT, 0.6))
		if z["da"]:
			var vorl := Online.vorlaeufig(int(z["spiele"]))
			var elo_text := str(z["elo"]) + ("?" if vorl else "")
			Stil.schreibe(ci, Vector2(x, r.position.y + 32.0), elo_text, Stil.GROSS, farbe)
			Stil.schreibe(ci, Vector2(x + Stil.breite(elo_text, Stil.GROSS) + 6.0, r.position.y + 32.0), Online.vorlaeufig_text(int(z["spiele"])) if vorl else tr("beste %d") % z["elo_max"], Stil.KLEIN, Color(Stil.HOLO_TEXT, 0.6))
			Stil.schreibe(ci, Vector2(x, r.position.y + 44.0), (tr("Duelle gewonnen") if i == 0 else tr("gehalten")) + " " + _quote_text(z), Stil.KLEIN, Stil.HOLO_TEXT)
		else:
			Stil.schreibe(ci, Vector2(x, r.position.y + 32.0), "–", Stil.GROSS, Color(farbe, 0.6))
			Stil.schreibe(ci, Vector2(x, r.position.y + 44.0), tr("noch kein Lauf"), Stil.KLEIN, Color(Stil.HOLO_TEXT, 0.6))


const KARTE_R := Rect2(106, 52, 428, 252)
const KARTE_KNOPF := Rect2(272, 276, 96, 20)


## Spielerkarte – langfristige Bilanz eines Spielers (aus der Rangliste anklickbar, auch die eigene).
## Elo bleibt reine Leistung; die Zähler sind eine Aktivitätsstatistik.
func _male_spielerkarte(ci: Control) -> void:
	ci.draw_rect(Rect2(0, 0, 640, 360), Color(0.02, 0.03, 0.05, 0.72))
	var r := KARTE_R
	Stil.platte(ci, r, 6.0, Color(0.05, 0.06, 0.09, 0.98), Stil.RAHMEN)
	ci.draw_rect(Rect2(r.position.x + 12.0, r.position.y + 3.0, 60.0, 1.0), LICHT)
	var d := Online.spieler_daten(_karte_profil)
	var eigen := _karte_profil == Profil.id()
	var name := str(d["name"])
	if name == "":
		name = Profil.name() if eigen else tr("Spieler")
	Stil.schreibe(ci, Vector2(r.position.x + 14.0, r.position.y + 14.0), tr("SPIELERKARTE"), Stil.KLEIN, Stil.TEXT_BLASS)
	Stil.schreibe(ci, Vector2(r.position.x + 14.0, r.position.y + 29.0), name, Stil.GROSS, Color.WHITE)
	# Rang-1-Verzierung rechts oben auf der Karte, Hinweis daneben
	var vb := RangVerzierung.male_klein(ci, r.end.x - 14.0 - 66.0, r.position.y + 22.0, _karte_profil, _echt, 16.0)
	if vb > 0.0:
		Stil.schreibe(ci, Vector2(r.end.x - 14.0 - 66.0 - 4.0 - Stil.breite(RangVerzierung.tipp(r, r.get_center(), _karte_profil), Stil.KLEIN), r.position.y + 22.0), RangVerzierung.tipp(r, r.get_center(), _karte_profil), Stil.KLEIN, Stil.GOLD)
	if eigen:
		var tw := Stil.breite(tr("DU"), Stil.KLEIN) + 8.0
		var tx := r.position.x + 14.0 + Stil.breite(name, Stil.GROSS) + 8.0
		Stil.platte(ci, Rect2(tx, r.position.y + 23.0, tw, 12.0), 2.0, Color(LICHT, 0.14), LICHT)
		Stil.schreibe(ci, Vector2(tx + 4.0, r.position.y + 29.0), tr("DU"), Stil.KLEIN, LICHT)
	var sp := (r.size.x - 28.0 - 8.0) / 2.0
	for i in 2:
		var art: String = ["angriff", "verteidigung"][i]
		var farbe: Color = KUPFER_HELL if i == 0 else LICHT
		var z := _zahlen(_karte_profil, art)
		var sr := Rect2(r.position.x + 14.0 + i * (sp + 8.0), r.position.y + 46.0, sp, 160.0)
		Stil.platte(ci, sr, 3.0, Stil.METALL_TIEF, Color(farbe, 0.45))
		ci.draw_rect(Rect2(sr.position.x + 3.0, sr.position.y + 2.0, sr.size.x - 6.0, 1.0), Color(farbe, 0.6))
		Stil.symbol(ci, "panzer" if i == 0 else "wall", Vector2(sr.position.x + 12.0, sr.position.y + 13.0), 1.0, farbe)
		Stil.schreibe(ci, Vector2(sr.position.x + 22.0, sr.position.y + 13.0), tr("ALS ANGREIFER") if i == 0 else tr("ALS VERTEIDIGER"), Stil.KLEIN, farbe)
		var y := sr.position.y + 36.0
		if not z["da"]:
			Stil.schreibe(ci, Vector2(sr.position.x + 10.0, y + 8.0), tr("noch kein Lauf"), Stil.NORMAL, Stil.TEXT_BLASS)
			continue
		var vorl := Online.vorlaeufig(int(z["spiele"]))
		var elo_text := str(z["elo"]) + ("?" if vorl else "")
		Stil.schreibe(ci, Vector2(sr.position.x + 10.0, y), elo_text, 28, Color.WHITE)
		Stil.schreibe(ci, Vector2(sr.position.x + 10.0 + Stil.breite(elo_text, 28) + 6.0, y + 3.0), tr("SPIELER-ELO"), Stil.KLEIN, Stil.TEXT_BLASS)
		var platz := Online.spieler_platz(art, _karte_profil)
		var liste_text := tr("Platz %d in der Rangliste") % platz if platz > 0 else tr("noch kein Platz in der Liste")
		if vorl:
			liste_text = (tr("Platz %d") % platz + " · " if platz > 0 else "") + Online.vorlaeufig_text(int(z["spiele"]))
		Stil.schreibe(ci, Vector2(sr.position.x + 10.0, y + 22.0), liste_text, Stil.KLEIN, Stil.GOLD if platz > 0 and not vorl else Stil.TEXT_BLASS)
		y += 42.0
		var quote := roundi(100.0 * float(z["siege"]) / float(maxi(int(z["duelle"]), 1)))   # geknackte Verteidigungen je angetroffene
		var zeilen: Array = [
			[tr("Beste Elo"), str(z["elo_max"])],
			[tr("Angriffe") if i == 0 else tr("Verteidigungen"), str(z["spiele"])],
			[tr("Geknackt") if i == 0 else tr("Gehalten"), "%d" % z["siege"]],
			[tr("Quote"), tr("%d %%") % quote]]
		for zl: Array in zeilen:
			Stil.schreibe(ci, Vector2(sr.position.x + 10.0, y), str(zl[0]), Stil.KLEIN, Stil.TEXT_BLASS)
			var w := str(zl[1])
			Stil.schreibe(ci, Vector2(sr.end.x - 10.0 - Stil.breite(w, Stil.NORMAL), y), w, Stil.NORMAL, Stil.TEXT)
			y += 14.0
	var ph: Dictionary = d["phantome"]
	Stil.schreibe(ci, Vector2(r.position.x + 14.0, r.position.y + 218.0), tr("Im Pool: %s · %s") % [tr_n("%d Verteidigung", "%d Verteidigungen", int(ph["verteidigung"])) % ph["verteidigung"], tr_n("%d Angriff", "%d Angriffe", int(ph["angriff"])) % ph["angriff"]], Stil.KLEIN, Stil.TEXT_BLASS)
	var k := KARTE_KNOPF
	var an := k.has_point(_maus)
	Stil.platte(ci, k, 3.0, Color(LICHT, 0.2 if an else 0.1), LICHT)
	Stil.schreibe_mittig(ci, k.get_center() + Vector2(0, 1), tr("Schließen"), Stil.NORMAL, Color.WHITE if an else LICHT)


## Steckbrief der gewählten Karte rechts neben der Liste. (Paul 18.11.: statt des Minikarten-Bilds –
## das sah grob aus.) Titel und Beschreibung, Eckdaten als Kacheln, Gelände als Farbmarken, Regeln, Herausforderung.
const KARTENBILD := Rect2(372, 128, 252, 170)
const BILD_FARBEN := {"fels": Color("7a7064"), "wasser": Color("2b5d8a"), "anhoehe": Color("b9ad6a"), "sumpf": Color("3d4a2c"),
	"bruecke": Color("8a6239"), "ruine": Color("8d8a96"), "wald": Color("244a26"), "erz": Color("c98a3d"), "eis": Color("cfe9f5"), "minen": Color("6b3b3b"),
	"mauern": Color("c49b63")}
const GELAENDE_NAMEN := {"fels": "Fels", "wasser": "Wasser", "anhoehe": "Anhöhe", "sumpf": "Sumpf", "bruecke": "Brücke", "ruine": "Ruine",   # sprache: fest (übersetzt beim Zeichnen)
	"wald": "Wald", "erz": "Erzader", "eis": "Eis", "minen": "Minen", "mauern": "Mauern"}   # sprache: fest (übersetzt beim Zeichnen)

var _kartenbild_daten := {}   # Kartenname -> Daten (nicht jedes Bild die Datei lesen)


var _hangar: Hangar = null


## Hangar des Technoclan über dem Menü (hangar.gd). Solange er offen ist, ruht das Menü darunter – es liest
## Tasten nur, solange es sichtbar ist.
func _hangar_oeffnen() -> void:
	_hangar = Hangar.new()
	Ton.spiele(self, "ui-fenster-auf")
	_hangar.zurueckgesetzt.connect(func() -> void: _meldung = tr("Die Meistgesuchten sind vergessen."))   # jetzt im Hangar
	_hangar.befehl24_starten.connect(_rogue_los.bind(Werte.ORDER24_KARTE_NAME), CONNECT_DEFERRED)   # Steckbrief von Sonde 7
	_welt.visible = false
	TafelKlick.zu()
	add_child(_hangar)


## Vorgabe Paul: „dringend dem Spiel- und Art-Stil angleichen“ – Steckbrief als Holo-Tafel wie die Profil- und die
## Ranglistentafel rechts – Holo-Rahmen auf dunklem Grund, Titel in Brakk Holo, Spielart als Pillen (Ego-Sicht/Draufsicht,
## Anführer, Ziel), Eckdaten als Holo-Kacheln mit Doppelkante, Gelände und Herausforderung als Abschnitte. Er blendet
## nach der linken Tafel auf; beim Wechsel der Karte läuft eine Abtastlinie darüber.
var _steckbrief_karte := ""
var _steckbrief_seit := -10.0

func _male_kartenbild(ci: Control, kname: String) -> void:
	if not _kartenbild_daten.has(kname):
		_kartenbild_daten[kname] = Werte.karten_daten(kname)
	var k: Dictionary = _kartenbild_daten[kname]
	if k.is_empty():
		return
	if kname != _steckbrief_karte:
		_steckbrief_karte = kname
		_steckbrief_seit = _echt
	# Höhe nach dem Inhalt (erst messen, dann zeichnen), höchstens so hoch wie die Profiltafel
	var h := minf(TAFEL.size.y, _steckbrief(ci, k, kname, TAFEL, true) - TAFEL.position.y + 12.0)
	var rahmen := Rect2(TAFEL.position, Vector2(TAFEL.size.x, h))
	var auf := UiBewegung.auf(_echt - _seite_seit - 0.25)   # nach der linken Tafel
	ci.draw_colored_polygon(Stil.holo_umriss(rahmen, 12.0), Color(0.04, 0.02, 0.1, 0.72 * auf))
	Stil.holo_tafel(ci, rahmen, auf, _echt, false)
	if auf < 0.98:
		return
	_steckbrief(ci, k, kname, rahmen, false)
	# Kartenwechsel: eine Abtastlinie läuft einmal über die Tafel
	var ts := (_echt - _steckbrief_seit) / 0.3
	if ts < 1.0:
		var sy := rahmen.position.y + rahmen.size.y * ts
		ci.draw_rect(Rect2(rahmen.position.x + 2.0, sy - 1.0, rahmen.size.x - 4.0, 2.0), Color(HOLO_HELL, 0.4))
		ci.draw_rect(Rect2(rahmen.position.x + 2.0, sy - 9.0, rahmen.size.x - 4.0, 8.0), Color(HOLO_HELL, 0.08))


## Inhalt des Steckbriefs; `messen` = nur das y unter dem Inhalt ausrechnen, nichts zeichnen.
func _steckbrief(ci: Control, k: Dictionary, kname: String, rahmen: Rect2, messen: bool) -> float:
	var r_: Variant = k.get("regeln", {})
	var regeln: Dictionary = r_ if r_ is Dictionary else {}
	var x := rahmen.position.x + 12.0
	var rechts := rahmen.end.x - 12.0
	var weite := rechts - x
	var y := rahmen.position.y + 14.0
	# Kopf: Art (Karte / Szenario / eigene) klein, darunter der Name in Brakk Holo mit Leuchtlinie
	var art := tr("SZENARIO") if Werte.SZENARIEN.has(kname) else (tr("EIGENE KARTE") if Werte.ist_eigene_karte(kname) else tr("KARTE"))
	var eigene := Werte.ist_eigene_karte(kname)   # Name und Text eigener Karten schreibt der Spieler selbst
	if not messen:
		Stil.schreibe(ci, Vector2(x, y), art, Stil.KLEIN, Color(HOLO_TEXT, 0.55))
	y += 12.0
	if not messen:
		var titel := str(k.get("name", kname))
		titel = (titel if eigene else tr(titel)).to_upper()
		var tw := Stil.titel(ci, Vector2(x, y), titel, Stil.GROSS if Stil.titel_breite(titel, Stil.GROSS) <= weite else Stil.NORMAL, Color.WHITE)
		ci.draw_rect(Rect2(x, y + 8.0, minf(tw + 16.0, weite), 1.0), Color(HOLO_TEXT, 0.9))
		ci.draw_rect(Rect2(x, y + 9.0, minf(tw + 16.0, weite), 2.0), Color(HOLO_HELL, 0.25))
	y += 18.0
	# Spielart als Pillen: Sicht, Anführer (falls vorgegeben), Ziel (falls nicht Standard)
	var modus := str(regeln.get("modus", "normal"))
	var pillen: Array = []   # [Text, Farbe]
	pillen.append([tr("Ego-Sicht · Brakk-Modus") if modus == "brakk" else (tr("Ego-Sicht · Befehl 24") if modus == "rogue" else tr("Draufsicht · Verteidigung")), LICHT if modus == "normal" else KUPFER_HELL])
	var vorgabe := _karten_anfuehrer(kname)
	if vorgabe != "" and modus == "normal":
		pillen.append([tr("Anführer") + ": " + tr(Anfuehrer.name(vorgabe)), HOLO_HELL])
	var ziel := str(regeln.get("ziel", "gegenangriff"))
	if ziel != "gegenangriff":
		pillen.append([tr("Ziel") + ": " + tr(Werte.ziel_name(ziel)), Stil.GOLD])
	# eigene Karten mit Schwierigkeit und Autor, alle Szenarien mit Bestleistung
	if Werte.ist_eigene_karte(kname):
		pillen.append([tr("Schwierigkeit") + " %d/5" % int(SzenarioEditor.schaetze(k)[0]), HOLO_HELL])
		if str(k.get("autor", "")) != "":
			pillen.append([tr("von") + " " + str(k["autor"]), HOLO_HELL])
	var medaille := int(Profil.einstellung("medaille:" + kname, 0))
	if medaille > 0:
		pillen.append([tr("Bestes") + ": " + [tr("Bronze"), tr("Silber"), tr("Gold")][medaille - 1], [Color("d08a52"), Color("c8d2dc"), Stil.GOLD][medaille - 1]])
	var rekord := int(Profil.einstellung("rekord:" + kname, 0))
	if rekord > 0:
		pillen.append([tr("Rekord: Runde %d") % rekord, Stil.GOLD])
	var px := x
	for pl: Array in pillen:
		var pw := Stil.breite(str(pl[0]), Stil.KLEIN) + 10.0
		if px + pw > rechts and px > x:
			px = x
			y += 14.0
		if not messen:
			Stil.holo_pille(ci, Rect2(px, y - 5.0, pw, 11.0), pl[1])
			Stil.schreibe(ci, Vector2(px + 5.0, y), str(pl[0]), Stil.KLEIN, Color(pl[1]).lightened(0.3))
		px += pw + 4.0
	y += 12.0
	var beschreibung := str(k.get("beschreibung", ""))
	if beschreibung != "" and not eigene:
		beschreibung = tr(beschreibung)
	if beschreibung != "":
		if not messen:
			Stil.absatz(ci, Vector2(x, y), beschreibung, weite, Stil.KLEIN, Color(HOLO_TEXT, 0.78))
		y += Stil.absatz_groesse(beschreibung, weite, Stil.KLEIN).y
	y += 10.0
	# Eckdaten als Holo-Kacheln
	if messen:
		y += PROFIL_KACHEL_H
	else:
		y = _profil_kacheln(ci, x, rechts, y, Stil.HOLO_HELL, [
			[tr("GRÖSSE"), "%d×%d" % [int(k["spalten"]), int(k["zeilen"])], Color.WHITE],
			[tr("RUNDEN"), str(int(regeln.get("runden", Werte.STANDARD_RUNDEN))), LICHT],
			[tr("BUDGET"), str(int(regeln.get("start_budget", Werte.STANDARD_BUDGET))), Stil.GOLD],
			[tr("LEBEN"), str(int(regeln.get("start_leben", Werte.STANDARD_LEBEN))), Stil.ROT]])
	# Gelände: Farbmarken in einer Holo-Zeile
	y = (y + 10.0 + 13.0 if messen else _profil_abschnitt(ci, x, rechts, y + 10.0, tr("Gelände"), LICHT)) + 2.0
	var mx := x
	var leer := true
	for g_art: String in GELAENDE_NAMEN:
		if (k.get(g_art, []) as Array).is_empty():
			continue
		leer = false
		var n := tr(str(GELAENDE_NAMEN[g_art]))
		var bw := 9.0 + Stil.breite(n, Stil.KLEIN) + 8.0
		if mx + bw > rechts + 8.0:
			mx = x
			y += 11.0
		if not messen:
			ci.draw_rect(Rect2(mx, y - 3.0, 6.0, 6.0), BILD_FARBEN[g_art])
			ci.draw_rect(Rect2(mx - 1.0, y - 4.0, 8.0, 8.0), Color(HOLO_HELL, 0.5), false, 1.0)
			Stil.schreibe(ci, Vector2(mx + 9.0, y), n, Stil.KLEIN, HOLO_TEXT)
		mx += bw
	if leer and not messen:
		Stil.schreibe(ci, Vector2(x, y), tr("freies Feld"), Stil.KLEIN, HOLO_TEXT)
	y += 11.0
	if not messen:
		var teile: Array[String] = []
		teile.append(tr("Basis fest") if bool(k.get("basis_fest", false)) else tr("Basis zufällig"))
		teile.append(tr("Checkpoints fest") if bool(k.get("checkpoints_fest", false)) else tr("Checkpoints gewürfelt"))
		Stil.schreibe(ci, Vector2(x, y), " · ".join(teile), Stil.KLEIN, Color(HOLO_TEXT, 0.55))
	y += 8.0
	# Herausforderung: auf der Seite gewählt, sonst die des Szenarios
	var hf_id := _wahl_herausforderung if _seite == "herausforderung" else str(regeln.get("herausforderung", ""))
	if hf_id != "":
		y = y + 8.0 + 13.0 if messen else _profil_abschnitt(ci, x, rechts, y + 8.0, tr("Herausforderung"), KUPFER_HELL)
		var hf := tr(Werte.herausforderung_text(hf_id))
		var hh := Stil.absatz_groesse(hf, weite - 12.0, Stil.KLEIN).y + 18.0
		if not messen:
			var hr := Rect2(x, y - 2.0, weite, hh)
			Stil.holo_feld(ci, hr, false, KUPFER_HELL, Color(KUPFER_HELL, 0.7))
			Stil.titel(ci, Vector2(x + 6.0, y + 5.0), tr(Werte.herausforderung_name(hf_id)).to_upper(), Stil.NORMAL, KUPFER_HELL)
			Stil.absatz(ci, Vector2(x + 6.0, y + 11.0), hf, weite - 12.0, Stil.KLEIN, HOLO_TEXT)
		y += hh - 2.0
	return y


## Die drei Technoclan-Truppen posieren rechts auf der Bühne (Standbilder, leicht atmend).
func _male_truppen(ci: Control) -> void:
	var truppen := [["res://assets/sprites/scharfschuetze.png", Vector2(430, 296)], ["res://assets/sprites/technogunner.png", Vector2(486, 304)], ["res://assets/sprites/plasmawerfer.png", Vector2(542, 296)]]
	for k in truppen.size():
		var tex := _bild(truppen[k][0])
		if tex == null:
			continue
		var fuss: Vector2 = truppen[k][1]
		var schatten := PackedVector2Array()
		for i in 16:
			var w := TAU * i / 16.0
			schatten.append(fuss + Vector2(cos(w) * 22.0, sin(w) * 5.0))
		ci.draw_colored_polygon(schatten, Color(0, 0, 0, 0.4))
		var g := Vector2(96, 96)   # 48er-Bild doppelt
		var bild := int(_zeit * 4.0 + k) % 4
		var ziel := Rect2((fuss - Vector2(g.x / 2.0, g.y * 0.92)).round(), g)
		if k == 2:
			ziel = Rect2(ziel.position, Vector2(-g.x, g.y))   # der rechte schaut zur Mitte
		ci.draw_texture_rect_region(tex, ziel, Rect2(bild * 48, 0, 48, 48))


# ------------------------------------------------------------------ Titelbild

## Titelbild. Die echte Bühne läuft dahinter, stark weich und etwas dunkel: POST_SHADER der Bühne
## (`titel`) liest dafür `weich_bild` – die Bühne in zwei kleinen SubViewports auf 1/4 und 1/16 verkleinert (je ein exaktes
## 4×4-Mittel aus 4 linearen Abgriffen), im Shader mit einem 3×3-Zelt gelesen. Ganz weich rechnet er das scharfe Bild gar
## nicht (billiger als das Menü). Sie blendet aus #140a22 ein; darüber die Marke hoch an derselben Stelle wie Splash,
## Ladeseite und Ladebild. Nach dem Klick (ein zweiter spult vor): Brakk wird scharf, hebt den Arm, der Handschuh leuchtet,
## von der Hand läuft eine Abtastwelle (Leuchtkante, Abtastzeilen, kurzer Versatz) und nimmt die Unschärfe mit; die Marke
## löst sich in Abtastzeilen auf und setzt sich oben links als Marke quer; Arm runter, die Hauptliste blendet ein.
## Handy/Tablet (`einfach`): keine Unschärfe, nur dunkel und entsättigt. Web: die Musik startet erst mit dem Klick.
const TITEL_EIN := 0.9                     # Bühne blendet aus dem Grund ein
const TITEL_DAUER := 2.0                   # Ablauf nach dem Klick
const TITEL_BRAKK := 0.45                  # bis hier ist Brakk scharf
const TITEL_BRAKK_R := 0.16                # Radius um Brakk (Bildhöhen)
const TITEL_WELLE_AB := 0.5
const TITEL_WELLE := 1.1
const TITEL_AUF := Vector2(0.45, 1.15)     # Marke hoch löst sich auf (von, bis)
const TITEL_SETZT := Vector2(0.95, 1.65)   # Marke quer setzt sich zusammen
const TITEL_LICHT_AUS := Vector2(1.0, 1.3)   # Handschuh verglimmt, das Mini-Hologramm fällt zusammen (von, bis) …
const TITEL_ARM_AB := 1.5                  # … kurz danach senkt Brakk den Arm (8.12., Paul: erst nach einem Atemzug, vorher 1,35;
										   # ARM_SEK_AB 1,0 mit Zwischenbildern – läuft über das Ende des Titels weich aus)
const TITEL_LISTE := 0.45                  # danach blendet die Hauptliste ein (ohne Verzögerung)
const WEICH_SHADER := """
shader_type canvas_item;
// 4 lineare Abgriffe je ±1 Quellpixel = genau das 4×4-Mittel (Bild auf 1/4 verkleinert)
void fragment() {
	vec2 p = TEXTURE_PIXEL_SIZE;
	vec3 c = texture(TEXTURE, UV + vec2(-p.x, -p.y)).rgb + texture(TEXTURE, UV + vec2(p.x, -p.y)).rgb
		+ texture(TEXTURE, UV + vec2(-p.x, p.y)).rgb + texture(TEXTURE, UV + vec2(p.x, p.y)).rgb;
	COLOR = vec4(c * 0.25, 1.0);
}
"""
static var _weich_sh: Shader
var _titel_ton := false
var _titel_arm_bereit := false


func _titel_an() -> void:
	_deck = ColorRect.new()
	_deck.color = Marke.GRUND
	_deck.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_deck.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_deck)
	move_child(_deck, _buehne_bild.get_index() + 1)
	var post := _buehne.post
	post.set_shader_parameter("titel", 1.0)
	post.set_shader_parameter("welle_r", -1.0)
	post.set_shader_parameter("brakk_r", 0.0)
	if not _buehne.einfach:
		_weich_a = _weich_stufe(_buehne_vp)
		_weich_b = _weich_stufe(_weich_a)
		post.set_shader_parameter("weich_bild", _weich_b.get_texture())
	_marke_vp = SubViewport.new()
	_marke_vp.transparent_bg = true
	_marke_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	var f := Flaeche.new()
	f.size = Marke.RASTER
	f.mouse_filter = Control.MOUSE_FILTER_IGNORE
	f.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	f.malen = _male_marke_bild
	_marke_vp.add_child(f)
	add_child(_marke_vp)
	Ton._strom("ui-fenster-auf")   # Klang der Welle jetzt laden, nicht erst im Ablauf nach dem Klick (sonst hängt er dort)


## Eine Stufe der Titel-Unschärfe: `quelle` auf 1/4 verkleinert.
func _weich_stufe(quelle: SubViewport) -> SubViewport:
	if _weich_sh == null:
		_weich_sh = Shader.new()
		_weich_sh.code = WEICH_SHADER
	var vp := SubViewport.new()
	vp.size = (quelle.size / 4).maxi(1)
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var b := TextureRect.new()
	b.texture = quelle.get_texture()
	b.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	b.stretch_mode = TextureRect.STRETCH_SCALE
	b.set_anchors_preset(Control.PRESET_FULL_RECT)
	b.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	var m := ShaderMaterial.new()
	m.shader = _weich_sh
	b.material = m
	vp.add_child(b)
	add_child(vp)
	return vp


func _titel_aus() -> void:
	for n: Node in [_deck, _weich_a, _weich_b, _marke_vp]:
		if n != null:
			n.queue_free()
	_deck = null
	_weich_a = null
	_weich_b = null
	_marke_vp = null
	var post := _buehne.post
	post.set_shader_parameter("titel", 0.0)
	post.set_shader_parameter("welle_r", -1.0)
	post.set_shader_parameter("brakk_r", 0.0)
	post.set_shader_parameter("weich_bild", null)


## Klick oder Taste im Titel: der erste startet den Ablauf, ein weiterer spult ihn vor.
func _titel_weiter() -> void:
	if _titel_klick < 0.0:
		_titel_klick = _echt
		if OS.has_feature("web"):
			Musik.spiele(get_tree(), "menue")   # Browser erlauben Ton erst nach einer Eingabe
		return
	_titel_klick = minf(_titel_klick, _echt - TITEL_DAUER)


## Main wartet im Web mit der Menümusik, bis der Titel angeklickt ist.
func musik_wartet() -> bool:
	return _titel and OS.has_feature("web")


## Je Bild (aus _buehne_weiter): Grund, Brakk, Arm, Handschuh und Welle.
func _titel_schritt() -> void:
	if _deck != null:
		_deck.color.a = 1.0 - UiBewegung.weich(_echt / TITEL_EIN)
	_marke_bild_pruefen()
	if not _titel_arm_bereit:   # im ersten Bild, noch hinter dem deckenden Grund: Brakks Arm-Bilder bereitlegen (die Bühne steht jetzt)
		_titel_arm_bereit = true
		_buehne.arm_vorbereiten()
	var post := _buehne.post
	post.set_shader_parameter("seiten", float(_buehne_vp.size.x) / maxf(1.0, float(_buehne_vp.size.y)))
	_buehne.arm_ziel = 0.0
	_titel_licht = 0.0
	if _titel_klick < 0.0:
		return
	var tk := _echt - _titel_klick
	if tk >= TITEL_DAUER:
		_titel = false
		_titel_ende = _echt
		_seite_seit = _echt
		_titel_aus()
		_welt.modulate.a = 0.0   # sonst steht die Hauptliste ein Bild lang voll da, bevor sie einblendet
		_welt_bild.modulate.a = 0.0   # gezeichnet wird diese Fläche – _ui_anordnen hat ihr in diesem Bild schon 1,0 gegeben
		_frage_namen_beim_ersten_mal()
		return
	post.set_shader_parameter("brakk_mitte", _buehne.brakk_bildpunkt())
	post.set_shader_parameter("brakk_r", TITEL_BRAKK_R * UiBewegung.weich(tk / TITEL_BRAKK))
	_buehne.arm_ziel = 1.0 if tk < TITEL_ARM_AB else 0.0
	_titel_licht = clampf((tk - 0.3) / 0.2, 0.0, 1.0) * (1.0 - UiBewegung.weich((tk - TITEL_LICHT_AUS.x) / (TITEL_LICHT_AUS.y - TITEL_LICHT_AUS.x)))
	var w := (tk - TITEL_WELLE_AB) / TITEL_WELLE
	if w < 0.0:
		return
	if not _titel_ton:
		_titel_ton = true
		Ton.spiele(self, "ui-fenster-auf")
	var mitte := _buehne.hand_bildpunkt()
	var a := Vector2(float(_buehne_vp.size.x) / maxf(1.0, float(_buehne_vp.size.y)), 1.0)
	var weit := 0.0
	for e: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(0, 1), Vector2(1, 1)]:
		weit = maxf(weit, ((e - mitte) * a).length())
	var k := clampf(w, 0.0, 1.0)
	post.set_shader_parameter("welle_mitte", mitte)
	post.set_shader_parameter("welle_r", (weit + 0.1) * (1.0 - (1.0 - k) * (1.0 - k)))


## Das Bild der Marke (hoch und quer, ohne Bewegung) in Bildschirmpixeln – neu bei anderer Fenstergröße.
func _marke_bild_pruefen() -> void:
	if _marke_vp == null:
		return
	var k := Stil.skala()
	var g := Vector2i((Marke.RASTER * k).round())
	if g.x > 0 and g.y > 0 and _marke_vp.size != g:
		_marke_vp.size = g
		(_marke_vp.get_child(0) as Control).scale = Vector2(k, k)
		_marke_vp.render_target_update_mode = SubViewport.UPDATE_ONCE


func _male_marke_bild(ci: Control) -> void:
	Marke.hoch(ci)
	Marke.quer(ci, Marke.QUER_ORT)


func _quer_ort() -> Vector2:
	return Marke.QUER_ORT + _rand.position + Vector2(0.0, roundf(sin(_zeit * 1.2)))   # an der Ecke oben links


func _hoch_rect() -> Rect2:
	var w := maxf(Marke.HOCH_SIEGEL.size.x, Stil.titel_breite(Marke.spielname().to_upper(), Marke.HOCH_NAME_GROSS)) + 12.0
	var oben := Marke.HOCH_SIEGEL.position.y - 4.0
	return Rect2(roundf(Marke.RASTER.x / 2.0 - w / 2.0), oben, roundf(w), Marke.HOCH_NAME_Y + 14.0 - oben)


func _quer_rect() -> Rect2:
	return Rect2(Marke.QUER_ORT - Vector2(2, 2), Marke.quer_groesse() + Vector2(16, 4))


static func _rausch(i: int, s: int) -> float:
	return fposmod(sin(float(i) * 12.9898 + float(s) * 78.233) * 43758.5453, 1.0)


func _male_titel(ci: Control) -> void:
	var tk := _echt - _titel_klick if _titel_klick >= 0.0 else -1.0
	var tex: Texture2D = _marke_vp.get_texture() if _marke_vp != null else null
	var k := Vector2(_marke_vp.size) / Marke.RASTER if _marke_vp != null else Vector2.ONE
	var glanz := UiBewegung.weich(_echt / TITEL_EIN)
	if tk < TITEL_AUF.x or tex == null:
		Marke.hoch(ci, 1.0, 1.0, _echt, glanz)
	else:
		var a := clampf((tk - TITEL_AUF.x) / (TITEL_AUF.y - TITEL_AUF.x), 0.0, 1.0)
		Marke.schein(ci, Marke.HOCH_SIEGEL.get_center(), glanz * (1.0 - a))
		if a < 1.0:
			_male_zeilen(ci, tex, k, _hoch_rect(), _quer_rect(), a, false)
	if tk >= TITEL_SETZT.x:
		var s := clampf((tk - TITEL_SETZT.x) / (TITEL_SETZT.y - TITEL_SETZT.x), 0.0, 1.0)
		if s < 1.0 and tex != null:
			_male_zeilen(ci, tex, k, _quer_rect(), _quer_rect(), s, true)
		else:
			Marke.quer(ci, _quer_ort(), 1.0, _echt)
	# Aufforderung, pulsierend; verschwindet mit dem Klick
	var auf := clampf((_echt - TITEL_EIN * 0.6) / 0.4, 0.0, 1.0) * (1.0 if tk < 0.0 else clampf(1.0 - tk / 0.2, 0.0, 1.0))
	if auf > 0.0:
		var text := tr("TIPPEN ZUM STARTEN") if Touch.ohne_maus() else tr("KLICKEN ZUM STARTEN")
		var puls := 0.6 + 0.4 * (0.5 + 0.5 * sin(_echt * 3.2))
		var w := Stil.titel_breite(text, Stil.NORMAL)
		Stil.titel(ci, Vector2(roundf(Marke.RASTER.x / 2.0 - w / 2.0), Marke.AUFFORDERUNG_Y), text, Stil.NORMAL, Color(Stil.HOLO_TEXT, auf * puls))
		# beim Warten Grundlagen-Tipps (Vollbild, Einstellungen, Tutorial, Freischaltungen), alle 5 s ein anderer
		var nr := int(_echt / 5.0)
		var tipps := Tipps.grundlagen()
		var tipp := tr(str(tipps[(nr + _titel_tipp_start) % tipps.size()]))
		var ein := clampf(fmod(_echt, 5.0) / 0.4, 0.0, 1.0) * clampf((5.0 - fmod(_echt, 5.0)) / 0.4, 0.0, 1.0)
		Stil.schreibe_mittig(ci, Vector2(Marke.RASTER.x / 2.0, Marke.AUFFORDERUNG_Y + 22.0), tipp, Stil.KLEIN, Color(Color("8b95a3"), auf * ein))


## Vorgabe Paul: „im Fenster überlappen Schriften – auf Vollbild hinweisen“ – Im Fenstermodus (nicht am Handy) unten
## rechts ein kleiner Knopf-Hinweis „[F11] Vollbild“; ein Klick schaltet um.
func _male_vollbild_hinweis(ci: Control) -> void:
	var r := _vollbild_hinweis_rect()
	if not r.has_area():
		return
	var text := tr("[F11] Vollbild – im Fenster wird es eng")
	var ueber := r.has_point(_vollbild_maus())
	Stil.holo_pille(ci, r, Stil.GOLD, 0.9 if ueber else 0.55 + 0.2 * sin(_echt * 2.5))
	Stil.schreibe_mittig(ci, r.get_center(), text, Stil.KLEIN, Color.WHITE if ueber else Color(Stil.HOLO_TEXT, 0.9))
	_vollbild_rect = r


var _vollbild_rect := Rect2()


## Fläche des Vollbild-Hinweises über dem Emblem, an der Kante; leer, wenn er nicht gezeigt wird.
func _vollbild_hinweis_rect() -> Rect2:
	if Werte.vollbild or Touch.ohne_maus() or DisplayServer.get_name() == "headless":
		return Rect2()
	if DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN:
		return Rect2()
	var w := Stil.breite(tr("[F11] Vollbild – im Fenster wird es eng"), Stil.KLEIN) + 12.0
	return Rect2(Vector2(_rand.end.x - 6.0 - w, 341.0 - 18.0 + _rand.end.y - 360.0), Vector2(w, 14.0))


func _vollbild_maus() -> Vector2:
	return _welt.get_local_mouse_position() if maus_test.x == INF else maus_test


## Marke als Abtastzeilen (je 1 UI-Pixel hoch) aus dem Markenbild `tex` (Maßstab k). sammeln = false: die Zeilen von
## `quelle` lösen sich auf und fliegen nach `ziel` (p 0 → 1); true: sie setzen sich an ihrem Ort mit abklingendem
## Versatz zusammen.
func _male_zeilen(ci: Control, tex: Texture2D, k: Vector2, quelle: Rect2, ziel: Rect2, p: float, sammeln: bool) -> void:
	var n := int(quelle.size.y)
	var takt := int(_echt * 30.0)   # der Versatz springt 30-mal je Sekunde
	var weg := _quer_ort() - Marke.QUER_ORT
	for i in n:
		var h := _rausch(i, 0)
		var src := Rect2(quelle.position.x * k.x, (quelle.position.y + i) * k.y, quelle.size.x * k.x, k.y)
		var zuck := _rausch(i, takt) - 0.5
		if sammeln:
			var q := clampf(p * 1.5 - h * 0.5, 0.0, 1.0)
			if q <= 0.0:
				continue
			var r := Rect2(quelle.position.x + weg.x + zuck * 24.0 * (1.0 - q) * (1.0 - q), quelle.position.y + i + weg.y, quelle.size.x, 1.0)
			ci.draw_texture_rect_region(tex, r, src, Color(1, 1, 1, q))
			if q < 1.0 and i % 3 == 0:
				ci.draw_rect(Rect2(r.position.x, r.position.y, r.size.x * q, 1.0), Color(Stil.HOLO_HELL, 0.3 * (1.0 - q)))
		else:
			var q := clampf(p * 1.6 - h * 0.6, 0.0, 1.0)
			if q >= 1.0:
				continue
			var e := q * q * (3.0 - 2.0 * q)
			var y := lerpf(quelle.position.y + i, ziel.position.y + weg.y + ziel.size.y * float(i) / float(n), e)
			var x := lerpf(quelle.position.x, ziel.position.x + weg.x, e) + zuck * 18.0 * sin(q * PI)
			var a := (1.0 - q) * (1.0 if i % 3 == 0 else 1.0 - q)
			var r := Rect2(x, y, lerpf(quelle.size.x, ziel.size.x, e), 1.0)
			ci.draw_texture_rect_region(tex, r, src, Color(1, 1, 1, a))
			if i % 3 == 0 and q > 0.0:
				ci.draw_rect(r, Color(Stil.HOLO_HELL, 0.25 * a * sin(q * PI)))


# ------------------------------------------------------------------ Profil: Brakk-Mode (19.11.)

## Abschnitt „Brakk-Mode“ im Profil – Siege, höchste Stufe, Lieblingsring, häufigster Titel und die
## Übersicht des letzten Siegs zum Nachschauen (BrakkSieg.male_bericht).
var _profil_brakk := false
var _profil_af := "brakk"        # welcher Anführer im Abschnitt Brakk-Mode gezeigt wird


## „Ansicht“ wechselt nur Gesamtübersicht ↔ Brakk-Modus (Pfeiltasten und Rechtsklick ebenso).
func _profil_ansicht_umschalten(_d: int = 0, _maus: bool = false) -> void:
	Ton.spiele(self, "reiter")
	_profil_brakk = not _profil_brakk
	if _profil_brakk and not _profil_helden().has(_profil_af):
		_profil_af = str(_profil_helden()[0])
	_baue()


## „Held“ blättert durch die freigeschalteten Helden des Brakk-Modus (Klick/→ weiter, Rechtsklick/← zurück).
func _profil_held(d: int = 1, _maus: bool = false) -> void:
	var ids := _profil_helden()
	_profil_af = str(ids[posmod(ids.find(_profil_af) + (1 if d > 0 else -1), ids.size())])
	_baue()


func _profil_helden() -> Array:
	var ids: Array = []
	for id: String in Werte.ANFUEHRER_EGO:
		if Anfuehrer.frei(id):
			ids.append(id)
	return ids if not ids.is_empty() else ["brakk"]


## Brakk-Modus-Ansicht in derselben Holo-Tafel – Kacheln Siege, Lieblingsring, häufigster Titel,
## darunter der letzte Sieg (Stufe, Spielzeit, Spielstil, Ringe, Höhepunkte). Den Schaden zeigt der Siegbericht.
func _male_profil_brakk(ci: Control) -> void:
	_profil_rahmen(ci)
	var s := Profil.ego_s(_profil_af)   # je Anführer getrennt (Brakk: die alten Schlüssel)
	var x := TAFEL.position.x + 12.0
	var rechts := TAFEL.end.x - 12.0
	var y := TAFEL.position.y + 12.0
	Stil.holo = true
	Stil.schreibe(ci, Vector2(x, y), tr("Brakk-Modus") + " · " + tr(Anfuehrer.name(_profil_af)), Stil.NORMAL, Color.WHITE)
	Stil.holo = false
	var ring := Profil.brakk_meist("brakk_ringe" + s)
	var titel := Profil.brakk_meist("brakk_titel" + s)
	y = _profil_kacheln(ci, x, rechts, y + 14.0, Stil.GOLD, [
		[tr("SIEGE"), str(Profil.stat("brakk_siege" + s)), Color.WHITE],
		[tr("LIEBLINGSRING"), _ring_kurz(str(BrakkFortschritt.RINGE.get(ring[0], {}).get("name", "–"))) if not ring.is_empty() else "–", Color.WHITE],
		[tr("HÄUFIGSTER TITEL"), tr(str(titel[0])) if not titel.is_empty() else "–", Color.WHITE]])
	# letzter Sieg
	var b: Dictionary = Profil.einstellung("brakk_letzter_sieg" + s, {})
	y = _profil_abschnitt(ci, x, rechts, y + 8.0, tr("Letzter Sieg") + (" · " + str(b.get("datum", "")) if not b.is_empty() else ""), Stil.GOLD)
	if b.is_empty():
		Stil.schreibe(ci, Vector2(x, y + 2.0), tr("Noch kein Sieg mit %s.") % tr(Anfuehrer.name(_profil_af)), Stil.NORMAL, Color(Stil.HOLO_TEXT, 0.6))
	else:
		_profil_letzter_sieg(ci, x, rechts, y, b)
	_male_erfolge(ci)


## Ringname ohne „ring“ (Feuerring → Feuer); in anderen Sprachen ohne „ Ring“.
func _ring_kurz(name: String) -> String:
	return tr(name).trim_suffix(" Ring").trim_suffix("ring")   # sprache: fest (Endungen, keine Anzeigetexte)


## Letzter Sieg: Kacheln Stufe und Spielzeit, Spielstil mit Begründung, Ringe, Höhepunkte (Daten aus BrakkSieg-Bericht).
func _profil_letzter_sieg(ci: Control, x: float, rechts: float, y: float, b: Dictionary) -> void:
	y = _profil_kacheln(ci, x, rechts, y, Stil.GOLD, [
		[tr("STUFE"), str(int(b.get("stufe", 1))), Color.WHITE],
		[tr("LEBEN"), ("%d/%d" % [int(b["leben"]), int(b["max_leben"])]) if b.has("leben") and b.has("max_leben") else "–", Color.WHITE]])
	y += 12.0
	Stil.schreibe(ci, Vector2(x, y), tr("Spielstil"), Stil.KLEIN, Color(Stil.HOLO_TEXT, 0.6))
	Stil.schreibe(ci, Vector2(x + 44.0, y), tr(str(b.get("titel", "?"))), Stil.GROSS, Color.WHITE)
	y += 9.0
	var grund := tr(str(b.get("titel_grund", "")))
	if grund != "":
		Stil.absatz(ci, Vector2(x, y), grund, rechts - x, Stil.KLEIN, Color(Stil.HOLO_TEXT, 0.6))
		y += Stil.absatz_groesse(grund, rechts - x, Stil.KLEIN).y
	y += 9.0
	# Ringe: Name und Stufe in der Ringfarbe, umbrechend
	Stil.schreibe(ci, Vector2(x, y), tr("Ringe"), Stil.KLEIN, Color(Stil.HOLO_TEXT, 0.6))
	var rx := x + 44.0
	var ringe: Array = b.get("ringe", [])
	for e: Array in ringe:
		var ring := str(e[0])
		var text := "%s %d" % [_ring_kurz(str(BrakkFortschritt.RINGE.get(ring, {}).get("name", ring))), int(e[1])]
		var w := Stil.breite(text, Stil.NORMAL)
		if rx + w > rechts and rx > x + 44.0:
			rx = x + 44.0
			y += 11.0
		Stil.schreibe(ci, Vector2(rx, y), text, Stil.NORMAL, Einheit.ABZEICHEN.get(ring, Stil.GOLD))
		rx += w + 8.0
	if ringe.is_empty():
		Stil.schreibe(ci, Vector2(rx, y), tr("keine"), Stil.NORMAL, Color(Stil.HOLO_TEXT, 0.6))
	y += 14.0
	# Höhepunkte
	Stil.schreibe(ci, Vector2(x, y), tr("Höhepunkte"), Stil.KLEIN, Color(Stil.HOLO_TEXT, 0.6))
	y += 11.0
	for h: Array in b.get("hoehepunkte", []):
		if y > TAFEL.end.y - 8.0:
			break
		Stil.schreibe(ci, Vector2(x + 4.0, y), tr(str(h[0])), Stil.KLEIN, Color(Stil.HOLO_TEXT, 0.75))
		Stil.schreibe(ci, Vector2(rechts - Stil.breite(str(h[1]), Stil.NORMAL), y), str(h[1]), Stil.NORMAL, Color.WHITE)
		y += 11.0


## Menü-Oberfläche pixelsauber: Tafelfläche mittig (ganzzahlig in UI-Pixeln), _ui_vp so groß wie die sichtbare Fläche
## mit ganzzahligem Faktor, dann scharf auf die Zielgröße. Bei 1080p (Faktor genau 3) wie früher.
func _ui_anordnen() -> void:
	var k := SichererRand.faktor()
	var s := Stil.UI_SKALA * k                       # UI-Pixel → Spielpixel
	var gesamt := s * Bildflaeche.bildschirm_faktor()   # UI-Pixel → Bildschirmpixel
	var n := maxi(1, floori(gesamt + 0.001))
	var g := Bildflaeche.groesse()
	var ab := (SichererRand.versatz() / s).round()
	_welt.position = ab * s
	_holo.position = ab * s
	_rand = Rect2(-ab, (g / s).floor())
	var vp_g := Vector2i((g / s * n).ceil())
	if _ui_vp.size != vp_g:
		_ui_vp.size = vp_g
		_ui_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	for f: Flaeche in [_holo_bild, _welt_bild]:
		f.position = ab * n
		f.scale = Vector2(n, n)
	_welt_bild.visible = _welt.visible
	_holo_bild.visible = _holo.visible
	_ui_bild.visible = _welt.visible or _holo.visible
	if _welt_bild.modulate != _welt.modulate:
		_ui_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	_welt_bild.modulate = _welt.modulate
	if not _ui_bild.visible:
		_ui_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_ui_bild.position = Vector2.ZERO
	_ui_bild.size = Vector2(vp_g) / n * s
	var rest := gesamt / n
	_ui_bild.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST if is_equal_approx(rest, 1.0) else CanvasItem.TEXTURE_FILTER_LINEAR
	var m := _ui_bild.material as ShaderMaterial
	m.set_shader_parameter("tex_groesse", Vector2(vp_g))
	m.set_shader_parameter("faktor", rest)
