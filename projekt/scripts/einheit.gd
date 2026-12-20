class_name Einheit
extends Node2D
## Eigene Truppe aus einer Fabrik.
## Geht zur nächsten freien Stellung; findet sie keine, geht sie dem Gegner am Boden entgegen.
## Geschossen wird nur fest in der Stellung oder am Boden bei freier Sicht – nie auf dem Weg zur Stellung.

enum Zustand { ZUM_POSTEN, AUF_POSTEN, BODEN, IN_BATTERIE, IM_TURM }   # Stufen v2: IM_TURM = Besatzung eines Formturms

var spiel: Node
var karte: Karte
var daten: Dictionary
var leben := 1.0
var max_leben := 1.0
var zustand := Zustand.BODEN
var posten_zelle := Karte.KEINE
var fabrik_zelle := Karte.KEINE

var _punkte: Array[Vector2] = []   # Wegpunkte in Weltkoordinaten
var _abkling := 0.0
var _plan_in := 0.0
var _posten_check := 1.0           # Sekunden bis zur nächsten Suche nach einer frei gewordenen Stellung
var ausgewaehlt := false           # angeklickt: Reichweite anzeigen
var _marsch_in := 0.0
var _wartet := false               # auf dem Weg zur Stellung: kein sicherer Weg, also abwarten
var _marschziel := Karte.KEINE     # Feld, zu dem diese Bodentruppe marschiert: verlorener Checkpoint oder HQ
var _versatz := Vector2.ZERO       # damit Truppen nicht exakt aufeinander stehen
var _sprite: Figur
var _treffer := 0.0
var faehigkeit := ""               # Stufe-3-Fähigkeit aus der Fabrik
var letztes_ziel: Node2D = null    # Feuerteam: worauf zuletzt geschossen wurde ...
var letzter_schuss := -100.0       # ... und wann (Spielzeit in Sekunden)
var _ft_anlauf := 0.0   # Feuerteam: Anlauf 0..1
var letzte_zielzelle := Vector2i(-99, -99)   # ... und auf welcher Kachel das Ziel stand (Feuerteam zählt je Kachel)
var _ausstehend: Array = []        # Treffer, die erst im Bild mit dem Mündungsblitz fallen ({"t", "ziel", "pos", "muendung", "erster", "minigun"})
var _laser_ziel: Node2D = null
var _laser_zeit := 0.0
var _spiegel_punkt := Vector2.INF   # Schuss über einen Spiegel: dort knickt er ab (INF = direkt)
var _ohne_ziel := 0.0              # Aufräumen: so lange (Sekunden) hat die Truppe in der Stellung kein Ziel mehr
var _anlauf := 0.0                 # Minigun: 0..1
var _bruestung: Sprite2D = null    # neue Grafik: Vorderkante der Stellung vor der Figur


var ist_pilot := false
var ausbaustufe := 0                # Stufe der Fabrik, aus der die Truppe kommt (für das Abzeichen)
var folge: Node2D = null            # Kommandant hat gesammelt: ihm folgen
var sturm_bis := 0.0                # Losschlagen: so lange schneller und rascher feuern
var sturm_ziel := Karte.KEINE       # ... und dorthin stürmen
var klon := false                   # aus der Klonmaschine (wird nicht noch einmal geklont)
var _schutz_rest := 0.0             # Spawnschutz – so lange (Spielsekunden) prallt jeder Schaden ab
var truppe_typ := ""               # Truppenart aus start() (Ringsynergien: Truppenbezug je Art)
var ring_schild := 0.0             # Brakk-Mode, Zeitlupe mit Wallring – Schild (Lebenspunkte) …
var ring_schild_bis := 0           # … bis zu diesem Zeitpunkt (ms, Echtzeit)
var heil_schild := 0.0             # Schild aus dem Heilpuls der Sonde 7 (Lebenspunkte; die Zeit führt FigurSonde)
var entzug_schild := 0.0           # Schild aus dem Entzugspuls – fängt Schaden zuerst ab, bis Rundenende
var puls_schild := 0.0             # Schild aus dem Schutzpuls des Heilturms …
var puls_schild_bis := 0.0         # … bis zu dieser Kampfsekunde
var eil := 1.0                     # Ersatz aus dem Einsatzfunk: so viel schneller läuft er bis auf seinen Platz
var _gefolgt := false
var wach_turm := Karte.KEINE        # Werkschutz eines Truppenturms – nimmt keine Stellung …
var wach_ziel := Karte.KEINE        # … geht nur zu diesem Feld (bedrohter Checkpoint oder zurück zum Turm)
var wach_heim := false
var elite_bild := false              # Befehl 24 – eigenes Elite-Blatt statt Krone und Goldton (BrakkElitebild)
var kampfunfaehig := false         # Nemesis in Befehl 24 – Person bei 0 Leben: liegt bis zur Bergung (nemesis.gd)
var halt := false                   # eine Fähigkeit steuert die Figur (nemesis_faehigkeiten.gd)
# Stufen v2 (stufen_v2.gd) – ohne Experimente bleibt alles leer
var wahl2 := ""                     # Stufe-2-Karte der Fabrik
var angriff_nr := 0                 # Rhythmus, Späher: der wievielte Angriff
var sf_ziel := 0                    # Sperrfeuer: an wem er dranbleibt …
var sf_n := 0                       # … und wie viele Treffer schon
var visier: Node2D = null           # worauf er in diesem Schritt zielt (Verbund: der Turm übernimmt es)
const LASER_TON_SEK := 0.9          # der Dauerstrahl klingt in diesem Takt (Klang ist 1,0 s lang)
const MUENDUNG_HOEHE_HD := 18.0   # Waffenhöhe am Sprite3D (Weltpixel über dem Fuß) – Schüsse beginnen dort
var _laser_takt := 0.0              # Laser: Zeit seit dem letzten gezählten „Angriff“
var _turm_bild := Vector2.ZERO      # Besatzung: so viel ist die Figur im Turm verschoben (0 = nicht drin)

## Farbe des Abzeichens je Stufe-3-Fähigkeit
const ABZEICHEN := {
	"durchschuss": Color("ffd166"), "laser": Color("ff4d5e"), "markierung": Color("ff9f1c"),
	"bollwerk": Color("6fa8ff"), "feuerteam": Color("f4f4f4"), "minigun": Color("ffb347"),
	"abpraller": Color("c77dff"), "brandfeld": Color("ff6a00"), "plasmagel": Color("5dfc8a"),
}


func start(p_spiel: Node, p_karte: Karte, typ: String, p_fabrik: Vector2i, stufe: int = 0, p_faehigkeit: String = "", p_wahl2: String = "") -> void:
	ausbaustufe = 0 if typ == "pilot" else stufe
	ist_pilot = typ == "pilot"
	if ist_pilot:
		p_faehigkeit = ""   # an der Pilotenfabrik stehen dort die Batterie-Pfade, nicht die Fähigkeit der Figur
		p_wahl2 = ""
	truppe_typ = typ
	spiel = p_spiel
	karte = p_karte
	daten = Werte.grafik_einheit(Werte.einheit_daten(typ, stufe, p_faehigkeit, p_wahl2), typ, stufe)
	if bool(spiel.get("brakk_modus")) and not ist_pilot and not (self is Kommandant):
		daten["schaden"] = float(daten["schaden"]) * Werte.BRAKK_TRUPPEN_SCHADEN   # Fabriken sollen neben dem Helden spürbar wirken
	faehigkeit = daten["faehigkeit"]
	wahl2 = str(daten.get("wahl2", ""))
	max_leben = daten["leben"]
	leben = max_leben
	fabrik_zelle = p_fabrik
	position = karte.mitte(p_fabrik)
	_versatz = Vector2(Zufall.von_bis(-10, 10), Zufall.von_bis(-8, 8))
	_sprite = Figur.new()
	add_child(_sprite)
	_sprite.einrichten(daten)
	if bool(daten.get("elite", false)):
		_sprite.scale *= float(Werte.ELITE["groesse"])   # Elite etwas größer
		elite_bild = p_spiel.get("order24") != null and BrakkElitebild.anziehen(_sprite)   # Befehl 24 – Elite-Blatt
		if not elite_bild:
			add_child(Platzhalter.kronen_sprite(float(_sprite.get("_zelle")) * _sprite.scale.y * 0.8 + 2.0))   # Krone
	if Werte.grafik_neu and Werte.NEU_HALTUNG.has(typ):
		# Neue Grafik: in der Stellung kniend bzw. liegend, die Brüstung verdeckt die Beine
		_sprite.setze_haltung(TruppenGrafik.haltung(typ, Werte.NEU_HALTUNG[typ], ausbaustufe, faehigkeit, wahl2))   # je Wahl
		_bruestung = Sprite2D.new()   # (in HD-2D unsichtbar: dort ist die Brüstung ein 3D-Block)
		_bruestung.texture = load(Werte.NEU + WandGrafik.pfad("bruestung"))
		_bruestung.position = Vector2(0, 14)
		_bruestung.visible = false
		add_child(_bruestung)

	schutz_geben()
	_suche_posten()


