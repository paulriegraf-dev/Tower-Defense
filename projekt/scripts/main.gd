extends Node2D
## Spielablauf: Bauphase -> Welle -> Bauphase ... sowie Eingabe und Anzeige.

enum Phase { BAU, KAMPF, ENDE }

var phase := Phase.BAU
var werkzeug: int = Karte.FREI:     # Karte.FREI = nichts gewählt, sonst WALL / FABRIK / STELLUNG / TURM
	set(neu):
		werkzeug = neu
		if neu != Karte.TURM:
			turm_wunsch = ""   # die Turmwahl gilt nur, solange das Turm-Werkzeug gewählt ist
var budget: int = Werte.START_BUDGET
var leben: int = Werte.START_LEBEN
var welle: int = 1
var sandbox := false                # Übergangsmenü: 5000 Budget, alle Bauwerke ab Runde 1
var _menue: Startmenue
var tutorial: Tutorial = null       # läuft gerade das Tutorial (Sonde 7)? Fragt beim Start des normalen Spiels
var schlussbild: Schlussbild        # Schlussbild, Endtafeln, Export, Revanche (scripts/schlussbild.gd)
var wurf_schleuder: WurfSchleuder            # Wurf-Schleuder der Myriaden (scripts/wurf_schleuder.gd)
var elitewellen: EliteWellen                 # Herausforderung Elitewellen (scripts/elitewellen.gd)
var eliteansage: EliteAnsage                 # Myriaden-Eliten des normalen Spiels ankündigen (scripts/eliteansage.gd)
var energieschild: Energieschild    # Energieschild der Batterie (scripts/energieschild.gd)
var mg_stellung: MgStellung        # MG-Stellung (scripts/mg_stellung.gd)
var paul: PaulModus = null         # Anführer Paul – Koffer, Perks, Goldrausch, Laden (scripts/paul.gd), sonst null
var _sparer_runde := -1           # Runde, die mit ≥ Erfolge.SPARER_BUDGET begann (Erfolg „Deutscher Sparer“)
var namhaft: Namhaft               # namhafte Truppen der Sonde 7 (scripts/namhaft.gd)
var turmfeuer: Turmfeuer            # Feuer der Türme, Magnete, Batterien (scripts/turmfeuer.gd)
var wirtschaft: Wirtschaft          # Zinsen, Beute, Prämien, Nachschub (scripts/wirtschaft.gd)
var turm_pfade: TurmPfade          # Stufe 2 und 3 der Formtürme (scripts/turm_pfade.gd)
var turm_formen: TurmFormen         # die dritten Verwandlungen der Turm-Stufe 4 (scripts/turm_formen.gd)
var turm_stufe4: TurmStufe4         # Turm-Stufe 4 als Wahl (scripts/turm_stufe4.gd)
var truppenturm: Truppenturm        # Truppenturm im Normalmodus (scripts/truppenturm.gd)
var stufenwerk: StufenV2            # Stufen v2 – Wirkungen, Verbund, Besatzung (scripts/stufen_v2.gd); nur mit Experiment aktiv
var partie_start: PartieStart       # Aufbau zu Spielbeginn (scripts/partie_start.gd)
var phantom_partie: PhantomPartie   # Phantom-Modus – Zustand und Ablauf (scripts/phantom_partie.gd)
var phantom_modus := ""             # "" = normales Spiel, "angriff" = du greifst den Bau eines Phantoms an, "verteidigung" = du spielst gegen die Wellen eines Phantoms
var _laufband: Laufband
var nebel: Laufband.Nebel           # Kriegsnebel des Angreifers (nur im Phantom-Modus „Angreifer“)
var _durchgang_sek := 0.0           # Kampfzeit, zu der der laufende Durchgang der Welle begann (für Würfe auf feste Sekunden)
var _profil_kills: Dictionary = {}  # Profil (18.11.): wer in dieser Partie wie viele Gegner besiegt hat
var _wurfziel_fuer: Dictionary = {} # Angriff: dieser Wurf-Trupp wartet auf den Klick für sein Landefeld
var _ende_knoepfe: HBoxContainer
var _btn_menue: Button              # oben rechts: Partie abbrechen und zurück ins Hauptmenü (zweiter Klick bestätigt)
var _abbruch_ms := -100000
var _bezahlt: Dictionary = {}       # Feld -> was in dieser Bauphase dort bezahlt wurde: {"bau", "ausbau", "stufen", "stufen_n"} (wird beim Abreißen voll erstattet)
var _abriss_merk := Karte.KEINE     # teures Bauwerk, das auf den zweiten Rechtsklick wartet
var _abriss_ms := 0
const ABRISS_FRIST_MS: int = 4000   # so lange gilt der erste Rechtsklick auf Fabrik, Batterie oder Turm
const BAU_STAPEL_MAX := 5           # Brakk-Mode – so viele Bauschritte der Bauphase lassen sich mit [Z] zurücknehmen
var _bau_stapel: Array = []         # [{"z": Feld, "typ": Bautyp}], jüngster zuletzt; wird am Wellenstart geleert
var bau_zurueck := BauZurueck.new(self)   # Normalspiel: [Z] nimmt den letzten Bauschritt zurück (bau_zurueck.gd)
var _export_knoepfe: HBoxContainer
var _export_hinweis: Label
var _export_text := ""              # Schlussbild: die Datei, die sich herunterladen / kopieren lässt (Partie oder Phantom)
var _export_name := ""
var _bestaetigung: Control
static var naechster_start := ""    # überlebt den Neustart der Szene: "normal", "liste" oder "angriff:<Datei>"
var sandbox_gegner: Dictionary = {} # Sandbox: Typ -> Anzahl in der nächsten Welle (leer = Welle wie im Spiel)
var sandbox_truppen := 0            # Sandbox: so viele Truppen je Fabrik mehr (oder weniger)
var schilde: Dictionary = {}        # Batterie-Zelle -> {"a": Erdwall, "e": Erdwall, "felder": [Felder dazwischen], "leben": Rest, "max": volle Stärke}
var _schild_fuer := Karte.KEINE     # diese Batterie wartet darauf, dass ihr Schild gezogen wird
var _schild_start := Karte.KEINE    # erster Erdwall beim Ziehen des Schilds
var _rauch_abkling: Dictionary = {}

var karte: Karte
var effekte: Effekte
var figuren: Node2D
var turmbilder := {}               # neue Grafik: Turm-Zelle -> TurmBild (y-sortiert zwischen den Figuren)
var hd: HdAnsicht = null           # HD-2D-Ansicht (Grafik „HD-2D“)
var ego: EgoModus = null           # Ego-Sicht mit Brakk [G] (Prototyp)
var brakk_modus := false:           # Brakk-Mode – Extra-Modus aus dem Startmenü: Ego-Sicht mit Brakk ab Runde 1
	set(neu):
		brakk_modus = neu
		# im Brakk-Mode bauen alle Helden nach Brakks Regeln (Werte.af); die Bauleiste folgt
		if Werte.bau_wie_brakk != neu:
			Werte.bau_wie_brakk = neu
			if _hud != null and is_instance_valid(_hud):
				_hud.baue_kacheln()
const BRAKK_GEGNER_MAL := 1.98         # Brakk-Mode – so viele Gegner wie sonst mal … (19.11.: 10 % weniger, vorher 2,2)
const BRAKK_LEBEN_JE_RUNDE := 0.06      # … und je Runde zusätzlich so viel mehr Leben
const BRAKK_ABSTAND_MAL := 0.5             # Gegner eines Trupps starten dichter …
const BRAKK_PAUSE_MAL := 0.6               # … und zwischen zwei Trupps vergeht weniger Zeit
const BRAKK_FABRIK_PROZENT := 10.0         # Brakk-Mode – jede weitere Fabrik nur 10 % teurer (sonst 25 %), für mehrere Ring-Standorte
const BRAKK_STUFE1_LEBEN := 1.2           # Brakk-Mode – Truppen ab Fabrik-Stufe 1 mit +20 % Leben (statt dritter Truppe)
const BRAKK_GEL_FELD_SCHADEN := 0.75      # Truppen im Gel-Feld machen 25 % weniger Schaden
var _brakk_praemie := 0.0                # Bruchteile der gedrittelten Prämie
var szenario_editor: SzenarioEditor = null   # Szenario-Editor (Startmenü → Sandbox → Szenario bauen)
var order24: Order24 = null   # Brakk-Mode „Rogue“ – Order 24 (scripts/order24.gd)
var brakk_geschosse: BrakkGeschosse = null   # Brakk-Mode – Schüsse auf Brakk als echte Geschosse (setzt die Ego-Sicht)
var gegner: Array[Gegner] = []
var einheiten: Array[Einheit] = []
var ausgang := ""                 # 9b: "sieg" oder "niederlage", sobald die Partie zu Ende ist (Labor, Replay, Tests)
var endkampf := false               # letzte Runde: Gegner ohne Ende, Sieg durch Zerstören des HQ
var zonenbauten: Array[Zonenbau] = []   # HQ und Schleudern in der Zone des Gegners
var hq: Zonenbau
var fabriken: Dictionary = {}       # Zelle -> {"timer": float, "einheiten": Array, "typ": String}

var _welle: Dictionary = {}
var _schlange: Array = []           # Trupps, die in dieser Welle noch kommen (je eine Liste von Gegnertypen)
var _trupp: Array = []              # Mitglieder des Trupps, der gerade herauskommt
var _start_zelle := Werte.START_ZELLE   # Startfeld der laufenden Welle
var _erstes_ziel := 0               # erstes Routenziel der laufenden Welle
var _gefahr_je: Dictionary = {}     # Radius -> Felder nahe an Gegnern (Zwischenspeicher für einen Frame)
var _gefahr_stand := -1
var _zins_felder: Array[ColorRect] = []
var _lbl_zins: Label
var _lbl_zins_titel: Label
var _wurf_schlange: Array = []      # Würfe dieser Welle: {"typen", "nach", "wenn"}
var _pausen: Array = []             # zu _schlange: Sekunden mehr/weniger Pause vor dem Trupp
var _ausgaenge: Array = []          # zu _schlange: Ausgang je Trupp (nur Phantom-Modus)
var _locker: Array = []             # zu _schlange: lockere Formation je Trupp (17.11.)
var _dicht: Array = []              # zu _schlange: gemeinsam losgehen (3.12., Wellen v2)
var _formen: Array = []             # zu _schlange: Aufstellung je Trupp (formation.gd)
var _eliten: Array = []             # zu _schlange: Typ, der in dem Trupp als Myriaden-Elite kommt (3.12.)
var _elite_gesetzt := false         # in diesem Trupp ist die Elite schon da
var _zange_partner: Array = []      # der vorige Trupp wartet in der Zone auf diesen (Zange); beide gehen zusammen los
var _trupp_nr := 0                  # so viele Lauf-Trupps dieses Durchgangs sind schon unterwegs
var _durchgang := 0                 # letzte Runde: der wievielte Durchgang der Welle
var _wurf_nahe := Vector2.INF       # der nächste Wurf landet hier in der Nähe (Zange am Belagerungsturm)
var _abgesetzt: Dictionary = {}     # Belagerungsturm -> so viele Myr-Drohnen hat er schon abgesetzt
var _wurf_aktiv: Array = []         # der Trupp, der gerade fliegt (Rest)
var _wurf_sofort := false           # ein Belagerungsturm hat angedockt: der nächste Wurf fliegt sofort ...
var _wurf_meiden := Vector2.INF     # ... und weit weg von ihm
var variante := 0                   # ab Werte.WELLEN_VARIANTEN_AB: welche der zwei Wellen-Varianten kommt
# Bauprotokoll: was in welcher Runde gebaut wurde und wie die Runde ausging (für das Nachspielen und Auswerten)
var protokoll_an := true
var _protokoll: Dictionary = {}
var _protokoll_datei := ""
var _kampf_tick := 0                # 9a: Bilder (feste Schrittweite) seit Wellenstart; Eingaben mitten in der Welle tragen ihn im Protokoll
var _runde_start_ms := 0
var _leben_vor_runde := 0
var zins_runde := {}   # Zinsen am Ende der laufenden Runde {"zins", "leck", "eigene", "alle"}; {} = noch keine Abrechnung
var beute := 0         # in der laufenden Welle gesammelte Prämien, noch nicht ausgezahlt (PRAEMIE_AM_ENDE)
## Einnahmen der laufenden bzw. letzten Welle (fürs Labor): „beute“ = ausgezahlt bzw. sofort gutgeschrieben.
var runde_geld := {"beute": 0, "beute_abzug": 0, "rundenwert": 0}
var beute_zahlen: BeuteZahlen = null   # die „+n“ über besiegten Gegnern (entsteht beim ersten Mal)
var _cp_verloren := 0
var _spielzeit := 0.0                # läuft nur im Kampf (für Feuerteam und Brandfelder)
var _lexikon: Lexikon                # Übersicht über Gegner, Truppen und Bauten [I]
var _nachschlag: Nachschlag          # Nachschlagekarte mit Formationen [H]
var _fabrikmenue: Fabrikmenue        # Tafel an der angeklickten Fabrik: Truppe wählen, Upgrades kaufen
var _nachspiel := 0.0               # Sekunden, die nach dem letzten Gegner noch für die Rückeroberung liefen
var _kampf_sek := 0.0               # Spielzeit seit Rundenbeginn
var weg_info: Array = [0, 0, 0]      # zuletzt angezeigter Gegnerweg [Felder, Umweg, unter Beschuss]
var _im_flug := 0                   # geworfene Hunde, die noch in der Luft sind
var _tempo_faktor := 1.0            # 1, 2 oder 3 (Taste F schaltet weiter), wird mit Werte.SPIELTEMPO multipliziert
var _spawn_in := 0.0
var turm_ueberladen: Dictionary = {}  # Brakk-Mode, Irrtürmer – Turm-Zelle -> [Ende (ms), Faktor]: feuert so lange schneller
var _lazarett_genutzt: Dictionary = {}  # Heilturm mit Feldlazarett: Zahl der Geretteten in dieser Runde
var _instand_zeit: Dictionary = {}      # lahmgelegter Turm -> Sekunden unter einem Heilturm mit Instandsetzung
var _meldung := ""
var _meldung_zeit := 0.0

var _lbl_status: Label
var _lbl_vorschau: Label
var _lbl_hinweis: Label
var _hinweis_grund: ColorRect
var _knoepfe: Dictionary = {}       # Werkzeug -> Button
var _btn_start: Button
var _btn_tempo: Button
var _neu_grund: ColorRect           # Ansage "Neu in dieser Runde"
var _lbl_neu: Label
var _hud: CanvasLayer                # neue Oberfläche (scripts/ui/hud.gd, 16.11.): Inseln und Konsole
var _auswahl: Einheit               # angeklickte Einheit (zeigt ihre Reichweite)
var _ende: Control
var _ende_text: Label
var _tafel: EndTafel   # Sieg, Niederlage, Phantom-Ende (scripts/ui/end_tafel.gd)
var _einblendung: Einblendung   # Rundenabrechnung und Banner (scripts/ui/einblendung.gd)
var _meldung_art := ""   # "geld", "ereignis" oder "" – färbt die Meldung im HUD
var _durch_typen: Dictionary = {}   # welche Gegnertypen in dieser Partie die Basis erreicht haben (Niederlage-Tafel)


func _ready() -> void:
	Werte.bau_wie_brakk = brakk_modus   # statisch – sonst gölte es aus der vorigen Partie weiter
	Ton.knoepfe(get_tree())   # Klick, Überfahren und „gesperrt“ für alle Knöpfe
	Leistung.pruefe(get_tree())   # nur mit dem Entwicklercode
	Bildflaeche.einrichten(self)   # Seitenverhältnis begrenzen (aspect expand bis 21:9 bzw. 4:3)
	HandyLeistung.anwenden()   # am Handy: Bildrate 30/60 (Einstellung)
	if not get_tree().node_added.is_connected(ShaderHalter.neu) and OS.get_environment("TD_OHNE_HALTER") == "":
		get_tree().node_added.connect(ShaderHalter.neu)   # Shader kurzlebiger Effekte nicht freigeben (Browser-Hänger je Schuss)
	Ruckelwaechter.pruefe(get_tree())   # Hänger-Test, nur mit TD_RUCKEL
	WebMess.pruefe(get_tree(), self)   # Browser-Messung (?mess=<szene>): gleich in einen Modus (web_mess.gd)
	Zufall.neue_partie()   # 9a: Samen der Partie, bevor Karte und Checkpoints gewuerfelt werden
	Gegner._einschuss.clear()   # 9a: statisch – sonst zählen Treffer der vorigen Partie in dieser mit
	Profil.uhr_neu()   # Spielzeit dieser Partie (bucht den Rest der vorigen)
	Profil.web_anschliessen()
	herausforderung = Werte.herausforderung   # vom Startmenü (überlebt den Neustart der Szene)
	TafelKlick.einrichten(self)
	if Touch.noetig():
		add_child(Touch.new())   # Handy/Tablet – lange drücken = Rechtsklick, zwei Finger = Zoom, Hinweis bei Hochkant
	Ladebild.fertig.call_deferred()   # läuft gerade ein Ladebild, darf es jetzt voll laufen und ausblenden
	Werte.lade_einstellungen()
	if naechster_start == "editor":
		SzenarioEditor.uebernimm()   # der Entwurf ist die Karte – vor dem Aufbau der Karte
	budget = Werte.START_BUDGET   # erst jetzt steht die Karte fest (Regelpaket eines Szenarios)
	leben = Werte.START_LEBEN
	# Vollbild wie eingestellt (Standard an; das Projekt startet schon im Vollbild)
	var ist_voll := DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
	if Werte.vollbild != ist_voll and not OS.has_feature("web"):   # Web – nie beim Laden (werte.gd)
		Werte.setze_vollbild(Werte.vollbild)
	_start_zelle = Werte.START_ZELLE   # Kartengröße steht erst jetzt fest
	karte = Karte.new()
	karte.spiel = self   # die Karte fragt nach den Startfeldern der Welle (weg_quellen)
	add_child(karte)
	var schatten := Schatten.new()
	schatten.spiel = self
	karte.add_child(schatten)
	karte.zerstoert.connect(_bei_zerstoert)
	karte.ausgefallen_ist.connect(_bei_ausfall)
	held_aura = HeldAura.new()   # Held des Normalmodus: Aura und Zielhilfen liegen unter den Figuren
	held_aura.einrichten(self)
	add_child(held_aura)
	held_steuerung = HeldSteuerung.new()
	held_steuerung.spiel = self
	add_child(held_steuerung)
	figuren = Node2D.new()
	figuren.y_sort_enabled = true
	add_child(figuren)
	effekte = Effekte.new()
	add_child(effekte)
	var marken := Laufband.Marken.new()
	marken.spiel = self
	add_child(marken)
	nebel = Laufband.Nebel.new()
	nebel.spiel = self
	add_child(nebel)   # über Karte, Figuren und Effekten
	phantom_partie = PhantomPartie.new()   # Phantom-Modus als eigener Knoten
	phantom_partie.spiel = self
	add_child(phantom_partie)
	partie_start = PartieStart.new()   # Aufbau zu Spielbeginn als eigener Knoten
	partie_start.spiel = self
	add_child(partie_start)
	turmfeuer = Turmfeuer.new()   # Turmfeuer als eigener Knoten
	turmfeuer.richte_ein(self)
	add_child(turmfeuer)
	wirtschaft = Wirtschaft.new()
	wirtschaft.richte_ein(self)
	add_child(wirtschaft)
	turm_pfade = TurmPfade.new()
	add_child(turm_pfade)
	turm_pfade.richte_ein(self)
	turm_formen = TurmFormen.new()
	add_child(turm_formen)
	turm_formen.richte_ein(self)
	turm_stufe4 = TurmStufe4.new()
	add_child(turm_stufe4)
	turm_stufe4.richte_ein(self)
	truppenturm = Truppenturm.new()
	add_child(truppenturm)
	truppenturm.richte_ein(self)
	stufenwerk = StufenV2.new()
	stufenwerk.richte_ein(self)
	add_child(stufenwerk)
	mg_stellung = MgStellung.new()   # MG-Stellung als eigener Knoten
	mg_stellung.richte_ein(self)
	add_child(mg_stellung)
	namhaft = Namhaft.new()
	namhaft.richte_ein(self)
	add_child(namhaft)
	energieschild = Energieschild.new()   # Energieschild als eigener Knoten
	energieschild.richte_ein(self)
	add_child(energieschild)
	wurf_schleuder = WurfSchleuder.new()   # Würfe als eigener Knoten
	wurf_schleuder.richte_ein(self)
	add_child(wurf_schleuder)
	elitewellen = EliteWellen.new()   # Elitewellen
	elitewellen.richte_ein(self)
	add_child(elitewellen)
	eliteansage = EliteAnsage.new()
	eliteansage.richte_ein(self)
	add_child(eliteansage)
	schlussbild = Schlussbild.new()   # Schlussbild als eigener Knoten
	schlussbild.spiel = self
	add_child(schlussbild)
	Engine.time_scale = Werte.SPIELTEMPO
	_aktualisiere_zone()
	karte.cp_aktiv = Werte.plan_runde(welle) >= Werte.CHECKPOINTS_AB_WELLE
	karte.zeige_schwachstelle = Werte.plan_runde(welle) >= Werte.SPRENGER_AB_WELLE
	setze_kartenmauern()   # vorgebaute Erdwälle der Karte (aktualisiert auch den Weg)
	_beginne_protokoll()
	_baue_hud()
	var start := naechster_start
	naechster_start = ""
	PhantomPartie.offene_abbrueche_senden()   # Abbruch-Meldungen, die ein geschlossener Tab nicht mehr losbekam
	if start in ["normal", "sandbox", "tutorial", "brakk"] or start.begins_with("verteidigt:") or start.begins_with("angriff:"):
		phantom_partie.verwirf_offenen_lauf()   # ein anderes Spiel beginnt – ein offener Phantom-Lauf ist verloren
	if start == "normal":
		_spiel_nach_regeln()   # Neustart vom Schlussbild: gleich ins normale Spiel, ohne Menü (20.11.: oder Brakk-Mode laut Karte)
	elif start == "sandbox":
		_menue_gewaehlt(true)   # aus dem Startmenü, nach dem Wechsel der Kartengröße
	elif start == "tutorial":
		_tutorial_gewaehlt()
	elif start == "brakk":
		_brakk_modus_gewaehlt()
	elif start == "fortsetzen":
		_lade_zwischenstand()
	elif start == "editor":
		szenario_editor = SzenarioEditor.new()
		add_child(szenario_editor)
		szenario_editor.einrichten(self)
	elif start.begins_with("verteidigt:"):
		phantom_partie.starte_verteidigung(start.trim_prefix("verteidigt:"))
	elif start.begins_with("angriff:"):
		phantom_partie.starte_angriff(start.trim_prefix("angriff:"))
	elif DisplayServer.get_name() != "headless" and OS.get_environment("TD_OHNE_MENUE") == "":
		_menue = Startmenue.new()
		_menue.spiel = self
		add_child(_menue)
		_menue.gewaehlt.connect(_menue_gewaehlt)
		_menue.phantom_gewaehlt.connect(_phantom_gewaehlt)
		_menue.tutorial_gewaehlt.connect(_tutorial_gewaehlt)
		_menue.brakk_gewaehlt.connect(_brakk_modus_gewaehlt)
		_menue.uebersicht_gewaehlt.connect(func(): _lexikon.visible = true)
		if not _menue.musik_wartet():   # im Web startet die Musik erst mit dem Klick ins Titelbild
			Musik.spiele(get_tree(), "menue")
		if start == "liste":
			_menue.zeige_phantome("verteidigung")
	if _menue == null:
		Musik.spiele(get_tree(), "ingame")
	if start == "" and _menue == null and OS.get_environment("TD_PHANTOM") != "":
		phantom_partie.starte_angriff(OS.get_environment("TD_PHANTOM"))   # für Testläufe ohne Menü
	elif start == "" and _menue == null and OS.get_environment("TD_PHANTOM_V") != "":
		phantom_partie.starte_verteidigung(OS.get_environment("TD_PHANTOM_V"))


## Im Fenster überlappen Schriften – einmal je Sitzung beim Spielstart auf Vollbild hinweisen.
static var _vollbild_tipp_gezeigt := false

func _vollbild_tipp() -> void:
	if _vollbild_tipp_gezeigt or Werte.vollbild or Touch.ohne_maus() or DisplayServer.get_name() == "headless":
		return
	if DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN:
		return
	_vollbild_tipp_gezeigt = true
	melde(tr("Tipp: [F11] schaltet Vollbild – im Fenster wird es eng."), 6.0)


func _menue_weg() -> void:
	Musik.spiele(get_tree(), "ingame")
	_vollbild_tipp.call_deferred()
	if _menue != null:
		phantom_partie.verwirf_offenen_lauf()   # aus dem Menü in ein anderes Spiel – ein offener Phantom-Lauf ist verloren
		_menue.queue_free()
		_menue = null


func _menue_gewaehlt(mit_sandbox: bool) -> void:
	sandbox = mit_sandbox
	if sandbox:
		_setze_anfuehrer("brakk")   # Sandbox mit Brakk
		_experimente_ein()
		budget = 999999
		_protokoll["sandbox"] = true
		sandbox_cp_route(true)
		melde(tr("Sandbox: unendlich Budget, alle Bauwerke freigeschaltet."), 5.0)
		_nachschub()   # nur mit Economy-Modell
	else:
		_spiel_nach_regeln()   # das Tutorial hat im Basislager ein eigenes Gebäude (Übungsplatz); 20.11.: Modus laut Karte
	_menue_weg()


## Übungsplatz im Basislager: normales Spiel, Sonde 7 erklärt gleich Schritt für Schritt.
func _tutorial_gewaehlt() -> void:
	Werte.setze_anfuehrer("brakk")   # das Tutorial läuft immer mit Brakk
	_normales_spiel(true)   # Regeln des Normalmodus (Economy B2 mit Nachschub, Stufen v2) – das Tutorial zeigt das echte Spiel
	tutorial = Tutorial.new()
	tutorial.spiel = self
	add_child(tutorial)
	tutorial._starte()
	_menue_weg()


## Normales Spiel (auch gegen ein Angriffs-Phantom): Die Basis steht jede Partie woanders.
func _normales_spiel(mit_nachschub: bool = true) -> void:
	_setze_anfuehrer(Werte.anfuehrer)   # vom Startmenü gewählt (oder vom Szenario vorgegeben)
	if mit_nachschub and phantom_modus != "angriff" and not brakk_modus:
		_experimente_ein()   # nur das Normalspiel – nie Brakk-Mode/Befehl 24 oder Tutorial; 30.11.: auch die Phantom-Verteidigung (Standardregeln)
	elif brakk_modus:
		Werte.brakk_zins_ein()   # Brakk-Modus Classic: Zinsen wie im Normalmodus
	partie_start.kartenbauten()      # vorgebaute Türme/Fabriken eines Szenarios
	_herausforderung_einrichten()   # vor der Basis – die fertige Mauer steht zuerst
	if herausforderung == "mauern_fest":
		setze_basis(Werte.BASIS_ZELLE)   # am Ende des Labyrinths, damit die Gegner die ganze Mauer ablaufen
	elif Werte.BASIS_ZUFALL and not Werte.KARTE_BASIS_FEST:
		stelle_basis("ueberall")
	partie_start.alarmstart()   # Formation aus [H] mit Fabriken und Stellungen, angesprengt
	partie_start.startlage()
	partie_start.zeige_einfuehrung()
	if mit_nachschub:
		_nachschub()   # Runde 1, falls ein Economy-Modell ihn ab dort gibt
	if SzenarioEditor.testet and SzenarioEditor.test_runde > 1 and Werte.modus() != "rogue":
		# „Testen ab Runde X“ – dorthin springen, mit dem Geld der Runden davor
		var nr := mini(SzenarioEditor.test_runde, Werte.LETZTE_RUNDE)
		for r_ in range(1, nr):
			budget += einkommen(Werte.wellen_bonus(r_))
		_setze_runde(nr)
		_protokoll["sandbox_sprung"] = true
		melde(tr("Test ab Runde %d.") % nr, 4.0)
	_starte_bauzeit()   # auch schon in Runde 1
	if bool(Werte.KARTE_REGELN.get("sofort", false)) and phantom_modus == "":
		starte_welle.call_deferred(true)   # Alarmstart – die erste Welle läuft gleich
		partie_start.trupp_unterwegs.call_deferred()   # ein Trupp ist schon mitten auf dem Weg


## Stufen v2 / 30.11.: die Regeln des Normalmodus (Standard B2 + Stufen v2, Abweichungen nur aus dem Labor) einschalten.
func _experimente_ein() -> void:
	var vorher := Werte.START_BUDGET
	Werte.experimente_ein()
	if Werte.START_BUDGET != vorher:
		budget = Werte.START_BUDGET   # ein Modell, das erst jetzt geladen wurde, bringt sein eigenes Startgeld mit
	_protokoll["regeln"] = Werte.regeln_stand()   # Nachspielen und Phantom kennen so die Regeln der Partie
	if Werte.experiment_aktiv():
		_protokoll["experiment"] = Werte.experimente_stand()
		melde(tr("Experiment an – diese Partie zählt nicht: kein Phantom, keine Rangliste, kein Profil, keine Erfolge."), 7.0)


## Normales Spiel oder – wenn das Regelpaket der Karte es sagt – der Brakk-Mode (Ego-Sicht).
func _spiel_nach_regeln() -> void:
	if Werte.modus() == "rogue":
		_order24_gewaehlt()
	elif Werte.modus() == "brakk":
		_brakk_modus_gewaehlt()
	else:
		_normales_spiel()


# Startlage, Alarmstart/Formation, Szenario-Bauten, Einführung und „Trupp unterwegs“
# wohnen in scripts/partie_start.gd (`partie_start`).


## Vorgebaute Erdwälle der Karte hinstellen (ausbaubar, nicht abreißbar). `felder` leer = die der Karte.
func setze_kartenmauern(felder: Array[Vector2i] = Werte.MAUERN, nicht_unter_brakk: bool = false) -> void:
	var brakk_feld: Vector2i = karte.zelle_bei(kommandant.position) if nicht_unter_brakk and kommandant != null else Karte.KEINE
	for z: Vector2i in felder:
		if karte.ist_frei(z) and not karte.ist_basis(z) and not karte.checkpoints.has(z) and z != brakk_feld:
			karte.setze(z, Karte.WALL)
		if karte.inhalt(z) == Karte.WALL:
			karte.fest[z] = true
	karte.aktualisiere_pfad()


# ------------------------------------------------------------ Phantom-Modus
# Der Phantom-Modus (Verteidigung, Angriff, Ersatz-Phantome, Wertung) wohnt in
# scripts/phantom_partie.gd (`phantom_partie`). Hier bleiben nur der Anschluss ans Startmenü und _setze_stand,
# den auch Szenario-Editor, Order 24 und der Zwischenstand nutzen.

func _phantom_gewaehlt(art: String, pfad: String) -> void:
	_menue_weg()
	if art == "verteidigung":
		phantom_partie.starte_angriff(pfad)
	else:
		phantom_partie.starte_verteidigung(pfad)


## Stellt einen Bau im Format von Phantom._stand hin (Runde eines Phantoms oder Zwischenstand).
func _setze_stand(stand: Dictionary) -> void:
	_schliesse_fabrikmenue()
	for z: Vector2i in karte.feld.keys():
		karte.entferne(z)
	fabriken.clear()
	schilde.clear()
	turmfeuer.abkling.clear()
	stufenwerk.raeume_auf()
	turm_stufe4.runde_ende()
	turm_pfade.runde_ende()
	truppenturm.runde_ende()
	var ausbauten := {"stellung": Karte.STELLUNG, "turm": Karte.TURM, "tor": Karte.TOR, "spiegel": Karte.SPIEGEL, "magnet": Karte.MAGNET}
	for w: Array in stand["waelle"]:
		karte.setze(Vector2i(int(w[0]), int(w[1])), Karte.WALL)
		if w.size() > 3 and bool(w[3]):
			karte.panzer[Vector2i(int(w[0]), int(w[1]))] = true
	# Tore und Stellungen zuerst, Türme zuletzt: ein Turm sucht sich seine Stützen unter den fertigen Erdwällen
	for durchgang in 2:
		for w: Array in stand["waelle"]:
			var art := str(w[2])
			if art != "" and (art == "turm") == (durchgang == 1):
				# gespeicherte Turmart (Feld 8); ältere Stände ohne sie: die Form entscheidet
				karte.baue_aus(Vector2i(int(w[0]), int(w[1])), ausbauten[art], str(w[7]) if art == "turm" and w.size() > 7 else "")
				if art == "turm" and w.size() > 5 and int(w[5]) > 1:
					karte.turm_stufe[Vector2i(int(w[0]), int(w[1]))] = int(w[5])
					if w.size() > 6 and str(w[6]) != "":
						karte.turm_faehigkeit[Vector2i(int(w[0]), int(w[1]))] = Werte.pp_pfad(str(w[6])) if str(karte.turm_art.get(Vector2i(int(w[0]), int(w[1])), "")) == "pliplop" else Werte.turm_faehigkeit(str(w[6]))   # alte PliPlop-Pfade umgedeutet
					if w.size() > 8 and int(w[5]) >= 4 and str(w[8]) != "":   # Feld 9 = Stufe-4-Verwandlung (fehlt = altes Wertepaket)
						karte.turm_stufe4[Vector2i(int(w[0]), int(w[1]))] = str(w[8])
				if art == "turm" and w.size() > 9 and str(w[9]) in ["true", "1", "1.0", "2", "2.0", "3", "3.0"]:   # Feld 10 = Werkstatt-Pilot (fehlt = ohne); 8.12.: Stufe 1..3
					karte.turm_werkstatt[Vector2i(int(w[0]), int(w[1]))] = 1 if str(w[9]) == "true" else int(float(str(w[9])))
				if art == "turm" and w.size() > 10 and str(w[10]).contains(":"):   # Feld 11 = PliPlop-Nebenpfad „pfad:stufe“
					var nt := str(w[10]).split(":")
					karte.pp_neben[Vector2i(int(w[0]), int(w[1]))] = {"pfad": Werte.pp_pfad(nt[0]), "stufe": clampi(int(nt[1]), 1, Werte.PLIPLOP_NEBEN_MAX)}
				if art == "turm" and w.size() > 11 and int(w[11]) > 0:   # Feld 12 = was der PliPlop gekostet hat
					karte.pp_preis[Vector2i(int(w[0]), int(w[1]))] = int(w[11])
				if art == "turm" and w.size() > 13 and not Werte.turm_stufe_2_eintrag(str(karte.turm_art.get(Vector2i(int(w[0]), int(w[1])), "")), str(w[13])).is_empty():   # Feld 14 = Stufe-2-Wahl (fehlt = altes festes Paket)
					karte.turm_wahl2[Vector2i(int(w[0]), int(w[1]))] = str(w[13])
				if art == "turm" and w.size() > 12 and (w[12] as Array).size() == 2:   # Feld 13 = Ziel des Laserzauns (fehlt = automatisch)
					karte.zaun_ziel[Vector2i(int(w[0]), int(w[1]))] = Vector2i(int(w[12][0]), int(w[12][1]))
				if art == "stellung" and w.size() > 6 and int(w[5]) > 1:   # MG-Stellung – Stufe und Wahlen
					var mz := Vector2i(int(w[0]), int(w[1]))
					karte.mg_stufe[mz] = int(w[5]) - 1
					karte.mg_wahl[mz] = Array(str(w[6]).split("|", false))
				if art == "magnet" and w.size() > 4 and (w[4] as Array).size() == 2:
					karte.magnet_richtung[Vector2i(int(w[0]), int(w[1]))] = Vector2i(int(w[4][0]), int(w[4][1]))
	truppenturm.deute_um()   # Truppentürme aus der Zeit vor den drei Pfaden
	for f: Dictionary in stand["fabriken"]:
		var z := Vector2i(int(f["x"]), int(f["y"]))
		var stufe := int(f.get("stufe", 0))
		karte.setze(z, Karte.FABRIK)
		fabriken[z] = {"timer": 0.0, "einheiten": [], "typ": str(f["einheit"]), "stufe": stufe}
		karte.fabrik_typ[z] = str(f["einheit"])
		if stufe > 0:
			karte.fabrik_stufe[z] = stufe
		if f.has("faehigkeit"):
			fabriken[z]["faehigkeit"] = str(f["faehigkeit"])
		if f.has("ziel"):
			fabriken[z]["ziel"] = str(f["ziel"])
		if f.has("wahl2"):
			fabriken[z]["wahl2"] = str(f["wahl2"])   # Stufen v2
		if bool(f.get("plus_truppe", false)):
			fabriken[z]["plus_truppe"] = true   # Sonde 7: +1 Truppe
		if str(f["einheit"]) == "pilot":
			Werte.batterie_umdeuten(fabriken[z])   # alte feste Batterie-Stufen → Pfade
			karte.fabrik_stufe.erase(z)
			if int(fabriken[z]["stufe"]) > 0:
				karte.fabrik_stufe[z] = int(fabriken[z]["stufe"])
		for schluessel: String in ["stellungen", "tuerme"]:
			if f.has(schluessel):
				var liste: Array = []
				for s in f[schluessel]:
					liste.append(Vector2i(int(s[0]), int(s[1])))
				fabriken[z][schluessel] = liste
	for g: Array in stand.get("generatoren", []):
		var gz := Vector2i(int(g[0]), int(g[1]))
		var gp := Vector2i(int(g[2]), int(g[3]))
		karte.generator_paar[gz] = gp
		karte.generator_paar[gp] = gz
		karte.setze(gz, Karte.GENERATOR)
		karte.setze(gp, Karte.GENERATOR)
	for b: Dictionary in stand["batterien"]:
		var z := Vector2i(int(b["x"]), int(b["y"]))
		var pz := Vector2i(int(b["px"]), int(b["py"]))
		karte.setze(z, Karte.BATTERIE)
		karte.paar[z] = pz
		karte.paar[pz] = z
		if b.has("tx"):   # zweites Batteriefeld (ältere Stände ohne)
			karte.setze_batterie_teil(z, Vector2i(int(b["tx"]), int(b["ty"])))
		if int(b.get("stufe", 0)) > 0:
			karte.fabrik_stufe[z] = int(b["stufe"])
		if b.has("schild") and (b["schild"] as Array).size() >= 4:   # alte Aufnahmen (ein Schildfeld) fallen weg
			energieschild.lege_schild(z, Vector2i(int(b["schild"][0]), int(b["schild"][1])), Vector2i(int(b["schild"][2]), int(b["schild"][3])))
	karte.repariere_alles()
	karte.aktualisiere_pfad()


# ------------------------------------------------------------ Profil und Online-Pool (18.11.)

# ------------------------------------------------------------ Herausforderungen (18.11.)
## Startmenü → Herausforderungen: "" (keine), "keine_fabriken", "doppelt", "mauern_fest" (Liste in Werte.HERAUSFORDERUNGEN).
## Zählt nicht für Rangliste und Phantome; Erfolge zählen. Setzt das Startmenü (auch bei jedem anderen Modus, dann "").
var herausforderung := ""


## Alle Bauwerke frei (sonst gibt es in Runde 1 nur Fabriken)?
func alles_frei() -> bool:
	return sandbox or brakk_modus or Werte.plan_runde(welle) >= Werte.WAELLE_AB_WELLE or herausforderung in ["keine_fabriken", "mauern_fest"]   # Brakk-Mode – alles ab Runde 1 (5 Gratis-Erdwälle je Runde)


## Bauwerke, die eine Karte (Regelpaket „bauten“, Szenario-Editor) einzeln sperren kann: Werkzeug -> [Schlüssel, Name].
const BAUTEN := {
	Karte.FABRIK: ["fabrik", "Fabrik"], Karte.WALL: ["wall", "Erdwall"], Karte.STELLUNG: ["stellung", "Stellung"],
	Karte.TURM: ["turm", "Turm"], Karte.GENERATOR: ["generator", "Schildgenerator"], Karte.BATTERIE: ["batterie", "Batterie"],
	Karte.TOR: ["tor", "Tor"], Karte.PANZER: ["panzer", "Panzerung"], Karte.KOMMANDANT: ["kommandant", "Brakk"],
}


## Grund, warum die Herausforderung (oder die Karte) dieses Bauwerk verbietet ("" = erlaubt).
func herausforderung_sperrt(typ: int) -> String:
	if BAUTEN.has(typ) and not Werte.baut_erlaubt(str(BAUTEN[typ][0])):
		return tr("Auf dieser Karte gesperrt: %s.") % tr(str(BAUTEN[typ][1]))
	if herausforderung == "keine_fabriken" and typ == Karte.FABRIK:
		return tr("Herausforderung „Keine Fabriken“: Fabriken sind gesperrt – Türme, Batterien und Brakk gehen.")
	if herausforderung == "mauern_fest" and typ == Karte.WALL:
		return tr("Herausforderung „Mauern fest“: Die Mauer steht schon – bau Türme, Stellungen und Tore darauf.")
	return anfuehrer_sperrt(typ)


## Was der Anführer nicht erlaubt ("" = erlaubt): gesperrte Bauwerke, Höchstzahl Fabriken, Figur auf Slot [8].
## Für Brakk greift nichts davon.
func anfuehrer_sperrt(typ: int) -> String:
	var wer := tr(Anfuehrer.name(Werte.anfuehrer))
	if typ == Karte.KOMMANDANT and Werte.figur() != "brakk" and not Werte.FIGUREN.has(Werte.figur()):   # Sonde 7 und Irrtürmer haben ihre Figur
		return tr("Figur folgt: Die Figur von %s kommt noch.") % wer
	if BAUTEN.has(typ) and Werte.af_gesperrt(str(BAUTEN[typ][0])):
		return tr("%s: %s gesperrt.") % [wer, tr(str(BAUTEN[typ][1]))]
	if typ == Karte.FABRIK and Werte.max_fabriken() > 0 and _normale_fabriken() >= Werte.max_fabriken():
		return tr("%s: höchstens %d Fabriken.") % [wer, Werte.max_fabriken()]
	return ""


## Anführer der Partie festlegen (Werte.anfuehrer) – ein Szenario kann ihn vorgeben (Regelpaket „anfuehrer“,
## leer = frei wählbar). Steht auch im Protokoll (Phantome) und setzt das Startleben des Anführers.
func _setze_anfuehrer(id: String) -> void:
	var vorgabe := str(Werte.KARTE_REGELN.get("anfuehrer", ""))
	Werte.setze_anfuehrer(vorgabe if vorgabe != "" else id)
	_protokoll["anfuehrer"] = Werte.anfuehrer
	_merke_code()
	leben = Werte.start_leben()
	# Vorgabe Paul: „Perks von Irrtürmer, aber Sonde 7 oder Brakk als Held“ – die Bauleiste entstand schon vor der Wahl im
	# Startmenü – mit dem Anführer der vorigen Partie (Figur [8], PliPlop, Truppenturm, MG-Nest). Jetzt neu aufbauen.
	if _hud != null and is_instance_valid(_hud):
		_hud.baue_kacheln()


## Anführer nur per Entwicklercode frei → Flag im Partieprotokoll: keine Rangliste, keine Phantome.
func _merke_code() -> void:
	if Anfuehrer.per_code(Werte.anfuehrer):
		_protokoll["code"] = true
	else:
		_protokoll.erase("code")


## Einkommen (Rundenbonus, Prämien, Erzadern) mit „Doppeltes Geld“ und dem Werte-Mod „Einkommen“ der Karte.
func einkommen(betrag: int) -> int:
	if not Werte.einkommen_an():
		return 0   # Szenario ohne Einkommen (Rundenbonus, Prämien, Erzadern)
	return roundi(betrag * geld_faktor() * Werte.mod_faktor("einkommen"))


func geld_faktor() -> int:
	return 2 if herausforderung == "doppelt" else 1


## Zu Beginn einer Partie mit Herausforderung: fertige Mauer hinstellen bzw. das Startpaket sofort geben.
func _herausforderung_einrichten() -> void:
	if herausforderung == "":
		return
	if herausforderung == "mauern_fest":
		setze_kartenmauern(Werte.MAUERN_FEST)
		# Lag ein Checkpoint auf der Mauer (dort bleibt sie offen), würfeln wir ihn neu und schließen die Lücke
		var im_weg := false
		for cp: Vector2i in karte.checkpoints:
			if Werte.MAUERN_FEST.has(cp):
				im_weg = true
		if im_weg:
			setze_checkpoints(karte._zufalls_checkpoints())
			setze_kartenmauern(Werte.MAUERN_FEST)
	elif herausforderung == "keine_fabriken":
		freie_waelle = Werte.startpaket_waelle()   # je Anführer
	melde(tr("Herausforderung: %s – %s") % [Werte.herausforderung_name(herausforderung), Werte.herausforderung_text(herausforderung)], 9.0)


## „Doppelte Gegner“: jeder Trupp kommt zweimal hintereinander (tiefe Kopie – die Wellen in Werte bleiben unberührt).
func _verdoppelt(w: Dictionary, mal: int = 2) -> Dictionary:   # `mal` – Brakk-Mode verdreifacht
	var d: Dictionary = w.duplicate(true)
	for g: Dictionary in d.get("gruppen", []):
		g["anzahl"] = int(g["anzahl"]) * mal
	for schluessel: String in ["trupps", "pausen", "locker", "ausgaenge", "jeder", "formen"]:
		if not d.has(schluessel):
			continue
		var alt: Array = d[schluessel]
		var neu: Array = []
		for e: Variant in alt:
			neu.append(e)
			for i in mal - 1:
				neu.append(e.duplicate(true) if e is Array else e)
		d[schluessel] = neu
	return d


## um so viel Prozent wird jede weitere Fabrik teurer (Brakk-Mode weniger).
func fabrik_prozent() -> float:
	return BRAKK_FABRIK_PROZENT if brakk_modus else Werte.KOSTEN_FABRIK_PROZENT


## Brakk-Mode – jeder Trupp kommt mit `mal`-facher Stärke auf einmal (statt mehrerer Trupps nacheinander),
## seine Gegner starten in halbem Abstand: weniger Einzelgänger, mehr Druck, kürzere Runden.
func _gebuendelt(w: Dictionary, mal: float) -> Dictionary:
	var d: Dictionary = w.duplicate(true)
	var neu: Array = []
	for t: Variant in d.get("trupps", []):
		# auch krumme Faktoren (2,2): die Gegner des Trupps reihum wiederholen, bis die neue Größe erreicht ist
		var alt := t as Array
		var groesser: Array = []
		for i in roundi(alt.size() * mal):
			groesser.append(alt[i % alt.size()])
		neu.append(groesser)
	# die Vorschau zählt dieselben Gegner, die wirklich kommen
	for g: Dictionary in d.get("gruppen", []):
		var anzahl := 0
		for t2: Variant in neu:
			anzahl += (t2 as Array).count(g["typ"])
		g["anzahl"] = anzahl
	d["trupps"] = neu
	d["abstand"] = float(d.get("abstand", 1.0)) * BRAKK_ABSTAND_MAL
	return d


## Erfolg freischalten (erfolge.gd) – nicht in der Sandbox.
func erfolg(id: String) -> void:
	if sandbox or _protokoll.has("sandbox_sprung") or Werte.experiment_aktiv():
		return
	Erfolge.melde(id)


## Wurde in dieser Partie je eine Fabrik gebaut? (Pilotenfabriken der Batterien zählen nicht.)
func _fabrik_gebaut() -> bool:
	for r: Dictionary in _protokoll.get("runden", []):
		for a: Dictionary in r.get("aktionen", []):
			if str(a.get("a", "")) == "bau" and str(a.get("typ", "")) == "fabrik":
				return true
	return false


## Pauls Aufträge (scripts/auftraege.gd). `auftrag` = laufender Auftrag ({} = keiner).
var auftrag: Dictionary = {}
var auftrag_letzter := ""   # Kennungen der letzten Runde (mit Komma) – nie gleich noch einmal
var gratis_fabriken := 0    # Sachpreis aus Aufträgen – so viele Fabriken kosten nichts


## den Paul-Teil anlegen, sobald er gebraucht wird (nur mit Paul als Anführer).
## Liegt gerade die Übersicht [I] oder das Pausen-/Einstellungsmenü offen? Dann treten Tutorial-Text,
## Rundenabrechnung und Pauls Tafel zurück (sie liegen auf höheren Ebenen und standen sonst davor).
func verdeckt() -> bool:
	if _lexikon != null and is_instance_valid(_lexikon) and _lexikon.is_visible_in_tree():
		return true
	if _nachschlag != null and is_instance_valid(_nachschlag) and _nachschlag.is_visible_in_tree():
		return true
	var pz: Variant = _hud.get("_pause") if _hud != null and is_instance_valid(_hud) else null
	return pz is Control and (pz as Control).visible


func _paul_da() -> void:
	if paul == null and PaulModus.passt(self):
		paul = PaulModus.new()
		paul.richte_ein(self)
		add_child(paul)


func _auftrag_neu() -> void:
	_paul_da()
	if paul != null:
		paul.bauphase()   # Koffer-Draft statt fester Aufträge
		return
	auftrag = Auftraege.neuer(self)
	if not auftrag.is_empty():
		melde(tr_n("%d Auftrag für diese Runde – die Liste steht oben links.", "%d Aufträge für diese Runde – die Liste steht oben links.", Auftraege._liste(auftrag).size()) % Auftraege._liste(auftrag).size(), 7.0)


func _auftrag_pruefen(wann: String) -> void:
	if not auftrag.is_empty() and Auftraege.pruefe(self, auftrag, wann):
		auftrag_letzter = Auftraege.kennungen(auftrag)
		auftrag = {}


## Erfolge „Ausbilder“ und „Deutscher Sparer“ beim Sieg.
func _erfolge_zum_sieg() -> void:
	if bool(Profil.einstellung("tutorial_fertig", false)) and _normale_fabriken() >= Erfolge.AUSBILDER_FABRIKEN:
		for z: Vector2i in fabriken:
			if not karte.paar.has(z) and int(fabriken[z].get("stufe", 0)) >= 3:
				erfolg("ausbilder")
				break
	if not brakk_modus and Werte.anfuehrer == "sonde7":
		erfolg("seite_an_seite")
	if herausforderung != "":
		erfolg("herausgefordert")


## Erfolg „Baumeister“ – in dieser Partie alle Formtürme gebaut (gemerkt im Protokoll, übersteht so den
## Zwischenstand) und ein Turm steht auf Stufe 3. Geprüft beim Turmbau und beim Aufwerten.
func _pruefe_baumeister(neue_art: String = "") -> void:
	var formen: Array = _protokoll.get("formen", [])
	if neue_art != "" and not formen.has(neue_art):
		formen.append(neue_art)
		_protokoll["formen"] = formen
	if formen.filter(func(a: Variant) -> bool: return not str(a) in ["truppen", "pliplop"]).size() < Werte.FORMTUERME_ZAHL:   # ohne Truppenturm
		return
	for z: Vector2i in karte.turm_stufe:
		if int(karte.turm_stufe[z]) >= 3:
			erfolg("baumeister")
			return


var held_aura: HeldAura = null             # Held im Normalmodus (held_*.gd)
var held_steuerung: HeldSteuerung = null
var schuetze: Node = null   # die Truppe, deren Schuss gerade trifft (Erfolg „Einsamer Posten“)


## Ein besiegter Gegner fürs Profil: welche Einheit, welcher Turm, Brakk oder eine Batterie.
func _profil_kill(quelle: String) -> void:
	if sandbox or phantom_modus == "angriff" or quelle == "" or Werte.experiment_aktiv():
		return
	var schluessel := ""
	if quelle == "fabrik:-1,-1":
		schluessel = "brakk"
	elif quelle.begins_with("fabrik:"):
		var xy := quelle.trim_prefix("fabrik:").split(",")
		var z := Vector2i(int(xy[0]), int(xy[1]))
		if fabriken.has(z):
			schluessel = "einheit:" + str(fabriken[z]["typ"])
	elif quelle.begins_with("turm:"):
		schluessel = quelle
	elif quelle.begins_with("batterie"):
		schluessel = "batterie"
	if schluessel != "":
		_profil_kills[schluessel] = int(_profil_kills.get(schluessel, 0)) + 1
	if schluessel == "brakk" and Profil.kills("brakk") + int(_profil_kills["brakk"]) >= Erfolge.KOMMANDANT_KILLS:
		erfolg("kommandant")


## Partie als Verteidiger zu Ende: Profil fortschreiben. Gegen ein Angriffs-Phantom gibt es eine Wertung (Text zurück).
func _partie_ins_profil(sieg: bool) -> String:
	if sandbox or phantom_modus == "angriff" or Werte.experiment_aktiv():
		return ""
	var gehalten := welle if sieg else welle - 1
	var vw := -1
	var text := ""
	if phantom_modus == "verteidigung":
		var w := Phantom.verteidigungs_wertung(gehalten, leben, sieg, sieg and not patt)
		vw = int(w["gesamt"])
		text = tr("Verteidigungswertung: %d Punkte  ·  %s") % [vw, "  ·  ".join(w["zeilen"])]
	Profil.partie_ende(sieg, welle, _profil_kills, vw)
	_profil_kills = {}
	return text


func _online_hinweis(ok: bool, was: String) -> void:
	if not is_instance_valid(_export_hinweis) or _export_text == "":
		return
	_export_hinweis.text = (tr("Online hochgeladen: %s – andere Spieler treffen jetzt darauf.") % was) if ok else tr("Keine Verbindung – dein Lauf liegt als Datei bereit (herunterladen und an Paul schicken).")


## Die laufende Meldung dieses Spielendes (Online-Warteschlange, übersteht den Szenenwechsel).
var _meld_job: Dictionary = {}


## Angriff hochladen und für jede Verteidigung, gegen die er lief, ein Duell melden (Elo).
func _angriff_online(pfad: String, daten: Dictionary, wertung: int) -> void:
	if not Online.aktiv():
		return
	var job := Online.neue_angriffs_meldung(pfad, daten, wertung)
	_meld_job = job
	var frei: bool = await _platz_frei("angriff")   # höchstens 3 eigene Angriffe im Pool – sonst wählt der Spieler, welcher weicht
	if not frei and str(job["hochladen"]) == "offen":
		_online_hinweis_text(tr("Nicht hochgeladen – deine bisherigen Angriffe bleiben im Pool. Dein Lauf zählt trotzdem für deine Spieler-Elo."))
	Online.entscheide(job, frei)
	await _meldung_abwarten(job, tr("dein Angriff"))


## Verteidigung gegen ein Angriffs-Phantom (oder ein Sieg im normalen Spiel) zu Ende: Bau hochladen, Duell melden.
func _verteidigung_online(pfad: String, daten: Dictionary) -> void:
	if not Online.aktiv() or not Anfuehrer.ranglistenfaehig(Werte.anfuehrer) or _protokoll.has("code"):   # Paul meldet nichts an die Rangliste; 20.11.: per Code freigeschaltet auch nicht
		return
	var gegner_pfad := ""
	if phantom_modus == "verteidigung" and phantom_partie.angriff_pfad != "" and not _duell_gemeldet:
		_duell_gemeldet = true
		gegner_pfad = phantom_partie.angriff_pfad
	var ergebnis := Phantom.duell_ergebnis(Werte.START_LEBEN - leben, leben <= 0, welle)   # Runde des Falls zählt mit
	var job := Online.neue_verteidigungs_meldung(pfad, daten, gegner_pfad, ergebnis, phantom_modus == "verteidigung")
	_meld_job = job
	var frei := false
	if pfad != "":
		frei = await _platz_frei("verteidigung")   # höchstens 3 eigene Verteidigungen im Pool
		if not frei and str(job["hochladen"]) == "offen":
			_online_hinweis_text(tr("Nicht hochgeladen – deine bisherigen Verteidigungen bleiben im Pool."))
	Online.entscheide(job, frei)
	await _meldung_abwarten(job, tr("dein Bau"))


## Wartet auf die Warteschlange und zeigt das Ergebnis auf der Endtafel (die Meldung läuft auch ohne diese Szene).
func _meldung_abwarten(job: Dictionary, was: String) -> void:
	while str(job["status"]) in ["offen", "laeuft"]:
		if not is_inside_tree():
			return
		await get_tree().process_frame
	if str(job["hochladen"]) == "ja" and str(job["pfad"]) != "":
		_online_hinweis(str(job["id"]) != "", was)
	if str(job["status"]) == "fehler":
		_zeige_meldefehler(job, was)
	elif str(job["elo_art"]) != "":
		await _elo_anzeigen(str(job["elo_art"]), job["elo_vor"])


## „Lauf nicht gemeldet – erneut versuchen“ steht dann an der Stelle der Elo-Anzeige.
func _zeige_meldefehler(job: Dictionary, was: String) -> void:
	if _tafel == null or not _tafel.visible:
		return
	var conf: Dictionary = _tafel.conf
	var elo: Variant = conf.get("elo")
	conf.erase("elo")
	var kaesten: Array = (conf.get("kaesten", []) as Array).duplicate()
	var nochmal := func() -> void:
		conf["kaesten"] = (conf.get("kaesten", []) as Array).filter(func(k: Dictionary) -> bool: return not k.has("meldefehler"))
		if elo is Dictionary:
			conf["elo"] = elo
		Online.erneut()
		_meldung_abwarten(job, was)
	kaesten.append({"meldefehler": true, "farbe": _F_ROT, "titel": tr("LAUF NICHT GEMELDET"),
		"text": tr("Erneut versuchen – der Lauf bleibt gespeichert, solange das Spiel offen ist."),
		"knopf": [tr("Nochmal", "melden"), nochmal]})
	conf["kaesten"] = kaesten


## Platzhalter „Elo wird berechnet“ für die Endtafel – leer, wenn gar nichts gemeldet wird.
func _elo_platz(art: String) -> Dictionary:
	var id := Profil.id()
	if not Online.aktiv() or id == "" or id == "pool":
		return {}
	if art == "verteidigung":
		if phantom_modus != "verteidigung" or phantom_partie.angriff_pfad == "" or Online.id_von(phantom_partie.angriff_pfad) == "" or not Anfuehrer.ranglistenfaehig(Werte.anfuehrer) or _protokoll.has("code"):
			return {}
	return {"label": tr("DEINE ANGRIFFS-ELO") if art == "angriff" else tr("DEINE VERTEIDIGUNGS-ELO"), "vorher": 1000, "nachher": -1, "hinweis": ""}


## Nach dem Duell: neue Spieler-Elo holen und auf der Tafel hochzählen lassen (Rückfall: Anzeige weg).
func _elo_anzeigen(art: String, vor: Dictionary) -> void:
	if _tafel == null or not _tafel.conf.has("elo"):
		return
	var nach: Dictionary = await Online.meine_elo(art)
	if _tafel == null or not _tafel.conf.has("elo"):
		return
	if vor.is_empty() or nach.is_empty():
		_tafel.conf.erase("elo")
		return
	var hinweis := ""
	var spiele := int(nach.get("spiele", 0))
	if Online.vorlaeufig(spiele):
		hinweis = Online.vorlaeufig_text(spiele)   # steht schon in der Liste, aber vorläufig
	else:
		await Online.lade_listen()
		var platz := Online.spieler_platz(art, Profil.id())
		if platz > 0:
			hinweis = tr("Platz %d in der Rangliste") % platz
	if _tafel != null and _tafel.conf.has("elo"):
		_tafel.conf["elo"]["vorlaeufig"] = Online.vorlaeufig(spiele)
		_tafel.elo_setze(roundi(float(vor.get("elo", 1000))), roundi(float(nach.get("elo", 1000))), hinweis)


var _duell_gemeldet := false   # Phantom-Verteidigung – das Duell wird nur einmal gemeldet


## Phantom-Verteidigung mittendrin verlassen (Hauptmenü, Neustart) zählt als Niederlage in dieser Runde.
func _verteidigung_aufgeben() -> void:
	if phantom_modus != "verteidigung" or phase == Phase.ENDE or _duell_gemeldet or phantom_partie.angriff_pfad == "":
		return
	_duell_gemeldet = true
	if not Online.aktiv() or not Anfuehrer.ranglistenfaehig(Werte.anfuehrer) or _protokoll.has("code"):
		return
	# statisch: läuft weiter, auch wenn die Szene wechselt, und übersteht bis zum Ankommen auch einen geschlossenen Tab
	PhantomPartie.melde_abbruch("verteidigung", Online.id_von(phantom_partie.angriff_pfad), Phantom.duell_ergebnis(Werte.START_LEBEN - leben, true, welle))


# ------------------------------------------------------------ Plätze im Pool (23.11.)

## Jeder Spieler hat Online.PLAETZE Plätze je Art. Sind sie voll, wählt er auf einer Tafel, welches
## Phantom weicht (das schwächste ist vorausgewählt) – oder er lädt nicht hoch. Verdrängte Phantome kommen ins Archiv
## (bleiben in der Datenbank, aber nicht mehr im Pool und nicht in der Rangliste). Esc / Schließen = nicht hochladen.
## Hat jemand aus der Zeit vor der Regel mehr Phantome, bleiben die stärksten zur Wahl, die übrigen gehen ins Archiv.
## true = hochladen.
var _platz_wahl := "?"

func _platz_frei(art: String) -> bool:
	if Online.ohne_platzgrenze():
		return true   # keine Wahl, nichts kommt ins Archiv
	var eigene: Variant = await Online.eigene(art)
	if not _meld_job.is_empty() and str(_meld_job["hochladen"]) != "offen":
		return false   # die Szene wird schon verlassen – die Warteschlange hat entschieden, keine Rückfrage mehr
	if not (eigene is Array) or (eigene as Array).size() < Online.PLAETZE:
		return true   # Platz frei, offline oder Datenbank noch ohne Plätze
	var liste: Array = (eigene as Array).duplicate()   # schwächstes zuerst (Elo aufsteigend)
	var ueberzaehlig: Array = liste.slice(0, liste.size() - Online.PLAETZE)
	var wahl: Array = liste.slice(liste.size() - Online.PLAETZE)
	_platz_wahl = "?"
	var punkte: Array = []
	var knoepfe: Array = []
	for i in wahl.size():
		var e: Dictionary = wahl[i]
		var datum := str(e.get("erstellt", "")).left(10)
		var teile := datum.split("-")
		if teile.size() == 3:
			datum = "%s.%s." % [teile[2], teile[1]]
		punkte.append(["panzer" if art == "angriff" else "wall", tr("%d: Elo %d · %d Duelle · vom %s%s") % [i + 1, roundi(float(e.get("elo", 1000))), int(e.get("spiele", 0)), datum, tr("  (schwächstes)") if i == 0 else ""]])
		var id := str(e["id"])
		knoepfe.append([tr("Ersetze %d") % (i + 1), func(): _platz_wahl = id; _bestaetigung.visible = false, _F_KUPFER_HELL if i == 0 else _F_LEUCHT])
	var behalten := func(): _platz_wahl = ""; _bestaetigung.visible = false
	knoepfe.append([tr("Behalten"), behalten, _F_TEXT])
	var zeilen: Array = [tr("Dein neues Phantom nimmt den Platz eines alten ein. Das alte kommt ins Archiv.")]
	if not ueberzaehlig.is_empty():
		zeilen.append(tr("Neu: %d Plätze je Art. Deine %d schwächeren älteren Phantome kommen ebenfalls ins Archiv.") % [Online.PLAETZE, ueberzaehlig.size()])
	(_bestaetigung as EndTafel).zeige({
		"kicker": tr("PHANTOM-POOL"), "titel": tr("PLÄTZE VOLL"), "titel_farbe": _F_KUPFER_HELL, "rahmen": _F_KUPFER_HELL,
		"untertitel": tr("Du hast schon %d %s im Pool. Welches soll weichen?") % [Online.PLAETZE, tr("Angriffe") if art == "angriff" else tr("Verteidigungen")],
		"punkte": punkte, "zeilen": zeilen, "knoepfe": knoepfe, "esc": behalten,
	})
	while _platz_wahl == "?":
		if not is_inside_tree():
			return false
		if not _bestaetigung.visible:
			_platz_wahl = ""   # anders geschlossen: nichts verdrängen
			break
		await get_tree().process_frame
	if _platz_wahl == "":
		return false
	if not await Online.archivieren(_platz_wahl):
		_online_hinweis_text(tr("Der alte Platz ließ sich nicht freimachen – nicht hochgeladen."))
		return false
	if not ueberzaehlig.is_empty():
		for e: Dictionary in ueberzaehlig:
			await Online.archivieren(str(e["id"]))
	return true


func _online_hinweis_text(text: String) -> void:
	if is_instance_valid(_export_hinweis):
		_export_hinweis.text = text


# ------------------------------------------------------------ Schlussbild

const _F_LEUCHT := Color("7fe0ff")
const _F_TEXT := Color("e6edf3")
const _F_GOLD := Color("ffd34d")
const _F_ROT := Color("ff5a6e")
const _F_KUPFER := Color("e08a4f")
const _F_KUPFER_HELL := Color("ffb070")


var _phantom_neu := false   # dieser Sieg hat den Phantom-Modus freigeschaltet

# Schlussbild, Endtafeln (Sieg, Niederlage), Export und Revanche wohnen in
# scripts/schlussbild.gd (`schlussbild`). Farben _F_* bleiben hier (nutzen auch Phantom-Partie und HUD-Teile).


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		Profil.uhr_buchen()   # Fenster zu: Spielzeit nicht verlieren


## Neustart ohne Umweg über das Menü. Die Partie ist da schon gespeichert (partien/, nach einem Sieg auch als Phantom).
func _neustart() -> void:
	if phase != Phase.ENDE:
		phantom_partie.aufgeben()   # Angriff abgebrochen – zählt für die Verteidigung
		_verteidigung_aufgeben()
	Online.freigeben(_meld_job)   # noch nicht gemeldet? Geht trotzdem hinaus
	loesche_sitzung()
	if not sandbox:
		loesche_zwischenstand()
	if phantom_modus != "":
		naechster_start = schlussbild.revanche_start()   # dasselbe Phantom noch einmal ("" = verbraucht, dann ins Menü)
	else:
		naechster_start = "brakk" if brakk_modus and Werte.modus() != "rogue" else "normal"   # Neustart bleibt im Brakk-Mode; 20.11. (Paul): Rogue bleibt Rogue (über das Regelpaket der Karte)
	Ladebild.lade(get_tree(), brakk_modus)   # Ladebild statt eingefrorenem Bild


# ------------------------------------------------------------ Revanche (25.11.)

var _gegner_name := ""   # Phantom-Modus: Besitzer des Phantoms, mit dem dieser Lauf begann


## Knopf oben rechts: Partie abbrechen. Der erste Klick fragt nach, der zweite (innerhalb weniger Sekunden) geht ins Hauptmenü.
## Abgeschlossene Runden sind da schon im Bauprotokoll gespeichert.
func _abbruch_klick() -> void:
	if phase == Phase.ENDE or Time.get_ticks_msec() - _abbruch_ms <= ABRISS_FRIST_MS:
		_zum_menue()
		return
	_abbruch_ms = Time.get_ticks_msec()
	_btn_menue.text = tr("Abbrechen?")
	melde((tr("Test beenden und zurück in den Editor?") if SzenarioEditor.testet else tr("Partie abbrechen und zurück ins Hauptmenü?")) + tr(" Dann nochmal auf den Knopf klicken."), ABRISS_FRIST_MS / 1000.0)


func _zum_menue() -> void:
	if phase != Phase.ENDE or (_tafel != null and _tafel.visible and not phantom_partie.angriff_fertig):
		phantom_partie.aufgeben()   # Angriff abgebrochen – zählt für die Verteidigung
	_verteidigung_aufgeben()   # Verteidigung abgebrochen – zählt für den Angriff
	Online.freigeben(_meld_job)
	loesche_sitzung()
	if _menue == null and not sandbox:
		loesche_zwischenstand()   # bewusst verlassen – kein „Fortsetzen“ mehr
	naechster_start = ""
	if SzenarioEditor.testet:
		SzenarioEditor.testet = false   # „Szenario testen“ – zurück in den Editor
		naechster_start = "editor"
	Ladebild.lade(get_tree())   # Ladebild statt eingefrorenem Bild


## Bestätigung vor dem Seitenwechsel: kurz sagen, was der Angriffsmodus ist und was jetzt passiert.
func _frage_angriff() -> void:
	var zurueck := func(): _bestaetigung.visible = false
	(_bestaetigung as EndTafel).zeige({
		"kicker": tr("PHANTOM-MODUS"), "titel": tr("IN DIE OFFENSIVE?"), "titel_farbe": _F_KUPFER_HELL, "rahmen": _F_KUPFER_HELL,
		"untertitel": tr("Du wechselst die Seite."),
		"punkte": [
			[PunktBild.phantom, tr("Ein Phantom verteidigt: der Bau eines anderen Spielers, Runde für Runde so, wie er damals stand.")],
			[PunktBild.bild.bind(Werte.NEU + "ego/paul/fx/muenze_4.png", 4), tr("Dein Angriff beginnt in Runde %d mit einem festen Budget je Runde – die Verteidigung steht dann schon.") % Phantom.ANGRIFF_AB_RUNDE],
			[PunktBild.trupp, tr("Im Taktikplaner ziehst du Trupps aufs Band und legst Startzeit, Formation und Ausgang fest. Ein Wurf kostet %d Gold extra.") % Phantom.wurf_aufschlag()],
			[PunktBild.boss, tr("Ab Runde %d und %d wählst du einen von zwei Elite-Akten oder keinen. Der Boss am Ende kostet %d %% des Budgets und nimmt %d Leben, wenn er durchkommt.") % [Werte.PHANTOM_ELITE_AKTE[0], Werte.PHANTOM_ELITE_AKTE[1], roundi(Werte.PHANTOM_BOSS_ANTEIL * 100.0), Werte.PHANTOM_BOSS_LEBEN]],
			[PunktBild.bild.bind(Werte.NEU + "gebaeude/basis_gross.png", 1), tr("Nimm dem Phantom alle %d Leben, dann übernimmt das nächste. Bis Runde 20 sammelst du Punkte.") % Werte.START_LEBEN]],
		"zeilen": [tr("Dein Bau steht ab jetzt selbst als Phantom im Pool.") if Online.aktiv() else tr("Offline bleibt dein Bau ein Protokoll zum Hochladen."),
			tr("Später fortsetzen geht – etwas anderes starten zählt als Niederlage.")],
		"knoepfe": [[tr("Ja, angreifen"), _angriff_bestaetigt, _F_KUPFER_HELL], [tr("Zurück"), zurueck, _F_TEXT]],
		"esc": zurueck,
	})


func _angriff_bestaetigt() -> void:
	naechster_start = "liste"
	Ladebild.lade(get_tree())   # Ladebild statt eingefrorenem Bild


# -------------------------------------------------------------- Bauprotokoll
# -------------------------------------------------------------- Bauprotokoll

const BAU_NAMEN := {Karte.WALL: "wall", Karte.FABRIK: "fabrik", Karte.STELLUNG: "stellung", Karte.TURM: "turm", Karte.BATTERIE: "batterie", Karte.TOR: "tor", Karte.PANZER: "panzer", Karte.SPIEGEL: "spiegel", Karte.MAGNET: "magnet", Karte.GENERATOR: "generator", Karte.KOMMANDANT: "kommandant"}


func _beginne_protokoll() -> void:
	var cps: Array = []
	for z in karte.checkpoints:
		cps.append([z.x, z.y])
	_protokoll = {"version": 2, "samen": Zufall.samen, "karte": Werte.karte_name, "begonnen": Time.get_datetime_string_from_system(), "checkpoints": cps, "runden": [], "anfuehrer": Werte.anfuehrer}   # Anführer
	_merke_code()
	_protokoll_datei = "partie-%s.json" % Time.get_datetime_string_from_system().replace(":", "").replace("-", "").replace("T", "-")


## Eintrag der laufenden Bauphase (wird bei Bedarf angelegt).
func _runden_eintrag() -> Dictionary:
	var runden: Array = _protokoll["runden"]
	if runden.is_empty() or (runden[runden.size() - 1] as Dictionary).has("ergebnis"):
		runden.append({"runde": welle, "budget_vorher": budget, "aktionen": []})
	return runden[runden.size() - 1]


func _notiere(aktion: Dictionary) -> void:
	if protokoll_an and not _protokoll.is_empty():
		if phase == Phase.KAMPF:
			aktion["t"] = _kampf_tick   # 9a: Eingabe mitten in der Welle – das Replay setzt sie zum selben Bild ein
		(_runden_eintrag()["aktionen"] as Array).append(aktion)


## Ergebnis der Runde festhalten und das Protokoll speichern.
func _schliesse_runde(ausgang: String) -> void:
	if not protokoll_an or _protokoll.is_empty():
		return
	var eintrag := _runden_eintrag()
	eintrag["ergebnis"] = {
		"ausgang": ausgang,
		"leben": leben,
		"leben_verloren": _leben_vor_runde - leben,
		"budget_nachher": budget,
		"checkpoints_verloren": _cp_verloren,
		"checkpoints_am_ende_beim_gegner": karte.cp_feind.count(true),
		"fabriken": fabriken.size(),
		"waelle": karte.feld.values().count(Karte.WALL),
		"sekunden": snappedf((Time.get_ticks_msec() - _runde_start_ms) / 1000.0, 0.1),
	}
	if brakk_modus and kommandant != null and kommandant.fortschritt != null:
		eintrag["brakk"] = kommandant.fortschritt.protokoll.abschluss(self, kommandant, kommandant.fortschritt)
	elif kommandant != null and kommandant.stufen != null:
		eintrag["held"] = kommandant.stand()   # Stufe und Meisterwahl der Runde (Phantome, Nachspielen)
	_speichere_protokoll()


## Ereignis für das Brakk-Protokoll (nur im Brakk-Mode).
func brakk_ereignis(art: String, daten: Dictionary = {}) -> void:
	if brakk_modus and kommandant != null and kommandant.fortschritt != null:
		kommandant.fortschritt.protokoll.ereignis(self, art, daten)


## Befehl 24 hat keine Runden – Abschnitte je Jagdwelle und am Ende (mit Brakk-Block) unter "befehl24".
func befehl24_protokoll(art: String, daten: Dictionary = {}) -> void:
	if not protokoll_an or _protokoll.is_empty() or order24 == null:
		return
	var e := {"t": snappedf(float(order24.zeit), 0.1), "a": art}
	e.merge(daten)
	if art in ["welle", "ende"] and kommandant != null and kommandant.fortschritt != null:
		e["brakk"] = kommandant.fortschritt.protokoll.abschluss(self, kommandant, kommandant.fortschritt)
	if not _protokoll.has("befehl24"):
		_protokoll["befehl24"] = []
	(_protokoll["befehl24"] as Array).append(e)
	_speichere_protokoll()


## Sieg-Bericht des Brakk-Mode mit ins Protokoll.
func brakk_bericht_merken(bericht: Dictionary) -> void:
	if not protokoll_an or _protokoll.is_empty():
		return
	_protokoll["brakk_bericht"] = bericht
	_speichere_protokoll()


## Im Editor landet die Datei im Projektordner unter partien/, sonst im Benutzerordner des Spiels.
func _speichere_protokoll() -> void:
	if ohne_spuren:
		return   # 9a: Werkzeuge/Labor schreiben nichts nach partien/ (das Protokoll bleibt im Speicher)
	var text := JSON.stringify(_protokoll, "\t")
	for ordner: String in ["res://partien", "user://partien"]:
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(ordner))
		var datei := FileAccess.open(ordner + "/" + _protokoll_datei, FileAccess.WRITE)
		if datei != null:
			datei.store_string(text)
			datei.close()
			return


# -------------------------------------------------------------- Zwischenstand (18.11.)
## Am Handy verwirft der Browser manchmal die Seite (Tab im Hintergrund, Speicher voll). Zu Beginn jeder Bauphase
## (ab Runde 2) wird der Stand gesichert; das Startmenü bietet dann „Fortsetzen“ an. Normales Spiel, Phantom-Verteidigung
## und (19.11.) Brakk-Mode – nicht Sandbox, Tutorial oder Phantom-Angriff. Gelöscht bei Sieg, Niederlage, Hauptmenü, Neustart.
## Der Bau kommt live von der Karte (das Protokoll kennt keine Sprengungen). Nicht gesichert: Werte je Bauwerk
## (Schaden/Kills), Lage der Schleudern (ziehen ohnehin jede Runde um).
const ZWISCHENSTAND := "user://zwischenstand.json"
## 9a: Werkzeuge (Replay, Labor) setzen das vor dem Start: kein Zwischenstand, kein Sitzungs-Merker – weder lesen
## noch schreiben noch loeschen. Sonst setzt das Startmenue die naechste Partie mit dem Stand der vorigen fort,
## und die echten Dateien des Spielers werden ueberschrieben.
static var ohne_spuren := false


static func lies_zwischenstand() -> Dictionary:
	if ohne_spuren or not FileAccess.file_exists(ZWISCHENSTAND):
		return {}
	var daten: Variant = JSON.parse_string(FileAccess.get_file_as_string(ZWISCHENSTAND))
	if daten is Dictionary:
		return daten
	return {}


## Runde des Zwischenstands, 0 = keiner (oder er passt nicht zur Kartengröße).
static func zwischenstand_runde() -> int:
	var d := lies_zwischenstand()
	if str(d.get("phantom_modus", "")) != "angriff" and (int(d.get("spalten", 0)) != Werte.SPALTEN or int(d.get("zeilen", 0)) != Werte.ZEILEN):
		return 0   # ein Angriff bringt die Kartengröße seines Phantoms mit (das Startmenü stellt sie um)
	return int(d.get("welle", 0))


static func loesche_zwischenstand() -> void:
	for pfad: String in [ZWISCHENSTAND, PhantomPartie.LAUF]:
		if not ohne_spuren and FileAccess.file_exists(pfad):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(pfad))


## `kampf` (Phantom-Modus): zu Beginn der Kampfphase – mit dem Bau und Plan dieser Runde, „laeuft“ an.
func _speichere_zwischenstand(kampf: bool = false) -> void:
	if ohne_spuren or sandbox or _protokoll.has("sandbox_sprung") or welle < 2 or phase != (Phase.KAMPF if kampf else Phase.BAU):
		return
	if (tutorial != null and is_instance_valid(tutorial)) or (kampf and phantom_modus == "") or phantom_partie.angriff_fertig:
		return
	if phantom_modus == "angriff":
		_schreibe_zwischenstand({"version": 1, "gespeichert": Time.get_datetime_string_from_system(), "spalten": Werte.SPALTEN,
			"zeilen": Werte.ZEILEN, "karte": Werte.karte_name, "welle": welle, "leben": leben, "laeuft": kampf,
			"phantom_modus": "angriff", "gegner": _gegner_name, "angriff": phantom_partie.speichern()})
		return
	var cps: Array = []
	for z in karte.checkpoints:
		cps.append([z.x, z.y])
	var d := {
		"version": 1, "gespeichert": Time.get_datetime_string_from_system(),
		"spalten": Werte.SPALTEN, "zeilen": Werte.ZEILEN, "karte": Werte.karte_name,
		"welle": welle, "leben": leben, "budget": budget, "freie_waelle": freie_waelle, "variante": variante,
		"basis": [karte.basis.x, karte.basis.y], "checkpoints": cps, "cp_feind": Array(karte.cp_feind),
		"stand": Phantom._stand(_zellen_jetzt(), _schilde_jetzt()),
		"kommandant": [kommandant.aufstellung.x, kommandant.aufstellung.y] if kommandant != null else [],
		"klon_rest": kommandant.klon_rest if kommandant != null else 0,   # sonst setzt Neuladen die Sperre zurück
		"held": kommandant.stand() if kommandant != null else {},
		"phantom_modus": phantom_modus, "angriff_pfad": phantom_partie.angriff_pfad, "herausforderung": herausforderung, "anfuehrer": Werte.anfuehrer,
		"auftrag": auftrag, "auftrag_letzter": auftrag_letzter, "gratis_fabriken": gratis_fabriken,
		"paul": paul.speichern() if paul != null else {},
		"elitewellen": elitewellen.speichern(), "eliteansage": eliteansage.angesagt,
		"protokoll": _protokoll, "protokoll_datei": _protokoll_datei, "kills": _profil_kills,
	}
	if brakk_modus and kommandant != null and kommandant.fortschritt != null:
		_brakk_zwischenstand(d)
	if wirtschaft._nachschub_an():
		d["freie_stellungen"] = freie_stellungen   # angesparte Nachschub-Stellungen
	d["regeln"] = Werte.regeln_stand()   # fortgesetzt wird mit denselben Regeln
	if namhaft.an():
		d["namhaft"] = namhaft.speichern()   # Marken, Namen, Überlebende
	if phantom_modus == "verteidigung":
		d["laeuft"] = kampf
		d["gegner"] = _gegner_name
		d["angriff_id"] = Online.id_von(phantom_partie.angriff_pfad)   # für die Abbruch-Meldung nach einem Neuladen
	_schreibe_zwischenstand(d)


func _schreibe_zwischenstand(d: Dictionary) -> void:
	# erst in eine Zwischendatei, dann umbenennen: ein Absturz beim Schreiben lässt den alten Stand heil
	var tmp := ZWISCHENSTAND + ".tmp"
	var datei := FileAccess.open(tmp, FileAccess.WRITE)
	if datei == null:
		return
	datei.store_string(JSON.stringify(d))
	datei.close()
	DirAccess.rename_absolute(ProjectSettings.globalize_path(tmp), ProjectSettings.globalize_path(ZWISCHENSTAND))
	if bool(d.get("laeuft", false)):
		phantom_partie.merke_lauf()   # noch kein Leben in dieser Runde


## Brakk-Mode im Zwischenstand – Brakks Fortschritt, gratis Stellungen; Fabriken im Ringfeld mit ihrem eigenen
## Stand (ohne Ring), beim Laden baut das Feld sie wieder um.
func _brakk_zwischenstand(d: Dictionary) -> void:
	d["brakk_modus"] = true
	d["brakk"] = kommandant.fortschritt.speichern()
	d["freie_stellungen"] = freie_stellungen
	var zellen := _zellen_jetzt()
	for z: Vector2i in zellen:
		if fabriken.has(z) and (fabriken[z] as Dictionary).has("ring_vorher"):
			var v: Dictionary = fabriken[z]["ring_vorher"]
			zellen[z]["einheit"] = str(v["typ"])
			zellen[z]["stufe"] = int(v["stufe"])
			zellen[z].erase("faehigkeit")
			if str(v["faehigkeit"]) != "":
				zellen[z]["faehigkeit"] = str(v["faehigkeit"])
	d["stand"] = Phantom._stand(zellen, _schilde_jetzt())


func _brakk_fortsetzen(d: Dictionary) -> void:
	if kommandant == null:
		return
	kommandant.fortschritt = BrakkFortschritt.new(kommandant)
	kommandant.fortschritt.lade(d.get("brakk", {}), kommandant)
	freie_stellungen = int(d.get("freie_stellungen", 0))
	_menue_weg()
	for i in 3:
		await get_tree().process_frame   # die HD-Ansicht entsteht erst im nächsten Bild
	if ego == null and hd != null and kommandant != null:
		_ego_umschalten()


## Diagnose – brach die letzte Sitzung ohne reguläres Ende ab (am Handy: Browser lädt die Seite neu)? Merker in
## user://, gesetzt zu jeder Welle und Bauphase, gelöscht bei Sieg, Niederlage, Neustart und Hauptmenü. Das Startmenü meldet
## ihn einmal.
const SITZUNG := "user://sitzung.json"


func _merke_sitzung(abschnitt: String) -> void:
	if ohne_spuren:
		return
	var modus := "Brakk-Modus" if brakk_modus else ("Sandbox" if sandbox else ("Phantom-" + phantom_modus if phantom_modus != "" else ("Tutorial" if tutorial != null else "Normales Spiel")))   # sprache: fest
	var datei := FileAccess.open(SITZUNG, FileAccess.WRITE)
	if datei != null:
		datei.store_string(JSON.stringify({"modus": modus, "runde": welle, "abschnitt": abschnitt, "zeit": Time.get_datetime_string_from_system()}))
		datei.close()


static func loesche_sitzung() -> void:
	if not ohne_spuren and FileAccess.file_exists(SITZUNG):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SITZUNG))


## Abgebrochene Sitzung (einmal): {"modus", "runde", "abschnitt", "zeit"} oder {}; der Merker ist danach gelöscht.
static func abgebrochene_sitzung() -> Dictionary:
	if ohne_spuren or not FileAccess.file_exists(SITZUNG):
		return {}
	var daten: Variant = JSON.parse_string(FileAccess.get_file_as_string(SITZUNG))
	loesche_sitzung()
	return daten if daten is Dictionary else {}


## Der Bau, wie er gerade steht, im Format von Phantom._wende_an (Feld -> {"typ", ...}).
func _zellen_jetzt() -> Dictionary:
	var namen := {Karte.STELLUNG: "stellung", Karte.TURM: "turm", Karte.TOR: "tor", Karte.SPIEGEL: "spiegel", Karte.MAGNET: "magnet"}
	var zellen := {}
	for z: Vector2i in karte.feld:
		var typ: int = karte.feld[z]
		if typ == Karte.WALL:
			var w := {"typ": "wall", "ausbau": str(namen.get(karte.ausbau.get(z, -1), "")), "panzer": karte.panzer.has(z),
				"stufe": int(karte.turm_stufe.get(z, 1)), "faehigkeit": str(karte.turm_faehigkeit.get(z, ""))}
			if karte.turm_art.has(z):
				w["art"] = str(karte.turm_art[z])   # sonst gälte nach dem Laden wieder die Rangfolge
			if karte.turm_wahl2.has(z):
				w["turm2"] = str(karte.turm_wahl2[z])   # Feld 14
			if karte.turm_stufe4.has(z):
				w["stufe4"] = str(karte.turm_stufe4[z])   # Stufe-4-Verwandlung (Phantom._stand: Feld 9)
			if karte.pp_neben.has(z):
				w["pp_neben"] = "%s:%d" % [karte.pp_neben[z]["pfad"], int(karte.pp_neben[z]["stufe"])]   # Feld 11
			if karte.pp_preis.has(z):
				w["pp_preis"] = int(karte.pp_preis[z])   # Feld 12 – Erstattung nach dem Laden richtig
			if karte.zaun_ziel.has(z):
				w["zaun"] = [karte.zaun_ziel[z].x, karte.zaun_ziel[z].y]   # Feld 13
			if karte.mg_stufe.has(z):   # MG-Stellung – Stufe + 1 und Wahlen im selben Feld wie beim Turm
				w["stufe"] = int(karte.mg_stufe[z]) + 1
				w["faehigkeit"] = "|".join(PackedStringArray(karte.mg_wahl.get(z, [])))
			if karte.magnet_richtung.has(z):
				var r: Vector2i = karte.magnet_richtung[z]
				w["richtung"] = [r.x, r.y]
			zellen[z] = w
		elif typ == Karte.FABRIK and fabriken.has(z):
			var f: Dictionary = fabriken[z]
			var c := {"typ": "fabrik", "einheit": str(f["typ"]), "stufe": int(f.get("stufe", 0))}
			if f.has("faehigkeit"):
				c["faehigkeit"] = str(f["faehigkeit"])
			if f.has("ziel"):
				c["ziel"] = str(f["ziel"])
			if f.has("wahl2"):
				c["wahl2"] = str(f["wahl2"])   # Stufen v2
			if bool(f.get("plus_truppe", false)):
				c["plus_truppe"] = true   # Sonde 7: +1 Truppe
			for schluessel: String in ["stellungen", "tuerme"]:
				if f.has(schluessel):
					var liste: Array = []
					for s: Vector2i in f[schluessel]:
						liste.append([s.x, s.y])
					c[schluessel] = liste
			if karte.paar.has(z):
				c["partner"] = karte.paar[z]
			zellen[z] = c
		elif typ == Karte.BATTERIE and karte.paar.has(z):
			zellen[z] = {"typ": "batterie", "partner": karte.paar[z]}
			if karte.batterie_teil.has(z):
				zellen[z]["teil"] = karte.batterie_teil[z]
		elif typ == Karte.GENERATOR and karte.generator_paar.has(z):
			var gp: Vector2i = karte.generator_paar[z]
			var vorne: bool = z.x < gp.x or (z.x == gp.x and z.y <= gp.y)
			zellen[z] = {"typ": "generator" if vorne else "generator_teil", "partner": gp}
	return zellen


## Schilde der Batterien im Format von Phantom._wende_an (Batterie -> [Erdwall, Erdwall]).
func _schilde_jetzt() -> Dictionary:
	var aus := {}
	for b: Vector2i in schilde:
		var s: Dictionary = schilde[b]
		aus[b] = [s["a"], s["e"]]
	return aus


## Startmenü → „Fortsetzen“: den gesicherten Stand hinstellen. Passt er nicht, beginnt eine neue Partie.
func _lade_zwischenstand() -> void:
	var d := lies_zwischenstand()
	if str(d.get("phantom_modus", "")) == "angriff":
		if not phantom_partie.lade_angriff(d):
			_normales_spiel()
			melde(tr("Der Zwischenstand ließ sich nicht laden – eine neue Partie beginnt."), 6.0)
		return
	if bool(d.get("brakk_modus", false)):
		brakk_modus = true   # wie _brakk_modus_gewaehlt – festes Tempo, HD-2D
		_tempo_faktor = Werte.BRAKK_TEMPO
		Engine.time_scale = Werte.SPIELTEMPO * _tempo_faktor
		Werte.setze_grafik("hd")
	herausforderung = str(d.get("herausforderung", ""))
	Werte.herausforderung = herausforderung
	elitewellen.laden(d.get("elitewellen", {}))
	eliteansage.angesagt = int(d.get("eliteansage", -1))   # Banner dieser Bauphase kam schon
	Werte.setze_anfuehrer(str(d.get("anfuehrer", "brakk")))   # alte Zwischenstände ohne Feld = Brakk
	var gespeichert: Variant = d.get("regeln", d.get("experimente", null))   # die Regeln von damals
	if gespeichert is Dictionary:
		Werte.experimente_herstellen(gespeichert)
	elif bool(d.get("brakk_modus", false)) or d.is_empty():
		Werte.experimente_herstellen({})
	if bool(d.get("brakk_modus", false)):
		Werte.brakk_zins_ein()
	else:
		Werte.experimente_ein()   # Zwischenstand von vor dem Standard – weiter mit den Standardregeln
	var passt: bool = not d.is_empty() and int(d.get("spalten", 0)) == Werte.SPALTEN and int(d.get("zeilen", 0)) == Werte.ZEILEN \
			and str(d.get("karte", "paulland")) == Werte.karte_name
	if passt and str(d.get("phantom_modus", "")) == "verteidigung":
		passt = phantom_partie.starte_verteidigung(str(d.get("angriff_pfad", "")))
	if not passt:
		phantom_partie.verwirf_offenen_lauf()
		loesche_zwischenstand()
		_normales_spiel()
		melde(tr("Der Zwischenstand ließ sich nicht laden – eine neue Partie beginnt."), 6.0)
		return
	setze_checkpoints(d["checkpoints"])
	var bz: Array = d["basis"]
	setze_basis(Vector2i(int(bz[0]), int(bz[1])))
	_protokoll = d["protokoll"]
	Zufall.samen = int(_protokoll.get("samen", Zufall.samen))   # 9a: Fortsetzen mit dem Samen der Partie
	_protokoll["anfuehrer"] = Werte.anfuehrer
	_merke_code()
	_protokoll_datei = str(d["protokoll_datei"])
	_profil_kills = d.get("kills", {})
	_setze_stand(d["stand"])
	for z: Vector2i in Werte.MAUERN + (Werte.MAUERN_FEST if herausforderung == "mauern_fest" else ([] as Array[Vector2i])):   # vorgebaute Mauern bleiben nicht abreißbar
		if karte.inhalt(z) == Karte.WALL:
			karte.fest[z] = true
	partie_start.markiere_kartenbauten()   # vorgebaute Türme/Fabriken eines Szenarios
	var kz: Array = d.get("kommandant", [])
	if kz.size() == 2:
		_setze_kommandant(Vector2i(int(kz[0]), int(kz[1])))
	# wie nach einer geschafften Runde: welle eins davor, dann die Bauphase regulär herrichten
	welle = int(d["welle"]) - 1
	_naechste_bauphase()
	namhaft.laden(d.get("namhaft", {}))   # Überlebende stehen am HQ
	if kommandant != null and not brakk_modus:
		kommandant.klon_rest = int(d.get("klon_rest", 0))   # nach der Bauphase, die hat schon weitergezählt
	leben = int(d["leben"])
	budget = int(d["budget"])
	var gesichert: Variant = d.get("auftrag", {})   # Pauls Auftrag der Bauphase (nicht neu ziehen)
	auftrag = (gesichert as Dictionary) if gesichert is Dictionary else {}
	auftrag_letzter = str(d.get("auftrag_letzter", ""))
	gratis_fabriken = int(d.get("gratis_fabriken", 0))
	if not auftrag.has("liste"):
		auftrag = {}   # Spielstand im alten Format (ein einzelner Auftrag)
	_paul_da()
	if paul != null:
		paul.laden(d.get("paul", {}) if d.get("paul", {}) is Dictionary else {})
	if kommandant != null and d.get("held", {}) is Dictionary:
		kommandant.lade_stand(d.get("held", {}))
	freie_waelle = int(d.get("freie_waelle", 0))
	if wirtschaft._nachschub_an():
		freie_stellungen = int(d.get("freie_stellungen", 0))   # sonst gäbe die Bauphase oben sie neu
	variante = int(d.get("variante", 0))
	karte.cp_aktiv = Werte.plan_runde(welle) >= Werte.CHECKPOINTS_AB_WELLE   # _naechste_bauphase schaltet sie nur genau in dieser Runde an
	var feind: Array = d.get("cp_feind", [])
	for i in mini(feind.size(), karte.cp_feind.size()):
		karte.cp_feind[i] = bool(feind[i])
	karte.aktualisiere_pfad()
	karte.queue_redraw()
	if brakk_modus:
		_brakk_fortsetzen(d)
	_speichere_zwischenstand()
	melde(tr("Partie fortgesetzt: Runde %d.") % welle, 5.0)
	if phantom_modus == "verteidigung" and bool(d.get("laeuft", false)):
		phantom_partie.verteidigung_runde_abgebrochen(PhantomPartie.lauf_leben(welle))   # die Runde lief schon


## Für das Nachspielen: Checkpoints auf die Felder der aufgezeichneten Partie setzen.
## Sandbox: Wo steht die eigene Basis? "fest" = alter Platz, "rechts" = zufällig im rechten Drittel,
## "ueberall" = zufällig mit Mindestabstand zum HQ des Gegners, "klick" = der nächste Linksklick auf die Karte setzt sie.
const BASIS_SPALTE_RECHTS: int = 15     # "rechts": ab dieser Spalte
const BASIS_ABSTAND_HQ: float = 8.0     # "ueberall": so weit (Felder) vom HQ des Gegners entfernt
const BASIS_ABSTAND_CP: float = 3.0     # zufällige Basis: so weit von jedem Checkpoint entfernt
var basis_art := "fest"
var _setze_basis := false

func sandbox_basis(art: String) -> void:
	if not sandbox or phase != Phase.BAU:
		return
	stelle_basis(art)


## Basis versetzen: "fest", "rechts", "ueberall" (zufällig) oder "klick" (nächster Linksklick).
func stelle_basis(art: String) -> void:
	_setze_basis = art == "klick"
	if art == "klick":
		melde(tr("Basis setzen: Klick auf ein freies Feld. Rechtsklick bricht ab."), 6.0)
		return
	if art == "fest":
		if not setze_basis(Werte.BASIS_ZELLE):
			melde(tr("Der alte Platz der Basis ist bebaut."), 4.0)
			return
	else:
		var felder: Array[Vector2i] = []
		for y in Werte.ZEILEN:
			for x in range(Werte.ZONE_SPALTEN, Werte.SPALTEN):
				var z := Vector2i(x, y)
				if z == karte.basis or not _basis_moeglich(z):
					continue
				if art == "rechts" and x < roundi(BASIS_SPALTE_RECHTS * Werte.KARTE_FAKTOR):
					continue
				if art == "ueberall" and Vector2(z - Werte.START_ZELLE).length() < BASIS_ABSTAND_HQ * Werte.KARTE_FAKTOR:
					continue
				if art == "ueberall" and not sandbox and (x - 1) * 2 < Werte.SPALTEN:
					continue   # im Spiel steht die Basis ganz in der rechten Kartenhälfte (alle 3 Spalten); Sandbox bleibt frei
				if art == "ueberall" and not sandbox and brakk_modus and order24 == null and float(x - 1) < Werte.SPALTEN * Werte.BRAKK_BASIS_AB_ANTEIL:
					continue   # Brakk-Mode – ganz im letzten Drittel, damit die Gegner nicht zu schnell durchkommen
				var nah := false
				for cp in karte.checkpoints:
					if Vector2(z - cp).length() < BASIS_ABSTAND_CP:
						nah = true
				if not nah:
					felder.append(z)
		if felder.is_empty():
			melde(tr("Kein freies Feld für die Basis gefunden."), 4.0)
			return
		setze_basis(felder[Zufall.ganz(felder.size())])
	basis_art = art


## Die Basis belegt 3×2 Felder (Karte.basis_felder): alle müssen frei, in der Karte und außerhalb der Zone sein.
func _basis_moeglich(z: Vector2i) -> bool:
	for c in Karte.basis_felder(z):
		if not karte.in_karte(c) or c.x < Werte.ZONE_SPALTEN or not karte.ist_frei(c) or karte.checkpoints.has(c):
			return false
	return true


## Rückt ein Basisfeld so weit nach innen, dass die 3×2 Felder in die Karte passen (alte Partien hatten die Basis am Rand).
func basis_einpassen(z: Vector2i) -> Vector2i:
	return Vector2i(clampi(z.x, Werte.ZONE_SPALTEN + 1, Werte.SPALTEN - 2), clampi(z.y, 1, Werte.ZEILEN - 1))


## Versetzt die eigene Basis auf ein freies Feld. false, wenn das Feld nicht geht.
func setze_basis(z: Vector2i) -> bool:
	z = basis_einpassen(z)
	if z != karte.basis and not _basis_moeglich(z):
		return false
	karte.basis = z
	_protokoll["basis"] = [z.x, z.y]
	karte.aktualisiere_pfad()
	karte.queue_redraw()
	return true


## Sandbox – Anführer jederzeit in der Bauphase wechseln (Perks gelten sofort). Steht die Figur auf dem
## Feld, tritt an ihrer Stelle die Figur des neuen Anführers an (Paul hat keine: dann ist das Feld frei).
func sandbox_anfuehrer(id: String) -> void:
	if not sandbox or phase != Phase.BAU or id == Werte.anfuehrer or not Anfuehrer.gueltig(id) == id:
		return
	var z := Karte.KEINE
	if kommandant != null and is_instance_valid(kommandant) and not kommandant.gefallen:
		z = karte.zelle_bei(kommandant.position)
	if kommandant != null and is_instance_valid(kommandant):
		if _auswahl == kommandant:
			_auswahl = null
		einheiten.erase(kommandant)
		kommandant.queue_free()
	kommandant = null
	_setze_anfuehrer(id)
	if paul != null and not PaulModus.passt(self):   # Sandbox-Wechsel weg von Paul
		paul.queue_free()
		paul = null
		Werte.PAUL_ZINS_PLUS = 0.0
	if z != Karte.KEINE and Werte.figur() != "":
		_setze_kommandant(z)
	if _hud != null:
		_hud.baue_kacheln()   # PliPlop, Truppenturm, MG-Nest und Figur [8] nach dem neuen Anführer
	melde(tr("Sandbox: Anführer %s.") % tr(Anfuehrer.name(id)), 3.0)


## Sandbox: Gegnerweg schon ab Runde 1 durch die Checkpoints (eingenommen werden sie weiter erst ab CHECKPOINTS_AB_WELLE).
func sandbox_cp_route(an: bool) -> void:
	karte.cp_route = an
	karte.aktualisiere_pfad()
	karte.queue_redraw()


func setze_checkpoints(felder: Array) -> void:
	for i in mini(felder.size(), karte.checkpoints.size()):
		karte.checkpoints[i] = Vector2i(int(felder[i][0]), int(felder[i][1]))
	karte.aktualisiere_pfad()


func im_kampf() -> bool:
	return phase == Phase.KAMPF


func im_endkampf() -> bool:
	return endkampf


## Stellt HQ und fällige Schleudern in die Zone. Gibt true zurück, wenn eine Schleuder dazukam.
var _zone_gebaut: Dictionary = {}   # Nummer in Werte.ZONENBAUTEN -> steht schon

func _aktualisiere_zone() -> bool:
	var neu := false
	if hq == null:
		hq = _neuer_zonenbau("hq", Werte.START_ZELLE)
	for nr in Werte.ZONENBAUTEN.size():
		var s: Dictionary = Werte.ZONENBAUTEN[nr]
		if (welle if s["art"] == "laser" else Werte.plan_runde(welle)) < int(s["ab_welle"]) or _zone_gebaut.has(nr):   # Laser nach der echten Runde, alles andere nach dem Plan
			continue
		# Merken, was schon steht: Schleudern ziehen um, ihr Feld sagt also nichts mehr aus.
		_zone_gebaut[nr] = true
		_neuer_zonenbau(s["art"], s["zelle"])
		neu = true
	return neu


func _neuer_zonenbau(art: String, zelle: Vector2i) -> Zonenbau:
	var b := Zonenbau.new()
	figuren.add_child(b)
	b.start(self, karte, art, zelle)
	zonenbauten.append(b)
	return b


## Startfeld für den nächsten Gegner: irgendwo in der Zone (verteilt, nicht gebündelt) –
## oder der eingenommene Checkpoint, an dem die Welle startet.
func _spawn_zelle() -> Vector2i:
	if not _ausgaenge.is_empty() and str(_ausgaenge[0]) == "zone2" and not Werte.ZONE2_AUSGAENGE.is_empty():
		return Zufall.waehle(Werte.ZONE2_AUSGAENGE)   # zweite Hälfte des Trupps aus der zweiten Zone
	if phantom_modus != "" or Werte.KARTE_WELLEN.has(welle):   # eigene Wellen eines Szenarios kommen wie geplant
		# Phantom-Modus: jeder Trupp kommt geschlossen an seinem Ausgang heraus, damit die geplante Reihenfolge hält.
		# Ein gewählter Ausgang (oben/unten) gilt immer – auch wenn ein eingenommener Checkpoint sonst der
		# Startpunkt wäre. Nur „Mitte“ startet dann am Checkpoint.
		var ausgang := str(_ausgaenge[0]) if not _ausgaenge.is_empty() else ""
		if ausgang == "" and _start_zelle == Werte.START_ZELLE and not Werte.EINGAENGE.is_empty():
			return _naechster_eingang()   # Karte mit Eingängen
		if ausgang != "" or _start_zelle == Werte.START_ZELLE:
			return Werte.AUSGAENGE.get(ausgang, Werte.START_ZELLE)
		return _start_zelle
	if _start_zelle != Werte.START_ZELLE:
		return _start_zelle
	if not _ausgaenge.is_empty() and str(_ausgaenge[0]) == "mitte":
		return Werte.AUSGAENGE[""]   # ausdrücklich der mittlere Ausgang, nicht verteilt
	if not _ausgaenge.is_empty() and Werte.AUSGAENGE.has(str(_ausgaenge[0])) and str(_ausgaenge[0]) != "":
		return Werte.AUSGAENGE[str(_ausgaenge[0])]   # der Plan nennt den Ausgang auch im normalen Spiel
	if not Werte.EINGAENGE.is_empty():
		return _naechster_eingang()   # Karte mit Eingängen – nur dort, abwechselnd
	if Werte.plan_runde(welle) <= Werte.HAUPTLINIE_BIS:
		return Werte.START_ZELLE   # die ersten Runden: alle über die Hauptlinie, nichts verteilt sich
	return Vector2i(Zufall.ganz(Werte.ZONE_SPALTEN), Zufall.ganz(Werte.ZEILEN))


## Wo kommen die Gegner der kommenden (in der Welle: der laufenden) Welle heraus? Startfeld -> Anzahl,
## nach den Regeln von _spawn_zelle, aber mit dem Start, den die Karte jetzt hat (nach einer Einnahme: der Checkpoint).
## Verteilte Runden (aus der ganzen Zone): Mitte als Hauptweg, oberer und unterer Rand mit 0 als Nebenwege.
## Leer = keine Myriaden-Wellen (Befehl 24) – dann zeigt die Karte den Weg wie bisher.
func weg_quellen() -> Dictionary:
	if order24 != null or karte == null:
		return {}
	var w: Dictionary = _welle if phase == Phase.KAMPF and not _welle.is_empty() else naechste_welle()
	var start: Vector2i = karte.start_zelle() if karte.start_index() >= 0 else Werte.START_ZELLE
	var geplant := phantom_modus != "" or Werte.KARTE_WELLEN.has(welle)
	var trupps: Array = w.get("trupps", [])
	var ausgaenge: Array = w.get("ausgaenge", [])
	var q := {}
	for i in trupps.size():
		var a := str(ausgaenge[i]) if i < ausgaenge.size() else ""
		var z := start
		if start == Werte.START_ZELLE and not Werte.EINGAENGE.is_empty() and (a == "" or not geplant):
			z = Werte.EINGAENGE[(i + 1) % Werte.EINGAENGE.size()]   # reihum wie _naechster_eingang
		elif geplant and (a != "" or start == Werte.START_ZELLE):
			z = Werte.AUSGAENGE.get(a, Werte.START_ZELLE)
		q[z] = int(q.get(z, 0)) + (trupps[i] as Array).size()
	if q.is_empty():
		q[start] = 0
	if not geplant and start == Werte.START_ZELLE and Werte.EINGAENGE.is_empty() and Werte.plan_runde(welle) > Werte.HAUPTLINIE_BIS:
		for z: Vector2i in [Vector2i(0, 1), Vector2i(0, Werte.ZEILEN - 2)]:
			q[z] = int(q.get(z, 0))
	return q


## Jeder Trupp mit mindestens zwei Mitgliedern wird nach Köpfen halbiert; die zweite Hälfte
## kommt gleichzeitig aus der zweiten Zone. Einzelne (Belagerungsturm) wechseln sich ab.
func _zange_teilen() -> void:
	var s: Array = []
	var p: Array = []
	var a: Array = []
	var l: Array = []
	var d: Array = []
	var e: Array = []
	var f: Array = []
	var einzeln := 0
	for i in _schlange.size():
		var typen: Array = _schlange[i]
		if typen.size() < 2:
			s.append(typen)
			p.append(_pausen[i])
			a.append("zone2" if einzeln % 2 == 1 else str(_ausgaenge[i]))
			l.append(_locker[i])
			d.append(_dicht[i])
			e.append(_eliten[i])
			f.append(_formen[i])
			einzeln += 1
			continue
		var haelfte := ceili(typen.size() / 2.0)
		s.append(typen.slice(0, haelfte))
		p.append(_pausen[i])
		a.append(str(_ausgaenge[i]))
		l.append(_locker[i])
		d.append(_dicht[i])
		e.append(_eliten[i])
		f.append(_formen[i])
		s.append(typen.slice(haelfte))
		p.append(-Werte.TRUPP_PAUSE)   # gleich hinterher: beide Hälften sind zur selben Zeit unterwegs
		a.append("zone2")
		l.append(_locker[i])
		d.append(_dicht[i])
		e.append("")
		f.append(_formen[i])
	_schlange = s
	_pausen = p
	_ausgaenge = a
	_locker = l
	_dicht = d
	_eliten = e
	_formen = f


## Aus der zweiten Zone geht es nur über Checkpoint 2, aus der linken nur über Checkpoint 1.
func _zange_route(g: Gegner) -> void:
	if Werte.in_zone2(karte.zelle_bei(g.position)):
		g._ziel = maxi(g._ziel, 1)
	else:
		g.ohne_cp = 1
	g.plane_neu()


## Eingänge reihum – die Gegner einer Welle teilen sich auf alle Eingänge auf.
var _eingang_nr := 0

func _naechster_eingang() -> Vector2i:
	_eingang_nr += 1
	return Werte.EINGAENGE[_eingang_nr % Werte.EINGAENGE.size()]


# ------------------------------------------------------------------ Ablauf

var _zieh_von := Karte.KEINE   # Fabrik, von der gerade ein Zuweisungspfeil gezogen wird
var _wall_letzte := Karte.KEINE   # letztes Feld beim Wall-Ziehen (Lücken dazwischen werden aufgefüllt)
var kommandant: Kommandant = null   # Brakk, einmal pro Partie
var klonmaschine: Klonmaschine = null
var panzer_durch := false   # Batterie „Von oben“ – der laufende Treffer ignoriert Panzerung
var schuss_herkunft := Vector2.INF   # woher der gerade ausgeteilte Schaden kommt (Schildträger); INF = Fläche/unbekannt
var _trupp_zelle := Vector2i.ZERO   # Startfeld des Trupps, der gerade entsteht


func _aktualisiere_zuweisung() -> void:
	var f := Karte.KEINE
	if _fabrikmenue != null and _fabrikmenue.visible and fabriken.has(_fabrikmenue.zelle):
		f = _fabrikmenue.zelle
	elif _zieh_von != Karte.KEINE and fabriken.has(_zieh_von):
		f = _zieh_von   # Tafel beim Pfeilziehen ausgeblendet: die Zuweisungen bleiben sichtbar
	var ziele: Array = zugewiesen(f) if f != Karte.KEINE else []
	if f != Karte.KEINE and _ist_besatzung(f):
		ziele = ziele + stufenwerk.zugewiesene_tuerme(f)
	if f != karte.zuweis_fabrik or ziele != karte.zuweis_ziele:
		karte.zuweis_fabrik = f
		karte.zuweis_ziele = ziele
		karte.queue_redraw()


var kamera_2d: Kamera2D = null
var _zoomregler: Zoomregler
var _zoom_grund: Control
var _sandbox_leiste: Control


## Zoom-Regler rechts am Rand (16.11.): oben = nah, unten = ganze Karte. Gilt für HD-2D und die 2D-Kamera; das Mausrad stellt ihn mit.
## selbst gezeichnet im UI-Raster (ui/zoomregler.gd) statt VSlider mit Theme-Standard.
func _baue_zoomregler(ebene: CanvasLayer) -> void:
	_zoomregler = Zoomregler.new()
	Bildflaeche.an_kante(_zoomregler, Vector2(1236, 250), Vector2(1.0, 0.5))   # rechte Kante, mittig in der Höhe
	_zoom_grund = _zoomregler
	ebene.add_child(_zoomregler)
	_zoomregler.gestellt.connect(_zoom_gestellt)
	_zoomregler.ansicht_gedrueckt.connect(func():
		if hd != null:
			hd.draufsicht_umschalten())

## 0 = ganz heraus, 1 = ganz nah (für die Kampfgeräusche).
func zoom_anteil() -> float:
	if hd != null:
		return hd.zoom_anteil()
	if kamera_2d != null:
		return kamera_2d.zoom_anteil()
	return 1.0


func _zoom_gestellt(anteil: float) -> void:
	if hd != null:
		hd.setze_zoom_anteil(anteil)
	elif kamera_2d != null:
		kamera_2d.setze_zoom_anteil(anteil)


var _laufband_vor_pause := false


func _zoomregler_nachziehen() -> void:
	if _zoomregler == null:
		return
	# solange ein Fenster offen ist (Ankerfenster, Übersicht, Formationen, Pause), stört der Regler nur (16.11.)
	_zoomregler.ansicht_an = hd != null
	# Pause-Menü oder Startmenü offen – der Taktikplaner verschwindet und kommt danach wieder
	if _laufband != null:
		var verdeckt: bool = _hud.pausiert() or _menue != null
		if verdeckt and _laufband.visible:
			_laufband.visible = false
			_laufband_vor_pause = true
		elif not verdeckt and _laufband_vor_pause:
			_laufband_vor_pause = false
			_laufband.visible = true
	_zoom_grund.visible = not (_fabrikmenue.visible or _lexikon.visible or _nachschlag.visible or _hud.pausiert() \
		or (_ende != null and _ende.visible) or (_hud.held_menue.visible and _hud.held_menue.position.x > _hud.BREITE / 2.0) or (_laufband != null and _laufband.visible) \
		or (is_instance_valid(_sandbox_leiste) and _sandbox_leiste.is_visible_in_tree() and _sandbox_leiste._offen))   # die offene Sandbox-Leiste liegt darüber
	# rechts am Rand – neben der Sandbox-Leiste, wenn die offen ist
	var x := 1236.0
	if is_instance_valid(_sandbox_leiste) and _sandbox_leiste.is_visible_in_tree() and _sandbox_leiste._offen:
		x = minf(x, _sandbox_leiste.position.x - 42.0)   # eingeklappt liegt nur der Kopf oben – dann ganz an den Rand
	x = roundf(x / 2.0) * 2.0   # auf ganze UI-Pixel (scharf bei 720p und 1080p)
	_zoom_grund.position.x = x if absf(_zoom_grund.position.x - x) < 1.0 else lerpf(_zoom_grund.position.x, x, 0.25)
	var a := -1.0
	if hd != null:
		a = hd.zoom_anteil()
	elif kamera_2d != null:
		a = kamera_2d.zoom_anteil()
	if a >= 0.0:
		_zoomregler.setze(a)   # setze() lässt den Wert in Ruhe, solange der Griff gezogen wird


func _process(delta: float) -> void:
	schuss_herkunft = Vector2.INF
	if Werte.grafik_neu:
		_turmbilder_abgleichen()
	elif not turmbilder.is_empty():
		for t in turmbilder.values():
			(t as Node).queue_free()
		turmbilder.clear()
	if Werte.grafik_hd != (hd != null):
		# Grafik im Startmenü umgestellt: 3D-Ansicht an- bzw. abbauen
		if hd == null:
			hd = HdAnsicht.new()
			add_child(hd)
			hd.einrichten(self)
		else:
			hd.queue_free()
			hd = null
	if (hd == null) != (kamera_2d != null):
		# 2D-Kamera: schwenkt und zoomt auf der großen Karte (auf der normalen steht sie fest)
		if kamera_2d == null:
			kamera_2d = Kamera2D.new()
			kamera_2d.spiel = self
			add_child(kamera_2d)
			ShaderHalter.vorwaermen(self)   # 2D-Ansicht: die 2D-Shader des Katalogs gleich übersetzen (Browser)
		else:
			kamera_2d.queue_free()
			kamera_2d = null
	_zoomregler_nachziehen()
	_aktualisiere_zuweisung()
	schadensquelle = ""   # wer gerade Schaden macht, setzt sich selbst (Truppe, Turm, Batterie, Brandfeld)
	schuetze = null
	_aktualisiere_vorschau()
	_aktualisiere_sichtanzeige()
	_bauzeit_tick(delta)
	if _hud == null or not _hud.pausiert():
		_patt_tick(minf(delta / maxf(Engine.time_scale, 0.01), 0.5))   # Echtzeit; ein Hänger zählt höchstens 0,5 s
		if _menue == null and phase != Phase.ENDE and szenario_editor == null:
			Profil.uhr_tick(minf(delta / maxf(Engine.time_scale, 0.01), 0.5))   # Spielzeit fürs Profil
	_aktualisiere_hud(delta)
	energieschild.pflege()
	# Brakk-Mode – doppelt so lange Schritte, und ein langsames Bild holt höchstens BRAKK_MAX_SCHRITTE nach
	Werte.sim_mal = Werte.BRAKK_SIM_MAL if brakk_modus else 1
	Engine.max_physics_steps_per_frame = Werte.BRAKK_MAX_SCHRITTE if brakk_modus else 8
	# 9a: Tempo (Taste F, Brakk-Mode, Zeitlupe) wirkt ueber die Zahl der Simulationsschritte je Sekunde, nicht ueber ihre Laenge
	Engine.physics_ticks_per_second = maxi(1, roundi(60.0 * Engine.time_scale / Werte.SPIELTEMPO / float(Werte.sim_mal)))


## 9a: Kampf-Simulation mit fester Schrittweite (Werte.SIM_SCHRITT). Tempo x3 = dreimal so viele Schritte je Sekunde,
## nicht dreimal so grosse – so verlaeuft eine Partie bei jedem Tempo und jeder Bildrate gleich.
func _physics_process(_takt: float) -> void:
	if turmfeuer != null:
		turmfeuer.pp_takt(Werte.sim_schritt())   # PliPlop rollt (auch zwischen den Wellen), Breitwalzen-Liste
	if phase != Phase.KAMPF:
		return
	var delta := Werte.sim_schritt()   # im Brakk-Mode doppelt so lang
	schuss_herkunft = Vector2.INF
	schadensquelle = ""
	schuetze = null
	energieschild.pflege(delta)   # mit Schritt – der Schildtrupp lädt nach
	_kampf_tick += 1
	_abstand_halten(delta)

	_spawn_tick(delta)
	wurf_schleuder.tick(delta)
	elitewellen.tick(delta)   # Boss und Katapult-Salven der Elitewellen
	_cp_log()
	_ausfaelle_tick(delta)
	_fabriken_tick(delta)

	_kampf_sek += delta
	Auftraege.takt(self)   # Pauls Aufträge mit Frist (z. B. Volle Besatzung)
	_braende_wirken(delta)
	if Werte.stufen_aktiv():
		stufenwerk.tick(delta)   # Plasmapfützen
	turmfeuer.tick(delta)
	turm_stufe4.tick(delta)   # Stufe-4-Verwandlungen
	truppenturm.tick(delta)   # Truppenturm (Läufe, Werkstatt-Pilot, Wandelturm)
	mg_stellung.huelsen_wirken(delta)   # MG-Stellung, Hülsenregen
	mg_stellung.tick(delta)   # Feuerstoß und Abkühlen (nur außerhalb Brakk-Mode und Phantom-Angriff)
	_mg_besetzt_zeigen()
	turmfeuer.magnete(delta)
	turmfeuer.batterien(delta)
	_checkpoints_halten(delta)
	_minen_pruefen()

	_sprengziele_zeigen()
	_welle_zu_ende(delta)


## Zwei Trupps aus verschiedenen Ausgängen sollen die Zone gleichzeitig verlassen. Wer den
## kürzeren Weg bis zum Zonenrand hat, wartet entsprechend länger (Schritte bis x ≥ ZONE_SPALTEN, durch das Tempo).
func _zange_gleichziehen(a: Array, b: Array) -> void:
	var alle: Array = []
	for m in a + b:
		if is_instance_valid(m) and not m._tot:
			alle.append(m)
	var weit := 0
	var schritte := {}
	for m in alle:
		var n := 0
		for i in range(m._index, m._weg.size()):
			if (m._weg[i] as Vector2i).x >= Werte.ZONE_SPALTEN:
				break
			n += 1
		schritte[m] = n
		weit = maxi(weit, n)
	for m in alle:
		var t: float = maxf(0.3, float(m.daten["tempo"]))
		m.warte_noch += float(weit - int(schritte[m])) / t


## Teile von _physics_process – gleiche Reihenfolge wie vorher.
## Gegner aus der Wellenschlange: Trupp für Trupp an derselben Stelle, Staffel und Pausen nach Plan.
func _spawn_tick(delta: float) -> void:
	if endkampf and _schlange.is_empty():
		# letzte Runde: nach kurzer Pause beginnt dieselbe Reihe Trupps von vorn
		_lade_durchgang()
		_spawn_in = Werte.ENDKAMPF_PAUSE * endkampf_dehnung()   # jede Schleife braucht länger
	if not _schlange.is_empty():
		_spawn_in -= delta
		if _spawn_in <= 0.0:
			var typen: Array = _schlange[0]
			var typ: String = typen.pop_front()
			if _trupp.is_empty():
				_trupp_zelle = _spawn_zelle()   # gebündelt: der ganze Trupp startet am selben Fleck
			var g := _neuer_gegner(typ, _trupp_zelle, _erstes_ziel)
			if Werte.ZONE2.size != Vector2i.ZERO and karte.checkpoints.size() >= 2:
				_zange_route(g)
			g.trupp = _trupp
			_trupp.append(g)
			# In der Zone wartet der Trupp, bis er vollständig ist, und läuft dann gemeinsam los
			g.wartet = not typen.is_empty() and _trupp_zelle.x < Werte.ZONE_SPALTEN
			if typen.is_empty():
				# Trupp vollständig: Schildträger gehen vor, der Rest folgt ein paar Sekunden später
				var mit_schild := false
				for m in _trupp:
					if is_instance_valid(m) and m.rolle == "schild":
						mit_schild = true
				# große Trupps gehen gestaffelt los (Kolonne statt Klumpen), Schildträger zuerst
				# lockere Formation mit deutlich mehr Abstand (gegen Flächenschaden)
				var ist_locker := not _locker.is_empty() and bool(_locker[0])
				var ist_dicht := not _dicht.is_empty() and bool(_dicht[0])
				var staffel := Werte.LOCKER_STAFFEL_SEK if ist_locker else (Werte.DICHT_STAFFEL_SEK if ist_dicht else Werte.TRUPP_STAFFEL_SEK)
				# Kommt der nächste Trupp sofort hinterher (pause ≤ −TRUPP_PAUSE), wartet dieser in der Zone,
				# bis der andere vollständig ist – beide laufen dann gemeinsam los.
				var zange_warte := 0.0
				if _pausen.size() >= 2 and float(_pausen[1]) <= -Werte.TRUPP_PAUSE and _schlange.size() >= 2 and _trupp_zelle.x < Werte.ZONE_SPALTEN:
					zange_warte = 0.6 + float((_schlange[1] as Array).size()) * float(_welle["abstand"])
				if brakk_modus:
					staffel *= BRAKK_ABSTAND_MAL   # Brakk-Mode – enger beisammen
				for m in _trupp:
					if is_instance_valid(m):
						m.locker = ist_locker
				var form := str(_formen[0]) if not _formen.is_empty() and _trupp_zelle.x < Werte.ZONE_SPALTEN else ""
				if form != "":
					Formation.stelle_auf(_trupp, form)
				var k := 0
				for m in _trupp:
					if is_instance_valid(m):
						if form != "":
							m.warte_noch += zange_warte
							m.wartet = false
							continue
						if mit_schild and m.rolle != "schild" and _trupp_zelle.x < Werte.ZONE_SPALTEN:
							m.warte_noch = Werte.SCHILD_VORLAUF_SEK
						if _trupp_zelle.x < Werte.ZONE_SPALTEN and m.rolle != "schild":
							m.warte_noch += k * staffel
							k += 1
						m.warte_noch += zange_warte
						m.wartet = false
				if zange_warte > 0.0:
					_zange_partner = _trupp.duplicate()
				elif not _zange_partner.is_empty():
					_zange_gleichziehen(_zange_partner, _trupp)
					_zange_partner = []
				# Trupp vollständig: nach einer Pause kommt der nächste (der Plan kann sie verlängern oder kürzen)
				_schlange.pop_front()
				_pausen.pop_front()
				if not _ausgaenge.is_empty():
					_ausgaenge.pop_front()
				if not _locker.is_empty():
					_locker.pop_front()
				if not _dicht.is_empty():
					_dicht.pop_front()
				if not _formen.is_empty():
					_formen.pop_front()
				if not _eliten.is_empty():
					_eliten.pop_front()
				_elite_gesetzt = false
				_trupp = []
				_trupp_nr += 1
				_spawn_in += Werte.ENDKAMPF_TRUPP_PAUSE * endkampf_dehnung() if endkampf else Werte.TRUPP_PAUSE
				if not _pausen.is_empty():
					_spawn_in = maxf(_spawn_in + float(_pausen[0]), 0.6)
				if brakk_modus:
					_spawn_in = maxf(_spawn_in * BRAKK_PAUSE_MAL, 0.4)   # Brakk-Mode – kürzere Pausen
			else:
				_spawn_in += _welle["abstand"]


## Testausgabe der Checkpoint-Lage (nur mit TD_CP_LOG).
func _cp_log() -> void:
	if OS.get_environment("TD_CP_LOG") != "" and welle == int(OS.get_environment("TD_CP_LOG")) and Engine.get_process_frames() % 240 == 0:
		var zeilen := []
		for e in einheiten:
			zeilen.append("%s%s@%s->%s%s" % [e.daten["name"].substr(0, 4), ["Z", "P", "B", "I"][e.zustand], karte.zelle_bei(e.position), e._marschziel, "*" if ist_einnehmer(e) else ""])
		print("CP t=%.0f feind=%s ruhig=%s gegner=%d | %s" % [_kampf_sek, karte.cp_feind, karte.checkpoints.map(func(c): return ist_ruhig(karte.mitte(c), Werte.CHECKPOINT_RUHE * Werte.ZELLE)), gegner.size(), " ".join(zeilen)])


## Zerschossene Bauten: nach ihrer Ausfallzeit wieder instand.
func _ausfaelle_tick(delta: float) -> void:
	for z: Vector2i in _ausfall_zeit.keys():
		_ausfall_zeit[z] = float(_ausfall_zeit[z]) - delta
		if _ausfall_zeit[z] <= 0.0 or not karte.ausgefallen.has(z):
			_ausfall_zeit.erase(z)
			if karte.ausgefallen.has(z):
				repariere(z, true)


## Fabriken produzieren Truppen.
func _fabriken_tick(delta: float) -> void:
	for z: Vector2i in fabriken:
		var f: Dictionary = fabriken[z]
		if karte.ausgefallen.has(z):
			f["timer"] = 0.0   # zerschossen: produziert bis zum Ende der Runde nichts
			continue
		if elitewellen.fabrik_gestoppt(z):
			continue   # EMP oder Kleber vor dem Ausgang – die Produktion hält an
		if (f["einheiten"] as Array).size() >= truppen_limit(z):
			f["timer"] = 0.0
			karte.fortschritt[z] = 1.0
			continue
		f["timer"] += delta
		karte.fortschritt[z] = f["timer"] / produktion_sek()
		if f["timer"] >= produktion_sek():
			f["timer"] = 0.0
			var e := Einheit.new()
			figuren.add_child(e)
			e.start(self, karte, f["typ"], z, int(f.get("stufe", 0)), str(f.get("faehigkeit", "")), str(f.get("wahl2", "")))
			if brakk_modus and int(f.get("stufe", 0)) >= 1:
				e.max_leben *= BRAKK_STUFE1_LEBEN   # statt der dritten Truppe
				e.leben = e.max_leben
			if brakk_modus and str(f.get("ring", "")) == "plasmagel":
				e.daten["schaden"] = float(e.daten["schaden"]) * BRAKK_GEL_FELD_SCHADEN   # Gel-Feld war am stärksten
			if order24 != null:
				order24.neue_einheit(e)   # Befehl 24 – Truppen schwächer
			einheiten.append(e)
			(f["einheiten"] as Array).append(e)
			turm_pfade.neue_truppe(f, e)
			if order24 != null and order24.eins_je_takt():
				return


## Sprenger sichtbar machen: ihr Ziel blinkt während der Runde.
func _sprengziele_zeigen() -> void:
	var ziele: Array[Vector2i] = []
	for g in gegner:
		if g.rolle == "sprenger" and g.sprengt() != Karte.KEINE:
			ziele.append(g.sprengt())
	karte.sprengziele_aktiv = ziele


## Kein Gegner mehr da: Nachspiel für den Checkpoint, dann ist die Welle geschafft.
func _welle_zu_ende(delta: float) -> void:
	if not endkampf and _schlange.is_empty() and _wurf_schlange.is_empty() and _wurf_aktiv.is_empty() and gegner.is_empty() and _im_flug == 0 and phase == Phase.KAMPF and elitewellen.fertig():
		# Kein Gegner mehr da: Die zugeteilte Truppe bekommt noch etwas Zeit, einen verlorenen Checkpoint zurückzuholen.
		if _nachspiel < Werte.NACHSPIEL_MAX and _truppe_kann_checkpoint_holen():
			if _nachspiel == 0.0:
				melde(tr("Eine Truppe holt den verlorenen Checkpoint zurück ..."), 4.0)
			_nachspiel += delta
			return
		if OS.get_environment("TD_CP_LOG") != "" and karte.cp_feind.has(true):
			var zeilen := []
			for e in einheiten:
				zeilen.append("%s%s@%s->%s%s L%d" % [e.daten["name"].substr(0, 4), ["Z", "P", "B", "I"][e.zustand], karte.zelle_bei(e.position), e._marschziel, "*" if ist_einnehmer(e) else "", e.leben])   # sprache: fest
			print("ENDE R%d nachspiel=%.1f feind=%s kann=%s | %s" % [welle, _nachspiel, karte.cp_feind, _truppe_kann_checkpoint_holen(), " ".join(zeilen)])
		_welle_geschafft()


## Würfe wohnen in scripts/wurf_schleuder.gd (`wurf_schleuder`). Diese zwei
## Weiterleitungen bleiben, weil das Laufband sie über `spiel` aufruft.
func wurf_standorte() -> Array:
	return wurf_schleuder.standorte()


func waehle_wurfziel(trupp: Dictionary) -> void:
	wurf_schleuder.waehle_ziel(trupp)



## Gibt es einen vom Gegner gehaltenen Checkpoint, zu dem eine freie Bodentruppe einen Weg hat?
func _truppe_kann_checkpoint_holen() -> bool:
	if not karte.cp_aktiv:
		return false
	for i in karte.checkpoints.size():
		if not karte.cp_feind[i]:
			continue
		for e in einheiten:
			# Sind alle Gegner weg, darf auch eine Truppe aus einer Stellung gehen (siehe raeumen()).
			if e.in_batterie() or e.daten.get("pilot", false):
				continue
			var hier := karte.zelle_bei(e.position)
			if _held_holt_nicht(e) and hier != karte.checkpoints[i]:
				continue   # der Held läuft nicht hin; nur wenn er schon darauf steht, holt er ihn
			if hier == karte.checkpoints[i] or not karte.einheiten_weg(hier, karte.checkpoints[i]).is_empty():
				return true
	return false


## Kein Gegner mehr auf dem Feld und keiner mehr unterwegs: Jetzt holt die nächste Truppe einen verlorenen Checkpoint
## zurück – notfalls verlässt sie dafür ihre Stellung. Sonst startet die nächste Welle von dort.
## Aufräumen: Darf diese Truppe ihre Stellung verlassen? Nur für Gegner, die feststehen oder die niemand mehr trifft,
## und höchstens AUFRAEUM_JAEGER_JE_GEGNER Truppen je solchem Gegner (15.11.: vorher stieg jede Truppe ohne Ziel ab).
var _jaeger: Array = []

func darf_absteigen(e: Einheit) -> bool:
	var ziele := 0
	for g in gegner:
		if not _geschuetzt(g) and g.rest_weg() < (1 << 20) and g.draussen >= Werte.AUFRAEUM_DRAUSSEN_SEK and (g._stand >= Werte.AUFRAEUM_STEHT_SEK or g.ohne_treffer >= Werte.AUFRAEUM_OHNE_TREFFER_SEK):
			ziele += 1
	if ziele == 0:
		return false
	_jaeger = _jaeger.filter(func(u): return is_instance_valid(u) and einheiten.has(u) and u.am_boden())
	if _jaeger.size() >= ziele * Werte.AUFRAEUM_JAEGER_JE_GEGNER:
		return false
	_jaeger.append(e)
	return true


## Platz auf dem Feld (15.11.): Gegner untereinander und eigene Bodentruppen untereinander schieben sich sanft auseinander,
## bis sie sich nach ihrem Radius nicht mehr überlappen. Geschoben wird nur innerhalb des eigenen Felds oder auf freie Felder.
func _abstand_halten(delta: float) -> void:
	var haerte := clampf(Werte.ABSTAND_HAERTE * delta, 0.0, 0.5)
	var gs: Array = []
	for g in gegner:
		if is_instance_valid(g) and not g._tot and not g._auf_wall:
			gs.append([g, maxf(g.radius(), Werte.LOCKER_RADIUS * Werte.ZELLE) if g.locker else g.radius()])
	_schiebe(gs, haerte, false)
	var es: Array = []
	var r := Werte.TRUPPE_RADIUS * Werte.ZELLE
	for e in einheiten:
		if is_instance_valid(e) and not (e is Kommandant) and e.zustand == Einheit.Zustand.BODEN and karte.ist_frei(karte.zelle_bei(e.position)) and not e._im_tor():
			es.append([e, r])
	_schiebe(es, haerte, true)


func _schiebe(liste: Array, haerte: float, _truppen: bool) -> void:
	var n := liste.size()
	if n < 2:
		return
	var schub: Array[Vector2] = []
	schub.resize(n)
	schub.fill(Vector2.ZERO)
	for i in n:
		var a: Node2D = liste[i][0]
		var ra: float = liste[i][1]
		for j in range(i + 1, n):
			var b: Node2D = liste[j][0]
			var rb: float = liste[j][1]
			var abstand := a.position - b.position
			var d := abstand.length()
			var soll := ra + rb
			if d >= soll:
				continue
			var richtung := abstand / d if d > 0.01 else Vector2.RIGHT.rotated(Zufall.f() * TAU)
			# Schwere schieben Leichte: Anteile nach Fläche (Radius²)
			var ma := ra * ra
			var mb := rb * rb
			var tief := (soll - d) * haerte
			schub[i] += richtung * tief * mb / (ma + mb)
			schub[j] -= richtung * tief * ma / (ma + mb)
	for i in n:
		if schub[i] == Vector2.ZERO:
			continue
		var u: Node2D = liste[i][0]
		var neu := u.position + schub[i]
		var alt_z := karte.zelle_bei(u.position)
		var neu_z := karte.zelle_bei(neu)
		if neu_z == alt_z or karte.ist_frei(neu_z):
			u.position = neu


func raeumen() -> bool:
	return phase == Phase.KAMPF and not endkampf and gegner.is_empty() and _schlange.is_empty() and _wurf_schlange.is_empty() and _wurf_aktiv.is_empty() and _im_flug == 0 and elitewellen.fertig()


## Aufräumen am Rundenende: Es kommt nichts mehr nach (kein Trupp, kein Wurf, kein Belagerungsturm, der Myr-Drohnen absetzt),
## aber es leben noch Gegner. Dann dürfen Truppen ohne Ziel ihre Stellung verlassen und den Übrigen hinterhergehen.
func aufraeumen() -> bool:
	if order24 != null:
		return false   # Order 24 – Truppen verfolgen nur, wenn Order24 es sagt
	if phase != Phase.KAMPF or endkampf or gegner.is_empty() or not _schlange.is_empty() or not _wurf_schlange.is_empty() or not _wurf_aktiv.is_empty() or _im_flug > 0:
		return false
	if gegner.size() > Werte.AUFRAEUM_HOECHSTENS_GEGNER:
		return false   # noch ein ganzer Trupp unterwegs: die Stellungen bleiben besetzt
	for g in gegner:
		if g.rolle == "belagerung" and not g.vorstoss:   # ein vorrückender Turm ist ein gewöhnlicher Gegner
			return false
	return true


## Aufräumen: Feld des nächsten erreichbaren Gegners (Luftlinie), nicht in der Zone und nicht oben auf einem Wall. KEINE = keiner.
func jagdziel(e: Einheit) -> Vector2i:
	var hier := karte.zelle_bei(e.position)
	var grenze := Werte.ZONE_SPALTEN + Werte.ZONE_ABSTAND
	var bestes := Karte.KEINE
	var beste := INF
	for g in gegner:
		var z := karte.zelle_bei(g.position)
		if _geschuetzt(g) or z.x < grenze or not karte.ist_frei(z):
			continue
		var d := e.position.distance_squared_to(g.position)
		if d >= beste:
			continue
		if z != hier and karte.einheiten_weg(hier, z).is_empty():
			continue
		beste = d
		bestes = z
	return bestes


## Pro verlorenem Checkpoint geht nur eine Truppe zurückholen (die nächste Bodentruppe); die anderen kämpfen weiter.
var _cp_einnehmer: Dictionary = {}   # Checkpoint-Index -> Einheit

func darf_checkpoint_holen(e: Einheit, cp: Vector2i) -> bool:
	var i := karte.checkpoints.find(cp)
	if i < 0:
		return false
	var amt = _cp_einnehmer.get(i)
	var alle := raeumen()
	if is_instance_valid(amt) and einheiten.has(amt) and (amt.am_boden() or (alle and amt.in_stellung())) and not _held_holt_nicht(amt):
		# Bei der regelmäßigen Zuteilung (e == null) prüfen, ob die Truppe noch hinkommt; sonst neu vergeben.
		var da := karte.zelle_bei(amt.position)
		if e != null or da == cp or not karte.einheiten_weg(da, cp).is_empty():
			return amt == e
	var bester: Einheit = null
	var beste_weite := 1 << 30
	for u in einheiten:
		# Auch wer gerade zu einer Stellung unterwegs ist, kommt in Frage: der Checkpoint geht vor.
		if not (u.am_boden() or (alle and u.in_stellung())) or u.daten.get("pilot", false) or _held_holt_nicht(u):
			continue
		# Wer schon einen anderen Checkpoint zurückholt, bleibt dabei: jeder verlorene Checkpoint bekommt seine eigene Truppe.
		var vergeben := false
		for k in _cp_einnehmer:
			if k != i and _cp_einnehmer[k] == u and k < karte.checkpoints.size() and karte.cp_feind[k]:
				vergeben = true
		if vergeben:
			continue
		var hier := karte.zelle_bei(u.position)
		var w := 0 if hier == cp else karte.einheiten_weg(hier, cp).size()   # Fußweg, nicht Luftlinie
		if hier != cp and w == 0:
			continue
		if w < beste_weite:
			beste_weite = w
			bester = u
	_cp_einnehmer[i] = bester
	return bester == e


## Kommandanten (Brakk, Paul, Sonde 7, Irrtürmer) erben von Einheit, laufen aber nie zu einem Checkpoint:
## Als Einnehmer würden sie die Stelle blockieren. Befehl 24 bleibt wie bisher.
func _held_holt_nicht(u: Einheit) -> bool:
	return order24 == null and u is Kommandant


## Ist diese Truppe gerade dafür eingeteilt, einen verlorenen Checkpoint zurückzuholen?
## Das geht vor: Sie besetzt solange keine Stellung neu.
func ist_einnehmer(e: Einheit) -> bool:
	for i in _cp_einnehmer:
		if _cp_einnehmer[i] == e and i < karte.checkpoints.size() and karte.cp_feind[i]:
			return true
	return false


## Spur der Fahnenträger: Wer ihr folgt, stürmt in seinem Tempo mit.
var _fahnenspur: Array = []   # [Punkt, Restzeit]
var _spur_in := 0.0
var _zuteilung_in := 0.0

func auf_fahnenspur(punkt: Vector2) -> bool:
	var r := Werte.FAHNE_SPUR_RADIUS * Werte.ZELLE
	for s: Array in _fahnenspur:
		if punkt.distance_squared_to(s[0]) <= r * r:
			return true
	return false


func _pflege_fahnenspur(delta: float) -> void:
	for s: Array in _fahnenspur:
		s[1] -= delta
	_fahnenspur = _fahnenspur.filter(func(s): return s[1] > 0.0)
	_spur_in -= delta
	if _spur_in > 0.0:
		return
	_spur_in = 0.2
	for g in gegner:
		if g.rolle == "fahne":
			_fahnenspur.append([g.position, Werte.FAHNE_SPUR_SEK])
			effekte.spur(g.position, Werte.FAHNE_SPUR_SEK)


## Bodentruppen auf einem verlorenen Checkpoint holen ihn nach einigen Sekunden zurück.
func _checkpoints_halten(delta: float) -> void:
	_pflege_fahnenspur(delta)
	# Verlorene Checkpoints bekommen sofort eine Truppe zugeteilt – auch eine, die gerade zu einer Stellung läuft.
	_zuteilung_in -= delta
	if _zuteilung_in <= 0.0:
		_zuteilung_in = 0.5
		for nr in karte.checkpoints.size():
			if karte.cp_feind[nr]:
				darf_checkpoint_holen(null, karte.checkpoints[nr])
	for i in karte.checkpoints.size():
		if not karte.cp_feind[i]:
			# Gegner halten den Checkpoint: Einnahme läuft, solange einer darauf steht
			if karte.cp_tempo[i] > 0.0:
				karte.cp_einnahme[i] += delta * karte.cp_tempo[i]
				if karte.cp_einnahme[i] >= Werte.EINNAHME_SEK:
					checkpoint_erreicht(i)
			else:
				karte.cp_einnahme[i] = maxf(0.0, karte.cp_einnahme[i] - delta)
			karte.cp_tempo[i] = 0.0
			continue
		var besetzt := false
		var cp_faktor := 1.0
		for e in einheiten:
			if order24 != null and e is Kommandant:
				continue   # Befehl 24 – Brakk gehört nicht mehr zum Technoclan
			if e.zustand == Einheit.Zustand.BODEN and karte.zelle_bei(e.position) == karte.checkpoints[i]:
				besetzt = true
				if e is Kommandant and ((e as Kommandant).kit == null or (e as Kommandant).kit is FigurBrakk):
					cp_faktor = float(Werte.KOMMANDANT["cp_faktor"])   # Brakk holt ihn viel schneller zurück (7.12., F1: nur Brakk)
		if not besetzt:
			karte.cp_fortschritt[i] = maxf(0.0, karte.cp_fortschritt[i] - delta)
			continue
		karte.cp_fortschritt[i] += delta * cp_faktor
		if karte.cp_fortschritt[i] >= Werte.RUECKEROBERUNG_SEK:
			karte.cp_feind[i] = false
			erfolg("zurueckgeholt")
			karte.cp_fortschritt[i] = 0.0
			if OS.get_environment("TD_WURF_LOG") != "":
				print("CP R%d t=%.1f  Checkpoint %d zurückerobert" % [welle, _kampf_sek, i + 1])
			karte.aktualisiere_pfad()
			brakk_ereignis("cp_zurueck", {"cp": i + 1})
			melde(tr("Checkpoint %d zurückerobert.") % (i + 1), 4.0)


## Die Gegner haben Checkpoint `i` lange genug gehalten.
func checkpoint_erreicht(i: int) -> void:
	if karte.cp_feind[i]:
		return
	karte.cp_feind[i] = true
	elitewellen.cp_genommen()   # Hunde-Akt V3 – die späte Salve fliegt jetzt
	_cp_verloren += 1
	if OS.get_environment("TD_WURF_LOG") != "":
		print("CP R%d t=%.1f  Checkpoint %d verloren" % [welle, _kampf_sek, i + 1])
	karte.cp_fortschritt[i] = 0.0
	karte.cp_einnahme[i] = 0.0
	karte.aktualisiere_pfad()
	for g in gegner:
		if is_instance_valid(g) and not g._auf_wall and g._ziel == i:
			g.plane_neu()   # dieser Checkpoint ist erledigt: direkt weiter zum nächsten
	brakk_ereignis("cp_verloren", {"cp": i + 1})
	melde(tr("Checkpoint %d verloren! Die nächste Welle startet dort.") % (i + 1), 4.0)
	Ton.spiele(self, "alert")


## Truppenturm (Irrtürmer) – hält bis zu „werkschutz“ Technogunner als Besatzung.
## Die Besatzung schießt aus dem Turm (jeder Mann ein Schuss wie ein Technogunner, im Turm nicht angreifbar). Heraus kommt
## sie nur zur ersten Reaktion: Steht ein Gegner auf einem Checkpoint im Umkreis von „ausfall_felder“ (oder ist der
## verloren), rückt die ganze Besatzung dorthin aus – nicht in Stellungen, nicht dem Gegner hinterher. Ist der Checkpoint
## wieder ruhig, geht sie zurück in den Turm. Gefallene kommen nach PRODUKTION_SEK / „nachschub“ im Turm nach.
func ziel_ueber_spiegel(von: Vector2, weite: float) -> Dictionary:
	var bestes := {}
	var beste := INF
	for s: Vector2i in karte.ausbau:
		if karte.ausbau[s] != Karte.SPIEGEL:
			continue
		var sp := karte.mitte(s)
		var d1 := von.distance_to(sp)
		if d1 >= weite or not karte.sicht_frei(sp, von):
			continue
		for g in gegner:
			if _geschuetzt(g):
				continue
			var d := d1 + sp.distance_to(g.position)
			if d <= weite and d < beste and karte.sicht_frei(sp, g.position):
				beste = d
				bestes = {"ziel": g, "spiegel": sp}
	return bestes


var _weg_grund: Control
var _lbl_weg: Label
var _weg_in := 0.0

## Weganzeige: Weglänge, Umweg durch eigene Bauten (gegenüber freiem Feld) und Wegfelder in Reichweite von Stellungen, Türmen, Batterien.
func _aktualisiere_weganzeige(delta: float) -> void:
	var zeigen := phase == Phase.BAU and phantom_modus != "angriff" and welle >= Werte.WAELLE_AB_WELLE - 1 and not endkampf
	_weg_grund.visible = zeigen
	if not zeigen:
		return
	_weg_in -= delta / maxf(Engine.time_scale, 0.01)
	if _weg_in > 0.0:
		return
	_weg_in = 0.4
	var weg := karte.pfad
	if weg.size() < 2:
		return
	var frei := 0
	var von := karte.start_zelle()
	for i in range(karte.erstes_ziel(), karte.checkpoints.size() + 1):
		var nach := karte.ziel_zelle(i)
		frei += karte.grund_abstand(von, nach)   # Umwege durch Fels und Wasser zählen nicht als „deine Bauten“
		von = nach
	var umweg := maxi(0, weg.size() - 1 - frei)
	# Wegfelder in Reichweite (grob: Luftlinie, ohne Sichtregel)
	var quellen: Array = []   # [Mitte, Reichweite in Pixeln]
	for z: Vector2i in karte.ausbau:
		match karte.ausbau[z]:
			Karte.STELLUNG:
				quellen.append([karte.mitte(z), 4.0 * Werte.ZELLE])
			Karte.TURM:
				var art: String = karte.turm_art.get(z, "geschuetz")
				if not art in ["funk", "heil"]:
					quellen.append([karte.mitte(z), float(karte.turm_wert(z, "reichweite")) * Werte.ZELLE])
	for z: Vector2i in karte.feld:
		if karte.feld[z] == Karte.BATTERIE:
			quellen.append([karte.mitte(z), float(Werte.BATTERIE["reichweite"]) * Werte.ZELLE])
	var beschossen := 0
	for f in weg:
		var m := karte.mitte(f)
		for q: Array in quellen:
			if m.distance_to(q[0]) <= q[1]:
				beschossen += 1
				break
	_lbl_weg.text = tr("Gegnerweg %d Felder") % (weg.size() - 1)   # nur noch die Länge
	weg_info = [weg.size() - 1, umweg, beschossen]   # Brakk-Protokoll


## Heilturm: alle paar Sekunden eigene Truppen im Umkreis heilen.
func schild_faktor(punkt: Vector2) -> float:
	return 1.0 - Werte.KUPPEL_SCHUTZ if karte.in_kuppel(punkt) else 1.0


## Funkturm: Truppen in Stellungen in seinem Umkreis feuern schneller. Faktor auf ihre Pause (1.0 = kein Funkturm in der Nähe).
func funk_faktor(stellung: Vector2i) -> float:
	if stellung == Karte.KEINE:
		return 1.0
	var bester := 1.0
	for z: Vector2i in karte.turm_art:
		if karte.turm_art[z] == "funk" and karte.turm_aktiv(z) and Vector2(stellung - z).length() <= float(karte.turm_wert(z, "reichweite")):
			bester = minf(bester, float(karte.turm_wert(z, "feuer_faktor")))
	if Werte.v2("scharfschuetze"):
		bester = minf(bester, stufenwerk.funk_zusatz(stellung))   # Späher für den Turm am Funkturm
	return minf(bester, turm_formen.netz_faktor(stellung))


## Funkturm mit Peilsender: Truppen in dieser Stellung sehen durch Rauch.
func peilung(stellung: Vector2i) -> bool:
	if stellung == Karte.KEINE:
		return false
	if stufenwerk.peilt(stellung):
		return true   # Späher für den Turm als Besatzung – Stellungen daneben sehen durch Rauch
	if turm_formen.netz_peilt(stellung):
		return true
	for z: Vector2i in karte.turm_art:
		if karte.turm_art[z] == "funk" and karte.turm_aktiv(z) and karte.turm_wert(z, "peilung", false) and Vector2(stellung - z).length() <= float(karte.turm_wert(z, "reichweite")):
			return true
	return false


## Heilturm mit Feldlazarett (nur im Brakk-Mode): Fällt die Truppe `e` in seinem Umkreis, steht sie mit halbem Leben wieder auf (so oft je Runde und Turm, wie „lazarett“ sagt).
func lazarett_rettet(e: Einheit) -> bool:
	if order24 != null and order24.nemesis != null and order24.nemesis.rettet(e):
		return true   # Befehl 24 – Eliten sterben nicht, sie werden kampfunfähig und geborgen (nemesis.gd)
	if e.has_meta("koloss"):
		return false   # der Wandelturm-Koloss steht nicht wieder auf
	if turm_stufe4.rettet(e):
		return true   # Wiederaufbereiter (Heilturm Stufe 4)
	for z: Vector2i in karte.turm_art:
		if karte.turm_art[z] == "heil" and karte.turm_aktiv(z) and int(_lazarett_genutzt.get(z, 0)) < int(karte.turm_wert(z, "lazarett", 0)) \
				and karte.mitte(z).distance_to(e.position) <= float(karte.turm_wert(z, "reichweite")) * Werte.ZELLE:
			_lazarett_genutzt[z] = int(_lazarett_genutzt.get(z, 0)) + 1
			erfolg("feldlazarett")
			objekt_zaehle(z, "gerettet", 1.0)
			e.leben = e.max_leben * 0.5
			e.schutz_geben()   # wiederaufgestanden
			effekte.aufstehen(e.position, Color(Werte.TURMARTEN["heil"]["farbe"]))   # neue Grafik Aufsteh-Blitz mit Kreuz, klassisch die Fläche wie bisher
			melde(tr("Feldlazarett: %s steht wieder auf.") % tr(str(e.daten["name"])), 3.0)
			return true
	return false


## Voll bemannte Batterien feuern auf die dichteste Gegnergruppe in Reichweite – über Wälle hinweg.
# ------------------------------------------------- Stufe-3-Fähigkeiten

func spielzeit() -> float:
	return _spielzeit


func strahl(von: Vector2, nach: Vector2, farbe: Color, breite: float) -> void:
	effekte.strahl(von, nach, farbe, breite)


## Zielmarkierung: der Gegner mit den meisten Lebenspunkten, der gerade angreifbar ist.
func staerkster_gegner() -> Gegner:
	var bester: Gegner = null
	for g in gegner:
		if _geschuetzt(g):
			continue
		if bester == null or g.leben > bester.leben:
			bester = g
	return bester


## Feuerteam (17.11.): Wie viele andere Feuerteam-Schützen haben in der letzten Sekunde auf ein Ziel
## auf derselben Kachel geschossen? So zählt Beschuss auf einen Pulk mit, nicht nur auf genau einen Gegner.
func mitschuetzen(wer: Einheit, ziel: Node2D) -> int:
	var n := 0
	var kachel := karte.zelle_bei(ziel.position)
	for e in einheiten:
		if e != wer and e.faehigkeit == "feuerteam" and e.letzte_zielzelle == kachel and _spielzeit - e.letzter_schuss <= 1.0:
			n += 1
	return n


## Durchschuss: trifft jeden Gegner nah an der Linie, den der Schütze auch einzeln treffen dürfte.
func linienschaden(_wer: Einheit, von: Vector2, nach: Vector2, schaden: float, von_wall: Vector2i) -> void:
	var breite := Werte.DURCHSCHUSS_BREITE * Werte.ZELLE
	for g in gegner.duplicate():
		if _geschuetzt(g):
			continue
		var naechster := Geometry2D.get_closest_point_to_segment(g.position, von, nach)
		if naechster.distance_to(g.position) > breite:
			continue
		if von_wall != Karte.KEINE:
			if not karte.sicht_von_wall(von_wall, von, g.position):
				continue
		elif not karte.sicht_frei(von, g.position):
			continue
		g.nimm_schaden(schaden)


## Abpraller: vom Einschlag aus bis zu zweimal zum nächsten noch nicht getroffenen Gegner weiter.
func abpraller(erstes: Gegner, radius: float, schaden: float, farbe: Color) -> void:
	var getroffen: Array = [erstes]
	var punkt := erstes.position
	for sprung in Werte.ABPRALLER_SPRUENGE:
		schaden *= Werte.ABPRALLER_SCHADEN
		var naechster: Gegner = null
		var beste := Werte.ABPRALLER_WEITE * Werte.ZELLE
		for g in gegner:
			if getroffen.has(g) or _geschuetzt(g):
				continue
			var d := punkt.distance_to(g.position)
			if d > radius * 0.6 and d <= beste and karte.sicht_frei(punkt, g.position):
				beste = d
				naechster = g
		if naechster == null:
			return
		effekte.strahl(punkt, naechster.position, farbe, 2.0)
		punkt = naechster.position
		getroffen.append(naechster)
		flaechenschaden(punkt, radius * 0.8, schaden, farbe)


## Brandfeld: brennt nach und schädigt, wer darin steht.
var _braende: Array = []   # [Mitte, Radius, Restzeit, Schaden je Sekunde]

func lege_brand(mitte: Vector2, radius: float, schaden_je_sek: float) -> void:
	var leger := 0
	if not stufenwerk.angriff.is_empty():
		leger = (stufenwerk.angriff["e"] as Object).get_instance_id()   # dessen Ionisierung zählt für seinen Brand nicht
	_braende.append([mitte, radius, Werte.BRANDFELD_SEK, schaden_je_sek, schadensquelle, brakk_quelle, leger])
	effekte.brand(mitte, radius, Werte.BRANDFELD_SEK)


func _braende_wirken(delta: float) -> void:
	_spielzeit += delta
	schuss_herkunft = Vector2.INF   # Brandfelder brennen von unten: kein Frontschild
	BrakkBrand.beginn()   # Brandring – Deckel je Ziel, Heilsperre, Farbstich (brakk_brand.gd)
	var brakk_zaehler := {}
	for b: Array in _braende:
		b[2] -= delta
		schadensquelle = str(b[4]) if b.size() > 4 else ""
		brakk_quelle = str(b[5]) if b.size() > 5 else ""
		schuetze = null   # Brandfeld – keine Truppe schießt gerade
		stufenwerk.ion_ausnahme = int(b[6]) if b.size() > 6 else 0
		for g in gegner.duplicate():
			if not _geschuetzt(g) and (b[0] as Vector2).distance_to(g.position) <= float(b[1]) and BrakkBrand.darf(b, g, brakk_zaehler):
				g.nimm_schaden(float(b[3]) * delta, true)
		if order24 != null and brakk_quelle != "":
			BrakkBrand.techno(self, b, float(b[3]) * delta, brakk_zaehler)   # Brakks Brandfelder brennen in Befehl 24 auch den Technoclan
	stufenwerk.ion_ausnahme = 0
	brakk_quelle = ""
	_braende = _braende.filter(func(b): return b[2] > 0.0)


## Plasmagel: wenig Schaden, aber alle im Feld werden verlangsamt.
func gelschuss(mitte: Vector2, radius: float, schaden: float) -> void:
	effekte.gel(mitte, radius, Werte.PLASMAGEL_SEK)
	var betroffen: Array = []
	for g in gegner:
		if not _geschuetzt(g) and mitte.distance_to(g.position) <= radius:
			betroffen.append(g)
	var deckung := schild_deckung(schuss_herkunft, betroffen)
	for g: Gegner in betroffen:
		if is_instance_valid(g):
			g.gebremst = Werte.PLASMAGEL_SEK
			g.nimm_schaden(schaden * float(deckung.get(g, 1.0)))


## `rand`: Schadensanteil am Rand des Einschlags (1 = überall voll; Batterie: fällt zum Rand ab).
func flaechenschaden(mitte: Vector2, radius: float, schaden: float, farbe: Color, rand: float = 1.0, ring: bool = true) -> void:
	for i in (12 if ring else 0):
		var a := Vector2.RIGHT.rotated(TAU * i / 12.0) * radius
		var b := Vector2.RIGHT.rotated(TAU * (i + 1) / 12.0) * radius
		effekte.linie(mitte + a, mitte + b, farbe)
	var betroffen: Array = []
	for g in gegner:
		if not _geschuetzt(g) and mitte.distance_to(g.position) <= radius:
			betroffen.append(g)
	var deckung := schild_deckung(schuss_herkunft, betroffen)
	for g: Gegner in betroffen:
		if is_instance_valid(g):
			var abfall := lerpf(1.0, rand, clampf(mitte.distance_to(g.position) / maxf(radius, 1.0), 0.0, 1.0))
			g.nimm_schaden(schaden * abfall * float(deckung.get(g, 1.0)))
	if order24 != null and (brakk_quelle != "" or schadensquelle == "fabrik:-1,-1"):
		order24.flaeche(mitte, radius, schaden)   # Brakks Flächenschaden trifft in Order 24 den Technoclan


## Schildabfangen: Fläche und Strahlen von vorn trifft auch die, die direkt hinter einem Schildträger stehen,
## nur mit SCHILD_FRONT_FAKTOR. Ergebnis: Gegner -> Faktor (nur Gedeckte; den Schildträger selbst regelt nimm_schaden).
func schild_deckung(herkunft: Vector2, betroffen: Array) -> Dictionary:
	var deckung := {}
	if herkunft == Vector2.INF or betroffen.is_empty():
		return deckung
	for h: Gegner in gegner:
		if h.rolle != "schild" or h.leben <= 0.0 or _geschuetzt(h) or h.front_offen():
			continue
		var vor := h.position - herkunft
		if vor.length() <= 4.0 or absf(h.blick.angle_to(-vor)) > deg_to_rad(Werte.SCHILD_FRONT_WINKEL):
			continue   # der Schuss kommt nicht von vorn
		var richtung := vor.normalized()
		for g: Gegner in betroffen:
			if g == h:
				continue
			var rel := g.position - h.position
			var tiefe := rel.dot(richtung)
			if tiefe > 0.0 and tiefe <= Werte.SCHILD_DECKUNG_TIEFE * Werte.ZELLE and absf(rel.cross(richtung)) <= Werte.SCHILD_DECKUNG_BREITE * Werte.ZELLE:
				deckung[g] = Werte.SCHILD_FRONT_FAKTOR
	return deckung


## Ohne Fabrik fragt der erste Druck nur nach; ein zweiter innerhalb dieser Zeit startet die Welle.
const LEERSTART_SEK := 4.0
var _leerstart_frist := 0.0   # Rest der Rückfrage in Sekunden (Echtzeit); > 0 = der nächste Druck startet

## `erzwingen`: ohne Rückfrage starten, auch ohne Fabrik (Bauzeit um, Alarmstart, Bots und Werkzeuge).
func starte_welle(erzwingen: bool = false) -> void:
	if phase != Phase.BAU:
		return
	if tutorial != null and tutorial.sperrt_welle():
		melde(tr("Sonde 7: Erst noch den Schritt im Tutorial – oder „Tutorial beenden“."), 3.0)
		return
	if phantom_modus == "angriff":
		if Werte.welle_aus_plan({"name": "", "trupps": phantom_partie.plaene.get(welle, [])}, welle)["gruppen"].is_empty():
			_laufband.visible = true
			melde(tr("Der Taktikplaner ist leer: erst Einheiten auf das Band setzen."), 4.0)
			return
		_laufband.visible = false
		phantom_partie.zuege_in_runde()
	elif fabriken.is_empty() and herausforderung != "keine_fabriken" and not brakk_modus and not erzwingen and _leerstart_frist <= 0.0:   # in „Keine Fabriken“ und im Brakk-Mode geht es ohne
		_leerstart_frist = LEERSTART_SEK
		melde(tr("Noch keine Fabrik gebaut – noch einmal drücken, um trotzdem zu starten."), LEERSTART_SEK)
		return
	_leerstart_frist = 0.0
	_schild_fuer = Karte.KEINE
	_schild_start = Karte.KEINE
	turm_stufe4.zaun.beende()
	_bezahlt.clear()   # ab jetzt gilt für alles Gebaute die normale Erstattung
	_bau_stapel.clear()
	bau_zurueck.leeren()
	_abriss_merk = Karte.KEINE
	_sparer_runde = welle if budget >= Erfolge.SPARER_BUDGET and not brakk_modus and phantom_modus == "" and herausforderung == "" else -1   # diese Runde ohne Lebensverlust überstehen
	_auftrag_pruefen("welle")   # Pauls Aufträge
	if paul != null:
		paul.welle_beginnt()   # Goldene Munition
	phase = Phase.KAMPF
	namhaft.welle_beginnt()   # Überlebende laufen vom HQ zu ihrem Ziel
	_kampf_tick = 0
	if phantom_modus == "verteidigung" and not phantom_partie.trupps(welle).is_empty():
		# wessen Welle ist das?
		var banner := phantom_partie.banner(welle)
		if banner != "":
			_einblendung.banner(banner, tr("Phantom-Angriff · Runde %d") % welle, _F_KUPFER_HELL)
		if not bool(Profil.einstellung("pe_verteidigung", false)):
			Profil.setze_einstellung("pe_verteidigung", true)
			melde(tr("Das ist die echte Welle eines anderen Spielers – halte alle Runden, dann steigt deine Elo."), 8.0)
	_merke_sitzung("Welle")   # sprache: fest – Diagnose – brach die Sitzung ab?
	karte.brut_aktualisieren()   # Brut-Boden: Stand zu Rundenbeginn
	runde_stats.clear()   # Schadensliste [Tab]: zählt je Runde neu
	_lazarett_genutzt.clear()
	_instand_zeit.clear()
	turmfeuer.schock_takt.clear()
	turmfeuer.nachschuss.clear()
	runde_stats_welle = welle
	werkzeug = Karte.FREI
	_runde_start_ms = Time.get_ticks_msec()
	_leben_vor_runde = leben
	zins_runde = {}
	beute = 0
	runde_geld = {"beute": 0, "beute_abzug": 0, "rundenwert": 0}
	_cp_verloren = 0
	_nachspiel = 0.0
	_kampf_sek = 0.0
	_braende.clear()
	stufenwerk.pfuetzen.clear()
	karte.zeige_pfad_kraeftig = false
	_welle = naechste_welle()
	if endkampf:
		_welle["leben_faktor"] = Werte.endkampf_leben()   # der Abwehrteil von Runde 20 hat normale Leben
	_trupp = []
	_im_flug = 0
	_wurf_schlange = []
	_minen_scharf = {}   # jede Mine liegt zu Rundenbeginn wieder
	for z: Vector2i in karte.boden:
		if karte.boden[z] == "minen":
			_minen_scharf[z] = true
	_durchgang = 0
	_abgesetzt.clear()
	_ausfall_zeit.clear()
	_reparaturen.clear()
	_wurf_nahe = Vector2.INF
	if (phantom_modus != "" or Werte.KARTE_WELLEN.has(welle)) and not (_welle["wurf"] as Array).is_empty():
		wurf_schleuder.sorge_fuer_schleuder()   # auch für eigene Wellen eines Szenarios
	_lade_durchgang()
	_wurf_aktiv = []
	_wurf_sofort = false
	_wurf_meiden = Vector2.INF
	if not _wurf_schlange.is_empty() and phantom_modus == "":
		# Wer sich hinter einer dicken Mauer verschanzt, bekommt ein Rudel Hunde zusätzlich über die Mauer geworfen.
		for b in zonenbauten:
			if b.art == "wurf" and karte.wurf_mauer(b.zelle) >= Werte.WURF_MAUER_EXTRA:
				_wurf_schlange.append({"typen": ["hund", "hund", "hund", "hund"], "nach": 0, "wenn": ""})
				melde(tr("Die Wurf-Schleuder nimmt eure Mauer ins Visier."), 4.0)
				break
	if variante > 0 or welle >= Werte.WELLEN_VARIANTEN_AB:
		_runden_eintrag()["variante"] = variante
	_spawn_in = float(_welle.get("start", 1.0))   # der erste Trupp darf später kommen
	_start_zelle = karte.start_zelle() if karte.start_index() >= 0 else Werte.START_ZELLE   # Eingänge wählt _spawn_zelle reihum
	_erstes_ziel = karte.erstes_ziel()
	elitewellen.runde_beginnt(welle)   # Akt-Ansage, Boss und Salven
	turmfeuer.abkling.clear()
	for z: Vector2i in fabriken:
		fabriken[z]["timer"] = Werte.PRODUKTION_SEK - 0.5   # erste Einheit kommt sofort
	_speichere_zwischenstand(true)   # Phantom-Modus: Runde läuft (Abbruch zählt mit dem Stand bis dahin)


## Faktor auf die Pausen im Gegenangriff – wächst je Durchgang um ENDKAMPF_PAUSE_ZUWACHS
## (Durchgang 1 = die Abwehr ×1,0, die erste Schleife ×1,25 …). Im Brakk-Mode wie bisher ×1.
func endkampf_dehnung() -> float:
	if brakk_modus:
		return 1.0
	return 1.0 + Werte.ENDKAMPF_PAUSE_ZUWACHS * float(maxi(_durchgang - 1, 0))


## Füllt die Schlangen mit dem nächsten Durchgang der Welle (in normalen Runden gibt es nur einen).
var _elite_nr := -1   # Brakk-Mode – dieser Trupp des Durchgangs kommt als Elite (-1 = keiner)

func _lade_durchgang() -> void:
	_durchgang += 1
	_durchgang_sek = _kampf_sek
	_schlange = []
	_pausen = []
	_trupp_nr = 0
	_ausgaenge = []
	_locker = []
	_dicht = []
	_formen = []
	_eliten = []
	_elite_gesetzt = false
	_zange_partner = []
	var dicht: Array = _welle.get("dicht", [])
	var formen: Array = _welle.get("formen", [])
	var eliten: Array = _welle.get("eliten", [])
	var locker: Array = _welle.get("locker", [])
	var ausgaenge: Array = _welle.get("ausgaenge", [])
	var trupps: Array = _welle["trupps"]
	var jeder: Array = _welle.get("jeder", [])
	var pausen: Array = _welle.get("pausen", [])
	for i in trupps.size():
		if i < jeder.size() and int(jeder[i]) > 1 and _durchgang % int(jeder[i]) != 0:
			continue
		_schlange.append((trupps[i] as Array).duplicate())
		_pausen.append(float(pausen[i]) if i < pausen.size() else 0.0)
		_ausgaenge.append(str(ausgaenge[i]) if i < ausgaenge.size() else "")
		_locker.append(bool(locker[i]) if i < locker.size() else false)
		_dicht.append(bool(dicht[i]) if i < dicht.size() else false)
		_formen.append(str(formen[i]) if i < formen.size() and not brakk_modus else "")
		# Myriaden-Elite nur im normalen Spiel (nicht Brakk-Modus, Phantom-Angriff, Szenario), nur im ersten Durchgang
		# Phantom-Modus: "boss:<typ>" = Boss-Karte des Angreifers
		_eliten.append(str(eliten[i]) if i < eliten.size() and (str(eliten[i]).begins_with("boss:") or (not brakk_modus and phantom_modus != "angriff" and herausforderung == "" and _durchgang <= 1 and Werte.plan_runde(welle) in Werte.ELITE_RUNDEN)) else "")
	if Werte.ZONE2.size != Vector2i.ZERO and phantom_modus == "":
		_zange_teilen()   # jeden Trupp halbieren
	_elite_nr = -1
	if brakk_modus and welle in Werte.BRAKK_ELITE_RUNDEN and _durchgang <= 1 and _schlange.size() >= 2:   # feste Liste
		_elite_nr = Zufall.ganz_von_bis(1, _schlange.size() - 1)   # nicht der erste Trupp
	var info: Array = _welle.get("wurf_info", [])
	var wuerfe: Array = _welle["wurf"]
	for i in wuerfe.size():
		var eintrag := {"typen": (wuerfe[i] as Array).duplicate(), "nach": 0, "wenn": ""}
		if i < info.size():
			eintrag["nach"] = int(info[i]["nach"])
			eintrag["wenn"] = String(info[i]["wenn"])
			if (info[i] as Dictionary).has("ziel"):
				eintrag["ziel"] = info[i]["ziel"]
			if (info[i] as Dictionary).has("zeit"):
				eintrag["zeit"] = float(info[i]["zeit"])
		_wurf_schlange.append(eintrag)


## Die Welle, die als Nächstes kommt – in der Sandbox mit den dort eingestellten Gegnerzahlen.
func naechste_welle() -> Dictionary:
	if order24 != null:
		return Werte.welle_aus_plan({"name": "Befehl 24", "trupps": []}, 1)   # keine Myriaden-Wellen
	if phantom_modus == "angriff":
		return Werte.welle_aus_plan({"name": "Dein Angriff", "trupps": phantom_partie.plaene.get(welle, []), "wurf_frei": true}, welle)   # sprache: fest (Kennung, nicht angezeigt)
	if phantom_modus == "verteidigung" and not phantom_partie.trupps(welle).is_empty():
		return Werte.welle_aus_plan({"name": "Angriff von %s" % str(phantom_partie.angriff_phantom.get("spieler", "?")), "trupps": phantom_partie.trupps(welle), "wurf_frei": true}, welle)   # sprache: fest
	var w := Werte.welle(welle)
	if brakk_modus and not Werte.KARTE_WELLEN.has(welle):
		# die Aufstockung des Finales gilt nicht im Brakk-Mode – dort die Welle wie bisher
		var lf: float = w["leben_faktor"]
		w = Werte.welle_aus_plan(Werte.plan_ohne(Werte.wellen_plan(welle, true), "nicht_brakk"), Werte.plan_runde(welle))
		w["leben_faktor"] = lf
	if Werte.KARTE_WELLEN.has(welle):
		# Szenario mit eigener Welle für diese Runde (Taktikplaner im Szenario-Editor); sonst die entworfene
		w = Werte.welle_aus_plan({"name": "Welle des Szenarios", "trupps": Werte.KARTE_WELLEN[welle], "wurf_frei": true}, welle)   # sprache: fest
	elif not endkampf:
		w = Werte.wellenstil_anwenden(w, welle)   # Wellenstil des Szenarios
	if elitewellen != null and not Werte.KARTE_WELLEN.has(welle) and elitewellen.typ_der_runde(welle) != "":
		# Elitewellen – die feste Welle bleibt, die Zusatztrupps des Akts kommen obendrauf
		var lf_e: float = w["leben_faktor"]
		w = Werte.welle_aus_plan(elitewellen.plan(welle, Werte.wellen_plan(welle)), Werte.plan_runde(welle))
		w["leben_faktor"] = lf_e
	if herausforderung == "doppelt":
		w = _verdoppelt(w)   # jeder Trupp kommt zweimal (Vorschau und Welle)
	if brakk_modus:
		# Brakk-Mode – erst einmal deutlich schwerer: dreimal so viele Gegner, je Runde zusätzlich zäher
		w = _gebuendelt(w, BRAKK_GEGNER_MAL)   # gebündelt – jeder Trupp in 2,2-facher Stärke auf einmal
		w["leben_faktor"] = float(w.get("leben_faktor", 1.0)) * (1.0 + BRAKK_LEBEN_JE_RUNDE * float(welle - 1))
	if not sandbox or sandbox_gegner.is_empty():
		return w
	var anzahl := {}
	for g: Dictionary in w["gruppen"]:
		anzahl[g["typ"]] = g["anzahl"]
	for typ: String in sandbox_gegner:
		anzahl[typ] = sandbox_gegner[typ]
	# Sprenger zuerst, dann je Typ Trupps zu fünft (Belagerungstürme einzeln), reihum gemischt
	var listen: Array = []
	var gruppen: Array = []
	for typ: String in ["sprenger", "hund", "fahne", "sphaere", "rauch", "belagerung", "schild", "sani", "schwarm"]:
		var n := int(anzahl.get(typ, 0))
		if n <= 0:
			continue
		gruppen.append({"typ": typ, "anzahl": n})
		var liste: Array = []
		var je := 1 if typ == "belagerung" else 5
		while n > 0:
			var trupp: Array = []
			for i in mini(je, n):
				trupp.append(typ)
			n -= trupp.size()
			liste.append(trupp)
		listen.append(liste)
	var trupps: Array = []
	var uebrig := true
	while uebrig:
		uebrig = false
		for liste: Array in listen:
			if not liste.is_empty():
				trupps.append(liste.pop_front())
				uebrig = true
	w["gruppen"] = gruppen
	w["trupps"] = trupps
	w["pausen"] = []
	w["jeder"] = []
	w["wurf"] = []
	w["wurf_info"] = []
	w["name"] = "Eigene Welle"   # sprache: fest
	return w


func sandbox_aendere_gegner(typ: String, um: int) -> void:
	var jetzt := 0
	for g: Dictionary in naechste_welle()["gruppen"]:
		if g["typ"] == typ:
			jetzt = g["anzahl"]
	sandbox_gegner[typ] = clampi(jetzt + um, 0, 200)


## Neue Bauphase: welche der zwei Varianten kommt? (vorher nur eine)
func waehle_variante() -> void:
	Zufall.runde(welle)   # 9a: Zufall der Runde haengt nur an Samen und Rundennummer
	variante = Zufall.ganz(2) if welle >= Werte.WELLEN_VARIANTEN_AB else 0


## Sandbox: direkt zu einer Runde springen (nur in der Bauphase). Gebautes bleibt stehen.
func sandbox_springe(nr: int) -> void:
	nr = clampi(nr, 1, Werte.LETZTE_RUNDE)
	if not sandbox or phase != Phase.BAU or nr == welle:
		return
	_protokoll["sandbox_sprung"] = true
	_setze_runde(nr)


## Stellt alles auf Runde `nr`, was sonst Runde für Runde dazukommt (Sandbox-Sprung; 25.11.: Start des Phantom-Angriffs).
func _setze_runde(nr: int) -> void:
	welle = nr
	waehle_variante()
	karte.cp_aktiv = Werte.plan_runde(welle) >= Werte.CHECKPOINTS_AB_WELLE
	_aktualisiere_zone()
	if Werte.plan_runde(welle) >= Werte.SPRENGER_AB_WELLE:
		for b in zonenbauten:
			if b.art == "schleuder":
				schleuder_umzug(b, true)
	karte.zeige_schwachstelle = Werte.plan_runde(welle) >= Werte.SPRENGER_AB_WELLE
	endkampf = false   # der Sturm kommt immer erst nach der Abwehr (siehe _starte_gegenangriff)
	karte.schild = not endkampf
	karte.zeige_angriff = endkampf
	karte.aktualisiere_pfad()


func _welle_geschafft() -> void:
	if phantom_modus == "angriff":
		if welle == Werte.LETZTE_RUNDE and not endkampf:
			_starte_gegenangriff()   # wie im Normalmodus – erst die Welle, dann der Sturm aufs HQ
			return
		phantom_partie.runde_fertig()
		if welle >= phantom_partie.runden():
			phantom_partie.angriff_ende("ende", true)
			return
		_naechste_bauphase()
		phantom_partie.lade_stand()
		phantom_partie.zeige_laufband()
		return
	# Spielziele ohne Gegenangriff
	if Werte.ziel() == "checkpoints" and karte.cp_aktiv and not karte.cp_feind.has(false):
		_verloren()   # beide Checkpoints beim Gegner
		return
	if Werte.ziel() in ["ueberleben", "checkpoints"] and welle >= Werte.LETZTE_RUNDE:
		_gewonnen()
		return
	if welle == Werte.LETZTE_RUNDE and not endkampf:
		_auftrag_pruefen("ende")   # Pauls Aufträge der Welle vor dem Gegenangriff abrechnen (danach ist die Liste leer)
		_starte_gegenangriff()
		return
	var bonus := einkommen(Werte.wellen_bonus(welle))   # „Doppeltes Geld“, Werte-Mod
	# Gehaltene Checkpoints zahlen sich aus
	var gehalten := 0
	if karte.cp_aktiv:
		for feind: bool in karte.cp_feind:
			if not feind:
				gehalten += 1
	var cp_bonus := gehalten * Werte.BONUS_JE_CHECKPOINT if Werte.einkommen_an() else 0   # Szenario ohne Einkommen
	var beute_teil := wirtschaft._zahle_beute()   # zuerst die Beute aufs Konto – sie bringt in ihrer Runde schon Zinsen
	# Zinsen auf das, was am Rundenende noch übrig ist
	var zins := _rechne_zinsen() if Werte.einkommen_an() else 0
	# Zinsdeckel je Anführer; 03.12. (Paul): mit Zinsstaffel zählt eine Runde mit SPARFUCHS_ZINSEN
	if (Werte.ZINS_STAFFEL.is_empty() and zins >= Werte.zins_stufen() * Werte.ZINS_JE_SCHRITT) or (not Werte.ZINS_STAFFEL.is_empty() and zins >= Werte.SPARFUCHS_ZINSEN):
		erfolg("sparfuchs")
	var erz := erz_ertrag()
	budget += bonus + cp_bonus + zins + erz
	wirtschaft._merke_abrechnung(beute_teil, bonus)
	_auftrag_pruefen("ende")   # Pauls Aufträge
	if _sparer_runde == welle and leben >= _leben_vor_runde:
		erfolg("deutscher_sparer")   # mit ≥ 1250 begonnen und ohne Lebensverlust überstanden
	if paul != null:
		paul.runde_ende(maxi(0, _leben_vor_runde - leben), _kampf_sek)   # Wette, Sparschwein
	# Abrechnungskarte statt Meldezeile
	var posten: Array = [[tr("Rundenbonus"), bonus], [tr("Zinsen"), zins]]
	if Werte.PRAEMIE_AM_ENDE:
		posten = [[tr("Beute"), int(beute_teil.get("zahlt", 0))], [tr("Zinsen"), zins], [tr("Rundenbonus"), bonus]]   # in der Reihenfolge der Buchung
	_einblendung.abrechnung(tr("RUNDE %d ÜBERSTANDEN") % welle, posten + [
		[tr("Checkpoints %d/%d") % [gehalten, karte.checkpoints.size()], cp_bonus], [tr("Erzadern"), erz]])
	_schliesse_runde("geschafft")
	var zins_text := zins_meldung()
	if zins_text != "":
		_meldung = ""   # damit die nächste Bauphase ihre eigene Meldung dazusetzen kann
	_naechste_bauphase()
	if zins_text != "":
		melde(zins_text if _meldung == "" else zins_text + "  |  " + _meldung, maxf(_meldung_zeit, 6.0), "geld")


# ------------------------------------------------------------ Wirtschaft (scripts/wirtschaft.gd), hier nur Weiterleitungen

func zins_jetzt() -> int: return wirtschaft.zins_jetzt()
func zins_erklaerung() -> String: return wirtschaft.zins_erklaerung()
func _rechne_zinsen() -> int: return wirtschaft._rechne_zinsen()
func zins_meldung() -> String: return wirtschaft.zins_meldung()
func beute_hoechstens(w: Dictionary) -> int: return wirtschaft.beute_hoechstens(w)
func _praemie_gutschreiben(betrag: int, wo: Vector2) -> void: wirtschaft._praemie_gutschreiben(betrag, wo)
func _nachschub() -> void: wirtschaft._nachschub()


## Bauzeit-Limit eines Szenarios – nach Ablauf startet die Welle von selbst.
var bauzeit_rest := -1.0   # Sekunden (Echtzeit); < 0 = kein Limit in dieser Bauphase

func _starte_bauzeit() -> void:
	bauzeit_rest = float(Werte.bauzeit()) if Werte.bauzeit() > 0 and szenario_editor == null and tutorial == null else -1.0


func _bauzeit_tick(delta: float) -> void:
	if bauzeit_rest < 0.0 or phase != Phase.BAU or _menue != null or (_hud != null and _hud.pausiert()):
		return
	bauzeit_rest -= delta / maxf(Engine.time_scale, 0.01)
	if bauzeit_rest <= 0.0:
		bauzeit_rest = -1.0
		melde(tr("Die Bauzeit ist um – die Welle kommt."), 3.0)
		starte_welle(true)


## Minenfeld – der erste Gegner am Boden auf einem scharfen Feld löst die Mine aus (einmal je Runde).
var _minen_scharf: Dictionary = {}

func _minen_pruefen() -> void:
	if _minen_scharf.is_empty():
		return
	for g in gegner:
		if not is_instance_valid(g) or g._auf_wall:
			continue
		var z := karte.zelle_bei(g.position)
		if _minen_scharf.has(z):
			_minen_scharf.erase(z)
			effekte.fx("spreng", karte.mitte(z) + Vector2(0, 20), 0.4)
			g.nimm_schaden(Werte.MINE_SCHADEN)


## Erzadern – jede Fabrik oder jeder Turm auf einer Erzader bringt ERZ_BONUS je Runde.
func erz_ertrag() -> int:
	var n := 0
	for z: Vector2i in karte.boden:
		if karte.boden[z] == "erz" and (karte.inhalt(z) == Karte.FABRIK or karte.ausbau.get(z, Karte.FREI) == Karte.TURM):
			n += 1
	return einkommen(n * Werte.ERZ_BONUS)


## Runde 20, zweiter Teil (18.11.): Die erste Welle ist abgewehrt – Rundenbonus wie sonst, dann fällt der Schild,
## die Truppen (bis auf eine je Fabrik) verlassen die Stellungen, und die Gegner kommen in Schleife (Leben wie früher im Endkampf).
func _starte_gegenangriff() -> void:
	var angreifer := phantom_modus == "angriff"   # der Angreifer bekommt kein Geld, sein Budget steht je Runde fest
	var bonus := 0 if angreifer else einkommen(Werte.wellen_bonus(welle))   # „Doppeltes Geld“, Werte-Mod
	var beute_teil: Dictionary = {} if angreifer else wirtschaft._zahle_beute()   # die Beute des Abwehrteils wie an einem Rundenende
	var zins := 0 if angreifer else _rechne_zinsen()
	budget += bonus + zins
	wirtschaft._merke_abrechnung(beute_teil, bonus)
	var ausgezahlt := int(beute_teil.get("zahlt", 0))
	endkampf = true
	_push_ab = _kampf_sek
	_patt_neu()
	_welle["leben_faktor"] = Werte.endkampf_leben()
	karte.schild = false
	karte.zeige_angriff = true
	karte.aktualisiere_pfad()
	_nachspiel = 0.0
	_spawn_in = Werte.ENDKAMPF_PAUSE
	# je Fabrik bleibt eine Truppe in ihrer Stellung, die übrigen steigen ab und greifen an
	var bleibt := {}
	for e in einheiten:
		if not is_instance_valid(e) or e.posten_zelle == Karte.KEINE or e.zustand != Einheit.Zustand.AUF_POSTEN:
			continue
		if e.ist_pilot or e.in_batterie() or e.daten.get("pilot", false):
			continue
		if not bleibt.has(e.fabrik_zelle):
			bleibt[e.fabrik_zelle] = e
			continue
		if karte.posten.get(e.posten_zelle) == e:
			karte.posten.erase(e.posten_zelle)
		e.posten_verloren()
	if angreifer:
		_einblendung.banner(tr("GEGENANGRIFF!"), tr("Dein Schild ist gefallen – die Verteidiger stürmen dein HQ."), _F_ROT)
		melde(tr("Dein Schild ist gefallen. Dein Plan läuft jetzt in Schleife – halte dein HQ so lange wie möglich oder brich durch."), 12.0)
	else:
		_einblendung.banner(tr("GEGENANGRIFF!"), tr("Der Schild ist gefallen – zerstört das HQ der Myriaden."), _F_ROT)
		melde(tr("Welle abgewehrt: +%d Budget. Der Schild ist gefallen – GEGENANGRIFF! Zerstört das HQ. Gebt euren Truppen einen Fußweg (blaue Linie).") % (bonus + zins + ausgezahlt), 12.0)
	if zins_meldung() != "":
		melde(zins_meldung() + "  |  " + _meldung, _meldung_zeit, _meldung_art)
	Ton.spiele(self, "wellenstart", 0.0, 0.0, "alert")


# ------------------------------------------------------------ Patt in Runde 20 (25.11.)

var _push_ab := -1.0      # _kampf_sek beim Beginn des Gegenangriffs (-1 = noch keiner in dieser Runde)
var _patt_uhr := 0.0      # Echtzeit-Sekunden ohne Schaden am HQ und ohne genommenes Leben
var _patt_leben := 0
var _patt_hq := 0.0
var patt := false         # diese Partie endete durch Patt


func _patt_neu() -> void:
	_patt_uhr = 0.0
	_patt_leben = leben
	_patt_hq = hq.leben if is_instance_valid(hq) else 0.0


## Nur im Phantom-Modus und nur im Gegenangriff der letzten Runde (vorher kann niemand das HQ treffen).
func patt_aktiv() -> bool:
	return phantom_modus != "" and endkampf and phase == Phase.KAMPF and welle >= Werte.LETZTE_RUNDE


## Sekunden bis zum Patt (-1 = gerade keine Regel).
func patt_rest() -> float:
	return maxf(Phantom.PATT_SEK - _patt_uhr, 0.0) if patt_aktiv() else -1.0


## `echt` = vergangene Sekunden in Echtzeit (unabhängig vom Spieltempo). Ein Treffer am HQ oder ein genommenes Leben
## stellt die Uhr zurück.
func _patt_tick(echt: float) -> void:
	if not patt_aktiv() or not is_instance_valid(hq):
		return
	if leben < _patt_leben or hq.leben < _patt_hq:
		_patt_uhr = 0.0
	else:
		_patt_uhr += echt
	_patt_leben = leben
	_patt_hq = hq.leben
	if _patt_uhr >= Phantom.PATT_SEK:
		patt = true
		if phantom_modus == "angriff":
			phantom_partie.angriff_ende("patt")   # zählt als „nicht geknackt“
		else:
			_gewonnen()


## Runde hochzählen und alles für die nächste Bauphase herrichten.
func _naechste_bauphase() -> void:
	Profil.uhr_buchen()   # Rundenende: Spielzeit gleich gutschreiben
	welle += 1
	waehle_variante()
	_auftrag_neu()   # Pauls Aufträge
	if welle == Werte.WAELLE_AB_WELLE and not sandbox and phantom_modus != "angriff" and herausforderung in ["", "doppelt", "elitewellen"] and Werte.startpaket_waelle(brakk_modus) > 0:
		freie_waelle = Werte.startpaket_waelle(brakk_modus)   # je Anführer; 7.12. (I1): Irrtürmer nur noch im Brakk-Mode
		melde(tr("Erdwälle sind frei: Die ersten %d bekommst du geschenkt. Lenke damit den Gegnerweg um – oben links siehst du, wie lang er wird.") % freie_waelle, 9.0)
	_nachschub()   # nur mit Economy-Modell
	if Werte.plan_runde(welle) >= Werte.CHECKPOINTS_AB_WELLE and not karte.cp_aktiv:   # Szenario-Wellen aus dem Pool zählen nach ihrem Plan
		karte.cp_aktiv = true
		karte.aktualisiere_pfad()
	_aktualisiere_zone()
	# Stein-Schleudern stehen in jeder Runde woanders; der neue Kreis ist in der Bauphase zu sehen
	if Werte.plan_runde(welle) >= Werte.SPRENGER_AB_WELLE:
		for b in zonenbauten:
			if b.art == "schleuder":
				schleuder_umzug(b, true)
	karte.zeige_schwachstelle = Werte.plan_runde(welle) >= Werte.SPRENGER_AB_WELLE
	if welle == Werte.LETZTE_RUNDE:
		if phantom_modus == "angriff":
			melde(tr("Letzte Runde: Erst läuft deine Welle wie gewohnt. Ist sie abgewehrt, fällt dein Schild und die Verteidiger stürmen dein HQ."), 12.0)
		elif Werte.ziel() != "gegenangriff":
			melde(tr("Letzte Runde: Übersteht ihr diese Welle, ist die Partie gewonnen.") if Werte.ziel() == "ueberleben" else tr("Letzte Runde: Übersteht sie und haltet mindestens einen Checkpoint."), 10.0)
		else:
			# Runde 20 in zwei Teilen – erst die Welle ganz normal abwehren (alle in Stellung wie in
			# Runde 19), danach fällt der Schild und es geht in den Gegenangriff.
			melde(tr("Letzte Runde: Wehrt zuerst die Welle ab wie gewohnt. Danach fällt der Schild und ihr geht in den Gegenangriff auf das HQ."), 12.0)
	phase = Phase.BAU
	karte.brut_aktualisieren()
	karte.zeige_pfad_kraeftig = true
	for e in einheiten:
		if e != kommandant and not namhaft.bleibt(e):   # Sonde 7 – Überlebende bleiben
			e.queue_free()
	einheiten.clear()
	stufenwerk.raeume_auf()
	turm_stufe4.runde_ende()   # Krater und Eis weg, Schilde verfallen
	turm_pfade.runde_ende()
	truppenturm.runde_ende()   # Besatzung voll, Koloss zurück
	turmfeuer.pp_runde_ende()   # Breitwalzen wieder auf, Leben voll
	for tz: Vector2i in turmfeuer.werkschutz.keys():   # Rundenende – der Werkschutz ist wieder vollzählig im Truppenturm
		if str(karte.turm_art.get(tz, "")) != "truppen":
			turmfeuer.werkschutz.erase(tz)
			karte.werkschutz_zahl.erase(tz)
			continue
		turmfeuer.werkschutz[tz] = {"timer": 0.0, "einheiten": [], "drin": int(karte.turm_wert(tz, "werkschutz", 2)), "ruhe": 0.0, "schuss": 0.0}
		karte.werkschutz_zahl[tz] = int(turmfeuer.werkschutz[tz]["drin"])
	held_aura.neue_runde()
	if kommandant != null:
		kommandant.neue_runde()
		einheiten.append(kommandant)
	if klonmaschine != null:
		klonmaschine.queue_free()
		klonmaschine = null
	for z: Vector2i in fabriken:
		(fabriken[z]["einheiten"] as Array).clear()
	_auswahl = null
	karte.posten.clear()
	karte.posten2.clear()
	karte.besatzung.clear()
	namhaft.runde_ende()   # Überlebende marschieren zum HQ
	karte.fortschritt.clear()
	karte.repariere_alles()
	for i in karte.checkpoints.size():
		karte.cp_einnahme[i] = 0.0
		karte.cp_fortschritt[i] = 0.0
		karte.cp_tempo[i] = 0.0
	effekte.leeren()
	if herausforderung == "mauern_fest":
		setze_kartenmauern(Werte.MAUERN_FEST, true)   # die fertige Mauer steht zu jeder Bauphase wieder (Erdwälle baut man hier nicht)
	_merke_sitzung("Bauphase")   # sprache: fest
	_speichere_zwischenstand()
	_starte_bauzeit()
	if brakk_modus and ego == null and hd != null and kommandant != null:
		_ego_umschalten.call_deferred()   # Brakk-Mode – nach einem Fall geht es in der Bauphase wieder in die Ego-Sicht


# ------------------------------------------------- Rückmeldungen der Figuren

## Felder, die Truppen auf dem Weg zu ihrer Stellung meiden: alles im Gefahrenradius um einen Gegner am Boden.
func gefahrenzellen(radius: float = Werte.GEFAHR_RADIUS) -> Dictionary:
	if _gefahr_stand != Engine.get_physics_frames():   # 9a: je Simulationsschritt neu
		_gefahr_stand = Engine.get_physics_frames()
		_gefahr_je = {}
	if _gefahr_je.has(radius):
		return _gefahr_je[radius]
	var zellen := {}
	var r := int(ceil(radius))
	for g in gegner:
		if g._auf_wall:
			continue
		var mitte := karte.zelle_bei(g.position)
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				if Vector2(dx, dy).length() <= radius:
					zellen[mitte + Vector2i(dx, dy)] = true
	_gefahr_je[radius] = zellen
	return zellen


## Schutzschild: Gegner in ihrer Zone sind bis zur letzten Runde nicht angreifbar.
func _geschuetzt(g: Gegner) -> bool:
	if order24 != null and (g == order24.brakk_ziel or order24.geheim):
		return false   # Befehl 24 – am Myriaden-HQ gibt es keinen Schild, weder für Brakk noch für seine Myriaden
	return not endkampf and karte.zelle_bei(g.position).x < Werte.ZONE_SPALTEN


## Die Spitze des Gegners: wer auf der Hauptlinie am weitesten Richtung Basis vorgerückt ist.
func vorderster_gegner() -> Gegner:
	var bester: Gegner = null
	var kleinster := 1 << 20
	for g in gegner:
		if _geschuetzt(g):
			continue
		var rest := g.rest_weg()
		if rest < kleinster:
			kleinster = rest
			bester = g
	return bester


## Wo fängt diese Bodentruppe einen Gegner ab? Ein Feld auf dem Weg eines Gegners, an dem sie VOR ihm ankommt.
## Sie läuft also entgegen (auch durch ein Tor), nie hinterher. Karte.KEINE = niemand ist abzufangen: stehen bleiben.
func abfangfeld(e: Einheit) -> Vector2i:
	var hier := karte.zelle_bei(e.position)
	var grenze := Werte.ZONE_SPALTEN + (0 if endkampf else Werte.ZONE_ABSTAND)
	for cp: Vector2i in karte.checkpoints:
		grenze = mini(grenze, cp.x)   # ein Checkpoint nah an der Zone wird trotzdem verteidigt
	var e_tempo: float = maxf(float(e.daten["tempo"]), 0.1)
	var kandidaten: Array = []
	for g in gegner:
		if not _geschuetzt(g) and g.rest_weg() < (1 << 20):
			kandidaten.append(g)
	kandidaten.sort_custom(func(x: Gegner, y: Gegner): return x.rest_weg() < y.rest_weg())
	var geprueft := 0
	var gesehen := {}
	for g: Gegner in kandidaten:
		var weg: Array[Vector2i] = g.kommender_weg(Werte.ABFANG_WEIT)
		if weg.is_empty() or gesehen.has(weg[0]):
			continue   # Gegner desselben Trupps laufen denselben Weg: einmal prüfen reicht
		gesehen[weg[0]] = true
		geprueft += 1
		if geprueft > 4:
			break
		# Ein stehender Gegner (nimmt einen Checkpoint ein, kämpft) kommt nicht entgegen: zu ihm hingehen.
		var g_tempo: float = 0.02 if g.steht() else maxf(g.tempo(), 0.1)
		for i in weg.size():
			var z: Vector2i = weg[i]
			if z.x < grenze or not karte.ist_frei(z):
				continue
			if z != hier and _abfaenger_auf(z, e) >= Werte.ABFANG_JE_FELD:
				continue
			var zu_fuss := karte.einheiten_weg(hier, z)
			if zu_fuss.is_empty() and z != hier:
				continue
			# rechtzeitig da? (eine halbe Sekunde Luft)
			if maxi(zu_fuss.size() - 1, 0) / e_tempo <= i / g_tempo + 0.5:
				return z
	return Karte.KEINE


func _abfaenger_auf(z: Vector2i, ausser: Einheit) -> int:
	var n := 0
	for e in einheiten:
		if e != ausser and e.marschziel() == z:
			n += 1
	return n


# ------------------------------------------------------------ Reparatur durch Reservepiloten

var _ausfall_zeit: Dictionary = {}  # von einem Sprenger gesprengte Fabrik -> Sekunden, bis sie von selbst wieder läuft
var _reparaturen: Dictionary = {}   # Gebäude- oder Turmfeld -> Pilot, der es gerade übernimmt

## Das nächste kaputte Ding, das dieser Pilot zu Fuß erreicht: {"z": Feld, "neben": Feld daneben} oder {}.
func reparaturziel(pilot: Einheit) -> Dictionary:
	if order24 != null:
		return order24.reparaturziel(pilot)   # Befehl 24 – nur der eigene Pilot, nur sabotierte Fabriken
	var hier := karte.zelle_bei(pilot.position)
	var kaputt: Array[Vector2i] = []
	for z: Vector2i in karte.ausgefallen:
		kaputt.append(z)
	for z: Vector2i in karte.turm_schaden:
		if karte.turm_lahm(z):
			kaputt.append(z)
	var bestes := {}
	var beste := 1 << 20
	for z in kaputt:
		var wer: Variant = _reparaturen.get(z)
		if is_instance_valid(wer) and wer != pilot and einheiten.has(wer):
			continue
		for n in Karte.NACHBARN:
			var neben: Vector2i = z + n
			if not karte.ist_frei(neben):
				continue
			var weg := karte.einheiten_weg(hier, neben)
			if weg.is_empty() and hier != neben:
				continue
			if weg.size() < beste:
				beste = weg.size()
				bestes = {"z": z, "neben": neben}
	if not bestes.is_empty():
		_reparaturen[bestes["z"]] = pilot
	return bestes


func ist_kaputt(z: Vector2i) -> bool:
	return karte.ausgefallen.has(z) or karte.turm_lahm(z)


func repariere(z: Vector2i, still: bool = false) -> void:
	_reparaturen.erase(z)
	if OS.get_environment("TD_WURF_LOG") != "":
		print("REPARIERT R%d %s (%s)" % [welle, z, "Turm" if karte.turm_lahm(z) else "Gebäude"])
	if karte.turm_lahm(z):
		karte.turm_schaden.erase(z)
		melde(tr("Ein Reservepilot hat einen Turm wieder in Gang gebracht."), 3.0)
	elif karte.ausgefallen.has(z):
		for betroffen: Vector2i in [z, karte.paar.get(z, Karte.KEINE)]:
			if betroffen != Karte.KEINE and karte.feld.has(betroffen):
				karte.ausgefallen.erase(betroffen)
				karte.leben[betroffen] = karte.max_leben(karte.feld[betroffen])
		if not still:
			melde(tr("Ein Reservepilot hat ein ausgefallenes Gebäude repariert."), 3.0)
	karte.queue_redraw()


## Ist im Umkreis von `radius` um `punkt` gerade kein Gegner?
func ist_ruhig(punkt: Vector2, radius: float) -> bool:
	for g in gegner:
		if punkt.distance_to(g.position) <= radius:
			return false
	return true


func naechster_gegner(von: Vector2) -> Gegner:
	var bester: Gegner = null
	var beste := INF
	for g in gegner:
		if _geschuetzt(g):
			continue
		var d := von.distance_squared_to(g.position)
		if d < beste:
			beste = d
			bester = g
	return bester


## Nächster Gegner innerhalb der Reichweite; mit `braucht_sicht` nur, wenn kein Wall dazwischen liegt.
## `von_wall` = Erdwall, auf dem der Schütze steht (Stellung, Turm): Dann gilt die Sichtregel von oben.
## Ziel in Reichweite und Sicht. `modus`: "erste" (am weitesten auf dem Weg – Grundregel), "letzte", "staerkste".
## Provokation: Ein Schildträger in Reichweite und Sicht geht in jedem Modus vor (Brakk übergeht das mit `provokation = false`).
func gegner_in_reichweite(von: Vector2, weite: float, braucht_sicht: bool, von_wall: Vector2i = Karte.KEINE, modus: String = "erste", provokation: bool = true) -> Gegner:
	var bester: Gegner = null
	var beste := INF
	var schildtraeger: Gegner = null
	var bester_schild := INF
	var grenze := weite * weite
	for g in gegner:
		var d := von.distance_squared_to(g.position)
		if d > grenze or _geschuetzt(g):
			continue
		var wert: float
		match modus:
			"letzte":
				wert = -float(g.rest_weg()) + d * 1e-6
			"staerkste":
				wert = -g.leben + d * 1e-6
			_:
				wert = float(g.rest_weg()) + d * 1e-6
		# 9a (Leistung): die teure Sichtprüfung nur, wenn der Gegner überhaupt gewählt würde – das Ergebnis ist dasselbe
		if wert >= beste and not (provokation and g.rolle == "schild" and wert < bester_schild):
			continue
		if von_wall != Karte.KEINE and not karte.sicht_von_wall(von_wall, von, g.position):
			continue
		if braucht_sicht and not karte.sicht_grosszuegig(von, g.position):   # 21.12. Paul: Kanten großzügiger
			continue
		if wert < beste:
			beste = wert
			bester = g
		if provokation and g.rolle == "schild" and wert < bester_schild:
			bester_schild = wert
			schildtraeger = g
	return schildtraeger if schildtraeger != null else bester


## Zielwahl der Truppen einer Fabrik (im Fabrikmenü einstellbar).
func zielmodus(fabrik: Vector2i) -> String:
	return str(fabriken.get(fabrik, {}).get("ziel", "erste"))


func setze_zielmodus(fabrik: Vector2i, modus: String) -> void:
	if not fabriken.has(fabrik):
		return
	fabriken[fabrik]["ziel"] = modus
	_notiere({"a": "ziel", "x": fabrik.x, "y": fabrik.y, "modus": modus})


## Stellungen, die einer Fabrik per Pfeil zugewiesen sind (leer = frei wählen).
func zugewiesen(fabrik: Vector2i) -> Array:
	var liste: Array = []
	for w in fabriken.get(fabrik, {}).get("stellungen", []):
		if karte.ausbau.get(w, Karte.FREI) == Karte.STELLUNG:
			liste.append(w)
	return liste


## Für welche Fabrik ist diese Stellung reserviert? (KEINE = frei für alle)
func reserviert_fuer(stellung: Vector2i) -> Vector2i:
	for f: Vector2i in fabriken:
		if (fabriken[f].get("stellungen", []) as Array).has(stellung):
			return f
	return Karte.KEINE


## Pfeil von der Fabrik auf eine Stellung: zuweisen oder (zweites Mal) wieder lösen.
func schalte_zuweisung(fabrik: Vector2i, stellung: Vector2i) -> void:
	if not fabriken.has(fabrik) or karte.ausbau.get(stellung, Karte.FREI) != Karte.STELLUNG or str(fabriken[fabrik]["typ"]) == "pilot":
		return
	if str(fabriken[fabrik].get("wahl2", "")) == "rueckstoss":
		melde(tr("Die Rückstoßdüse geht in keine Stellung."), 4.0)
		return
	var liste: Array = fabriken[fabrik].get("stellungen", [])
	if liste.has(stellung):
		liste.erase(stellung)
	else:
		# Eine Stellung gehört nur einer Fabrik: bei einer anderen austragen
		# (ein MG-Nest mit zweitem Platz: je Platz einer)
		var andere: Array = mg_stellung.pfeile(stellung)
		for i in andere.size() - (1 if mg_stellung.zweiter_platz(stellung) else 0):
			(fabriken[andere[i]].get("stellungen", []) as Array).erase(stellung)
		liste.append(stellung)
		erfolg("fester_platz")
		fabriken[fabrik]["stellungen"] = liste
		# Sitzt dort eine fremde Truppe, räumt sie den Platz
		mg_stellung.raeume_platz(stellung, fabrik)
	fabriken[fabrik]["stellungen"] = liste
	_notiere({"a": "zuweisung", "x": fabrik.x, "y": fabrik.y, "sx": stellung.x, "sy": stellung.y})
	melde(tr("Stellungen dieser Fabrik: %d zugewiesen%s") % [zugewiesen(fabrik).size(), "" if not zugewiesen(fabrik).is_empty() else tr(" – die Truppen wählen wieder frei")], 3.0)
	karte.queue_redraw()


## Stufen v2: Fabrik mit der Stufe-3-Karte „Besatzung“?
func _ist_besatzung(f: Vector2i) -> bool:
	return str(fabriken.get(f, {}).get("faehigkeit", "")) == "besatzung"


## Gelber Pfeil auf einen Formturm (nur „Besatzung“): Platz zuweisen oder lösen.
func schalte_turm_zuweisung(fabrik: Vector2i, turm: Vector2i) -> bool:
	if not stufenwerk.schalte_turm(fabrik, turm):
		return false
	_notiere({"a": "turmzuweisung", "x": fabrik.x, "y": fabrik.y, "sx": turm.x, "sy": turm.y})
	return true


## Ein Ziel, auf das eine Besatzungs-Fabrik zeigt, aber keinen Platz hat (anderer Turm, Batterie, Generator).
func _hinweis_unbesetzbar(z: Vector2i) -> void:
	if karte.ausbau.get(z, Karte.FREI) == Karte.TURM and not stufenwerk.turm_besetzbar(z):
		melde(tr("%s hat keinen Platz für eine Truppe – besetzbar sind Geschütz-, Frost- und Lanzenturm.") % tr(str(Werte.TURMARTEN.get(karte.turm_art.get(z, ""), {}).get("name", "Dieser Turm"))), 3.0)
	elif karte.inhalt(z) == Karte.BATTERIE or karte.inhalt(z) == Karte.GENERATOR:
		melde(tr("Hier ist kein Platz für eine Besatzung – besetzbar sind Geschütz-, Frost- und Lanzenturm."), 3.0)


func naechste_bodeneinheit(von: Vector2, max_abstand: float) -> Einheit:
	if not PaulKoeder.alle.is_empty():
		var koeder := PaulKoeder.naechster(von, max_abstand)   # Pauls Falschgeld zieht das Feuer auf sich
		if koeder != null:
			return koeder
	var bester: Einheit = null
	var beste := max_abstand * max_abstand
	for e in einheiten:
		if not e.am_boden():
			continue
		if order24 != null and order24.kein_gegner_ziel(e):
			continue   # Befehl 24, Überläufer – die Myriaden greifen Brakk nicht an
		if namhaft.getarnt(e):
			continue   # Phantomschütze getarnt
		var d := von.distance_squared_to(e.position)
		if d <= beste:
			beste = d
			bester = e
	return bester


## Ziel für einen Fernkämpfer: die nächste Einheit – in Stellung, oder am Boden bei freier Sicht.
## Türme sind vorerst unangreifbar.
## `nur`: 0 = Stellungen und sichtbare Bodentruppen, 1 = nur Truppen in Stellungen, 2 = nur sichtbare Bodentruppen
func fernziel(von: Vector2, weite: float, nur: int = 0) -> Einheit:
	if not PaulKoeder.alle.is_empty():
		var koeder := PaulKoeder.naechster(von, weite)   # Pauls Falschgeld zieht das Feuer auf sich
		if koeder != null:
			return koeder
	var bestes: Einheit = null
	var beste := weite * weite
	for e in einheiten:
		if order24 != null and order24.kein_gegner_ziel(e):
			continue   # Befehl 24, Überläufer – die Myriaden greifen Brakk nicht an
		if namhaft.getarnt(e):
			continue   # Phantomschütze getarnt
		var d := von.distance_squared_to(e.position)
		if d <= beste and e.am_boden() and karte.boden_bei(e.position) == "wald" and d > pow(Werte.WALD_SICHT * Werte.ZELLE, 2.0):
			continue   # im Wald erst aus der Nähe zu sehen
		if d <= beste and ((nur != 2 and e.in_stellung()) or (nur != 1 and e.am_boden() and karte.sicht_frei(von, e.position))):
			beste = d
			bestes = e
	return bestes


## Letzte Runde: Jede Bodentruppe bekommt ihr eigenes Feld in der Zone, in Schussweite zum HQ.
## So treten die Truppen durchs Schild und verteilen sich, statt sich auf einem Feld davor zu stapeln.
var _angriffsfelder: Dictionary = {}   # Zelle -> Einheit

func angriffsfeld(e: Einheit) -> Vector2i:
	for z: Vector2i in _angriffsfelder:
		if _angriffsfelder[z] == e:
			return z
	var belegt := {}
	for z: Vector2i in _angriffsfelder.keys():
		var wer: Variant = _angriffsfelder[z]
		if is_instance_valid(wer) and einheiten.has(wer):
			belegt[z] = true
		else:
			_angriffsfelder.erase(z)
	for b in zonenbauten:
		belegt[b.zelle] = true
	var ziel := hq.position if is_instance_valid(hq) else karte.mitte(Werte.ANGRIFFS_ZELLE)
	var weite: float = (float(e.daten["reichweite"]) - 0.4) * Werte.ZELLE
	var bestes := Karte.KEINE
	var beste := INF
	# die Zone selbst und zwei Spalten davor, falls sie voll ist
	for x in Werte.ZONE_SPALTEN + 2:
		for y in Werte.ZEILEN:
			var z := Vector2i(x, y)
			if belegt.has(z) or not karte.ist_frei(z):
				continue
			# In Schussweite zum HQ so weit hinten wie möglich (die nahen Felder bleiben für Truppen mit kurzer Reichweite);
			# gibt es kein Feld in Schussweite mehr, das nächste zum HQ.
			var d := karte.mitte(z).distance_to(ziel)
			var wertung := -d if d <= weite else 100000.0 + d
			if wertung < beste:
				beste = wertung
				bestes = z
	if bestes == Karte.KEINE:
		return Werte.ANGRIFFS_ZELLE
	_angriffsfelder[bestes] = e
	return bestes


func gib_angriffsfeld_frei(e: Einheit) -> void:
	for z: Vector2i in _angriffsfelder.keys():
		if _angriffsfelder[z] == e:
			_angriffsfelder.erase(z)


## Ziel für Schüsse eigener Truppen in der letzten Runde: das nächste Gebäude in der Zone des Gegners.
func zonenbau_in_reichweite(von: Vector2, weite: float, braucht_sicht: bool, von_wall: Vector2i = Karte.KEINE) -> Zonenbau:
	if not endkampf:
		return null
	var bester: Zonenbau = null
	var beste := weite * weite
	for b in zonenbauten:
		var d := von.distance_squared_to(b.position)
		if d > beste:
			continue
		if von_wall != Karte.KEINE and not karte.sicht_von_wall(von_wall, von, b.position):
			continue
		if not braucht_sicht or karte.sicht_frei(von, b.position):
			beste = d
			bester = b
	return bester


func zonenbau_zerstoert(b: Zonenbau) -> void:
	zonenbauten.erase(b)
	b.queue_free()
	if b == hq and phantom_modus == "angriff":
		phantom_partie.angriff_ende("hq")
	elif b == hq:
		_gewonnen()
	else:
		melde(tr("Schleuder zerstört!"), 3.0)


## Partie gewonnen – HQ zerstört oder (Szenario) das Spielziel erreicht.
func _gewonnen() -> void:
	if phase == Phase.ENDE:
		return
	ausgang = "sieg"
	loesche_sitzung()
	phase = Phase.ENDE
	if not sandbox:
		loesche_zwischenstand()
	_schliesse_runde("sieg")
	# Erfolge zum Sieg
	if Werte.ziel() == "gegenangriff" and not patt:   # beim Patt ist kein HQ zerstört
		_phantom_neu = not Profil.phantom_frei()
		erfolg("gegenangriff")
		_phantom_neu = _phantom_neu and Profil.phantom_frei()   # Hinweis auf dem Siegbild
	if leben >= _leben_vor_runde:
		erfolg("unberuehrt")
	if not _fabrik_gebaut():
		erfolg("ohne_fabrik")
	_erfolge_zum_sieg()
	var als_phantom := false
	if protokoll_an and not ohne_spuren and not sandbox and not _protokoll.has("sandbox_sprung") and Werte.ist_hauptkarte() and not brakk_modus and herausforderung == "" and Anfuehrer.ranglistenfaehig(Werte.anfuehrer) and not _protokoll.has("code") and not Werte.experiment_aktiv():   # Phantome nur auf der Hauptkarte, nicht im Brakk-Mode oder in Herausforderungen; 19.11.: nicht mit Paul; 20.11.: nicht per Code; 29.11.: nicht aus Experimenten
		# Eine gewonnene Partie wird zum Verteidigungs-Phantom für den Phantom-Modus
		var daten := Phantom.aus_partie(_protokoll, _protokoll_datei)
		var vpfad := "" if daten.is_empty() else Phantom.speichere("verteidigung", daten)
		als_phantom = vpfad != ""
		if als_phantom:
			schlussbild.merke_export(daten, "verteidigung")
			Profil.phantom_erstellt()
			erfolg("spiegelbild")
			_verteidigung_online.call_deferred(vpfad, daten)
	if phantom_modus == "verteidigung" and not als_phantom:
		_verteidigung_online.call_deferred("", {})   # das Duell zählt auch, wenn aus dem Sieg kein neues Phantom wird
	var besiegt := 0
	for n: int in _profil_kills.values():
		besiegt += n
	var sek := 0.0
	for r: Dictionary in _protokoll.get("runden", []):
		sek += float((r.get("ergebnis", {}) as Dictionary).get("sekunden", 0.0))
	var vw := _partie_ins_profil(true)
	_szenario_ergebnis(true)   # Medaille bzw. Testergebnis
	if brakk_modus and ego != null:
		ego.sieg(sek)   # Brakk-Mode – eigener Abspann und Übersicht
		if order24 == null and not sandbox and phantom_modus == "":
			Profil.setze_einstellung("rogue_frei", true)   # Classic gewonnen – Rogue ist frei …
			erfolg("classic")
			ego._sieg_bericht["weiter"] = Werte.anfuehrer == "brakk"   # … und Brakk kann gleich weiterspielen (Befehl 24)
		return
	schlussbild.zeige_sieg({"welle": welle, "leben": leben, "max_leben": Werte.START_LEBEN, "besiegt": besiegt,
		"sekunden": sek, "phantom": als_phantom, "wertung": vw}, als_phantom)


## Ende einer Partie auf einer eigenen Karte oder einem Szenario. Im Test nur das Ergebnis
## für den Editor; sonst die Medaille (Gold: kein Leck, Silber: mindestens 2/3 der Leben, Bronze: geschafft) bzw. bei
## „Endlos“ die Rekordrunde – im Profil, das Startmenü zeigt sie im Steckbrief.
func _szenario_ergebnis(sieg: bool) -> void:
	if phantom_modus == "" and Werte.ist_eigene_karte(Werte.karte_name):
		Erfolge.melde("kartenbauer")   # auch im Test aus dem Editor (erfolg() nähme die Sandbox aus)
	if sandbox or phantom_modus != "" or Werte.ist_hauptkarte():
		return
	if SzenarioEditor.testet:
		SzenarioEditor.letzter_test = {"sieg": sieg, "runde": welle, "leben": leben, "max_leben": Werte.START_LEBEN}
		return
	if _protokoll.has("sandbox_sprung"):
		return
	var kname := Werte.karte_name
	if Werte.ziel() == "endlos":
		if welle > int(Profil.einstellung("rekord:" + kname, 0)):
			Profil.setze_einstellung("rekord:" + kname, welle)
		return
	if sieg and not Werte.ist_eigene_karte(kname):
		erfolg("herausgefordert")
	if not sieg or not bool(Werte.KARTE_REGELN.get("medaillen", true)):
		return
	var m := 3 if leben >= Werte.START_LEBEN else (2 if leben * 3 >= Werte.START_LEBEN * 2 else 1)
	if m > int(Profil.einstellung("medaille:" + kname, 0)):
		Profil.setze_einstellung("medaille:" + kname, m)
		melde(tr("Neue Bestleistung: %s-Medaille.") % tr(["Bronze", "Silber", "Gold"][m - 1]), 6.0)


## Ziel einer Schleuder: die nächste Truppe in einer Stellung, sonst die nächste Fabrik (als Zelle).
func schleuderziel(von: Vector2, weite: float) -> Variant:
	if brakk_modus and kommandant != null and not kommandant.gefallen and Zufall.f() < 0.5 and von.distance_to(kommandant.position) <= weite:
		return kommandant   # Brakk-Mode – jeder zweite Wurf gilt Brakk, wenn er in Reichweite ist
	var bestes: Variant = null
	var beste := weite * weite
	var plus: float = elitewellen.schleuder_fabrik_plus() * Werte.ZELLE
	if plus > 0.0:
		# Sprenger-Akt ab V2 – Fabriken zuerst, mit größerer Reichweite
		var weit := (weite + plus) * (weite + plus)
		for z: Vector2i in karte.feld:
			if karte.feld[z] != Karte.FABRIK or karte.ausgefallen.has(z) or karte.in_kuppel(karte.mitte(z)):
				continue
			var d := von.distance_squared_to(karte.mitte(z))
			if d <= weit:
				weit = d
				bestes = z
		if bestes != null:
			return bestes
	for e in einheiten:
		if not e.in_stellung() or karte.in_kuppel(e.position):
			continue
		var d := von.distance_squared_to(e.position)
		if d <= beste:
			beste = d
			bestes = e
	if bestes != null:
		return bestes
	# keine Stellung in Reichweite: dann auf den dichtesten Haufen Bodentruppen (Flächentreffer)
	var haufen: Variant = haufen_ziel(von, weite)
	if haufen != null:
		return haufen
	for z: Vector2i in karte.feld:
		if (karte.feld[z] != Karte.FABRIK and karte.feld[z] != Karte.BATTERIE) or karte.ausgefallen.has(z) or karte.in_kuppel(karte.mitte(z)):
			continue
		var d := von.distance_squared_to(karte.mitte(z))
		if d <= beste:
			beste = d
			bestes = z
	return bestes


## Mitte des dichtesten Haufens von Bodentruppen in Reichweite (mindestens Werte.HAUFEN_MIN), sonst null.
func haufen_ziel(von: Vector2, weite: float, ohne_rauch: bool = false) -> Variant:
	var bestes: Variant = null
	var meiste := Werte.HAUFEN_MIN - 1
	var radius := Werte.HAUFEN_RADIUS * Werte.ZELLE
	for e in einheiten:
		if not e.bodentruppe() or von.distance_to(e.position) > weite or (ohne_rauch and effekte.im_rauch(e.position)) or karte.in_kuppel(e.position):
			continue
		var n := 0
		for f in einheiten:
			if f.bodentruppe() and e.position.distance_to(f.position) <= radius:
				n += 1
		if n > meiste:
			meiste = n
			bestes = e.position
	return bestes


## Ein Stein, der unter einer Schildkuppel einschlagen würde, prallt ab.
func _prallt_ab(punkt: Vector2) -> bool:
	if not karte.in_kuppel(punkt):
		return false
	for k: Array in karte.kuppeln:
		if punkt.distance_to(k[0]) <= float(k[1]):
			objekt_zaehle(k[2], "abgewehrt", 1.0)
			erfolg("kuppelschlag")
			Ton.am_ort(self, "schild_treffer", punkt)
			break
	if Werte.grafik_neu:
		karte.waben.treffer(karte.kuppeln, punkt, karte._zeit)   # getroffene Wabe flackert, kleine Welle
	else:
		effekte.flaeche(punkt, 18.0, Color(0.6, 0.85, 1.0))
	return true


func _einschlag_haufen(punkt: Vector2) -> void:
	Ton.am_ort(self, "hit-thud", punkt)
	if _prallt_ab(punkt):
		return
	var radius := Werte.HAUFEN_RADIUS * Werte.ZELLE
	effekte.flaeche(punkt, radius, Color("c9a26b"))
	if OS.get_environment("TD_WURF_LOG") != "":
		print("HAUFEN R%d Stein bei %s" % [welle, karte.zelle_bei(punkt)])
	for e in einheiten.duplicate():
		if is_instance_valid(e) and e.bodentruppe() and e.position.distance_to(punkt) <= radius:
			e.nimm_fernschaden(Werte.SCHLEUDER["schaden_haufen"])   # Ruine deckt


## Ein Sprenger ohne lohnenden Erdwall hat eine Fabrik erreicht: Sie fällt für die Runde aus, Bodentruppen daneben werden getroffen.
func sprengung_fabrik(g: Gegner, z: Vector2i, ueberlebt := false) -> void:   # `ueberlebt` – Pionier
	var mitte := karte.mitte(z)
	if Werte.grafik_neu:
		effekte.fx("spreng", mitte + Vector2(0, 20), 0.5)
		Ton.spiele(self, "hit-boom")
	for i in 8:
		effekte.linie(mitte, mitte + Vector2.RIGHT.rotated(TAU * i / 8.0) * 60.0, Color("ffb347"))
	if not ueberlebt:
		gegner_entfernt(g)
	if karte.beschiesse(z, Werte.SPRENGER_FABRIK_SCHADEN):
		_ausfall_zeit[z] = Werte.SPRENGER_FABRIK_SEK
	if OS.get_environment("TD_WURF_LOG") != "":
		print("SPRENGT FABRIK R%d %s" % [welle, z])
	var radius := Werte.SPRENGER_TRUPP_RADIUS * Werte.ZELLE
	effekte.flaeche(mitte, radius, Color("ffb347"))
	for e in einheiten.duplicate():
		if is_instance_valid(e) and e.bodentruppe() and e.position.distance_to(mitte) <= radius:
			e.nimm_schaden(Werte.SPRENGER_TRUPP_SCHADEN)
	melde((tr("Ein Pionier hat eine Fabrik lahmgelegt – sie fällt %d Sekunden aus.") if ueberlebt else tr("Ein Sprenger hat eine Fabrik gesprengt – sie fällt %d Sekunden aus.")) % int(Werte.SPRENGER_FABRIK_SEK), 4.0)


func wurf(von: Zonenbau, ziel: Variant) -> void:
	# Eine Einheit kann sterben, während der Stein fliegt: deshalb nur ihre Kennung mitgeben, nicht das Objekt.
	# der Stein bleibt kurz im ausholenden Arm (SCHLEUDER_ABWURF), die Landezeit bleibt gleich
	var arm := Werte.SCHLEUDER_ABWURF
	Ton.am_ort(self, "myr-launch", von.position)
	if ziel is Vector2:
		effekte.wurf(von.position + Vector2(0, -30), ziel, Werte.SCHLEUDER["flugzeit"], _einschlag_haufen.bind(ziel), "stein", "", arm)
	elif ziel is Vector2i:
		if elitewellen.schleuder_fabrik_plus() > 0.0 and karte.inhalt(ziel) == Karte.FABRIK:
			# Sprenger-Akt – das Landefeld ist STEIN_FABRIK_ANSAGE s vorher markiert (Wurf entsprechend später)
			effekte.warnung(karte.mitte(ziel), Werte.STEIN_FABRIK_ANSAGE)
			var start := von.position + Vector2(0, -30)
			get_tree().create_timer(maxf(0.0, Werte.STEIN_FABRIK_ANSAGE - float(Werte.SCHLEUDER["flugzeit"])), true, true).timeout.connect(func() -> void:
				effekte.wurf(start, karte.mitte(ziel), Werte.SCHLEUDER["flugzeit"], _einschlag_gebaeude.bind(ziel), "stein", "", 0.0))
			return
		effekte.wurf(von.position + Vector2(0, -30), karte.mitte(ziel), Werte.SCHLEUDER["flugzeit"], _einschlag_gebaeude.bind(ziel), "stein", "", arm)
	else:
		var e := ziel as Einheit
		effekte.wurf(von.position + Vector2(0, -30), e.position, Werte.SCHLEUDER["flugzeit"], _einschlag_einheit.bind(e.get_instance_id(), e.position), "stein", "", arm)


func _einschlag_gebaeude(zelle: Vector2i) -> void:
	Ton.am_ort(self, "hit-thud", karte.mitte(zelle))
	if _prallt_ab(karte.mitte(zelle)):
		return
	if karte.inhalt(zelle) == Karte.FABRIK or karte.inhalt(zelle) == Karte.BATTERIE:
		karte.beschiesse(zelle, Werte.SCHLEUDER["schaden_fabrik"])   # fällt für die Runde aus, wird nicht zerstört


func _einschlag_einheit(kennung: int, gezielt: Vector2 = Vector2.INF) -> void:
	if not is_instance_id_valid(kennung):
		return
	var e := instance_from_id(kennung) as Einheit
	if e is Kommandant and brakk_modus:
		# Brakk-Mode – der Stein fliegt auf einen Punkt; wer rechtzeitig wegspringt (Shift), wird nicht getroffen
		Ton.am_ort(self, "hit-thud", gezielt)
		effekte.flaeche(gezielt, Werte.ZELLE * 0.7, Color("c9a26b"))
		if not _prallt_ab(gezielt) and e.position.distance_to(gezielt) <= Werte.ZELLE * 0.7:
			e.nimm_schaden(Werte.SCHLEUDER["schaden_einheit"])
		return
	if e != null and _prallt_ab(e.position):
		return
	if e != null and einheiten.has(e) and e.in_stellung():
		e.nimm_fernschaden(Werte.SCHLEUDER["schaden_einheit"])   # Ruine deckt


## Mausposition in Weltkoordinaten – in der HD-2D-Ansicht über die 3D-Kamera ermittelt.
## nur_boden: Mauerkronen nicht beachten (beim Wall-Ziehen, sonst "hängt" die Maus auf der gerade gebauten Wand).
func maus_welt(nur_boden: bool = false) -> Vector2:
	if hd != null:
		return hd.maus_welt(nur_boden)
	return get_global_mouse_position()


## Weltpunkt -> Bildschirmpunkt (für Menüs und Hinweise an Feldern; in HD-2D über die 3D-Kamera).
func welt_zu_bild(p: Vector2) -> Vector2:
	if hd != null:
		return hd.welt_zu_bild(p)
	return get_global_transform_with_canvas() * p


## Bildpunkt am Bild einer Figur (Mündung, Laserkristall) für Schuss-Effekte – in HD-2D in der
## Deckschicht dort, wo er im 3D-Bild erscheint (HdAnsicht.deck_punkt), sonst fuss + versatz. Nur fürs Bild, die
## Spiellogik rechnet weiter vom Fußpunkt.
func bild_punkt(fuss: Vector2, versatz: Vector2) -> Vector2:
	if hd != null and hd.ego == null:
		return hd.deck_punkt(fuss, versatz)
	return fuss + versatz


func schuss(von: Vector2, nach: Vector2, farbe: Color, kenn: String = "") -> void:
	if Werte.grafik_neu:
		effekte.neu_schuss(von, nach, farbe, kenn)   # kenn = Stufe-2-Wahl des Schützen (Kennfarbe)
	else:
		effekte.linie(von, nach, farbe)


## Neue Grafik: für jeden Turm ein TurmBild zwischen den Figuren (so verdeckt er Figuren dahinter richtig).
func _turmbilder_abgleichen() -> void:
	for z: Vector2i in turmbilder.keys():
		if karte.ausbau.get(z, Karte.FREI) != Karte.TURM or karte.inhalt(z) != Karte.WALL:
			(turmbilder[z] as Node).queue_free()
			turmbilder.erase(z)
	for z: Vector2i in karte.ausbau:
		if karte.ausbau[z] == Karte.TURM and karte.inhalt(z) == Karte.WALL and not turmbilder.has(z):
			var t := TurmBild.new()
			t.karte = karte
			t.zelle = z
			t.tf = turmfeuer   # PliPlop
			t.position = karte.mitte(z) + Vector2(0, 24)
			figuren.add_child(t)
			turmbilder[z] = t
	_elitekronen_abgleichen()
	_mg_bilder_abgleichen()
	for z: Vector2i in karte.feld:
		if karte.feld[z] == Karte.BATTERIE:
			karte.batterie_stufe_neu[z] = batterie_bild(z)   # Bildname je Pfad und Stufe
			karte.batterie_c[karte.paar.get(z, z)] = batterie_im(z, "bodenpersonal")   # Pilotenfabrik zeigt das Bodenpersonal
	if phase != Phase.KAMPF:   # außerhalb der Welle parkt die Spähdrohne über ihrer Pilotenfabrik, Furchen sind weg
		var parken: Array = []
		for z: Vector2i in karte.feld:
			if karte.feld[z] == Karte.BATTERIE and batterie_im(z, "bodenpersonal") >= 2:
				parken.append([karte.mitte(karte.paar.get(z, z)) + Vector2(0, -6), z.x * 1.7 + z.y])
		effekte.bat_drohnen = parken
		turmfeuer.bat_drohne.clear()
		turmfeuer.bat_furchen.clear()
		effekte.bat_furchen = []


## MG-Stellung (Sonde 7) – Lauf mit Munitionsgurt auf jeder Stellung (2D und HD-2D).
var _mg_bilder := {}   # Stellungs-Zelle -> Node2D

func _mg_besetzt_zeigen() -> void:
	for z: Vector2i in _mg_bilder:
		var p := (_mg_bilder[z] as Node).get_node_or_null("Besetzt") as Sprite2D
		if p != null:
			var e: Variant = karte.posten.get(z)
			p.texture = Platzhalter.punkte(1 if e != null and is_instance_valid(e) and (e as Einheit).in_stellung() else 0, 1)


func _mg_bilder_abgleichen() -> void:
	var an := Werte.mg_stellung()
	for z: Vector2i in _mg_bilder.keys():
		if not an or karte.ausbau.get(z, Karte.FREI) != Karte.STELLUNG:
			(_mg_bilder[z] as Node).queue_free()
			_mg_bilder.erase(z)
	if not an:
		return
	for z: Vector2i in karte.ausbau:
		if karte.ausbau[z] == Karte.STELLUNG and not _mg_bilder.has(z):
			var k := MgBild.new()
			k.position = karte.mitte(z) + Vector2(0, 14)
			figuren.add_child(k)
			k.richte_ein(self, z)
			mg_stellung.richte_bild(k, z)
			_mg_bilder[z] = k


## Elitefabrik (Stufe 4, Sonde 7) – goldene Krone über der Fabrik (2D und HD-2D).
var _elitekronen := {}   # Fabrik-Zelle -> Sprite2D

func _elitekronen_abgleichen() -> void:
	for z: Vector2i in _elitekronen.keys():
		if not fabriken.has(z) or int(fabriken[z].get("stufe", 0)) < 4:
			(_elitekronen[z] as Node).queue_free()
			_elitekronen.erase(z)
	for z: Vector2i in fabriken:
		if int(fabriken[z].get("stufe", 0)) >= 4 and not _elitekronen.has(z):
			var k := Node2D.new()
			k.position = karte.mitte(z) + Vector2(0, 20)
			k.add_child(Platzhalter.kronen_sprite(52.0, 2.0))
			figuren.add_child(k)
			_elitekronen[z] = k


# ------------------------------------------------------------ Schadensliste [Tab]
# Jeder Treffer an einem Gegner wird der Quelle gutgeschrieben, die gerade feuert: eine Fabrik (alle ihre Truppen),
# eine Turmart oder eine Batterie. Gezählt wird nur Schaden, der wirklich Leben nimmt (kein Überschuss beim letzten Treffer).
var schadensquelle := ""
var brakk_quelle := ""   # Brakk-Mode – Unterquelle von Brakks Schaden (pistole, lanze, saeule, ring …), setzt die Ego-Sicht
var brakk_mark_selbst := false   # Zeitlupe mit Zielring – Brakks Markierung gilt auch für seine eigenen Schüsse
var runde_stats: Dictionary = {}    # Quelle -> {"schaden", "kills", "name", "blatt", "zelle", "farbe"}
var gesamt_stats: Dictionary = {}   # dasselbe über die ganze Partie
var runde_stats_welle := 0          # zu welcher Runde runde_stats gehört
var schaden_horcher := Callable()   # nur im Balance-Labor belegt (Beobachter) – bekommt jeden Treffer an Gegnern

## Werte je Turm, Batterie und Generator: Zelle -> {"schaden", "kills", "heilung", "gerettet", "instand", "abgefangen", "abgewehrt", "gebremst"}
var objekt_stats: Dictionary = {}
var schadensobjekt := Karte.KEINE   # welcher Turm gerade Schaden austeilt

## Takt-Faktor eines Turms (Überladen des Irrtürmers im Brakk-Mode); sonst 1.
func turm_takt(z: Vector2i) -> float:
	var verbund: float = stufenwerk.takt(z) if Werte.stufen_aktiv() else 1.0   # Feuerleitung
	verbund *= elitewellen.turm_takt(z)   # Schall-Granate, EMP
	verbund *= held_aura.turm_takt(z)   # Überladung des Helden Irrtürmer
	verbund *= truppenturm.takt(z)   # Leitwerk des Truppenturms
	verbund *= turm_formen.turm_takt(z)   # Wiederaufbereiter mit Instandsetzung
	if turm_ueberladen.is_empty() or not turm_ueberladen.has(z):
		return verbund
	var e: Array = turm_ueberladen[z]
	if Time.get_ticks_msec() >= int(e[0]):
		turm_ueberladen.erase(z)
		return verbund
	return float(e[1]) * verbund

func objekt_zaehle(z: Vector2i, art: String, menge: float) -> void:
	if z == Karte.KEINE or menge <= 0.0:
		return
	if not objekt_stats.has(z):
		objekt_stats[z] = {}
	objekt_stats[z][art] = float(objekt_stats[z].get(art, 0.0)) + menge


## Kuppel eines Generators hat Schaden an einer Truppe abgefangen.
func kuppel_abgefangen(punkt: Vector2, menge: float) -> void:
	for k: Array in karte.kuppeln:
		if punkt.distance_to(k[0]) <= float(k[1]):
			objekt_zaehle(k[2], "abgefangen", menge)
			Ton.am_ort(self, "schild_treffer", punkt)
			if Werte.grafik_neu:
				karte.waben.treffer(karte.kuppeln, punkt + Vector2(0, -20), karte._zeit)   # Wabe über der Truppe flackert
			return


func zaehle_schaden(menge: float, getoetet: bool) -> void:
	if schadensquelle == "" or menge <= 0.0:
		return
	if schadensquelle == "fabrik:-1,-1" and kommandant != null and kommandant.fortschritt != null:
		kommandant.fortschritt.zaehle_quelle(brakk_quelle, menge, getoetet, welle)
	if getoetet:
		_profil_kill(schadensquelle)
		if schuetze is Einheit and is_instance_valid(schuetze) and schadensquelle.begins_with("fabrik:") \
				and (schuetze as Einheit).in_stellung() and karte.ist_wachposten((schuetze as Einheit).posten_zelle):
			erfolg("einsamer_posten")
	if schadensquelle.begins_with("turm:") and schadensobjekt != Karte.KEINE:
		objekt_zaehle(schadensobjekt, "schaden", menge)
		if getoetet:
			objekt_zaehle(schadensobjekt, "kills", 1.0)
	for tabelle: Dictionary in [runde_stats, gesamt_stats]:
		if not tabelle.has(schadensquelle):
			tabelle[schadensquelle] = {"schaden": 0.0, "kills": 0}
		var e: Dictionary = tabelle[schadensquelle]
		e["schaden"] = float(e["schaden"]) + menge
		if getoetet:
			e["kills"] = int(e["kills"]) + 1
		e.merge(_quelle_info(schadensquelle), true)


## Name und Bild einer Schadensquelle (für die Liste). Eine Fabrik zeigt ihre Truppe, Stufe und Fähigkeit.
func _quelle_info(quelle: String) -> Dictionary:
	var teile := quelle.split(":")
	match teile[0]:
		"fabrik":
			var xy := teile[1].split(",")
			var z := Vector2i(int(xy[0]), int(xy[1]))
			if z == Karte.KEINE:
				var kd := Werte.grafik_daten(Werte.KOMMANDANT)
				return {"name": tr(str(kd["name"])), "blatt": kd["blatt"], "zelle": kd["zelle"]}
			if karte.turm_art.get(z, "") == "truppen":   # Werkschutz eines Truppenturms
				var tg: Dictionary = Werte.EINHEITEN["technogunner"]
				return {"name": tr("Werkschutz (Truppenturm)"), "blatt": tg["blatt"], "zelle": tg["zelle"]}
			if not fabriken.has(z):
				return {}
			var f: Dictionary = fabriken[z]
			var d: Dictionary = Werte.EINHEITEN[f["typ"]]
			var name: String = tr(str(d["name"]))
			var stufe := int(f.get("stufe", 0))
			if stufe > 0:
				name += tr(" · Stufe %d") % stufe
			var fae := str(f.get("faehigkeit", ""))
			if fae != "" and not Werte.stufe_3_eintrag(str(f["typ"]), fae).is_empty():
				name += " · " + tr(str(Werte.stufe_3_eintrag(str(f["typ"]), fae)["name"]))
			return {"name": name, "blatt": d["blatt"], "zelle": d["zelle"]}
		"figur":   # Figur Sonde 7 / Irrtürmer
			var fd: Dictionary = Werte.FIGUREN.get(teile[1], Werte.KOMMANDANT)
			return {"name": tr(str(fd["name"])), "blatt": fd["blatt"], "zelle": fd["zelle"]}
		"turm":
			var art: Dictionary = Werte.TURMARTEN.get(teile[1], Werte.TURMARTEN["geschuetz"])
			return {"name": tr(str(art["name"])) + tr(" (alle)"), "farbe": art["farbe"]}
		"batterie":
			var bd := Werte.grafik_daten(Werte.BATTERIE)
			return {"name": tr("Batterie"), "blatt": bd["blatt"], "zelle": bd["zelle"]}
	return {"name": quelle}


func gegner_besiegt(g: Gegner) -> void:
	Ton.am_ort(self, "death-myr", g.position)
	if g.boss:
		elitewellen.boss_gefallen(g)   # Special des Akts erlischt
	elitewellen.gefallen(g)   # für den Chefarzt
	namhaft.besiegt()   # Phantomschütze – nach einem Kill getarnt
	if not g.klon and brakk_modus:
		# Brakk-Mode – dreimal so viele Gegner, aber dieselbe Wirtschaft: je Gegner ein Drittel der Prämie
		# (Bruchteile werden gesammelt, damit auch 2er-Prämien zählen)
		_brakk_praemie += float(einkommen(Werte.praemie(int(g.daten["praemie"])))) / BRAKK_GEGNER_MAL * (Werte.BRAKK_ELITE_PRAEMIE if g.elite else 1.0)   # Elite; 19.11.: Prämie je Anführer
		var ganz := floori(_brakk_praemie)
		budget += ganz
		_brakk_praemie -= float(ganz)
	elif not g.klon:
		var praemie := einkommen(Werte.praemie(int(g.daten["praemie"])))
		if g.elite:
			praemie = roundi(float(praemie) * Werte.ELITE_PRAEMIE_MAL)   # Myriaden-Elite
		if paul != null:
			paul.gegner_besiegt(g, praemie)   # Kleingeld
		praemie = held_aura.beute(g, praemie)   # Aura des Helden Paul
		held_aura.trinkgeld(g)
		held_aura.kill()
		_praemie_gutschreiben(praemie, g.position)   # „Doppeltes Geld“, Werte-Mod; 19.11.: Prämien-Faktor je Anführer; 29.11.: B2 sammelt
	turm_stufe4.gegner_tot(g)   # Kryo-Kern
	gegner_entfernt(g)


## Gegner ohne Prämie aus dem Spiel nehmen (gesprengt, leerer Belagerungsturm).
func gegner_entfernt(g: Gegner) -> void:
	g.trupp.erase(g)
	gegner.erase(g)
	g.queue_free()


## Kommandant Brakk aufs Feld stellen (auch beim Laden eines Phantom-Stands und im Replay).
func _setze_kommandant(z: Vector2i) -> void:
	kommandant = Kommandant.new()
	figuren.add_child(kommandant)
	kommandant.einrichten_kommandant(self, karte, z, "brakk" if brakk_modus else Werte.figur())   # Figur des Anführers (Brakk-Mode: wie bisher)
	einheiten.append(kommandant)


## WASD steuert Brakk, solange er angeklickt ist und kein Menü oder Fenster die Tastatur braucht (16.11.: sonst handelt er selbst).
func kommandant_steuerbar() -> bool:
	return brakk_modus and kommandant_gewaehlt() and _tastatur_frei() and ego == null


## Brakk-Mode – eigener Modus aus dem Startmenü. Normales Spiel auf PaulLand, für diese Partie in HD-2D
## (die gespeicherte Grafikwahl bleibt), Brakk steht gratis ab Runde 1 vor der Basis, die Ego-Sicht startet gleich.
## Keine Phantome, keine Rangliste. Zwischenstand seit 19.11. (Brakks Fortschritt dabei).
## Order 24 – Brakk allein gegen die Technoclan-Verteidigung. Ego-Sicht wie im Brakk-Mode, aber
## ohne Wellen: Order24 baut die Karte, startet nach der Landung und entscheidet über Sieg und Niederlage.
func _order24_gewaehlt() -> void:
	brakk_modus = true
	_tempo_faktor = Werte.BRAKK_TEMPO
	Engine.time_scale = Werte.SPIELTEMPO * _tempo_faktor
	Werte.setze_grafik("hd")   # nicht gespeichert
	Werte.setze_anfuehrer("brakk")   # Befehl 24 gilt nur Brakk
	_setze_anfuehrer(Werte.anfuehrer)
	order24 = Order24.new()
	add_child(order24)
	var vorher := budget
	order24.einrichten(self)
	budget = vorher   # der Aufbau der Karte kostet nichts
	partie_start.zeige_einfuehrung()
	_menue_weg()
	var z := order24.brakk_start()
	_setze_kommandant(z)
	for i in 3:
		await get_tree().process_frame
	if ego == null and hd != null and kommandant != null:
		_ego_umschalten()


## Classic gewonnen, „Weiterspielen …?“ – die Partie geht als Befehl 24 weiter: Die eigene Verteidigung
## (Wälle, Türme, Fabriken, Stellungen, Truppen) bleibt stehen und wird zum Gegner, Brakk steht am eigenen HQ, und
## Sonde 7 hintergeht ihn (Verrat-Sequenz mit Schockimpuls: Erfahrung und Ringe weg). Die Myriaden sind fort, ihr HQ
## steht als Zuflucht wieder (Platzhalter: neu aufgestellt).
func befehl24_weiterspielen() -> void:
	if order24 != null or ego == null:
		return
	ego.sieg_aufheben()
	for g in gegner.duplicate():
		if is_instance_valid(g):
			g.queue_free()
	gegner.clear()
	_schlange.clear()
	_pausen.clear()
	_wurf_schlange.clear()
	_wurf_aktiv.clear()
	for b in zonenbauten.duplicate():
		if is_instance_valid(b):
			b.queue_free()
	zonenbauten.clear()
	hq = _neuer_zonenbau("hq", Werte.START_ZELLE)
	endkampf = false
	welle = 1
	phase = Phase.BAU
	werkzeug = Karte.FREI
	_tempo_faktor = Werte.BRAKK_TEMPO
	Engine.time_scale = Werte.SPIELTEMPO * _tempo_faktor
	for i in karte.cp_feind.size():
		karte.cp_feind[i] = false
	Werte.KARTE_REGELN["bauten"] = {"batterie": false, "fabrik": false, "generator": false, "panzer": false, "stellung": false, "tor": false, "turm": false, "wall": false}
	Werte.KARTE_REGELN["brakk_stufe"] = 4
	# Truppen zurück an ihre Fabriken (sie standen im Gegenangriff in der Zone)
	for e in einheiten:
		if not is_instance_valid(e) or e is Kommandant:
			continue
		if e.posten_zelle != Karte.KEINE and karte.posten.get(e.posten_zelle) == e:
			karte.posten.erase(e.posten_zelle)
		e.posten_zelle = Karte.KEINE
		if fabriken.has(e.fabrik_zelle):
			e.position = karte.mitte(e.fabrik_zelle)
		e.zustand = Einheit.Zustand.BODEN
		e._punkte.clear()
	order24 = Order24.new()
	order24.weiter = true
	add_child(order24)
	order24.einrichten(self)
	budget = 300   # wie das Startgold von Befehl 24 – nicht gleich Ringe kaufen
	if kommandant != null:
		kommandant.position = karte.mitte(order24.brakk_start())
		kommandant.anker = kommandant.position
		kommandant.leben = kommandant.max_leben
	print("BEFEHL24 Weiterspielen nach dem Classic-Sieg")


## Ziele für Brakks Waffen in der Ego-Sicht – in Order 24 die Technoclan-Stellvertreter.
## 12.12.: nur gültige – eine freigegebene Figur in der Liste ließ typisierte Schleifen (for g: Gegner in …) abbrechen.
func ego_gegner() -> Array:
	var liste: Array = order24.ego_ziele() if order24 != null else gegner
	return liste.filter(func(x: Variant) -> bool: return is_instance_valid(x))


func _brakk_modus_gewaehlt() -> void:
	brakk_modus = true
	# festes Tempo – Brakk selbst läuft in Echtzeit, ein wählbares Tempo würde ihn mal stark, mal schwach machen
	_tempo_faktor = Werte.BRAKK_TEMPO
	Engine.time_scale = Werte.SPIELTEMPO * _tempo_faktor
	Werte.setze_grafik("hd")   # nicht gespeichert
	Werte.setze_anfuehrer(Werte.anfuehrer if Werte.ego_hat(Werte.anfuehrer) else "brakk")   # der Brakk-Mode ist Brakk; 20.11.: oder ein anderer Anführer mit Ego-Kit (Auswahl im Startmenü)
	_normales_spiel()
	_menue_weg()
	var z := _feld_vor_basis()
	if z != Karte.KEINE:
		_setze_kommandant(z)
		_notiere({"a": "bau", "typ": "kommandant", "x": z.x, "y": z.y})
	# die HD-Ansicht entsteht erst im nächsten Bild (_process) – dann in die Ego-Sicht
	for i in 3:
		await get_tree().process_frame
	if ego == null and hd != null and kommandant != null:
		_ego_umschalten()
	BrakkTutorial.anbieten(self)   # beim ersten Brakk-Mode das Tutorial anbieten


## Freies Feld möglichst nah vor der Basis (Richtung Gegner), für Brakk im Brakk-Mode.
func _feld_vor_basis() -> Vector2i:
	var bestes := Karte.KEINE
	var beste_d := INF
	for y in Werte.ZEILEN:
		for x in range(Werte.ZONE_SPALTEN, Werte.SPALTEN):
			var z := Vector2i(x, y)
			if not karte.ist_bebaubar(z):
				continue
			var d := Vector2(z - (karte.basis + Vector2i(-2, 0))).length()
			if d < beste_d:
				beste_d = d
				bestes = z
	return bestes


## [G] Ego-Sicht mit Brakk an/aus (18.11., Prototyp): nur im Brakk-Mode (Paul 18.11.), in HD-2D und wenn Brakk steht.
func _ego_umschalten() -> void:
	if ego != null and brakk_modus:
		return   # Der Brakk-Mode gibt es nur in der Ego-Sicht – kein Umschalten
	if ego != null:
		ego.beenden()
		return
	if not brakk_modus:
		melde(tr("Die Ego-Sicht gibt es im Brakk-Modus (Startmenü)."), 4.0)
		return
	if hd == null:
		melde(tr("Die Ego-Sicht gibt es nur in der Grafik HD-2D."), 4.0)
		return
	if kommandant == null or kommandant.gefallen:
		melde(tr("Stelle zuerst Brakk aufs Feld [8]."), 4.0)
		return
	if phantom_modus == "angriff":
		return
	ego = EgoModus.new()
	add_child(ego)
	ego.starten(self)


func kommandant_gewaehlt() -> bool:
	return kommandant != null and _auswahl == kommandant


func _tastatur_frei() -> bool:
	return _menue == null and phase != Phase.ENDE and not (_lexikon != null and _lexikon.visible) and not (_laufband != null and _laufband.visible)


## WASD schwenkt die Kamera (im Brakk-Modus nur, solange Brakk nicht angeklickt ist).
func wasd_kamera() -> bool:
	return not (brakk_modus and kommandant_gewaehlt()) and _tastatur_frei()


## Kamera zu einem Ort der Karte ([C] zweimal: zum Helden).
func zeige_ort(p: Vector2) -> void:
	if hd != null:
		hd.zeige_ort(p)
	elif get_viewport().get_camera_2d() is Kamera2D:
		(get_viewport().get_camera_2d() as Kamera2D).zeige_ort(p)


func _kommandant_meldung(text: String) -> void:
	if text != "":
		melde(text, 4.0)


## Zusatz für Brakks Hinweistexte, solange die Klonmaschine noch lädt (" (R · in 2 Runden)").
func _klon_zusatz() -> String:
	var rest: String = kommandant.klon_anzeige() if kommandant != null else ""
	return "" if rest == "" else " (%s)" % rest


## [R]: Klonmaschine auf ein freies Feld setzen (hält bis zum Rundenende; Abklingzeit siehe kommandant.klon_rest).
func stelle_klonmaschine(z: Vector2i) -> String:
	if kommandant != null and kommandant.kit != null and not kommandant.kit is FigurBrakk:
		return kommandant.taste_r(karte.mitte(z))   # die Figuren haben keine Klonmaschine (Handy-Knopf R)
	if kommandant == null or kommandant.gefallen:
		return ""
	if kommandant.klon_genutzt:
		if brakk_modus:
			return tr("Die Klonmaschine gibt es nur einmal pro Runde.")
		if kommandant.klon_rest == 1:
			return tr("Die Klonmaschine lädt noch: bereit in 1 Runde.")
		return tr("Die Klonmaschine lädt noch: bereit in %d Runden.") % kommandant.klon_rest
	if not karte.ist_begehbar(z) or z.x < Werte.ZONE_SPALTEN or not karte.in_karte(z):
		return tr("Die Klonmaschine braucht ein freies Feld.")
	kommandant.klon_genutzt = true
	klonmaschine = Klonmaschine.new()
	klonmaschine.spiel = self
	klonmaschine.karte = karte
	klonmaschine.zelle = z
	klonmaschine.position = karte.mitte(z)
	figuren.add_child(klonmaschine)
	_notiere({"a": "klon", "x": z.x, "y": z.y})
	if order24 != null:
		order24.brakk_gewohnheit("klon")   # Angewohnheiten zählen
	return tr("Klonmaschine steht: Wer hindurchgeht, wird einmal geklont – deine Truppen, aber auch Gegner.")


## Klone aus der Klonmaschine: mit dem aktuellen Leben des Originals.
func klone_gegner(g: Gegner) -> void:
	erfolg("doppelgaenger")
	var c := _neuer_gegner(g.typ, karte.zelle_bei(g.position), g._ziel)
	c.position = g.position + Vector2(Zufall.von_bis(-8, 8), Zufall.von_bis(-6, 6))
	c.leben = g.leben
	c.klon = true
	c.trupp = g.trupp
	g.trupp.append(c)
	c.plane_neu()


func klone_einheit(e: Einheit) -> void:
	if not fabriken.has(e.fabrik_zelle):
		return
	var f: Dictionary = fabriken[e.fabrik_zelle]
	var c := Einheit.new()
	figuren.add_child(c)
	c.start(self, karte, f["typ"], e.fabrik_zelle, int(f.get("stufe", 0)), str(f.get("faehigkeit", "")), str(f.get("wahl2", "")))
	c.position = e.position + Vector2(Zufall.von_bis(-8, 8), Zufall.von_bis(-6, 6))
	c.leben = minf(e.leben, c.max_leben)
	c.klon = true
	c._schutz_rest = 0.0   # Klone bekommen keinen Spawnschutz
	einheiten.append(c)
	if not brakk_modus:
		# Der Klon zählt zum Truppenlimit seiner Fabrik – erst wenn darunter ein Platz frei wird,
		# baut sie Ersatz. einheit_gefallen nimmt ihn wieder aus der Liste.
		(f["einheiten"] as Array).append(c)
	if is_instance_valid(e.folge):
		c.folge_kommandant(e.folge)
		(e.folge as Kommandant).gesammelt.append(c)


## Schwarmgeist gefallen: er zerfällt in Myr-Drohnen, die als eigener Trupp am Boden weiterkämpfen.
func zerfall(g: Gegner) -> void:
	if elitewellen.zerfall(g):
		return   # Drohnenwurf bzw. Tod der Schwarmmutter
	var rudel: Array = []
	var zelle := karte.zelle_bei(g.position)
	if not karte.ist_begehbar(zelle):
		return
	for i in int(g.daten.get("zerfall", 3)):
		var d := _neuer_gegner("enterer", zelle, g._ziel)
		d._auf_wall = false   # Myr-Drohnen aus dem Schwarmgeist kämpfen am Boden
		d._wall_zelle = Karte.KEINE
		d.position = g.position + Vector2(Zufall.von_bis(-14, 14), Zufall.von_bis(-10, 10))
		if karte.zelle_bei(d.position) != zelle:
			d.position = g.position   # nicht in eine Mauer daneben streuen
		d._letzte_frei = zelle
		d.trupp = rudel
		rudel.append(d)
		d.plane_neu()
	effekte.flaeche(g.position, Werte.ZELLE * 0.9, Color("ff7ad9"))


func _neuer_gegner(typ: String, zelle: Vector2i, erstes_ziel: int) -> Gegner:
	var g := Gegner.new()
	figuren.add_child(g)
	g.start(self, karte, typ, _welle["leben_faktor"], zelle, erstes_ziel)
	gegner.append(g)
	if paul != null:
		paul.gegner_neu(g)   # Risiko erfüllter Wahnsinn-Akten
	if brakk_modus and _trupp_nr == _elite_nr and not _schlange.is_empty():
		g.mache_elite()
		if _trupp.is_empty():
			# Elite-Trupp mit Ansage (20.11.: nur in Werte.BRAKK_ELITE_RUNDEN)
			_einblendung.banner(tr("ELITE-TRUPP"), tr("Ein verstärkter Trupp greift an – mehr Leben, mehr Schaden, Treffer streifen."), Color("ff8a3a"), Werte.ELITE_BANNER_SEK)
			Ton.spiele(self, "elite_ankuendigung", 0.0, 0.0, "boss_auftritt")   # eigener Klang, Ansage mit Vorlauf
	# Myriaden-Elite im normalen Spiel – Aussehen wie im Brakk-Modus classic, dazu eine Fähigkeit
	if not brakk_modus and not _eliten.is_empty() and str(_eliten[0]) == typ and not _elite_gesetzt:
		_elite_gesetzt = true
		g.mache_elite()
		g.faehigkeit = str(Werte.ELITE_FAEHIGKEIT.get(typ, ""))
		var name := tr(str(Werte.ELITE_NAMEN.get(g.faehigkeit, "Elite")))
		if eliteansage.angesagt == welle:
			melde(tr("%s rückt aus") % name, 2.0, "ereignis")   # schon in der Bauphase angesagt (EliteAnsage)
		else:   # ohne Ansage in der Bauphase (zu früh gestartet, Phantom-Verteidigung): jetzt
			_einblendung.banner(tr("ELITE: %s") % name.to_upper(), EliteAnsage.kurz_von(typ), Color("ff8a3a"), Werte.ELITE_BANNER_SEK)
			Ton.spiele(self, "elite_ankuendigung", 0.0, 0.0, "boss_auftritt")   # eigener Klang, Ansage mit Vorlauf
	if phantom_modus != "" and not _eliten.is_empty() and str(_eliten[0]) == "boss:" + typ and not _elite_gesetzt:
		_elite_gesetzt = true
		elitewellen.phantom_boss(g)   # Boss-Karte des Angreifers
	if typ == "fahne":
		Ton.am_ort(self, "fahne_signal", g.position)
	if typ == "sprenger":
		melde(tr("Sprenger unterwegs! Sein Ziel blinkt orange."), 4.0)
	elitewellen.bei_spawn(g)   # Special des Akts
	return g


## Ein Trupp läuft zusätzlich (alle Begleitlisten der Wellenschlange mit Standardwerten).
func trupp_anhaengen(typen: Array) -> void:
	_schlange.append(typen)
	_pausen.append(0.0)
	_ausgaenge.append("")
	_locker.append(false)
	_dicht.append(false)
	_eliten.append("")


## Ein Belagerungsturm hat angedockt: Sieht der Plan dafür einen Wurf vor, fliegt er sofort – weit weg vom Turm (Zange).
func belagerung_dockt(g: Gegner) -> void:
	wurf_schleuder.loese_aus("dock", {"meiden": g.position})


## Ein Belagerungsturm hat eine Myr-Drohne abgesetzt. Bei der zweiten fliegt – falls geplant – ein Wurf auf die Verteidiger am Turm.
func turmtruppe_abgesetzt(turm: Gegner) -> void:
	_abgesetzt[turm] = int(_abgesetzt.get(turm, 0)) + 1
	if _abgesetzt[turm] == 2:
		wurf_schleuder.loese_aus("drohnen", {"nahe": turm.position})


## Eine Stein-Schleuder zieht auf einen anderen freien Platz in der Zone um.
## `sofort` = zwischen den Runden (steht gleich dort), sonst fährt sie während der Runde hin.
func schleuder_umzug(b: Zonenbau, sofort: bool) -> void:
	var frei: Array[Vector2i] = []
	for z in Werte.SCHLEUDER_PLAETZE:
		var besetzt := false
		for anderer in zonenbauten:
			if anderer.zelle == z:
				besetzt = true
		if not besetzt:
			frei.append(z)
	if not frei.is_empty():
		b.versetze(frei[Zufall.ganz(frei.size())], sofort)


## Wallstücke, die schon ein anderer Sprenger anpeilt: jeder nimmt sich ein eigenes vor.
func sprenger_stuecke(ausser: Gegner) -> Array:
	var stuecke: Array = []
	for g in gegner:
		if g != ausser and g.rolle == "sprenger" and g.sprengt() != Karte.KEINE and karte.inhalt(g.sprengt()) == Karte.WALL:
			stuecke.append(karte.stueck_nr(g.sprengt()))
	return stuecke


## Ein Sprenger hat seinen Erdwall erreicht.
func sprengung(g: Gegner, wall: Vector2i, ueberlebt := false) -> void:   # `ueberlebt` – Pionier
	var mitte := karte.mitte(wall)
	if Werte.grafik_neu:
		effekte.fx("spreng", mitte + Vector2(0, 20), 0.5)
		Ton.spiele(self, "hit-boom")
	for i in 8:
		effekte.linie(mitte, mitte + Vector2.RIGHT.rotated(TAU * i / 8.0) * 44.0, Color("ffb347"))
	# Die Sprengung geht in die Tiefe: auch die Erdwälle direkt dahinter fallen (höchstens SPRENGER_TIEFE, ein Turm hält stand).
	if karte.panzer.has(wall) and g.faehigkeit == "bohrer":
		karte.panzer.erase(wall)   # Elite „Bohrer“ – der Panzer hält ihn nicht auf, die Sprengung geht weiter
		effekte.flaeche(mitte, 30.0, Color("ffb347"))
		melde(tr("Der Bohrer hat die Panzerung durchschlagen!"), 3.0)
	if karte.panzer.has(wall):
		# Gepanzert: Die Sprengung reißt nur die Panzerung weg, der Erdwall bleibt stehen.
		if not ueberlebt:
			gegner_entfernt(g)
		karte.panzer.erase(wall)
		erfolg("doppelt_haelt")
		brakk_ereignis("panzer_haelt", {"x": wall.x, "y": wall.y})
		karte.queue_redraw()
		effekte.flaeche(mitte, 30.0, Color("d8dee9"))
		melde(tr("Die Panzerung hat einen Sprenger abgefangen – der Erdwall steht noch."), 3.0)
		return
	var reihe := karte.sprengt_reihe(wall, karte.zelle_bei(g.position))
	if not ueberlebt:
		gegner_entfernt(g)
	wurf_schleuder.loese_aus("bresche", {"nahe": mitte})   # Sprenger-Akt V3 – der Wurf landet in der Bresche
	if OS.get_environment("TD_WURF_LOG") != "":
		print("SPRENG R%d t=%.1f  von %s auf %s (%s) + %s" % [welle, _kampf_sek, karte.zelle_bei(g.position), wall, karte.ausbau.get(wall, 0), reihe])
	karte.schade(wall, 100000.0)
	brakk_ereignis("sprengung", {"x": wall.x, "y": wall.y, "tiefe": reihe.size() + 1})
	for hinter: Vector2i in reihe:
		var m2 := karte.mitte(hinter)
		for i in 8:
			effekte.linie(m2, m2 + Vector2.RIGHT.rotated(TAU * i / 8.0) * 44.0, Color("ffb347"))
		karte.schade(hinter, 100000.0)
	if reihe.is_empty():
		melde(tr("Ein Sprenger hat einen Erdwall gesprengt!"), 3.0)
	else:
		melde(tr("Ein Sprenger hat %d Erdwälle hintereinander gesprengt!") % (reihe.size() + 1), 3.0)


## Ein Belagerungsturm setzt eine Myr-Drohne auf den Wall.
func setze_enterer_ab(wall: Vector2i, leben_faktor: float, erstes_ziel: int) -> Gegner:
	var g := Gegner.new()
	figuren.add_child(g)
	g.start(self, karte, "enterer", leben_faktor, wall, erstes_ziel)
	gegner.append(g)
	return g


## Wohin wirft ein Rauchwerfer? Auf die Stellungstruppe in Wurfweite, um die herum die meisten anderen stehen.
func rauchziel(von: Vector2, weite: float) -> Variant:
	var bestes: Variant = null
	var meiste := 0
	var radius := Werte.RAUCH_RADIUS * Werte.ZELLE
	# Läuft ein Sprenger auf einen Wall zu, nebelt der Rauchwerfer zuerst die Stellungen an dieser Sprengstelle ein.
	for g in gegner:
		if g.rolle != "sprenger" or g.sprengt() == Karte.KEINE:
			continue
		var stelle := karte.mitte(g.sprengt())
		var naechste := INF
		for e in einheiten:
			if not e.in_stellung() or von.distance_to(e.position) > weite or effekte.im_rauch(e.position) or karte.in_kuppel(e.position):
				continue
			var d := e.position.distance_to(stelle)
			if d <= 4.0 * Werte.ZELLE and d < naechste:
				naechste = d
				bestes = e.position
		if bestes != null:
			return bestes
	for e in einheiten:
		if not e.in_stellung() or von.distance_to(e.position) > weite or effekte.im_rauch(e.position) or karte.in_kuppel(e.position):
			continue
		var n := 0
		for f in einheiten:
			if f.in_stellung() and e.position.distance_to(f.position) <= radius:
				n += 1
		if n > meiste:
			meiste = n
			bestes = e.position
	if bestes == null:
		bestes = haufen_ziel(von, weite, true)   # keine Stellungen: dann den dichtesten Haufen am Boden einnebeln
	return bestes


func lege_rauch(von: Vector2, punkt: Vector2) -> void:
	if OS.get_environment("TD_WURF_LOG") != "":
		print("RAUCH R%d auf %s" % [welle, karte.zelle_bei(punkt)])
	effekte.wurf(von + Vector2(0, -20), punkt, 0.8, effekte.rauch.bind(punkt, Werte.RAUCH_RADIUS * Werte.ZELLE, Werte.RAUCH_SEK), "granate")


func im_rauch(punkt: Vector2) -> bool:
	return effekte.im_rauch(punkt)


## Ziel eines Lasers: die nächste Bodentruppe in Reichweite mit freier Sicht (Wälle geben Deckung).
func laserziel(von: Vector2, weite: float) -> Einheit:
	var bester: Einheit = null
	var beste := weite * weite
	for e in einheiten:
		if not e.am_boden() or not karte.ist_frei(karte.zelle_bei(e.position)):
			continue
		var d := von.distance_squared_to(e.position)
		if d <= beste and karte.sicht_frei(von, e.position):
			beste = d
			bester = e
	return bester


func gegner_am_ziel(g: Gegner) -> void:
	if order24 != null and order24.gegner_am_ziel(g):
		return   # Befehl 24 – Myriaden des Überläufers greifen das Technoclan-HQ an
	if OS.get_environment("TD_WURF_LOG") != "":
		print("DURCH R%d t=%.1f  %s%s  Checkpoints beim Gegner: %s" % [welle, _kampf_sek, g.typ, " (geworfen)" if g.geworfen else "", karte.cp_feind])
	g.trupp.erase(g)
	gegner.erase(g)
	g.queue_free()
	_durch_typen[g.typ] = int(_durch_typen.get(g.typ, 0)) + 1   # für die Niederlage-Tafel
	leben -= 1
	Auftraege.zaehle(auftrag, "durch")   # Pauls Aufträge: verlorene Leben nur durch Gegner
	if ego != null and ego.kit != null: ego.kit.leben_verloren(1)
	if g.boss:
		leben = leben + 1 - Werte.PHANTOM_BOSS_LEBEN if phantom_modus != "" else 0   # Elitewellen: Partie verloren; Phantom: 10 Leben statt 1
		elitewellen.boss = null
		melde(tr("Der Boss ist durchgebrochen!"), 6.0)
	if phantom_modus != "" and phase == Phase.KAMPF:
		phantom_partie.merke_lauf()   # Fortsetzen nach geschlossenem Tab zählt die Runde mit diesem Stand
	if paul != null:
		paul.einbruch(g)   # Plünderung; 9.12.: gepfändete Gegner plündern nicht
	if ego != null:
		ego.einbruch(g.position)   # Einbruch in der Ego-Sicht deutlich anzeigen
	else:
		Ton.spiele(self, "alert")   # Leben verloren
	if leben <= 0 and phantom_modus == "angriff":
		leben = 0
		phantom_partie.gefallen()
	elif leben <= 0:
		leben = 0
		_verloren()


## Partie verloren – keine Leben mehr oder (Szenario „Checkpoints halten“) beide Checkpoints beim Gegner.
func _verloren() -> void:
	if phase == Phase.ENDE:
		return
	ausgang = "niederlage"
	loesche_sitzung()
	phase = Phase.ENDE
	if not sandbox:
		loesche_zwischenstand()
	_schliesse_runde("niederlage")
	var rekord := Profil.stat("beste_runde")
	var besiegt := 0
	for n: int in _profil_kills.values():
		besiegt += n
	var vw := _partie_ins_profil(false)
	_szenario_ergebnis(false)
	schlussbild.zeige_niederlage(vw, rekord, besiegt)
	if phantom_modus == "verteidigung":
		_verteidigung_online.call_deferred("", {})


func einheit_gefallen(e: Einheit) -> void:
	if e is Kommandant:
		(e as Kommandant).faellt()
		return
	if order24 != null:
		order24.gefallen(e)   # Befehl 24 – Sprengladung als Drop
	namhaft.gefallen(e)   # Marken im Umkreis, Name der Gefallenen weg
	turm_pfade.gefallen(e)   # Einsatzfunk
	einheiten.erase(e)
	Ton.am_ort(self, "death-tc", e.position)
	if Werte.grafik_neu:
		effekte.fx("v_tod", e.position + Vector2(0, -6), 0.4)
	if e.posten_zelle != Karte.KEINE and karte.posten.get(e.posten_zelle) == e:
		karte.posten.erase(e.posten_zelle)
	if karte.besatzung.has(e.posten_zelle):
		(karte.besatzung[e.posten_zelle] as Array).erase(e)
	if fabriken.has(e.fabrik_zelle):
		(fabriken[e.fabrik_zelle]["einheiten"] as Array).erase(e)
	e.queue_free()


func _bei_ausfall(zelle: Vector2i, typ: int) -> void:
	if endkampf:
		# Letzte Runde: sie hat kein Ende – ausgefallene Gebäude laufen nach kurzer Zeit von selbst wieder an.
		_ausfall_zeit[zelle] = Werte.SPRENGER_FABRIK_SEK
		melde(tr("Eine %s ist ausgefallen – sie läuft in %d Sekunden wieder an.") % [tr("Batterie") if typ == Karte.BATTERIE else tr("Fabrik"), int(Werte.SPRENGER_FABRIK_SEK)], 3.0)
		return
	melde(tr("Eine %s ist ausgefallen – sie arbeitet erst nächste Runde wieder.") % (tr("Batterie") if typ == Karte.BATTERIE else tr("Fabrik")), 4.0)


func _bei_zerstoert(zelle: Vector2i, typ: int) -> void:
	if _fabrikmenue != null and _fabrikmenue.zelle == zelle:
		_schliesse_fabrikmenue()
	if typ == Karte.FABRIK:
		fabriken.erase(zelle)
		melde(tr("Eine Fabrik wurde zerstört!"), 3.0)
	turmfeuer.abkling.erase(zelle)
	if typ == Karte.WALL:
		held_aura.wall_weg(zelle)
		for t: Vector2i in karte.ausbau:
			if karte.ausbau[t] == Karte.TURM and (karte.stuetzen.get(t, []) as Array).size() < karte.turm_noetig(t):
				melde(tr("Ein Turm hat eine Stütze verloren und schweigt, bis der Erdwall wieder steht."), 4.0)
				break
	for e in einheiten:
		if e.posten_zelle == zelle:
			e.posten_verloren()
	for g in gegner:
		g.plane_neu()


# ------------------------------------------------------------------- Bauen

## Startpaket: so viele Erdwälle sind noch gratis; welche Felder gratis gebaut wurden (geben beim Abriss nichts zurück).
var freie_waelle := 0
var _gratis: Dictionary = {}
var freie_stellungen := 0                 # Brakk-Mode – so viele Stellungen sind noch gratis (jede Runde eine)
var _gratis_stellung: Dictionary = {}    # Felder mit einer gratis gebauten Stellung (geben beim Abriss nichts zurück)

func kosten(typ: int) -> int:
	match typ:
		Karte.KOMMANDANT:
			return Werte.PAUL_FIGUR_PREIS if Werte.figur() == "paul" and not brakk_modus else Werte.KOSTEN_KOMMANDANT   # 150
		Karte.WALL:
			return 0 if freie_waelle > 0 else Werte.kosten_wall()   # Preis je Anführer
		Karte.STELLUNG:
			return 0 if freie_stellungen > 0 else Werte.kosten_stellung()   # MG-Stellung (Sonde 7) kostet 50
		Karte.TURM:
			return Werte.KOSTEN_TURM
		Karte.TOR:
			return Werte.KOSTEN_TOR
		Karte.PANZER:
			return Werte.KOSTEN_PANZER
		Karte.SPIEGEL:
			return Werte.KOSTEN_SPIEGEL
		Karte.MAGNET:
			return Werte.KOSTEN_MAGNET
		Karte.GENERATOR:
			return Werte.KOSTEN_GENERATOR
		Karte.BATTERIE:
			return batterie_preis(_batterien())
	if gratis_fabriken > 0:
		return 0   # Gratis-Fabrik aus einem Auftrag
	# Fabriken werden teurer, je mehr schon stehen (Pilotenfabriken gehören zur Batterie und zählen nicht mit)
	return int(roundf(Werte.kosten_fabrik() * pow(1.0 + fabrik_prozent() / 100.0, _normale_fabriken()) / 5.0)) * 5   # Preis je Anführer


## Jede weitere Batterie kostet KOSTEN_BATTERIE_PROZENT mehr (gegen Batterie-Spam), auf 5 gerundet.
static func batterie_preis(schon: int) -> int:
	return int(roundf(Werte.KOSTEN_BATTERIE * pow(1.0 + Werte.KOSTEN_BATTERIE_PROZENT / 100.0, schon) / 5.0)) * 5


## So viele Batterien stehen (gezählt über ihre Pilotenfabriken).
func _batterien() -> int:
	var n := 0
	for z: Vector2i in fabriken:
		if karte.paar.has(z):
			n += 1
	return n


func _normale_fabriken() -> int:
	var n := 0
	for z: Vector2i in fabriken:
		if not karte.paar.has(z):
			n += 1
	return n


## So viele Truppen hält diese Fabrik am Leben.
## Letzte Runde (17.11., Paul): Je Fabrik bezieht eine Truppe eine Stellung (die nächste freie), alle anderen greifen das HQ an.
func endkampf_stellung_frei(e: Einheit) -> bool:
	var z: Vector2i = e.fabrik_zelle
	if not fabriken.has(z):
		return false
	var normal := 1   # eine Truppe je Fabrik bleibt in einer Stellung, der Rest greift an
	var besetzt := 0
	for u in einheiten:
		if u != e and is_instance_valid(u) and u.fabrik_zelle == z and u.posten_zelle != Karte.KEINE:
			besetzt += 1
	return besetzt < normal


## Befehl 24 – eigener Produktionszyklus aus dem Regelpaket (order24.gd), sonst Werte.PRODUKTION_SEK.
func produktion_sek() -> float:
	return order24.produktion_sek() if order24 != null else Werte.PRODUKTION_SEK


func truppen_limit(z: Vector2i) -> int:
	if order24 != null and order24.truppen_limit(z) >= 0:
		return order24.truppen_limit(z)   # Befehl 24 – Stellungen plus Streife, im Schild keine
	var stufe := int(fabriken[z].get("stufe", 0)) if fabriken.has(z) else 0
	if fabriken.has(z) and fabriken[z]["typ"] == "pilot":
		# Pilotenfabrik: immer genug für die Batterie, mit Bodenpersonal (Funker) ein Reservepilot dazu
		return int(Werte.BATTERIE["plaetze"]) + (1 if batterie_im(z, "bodenpersonal") >= 1 else 0)   # Funker (auch als Nebenpfad)
	if Werte.truppen_fest() > 0:
		return Werte.truppen_fest() + (1 if fabriken.has(z) and bool(fabriken[z].get("plus_truppe", false)) else 0)   # Sonde 7 – eine Truppe je Fabrik, Ausbau +1
	var n :=(Werte.MAX_JE_FABRIK_ENDKAMPF if endkampf else Werte.MAX_JE_FABRIK) + sandbox_truppen + int(Werte.mod("fabrik_truppen")) + Werte.truppen_je_fabrik()   # Werte-Mod; 19.11.: je Anführer
	n = maxi(n, 1)
	if stufe >= 1 and not brakk_modus:   # Brakk-Mode – Stufe 1 gibt keine dritte Truppe (dafür +20 % Leben)
		n += Werte.STUFE_1_TRUPPEN
	return n


## Das Feld, auf dem die Pilotenfabrik einer Batterie auf `z` stünde (mit [T] drehbar).
const PAAR_RICHTUNGEN: Array[Vector2i] = [Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT, Vector2i.UP]
var _paar_richtung := 0

func partner_feld(z: Vector2i) -> Vector2i:
	return z + PAAR_RICHTUNGEN[_paar_richtung]


## das zweite Feld der Batterie auf `z` – auf der Seite, die der Pilotenfabrik abgewandt ist; liegt die
## Fabrik oben oder unten, links daneben (das Geschütz ist breit). KEINE, wenn eine alte Partie mit zwei Feldern nachgespielt wird.
var batterie_alt := false

func teil_feld(z: Vector2i) -> Vector2i:
	if batterie_alt:
		return Karte.KEINE
	var r := PAAR_RICHTUNGEN[_paar_richtung]
	return z - r if r.y == 0 else z + Vector2i.LEFT


func _ist_ausbau(typ: int) -> bool:
	return typ == Karte.STELLUNG or typ == Karte.TURM or typ == Karte.TOR or typ == Karte.SPIEGEL or typ == Karte.MAGNET


## Mit dem Turm-Werkzeug [4] auf ein freies Feld: dort entsteht ein Schildgenerator (nur in einem Hof).
func bautyp(z: Vector2i, typ: int) -> int:
	if typ == Karte.TURM and turm_wunsch != "":
		return Karte.TURM   # Wunschturm (PliPlop auf freiem Feld bringt seinen Erdwall mit) – kein Generator
	return Karte.GENERATOR if typ == Karte.TURM and karte.inhalt(z) == Karte.FREI else typ


## Leerer Text = Bauen erlaubt, sonst der Grund, warum nicht.
func bau_hindernis(z: Vector2i, typ: int) -> String:
	if tutorial != null and tutorial.sperrt_bau(typ) != "":
		return tutorial.sperrt_bau(typ)   # das Tutorial erlaubt nur das Werkzeug des Schritts
	if typ == Karte.TURM and turm_wunsch != "":
		return wunsch_hindernis(z)
	if typ == Karte.TURM and brakk_turmwahl_an() and brakk_turm_wahl == "generator" and werkzeug == Karte.TURM and karte.inhalt(z) != Karte.FREI:
		return tr("Schildgenerator: auf ein freies Feld in einer Zitadelle (Ring aus Erdwällen).")   # keine Form entscheidet mehr
	typ = bautyp(z, typ)
	if paul != null and paul.belegt(z) and typ != Karte.WALL:
		return tr("Dort steht ein Bau aus Pauls Laden.")
	if typ == Karte.TURM and karte.ausbau.get(z, Karte.FREI) != Karte.TURM and karte.turm_form(z) == "pliplop" and Werte.pliplop_preis(pliplop_zahl()) < 0:
		return tr("Höchstens %d PliPlops.") % Werte.PLIPLOP_MAX
	if phantom_modus == "angriff":
		return tr("Im Angriff baut der Verteidiger. Du planst die Welle im Taktikplaner [L].")
	if typ == Karte.KOMMANDANT:
		if herausforderung_sperrt(typ) != "":   # Slot [8] je Anführer (und von der Karte gesperrt)
			return herausforderung_sperrt(typ)
		if kommandant != null:
			return tr("Brakk ist schon im Spiel – es gibt ihn nur einmal.") if kommandant.kit == null else tr("Die Figur ist schon im Spiel – es gibt sie nur einmal.")
		if phase != Phase.BAU:
			return tr("Brakk kommt zwischen den Wellen aufs Feld.")
		if not karte.ist_begehbar(z) or not karte.in_karte(z) or z.x < Werte.ZONE_SPALTEN:
			return tr("Brakk braucht ein freies Feld.")
		if budget < kosten(typ):
			return tr("Nicht genug Budget.")
		return ""
	if phase == Phase.KAMPF and endkampf and typ != Karte.STELLUNG:
		# Letzte Runde: alles außer Erdwällen darf auch während des Gegenangriffs gebaut werden.
		if typ == Karte.WALL:
			return tr("In der letzten Runde gibt es keine neuen Erdwälle – sonst wären die Sprenger wertlos.")
	elif phase == Phase.KAMPF:
		# Während der Welle gehen nur Stellungen – und nur dort, wo gerade kein Gegner in der Nähe ist.
		if typ != Karte.STELLUNG:
			return tr("Während der Welle gehen nur Stellungen [3] und das Umstellen von Fabriken.")
		if not ist_ruhig(karte.mitte(z), Werte.STELLUNG_BAU_RUHE * Werte.ZELLE):
			return tr("Zu nah am Gegner für eine neue Stellung.")
	elif phase != Phase.BAU:
		return tr("Gebaut wird zwischen den Wellen.")
	if typ != Karte.FABRIK and not alles_frei():
		return tr("Erdwälle gibt es ab Welle %d.") % Werte.WAELLE_AB_WELLE
	var sperre := herausforderung_sperrt(typ)
	if sperre != "":
		return sperre
	if typ == Karte.GENERATOR:
		var hof := karte.hof_von(z)
		if hof.is_empty():
			return tr("Turm auf freiem Feld = Schildgenerator: nur in einer Zitadelle (2–%d Felder innen, rundum von Erdwällen eingeschlossen).") % Werte.HOF_MAX
		if not karte.ist_frei(z):
			return tr("Der Generator braucht ein freies Feld in der Zitadelle.")
		if Werte.zitadelle_stufe(hof.size()) >= 3 and welle < Werte.ZITADELLE_III_AB_WELLE and not sandbox:
			return tr("Zitadelle III (mehr als %d Felder innen) erst ab Welle %d.") % [Werte.ZITADELLE_STUFEN[1], Werte.ZITADELLE_III_AB_WELLE]
		for c: Vector2i in hof:
			if karte.inhalt(c) == Karte.GENERATOR:
				return tr("In dieser Zitadelle steht schon ein Schildgenerator.")
	elif typ == Karte.PANZER:
		if karte.inhalt(z) != Karte.WALL:
			return tr("Panzerung geht nur auf einem Erdwall.")
		if karte.panzer.has(z):
			return tr("Dieser Erdwall ist schon gepanzert.")
	elif _ist_ausbau(typ):
		var grund := karte.ausbau_hindernis(z, typ)
		if grund != "":
			return grund
	elif not karte.ist_bebaubar(z):
		return tr("Hier ist kein Platz.") if not Werte.BODEN_UNBEBAUBAR.has(str(karte.boden.get(z, ""))) else tr("Auf %s wird nicht gebaut.") % (tr("einer Brücke") if karte.boden[z] == "bruecke" else (tr("Sumpf") if karte.boden[z] == "sumpf" else tr("Waldboden")))
	elif karte.boden.get(z, "") == "ruine" and typ != Karte.WALL:
		return tr("Auf einer Ruine geht nur ein Erdwall (für %d).") % Werte.RUINE_KOSTEN_WALL
	elif typ == Karte.BATTERIE and not karte.ist_bebaubar(partner_feld(z)):
		return tr("Kein Platz für die Pilotenfabrik daneben – mit [T] drehen.")
	elif typ == Karte.BATTERIE and teil_feld(z) != Karte.KEINE and not karte.ist_bebaubar(teil_feld(z)):
		return tr("Kein Platz – die Batterie braucht zwei Felder und eins für die Pilotenfabrik. Mit [T] drehen.")
	if budget < kosten_bei(z, typ):
		return tr("Nicht genug Budget.")
	return ""


## so viele PliPlop-Türme stehen gerade.
func pliplop_zahl() -> int:
	var n := 0
	for z: Vector2i in karte.ausbau:
		if karte.ausbau[z] == Karte.TURM and str(karte.turm_art.get(z, "")) == "pliplop":
			n += 1
	return n


## Preis an einem bestimmten Feld – ein Erdwall auf einer Ruine ist billiger.
func kosten_bei(z: Vector2i, typ: int) -> int:
	var preis := kosten(typ)
	if typ == Karte.TURM and karte.ausbau.get(z, Karte.FREI) != Karte.TURM and karte.turm_form(z) == "pliplop":
		return maxi(0, Werte.pliplop_preis(pliplop_zahl()))   # PliPlop 3cK; 8.12. (F2): steigend; 9.12.: 100, dann je PliPlop das Doppelte
	if typ == Karte.WALL and preis > 0 and karte.boden.get(z, "") == "ruine":
		return mini(preis, Werte.RUINE_KOSTEN_WALL)
	return preis


func baue(z: Vector2i, typ: int, still: bool = false) -> bool:
	if typ == Karte.TURM and turm_wunsch != "":
		return _baue_wunschturm(z)   # Kachel PliPlop / Truppenturm
	typ = bautyp(z, typ)
	var grund := bau_hindernis(z, typ)
	if grund != "":
		if not still:
			melde(grund)
		return false
	var preis := kosten_bei(z, typ)
	if typ == Karte.WALL and freie_waelle > 0:
		freie_waelle -= 1
		_gratis[z] = true
	if typ == Karte.STELLUNG and freie_stellungen > 0:
		freie_stellungen -= 1
		_gratis_stellung[z] = true
	if typ == Karte.FABRIK and gratis_fabriken > 0:
		gratis_fabriken -= 1   # Gratis-Fabrik aus einem Auftrag (gibt beim Abriss nichts zurück)
		_gratis[z] = true
	_merke_bezahlt(z, "panzer" if typ == Karte.PANZER else ("ausbau" if _ist_ausbau(typ) else "bau"), preis)
	budget -= preis
	if not still:
		Ton.spiele(self, "tf-earth" if typ == Karte.WALL else "tf-stone")
	var eintrag := {"a": "bau", "typ": BAU_NAMEN[typ], "x": z.x, "y": z.y}
	Auftraege.zaehle(auftrag, "bau:" + str(BAU_NAMEN[typ]))
	if phase == Phase.KAMPF:
		eintrag["t"] = snappedf(_kampf_sek, 0.1)   # während der Welle gebaut
	_notiere(eintrag)
	if brakk_modus and order24 == null and phase == Phase.BAU and not still and typ != Karte.KOMMANDANT and not _ist_ausbau(typ):
		_bau_stapel.append({"z": z, "typ": typ})   # für [Z] in der Ego-Sicht
		while _bau_stapel.size() > BAU_STAPEL_MAX:
			_bau_stapel.pop_front()
	bau_zurueck.gebaut(z, typ, _ist_ausbau(typ))
	if typ == Karte.KOMMANDANT:
		_setze_kommandant(z)
		werkzeug = Karte.FREI
		if kommandant.kit != null and not kommandant.kit is FigurBrakk:   # Figur Sonde 7 / Irrtürmer – kein Brakk-Erfolg
			if not still:
				melde(tr("%s handelt selbst. Anklicken oder [C]: Klick = hinlaufen, [Q] [E] [R] Fähigkeiten ab Stufe 3.") % tr(str(kommandant.daten["name"])), 9.0)
			return true
		if not still and not brakk_modus and not sandbox and not Profil.brakk_modus_frei():
			erfolg("aufgestellt")   # schaltet den Brakk-Mode im Startmenü frei
			if Profil.brakk_modus_frei():
				Erfolge.einblendung("Brakk-Modus freigeschaltet – im Startmenü", "", "brakk")   # sprache: fest (erfolge.gd übersetzt, Ton über „freigeschaltet“)
		if not still:
			melde(tr("%s handelt selbst. Anklicken oder [C]: Klick = hinlaufen, [Q] [E] [R] Fähigkeiten ab Stufe 3.") % tr("Kommandant Brakk"), 9.0)
		return true
	if typ == Karte.PANZER:
		karte.panzer[z] = true
		karte.queue_redraw()
		return true
	if typ == Karte.GENERATOR:
		karte.generator_paar[z] = z   # ein Feld: Partner ist er selbst
		karte.setze(z, Karte.GENERATOR)
		if _hud:
			_hud.formvorlage = ""   # gebaut – die Vorlage verschwindet wieder
		if not still:
			melde(tr("Schildgenerator: Die Kuppel deckt den ganzen Ring. Truppen darunter nehmen 40 % weniger Schaden, Steine und Rauch prallen ab."), 6.0)
		return true
	if typ == Karte.MAGNET:
		var r := PAAR_RICHTUNGEN[_paar_richtung]
		eintrag["rx"] = r.x
		eintrag["ry"] = r.y
		karte.magnet_richtung[z] = r
	if _ist_ausbau(typ):
		karte.baue_aus(z, typ)
		if typ == Karte.TURM:
			eintrag["art"] = str(karte.turm_art[z])   # fürs Nachspielen und die Phantome
			if str(karte.turm_art[z]) == "pliplop":
				karte.pp_preis[z] = preis   # Erstattung nach dem, was dieser gekostet hat
				if not brakk_modus and pliplop_zahl() >= Erfolge.PLOPPARADE_ZAHL:
					erfolg("plopparade")
		if typ == Karte.TURM and karte.turm_art.has(z) and not str(karte.turm_art[z]) in ["truppen", "pliplop"] and not sandbox and not Werte.experiment_aktiv() and Profil.merke_form(str(karte.turm_art[z])) >= Werte.FORMTUERME_ZAHL:
			erfolg("formenlehre")
		if typ == Karte.TURM and karte.turm_art.has(z):
			_pruefe_baumeister(str(karte.turm_art[z]))
		if typ == Karte.TURM and _hud:
			_hud.formvorlage = ""   # gebaut – die Vorlage verschwindet wieder
		if typ == Karte.TURM and not still:
			var art: Dictionary = Werte.TURMARTEN[karte.turm_art[z]]
			melde("%s (%s): %s" % [tr(str(art["name"])), tr(str(art["form"])), tr(str(art["text"]))], 5.0)
		return true
	karte.setze(z, typ)
	if typ == Karte.FABRIK:
		fabriken[z] = {"timer": 0.0, "einheiten": [], "typ": Werte.FABRIK_EINHEITEN[0], "stufe": 0}
		karte.fabrik_typ[z] = Werte.FABRIK_EINHEITEN[0]
	elif typ == Karte.BATTERIE:
		# Die Batterie bringt ihre Pilotenfabrik mit: drei Felder (zwei Batterie, eins Fabrik), ein Bauwerk.
		var pz := partner_feld(z)
		eintrag["px"] = pz.x
		eintrag["py"] = pz.y
		karte.setze(pz, Karte.FABRIK)
		fabriken[pz] = {"timer": 0.0, "einheiten": [], "typ": "pilot", "stufe": 0}
		karte.fabrik_typ[pz] = "pilot"
		karte.paar[z] = pz
		karte.paar[pz] = z
		var tz := teil_feld(z)
		if tz != Karte.KEINE:
			eintrag["tx"] = tz.x
			eintrag["ty"] = tz.y
			karte.setze_batterie_teil(z, tz)
	return true


func _merke_bezahlt(z: Vector2i, teil: String, betrag: int) -> void:
	if paul != null:
		betrag -= paul.schwarz_rabatt(betrag)   # Schwarzarbeit – ein Teil kommt bar zurück
	Auftraege.zaehle(auftrag, "ausgaben", betrag)
	if not _bezahlt.has(z):
		_bezahlt[z] = {}
	_bezahlt[z][teil] = int(_bezahlt[z].get(teil, 0)) + betrag
	if teil == "stufen":
		_bezahlt[z]["stufen_n"] = int(_bezahlt[z].get("stufen_n", 0)) + 1
	elif teil == "neben":
		_bezahlt[z]["neben_n"] = int(_bezahlt[z].get("neben_n", 0)) + 1   # PliPlop-Nebenpfad


## So viel gibt es für das Abreißen von `z` zurück: Was in dieser Bauphase dort bezahlt wurde, kommt voll zurück –
## für alles Ältere (Bauwerk, Ausbau, Stufen aus früheren Runden) gibt es den Anteil ERSTATTUNG.
func erstattung(z: Vector2i) -> int:
	z = karte.haupt(z)
	var war: int = karte.inhalt(z)
	if war == Karte.FREI:
		return 0
	var paar: bool = karte.paar.has(z)
	var haupt: Vector2i = z                  # Batterie: gebaut wird auf dem Batteriefeld ...
	var stufenfeld: Vector2i = z             # ... ausgebaut an der Pilotenfabrik
	if paar:
		var partner: Vector2i = karte.paar[z]
		haupt = partner if fabriken.has(z) else z
		stufenfeld = z if fabriken.has(z) else partner
	var frisch_bau: Dictionary = _bezahlt.get(haupt, {})
	var frisch_stufen: Dictionary = _bezahlt.get(stufenfeld, {})
	var voll := int(frisch_bau.get("bau", 0)) + int(frisch_bau.get("ausbau", 0)) + int(frisch_bau.get("panzer", 0)) + int(frisch_stufen.get("stufen", 0)) + int(frisch_stufen.get("neben", 0))
	var alt := 0
	if not frisch_bau.has("bau"):
		if paar:
			alt += batterie_preis(maxi(0, _batterien() - 1))   # der Preis der zuletzt gebauten Batterie
		elif (war == Karte.WALL or war == Karte.FABRIK) and _gratis.has(z):
			pass   # aus dem Startpaket bzw. einem Auftrag: gratis gebaut, gibt nichts zurück
		elif war == Karte.FABRIK:
			# der Preis, den die zuletzt gebaute Fabrik gekostet hat
			alt += int(roundf(Werte.kosten_fabrik() * pow(1.0 + fabrik_prozent() / 100.0, maxi(0, _normale_fabriken() - 1)) / 5.0)) * 5
		else:
			alt += kosten_bei(z, war)   # auf der Ruine zählt der billigere Preis
	var ausbau: int = karte.ausbau.get(z, Karte.FREI)
	if ausbau != Karte.FREI and not frisch_bau.has("ausbau") and not (ausbau == Karte.STELLUNG and _gratis_stellung.has(z)):
		alt += int(karte.pp_preis.get(z, Werte.KOSTEN_PLIPLOP)) if ausbau == Karte.TURM and karte.turm_art.get(z, "") == "pliplop" else kosten(ausbau)   # PliPlop; 8.12. (F2): was dieser gekostet hat
	if karte.panzer.has(z) and not frisch_bau.has("panzer"):
		alt += Werte.KOSTEN_PANZER
	if ausbau == Karte.TURM:
		var tp: Array[int] = Werte.kosten_pliplop_stufen() if karte.turm_art.get(z, "") == "pliplop" else Werte.kosten_turm_stufen()
		for i in maxi(0, int(karte.turm_stufe.get(z, 1)) - 1 - int(frisch_stufen.get("stufen_n", 0))):
			alt += tp[i]
		if karte.pp_neben.has(z):   # Nebenpfad von PliPlop und Truppenturm
			var np: Array[int] = Werte.kosten_pliplop_neben() if karte.turm_art.get(z, "") == "pliplop" else Werte.kosten_truppenturm_neben()
			for i in maxi(0, int(karte.pp_neben[z].get("stufe", 0)) - int(frisch_stufen.get("neben_n", 0))):
				alt += np[i]
	if ausbau == Karte.STELLUNG:
		for i in maxi(0, int(karte.mg_stufe.get(z, 0)) - int(frisch_stufen.get("stufen_n", 0))):
			alt += Werte.KOSTEN_MG_STUFE[i]   # MG-Stellung
	if fabriken.has(stufenfeld):
		if paar:   # Nebenpfad der Batterie
			Werte.batterie_umdeuten(fabriken[stufenfeld])
			for i in maxi(0, batterie_neben_stufe(stufenfeld) - int(frisch_stufen.get("neben_n", 0))):
				alt += Werte.KOSTEN_BATTERIE_NEBEN[i]
		var preise: Array[int] = Werte.KOSTEN_BATTERIE_STUFE if paar else Werte.kosten_stufen()
		var n_alt := maxi(0, int((fabriken[stufenfeld].get("ring_vorher", fabriken[stufenfeld]) as Dictionary).get("stufe", 0)) - int(frisch_stufen.get("stufen_n", 0)))   # Brakk-Ring – nur die bezahlte Stufe
		for i in n_alt:
			alt += preise[i]
		if not paar and Werte.fabrik_direkt_stufe_2() and n_alt >= 2:
			alt += Werte.preis_direkt_stufe_2() - preise[0] - preise[1]   # Sonde 7 – Stufe 1 und 2 in einem Kauf
	return voll + roundi(alt * Werte.erstattung())   # Anteil je Anführer


## Abreißen in der Bauphase (Wall samt Ausbau). Erstattung siehe erstattung().
func reisse_ab(z: Vector2i) -> bool:
	z = karte.haupt(z)
	if phantom_modus == "angriff" or phase != Phase.BAU or karte.inhalt(z) == Karte.FREI or karte.fest.has(z):
		return false
	var zurueck := erstattung(z)
	Auftraege.zaehle(auftrag, "abriss:" + ("turm" if karte.ausbau.get(z, Karte.FREI) == Karte.TURM else str(BAU_NAMEN.get(karte.inhalt(z), ""))))
	Auftraege.zaehle(auftrag, "erstattet", zurueck)   # Ausgaben-Aufträge zählen netto
	_notiere({"a": "abriss", "x": z.x, "y": z.y})
	_schliesse_fabrikmenue()
	_abriss_merk = Karte.KEINE
	if karte.paar.has(z):
		var partner: Vector2i = karte.paar[z]
		fabriken.erase(z)
		fabriken.erase(partner)
		_bezahlt.erase(partner)
		karte.entferne(partner)
	if karte.generator_paar.has(z):
		var teil: Vector2i = karte.generator_paar[z]
		if teil != z:
			_bezahlt.erase(teil)
			karte.entferne(teil)
	fabriken.erase(z)
	_bezahlt.erase(z)
	_gratis.erase(z)
	karte.entferne(z)
	budget += zurueck
	return true


## Brakk-Mode – warum Abbauen / Zurücknehmen gerade nicht geht ("" = es geht).
func brakk_abbau_grund() -> String:
	if order24 != null:
		return tr("In Befehl 24 gehören die Bauten dem Feind.")
	if phantom_modus == "angriff":
		return tr("Der Bau gehört dem Phantom.")
	if phase != Phase.BAU:
		return tr("Abbauen nur in der Bauphase.")
	return ""


func abbau_name(z: Vector2i) -> String:
	var war: int = karte.inhalt(z)
	if karte.ausbau.get(z, Karte.FREI) == Karte.TURM:
		return tr("Turm")
	return tr("Schildgenerator") if war == Karte.GENERATOR else (tr("Batterie") if karte.paar.has(z) else (tr("Fabrik") if war == Karte.FABRIK else tr("Erdwall")))


## Brakk-Mode – Bauwerk abbauen (Menü-Knopf nach Rückfrage, [Entf] gehalten). Erstattung und Regeln wie im
## Normalspiel (reisse_ab / erstattung): in derselben Bauphase voll, sonst nach Anführer.
func brakk_abbauen(z: Vector2i) -> bool:
	var grund := brakk_abbau_grund()
	if grund != "":
		melde(grund, 2.0)
		return false
	if karte.inhalt(z) == Karte.FREI or karte.fest.has(z):
		return false
	var name := abbau_name(z)
	var zurueck := erstattung(z)
	if not reisse_ab(z):
		return false
	melde(tr("Abgebaut: %s (+%d)") % [name, zurueck], 2.5, "geld")
	return true


## Brakk-Mode – [Z] nimmt das zuletzt gesetzte Bauwerk dieser Bauphase zurück (volle Erstattung).
func nimm_bau_zurueck() -> bool:
	var grund := brakk_abbau_grund()
	if grund != "":
		melde(grund.replace(tr("Abbauen"), tr("Zurücknehmen")), 2.0)
		return false
	while not _bau_stapel.is_empty():
		var e: Dictionary = _bau_stapel.pop_back()
		var z: Vector2i = e["z"]
		var typ := int(e["typ"])
		if typ == Karte.PANZER:
			if not karte.panzer.has(z):
				continue   # schon anders weg
			var b := int((_bezahlt.get(z, {}) as Dictionary).get("panzer", 0))
			karte.panzer.erase(z)
			if _bezahlt.has(z):
				(_bezahlt[z] as Dictionary).erase("panzer")
			budget += b
			karte.queue_redraw()
			melde(tr("Zurückgenommen: Panzerung (+%d)") % b, 2.5, "geld")
			return true
		if karte.inhalt(z) != typ:
			continue   # inzwischen abgerissen oder zerstört
		var name := abbau_name(z)
		var zurueck := erstattung(z)
		if _gratis.has(z):
			if typ == Karte.WALL:
				freie_waelle += 1   # der Gratis-Wall wird wieder frei
			elif typ == Karte.FABRIK:
				gratis_fabriken += 1
		if reisse_ab(z):
			melde(tr("Zurückgenommen: %s (+%d)") % [name, zurueck], 2.5, "geld")
			return true
	melde(tr("Nichts zum Zurücknehmen in dieser Bauphase."), 2.0)
	return false


## Rechtsklick auf ein Bauwerk: Erdwälle (auch mit Stellung oder Tor) fallen sofort. Fabrik, Batterie und Turm
## brauchen einen zweiten Rechtsklick – der erste sagt nur, was es zurückgäbe.
func _rechtsklick_abriss(z: Vector2i) -> bool:
	z = karte.haupt(z)
	if phantom_modus == "angriff" or phase != Phase.BAU or karte.inhalt(z) == Karte.FREI:
		return false
	if karte.fest.has(z):
		melde(tr("Diese Mauer gehört zur Karte – abreißen geht nicht, ausbauen schon."), 3.0)
		return false
	var war: int = karte.inhalt(z)
	var teuer: bool = war == Karte.FABRIK or war == Karte.BATTERIE or war == Karte.GENERATOR or karte.ausbau.get(z, Karte.FREI) == Karte.TURM
	if teuer and (_abriss_merk != z or Time.get_ticks_msec() - _abriss_ms > ABRISS_FRIST_MS):
		_abriss_merk = z
		_abriss_ms = Time.get_ticks_msec()
		var name := tr("Turm") if war == Karte.WALL else (tr("Schildgenerator") if war == Karte.GENERATOR else (tr("Batterie") if karte.paar.has(z) else tr("Fabrik")))
		melde(tr("%s abreißen? Nochmal rechts klicken (+%d Budget zurück).") % [name, erstattung(z)], ABRISS_FRIST_MS / 1000.0, "warnung")   # rot statt gold
		return true
	return reisse_ab(z)


## Klick ohne Bauwerkzeug: Einheit, Turm oder Batterie auswählen und ihre Reichweite zeigen.
## Ein Klick ins Leere hebt die Auswahl auf. Gibt true zurück, wenn etwas ausgewählt wurde.
func _waehle_aus(maus: Vector2, z: Vector2i) -> bool:
	if is_instance_valid(_auswahl):
		_auswahl.ausgewaehlt = false
		_auswahl.queue_redraw()
	_auswahl = null
	karte.auswahl = Karte.KEINE
	if Werte.mg_stellung() and karte.ausbau.get(z, Karte.FREI) == Karte.STELLUNG and phase != Phase.ENDE and phantom_modus != "angriff":
		karte.auswahl = z   # MG-Stellung – Klick öffnet den Ausbau des Nests (Reichweite wie bei einem Turm)
		_oeffne_fabrikmenue(z)
		return true
	var beste := 34.0
	for e in einheiten:
		var d := maus.distance_to(e.position + Vector2(0, -8))
		if d < beste and not e.in_batterie() and nebel.offen(karte.zelle_bei(e.position), false):
			beste = d
			_auswahl = e
	if _auswahl != null:
		_auswahl.ausgewaehlt = true
		var d: Dictionary = _auswahl.daten
		if _auswahl == kommandant and kommandant.kit != null:
			melde(kommandant.kit.steuer_text(), 5.0)
		elif _auswahl == kommandant:
			melde(tr("Brakk gesteuert: [WASD] bewegen · [Q] Sammeln/Losschlagen · [E] Klettern · [R] Klonmaschine%s. [Esc] oder Klick ins Leere: er handelt wieder selbst.") % _klon_zusatz(), 5.0)
		elif d.has("info"):
			melde(tr(str(d["info"])), 4.0)
		else:
			melde(tr("%s: Reichweite %s%s, Schaden %s alle %s s.") % [tr(str(d["name"])), d["reichweite"], tr(" (+%s in der Stellung)") % Werte.stellung_bonus(d), d["schaden"], d["abklingzeit"]], 4.0)
		if namhaft.info(_auswahl) != "":
			melde(namhaft.info(_auswahl), 5.0)   # Name, Marken, Fabrik
		return true
	if karte.ausbau.has(z) or karte.inhalt(z) == Karte.BATTERIE:
		karte.auswahl = z
		if karte.ausbau.get(z, Karte.FREI) == Karte.STELLUNG:
			melde(tr("Stellung: innerer Kreis = Technogunner, äußerer = Scharfschütze. Rot = von hier nicht zu treffen."), 5.0)
		return true
	return false


## Rot schraffierte Felder: was die angeklickte Truppe, der Turm oder die Stellung in Reichweite nicht treffen kann.
func _aktualisiere_sichtanzeige() -> void:
	if is_instance_valid(_auswahl) and not _auswahl.in_batterie() and _auswahl.reichweite_jetzt() > 0.5:
		var wall := _auswahl.posten_zelle if _auswahl.in_stellung() else Karte.KEINE
		karte.zeige_sicht(true, _auswahl.position, wall, _auswahl.reichweite_jetzt())
		return
	var z := karte.auswahl
	var art: int = karte.ausbau.get(z, Karte.FREI)
	if art == Karte.TURM:
		karte.zeige_sicht(true, karte.mitte(z) + Vector2(0, -14), z, float(karte.turm_wert(z, "reichweite")))
	elif art == Karte.STELLUNG:
		var scharf: Dictionary = Werte.EINHEITEN["scharfschuetze"]
		karte.zeige_sicht(true, karte.mitte(z) + Vector2(0, -12), z, scharf["reichweite"] + karte.posten_bonus(z, scharf))
	else:
		karte.zeige_sicht(false)


## Nächste Einheit aus der Liste (für alte Aufzeichnungen und Werkzeuge; im Spiel wählt man im Fabrikmenü).
func wechsle_einheit(z: Vector2i) -> void:
	if not fabriken.has(z):
		return
	var liste := Werte.FABRIK_EINHEITEN
	stelle_um(z, liste[(liste.find(fabriken[z]["typ"]) + 1) % liste.size()])


## Eine Grundfabrik auf eine andere Truppe umstellen. Spezialisierte Fabriken und Pilotenfabriken bleiben, wie sie sind.
func stelle_um(z: Vector2i, neu: String) -> void:
	if phase == Phase.ENDE or not fabriken.has(z) or karte.paar.has(z):
		return
	if int(fabriken[z].get("stufe", 0)) >= 1:
		melde(tr("Diese Fabrik ist spezialisiert und bleibt bei ihrer Truppe."), 3.0)
		return
	if fabriken[z]["typ"] == neu or not Werte.FABRIK_EINHEITEN.has(neu):
		return
	fabriken[z]["typ"] = neu
	karte.fabrik_typ[z] = neu
	var eintrag := {"a": "einheit", "typ": neu, "x": z.x, "y": z.y}
	if phase == Phase.KAMPF:
		eintrag["t"] = snappedf(_kampf_sek, 0.1)
	_notiere(eintrag)
	var d: Dictionary = Werte.EINHEITEN[neu]
	if phase == Phase.KAMPF:
		melde(tr("Umgestellt auf %s. Gilt für die nächste Einheit, die diese Fabrik baut.") % tr(str(d["name"])), 4.0)
		return
	if d.has("info"):
		melde(tr("Diese Fabrik bildet jetzt aus: ") + tr(str(d["info"])), 5.0)
	else:
		var stoss: int = (d.get("schuss_bilder", [0]) as Array).size()
		melde(tr("Diese Fabrik baut jetzt: %s (Reichweite %s, Schaden %s%s alle %s s).") % [tr(str(d["name"])), d["reichweite"], ("%d × " % stoss) if stoss > 1 else "", d["schaden"], d["abklingzeit"]], 4.0)


## Nächste Ausbaustufe einer Fabrik kaufen (nur in der Bauphase). Für Stufe 3 gehört die gewählte Fähigkeit dazu.
## Gibt true zurück, wenn es geklappt hat.
## Sonde 7: Ausbau „+1 Truppe“ einer Fabrik (unabhängig von den Stufen, einmal je Fabrik, nur in der Bauphase).
func kaufe_plus_truppe(z: Vector2i) -> bool:
	if not ausbau_moeglich() or not fabriken.has(z) or Werte.truppen_fest() <= 0 or brakk_modus or bool(fabriken[z].get("plus_truppe", false)):
		return false
	if tutorial != null and tutorial.sperrt_aufwerten() != "":   # 21.12.: im Tutorial nur, wenn der Schritt alles Aufwerten erlaubt
		melde(tutorial.sperrt_aufwerten(), 3.0)
		return false
	if budget < Werte.SONDE7_PLUS_TRUPPE_PREIS:
		melde(tr("Nicht genug Budget."))
		return false
	_merke_bezahlt(z, "plus_truppe", Werte.SONDE7_PLUS_TRUPPE_PREIS)
	budget -= Werte.SONDE7_PLUS_TRUPPE_PREIS
	fabriken[z]["plus_truppe"] = true
	_notiere({"a": "plus_truppe", "x": z.x, "y": z.y})
	melde(tr("Die Fabrik hält jetzt zwei Truppen."), 3.0)
	return true


func werte_auf(z: Vector2i, faehigkeit: String = "") -> bool:
	if tutorial != null and tutorial.sperrt_aufwerten(z) != "":
		melde(tutorial.sperrt_aufwerten(z), 3.0)
		return false
	if ausbau_moeglich() and karte.ausbau.get(z, Karte.FREI) == Karte.TURM:
		return werte_turm_auf(z, faehigkeit)
	if karte.ausbau.get(z, Karte.FREI) == Karte.STELLUNG and Werte.mg_stellung():
		return mg_stellung.werte_auf(z, faehigkeit)   # MG-Stellung (Sonde 7)
	if not ausbau_moeglich() or not fabriken.has(z):
		return false
	if karte.paar.has(z):
		return _werte_batterie_auf(z, faehigkeit)
	var stufe := int(fabriken[z].get("stufe", 0))
	var preise: Array[int] = Werte.kosten_stufen()   # Preise je Anführer
	if stufe >= preise.size():
		return false
	if brakk_modus:
		return false   # Brakk-Mode – keine Fabrik-Ausbauten, alles über Brakks Ringe
	if stufe == 3 and not namhaft.elite_frei(z):
		melde(tr("Braucht eine namhafte Truppe dieser Fabrik."), 3.0)   # Elite nur mit Namhaftem
		return false
	var fabrik_typ := str(fabriken[z]["typ"])
	if stufe == 2 and not Werte.stufe_3(fabrik_typ).has(faehigkeit):
		return false
	var sperre := Werte.stufe_3_sperre(str(fabriken[z].get("wahl2", "")), faehigkeit) if stufe == 2 else ""
	if sperre != "":
		melde(tr(sperre), 4.0)
		return false
	# Sonde 7 – die Spezialisierung entfällt, der erste Ausbau führt gleich auf Stufe 2 (etwas teurer)
	var direkt := stufe == 0 and Werte.fabrik_direkt_stufe_2()
	var waehlt_2 := Werte.v2(fabrik_typ) and (stufe == 1 or direkt)   # Stufen v2: Stufe 2 ist eine von vier Karten
	if waehlt_2 and not (Werte.STUFE_2_WAHL[fabrik_typ] as Dictionary).has(faehigkeit):
		return false
	var preis: int = Werte.preis_direkt_stufe_2() if direkt else preise[stufe]
	if budget < preis:
		melde(tr("Nicht genug Budget."))
		return false
	_merke_bezahlt(z, "stufen", preis)
	if direkt:
		_bezahlt[z]["stufen_n"] = int(_bezahlt[z].get("stufen_n", 0)) + 1   # zählt als zwei Stufen
	budget -= preis
	var neu_stufe := 2 if direkt else stufe + 1
	fabriken[z]["stufe"] = neu_stufe
	karte.fabrik_stufe[z] = neu_stufe
	var eintrag := {"a": "upgrade", "x": z.x, "y": z.y, "stufe": neu_stufe}
	Auftraege.zaehle(auftrag, "upgrade")
	var d: Dictionary = Werte.EINHEITEN[fabriken[z]["typ"]]
	if stufe == 2:
		fabriken[z]["faehigkeit"] = faehigkeit
		eintrag["faehigkeit"] = faehigkeit
		_notiere(eintrag)
		var f3: Dictionary = Werte.stufe_3_eintrag(fabrik_typ, faehigkeit)
		melde(tr("%s Stufe 3 – %s: %s") % [tr(str(d["name"])), tr(str(f3["name"])), tr(str(f3["text"]))], 6.0)
		return true
	if waehlt_2:
		fabriken[z]["wahl2"] = faehigkeit
		if faehigkeit == "rueckstoss":
			stufenwerk.rueckstoss_gekauft(z)
		eintrag["wahl2"] = faehigkeit
		_notiere(eintrag)
		var f2: Dictionary = Werte.STUFE_2_WAHL[fabrik_typ][faehigkeit]
		melde(tr("%s Stufe 2 – %s: %s") % [tr(str(d["name"])), tr(str(f2["name"])), tr(str(f2["text"]))], 7.0)
		return true
	_notiere(eintrag)
	if stufe == 3:
		melde(tr("%s Stufe 4 – Elite: %s.") % [tr(str(d["name"])), Werte.elite_text()], 5.0)   # Text aus den Werten
	elif direkt:
		melde(tr("%s gleich auf Stufe 2: %s.") % [tr(str(d["name"])), tr(str(Werte.STUFE_2[fabriken[z]["typ"]]["text"]))], 5.0)   # Sonde 7
	elif stufe == 0:
		melde(tr("Spezialisiert auf %s: hält jetzt drei Truppen und bleibt bei dieser Truppe.") % tr(str(d["name"])), 4.0)
	else:
		melde(tr("%s Stufe 2: %s.") % [tr(str(d["name"])), tr(str(Werte.STUFE_2[fabriken[z]["typ"]]["text"]))], 5.0)
	return true


## Turm aufwerten: `faehigkeit` ist die Wahl der nächsten Stufe (Stufe 2 nur mit stufe2_wahl_an, sonst fest).
func werte_turm_auf(z: Vector2i, faehigkeit: String = "") -> bool:
	if karte.turm_art.get(z, "") == "pliplop":
		return turmfeuer.werte_pliplop_auf(z, faehigkeit)   # PliPlop 3cK
	if karte.turm_art.get(z, "") == "truppen" and truppenturm.an():
		return truppenturm.werte_auf(z, faehigkeit)   # drei Pfade
	faehigkeit = Werte.turm_faehigkeit(faehigkeit)   # alte Protokolle
	var stufe := int(karte.turm_stufe.get(z, 1))
	if stufe >= Werte.turm_max_stufe():   # höchste Turmstufe je Anführer (Brakk: 3)
		return false
	var art: String = karte.turm_art.get(z, "geschuetz")
	var wahl2 := faehigkeit if stufe == 1 and stufe2_wahl_an(art) else ""   # ohne Wahl: das alte feste Paket (ältere Protokolle)
	if wahl2 != "" and Werte.turm_stufe_2_eintrag(art, wahl2).is_empty():
		return false
	if stufe == 2 and not Werte.turm_stufe_3(art).has(faehigkeit):
		return false
	var wahl4 := stufe == 3 and stufe4_wahl_an(art)   # Stufe 4 = eine Verwandlung
	if wahl4:
		if Werte.stufe4_eintrag(art, faehigkeit).is_empty():
			return false
		var grenze := turm_stufe4.grenze_hindernis(z)
		if grenze != "":
			melde(grenze, 4.0)
			return false
	var preis: int = Werte.kosten_turm_stufen()[stufe - 1]
	if budget < preis:
		melde(tr("Nicht genug Budget."))
		return false
	_merke_bezahlt(z, "stufen", preis)
	budget -= preis
	karte.turm_stufe[z] = stufe + 1
	var eintrag := {"a": "upgrade", "x": z.x, "y": z.y, "stufe": stufe + 1}
	Auftraege.zaehle(auftrag, "upgrade")
	var name: String = Werte.TURMARTEN[art]["name"]
	if wahl2 != "":
		karte.turm_wahl2[z] = wahl2
		eintrag["turm2"] = wahl2
		var e2 := Werte.turm_stufe_2_eintrag(art, wahl2)
		melde(tr("%s Stufe 2 – %s: %s") % [tr(name), tr(str(e2["name"])), tr(str(e2["text"]))], 5.0)
	elif stufe == 2:
		karte.turm_faehigkeit[z] = faehigkeit
		eintrag["faehigkeit"] = faehigkeit
		var f3: Dictionary = Werte.turm_stufe_3(art)[faehigkeit]
		melde(tr("%s Stufe 3 – %s: %s") % [tr(name), tr(str(f3["name"])), tr(str(f3["text"]))], 6.0)
	elif stufe == 3 and wahl4:
		karte.turm_stufe4[z] = faehigkeit
		eintrag["stufe4"] = faehigkeit
		var e4 := Werte.stufe4_eintrag(art, faehigkeit)
		melde(tr("%s Stufe 4 – %s: %s") % [tr(name), tr(str(e4["name"])), tr(str(e4["text"]))], 7.0)
		turm_stufe4.freischalten(z)
	elif stufe == 3:
		melde(tr("%s Stufe 4: %s, hält doppelt so viel aus.") % [tr(name), Werte.turm4_text()], 5.0)   # Text aus den Werten
	else:
		melde(tr("%s Stufe 2: %s") % [tr(name), tr(str(Werte.TURM_STUFE_2[art]["text"]))], 5.0)
	_notiere(eintrag)
	karte.queue_redraw()
	_pruefe_baumeister()
	return true


## Stufe 2 der Formtürme ist eine Wahl aus drei (Werte.TURM_STUFE_2_WAHL) – nicht im Brakk-Mode und in Befehl 24.
func stufe2_wahl_an(art: String) -> bool:
	return not brakk_modus and order24 == null and Werte.TURM_STUFE_2_WAHL.has(art)


## Stufe 4 ist eine Wahl zwischen den Verwandlungen (Werte.TURM_STUFE_4_WAHL) – im Normalmodus,
## in der Sandbox und in der Phantom-Verteidigung. Der Brakk-Mode behält das alte Wertepaket (TURM_STUFE_4).
func stufe4_wahl_an(art: String) -> bool:
	return Werte.turm_max_stufe() >= 4 and not brakk_modus and order24 == null and Werte.TURM_STUFE_4_WAHL.has(art)


## Batterie ausbauen: gekauft wird an ihrer Pilotenfabrik `pz`. 10.12. (Paul): drei Pfade wie beim PliPlop (Werte.BATTERIE_PFADE) –
## `wahl` = Pfad (Hauptpfad: beim ersten Kauf wählen, danach nur noch er) oder „neben:<pfad>“ (Nebenpfad bis Stufe 2,
## erst wenn ein Hauptpfad gewählt ist; der dritte Pfad bleibt zu). Leer = nächste Stufe im Hauptpfad.
func _werte_batterie_auf(pz: Vector2i, wahl: String = "") -> bool:
	var f: Dictionary = fabriken[pz]
	Werte.batterie_umdeuten(f)
	var haupt := str(f.get("faehigkeit", ""))
	var stufe := int(f.get("stufe", 0))
	if wahl.begins_with("neben:"):
		return _batterie_neben_auf(pz, wahl.substr(6))
	if stufe > 0:
		wahl = haupt
	elif wahl == "":
		wahl = "kaliber"   # ohne Wahl (Bot, alte Aufzeichnung): der Standardpfad
	if stufe >= Werte.KOSTEN_BATTERIE_STUFE.size() or not Werte.BATTERIE_PFADE.has(wahl):
		return false
	if stufe == 0 and batterie_neben(pz) == wahl:
		return false
	var preis: int = Werte.KOSTEN_BATTERIE_STUFE[stufe]
	if budget < preis:
		melde(tr("Nicht genug Budget."))
		return false
	_merke_bezahlt(pz, "stufen", preis)
	budget -= preis
	f["stufe"] = stufe + 1
	f["faehigkeit"] = wahl
	karte.fabrik_stufe[pz] = stufe + 1
	karte.fabrik_stufe[karte.paar[pz]] = stufe + 1
	_notiere({"a": "upgrade", "x": pz.x, "y": pz.y, "stufe": stufe + 1, "faehigkeit": wahl, "wahl": wahl, "wahl2": str(f.get("wahl2", ""))})
	Auftraege.zaehle(auftrag, "upgrade")
	var p: Dictionary = Werte.BATTERIE_PFADE[wahl]
	var st: Dictionary = p["stufen"][stufe]
	melde(tr("Batterie · %s %d – %s: %s") % [tr(str(p["name"])), stufe + 1, tr(str(st["name"])), tr(str(st["text"]))], 6.0)
	if batterie_im(pz, "bodenpersonal") >= 3 and not schilde.has(karte.paar[pz]):
		waehle_schildfeld(pz)
	return true


func _batterie_neben_auf(pz: Vector2i, pfad: String) -> bool:
	var f: Dictionary = fabriken[pz]
	var haupt := str(f.get("faehigkeit", ""))
	if int(f.get("stufe", 0)) < 1 or haupt == "" or pfad == haupt or not Werte.BATTERIE_PFADE.has(pfad):
		return false
	var jetzt := batterie_neben_stufe(pz)
	if (jetzt > 0 and batterie_neben(pz) != pfad) or jetzt >= Werte.BATTERIE_NEBEN_MAX:
		melde(tr("Nur ein Nebenpfad, höchstens bis Stufe %d.") % Werte.BATTERIE_NEBEN_MAX)
		return false
	var preis: int = Werte.KOSTEN_BATTERIE_NEBEN[jetzt]
	if budget < preis:
		melde(tr("Nicht genug Budget."))
		return false
	_merke_bezahlt(pz, "neben", preis)
	budget -= preis
	f["wahl2"] = "%s:%d" % [pfad, jetzt + 1]
	_notiere({"a": "upgrade", "x": pz.x, "y": pz.y, "stufe": int(f.get("stufe", 0)), "faehigkeit": haupt, "wahl": "neben:" + pfad, "wahl2": str(f["wahl2"])})
	Auftraege.zaehle(auftrag, "upgrade")
	var p: Dictionary = Werte.BATTERIE_PFADE[pfad]
	var st: Dictionary = p["stufen"][jetzt]
	melde(tr("Batterie · Nebenpfad %s %d – %s: %s") % [tr(str(p["name"])), jetzt + 1, tr(str(st["name"])), tr(str(st["text"]))], 6.0)
	return true


## Pilotenfabrik zu einer Batterie oder Pilotenfabrik (die Stufen hängen an der Pilotenfabrik).
func _pilotenfabrik(z: Vector2i) -> Vector2i:
	if fabriken.has(z) and str(fabriken[z].get("typ", "")) == "pilot":
		return z
	var pz: Vector2i = karte.paar.get(z, Karte.KEINE)
	return pz if fabriken.has(pz) else Karte.KEINE


## Stufe im Hauptpfad (0 = Grundbatterie).
func batterie_stufe(b: Vector2i) -> int:
	var pz := _pilotenfabrik(b)
	if pz == Karte.KEINE:
		return 0
	Werte.batterie_umdeuten(fabriken[pz])
	return int(fabriken[pz].get("stufe", 0))


## Hauptpfad („kaliber“, „feuerfolge“, „bodenpersonal“ oder "").
func batterie_pfad(b: Vector2i) -> String:
	var pz := _pilotenfabrik(b)
	if pz == Karte.KEINE:
		return ""
	Werte.batterie_umdeuten(fabriken[pz])
	return str(fabriken[pz].get("faehigkeit", "")) if int(fabriken[pz].get("stufe", 0)) > 0 else ""


func batterie_neben(b: Vector2i) -> String:
	var pz := _pilotenfabrik(b)
	if pz == Karte.KEINE:
		return ""
	Werte.batterie_umdeuten(fabriken[pz])
	return str(fabriken[pz].get("wahl2", "")).get_slice(":", 0)


func batterie_neben_stufe(b: Vector2i) -> int:
	var pz := _pilotenfabrik(b)
	if pz == Karte.KEINE:
		return 0
	var w := str(fabriken[pz].get("wahl2", ""))
	return clampi(int(w.get_slice(":", 1)), 0, Werte.BATTERIE_NEBEN_MAX) if w.contains(":") else 0


## Stufe der Batterie im Pfad `pfad` (0 = nicht gewählt; Hauptpfad 1..3, Nebenpfad 1..2).
func batterie_im(b: Vector2i, pfad: String) -> int:
	if batterie_pfad(b) == pfad:
		return batterie_stufe(b)
	if batterie_neben(b) == pfad:
		return batterie_neben_stufe(b)
	return 0


## Bild der Batterie (assets/neu/batterie/<name>.png) nach Hauptpfad und Stufe.
func batterie_bild(b: Vector2i) -> String:
	var st := batterie_stufe(b)
	match batterie_pfad(b):
		"kaliber":
			return "bat_k%d" % st
		"feuerfolge":
			return "bat_f%d" % st
		"bodenpersonal":
			return "bat_3" if st >= 3 else "bat_1"
	return "bat_0"


func batterie_reichweite(_b: Vector2i) -> float:
	return float(Werte.BATTERIE["reichweite"]) * Werte.ZELLE


# ------------------------------------------------------------ Energieschild

## Energieschild (16.11.): wohnt seit 27.11. (Knoten-Umbau Paket B) in scripts/energieschild.gd (`energieschild`).
## Diese Weiterleitungen bleiben, weil Fabrikmenü, Bot-API, Replay und Gegner sie über `spiel` aufrufen.
func waehle_schildfeld(pz: Vector2i) -> void:
	energieschild.waehle_schildfeld(pz)


func setze_schild(b: Vector2i, a: Vector2i, e: Vector2i) -> String:
	return energieschild.setze(b, a, e)


func schild_bei(punkt: Vector2) -> Vector2i:
	return energieschild.bei(punkt)


func schade_schild(b: Vector2i, menge: float) -> void:
	energieschild.schade(b, menge)


## Darf `typ` gerade während der Welle gebaut werden? Sonst nur Stellungen; in der letzten Runde alles außer Erdwällen.
func darf_in_welle(typ: int) -> bool:
	return typ == Karte.STELLUNG or (endkampf and typ != Karte.WALL)


## Ausbauen (Fabrik-Stufen) geht in der Bauphase – und in der letzten Runde auch während des Gegenangriffs.
func ausbau_moeglich() -> bool:
	return phase == Phase.BAU or (phase == Phase.KAMPF and endkampf)


func waehle(typ: int) -> void:
	if phantom_modus == "angriff":
		return
	if typ == Karte.KOMMANDANT and paul != null and paul.taste_8():
		return   # Klick auf Pauls Bild in der Bauleiste öffnet seinen Laden (wie [8])
	if werkzeug != typ and tutorial != null and tutorial.sperrt_bau(typ) != "":
		melde(tutorial.sperrt_bau(typ), 3.0)
		return
	if phase == Phase.ENDE or (phase == Phase.KAMPF and not darf_in_welle(typ)):
		return
	if herausforderung_sperrt(typ) != "":
		melde(herausforderung_sperrt(typ), 4.0)
		return
	if typ != Karte.FABRIK and not alles_frei():
		melde(tr("Erdwälle gibt es ab Welle %d.") % Werte.WAELLE_AB_WELLE)
		return
	if typ == Karte.TURM and brakk_turmwahl_an():
		# Brakk-Modus – [4] nimmt die gewählte Turmart (Mausrad wählt), nochmal [4] legt weg
		if werkzeug == Karte.TURM:
			werkzeug = Karte.FREI
		else:
			werkzeug = Karte.TURM
			_brakk_turm_setzen()
		return
	if typ == Karte.TURM and werkzeug == Karte.TURM and _hud and _hud.formen_zeigen():
		return   # die Formen-Tafel war nach der Wahl zu: wieder zeigen, die Wahl bleibt
	werkzeug = Karte.FREI if werkzeug == typ and turm_wunsch == "" else typ
	if typ == Karte.TURM and _hud:
		_hud.formen_offen = werkzeug == Karte.TURM
	if turm_wunsch != "" and _hud:
		_hud.formvorlage = ""   # mit der Turmwahl geht auch ihre Vorlage
	turm_wunsch = ""


## Turm-Werkzeug mit festem Ziel (Werte.TURMARTEN, "" = die Form entscheidet). 21.11. (Paul): eigene Kacheln des
## Irrtürmers – "pliplop" (Klick auf ein freies Feld baut Einzelwall und PliPlop in einem) oder "truppen" (Erdwall mit
## zwei freien Nachbarwällen). 25.11. (Paul, N1): auch die fünf Formtürme, gewählt in der Turmformen-Leiste.
var turm_wunsch := "":
	set(neu):
		turm_wunsch = neu
		if karte != null:
			karte.turm_wunsch = neu   # Vorschau und turm_form folgen der Wahl

## (Paul: „im Brakk-Modus spawnt direkt der Turm zur Form, auf die man zielt – umständlich, ungewollte
## Formationen“): Turmwahl wie im Normalmodus. [4] nimmt die zuletzt gewählte Art, das Mausrad wechselt sie (Ego-Sicht),
## gebaut wird nur sie. „generator“ = Schildgenerator auf einem freien Feld in einer Zitadelle (turm_wunsch bleibt leer).
var brakk_turm_wahl := "geschuetz"


func brakk_turmwahl_an() -> bool:
	return brakk_modus and ego != null and order24 == null


func brakk_turm_liste() -> Array:
	var l: Array = ["geschuetz", "funk", "frost", "lanze", "heil", "generator"]
	if Werte.pliplop():
		l.append("pliplop")
	if Werte.truppenturm():
		l.append("truppen")
	return l


func brakk_turm_wechseln(schritt: int) -> void:
	var l := brakk_turm_liste()
	var i := l.find(brakk_turm_wahl)
	brakk_turm_wahl = str(l[posmod(i + schritt, l.size())])
	_brakk_turm_setzen()


func _brakk_turm_setzen() -> void:
	if not brakk_turm_liste().has(brakk_turm_wahl):
		brakk_turm_wahl = "geschuetz"
	turm_wunsch = "" if brakk_turm_wahl == "generator" else brakk_turm_wahl


## Name der gewählten Turmart (Liste und Fadenkreuz).
static func brakk_turm_name(art: String) -> String:
	if art == "generator":
		return "Schildgenerator"   # sprache: fest (die Aufrufer übersetzen)
	return str(Werte.TURMARTEN[art]["name"]) if Werte.TURMARTEN.has(art) else art


## was der gewünschten Form fehlen kann – zweiter Teil des Hinweises
const TURMWUNSCH_BEDINGUNG := {
	"geschuetz": "mindestens drei freie Erdwälle direkt daneben",
	"funk": "vier freie Erdwälle direkt daneben",
	"frost": "beide Arme zwei Erdwälle lang",
	"lanze": "an beiden Enden biegt die Mauer zur selben Seite ab",
	"heil": "zwei freie Erdwälle schräg gegenüber",
}


func waehle_turm(art: String) -> void:
	if phantom_modus == "angriff" or phase == Phase.ENDE or (phase == Phase.KAMPF and not darf_in_welle(Karte.TURM)):
		return
	if tutorial != null and tutorial.sperrt_bau(Karte.TURM) != "":
		melde(tutorial.sperrt_bau(Karte.TURM), 3.0)
		return
	if herausforderung_sperrt(Karte.TURM) != "":
		melde(herausforderung_sperrt(Karte.TURM), 4.0)
		return
	if not alles_frei():
		melde(tr("Erdwälle gibt es ab Welle %d.") % Werte.WAELLE_AB_WELLE)
		return
	if not Werte.turmart_erlaubt(art):
		melde(tr("%s baut diesen Turm nicht.") % tr(str(Anfuehrer.eintrag(Werte.anfuehrer).get("name", ""))), 3.0)
		return
	if werkzeug == Karte.TURM and turm_wunsch == art:
		werkzeug = Karte.FREI
		turm_wunsch = ""
	else:
		werkzeug = Karte.TURM
		turm_wunsch = art
	if _hud:
		_hud.formvorlage = ""
		_hud.formen_offen = false   # [9] und [0] wählen direkt, ohne Tafel


## Warum der Wunschturm hier nicht geht ("" = geht). `mit_wall`: beim PliPlop auf freiem Feld wird der Erdwall mitgebaut.
func wunsch_hindernis(z: Vector2i) -> String:
	if phantom_modus == "angriff":
		return tr("Im Angriff baut der Verteidiger.")
	if phase != Phase.BAU and not (phase == Phase.KAMPF and endkampf):
		return tr("Türme baust du zwischen den Wellen.")
	if anfuehrer_sperrt(Karte.TURM) != "":
		return anfuehrer_sperrt(Karte.TURM)
	if turm_wunsch == "pliplop":
		var pp_preis := Werte.pliplop_preis(pliplop_zahl())
		if pp_preis < 0:
			return tr("Höchstens %d PliPlops.") % Werte.PLIPLOP_MAX
		if karte.inhalt(z) == Karte.FREI:
			var g := bau_hindernis_ohne_wunsch(z, Karte.WALL)
			if g != "":
				return g
			if karte.wall_nachbarn(z) > 0:
				return tr("PliPlop steht allein: Hier grenzt schon ein Erdwall an.")
			if budget < kosten_bei(z, Karte.WALL) + pp_preis:
				return tr("Nicht genug Budget (%d).") % (kosten_bei(z, Karte.WALL) + pp_preis)
			return ""
		if karte.inhalt(z) != Karte.WALL or karte.ausbau.has(z) or karte.stuetze_von.has(z):
			return tr("PliPlop: auf ein freies Feld klicken (der Erdwall kommt mit) oder auf einen einzelnen Erdwall.")
		if karte.wall_nachbarn(z) > 0:
			return tr("PliPlop steht allein: Dieser Erdwall hat Nachbarwälle.")
		return "" if budget >= pp_preis else tr("Nicht genug Budget (%d).") % pp_preis
	if TURMWUNSCH_BEDINGUNG.has(turm_wunsch):   # Formturm aus der Leiste
		var d: Dictionary = Werte.TURMARTEN[turm_wunsch]
		if karte.inhalt(z) != Karte.WALL:
			return tr("%s: auf einen Erdwall setzen.") % tr(str(d["name"]))
		if karte.ausbau.has(z):
			return tr("Dieser Erdwall ist schon ausgebaut.")
		if karte.stuetze_von.has(z):
			return tr("Dieser Erdwall stützt schon einen anderen Turm.")
		if karte.turm_form(z) != turm_wunsch:
			return tr("%s: Form „%s“ – %s.") % [tr(str(d["name"])), tr(str(d["form"])), tr(str(TURMWUNSCH_BEDINGUNG[turm_wunsch]))]
		return "" if budget >= kosten(Karte.TURM) else tr("Nicht genug Budget (%d).") % kosten(Karte.TURM)
	# Truppenturm
	if karte.inhalt(z) != Karte.WALL:
		return tr("Truppenturm: auf einen Erdwall mit zwei freien Nachbarwällen setzen.")
	if karte.ausbau.has(z):
		return tr("Dieser Erdwall ist schon ausgebaut.")
	if karte.stuetze_von.has(z):
		return tr("Dieser Erdwall stützt schon einen anderen Turm.")
	if karte.freie_stuetzen(z).size() < 2:
		return tr("Truppenturm braucht zwei freie Nachbarwälle (links/rechts oder über Eck).")
	return "" if budget >= Werte.KOSTEN_TURM else tr("Nicht genug Budget (%d).") % Werte.KOSTEN_TURM


func _baue_wunschturm(z: Vector2i) -> bool:
	var grund := wunsch_hindernis(z)
	if grund != "":
		melde(grund, 4.0)
		return false
	var wunsch := turm_wunsch
	turm_wunsch = ""   # ab hier der gewöhnliche Bauweg
	if wunsch == "pliplop" and karte.inhalt(z) == Karte.FREI:
		baue(z, Karte.WALL, true)
	karte.turm_wunsch = wunsch
	var ok := karte.inhalt(z) == Karte.WALL and baue(z, Karte.TURM)
	karte.turm_wunsch = ""
	# Die Wahl aus der Turmformen-Leiste endet wie ihre Vorlage mit dem Bau; die eigenen Kacheln
	# des Irrtürmers bleiben gewählt (mehrere hintereinander).
	if not (ok and TURMWUNSCH_BEDINGUNG.has(wunsch)) or brakk_turmwahl_an():
		turm_wunsch = wunsch   # im Brakk-Modus bleibt die Turmwahl stehen
	return ok


func bau_hindernis_ohne_wunsch(z: Vector2i, typ: int) -> String:
	var w := turm_wunsch
	turm_wunsch = ""
	var g := bau_hindernis(z, typ)
	turm_wunsch = w
	return g


func _tempo_umschalten() -> void:
	if brakk_modus:
		melde(tr("Im Brakk-Modus ist das Tempo fest (×%d).") % roundi(Werte.BRAKK_TEMPO), 2.5)
		return
	_tempo_faktor = _tempo_faktor + 1.0 if _tempo_faktor < 2.5 else 1.0   # ×1 → ×2 → ×3 → ×1
	Engine.time_scale = Werte.SPIELTEMPO * _tempo_faktor


# ----------------------------------------------------------------- Eingabe

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and (event as InputEventKey).keycode == KEY_F11:
		Werte.setze_vollbild(not Werte.vollbild)   # [F11] Vollbild an/aus (auch im Menü)
		Werte.speichere_einstellungen()
		get_viewport().set_input_as_handled()
		return
	if szenario_editor != null:
		return   # im Szenario-Editor malt der Editor (szenario_editor.gd)
	if _menue != null:
		return
	if held_steuerung.eingabe(event):   # Held im Normalmodus: Klicks, [C], Q/E/R
		get_viewport().set_input_as_handled()
		return
	if event is InputEventKey and event.pressed and not event.echo:
		_taste_gedrueckt((event as InputEventKey).keycode)
		return

	var z := karte.zelle_bei(maus_welt())
	if event is InputEventMouseButton and not event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_wall_letzte = Karte.KEINE
		bau_zurueck.schliesse()
	if _setze_basis:
		if event is InputEventMouseButton and event.pressed:
			if event.button_index == MOUSE_BUTTON_LEFT:
				if setze_basis(z):
					_setze_basis = false
					basis_art = "klick"
					melde(tr("Basis versetzt."), 3.0)
				else:
					melde(tr("Dort geht es nicht: Das Feld muss frei sein und außerhalb der Zone liegen."), 4.0)
			elif event.button_index == MOUSE_BUTTON_RIGHT:
				_setze_basis = false
		return
	if turm_stufe4.zaun.an():
		turm_stufe4.zaun.eingabe(event, z)
		return
	if not _wurfziel_fuer.is_empty():
		if event is InputEventMouseButton and event.pressed:
			if event.button_index == MOUSE_BUTTON_LEFT:
				wurf_schleuder.setze_ziel(z)
			elif event.button_index == MOUSE_BUTTON_RIGHT:
				wurf_schleuder.beende_ziel()
		return
	if event is InputEventMouseButton and event.pressed and kommandant != null and kommandant.kit != null and kommandant.kit.wartet_auf_klick():
		_kommandant_meldung(kommandant.kit.klick(z if event.button_index == MOUSE_BUTTON_LEFT else Karte.KEINE))   # PliPlop abstellen
		return
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_LEFT:
			_linksklick(z)
		elif event.button_index == MOUSE_BUTTON_RIGHT:
			if not _rechtsklick_abriss(z):
				werkzeug = Karte.FREI
	elif event is InputEventMouseButton and not event.pressed and event.button_index == MOUSE_BUTTON_LEFT and _schild_fuer != Karte.KEINE:
		if _schild_start != Karte.KEINE and z != _schild_start:
			energieschild.klick(z)   # gezogen und losgelassen
	elif event is InputEventMouseButton and not event.pressed and event.button_index == MOUSE_BUTTON_LEFT and _zieh_von != Karte.KEINE:
		_zuweisung_loslassen(z)
	elif event is InputEventMouseMotion:
		_maus_bewegt(event as InputEventMouseMotion, z)


## Teile von _unhandled_input – Verhalten unverändert.
## Tastenkürzel im Spiel (F11, Editor und Menü sind vorher schon abgefangen).
func _taste_gedrueckt(code: Key) -> void:
	match code:
		KEY_1:
			waehle(Karte.FABRIK)
		KEY_2:
			waehle(Karte.WALL)
		KEY_3:
			waehle(Karte.STELLUNG)
		KEY_4:
			waehle(Karte.TURM)
		KEY_5:
			waehle(Karte.BATTERIE)
		KEY_6:
			waehle(Karte.TOR)
		KEY_7:
			waehle(Karte.PANZER)
		KEY_8:
			_paul_da()
			if paul == null or not paul.taste_8():   # mit Figur öffnet [8] Pauls Laden
				waehle(Karte.KOMMANDANT)
		KEY_9:
			if Werte.pliplop():
				waehle_turm("pliplop")   # Irrtürmer
		KEY_0:
			if Werte.truppenturm():
				waehle_turm("truppen")
		KEY_Q:
			if kommandant != null:
				_kommandant_meldung(kommandant.taste_q(maus_welt()))
		KEY_E:
			if kommandant != null:
				_kommandant_meldung(kommandant.taste_e(maus_welt()))
		KEY_R:
			if kommandant != null and kommandant.kit != null:
				_kommandant_meldung(kommandant.taste_r(maus_welt()))
			elif kommandant != null:
				_kommandant_meldung(stelle_klonmaschine(karte.zelle_bei(maus_welt())))
		KEY_G:
			_ego_umschalten()
		KEY_Z:
			if not brakk_modus:
				bau_zurueck.zurueck()   # letzten Bauschritt zurücknehmen (Normalspiel)
		KEY_SPACE:
			starte_welle()
		KEY_L:
			if phantom_modus == "angriff" and phase == Phase.BAU and _wurfziel_fuer.is_empty():
				_laufband.visible = not _laufband.visible
		KEY_H:
			_lexikon.visible = false
			_nachschlag.umschalten()
		KEY_I:
			_nachschlag.visible = false
			_lexikon.umschalten()
		KEY_T:
			_paar_richtung = (_paar_richtung + 1) % PAAR_RICHTUNGEN.size()   # Pilotenfabrik der Batterie drehen
		KEY_ESCAPE:
			# nichts gewählt, nichts offen: Esc öffnet das Pausenmenü (16.11.)
			var war_leer := werkzeug == Karte.FREI and not _lexikon.visible and not _nachschlag.visible \
				and not _fabrikmenue.visible and not kommandant_gewaehlt() and _wurfziel_fuer.is_empty() \
				and not _bestaetigung.visible and _schild_fuer == Karte.KEINE and not turm_stufe4.zaun.an() and phase != Phase.ENDE
			if war_leer:
				_hud.pause_an()
				return
			if kommandant_gewaehlt():
				_waehle_aus(Vector2(-9999, -9999), Karte.KEINE)   # Brakk loslassen
			if _nachschlag.visible:
				_nachschlag.umschalten()
			_lexikon.visible = false
			_schliesse_fabrikmenue()
			werkzeug = Karte.FREI
			_schild_fuer = Karte.KEINE
			_schild_start = Karte.KEINE
			turm_stufe4.zaun.beende()
			_bestaetigung.visible = false
			if not _wurfziel_fuer.is_empty():
				wurf_schleuder.beende_ziel()
		KEY_P:
			_hud.pause_an()   # [P] öffnet überall das Pausenmenü (im Browser kann Esc an Vollbild/Mausfang gehen)
		KEY_F:
			_tempo_umschalten()
		KEY_B:
			_hud.klappe()   # Bauleiste ein-/ausklappen


## Linksklick ohne Basis-/Wurfziel-Modus: Schild ziehen, bauen, auswählen oder ein Bau-Menü öffnen.
func _linksklick(z: Vector2i) -> void:
	if _schild_fuer == Karte.KEINE and werkzeug == Karte.FREI:
		z = karte.haupt(z)   # das zweite Batteriefeld zählt wie das Hauptfeld
	if _schild_fuer != Karte.KEINE:
		energieschild.klick(z)
	elif werkzeug != Karte.FREI:
		bau_zurueck.beginne()   # ein Klick (und ein gezogener Wall) = ein Schritt für [Z]
		baue(z, werkzeug)
		_wall_letzte = z if werkzeug == Karte.WALL else Karte.KEINE
	elif not _waehle_aus(maus_welt(), z):
		if hd != null and not (fabriken.has(z) or karte.inhalt(z) == Karte.BATTERIE or karte.inhalt(z) == Karte.GENERATOR):
			var hinter := hd.bau_unter_maus()   # Fabrik hinter einer Mauer: ihr Bild zählt
			if hinter != Karte.KEINE:
				z = hinter
		if (fabriken.has(z) or karte.inhalt(z) == Karte.BATTERIE or karte.inhalt(z) == Karte.GENERATOR) and phase != Phase.ENDE:
			_oeffne_fabrikmenue(z)
			if fabriken.has(z) and str(fabriken[z]["typ"]) != "pilot" and phantom_modus != "angriff":
				_zieh_von = z   # Maustaste gedrückt halten und auf eine Stellung ziehen = zuweisen
		else:
			_schliesse_fabrikmenue()
	elif (karte.inhalt(z) == Karte.BATTERIE or karte.ausbau.get(z, Karte.FREI) == Karte.TURM or karte.inhalt(z) == Karte.GENERATOR \
			or (Werte.mg_stellung() and karte.ausbau.get(z, Karte.FREI) == Karte.STELLUNG)) and phase != Phase.ENDE:   # auch die MG-Stellung – ihr Fenster ging sonst sofort wieder zu
		_oeffne_fabrikmenue(z)   # Batterie, Turm oder Generator angeklickt: Reichweite zeigen und Ausbau-Menü öffnen
	else:
		_schliesse_fabrikmenue()


## Maustaste nach dem Ziehen von einer Fabrik losgelassen: Zuweisung auf die Stellung darunter.
func _zuweisung_loslassen(z: Vector2i) -> void:
	var von := _zieh_von
	_zieh_von = Karte.KEINE
	karte.zuweis_zug = Vector2.INF
	karte.zuweis_einrast = Karte.KEINE
	if z != von and karte.ausbau.get(z, Karte.FREI) == Karte.STELLUNG:
		schalte_zuweisung(von, z)
	elif z != von and _ist_besatzung(von):
		if karte.ausbau.get(z, Karte.FREI) == Karte.TURM:
			schalte_turm_zuweisung(von, z)
		else:
			_hinweis_unbesetzbar(z)
	if not _fabrikmenue.visible:
		_oeffne_fabrikmenue(von)


## Maus bewegt: Zuweisungspfeil nachziehen, Wälle malen oder mit rechts wegwischen.
func _maus_bewegt(event: InputEventMouseMotion, z: Vector2i) -> void:
	if _zieh_von != Karte.KEINE and event.button_mask & MOUSE_BUTTON_MASK_LEFT:
		karte.zuweis_zug = maus_welt() if z != _zieh_von else Vector2.INF
		if karte.zuweis_zug != Vector2.INF and _fabrikmenue.visible:
			_fabrikmenue.visible = false   # beim Pfeilziehen die Tafel ausblenden, beim Loslassen kommt sie wieder
		var vorher := karte.zuweis_einrast
		karte.zuweis_einrast = z if karte.ausbau.get(z, Karte.FREI) == Karte.STELLUNG else Karte.KEINE   # über einer Stellung rastet der Pfeil ein
		if _ist_besatzung(_zieh_von):
			if stufenwerk.turm_besetzbar(z) and stufenwerk.turm_reserviert(z) in [Karte.KEINE, _zieh_von]:
				karte.zuweis_einrast = z   # auch über einem freien Formturm
			elif z != vorher:
				_hinweis_unbesetzbar(z)
		karte.queue_redraw()
	# Mit gedrückter Maustaste Wälle "malen" bzw. wieder wegwischen
	if werkzeug == Karte.WALL and event.button_mask & MOUSE_BUTTON_MASK_LEFT:
		_ziehe_waelle(karte.zelle_bei(maus_welt(true)))
	elif event.button_mask & MOUSE_BUTTON_MASK_RIGHT and karte.inhalt(z) == Karte.WALL and karte.ausbau.get(z, Karte.FREI) != Karte.TURM:
		reisse_ab(z)   # Wegwischen trifft keine Türme: die brauchen den bewussten Doppelklick


## Wall-Ziehen: alle Felder vom letzten bis zum aktuellen Feld bauen, damit schnelle Mausbewegungen keine Lücken lassen.
## Vierfach verbunden (erst die längere Achse), schräge Züge ergeben so eine geschlossene Treppe.
func _ziehe_waelle(ziel: Vector2i) -> void:
	if _wall_letzte == Karte.KEINE:
		_wall_letzte = ziel
		baue(ziel, Karte.WALL, true)
		return
	var z := _wall_letzte
	var schritte := 0
	while z != ziel and schritte < 64:
		var d := ziel - z
		if absi(d.x) >= absi(d.y):
			z.x += signi(d.x)
		else:
			z.y += signi(d.y)
		baue(z, Karte.WALL, true)
		schritte += 1
	_wall_letzte = ziel


func _oeffne_fabrikmenue(z: Vector2i) -> void:
	# Brakk-Mode – das Menü einer Fabrik öffnet wieder: Ausbauten gibt es dort nicht (Ringe laufen über
	# Brakk), aber den Knopf „Abbauen“ (fabrikmenue.gd)
	if phantom_modus == "angriff":
		return   # der Bau gehört dem Phantom
	if karte.paar.has(z) and not fabriken.has(z):
		z = karte.paar[z]   # Klick auf die Batterie: ihr Menü hängt an der Pilotenfabrik
	_fabrikmenue.oeffne(z)


func _schliesse_fabrikmenue() -> void:
	if _fabrikmenue != null:
		_fabrikmenue.schliesse()


func _aktualisiere_vorschau() -> void:
	karte.vorschau_richtung = PAAR_RICHTUNGEN[_paar_richtung]
	if phase != Phase.ENDE and werkzeug != Karte.FREI:
		# Leistung – das Feld unter der Maus nur suchen, wenn eine Vorschau gezeigt wird (in der Ego-Sicht ist das
		# ein Sichtstrahl, ~0,2 ms). vorschau_partner wird nur zur Vorschau von Batterie und Generator gelesen.
		var z := karte.zelle_bei(maus_welt())
		karte.vorschau_partner = partner_feld(z) if werkzeug == Karte.BATTERIE else Karte.KEINE
		karte.vorschau_teil = teil_feld(z) if werkzeug == Karte.BATTERIE else Karte.KEINE
		karte.setze_vorschau(z, bautyp(z, werkzeug), bau_hindernis(z, werkzeug) == "")
	else:
		karte.vorschau_partner = Karte.KEINE
		karte.vorschau_teil = Karte.KEINE
		karte.setze_vorschau(Karte.KEINE, Karte.FREI, false)


# ------------------------------------------------------------------ Anzeige

## `art` färbt die Meldung im HUD ("geld" gold, "ereignis" kupfern); ohne Angabe aus dem Text erraten.
func melde(text: String, dauer: float = 2.5, art: String = "?") -> void:
	_meldung = text
	_meldung_zeit = dauer
	if art == "?":
		art = "geld" if ("Budget" in text or "Zinsen" in text or (Sprache.wahl != "de" and ("budget" in text or "nterest" in text))) and not (text.begins_with("Nicht genug") or text.begins_with("Not enough")) else ("ereignis" if text.ends_with("!") or "!" in text.left(40) else "")
	_meldung_art = art
	if text.begins_with("Nicht genug") or text.begins_with("Not enough"):
		Ton.spiele(self, "ui-gesperrt")


func _noch_offen() -> int:
	var n := _wurf_aktiv.size() + _im_flug
	for typen: Array in _schlange:
		n += typen.size()
	for eintrag: Dictionary in _wurf_schlange:
		n += (eintrag["typen"] as Array).size()
	return n


func _wellen_text(w: Dictionary, mit_wurf: bool = true) -> String:
	var teile: PackedStringArray = []
	for gruppe: Dictionary in w["gruppen"]:
		var g: Dictionary = Werte.GEGNER[gruppe["typ"]]
		teile.append("%d %s" % [gruppe["anzahl"], tr(str(g["kurz"]))])
	var text := " · ".join(teile)
	if not is_equal_approx(w["leben_faktor"], 1.0):
		text += tr(", Leben ×%.1f") % w["leben_faktor"]
	# Halbe Ankündigung: WAS die Wurf-Schleuder wirft, aber nicht wie viel und nicht wohin
	var wurf_typen: PackedStringArray = []
	for trupp: Array in w.get("wurf", []):
		for typ: String in trupp:
			var kurz: String = tr(str(Werte.GEGNER[typ]["kurz"]))
			if typ != "hund" and not wurf_typen.has(kurz):
				wurf_typen.append(kurz)
	if mit_wurf and not (w.get("wurf", []) as Array).is_empty():
		text += tr("  |  Wurf: ") + (", ".join(wurf_typen) if not wurf_typen.is_empty() else tr("Hunde"))
	return text


var _hud_ruht_bilder := 0

func _aktualisiere_hud(delta: float) -> void:
	if sandbox:
		budget = 999999   # Sandbox: unendlich Budget
	# Meldungen laufen in Echtzeit ab, nicht schneller bei Tempo ×2.
	_meldung_zeit -= delta / maxf(Engine.time_scale, 0.01)
	# Die Rückfrage verfällt mit der Frist oder sobald eine Fabrik steht.
	_leerstart_frist = maxf(_leerstart_frist - delta / maxf(Engine.time_scale, 0.01), 0.0) if fabriken.is_empty() else 0.0
	if _menue != null and get_viewport().disable_3d and _hud_ruht_bilder > 5:
		return   # das Startmenü verdeckt Spielfeld und HUD ganz
	_hud_ruht_bilder = _hud_ruht_bilder + 1 if _menue != null and get_viewport().disable_3d else 0
	_aktualisiere_weganzeige(delta)
	_hud.aktualisiere(delta)


## Text für die Tafel über der Konsole (neue Oberfläche, 16.11.): Meldung, Warnung oder Erklärung zum Werkzeug
## (Kachel unter der Maus, sonst das gewählte). Allgemeine Tipps ohne Anlass gibt es nicht mehr – das macht das Tutorial.
## Rückgabe: [Text, ist Warnung]
func hinweis_text(unter_maus: int = Karte.FREI) -> Array:
	if _schild_fuer != Karte.KEINE and _schild_start != Karte.KEINE:
		var unter := karte.zelle_bei(maus_welt())
		var grund := energieschild.schild_grund(_schild_start, unter)
		if unter != _schild_start:
			if grund != "":
				return [grund, true]
			var n := energieschild.schild_felder(_schild_start, unter).size()
			return [tr("Energieschild: %d %s · hält %d Schaden aus") % [n, tr("Feld") if n == 1 else tr("Felder"), roundi(Werte.schild_leben(n))], false]
	if turm_stufe4.zaun.an():
		return turm_stufe4.zaun.hinweis()
	if _meldung_zeit > 0.0:
		return [_meldung, false]
	if phase == Phase.KAMPF and not endkampf:
		return [_werkzeug_tipp(unter_maus), false]
	if phantom_modus == "angriff":
		if _laufband.visible or not _wurfziel_fuer.is_empty():
			return ["", false]
		return [tr("[L] zeigt den Taktikplaner. Leertaste startet deinen Angriff."), false]
	if endkampf and karte.angriffs_pfad.is_empty():
		return [tr("Kein Fußweg zum HQ! Reiße Erdwälle ab (Rechtsklick), sonst kommen deine Truppen nicht durch."), true]
	if (werkzeug == Karte.WALL or werkzeug == Karte.FABRIK or werkzeug == Karte.BATTERIE) and not karte.vorschau_pfad.is_empty() and karte.weg_bricht_durch(karte.vorschau_pfad, karte.vorschau_zelle, karte.vorschau_weitere):
		return [tr("Kein Weg mehr frei: Die Gegner reißen das rot markierte Feld ein."), true]
	if karte.weg_bricht_durch(karte.pfad) and order24 == null:   # Befehl 24 hat keinen Gegnerweg
		return [tr("Achtung: Der Weg führt durch ein Gebäude (rot). Die Gegner reißen es ein."), true]
	var typ := unter_maus if unter_maus != Karte.FREI else werkzeug
	if typ != Karte.FREI:
		return [_werkzeug_tipp(typ), false]
	if endkampf:
		return [tr("Blaue Linie = Fußweg deiner Truppen zum HQ. Nur Truppen ohne Stellung greifen an."), false]
	return ["", false]


func _werkzeug_tipp(typ: int) -> String:
	if typ != Karte.FREI and tutorial != null and tutorial.sperrt_bau(typ) != "":
		return tutorial.sperrt_bau(typ)   # ausgegraute Kachel
	match typ:
		Karte.FABRIK:
			return tr("Baut Truppen, die die nächste freie Stellung besetzen. Anklicken: Truppe wählen, ausbauen, Ziel wählen.")
		Karte.WALL:
			if not alles_frei():
				return tr("Erdwälle gibt es ab Welle %d.") % Werte.WAELLE_AB_WELLE
			return tr("Maustaste halten = ziehen, Rechtsklick = abreißen (in dieser Bauphase Gebautes voll zurück, sonst %d %%).") % roundi(Werte.erstattung() * 100.0)
		Karte.STELLUNG:
			if Werte.mg_stellung():
				return tr("MG-Nest auf einem Erdwall (%d): Eine Truppe aus einer Fabrik bemannt es, das Nest schießt mit eigenen Werten. Klick auf das Nest = Ausbau.") % Werte.KOSTEN_MG_STELLUNG
			return tr("Ausbau eines Erdwalls. Eine Einheit steht oben, schießt weiter und über Wälle hinweg.")
		Karte.TURM:
			if turm_wunsch == "pliplop":
				return tr("PliPlop 3cK (%d + Erdwall): Klick auf ein freies Feld, der Erdwall kommt mit. Jeder weitere kostet das Doppelte.") % maxi(0, Werte.pliplop_preis(pliplop_zahl()))   # ohne Deckel
			if turm_wunsch == "truppen":
				return tr("Truppenturm (%d): auf einen Erdwall mit zwei freien Nachbarwällen setzen (in einer Mauer oder an einer Ecke).") % Werte.KOSTEN_TURM
			if TURMWUNSCH_BEDINGUNG.has(turm_wunsch):
				return tr("Gewählt: nur %s. Ein Klick baut keinen anderen Turm. Rechtsklick hebt die Wahl auf.") % tr(str(Werte.TURMARTEN[turm_wunsch]["name"]))
			return ""   # kein Erklärtext mehr – die Formen-Tafel oben erklärt sich selbst (und das Tutorial)
		Karte.BATTERIE:
			return tr("Mit Pilotenfabrik (drei Felder, [T] dreht): feuert weit und flächig, sobald %d Piloten darin sitzen.") % int(Werte.BATTERIE["plaetze"])
		Karte.TOR:
			return tr("Ausbau eines Erdwalls: Durchgang nur für eigene Truppen.")
		Karte.PANZER:
			return tr("Verstärkt einen Erdwall: Die erste Sprengung trifft nur den Wallpanzer, der Erdwall bleibt stehen. Stoppt auch die Sprengung in die Tiefe.")
		Karte.KOMMANDANT:
			if anfuehrer_sperrt(typ) != "":
				return anfuehrer_sperrt(typ)   # „Figur folgt“
			if paul != null:   # Figur und Laden erklären
				if paul.figur() != null:
					return tr("Pauls Bauten (nur in der Bauphase): auf freien Feldern oder Erdwällen – Paul läuft selbst hin und baut. [Q] Tempo-Boost · [E] Geldregen · [R] halten: Reality Shift.")
				return tr("Paul (%d, einmal je Partie): schnipst Goldmünzen und sammelt Kleingeld. Danach öffnet [8] seinen Laden – Bauten, die nur Paul selbst bauen kann.") % Werte.PAUL_FIGUR_PREIS
			if Werte.FIGUREN.has(Werte.figur()):   # Sonde 7 / Irrtürmer bekamen bisher Brakks Text
				return tr("Einmal pro Partie: Klick auf ein freies Feld. %s handelt selbst; anklicken oder [C], dann Klick = hinlaufen. [Q] [E] [R] Fähigkeiten (Übersicht [I] → Anführer).") % tr(str(Werte.FIGUREN[Werte.figur()]["name"]))
			return tr("Einmal pro Partie: Klick auf ein freies Feld. Er handelt selbst; anklicken oder [C], dann Klick = hinlaufen oder auf einen Erdwall klettern. [Q] Ladeschuss, [E] Lichtsäule, [R] Klonmaschine%s.") % _klon_zusatz()
		Karte.SPIEGEL:
			return tr("Nur an Wallenden. Bodentruppen schießen über ihn um die Ecke (helle Felder).")
		Karte.MAGNET:
			return tr("Zieht alle %d s die Gegner in seiner Linie (%d Felder) heran. [T] dreht die Richtung.") % [int(Werte.MAGNET["abklingzeit"]), int(Werte.MAGNET["laenge"])]
	return ""


func _baue_hud() -> void:
	# Neue Oberfläche zuerst: Sie liegt auf derselben Ebene wie die Fenster unten und wird vor ihnen gezeichnet,
	# damit Übersicht, Schlussbild und Bestätigung darüber liegen.
	_hud = preload("res://scripts/ui/hud.gd").new()
	_hud.spiel = self
	add_child(_hud)
	_knoepfe = _hud.kacheln        # das Tutorial zeigt auf die Kacheln und den Start-Knopf
	_btn_start = _hud.start
	_btn_tempo = _hud.tempo
	_btn_menue = _hud.menue
	_weg_grund = _hud.weg_grund
	_lbl_weg = _hud.weg_text

	var ebene := CanvasLayer.new()
	add_child(ebene)
	var breite := 1280.0
	var unten_y := 624.0   # Oberkante der Konsole: darüber liegt im Angriff der Taktikplaner

	var liste: Control = preload("res://scripts/schadensliste.gd").new()
	liste.spiel = self
	ebene.add_child(liste)
	_hud.schadensliste = liste
	_fabrikmenue = Fabrikmenue.new()
	_fabrikmenue.spiel = self
	ebene.add_child(_fabrikmenue)
	var leiste: Control = preload("res://scripts/sandboxleiste.gd").new()
	leiste.spiel = self
	ebene.add_child(leiste)
	_sandbox_leiste = leiste
	_laufband = Laufband.new()
	_laufband.spiel = self
	_laufband.position = Vector2(Bildflaeche.mitte().x, unten_y - Laufband.HOEHE + Bildflaeche.ueberstand().y)   # mittig, an der unteren Kante
	_laufband.visible = false
	ebene.add_child(_laufband)
	_nachschlag = Nachschlag.new()
	ebene.add_child(_nachschlag)
	_lexikon = Lexikon.new()
	ebene.add_child(_lexikon)
	_baue_zoomregler(ebene)

	_ende = ColorRect.new()
	(_ende as ColorRect).color = Color(0, 0, 0, 0.75)
	_ende.size = Vector2(breite, 720)
	Bildflaeche.mittig(_ende)
	_ende.visible = false
	ebene.add_child(_ende)
	var text := _label(_ende, Vector2.ZERO, 40, Color("ffe9a8"))
	_ende_text = text
	text.text = tr("Die Basis ist gefallen.")
	_einblendung = Einblendung.new()
	_einblendung.verdeckt = verdeckt   # nicht vor Übersicht und Einstellungen
	_einblendung.visible = false
	ebene.add_child(_einblendung)
	ebene.move_child(_einblendung, _ende.get_index())   # unter den Endtafeln
	text.size = Vector2(breite, 440)
	text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	text.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	var reihe := CenterContainer.new()
	reihe.position = Vector2(0, 480)
	reihe.size = Vector2(breite, 80)
	_ende.add_child(reihe)
	_ende_knoepfe = HBoxContainer.new()
	_ende_knoepfe.add_theme_constant_override("separation", 24)
	reihe.add_child(_ende_knoepfe)
	var reihe2 := CenterContainer.new()
	reihe2.position = Vector2(0, 572)
	reihe2.size = Vector2(breite, 50)
	_ende.add_child(reihe2)
	_export_knoepfe = HBoxContainer.new()
	_export_knoepfe.add_theme_constant_override("separation", 16)
	reihe2.add_child(_export_knoepfe)
	_export_hinweis = _label(_ende, Vector2(0, 628), 15, Color("a79fb3"))
	_export_hinweis.size = Vector2(breite, 24)
	_export_hinweis.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_tafel = EndTafel.new()   # Endtafel, unter der Bestätigung zum Angriffsmodus
	ebene.add_child(_tafel)

	# Bestätigung vor dem Wechsel in den Angriffsmodus (18.11.: als Endtafel über der Siegtafel)
	_bestaetigung = EndTafel.new()
	ebene.add_child(_bestaetigung)


func _label(eltern: Control, pos: Vector2, groesse: int, farbe: Color) -> Label:
	var l := Label.new()
	l.position = pos
	l.add_theme_font_size_override("font_size", groesse)
	l.add_theme_color_override("font_color", farbe)
	eltern.add_child(l)
	return l


func _knopf(eltern: Control, x: float, breite: float, aktion: Callable, umschalter: bool) -> Button:
	var b := Button.new()
	b.position = Vector2(x, 4)
	b.size = Vector2(breite, 32)
	b.focus_mode = Control.FOCUS_NONE   # sonst löst die Leertaste den zuletzt geklickten Knopf aus
	b.toggle_mode = umschalter
	b.add_theme_font_size_override("font_size", 15)
	b.pressed.connect(aktion)
	eltern.add_child(b)
	return b


# ------------------------------------------------------------------ 20.11. (Paul): MG-Stellung ausbaubar (Sonde 7)
# wohnt in scripts/mg_stellung.gd (`mg_stellung`); PliPlop 3cK in scripts/turmfeuer.gd.
# Diese vier Weiterleitungen bleiben, weil Einheit, Fabrikmenü und Effekte sie über `spiel` aufrufen.

func mg_werte(z: Vector2i) -> Dictionary:
	return mg_stellung.werte(z)


func mg_reichweite(z: Vector2i) -> float:
	return mg_stellung.reichweite(z)


func mg_feuer(e: Einheit, ziel: Node2D, z: Vector2i) -> float:
	return mg_stellung.feuer(e, ziel, z)


func mg_huelsen_punkte() -> Array:
	return mg_stellung.huelsen_punkte()