## Spawnschutz für frisch produzierte und wiederaufgestandene Truppen (nicht im Brakk-Mode).
## Er endet nach Werte.SPAWNSCHUTZ_SEK oder sobald der erste eigene Treffer sitzt. Gegner behalten ihr Ziel.
func schutz_geben() -> void:
	_schutz_rest = 0.0 if spiel.brakk_modus else Werte.SPAWNSCHUTZ_SEK
	_ausstehend.clear()   # nach dem Aufstehen: kein Treffer mehr aus dem Angriff von davor (er nähme den Schutz sofort)


## Nächste Stellung wählen und sich auf den Weg machen – oder am Boden kämpfen, wenn keine frei ist.
func _suche_posten() -> void:
	var hier := karte.zelle_bei(position)
	var fund := karte.finde_posten(hier, self)
	if spiel.order24 != null and not spiel.order24.darf_in_stellung(self):
		fund = {}   # Order 24 – nur ein Teil besetzt Stellungen, Jäger nie
	if wach_turm != Karte.KEINE:
		fund = {}   # Werkschutz bleibt Bodentruppe
	if spiel.im_endkampf() and not ist_pilot and not spiel.endkampf_stellung_frei(self):
		fund = {}   # letzte Runde: nur die zusätzlichen Truppen greifen an, die normale Besatzung bleibt in den Stellungen (17.11.)
	var zum_turm := false
	if faehigkeit == "besatzung" and not ist_pilot and wach_turm == Karte.KEINE:
		var platz: Dictionary = spiel.stufenwerk.turm_platz(self)   # ein zugewiesener freier Turm geht vor
		if not platz.is_empty():
			fund = platz
			zum_turm = true
	_punkte.clear()
	if fund.is_empty():
		zustand = Zustand.BODEN
		posten_zelle = Karte.KEINE
		if not karte.ist_frei(hier):
			# erst aus der Fabrik heraustreten
			for raus: Vector2i in karte.ausgang(hier):
				_punkte.append(karte.mitte(raus) + _versatz)
		return
	zustand = Zustand.ZUM_POSTEN
	posten_zelle = fund["wall"]
	var zur_batterie := karte.inhalt(posten_zelle) == Karte.BATTERIE
	var bisher: Einheit = null
	if zur_batterie:
		if not karte.besatzung.has(posten_zelle):
			karte.besatzung[posten_zelle] = []
		if fund.has("statt"):
			# Platz von einer Einheit übernehmen, die noch weiter weg ist
			bisher = fund["statt"]
			(karte.besatzung[posten_zelle] as Array).erase(bisher)
		(karte.besatzung[posten_zelle] as Array).append(self)
	elif zum_turm:
		spiel.stufenwerk.belege_turm(posten_zelle, self)
	elif fund.has("platz2"):
		karte.posten2[posten_zelle] = self
	else:
		bisher = karte.posten.get(posten_zelle)
		karte.posten[posten_zelle] = self
	var weg: Array[Vector2i] = fund["weg"]
	for i in weg.size():
		# letzter Punkt = oben in der Stellung bzw. mitten in der Batterie, ohne Versatz
		var oben := Vector2.ZERO if zur_batterie else Vector2(0, -12)
		_punkte.append(karte.mitte(weg[i]) + (_versatz if i < weg.size() - 1 else oben))
	if is_instance_valid(bisher) and bisher != self:
		bisher.verdraengt()


## Rückstoßdüse: geht weder in Stellung noch Turm (auch Truppen, die vor dem Kauf aus der Fabrik kamen).
func ohne_stellung() -> bool:
	return wahl2 == "rueckstoss" or str((spiel.fabriken.get(fabrik_zelle, {}) as Dictionary).get("wahl2", "")) == "rueckstoss"


## Drang in die Stellung dieser Truppe (Werte.STELLUNG_DRANG).
func _drang() -> Dictionary:
	var b := str(daten.get("blatt", ""))
	for id: String in Werte.STELLUNG_DRANG:
		if id in b:
			return Werte.STELLUNG_DRANG[id]
	return {}


## Führt der restliche Weg zur Stellung an Gegnern vorbei? Dann einen sicheren Umweg nehmen – oder warten.
## je nach Truppe kleinerer Gefahrenkreis (Scharfschütze gar keiner); kurz vor der Stellung wird immer gegangen.
func _pruefe_weg_zur_stellung() -> void:
	var radius := float(_drang().get("gefahr", Werte.GEFAHR_RADIUS))
	if radius <= 0.0 or (_punkte.size() <= Werte.STELLUNG_TROTZDEM_FELDER and not _wartet):
		_wartet = false
		return
	var gefahr: Dictionary = spiel.gefahrenzellen(radius)
	var bedroht := false
	for i in _punkte.size() - 1:   # der letzte Punkt ist die Stellung selbst
		if gefahr.has(karte.zelle_bei(_punkte[i])):
			bedroht = true
			break
	if not bedroht and not _wartet:
		return
	var hier := karte.zelle_bei(position)
	var weg := karte.sicherer_weg_auf_wall(hier, posten_zelle, gefahr)
	var vorher := _wartet
	_wartet = weg.is_empty()
	if _wartet:
		if not vorher:
			_punkte.clear()   # der alte Weg führt durch die Gefahr
		return
	var zur_batterie := karte.inhalt(posten_zelle) == Karte.BATTERIE
	_punkte.clear()
	for i in weg.size():
		if i == 0 and weg[i] == hier and weg.size() > 1:
			continue   # das eigene Feld
		var oben := Vector2.ZERO if zur_batterie else Vector2(0, -12)
		_punkte.append(karte.mitte(weg[i]) + (_versatz if i < weg.size() - 1 else oben))


## Ist diese Einheit noch zu ihrer Stellung unterwegs und hat dabei mehr als `felder` Felder vor sich?
func unterwegs_weiter_als(felder: int) -> bool:
	return zustand == Zustand.ZUM_POSTEN and _punkte.size() > felder


func rest_punkte() -> int:
	return _punkte.size()


## Eine nähere Einheit hat die Stellung übernommen: neue suchen.
func verdraengt() -> void:
	posten_zelle = Karte.KEINE
	_suche_posten()


func am_boden() -> bool:
	return zustand == Zustand.ZUM_POSTEN or zustand == Zustand.BODEN


## Kampftruppe am Boden (kein Pilot)? Ziel für Flächentreffer auf Haufen.
func bodentruppe() -> bool:
	return am_boden() and not ist_pilot


func in_stellung() -> bool:
	return zustand == Zustand.AUF_POSTEN


## Besatzung eines MG-Nests (Sonde 7) – wird nicht gezeichnet, das Nest zeigt einen Besetzt-Punkt.
var _war_im_nest := false

func im_nest() -> bool:
	return zustand == Zustand.AUF_POSTEN and Werte.mg_stellung()


## Sitzt die Einheit in einer Batterie? Dann ist sie unsichtbar, schießt nicht selbst und kann nicht getroffen werden.
## Als Besatzung im Formturm gilt dasselbe Unverwundbare (sie ist aber zu sehen und schießt).
func in_batterie() -> bool:
	return zustand == Zustand.IN_BATTERIE or zustand == Zustand.IM_TURM


func im_turm() -> bool:
	return zustand == Zustand.IM_TURM


## Schießt von oben (Stellung oder Turm): über den eigenen Wall hinweg.
func auf_wall() -> bool:
	return zustand == Zustand.AUF_POSTEN or zustand == Zustand.IM_TURM


func _in_den_turm() -> void:
	zustand = Zustand.IM_TURM
	_turm_bild = Vector2(13, -22)   # seitlich oben auf dem Turm
	_sprite.position += _turm_bild
	_sprite.scale *= 0.75
	_sprite.z_index = 1             # vor dem Turmbild
	_sprite.visible = false         # im Turm unsichtbar, darüber ihr Hologramm (stufen_zeichen.gd)


## Aus dem Turm (oder auf dem Weg dorthin umentschieden): Platz freigeben.
func _turm_frei() -> void:
	if faehigkeit != "besatzung":
		return
	spiel.stufenwerk.verlasse_turm(posten_zelle, self)
	if _turm_bild != Vector2.ZERO:
		_sprite.position -= _turm_bild
		_sprite.scale /= 0.75
		_sprite.z_index = 0
		_sprite.visible = true
		_turm_bild = Vector2.ZERO


func _physics_process(_takt: float) -> void:
	var delta := Werte.sim_schritt()   # 9a: feste Schrittweite, unabhaengig von Tempo und Bildrate
	if im_nest():
		visible = false   # im MG-Nest sieht man nur das Nest, nicht die Besatzung
	elif _war_im_nest:
		visible = true
	_war_im_nest = im_nest()
	if _bruestung != null:
		var oben := zustand == Zustand.AUF_POSTEN
		_sprite.haltung(oben)
		_bruestung.visible = oben and not Werte.grafik_hd
	if not spiel.im_kampf():
		return
	if kampfunfaehig or halt:
		return   # Nemesis – kampfunfähig (wartet auf den Beam) bzw. eine Fähigkeit läuft
	visier = null
	_abkling -= delta
	_treffer -= delta
	if not _ausstehend.is_empty():
		_ausstehende_treffer(delta)
	_sprite.modulate = (Color(1, 0.86, 0.84) if Werte.grafik_neu else Color(1, 0.55, 0.55)) if _treffer > 0.0 else (Color(0.85, 0.75, 1.0) if sturm_bis > 0.0 else (Werte.ELITE["farbe"] as Color if bool(daten.get("elite", false)) and not elite_bild else Color.WHITE))   # Elite golden (1.12.: mit Elite-Blatt ohne Tönung)
	if _schutz_rest > 0.0:
		_schutz_rest -= delta   # zu sehen ist davon nichts
	if ausgewaehlt:
		queue_redraw()
	if sturm_bis > 0.0:
		sturm_bis -= delta
	if is_instance_valid(folge) or (sturm_bis > 0.0 and sturm_ziel != Karte.KEINE):
		_folgen(delta)
		return
	if _gefolgt:
		# Sammeln/Losschlagen vorbei: wieder selbst entscheiden
		_gefolgt = false
		folge = null
		sturm_ziel = Karte.KEINE
		zustand = Zustand.BODEN
		_punkte.clear()
		_suche_posten()

	match zustand:
		Zustand.ZUM_POSTEN:
			if spiel.ist_einnehmer(self):
				# Ein verlorener Checkpoint geht vor: die Stellung freigeben und ihn zurückholen
				_turm_frei()
				if karte.posten.get(posten_zelle) == self:
					karte.posten.erase(posten_zelle)
				posten_zelle = Karte.KEINE
				_wartet = false
				_punkte.clear()
				zustand = Zustand.BODEN
				return
			if not ist_pilot and spiel.aufraeumen():
				# Rundenende, nichts kommt mehr nach: nicht mehr in die Stellung, sondern den Übrigen hinterher
				_turm_frei()
				if karte.posten.get(posten_zelle) == self:
					karte.posten.erase(posten_zelle)
				posten_zelle = Karte.KEINE
				_wartet = false
				_punkte.clear()
				zustand = Zustand.BODEN
				return
			if faehigkeit == "besatzung" and spiel.stufenwerk.tuerme.get(posten_zelle) == self and not spiel.stufenwerk.turm_besetzbar(posten_zelle):
				posten_verloren()   # der Turm ist weg, bevor sie drin war
				return
			if _im_tor():
				_gehe(delta)   # im Tor wird nicht angehalten: erst ganz hindurch
				return
			# Unterwegs zur Stellung nur stehen bleiben und schießen, wenn ein Gegner wirklich nah ist (16.11., Paul: die
			# Scharfschützen blieben mit ihrer großen Reichweite sonst unten stehen und kamen nie in die Stellung). Die
			# letzten Felder bis zur Stellung werden immer gegangen.
			if karte.ist_begehbar(karte.zelle_bei(position)) and _punkte.size() > Werte.STELLUNG_DURCHGEHEN_FELDER:
				var nah_weite: float = minf(float(daten["reichweite"]), float(_drang().get("nahwehr", Werte.STELLUNG_NAHWEHR_FELDER))) * Werte.ZELLE
				var gegner_nah: Gegner = spiel.gegner_in_reichweite(position, nah_weite, true, Karte.KEINE, spiel.zielmodus(fabrik_zelle))
				if gegner_nah != null:
					_sprite.bewegt(false)
					_feuere_auf(gegner_nah)
					return
			# ... und nicht durch Gegner hindurchlaufen: sicheren Weg suchen oder warten.
			_plan_in -= delta
			if _plan_in <= 0.0:
				_plan_in = 0.4
				_pruefe_weg_zur_stellung()
			if _wartet:
				# Kein sicherer Weg zur Stellung: nicht herumstehen, sondern solange am Boden mitkämpfen.
				if daten.get("pilot", false):
					_sprite.bewegt(false)
					return
				_marsch_in -= delta
				if _marsch_in <= 0.0:
					_marsch_in = 0.3
					_waehle_marschziel()
				_gehe(delta)
				return
			if _gehe(delta):
				if karte.inhalt(posten_zelle) == Karte.BATTERIE:
					zustand = Zustand.IN_BATTERIE
					_sprite.visible = false
				elif faehigkeit == "besatzung" and karte.ausbau.get(posten_zelle, Karte.FREI) == Karte.TURM:
					_in_den_turm()
				else:
					zustand = Zustand.AUF_POSTEN
				eil = 1.0
		Zustand.IN_BATTERIE:
			pass   # die Batterie feuert (siehe main.gd)
		Zustand.IM_TURM:
			if not spiel.stufenwerk.turm_besetzbar(posten_zelle):
				posten_verloren()   # Turm abgerissen oder gesprengt: sie steigt aus
				return
			_sprite.bewegt(false)
			# Die Besatzung schießt nicht mehr selbst – ihre Wirkungen gehen auf den Turm
			# über (stufen_v2.gd turm_mod, turmfeuer.gd). Sie sitzt nur unverwundbar drin.
			visier = null
		Zustand.AUF_POSTEN:
			# Von oben: mehr Reichweite und Schuss über das eigene Wallstück hinweg. Fremde Erdwälle versperren die Sicht.
			var weite: float = (daten["reichweite"] + karte.posten_bonus(posten_zelle, daten) + float(get_meta("wall_reichweite", 0.0))) * Werte.ZELLE   # Nemesis – Mauerkletterer +1,5
			if im_nest() and spiel.mg_stellung.stoss_an():
				weite = spiel.mg_reichweite(posten_zelle) * Werte.ZELLE   # das MG-Nest zielt mit seiner eigenen Reichweite
			_sprite.bewegt(false)
			# Alle Gegner weg, aber ein Checkpoint ist noch verloren: Die nächste Truppe verlässt dafür ihre Stellung.
			_posten_check -= delta
			if _posten_check <= 0.0:
				_posten_check = 0.5
				if faehigkeit == "besatzung" and not spiel.stufenwerk.turm_platz(self).is_empty():
					if karte.posten.get(posten_zelle) == self:   # ein Turm-Platz ist frei – nachrücken
						karte.posten.erase(posten_zelle)
					_suche_posten()
					return
				if spiel.raeumen():
					for i in karte.checkpoints.size():
						if karte.cp_feind[i] and spiel.darf_checkpoint_holen(self, karte.checkpoints[i]):
							if karte.posten.get(posten_zelle) == self:
								karte.posten.erase(posten_zelle)
							posten_zelle = Karte.KEINE
							zustand = Zustand.BODEN
							_waehle_marschziel()
							return
			var oben_ziel: Node2D = spiel.gegner_in_reichweite(position, weite, false, posten_zelle, spiel.zielmodus(fabrik_zelle))
			if faehigkeit == "markierung" and not (spiel.order24 != null and spiel.order24.stellungen.besetzt(self)):
				# Zielmarkierung: das stärkste Ziel der ganzen Karte, ohne Reichweiten- und Sichtgrenze
				var staerkster: Gegner = spiel.staerkster_gegner()
				if staerkster != null:
					oben_ziel = staerkster
			if faehigkeit != "markierung" and Werte.stufen_aktiv():
				var leit: Gegner = spiel.stufenwerk.leitziel(posten_zelle, position, weite)   # Feuerleitung im Turm daneben
				if leit != null:
					oben_ziel = leit
			if im_nest():
				oben_ziel = spiel.mg_stellung.nest_ziel(self, posten_zelle, weite, oben_ziel)   # Scharfschütze im Nest – zähestes Ziel
			if oben_ziel == null:
				oben_ziel = spiel.zonenbau_in_reichweite(position, weite, false, posten_zelle)
			# Aufräumen: Nichts kommt mehr nach und von hier oben ist kein Ziel zu treffen – absteigen und hinterher.
			if oben_ziel == null and spiel.aufraeumen():
				_ohne_ziel += delta
				if _ohne_ziel >= 1.5 and spiel.darf_absteigen(self):
					_ohne_ziel = 0.0
					if karte.posten.get(posten_zelle) == self:
						karte.posten.erase(posten_zelle)
					posten_zelle = Karte.KEINE
					zustand = Zustand.BODEN
					_waehle_marschziel()
					return
			else:
				_ohne_ziel = 0.0
			_feuere_auf(oben_ziel)
		Zustand.BODEN:
			if not karte.ist_begehbar(karte.zelle_bei(position)):
				if _punkte.is_empty():
					# steht noch in der Fabrik (oder auf einem Wall) und hat keinen Weg mehr: auf das nächste freie Feld treten,
					# sonst bleibt sie für immer stehen
					for raus: Vector2i in karte.ausgang(karte.zelle_bei(position)):
						_punkte.append(karte.mitte(raus) + _versatz)
				_gehe(delta)   # noch in der Fabrik: erst heraustreten, dann kämpfen
				return
			if _im_tor():
				_gehe(delta)   # im Tor wird nicht angehalten und nicht umgeplant: erst ganz hindurch, dann neu entscheiden
				return
			# Nachrücken: Ist eine Stellung frei geworden (oder näher als für den, der dorthin unterwegs ist)?
			_posten_check -= delta
			if _posten_check <= 0.0 and not spiel.ist_einnehmer(self) and (ist_pilot or not spiel.aufraeumen()):   # Checkpoint zurückholen und Aufräumen gehen vor
				_posten_check = 1.0
				if (ist_pilot or not spiel.im_endkampf() or spiel.endkampf_stellung_frei(self)) and (spiel.order24 == null or spiel.order24.darf_in_stellung(self)) and (not karte.finde_posten(karte.zelle_bei(position), self).is_empty() or (faehigkeit == "besatzung" and not spiel.stufenwerk.turm_platz(self).is_empty())):   # Befehl 24 – Jäger, Pilot und Begleiter bleiben unten
					_marschziel = Karte.KEINE
					_suche_posten()
					return
			if daten.get("pilot", false):
				_repariere(delta)   # Piloten kämpfen nicht: Reserve wartet an der Fabrik – oder repariert, was ausgefallen ist
				return
			# 1) Wer schießen kann, bleibt stehen und schießt. Das geht immer vor – es wird nicht blind weitergelaufen.
			var weite: float = (daten["reichweite"] + _hoehe()) * Werte.ZELLE   # Anhöhe
			var ziel: Node2D = spiel.gegner_in_reichweite(position, weite, true, Karte.KEINE, spiel.zielmodus(fabrik_zelle))
			if ziel == null:
				ziel = spiel.zonenbau_in_reichweite(position, weite, true)
			_spiegel_punkt = Vector2.INF
			if ziel == null:
				# Spiegel: um die Ecke schießen (nur Bodentruppen)
				var ueber: Dictionary = spiel.ziel_ueber_spiegel(position, weite)
				if not ueber.is_empty():
					ziel = ueber["ziel"]
					_spiegel_punkt = ueber["spiegel"]
			if ziel != null and spiel.order24 != null and spiel.order24.haelt_feuer(ziel):
				ziel = null   # Befehl 24 – Herausforderung: am Boden schießt nur er auf Brakk
			var drueckt: bool = (spiel.im_endkampf() or (spiel.order24 != null and spiel.order24.drueckt(self))) and karte.zelle_bei(position) != _marschziel and _marschziel != Karte.KEINE   # Nemesis-Taktik – im Gehen schießen
			var zieht: bool = spiel.order24 != null and spiel.order24.zieht_zurueck(self)   # Befehl 24 – Rückzug vor dem Boss: schießen, aber nie stehen bleiben
			if ziel != null and (zieht or (drueckt and (ziel is Zonenbau or position.distance_to(ziel.position) > Werte.ENDKAMPF_ABSTAND * Werte.ZELLE))):
				# Letzte Runde: im Gehen schießen und weiter auf das eigene Feld in der Zone vorrücken – stehen bleibt nur,
				# wem ein Gegner zu nah kommt. Sonst stapeln sich alle am ersten Feld mit Schussweite.
				_feuere_auf(ziel)
			elif ziel != null:
				_sprite.bewegt(false)
				_feuere_auf(ziel)
				return
			# 2) Sonst ein Ziel wählen und hingehen.
			_plan_in -= delta
			if _plan_in <= 0.0:
				_plan_in = 0.3
				_waehle_marschziel()
			_gehe(delta)


## Steckt die Truppe gerade in einem Tor und hat noch Weg vor sich? Dann läuft sie erst hindurch
## (auch durch mehrere Tore hintereinander), statt mittendrin stehen zu bleiben oder umzudrehen.
func _im_tor() -> bool:
	return not _punkte.is_empty() and karte.ist_tor(karte.zelle_bei(position))


## Wohin geht eine Bodentruppe, wenn sie gerade nichts beschießen kann?
##   a) zu einem verlorenen Checkpoint – aber nur, wenn dort gerade kein Gegner in der Nähe ist
##   b) in der letzten Runde zum HQ des Gegners
##   c) sonst der Spitze des Gegners auf der Hauptlinie entgegen, erst danach zu Gegnern abseits davon
func _waehle_marschziel() -> void:
	var hier := karte.zelle_bei(position)
	_marschziel = Karte.KEINE
	if wach_turm != Karte.KEINE:
		# Werkschutz – nur zum bedrohten Checkpoint oder zurück zum Turm, nie dem Gegner hinterher
		if wach_ziel != Karte.KEINE:
			_marschziel = wach_ziel
			if hier != wach_ziel:
				_plane_zur_zelle(wach_ziel)
		return
	if spiel.order24 != null:
		# Order 24 – nur Jäger und Vorstoß laufen; alle anderen bleiben, wo sie sind (schießen nur auf Sicht)
		var o24_ziel: Vector2i = spiel.order24.marschziel(self)
		if o24_ziel != Karte.KEINE:
			_marschziel = o24_ziel
			if hier != o24_ziel:
				_plane_zur_zelle(o24_ziel)
		return
	# Jeder verlorene Checkpoint bekommt seine eigene Truppe: alle durchgehen, nicht nur den nächsten.
	# Nur die zugeteilte Truppe geht. Steht sie schon auf dem Checkpoint, bleibt sie dort, auch wenn Gegner näher kommen.
	var cp := Karte.KEINE
	for i in karte.checkpoints.size():
		var c: Vector2i = karte.checkpoints[i]
		if karte.cp_feind[i] and spiel.darf_checkpoint_holen(self, c) and (hier == c or spiel.ist_ruhig(karte.mitte(c), Werte.CHECKPOINT_RUHE * Werte.ZELLE)):
			cp = c
			break
	if cp != Karte.KEINE:
		_marschziel = cp
	elif spiel.im_endkampf():
		# durchs Schild auf das eigene Feld in der Zone
		var feld: Vector2i = spiel.angriffsfeld(self)
		if hier == feld or not karte.einheiten_weg(hier, feld).is_empty():
			_marschziel = feld
		else:
			spiel.gib_angriffsfeld_frei(self)
	if _marschziel != Karte.KEINE:
		if hier != _marschziel:
			_plane_zur_zelle(_marschziel)
		return
	# Entgegenlaufen, nie hinterher: ein Feld auf dem Weg eines Gegners, an dem diese Truppe vor ihm ankommt.
	# Wer schon durch ist und nicht mehr abzufangen, gehört den Stellungen, Türmen und Batterien weiter hinten.
	var grenze := Werte.ZONE_SPALTEN + Werte.ZONE_ABSTAND
	for c: Vector2i in karte.checkpoints:
		grenze = mini(grenze, c.x)
	var abfang: Vector2i = spiel.abfangfeld(self)
	if abfang != Karte.KEINE:
		_marschziel = abfang
		if hier != abfang:
			_plane_zur_zelle(abfang)
		return
	if spiel.aufraeumen():
		# Rundenende: Wer nicht mehr abzufangen ist, wird jetzt doch verfolgt – es kommt ja nichts mehr nach.
		var jagd: Vector2i = spiel.jagdziel(self)
		if jagd != Karte.KEINE:
			_marschziel = jagd
			if hier != jagd:
				_plane_zur_zelle(jagd)
			return
	if hier.x < grenze and not spiel.im_endkampf():
		# zu weit vorn: zurück hinter die Linie, auf das nächste freie Feld
		var bestes := Karte.KEINE
		for y in Werte.ZEILEN:
			var z := Vector2i(grenze, y)
			if karte.ist_frei(z) and (bestes == Karte.KEINE or absi(y - hier.y) < absi(bestes.y - hier.y)):
				bestes = z
		if bestes != Karte.KEINE:
			_plane_zur_zelle(bestes)


func marschziel() -> Vector2i:
	return _marschziel if zustand == Zustand.BODEN or _wartet else Karte.KEINE


var _rep_ziel := Karte.KEINE
var _rep_neben := Karte.KEINE
var _rep_zeit := 0.0
var _rep_suche := 0.0

## Reservepilot: zum nächsten ausgefallenen Gebäude oder lahmen Turm laufen und es in Werte.REPARATUR_SEK reparieren.
func _repariere(delta: float) -> void:
	if _rep_ziel != Karte.KEINE and not spiel.ist_kaputt(_rep_ziel):
		_rep_ziel = Karte.KEINE
		_rep_zeit = 0.0
		queue_redraw()
	if _rep_ziel == Karte.KEINE:
		_rep_suche -= delta
		if _rep_suche <= 0.0:
			_rep_suche = 1.0
			var fund: Dictionary = spiel.reparaturziel(self)
			if not fund.is_empty():
				_rep_ziel = fund["z"]
				_rep_neben = fund["neben"]
				_plane_zur_zelle(_rep_neben)
		if _rep_ziel == Karte.KEINE:
			_gehe(delta)
			return
	if not _gehe(delta) and karte.zelle_bei(position) != _rep_neben:
		return
	if karte.zelle_bei(position) != _rep_neben:
		_rep_ziel = Karte.KEINE   # Weg versperrt: neu suchen
		return
	_sprite.bewegt(false)
	_rep_zeit += delta
	queue_redraw()
	var rep_sek: float = spiel.order24.wf("pilot_reparatur") if spiel.order24 != null else Werte.REPARATUR_SEK   # Befehl 24
	if _rep_zeit >= rep_sek:
		spiel.repariere(_rep_ziel)
		_rep_ziel = Karte.KEINE
		_rep_zeit = 0.0


## `ziel` ist ein Gegner oder (in der letzten Runde) ein Gebäude in der Zone.
func _feuere_auf(ziel: Node2D) -> void:
	spiel.schadensquelle = "fabrik:%d,%d" % [fabrik_zelle.x, fabrik_zelle.y]   # Schadensliste: alles von hier zählt für die Fabrik
	spiel.schuetze = self   # für den Erfolg „Einsamer Posten“
	spiel.schuss_herkunft = position
	visier = ziel
	if zustand == Zustand.AUF_POSTEN and Werte.mg_stellung():
		# MG-Stellung – das Nest schießt mit seinen eigenen Werten, die Truppe ist nur Besatzung
		_laser_ziel = null
		karte.ruecke_auf(posten_zelle)
		if ziel == null or _abkling > 0.0:
			return
		var p: float = spiel.mg_feuer(self, ziel, posten_zelle)
		if p > 0.0:
			_schutz_rest = 0.0
			_abkling = p
			letztes_ziel = ziel
			letzter_schuss = spiel.spielzeit()
			_sprite.flip_h = ziel.position.x < position.x
			_sprite.angriff(minf(p, float(daten["angriff_dauer"])))
		return
	# Im Rauch sieht die Einheit nichts – außer mit Klarsicht (Scharfschütze ab Stufe 2) oder auf ein markiertes Ziel.
	var blind: bool = spiel.im_rauch(position) and not daten.get("klarsicht", false) and not (in_stellung() and spiel.peilung(posten_zelle)) and not (ziel is Gegner and (ziel as Gegner).markiert > 0.0)
	if ziel == null or blind:
		# Minigun: Rauch stoppt den Anlauf sofort, ohne Ziel läuft sie langsam aus
		_anlauf = 0.0 if ziel != null else maxf(0.0, _anlauf - 0.4 * Werte.sim_schritt())
		_laser_ziel = null
		visier = null
		return   # im Rauch sieht die Einheit nichts
	_sprite.flip_h = ziel.position.x < position.x
	var farbe := Color(daten["schussfarbe"])
	var muendung := position + Vector2(18 * (-1 if _sprite.flip_h else 1), -10)
	var bild_m := _bild_muendung()   # Schüsse im Bild aus der Mündung (HD-2D: in Höhe der Waffe)
	var oben := auf_wall()
	if _spiegel_punkt != Vector2.INF and not oben:
		# über den Spiegel: erst zum Spiegel, von dort weiter zum Ziel
		if faehigkeit == "laser":
			spiel.strahl(bild_m, _spiegel_punkt, Color(1.0, 0.35, 0.3), 2.0)
		elif _abkling <= 0.0:
			spiel.schuss(bild_m, _spiegel_punkt, farbe, wahl2)
		muendung = _spiegel_punkt
		bild_m = _spiegel_punkt

	# Laserstrahl: kein Einzelschuss, sondern Dauerschaden, der am selben Ziel anwächst
	if faehigkeit == "laser" and ziel is Gegner:
		var dt := Werte.sim_schritt()
		if ziel != _laser_ziel:
			_laser_ziel = ziel
			_laser_zeit = 0.0
		if fmod(_laser_zeit, LASER_TON_SEK) < dt:
			Ton.am_ort(spiel, "laser", position)   # Dauerstrahl – Klang beim Ansetzen und dann im Takt
		_laser_zeit += dt
		var faktor := minf(Werte.LASER_HOECHST, 1.0 + Werte.LASER_ANSTIEG * _laser_zeit)
		spiel.strahl(bild_m, ziel.position + Vector2(0, 2), Color(1.0, 0.35, 0.3), 2.0 + faktor)
		_sprite.angriff(0.3)
		_schutz_rest = 0.0
		if wahl2 == "":
			(ziel as Gegner).nimm_schaden(float(daten["schaden"]) / float(daten["abklingzeit"]) * faktor * dt, true)
			return
		spiel.stufenwerk.beginne(self)
		(ziel as Gegner).nimm_schaden(float(daten["schaden"]) / float(daten["abklingzeit"]) * faktor * dt, true)
		spiel.stufenwerk.beende()
		_laser_takt += dt
		if _laser_takt >= float(daten["abklingzeit"]):   # Rhythmus, Kaliber, Späher zählen in Pausen-Takten
			_laser_takt -= float(daten["abklingzeit"])
			if not (ziel as Gegner)._tot:
				spiel.stufenwerk.laser_angriff(self, ziel as Gegner, float(daten["schaden"]) * faktor)
		return

	if _abkling > 0.0:
		return
	var pause: float = daten["abklingzeit"]
	if faehigkeit == "feuerteam":
		# je mehr Feuerteam-Schützen gerade Gegner auf derselben Kachel beschießen, desto kürzer die Pause –
		# der Bonus baut sich über einige Schüsse auf (Anlauf) und verfällt bei einer Feuerpause
		var mit: int = spiel.mitschuetzen(self, ziel)
		if spiel.spielzeit() - letzter_schuss > Werte.FEUERTEAM_PAUSE_VERFALL:
			_ft_anlauf = 0.0
		if mit > 0:
			_ft_anlauf = minf(1.0, _ft_anlauf + Werte.FEUERTEAM_ANLAUF_JE_SCHUSS)
		else:
			_ft_anlauf = maxf(0.0, _ft_anlauf - Werte.FEUERTEAM_ANLAUF_JE_SCHUSS)
		var voll := maxf(Werte.FEUERTEAM_HOECHST, 1.0 - Werte.FEUERTEAM_JE_MITSCHUETZE * mit)
		pause *= lerpf(1.0, voll, _ft_anlauf)
	elif faehigkeit == "minigun" and oben:
		pause = Werte.MINIGUN_ABKLING * lerpf(1.0, Werte.MINIGUN_SCHNELLSTE, _anlauf)
		_anlauf = minf(1.0, _anlauf + Werte.MINIGUN_JE_SCHUSS)
	elif faehigkeit == "markierung" and oben:
		pause *= Werte.MARKIERUNG_ABKLING
	if zustand == Zustand.AUF_POSTEN:
		pause *= spiel.funk_faktor(posten_zelle)   # Funkturm in der Nähe: schneller feuern
	elif zustand == Zustand.BODEN and not karte.turm_wahl2.is_empty():
		pause *= spiel.turm_pfade.boden_faktor(self)   # Bodenkanal
	if zustand == Zustand.AUF_POSTEN:
		if Werte.stufen_aktiv():
			pause *= spiel.stufenwerk.leit_takt(posten_zelle)   # Feuerleitung im Turm daneben
	if wahl2 == "feuerleitung" and spiel.stufenwerk.verbund_turm(self) != Karte.KEINE:
		pause /= Werte.FEUERLEITUNG_TAKT
	if sturm_bis > 0.0:
		pause *= float(Werte.KOMMANDANT["sturm_feuer"])   # Losschlagen: rascher feuern
	pause /= spiel.held_aura.truppen_tempo(self)
	pause *= spiel.namhaft.takt_faktor(self)   # Namhafter in der Nähe, Elite-Bollwerk
	if spiel.elitewellen.wirkt("schall", position):
		pause /= Werte.SCHALL_TAKT   # Schall-Granate – seltener feuern
	var ego_v: Variant = spiel.get("ego")
	if ego_v != null and is_instance_valid(ego_v):
		pause *= (ego_v as EgoModus).truppen_takt(self)   # Truppenbezug des Helden
	_abkling = pause
	if zustand == Zustand.IM_TURM:
		spiel.stufenwerk._zaehle("besatzung_schuss")
	letztes_ziel = ziel
	letzter_schuss = spiel.spielzeit()
	letzte_zielzelle = spiel.karte.zelle_bei(ziel.position)
	Ton.am_ort(spiel, "minigun" if faehigkeit == "minigun" and oben else Ton.fuer_truppe(daten, truppe_typ), position, Ton.fuer_truppe(daten, truppe_typ))
	_sprite.angriff(pause)
	# Stufen v2: Angriffe zählen – jeder 5. betäubt (Späher), jeder 4. löst doppelt aus (Rhythmus)
	var stun := false
	var doppelt := false
	if wahl2 != "":
		angriff_nr += 1
		stun = wahl2 == "spaeher" and angriff_nr % Werte.SPAEHER_JEDER == 0
		doppelt = wahl2 == "rhythmus" and angriff_nr % Werte.RHYTHMUS_JEDER == 0
		if doppelt:
			spiel.stufenwerk.blitz("doppel", bild_m, 0.35)
			spiel.stufenwerk._zaehle("rhythmus")

	var ansage: bool = spiel.order24 != null and spiel.order24.stellungen.mit_ansage(self, ziel)   # Befehl 24 – erst der Laserpunkt, dann der Schuss
	if faehigkeit == "markierung" and oben and ziel is Gegner and not ansage:
		_markiere(ziel as Gegner, bild_m, stun)
		if doppelt:
			_ausstehend.append({"t": Werte.RHYTHMUS_NACHSCHUSS_SEK, "art": "marke", "ziel": ziel, "muendung": bild_m})
		return
	if (faehigkeit == "durchschuss" or spiel.namhaft.durchschlag(self)) and ziel is Gegner and not ansage:   # Elite-Phantomschütze
		var linie_start := muendung if _spiegel_punkt != Vector2.INF and not oben else position
		var richtung := (ziel.position - linie_start).normalized()
		_durchschuss(linie_start, richtung, bild_m, farbe, stun)
		if doppelt:
			_ausstehend.append({"t": Werte.RHYTHMUS_NACHSCHUSS_SEK, "art": "linie", "start": linie_start, "richtung": richtung, "muendung": bild_m})
		return
	# Treffer im Takt der Animation – je Mündungsblitz (Werte: schuss_bilder) einer.
	# Die Minigun zeigt vorerst nur den ersten Blitz und trifft einmal.
	var minigun := faehigkeit == "minigun" and oben
	var bilder: Array = daten.get("schuss_bilder", [0])
	if minigun or (faehigkeit == "plasmagel" and oben):
		bilder = [bilder[0]]   # Plasmagel aus der Stellung: ein Gelschuss statt zwei Flächentreffer
	var dauer := minf(float(daten["angriff_dauer"]), pause)
	var n_bilder := float(daten["bilder"][2])
	var start := muendung if _spiegel_punkt != Vector2.INF and not oben else position + Vector2(0, -10)
	for i in bilder.size():
		var e := {"t": float(bilder[i]) / n_bilder * dauer, "ziel": ziel, "pos": ziel.position,
			"muendung": muendung, "bild": bild_m, "start": start, "erster": i == 0, "minigun": minigun,
			"flaeche": daten.has("flaeche") and ziel is Gegner}
		if stun:
			e["stun"] = true
		if e["t"] <= 0.0:
			_treffe(e)
		else:
			_ausstehend.append(e)
		if doppelt:
			var zweit := e.duplicate()
			zweit["t"] = float(e["t"]) + Werte.RHYTHMUS_NACHSCHUSS_SEK
			zweit["erster"] = false
			_ausstehend.append(zweit)


## Vorgabe Paul: Projektile aus der Mündung – Mündung im Bild – 18 px vor, 10 px über dem Fuß wie bisher in 2D; in HD-2D
## dort, wo dieser Punkt am Sprite3D erscheint (auf dem Wall mit dessen Höhe), damit der Schuss an der Waffe beginnt.
## Vorgabe Paul: Waffenhöhe je Typ, Besatzung im Turm – in HD-2D aus dem sichtbaren Bild der Figur (HdAnsicht.figur_muendung) –
## so beginnt der Schuss an der Waffe jedes Typs und bei der Besatzung oben am Turm. Die feste Höhe bleibt als Rückfall.
func _bild_muendung() -> Vector2:
	if spiel.hd != null:
		var m: Vector2 = spiel.hd.figur_muendung(_sprite)
		if m != Vector2.INF:
			return m
	var v := Vector2(18 * (-1 if _sprite.flip_h else 1), -10)
	if im_turm():
		return position + v
	return spiel.bild_punkt(position, Vector2(v.x, -MUENDUNG_HOEHE_HD)) if spiel.hd != null else position + v


func _markiere(ziel: Gegner, muendung: Vector2, stun: bool) -> void:
	spiel.strahl(muendung, ziel.position, Color(1.0, 0.25, 0.3), 2.0)
	ziel.markiert = Werte.MARKIERUNG_SEK
	ziel.markier_faktor = Werte.MARKIERUNG_FAKTOR   # die Markierung der Scharfschützen geht vor
	ziel.markiert_brakk = false
	_schutz_rest = 0.0
	if wahl2 != "":
		spiel.stufenwerk.beginne(self, stun)
	ziel.nimm_schaden(float(daten["schaden"]) * Werte.MARKIERUNG_EIGENER_SCHADEN)
	if wahl2 != "":
		spiel.stufenwerk.beende()


## Gerade Linie durch alle Gegner bis ans Ende der Reichweite.
func _durchschuss(start: Vector2, richtung: Vector2, muendung: Vector2, farbe: Color, stun: bool) -> void:
	var ende := start + richtung * reichweite_jetzt() * Werte.ZELLE
	spiel.strahl(muendung, ende, farbe, 3.0)
	_schutz_rest = 0.0
	if wahl2 != "":
		spiel.stufenwerk.beginne(self, stun)
	spiel.linienschaden(self, start, ende, float(daten["schaden"]), posten_zelle if auf_wall() else Karte.KEINE)
	if wahl2 != "":
		spiel.stufenwerk.beende()


## Rhythmus – der zweite Schuss einer Zielmarkierung (zweitstärkstes Ziel) oder eines Durchschusses.
func _nachschuss(e: Dictionary) -> void:
	spiel.schadensquelle = "fabrik:%d,%d" % [fabrik_zelle.x, fabrik_zelle.y]
	spiel.schuetze = self
	spiel.schuss_herkunft = position
	if str(e["art"]) == "linie":
		_durchschuss(e["start"], e["richtung"], e["muendung"], Color(daten["schussfarbe"]), false)
		return
	var erstes: Variant = e["ziel"]
	var ziel: Gegner = spiel.stufenwerk.zweitstaerkster(erstes if is_instance_valid(erstes) else null)
	if ziel != null and not ziel._tot:
		_markiere(ziel, e["muendung"], false)


## wartende Treffer herunterzählen und im Bild des Mündungsblitzes auslösen.
func _ausstehende_treffer(delta: float) -> void:
	var faellig: Array = []
	for e: Dictionary in _ausstehend:
		e["t"] = float(e["t"]) - delta
		if e["t"] <= 0.0:
			faellig.append(e)
	for e: Dictionary in faellig:
		_ausstehend.erase(e)
		_treffe(e)


func _treffe(e: Dictionary) -> void:
	if wahl2 == "":
		_schlag(e)
		return
	if e.has("art"):
		_nachschuss(e)
		return
	spiel.stufenwerk.beginne(self, bool(e.get("stun", false)))
	var wohin: Vector2 = (e["ziel"] as Node2D).position if is_instance_valid(e["ziel"]) else e["pos"]
	_schlag(e)
	spiel.stufenwerk.beende()
	if wahl2 == "rueckstoss" and zustand == Zustand.BODEN:
		spiel.stufenwerk.rueckstoss_selbst(self, wohin)   # Rückstoßdüse – jeder Schuss schiebt ihn weg


## Ein Treffer: Fläche (Plasmawerfer) oder Einzelziel. Fähigkeiten der Fläche nur beim ersten Schuss eines Angriffs.
func _schlag(e: Dictionary) -> void:
	var ziel = e["ziel"]
	var lebt: bool = is_instance_valid(ziel) and not ziel.is_queued_for_deletion() and not (ziel is Gegner and (ziel as Gegner)._tot)
	spiel.schadensquelle = "fabrik:%d,%d" % [fabrik_zelle.x, fabrik_zelle.y]
	spiel.schuetze = self   # für den Erfolg „Einsamer Posten“
	spiel.schuss_herkunft = position
	var farbe := Color(daten["schussfarbe"])
	var schaden := float(daten["schaden"]) * (Werte.MINIGUN_SCHADEN_FAKTOR if e["minigun"] else 1.0)
	if lebt and spiel.brakk_geschosse != null and spiel.brakk_geschosse.ist_brakk(ziel):
		_auf_brakk(e, schaden)   # echtes Geschoss bzw. Zielstrahl
		return
	if e["flaeche"]:
		_schutz_rest = 0.0   # der erste Treffer sitzt – der Spawnschutz ist vorbei
		# Flächenschaden: trifft alle Gegner rund um das Ziel (ist es schon weg, dort, wo es zuletzt war)
		var ort: Vector2 = (ziel as Node2D).position if lebt else e["pos"]
		var radius: float = float(daten["flaeche"]) * Werte.ZELLE
		spiel.schuss(e["start"], ort, farbe, wahl2)
		if e["erster"] and faehigkeit == "plasmagel" and zustand == Zustand.AUF_POSTEN:
			spiel.gelschuss(ort, radius, schaden * Werte.PLASMAGEL_SCHADEN)
			return
		spiel.flaechenschaden(ort, radius, schaden, farbe)
		if e["erster"] and lebt and faehigkeit == "abpraller":
			spiel.abpraller(ziel as Gegner, radius, schaden, farbe)
		elif e["erster"] and faehigkeit == "brandfeld":
			spiel.lege_brand(ort, radius, schaden * (Werte.V2_BRANDFELD_SCHADEN if Werte.v2("plasmawerfer") else Werte.BRANDFELD_SCHADEN))
		return
	if not lebt:
		# Ziel ist schon gefallen: wie bei Brakk aufs nächste Ziel in Reichweite umschwenken (sonst ginge der Schuss ins Leere)
		var oben := auf_wall()
		ziel = spiel.gegner_in_reichweite(position, reichweite_jetzt() * Werte.ZELLE, not oben, posten_zelle if oben else Karte.KEINE, spiel.zielmodus(fabrik_zelle))
		if ziel == null:
			return
		var m: Vector2 = e["muendung"]
		_sprite.flip_h = ziel.position.x < position.x
		e["muendung"] = position + Vector2(absf(m.x - position.x) * (-1 if _sprite.flip_h else 1), m.y - position.y)
		if _spiegel_punkt == Vector2.INF or auf_wall():
			e["bild"] = _bild_muendung()   # umgeschwenkt – Mündung im Bild neu
	spiel.schuss(e.get("bild", e["muendung"]), (ziel as Node2D).position + Vector2(0, 4), farbe, wahl2)   # Kennfarbe; 9.12.: aus der Mündung im Bild
	_schutz_rest = 0.0   # der erste Treffer sitzt
	ziel.call("nimm_schaden", schaden)


## Schuss auf Brakk im Brakk-Mode: Plasma als langsamer Ball, Scharfschütze mit Zielstrahl,
## sonst ein schneller Laser. Ob er trifft, entscheidet brakk_geschosse.gd.
func _auf_brakk(e: Dictionary, schaden: float) -> void:
	var bg: BrakkGeschosse = spiel.brakk_geschosse
	var typ := str(spiel.fabriken.get(fabrik_zelle, {}).get("typ", ""))
	var h: float = 0.45 + (spiel.hd.H if spiel.hd != null and zustand == Zustand.AUF_POSTEN else 0.0)
	var quelle: String = spiel.schadensquelle
	var genau := 1.0
	if spiel.order24 != null and spiel.order24.nemesis != null:
		# Nemesis – der Schütze reist in der Quelle mit (wer trifft Brakk?), Begegnung läuft, Eliten streuen weniger
		quelle += "#%d" % get_instance_id()
		spiel.order24.nemesis.schuss(self)
		genau = spiel.order24.nemesis.genau(self)
		typ = Nemesis.art_von(self)   # Elite aus einer Fabrik anderer Art (Drei vom Appell: umgerüstet) schießt mit ihrer Waffe
	var verz: float = spiel.order24.nemesis.gewohnheiten.verzoegerung(self) if spiel.order24 != null and spiel.order24.nemesis != null and typ != "scharfschuetze" else 0.0
	if verz > 0.0:
		# Doppelblitz – zweimal Aufblitzen, der Schuss fällt erst nach dem Tumble-Fenster
		var muendung: Vector2 = e["muendung"]
		var farbe := Color(daten["schussfarbe"])
		bg.aufblitzen(muendung, farbe)
		if not e["flaeche"]:
			verz += BrakkGeschosse.VORBLITZ_SEK   # Block BE: auch der normale Laser fällt erst nach dem Vorblitz – der Abstand zu ihm bleibt
		bg.spaeter(verz * 0.5, bg.aufblitzen.bind(muendung, farbe))
		if e["flaeche"]:
			bg.spaeter(verz, bg.schiesse.bind("plasma", e["start"], h, schaden, "plasmawerfer", quelle, genau))
		else:
			bg.spaeter(verz, bg.schiesse.bind("laser", muendung, h, schaden, typ if typ != "" else "technogunner", quelle, genau))
		return
	if e["flaeche"]:
		bg.schiesse("plasma", e["start"], h, schaden, "plasmawerfer", quelle, genau)
	elif typ == "scharfschuetze":
		var extra: Dictionary = spiel.order24.nemesis.faehigkeiten.scharf_extras(self) if spiel.order24 != null and spiel.order24.nemesis != null else {}
		bg.scharf(self, e["muendung"], h, reichweite_jetzt() * Werte.ZELLE + Werte.ZELLE, schaden, quelle, Werte.BRAKK_SCHARF_ZIEL_SEK, 1.0,
			extra.get("farbe", Color(1.0, 0.12, 0.1)) as Color, extra.get("cb", Callable()) as Callable)   # Nemesis – Markierung
		if not extra.is_empty():
			spiel.order24.nemesis.faehigkeiten.nach_schuss(self)   # Markierung: nach jedem Schuss die Stellung wechseln
	else:
		bg.schiesse_vorblitz(self, "laser", e["muendung"], h, schaden, typ if typ != "" else "technogunner", quelle, genau)   # mit Aufblitzen vorher


## Vom Kommandanten gesammelt: Stellung freigeben und ihm folgen.
func folge_kommandant(k: Node2D) -> void:
	_turm_frei()
	if posten_zelle != Karte.KEINE and karte.posten.get(posten_zelle) == self:
		karte.posten.erase(posten_zelle)
	posten_zelle = Karte.KEINE
	zustand = Zustand.BODEN
	_punkte.clear()
	_plan_in = 0.0
	folge = k
	sturm_bis = 0.0
	_gefolgt = true


## Folgen bzw. Stürmen: was in Reichweite ist, wird beschossen; sonst zum Kommandanten bzw. zum Sturmziel.
func _folgen(delta: float) -> void:
	_gefolgt = true
	var weite: float = (daten["reichweite"] + _hoehe()) * Werte.ZELLE   # Anhöhe
	var ziel: Node2D = spiel.gegner_in_reichweite(position, weite, true, Karte.KEINE, spiel.zielmodus(fabrik_zelle))
	if ziel != null:
		_sprite.bewegt(false)
		_feuere_auf(ziel)
		return
	var ziel_zelle := sturm_ziel if not is_instance_valid(folge) else karte.zelle_bei(folge.position)
	if is_instance_valid(folge) and position.distance_to(folge.position) < Werte.ZELLE * 1.3:
		_sprite.bewegt(false)
		return
	if not is_instance_valid(folge) and karte.zelle_bei(position) == sturm_ziel:
		sturm_ziel = Karte.KEINE   # angekommen und nichts zu tun: Sturm ist vorbei
		return
	_plan_in -= delta
	if _plan_in <= 0.0 or _punkte.is_empty():
		_plan_in = 0.5
		if not karte.ist_begehbar(ziel_zelle):
			# Kommandant auf dem Wall: zum freien Feld daneben
			for n in Karte.NACHBARN:
				if karte.ist_begehbar(ziel_zelle + n):
					ziel_zelle = ziel_zelle + n
					break
		_plane_zur_zelle(ziel_zelle)
	_gehe(delta)


## Läuft die Wegpunkte ab. true, sobald keiner mehr übrig ist.
func _gehe(delta: float) -> bool:
	_sprite.bewegt(not _punkte.is_empty())
	if _punkte.is_empty():
		return true
	var schritt: float = daten["tempo"] * Werte.ZELLE * delta * (float(Werte.KOMMANDANT["sturm_tempo"]) if sturm_bis > 0.0 else 1.0)
	schritt *= spiel.held_aura.truppen_tempo(self)
	schritt *= karte.truppen_tempo(position)   # Sumpf bremst, Eis beschleunigt (auch Brakk); 9.12.: Trümmer des Bohrmeisters
	if spiel.order24 != null:
		schritt *= spiel.order24.truppen_tempo(self)   # Befehl 24 – Tempo der Angriffstaktik
	if eil > 1.0:
		schritt *= eil
	if has_meta("brakk_gebremst"):
		schritt *= Werte.PLASMAGEL_TEMPO   # Befehl 24 – von Brakks Gel gebremst (Order24.TechnoZiel.ablauf)
	var ziel := _punkte[0]
	if absf(ziel.x - position.x) > 1.0:
		_sprite.flip_h = ziel.x < position.x
	if position.distance_to(ziel) <= schritt:
		position = ziel
		_punkte.remove_at(0)
	else:
		position = position.move_toward(ziel, schritt)
	return _punkte.is_empty()


## Plant den Fußweg zu `ziel`. false, wenn es keinen gibt.
func _plane_zur_zelle(ziel: Vector2i) -> bool:
	var hier := karte.zelle_bei(position)
	var weg := karte.einheiten_weg(hier, ziel)
	if weg.is_empty() and hier != ziel:
		return false
	_punkte.clear()
	# Das erste Feld ist das eigene – außer die Einheit steckt noch in der Fabrik.
	for i in range(1 if karte.ist_begehbar(hier) else 0, weg.size()):
		_punkte.append(karte.mitte(weg[i]) + _versatz)
	return true


## Der Wall unter der Einheit wurde eingerissen: sie kämpft am Boden weiter.
func posten_verloren() -> void:
	_turm_frei()
	posten_zelle = Karte.KEINE
	zustand = Zustand.BODEN
	_sprite.visible = true
	_punkte.clear()
	_plan_in = 0.0
	_marschziel = Karte.KEINE


## Schuss oder Wurf aus der Ferne (Battlesphäre, Schleuder, Laser) – auf einer Ruine gibt es Deckung.
## (Gilt auch für Brakk: nimm_schaden ruft dann seine eigene Fassung.)
func nimm_fernschaden(menge: float) -> void:
	if karte.boden_bei(position) == "ruine":
		menge *= 1.0 - Werte.RUINE_DECKUNG
	nimm_schaden(menge)


func nimm_schaden(menge: float) -> void:
	if zustand == Zustand.IM_TURM:
		return   # die Besatzung ist im Turm unverwundbar
	if _schutz_rest > 0.0:
		return   # Spawnschutz – der Schaden verfällt
	_anlauf *= 1.0 - Werte.MINIGUN_TREFFER_VERLUST   # Minigun: ein Treffer kostet einen Teil des Anlaufs
	if ring_schild > 0.0 and Time.get_ticks_msec() < ring_schild_bis:
		var ab := minf(ring_schild, menge)   # Zeitlupe mit Wallring – Schild fängt zuerst ab
		ring_schild -= ab
		menge -= ab
	var f: float = spiel.schild_faktor(position)   # Schildgenerator-Kuppel
	if f < 1.0:
		spiel.kuppel_abgefangen(position, menge * (1.0 - f))
	menge *= f
	if zustand == Zustand.AUF_POSTEN:
		menge *= 1.0 - Werte.STELLUNG_DECKUNG   # Patch 16.11.: Deckung in der Stellung
	menge *= spiel.namhaft.schutz_faktor(self)   # hinter einem Elite-Bollwerk
	# erst die Faktoren (Kuppel, Deckung, Bollwerk), dann die Schilde aus F1 und I1
	if heil_schild > 0.0:
		var ab_h := minf(heil_schild, menge)   # Heilpuls-Schild fängt zuerst ab
		heil_schild -= ab_h
		menge -= ab_h
	if entzug_schild > 0.0:
		var ab_e := minf(entzug_schild, menge)   # Schild aus dem Entzugspuls (Heilturm Stufe 4)
		entzug_schild -= ab_e
		menge -= ab_e
	if puls_schild > 0.0 and float(spiel._kampf_sek) < puls_schild_bis:
		var ab_p := minf(puls_schild, menge)   # Schutzpuls (Heilturm Stufe 3)
		puls_schild -= ab_p
		menge -= ab_p
	menge = spiel.held_aura.schaden_an(self, menge)   # Aura von Sonde 7
	leben -= menge
	_treffer = 0.08
	queue_redraw()
	if leben <= 0.0 and not spiel.lazarett_rettet(self) and not spiel.held_aura.rettet(self):
		spiel.einheit_gefallen(self)


## Reichweite in Feldern, so wie sie gerade gilt (in der Stellung mit Bonus).
func reichweite_jetzt() -> float:
	if zustand == Zustand.AUF_POSTEN and Werte.mg_stellung():
		return spiel.mg_reichweite(posten_zelle)   # MG-Stellung – die Reichweite hängt am Nest
	if zustand == Zustand.IM_TURM:
		return spiel.stufenwerk.besatzung_weite(self) / Werte.ZELLE
	return daten["reichweite"] + (karte.posten_bonus(posten_zelle, daten) + float(get_meta("wall_reichweite", 0.0)) if zustand == Zustand.AUF_POSTEN else _hoehe())   # Nemesis – Mauerkletterer


## Anhöhe – mehr Reichweite am Boden (in der Stellung rechnet posten_bonus sie ein). Auch für Brakk.
func _hoehe() -> float:
	return karte.anhoehe_bonus(karte.zelle_bei(position))


func _draw() -> void:
	if ausgewaehlt and zustand != Zustand.IN_BATTERIE and reichweite_jetzt() > 0.5:
		var r := reichweite_jetzt() * Werte.ZELLE
		draw_circle(Vector2.ZERO, r, Color(0.5, 0.88, 1.0, 0.08))
		draw_arc(Vector2.ZERO, r, 0.0, TAU, 96, Color(0.5, 0.88, 1.0, 0.8), 2.0)
	if ausbaustufe > 0 and zustand != Zustand.IN_BATTERIE:
		# Abzeichen: ab Stufe 3 ein Ring am Boden in der Farbe der Fähigkeit. Die Punkte über dem Kopf sind weg
		# (17.11., Paul): die Ausbaustufe zeigt jetzt das Aussehen der Truppe.
		var farbe: Color = ABZEICHEN.get(faehigkeit, Color("ffe9a8"))
		if faehigkeit != "":
			draw_arc(Vector2(0, 14), 13.0 if Werte.grafik_neu else 15.0, 0.0, TAU, 20, Color(farbe, 0.5 if Werte.grafik_neu else 0.85), 2.0)
	if _rep_zeit > 0.0:
		# Reparatur läuft: Fortschrittsring
		draw_arc(Vector2(0, -30), 12.0, -PI / 2.0, -PI / 2.0 + TAU * clampf(_rep_zeit / Werte.REPARATUR_SEK, 0.0, 1.0), 20, Color("7fe0ff"), 4.0)
	if leben < max_leben and not Werte.grafik_hd:   # HD-2D: Balken als 3D-Bild über der Figur (hd_ansicht.gd)
		draw_rect(Rect2(-16, -46, 32, 6), Color(0, 0, 0, 0.7))
		draw_rect(Rect2(-14, -44, 28.0 * clampf(leben / max_leben, 0.0, 1.0), 2), Color("7fe0ff"))
