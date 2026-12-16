class_name EgoPaul
extends EgoKit
## Kit von Paul im Brakk-Modus – gespielt von hinten (ego.schulter, Third-Person; [F9] schaltet um).
##   Linke Maustaste   Münzwurf: Goldmünze im Takt zum Fadenkreuz, trägt den aktiven Ring. Treffer bringen Jetons.
##                     Mit dem Granatwerfer-Trank wirft sie stattdessen Granaten wie Sonde 7s Luftschlag.
##   Rechts halten     Dash: lädt bis 0,8 s, dann 2–5 Felder vorwärts. Wer auf der Linie steht, nimmt Schaden und wird
##                     markiert; die Spur wirkt 2 s mit dem Effekt des aktiven Rings (ab Stufe 4).
##   [Q] [X] [V]       Elemente in drei Slots, [R] zaubert (PaulZauber): Goldregen, Glücksbombe, Bannkreis; dabei
##                     drehen die Walzen (Jackpot = Zauber noch einmal).
##   [Shift]           Blink: 3 Felder weit, Mauern halten auf, kurz unverwundbar; lässt eine Silhouette zurück
##                     (PaulSilhouette: Relais, Echo, Band – mehrere stehen nur im Spiegelkabinett).
##   [R] zielt          Zielmodus mit Vorschau; Linksklick oder [R] zaubert dort, Rechtsklick oder Esc bricht ab.
##   Leertaste         in der Luft Münzsprung (ab Stufe 5) statt Lichtplattform – reicht gerade auf die Wallkrone.
## Goldene Munition wie im Normalspiel: zum Wellenstart mehr Schaden und Tempo je nach Konto.
## Jetons (ohne Obergrenze) füttern den Gacha-Automaten an der Basis (PaulGacha), der Tränke gibt (PaulTraenke);
## Fallen kostet einen Teil, jedes Leben, das die Basis verliert, auch.
## Schüsse, Zauber und Lichtgesten beginnen an Pauls rechter Hand.

const Stil := preload("res://scripts/ui/ui_stil.gd")
const FARBE := Color("ffb070")
const GOLD := Color("ffd66b")
const LEISTE: Array[String] = ["links", "rechts", "Q", "X", "V", "R", "shift"]

## 7×7-Symbole der Leiste: # voll, + dunkler.
const GLYPHEN := {
	"muenze": ["..###..", ".#####.", "##+#+##", "###+###", "##+#+##", ".#####.", "..###.."],
	"dash": ["....#..", "#...##.", ".######", "#...##.", "....#..", ".......", "#.#.#.#"],
	"elem_q": ["...#...", ".#####.", "#..#...", ".#####.", "...#..#", ".#####.", "...#..."],
	"elem_x": ["#..#..#", ".#.#.#.", "..###..", "#######", "..###..", ".#.#.#.", "#..#..#"],
	"elem_v": ["...#...", "...#...", "..#+#..", "###+###", "..#+#..", "...#...", "...#..."],
	"zauber": ["..###..", "..#.#..", "#######", "#+++++#", "#######", "#+++++#", "#######"],
	"blink": ["+...#..", "++.###.", "+..###.", "+.#####", "+..###.", "+..#.#.", "+..#.#."],
}

var zauber: PaulZauber
var vorschau: PaulVorschau        # Zielvorschau am Boden und Zaubername
var haende: PaulHaende            # Hände in der Ego-Sicht
var jetons := 0
var traenke: PaulTraenke          # Tränke aus dem Automaten (wirken bis zum Ende der nächsten Welle)
var gacha: PaulGacha              # Gacha-Automat an der Basis
var _verlust_ms := -100000        # Jetons verloren: Einblendung „−n Jetons“
var _verlust_n := 0
var _rueck_stark := false         # Granatwerfer: schwerer Rückstoß der Wurfbewegung
var _uebung := false              # Übungsgelände: Startjetons gegeben
var gold_faktor := 1.0            # Goldene Munition dieser Welle
var silhouetten: Array[PaulSilhouette] = []   # die erste ist die echte (Blink), weitere aus dem Spiegelkabinett
var illusion := false             # Schaden gerade über eine Silhouette (Relais, Echo, Band) – Kennzahl „Illusionist“
var _phase := -1
var _links := false
var _takt := 0.0
var _feuer_s := 0.0               # so lange schon Dauerwurf (Wirbelring: Anlauf)
var _wurf_los := -1.0             # läuft: bis die Münze die Hand verlässt
var _muenzen: Array = []          # {p, v, weg, knoten, spur}
var _treffer_n := 0
var _jeton_ms := -100000
var _blink_rest := 0.0
var _dash_nr := 0                 # zählt die Dashs (Kontakt: ein Geschoss je Dash nur einmal anstoßen)
var _kopien: Array = []           # {knoten, t}
var _dash_laden := -1.0           # läuft: so lange gehalten
var _dash := -1.0                 # läuft: Sekunden seit Beginn
var _dash_r := Vector2.ZERO
var _dash_von := Vector2.ZERO
var _dash_weite := 0.0            # Pixel
var _dash_weg := 0.0
var _dash_rest := 0.0
var _dash_schon := {}
var _spuren: Array = []           # {a, b, rest, knoten, schon}
var zielt := false                # [R]: Zielmodus offen – Vorschau am Fadenkreuz, Linksklick zaubert
var _fest := {}                   # bestätigter Zielort {p, fuss, kam, blick}, solange ein Zauber ihn nutzt
var _wurf_t := -1.0               # läuft: Sekunden seit Beginn der Wurfbewegung (Schulter)
var _rueck_t := -1.0              # läuft: Rückstoß der Figur nach einem Wurf
static var _tex_muenze: Texture2D = null

## Wurfbewegung in der Schulter: läuft mindestens WURF_MIN, ein schnellerer Klick lässt sie weiterlaufen statt neu zu
## starten; danach hält sie WURF_ZURUECK das letzte Bild, bevor Stehen/Laufen übernimmt. Je Wurf ein Rückstoß.
const WURF_MIN := 0.3
const WURF_ZURUECK := 0.25
const RUECK_SEK := 0.06
const RUECK_PX := 2.0


func _init(p_ego: EgoModus) -> void:
	super(p_ego)
	zauber = PaulZauber.new(self)
	vorschau = PaulVorschau.new(self)
	haende = PaulHaende.new(self)
	traenke = PaulTraenke.new(self)
	gacha = PaulGacha.new(self)
	if ego.schulter != null:
		ego.schulter.setze(true)   # Paul spielt man von hinten
	gold_faktor = gold_vorschau()


func f() -> BrakkFortschritt:
	return ego.brakk.fortschritt


func w(schluessel: String) -> Dictionary:
	return Werte.PAUL_EGO[schluessel]


## Aktiver Ring (Mausrad) – wirkt am Münzwurf und an der Dash-Spur.
func ring() -> String:
	return f().aktiv()


func ring_farbe() -> Color:
	return ego._ring_farbe(ring()) if ring() != "" else FARBE


func spell_ring() -> String:
	return ring()


func zaehle(was: String) -> void:
	f().zaehler[was] = int(f().zaehler.get(was, 0)) + 1


func jeton(n: int) -> void:
	var neu := maxi(0, jetons + n)
	if neu > jetons:
		_jeton_ms = Time.get_ticks_msec()
		f().zaehler["jetons_gesamt"] = int(f().zaehler.get("jetons_gesamt", 0)) + neu - jetons
	jetons = neu


## Jetons verlieren: `anteil` des Vorrats, abgerundet, mindestens 1 (wenn Paul welche hat). Einblendung am Zähler.
func jeton_verlust(anteil: float) -> void:
	if jetons <= 0:
		return
	var n := clampi(floori(float(jetons) * anteil), 1, jetons)
	jetons -= n
	_verlust_n = n
	_verlust_ms = Time.get_ticks_msec()


## Die Basis verliert `n` Leben: je Leben „leben“ Anteil der Jetons.
func leben_verloren(n: int) -> void:
	jeton_verlust(float(w("jetons")["leben"]) * n)


## Wirkung der Tränke als Faktor (PaulTraenke.faktor): tempo, weite, kasino, kraft, sprint, kuehl.
func trank_faktor(art: String) -> float:
	return traenke.faktor(art) if traenke != null else 1.0


## Goldene Munition, wie sie mit dem jetzigen Konto zum Wellenstart wäre.
func gold_vorschau() -> float:
	return 1.0 + floorf(float(int(ego.spiel.budget)) / float(Werte.PAUL_GOLD_SCHRITT)) * Werte.PAUL_GOLD_JE


## Ein Treffer zählt wie bei jedem Helden; ein Kill bringt Jetons.
func trifft(g: Gegner, schaden: float, quelle: String, ring_name: String = "") -> void:
	var lebte := is_instance_valid(g) and not g._tot
	super.trifft(g, schaden, quelle, ring_name)
	if illusion or quelle == "band":
		f().zaehler["illusion_schaden"] = int(f().zaehler.get("illusion_schaden", 0)) + roundi(schaden)
	if lebte and (not is_instance_valid(g) or g._tot):
		jeton(int(w("jetons")["kill"]))
		if is_instance_valid(g):
			traenke.beute.bei_kill(g)


# ------------------------------------------------------------------ Aktionen

func aktion(was: String, gedrueckt: bool) -> bool:
	match was:
		"muenze":
			if zielt:
				if gedrueckt:
					zauber_setzen()
				return true
			_links = gedrueckt
			return true
		"dash":
			if zielt:
				if gedrueckt:
					ziel_abbrechen()
				return true
			if gedrueckt:
				if _dash_rest <= 0.0 and _dash < 0.0:
					_dash_laden = 0.0
			elif _dash_laden >= 0.0:
				_dash_start()
			return true
		"elem_q", "elem_x", "elem_v":
			if gedrueckt:
				zauber.element(was.substr(5).to_upper())
			return true
		"zauber":
			if gedrueckt:
				r_taste()
			return true
		"blink":
			if gedrueckt:
				blink()
			return true
		"sprung":
			if gedrueckt and _muenzsprung_geht():
				_muenzsprung()
				return true
			return false
	return false


func weiter(echt: float, frei: bool) -> void:
	var ph := int(ego.spiel.phase)
	if ph == 1 and _phase != 1:
		neue_runde()   # Wellenstart (EgoKit.neue_runde ruft sonst niemand)
	elif ph != 1 and _phase == 1:
		zauber.runde_ende()         # Köder und Schmiergeld nicht in die Bauphase mitnehmen, der Paulslot endet
		traenke.runde_ende()        # Tränke, die diese Welle gewirkt haben, sind aufgebraucht
	_phase = ph
	if not _uebung and ego.spiel.tutorial is BrakkTutorial:
		_uebung = true
		jetons = maxi(jetons, int(w("gacha")["uebung"]))
	if ph != 1:
		gold_faktor = gold_vorschau()
	_takt -= echt
	_blink_rest = maxf(0.0, _blink_rest - echt)
	_dash_rest = maxf(0.0, _dash_rest - echt)
	if zielt and (zauber.zaubert() or zauber.slots.is_empty()):
		zielt = false
	zauber.weiter(echt)
	vorschau.weiter(echt)
	_wurf_weiter(echt)
	haende.weiter(echt)
	_feuer_s = _feuer_s + echt if (frei and _links) else 0.0
	if _wurf_los >= 0.0:
		_wurf_los -= echt
		if _wurf_los < 0.0:
			_wirf()
	traenke.weiter(echt, frei and _dash < 0.0 and _wurf_los < 0.0, _links)
	gacha.weiter(echt)
	if frei and _links and _takt <= 0.0 and not zauber.zaubert() and _dash < 0.0 and _wurf_los < 0.0 and not traenke.granatwerfer() and not traenke.beute.ladestrahl_an():
		_takt = takt_sek()
		_wurf_los = float(w("muenze")["los"])   # Ausholen, dann fliegt die Münze
		haende.wurf()
		_wurf_bewegung()
	if _dash_laden >= 0.0:
		_dash_laden = minf(_dash_laden + echt, float(w("dash")["laden"]))
		if not frei:
			_dash_laden = -1.0
	if _dash >= 0.0:
		_dash_weiter(echt)
	_muenzen_weiter(echt)
	_spuren_weiter(echt)
	_kopien_weiter(echt)
	_silhouetten_weiter(echt)
	glut_weiter(echt)


## Wellenstart: Goldene Munition aus dem Konto; die Tränke wirken in dieser Welle.
func neue_runde() -> void:
	traenke.runde_start()
	gold_faktor = gold_vorschau()
	if gold_faktor > 1.005:
		ego.spiel.melde(tr("Goldene Munition: +%d %% Schaden diese Welle.") % roundi((gold_faktor - 1.0) * 100.0), 4.0, "geld")


## Treffer auf Paul: Schildrune und Sondes Schild (Gacha-Beute) fangen den Verlust ab.
func nach_treffer(k: Kommandant, verlust: float) -> void:
	traenke.beute.nach_treffer(k, verlust)


## Fallen kostet „tod“ Anteil der Jetons (außer eine Ägis liegt im Beutel); Tränke bleiben.
func gefallen() -> void:
	if not traenke.beute.aegis_rettet():
		jeton_verlust(float(w("jetons")["tod"]))
	_links = false
	zielt = false
	_wurf_los = -1.0
	_dash_laden = -1.0
	_dash = -1.0
	zauber.gefallen()


func beenden() -> void:
	zielt = false
	zauber.beenden()
	traenke.beenden()
	gacha.beenden()
	for m: Dictionary in _muenzen:
		if is_instance_valid(m["knoten"]):
			(m["knoten"] as Node).queue_free()
	_muenzen.clear()
	for k: Dictionary in _kopien:
		if is_instance_valid(k["knoten"]):
			(k["knoten"] as Node).queue_free()
	_kopien.clear()
	for s: Dictionary in _spuren:
		if is_instance_valid(s["knoten"]):
			(s["knoten"] as Node).queue_free()
	_spuren.clear()
	for sil in silhouetten:
		sil.weg()
	silhouetten.clear()
	if ego.schulter != null:
		ego.schulter.setze(false)


# ------------------------------------------------------------------ Zielmodus [R]

## [R]: offen – zaubern; sonst den Zielmodus öffnen, wenn drei Slots liegen und [R] bereit ist (sonst: warum nicht).
func r_taste() -> void:
	if zielt:
		zauber_setzen()
		return
	if zauber.zaubert():
		return
	var grund := zauber.warum_nicht()
	if grund != "":
		ego.spiel.melde(grund, 1.4)
		Ton.spiele(ego.spiel, "ui-klick", -10.0)
		return
	zielt = true
	klang("ui-klick-neu", "ui-klick", -8.0)


## Linksklick oder [R] im Zielmodus: am gezeigten Ort zaubern. Klappt es nicht, bleibt der Zielmodus offen.
func zauber_setzen() -> void:
	var fest := {"p": ego.ziel_welt(true), "fuss": ego._fuss2d(), "kam": ego.hd.kamera.global_position, "blick": ego._schuss_blick()}
	if zauber.zaubern(fest):
		zielt = false


## Rechtsklick, Esc oder „Weglegen“: Zielmodus zu, ohne Abklingzeit.
func ziel_abbrechen() -> void:
	if zielt:
		zielt = false
		klang("ui-klick-neu", "ui-klick", -10.0)


## Esc (EgoModus._input): true, wenn es den Zielmodus geschlossen hat.
func esc() -> bool:
	if not zielt:
		return false
	ziel_abbrechen()
	return true


# ------------------------------------------------------------------ Wurfbewegung (Schulter)

func _wurf_bewegung() -> void:
	var s := ego.schulter
	if s == null or not s.an:
		return
	_rueck_t = 0.0
	if _wurf_t >= 0.0 and _wurf_t < WURF_MIN and s.zeigt("wurf"):
		return   # schneller Klick: die laufende Bewegung geht weiter
	_wurf_t = 0.0
	s.aktion("wurf", maxf(WURF_MIN, float(w("muenze")["wurf"])), true)


func _wurf_weiter(dt: float) -> void:
	var s := ego.schulter
	if s == null:
		return
	if _wurf_t >= 0.0:
		_wurf_t += dt
		if _wurf_t >= maxf(WURF_MIN, float(w("muenze")["wurf"])) + WURF_ZURUECK:
			_wurf_t = -1.0
			if s.zeigt("wurf"):
				s.aktion_aus()   # gehaltenes letztes Bild los: Stehen/Laufen
	var dip := 0.0
	if _rueck_t >= 0.0:
		_rueck_t += dt
		var dauer := RUECK_SEK * (2.0 if _rueck_stark else 1.0)   # Granatwerfer: tiefer und länger
		dip = roundf(RUECK_PX * (3.0 if _rueck_stark else 1.0) * (1.0 - _rueck_t / dauer)) if _rueck_t < dauer else 0.0
		if _rueck_t >= dauer:
			_rueck_t = -1.0
			_rueck_stark = false
	if s.an and s._bild != null:
		s._bild.offset = Vector2(0.0, s.mass().y - dip)   # Rückstoß: kurz 1–2 Bildpunkte tiefer


# ------------------------------------------------------------------ Hand und Ziel

## Granatwerfer: Wurfbewegung mit schwerem Rückstoß (PaulTraenke wirft die Granate).
func granate_geworfen() -> void:
	_wurf_bewegung()
	_rueck_stark = true
	ego._kick += 0.06
	ego._trauma = minf(1.0, ego._trauma + 0.08)


## Pauls rechte Hand in 3D (in der Ego-Sicht: die Münze an der Fingerspitze im Bild, sonst unten rechts vor der Kamera).
func hand3d() -> Vector3:
	if ego.schulter_an():
		return ego._fuss3d() + Vector3(0, 0.7, 0) + ego._rechts() * 0.2
	var finger := haende.finger_bild()
	if finger.x != INF:
		return ego.hd.kamera.project_position(finger, 0.5)
	return ego.hd.kamera.global_position + ego._blick() * 0.5 + ego._rechts() * 0.18 - Vector3(0, 0.15, 0)


## Pauls Größe in Feldern (Bild der Schultersicht).
func groesse() -> float:
	return ego.schulter.GROESSE if ego.schulter != null else 1.05


func licht_hand3d(std: Vector3) -> Vector3:
	return hand3d() if ego.schulter_an() else std


## Punkt unter dem Fadenkreuz: erster Gegner, Mauer oder Boden auf dem Kamerastrahl, höchstens `weite` Felder hinter
## der Hand. Würfe fliegen von der Hand dorthin – so treffen sie, was das Fadenkreuz zeigt. Der Strahl beginnt erst
## auf Höhe von Paul: was zwischen Kamera und Paul liegt (Mauer im Rücken, Schild der Gegnerzone), hält nicht auf.
func zielpunkt(weite: float) -> Vector3:
	var kam: Vector3 = ego.hd.kamera.global_position if _fest.is_empty() else _fest["kam"]
	var r: Vector3 = ego._schuss_blick() if _fest.is_empty() else _fest["blick"]
	var hand := hand3d()
	var t0 := maxf(0.0, (hand - kam).dot(r) - 0.2)
	var von := kam + r * t0
	var bis := ego._strahl_bis(von, r, weite)
	for g: Gegner in ego.spiel.ego_gegner():
		if not is_instance_valid(g) or g._tot:
			continue
		var c := ego._ziel_mitte(g)
		var t := (c - von).dot(r)
		if t > 0.0 and t < bis and (von + r * t).distance_to(c) <= ego._ziel_radius(g, float(w("muenze")["radius"])):
			bis = t
	var p := von + r * bis
	if p.distance_to(hand) < 0.3:
		p = hand + r * weite   # Strahl gleich an der Hand zu Ende
	return p


## Waagrechte Wurfrichtung (Spielfeld, Länge 1).
func ziel_richtung2d() -> Vector2:
	var d := zielpunkt(float(w("muenze")["weite"])) - hand3d()
	var r := Vector2(d.x, d.z)
	if r.length() < 0.01:
		r = Vector2(ego._vorne().x, ego._vorne().z)
	return r.normalized()


## Bodenpunkt (Pixel) unter dem Fadenkreuz, höchstens `weite` Felder von Paul; blickt man in den Himmel, so weit voraus.
func ziel_boden(weite: float) -> Vector2:
	var fuss: Vector2 = ego._fuss2d() if _fest.is_empty() else _fest["fuss"]
	var p: Vector2 = ego.ziel_welt(true) if _fest.is_empty() else _fest["p"]
	var max_px := weite * Werte.ZELLE
	if p.x < -9000.0:
		return fuss + ziel_richtung2d() * max_px
	if p.distance_to(fuss) > max_px:
		p = fuss + (p - fuss).normalized() * max_px
	return p


## Rückstoß: den Gegner `weite` Pixel von `von` weg schieben, so weit der Boden begehbar ist.
func presse(g: Gegner, von: Vector2, weite: float) -> void:
	var richtung := (g.position - von).normalized()
	if richtung == Vector2.ZERO:
		richtung = Vector2(ego._vorne().x, ego._vorne().z).normalized()
	var ziel := g.position
	var s := 0.0
	while s < weite:
		s = minf(weite, s + 4.0)
		var neu := g.position + richtung * s
		if not ego.karte.ist_begehbar(ego.karte.zelle_bei(neu)):
			break
		ziel = neu
	if ziel != g.position:
		g.position = ziel
		g.plane_neu()


## Aufblitzen an der Hand, wenn ein Zauber wirkt.
func wirk_blitz(farbe: Color) -> void:
	var koffer := haende.koffer_bild() if not ego.schulter_an() and zauber.zaubert() else Vector2.INF
	var p := ego.hd.kamera.project_position(koffer, 0.6) if koffer.x != INF else hand3d() + ego._blick() * 0.15
	ego.fx._einschlag(p, farbe, 1.4)
	ego._trauma = minf(1.0, ego._trauma + 0.1)
	ego._kick += 0.02


# ------------------------------------------------------------------ Münzwurf

## Sekunden zwischen zwei Würfen (Taktring kürzt, Wirbelring läuft an, Goldene Munition und Schnellfeuer beschleunigen).
func takt_sek() -> float:
	var anlauf := lerpf(1.0, float(ring_wert(ring(), "anlauf", 1.0)), clampf(_feuer_s / 2.0, 0.0, 1.0))
	return float(w("muenze")["takt"]) * float(ring_wert(ring(), "takt", 1.0)) / anlauf / gold_faktor / trank_faktor("tempo") / zauber.klein.tempo_faktor()


func muenz_schaden() -> float:
	return float(w("muenze")["schaden"]) * f().schaden_faktor() * float(ring_wert(ring(), "schaden", 1.0)) * gold_faktor * trank_faktor("kraft")


## Goldmünze als drehendes Bild (muenze_4.png: 4 Bilder), ohne Datei aus Code.
func muenz_bild() -> Sprite3D:
	if _tex_muenze == null:
		_tex_muenze = PaulZauber.bild("muenze_4")
		if _tex_muenze == null:
			var img := Image.create(64, 16, false, Image.FORMAT_RGBA8)
			img.fill(Color(0, 0, 0, 0))
			for i in 4:
				var bx: int = [6, 4, 2, 4][i]
				img.fill_rect(Rect2i(i * 16 + 8 - bx, 3, bx * 2, 10), GOLD)
			_tex_muenze = ImageTexture.create_from_image(img)
	var k := Sprite3D.new()
	k.texture = _tex_muenze
	k.hframes = 4
	k.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	k.shaded = false
	k.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	k.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	k.pixel_size = 0.2 / 16.0
	return k


func _wirf() -> void:
	var d := w("muenze")
	var von := hand3d()
	muenze_los(von, (zielpunkt(float(d["weite"])) - von).normalized(), 1.0, float(d["weite"]), "muenze", false)
	_mitwerfen()
	klang("paul_muenzen", "brakk-schuss-a", -6.0)
	ego._kick += 0.015


## Eine Münze fliegt von `von` in Richtung `r` (Länge 1): `faktor` × Münzschaden, höchstens `weite` Felder.
func muenze_los(von: Vector3, r: Vector3, faktor: float, weite: float, quelle: String, ueber_illusion: bool) -> void:
	var k := muenz_bild()
	ego.hd.add_child(k)
	k.position = von
	_muenzen.append({"p": von, "v": r.normalized() * float(w("muenze")["tempo"]), "weg": 0.0, "knoten": k, "spur": von,
		"faktor": faktor, "weite": weite, "quelle": quelle, "illusion": ueber_illusion})


## Jede Silhouette wirft mit („mitwurf“ der Stärke), wenn ein Gegner in Wurfweite vor ihr steht.
func _mitwerfen() -> void:
	var weite := float(w("muenze")["weite"])
	for sil in silhouetten:
		if not sil.sichtbar():
			continue
		var von := sil.position + Vector3(0, 0.7, 0)
		var ziel: Gegner = null
		for g: Gegner in ego.spiel.ego_gegner():
			if is_instance_valid(g) and not g._tot and not ego.spiel._geschuetzt(g) and ego._ziel_mitte(g).distance_to(von) <= weite:
				if ziel == null or ego._ziel_mitte(g).distance_to(von) < ego._ziel_mitte(ziel).distance_to(von):
					ziel = g
		if ziel != null:
			muenze_los(von, ego._ziel_mitte(ziel) - von, float(w("zauber")["mitwurf"]), weite, "muenze", true)


func _muenzen_weiter(dt: float) -> void:
	var noch: Array = []
	for m: Dictionary in _muenzen:
		var weite := float(m.get("weite", w("muenze")["weite"]))
		var weg_frei := true
		var schritte := maxi(1, ceili((m["v"] as Vector3).length() * dt / 0.08))
		for i in schritte:
			var alt: Vector3 = m["p"]
			var neu: Vector3 = alt + (m["v"] as Vector3) * dt / float(schritte)
			m["weg"] = float(m["weg"]) + alt.distance_to(neu)
			var z := Vector2i(floori(neu.x), floori(neu.z))
			var mauer := ego.hd.ist_hoch(z) and neu.y <= ego.hd.H and not (ego.brakk.oben and z == ego.karte.zelle_bei(ego._fuss2d()))
			var schild: bool = not ego.spiel.endkampf and neu.x < float(Werte.ZONE_SPALTEN)
			var g := _gegner_bei(neu)
			if g != null:
				_muenz_treffer(g, neu, m)
				weg_frei = false
				break
			if neu.y <= 0.02 or mauer or schild or float(m["weg"]) > weite:
				if float(m["weg"]) <= weite:
					ego.fx._einschlag(alt, GOLD, 0.6)
				weg_frei = false
				break
			m["p"] = neu
		var k: Sprite3D = m["knoten"]
		if not weg_frei:
			if is_instance_valid(k):
				k.queue_free()
			continue
		ego.fx.strahl(m["spur"], m["p"], GOLD, 0.035, 0.12)   # goldene Spur
		m["spur"] = m["p"]
		if is_instance_valid(k):
			k.position = m["p"]
			k.frame = int(float(m["weg"]) * 6.0) % 4
		noch.append(m)
	_muenzen = noch


func _gegner_bei(p: Vector3) -> Gegner:
	for g: Gegner in ego.spiel.ego_gegner():
		if not is_instance_valid(g) or g._tot or ego.spiel._geschuetzt(g):
			continue
		if ego._ziel_mitte(g).distance_to(p) <= ego._ziel_radius(g, float(w("muenze")["radius"])):
			return g
	return null


func _muenz_treffer(g: Gegner, p3: Vector3, m: Dictionary = {}) -> void:
	illusion = bool(m.get("illusion", false))
	trifft(g, muenz_schaden() * float(m.get("faktor", 1.0)), str(m.get("quelle", "muenze")), ring())
	illusion = false
	_treffer_n += 1
	if _treffer_n % int(w("jetons")["treffer_je"]) == 0:
		jeton(1)
	ego._treffer_gefuehl(p3, not is_instance_valid(g) or g._tot)


# ------------------------------------------------------------------ Blink

func blink() -> void:
	if _blink_rest > 0.0 or _dash >= 0.0 or ego._klettern >= 0.0:
		return
	var d := w("blink")
	var r := ego._lauf
	if r.length() < 0.1:
		r = Vector2(ego._vorne().x, ego._vorne().z)
	r = r.normalized()
	var start := ego._fuss3d()
	var start2d := ego._fuss2d()
	var weite := float(d["felder"]) * Werte.ZELLE
	var gegangen := 0.0
	while gegangen < weite:
		var s := minf(4.0, weite - gegangen)
		if not ego._luft_schritt(r * s):
			break   # Mauer
		gegangen += s
	if gegangen < Werte.ZELLE * 0.3:
		Ton.spiele(ego.spiel, "ui-klick", -10.0)
		return
	_blink_rest = float(d["abkling"]) * trank_faktor("kuehl")
	ego.brakk.unverwundbar = maxf(ego.brakk.unverwundbar, float(d["unverwundbar"]))
	var sil := silhouette_setzen(start, float(d["silhouette_sek"]))
	zauber.kontakt_blink(start2d, ego._fuss2d(), sil)
	blink_kopien(start, ego._fuss3d())
	zaehle("blink")
	klang("paul_glitzer", "ui-klick", -6.0)
	ego._fov_puls = maxf(ego._fov_puls, 3.0)


func blink_kopien(a: Vector3, b: Vector3) -> void:
	_kopien_legen(a, b, int(w("blink")["kopien"]))


## Verblassende Kopien von Paul auf dem Weg des Blinks.
func _kopien_legen(a: Vector3, b: Vector3, n: int) -> void:
	if ego.schulter == null or ego.schulter.jetzt_bild().is_empty():
		return
	var bildinfo := ego.schulter.jetzt_bild()
	var mass := ego.schulter.mass()
	for i in n:
		var k := Sprite3D.new()
		k.texture = bildinfo[0]
		k.hframes = int(bildinfo[1])
		k.frame = int(bildinfo[2])
		k.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
		k.shaded = false
		k.transparent = true
		k.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		k.pixel_size = mass.x
		k.offset = Vector2(0, mass.y)
		ego.hd.add_child(k)
		k.position = a.lerp(b, float(i) / float(n))
		_kopien.append({"knoten": k, "t": -float(i) * 0.03})


func _kopien_weiter(dt: float) -> void:
	var dauer := float(w("blink")["kopien_sek"])
	var noch: Array = []
	for c: Dictionary in _kopien:
		c["t"] = float(c["t"]) + dt
		var k: Sprite3D = c["knoten"]
		if not is_instance_valid(k):
			continue
		if float(c["t"]) >= dauer:
			k.queue_free()
			continue
		k.modulate = Color(FARBE.lightened(0.3), 0.6 * clampf(1.0 - float(c["t"]) / dauer, 0.0, 1.0))
		noch.append(c)
	_kopien = noch


# ------------------------------------------------------------------ Silhouetten

## Die echte Silhouette (vom Blink) oder null.
func haupt() -> PaulSilhouette:
	for sil in silhouetten:
		if not sil.spiegel and sil.sichtbar():
			return sil
	return null


## Neue echte Silhouette an `wo`; stehen schon „sil_max“ echte, verschwindet die älteste.
func silhouette_setzen(wo: Vector3, sek: float) -> PaulSilhouette:
	var echte := silhouetten.filter(func(x: PaulSilhouette) -> bool: return not x.spiegel and x.sichtbar())
	while echte.size() >= int(w("zauber")["sil_max"]):
		var alt: PaulSilhouette = echte.pop_back()
		silhouetten.erase(alt)
		alt.weg()
	var sil := PaulSilhouette.new(self, wo, sek)
	ego.hd.add_child(sil)
	silhouetten.push_front(sil)
	return sil


## Silhouette im Relais-Radius um `p` (Pixel) oder null.
func silhouette_bei(p: Vector2) -> PaulSilhouette:
	var r := float(w("silhouette")["radius"]) * Werte.ZELLE
	var beste: PaulSilhouette = null
	for sil in silhouetten:
		if sil.sichtbar() and sil.fuss2d.distance_to(p) <= r:
			if beste == null or sil.fuss2d.distance_to(p) < beste.fuss2d.distance_to(p):
				beste = sil
	return beste


## Mit wem der Zaubertrick tauscht: die echte Silhouette (im Spiegelkabinett eine zufällige).
func tausch_silhouette() -> PaulSilhouette:
	var stehen: Array[PaulSilhouette] = []
	for sil in silhouetten:
		if sil.sichtbar():
			stehen.append(sil)
	if stehen.size() > 1:
		return stehen[zauber.rng.randi_range(0, stehen.size() - 1)]
	return haupt()


func _silhouetten_weiter(dt: float) -> void:
	var zu := ego._fuss3d() + Vector3(0, 0.55, 0)
	var paul := ego._fuss2d()
	var anteil := 1.0 / maxf(1.0, float(silhouetten.size()))
	for sil in silhouetten.duplicate():
		if sil.sichtbar():
			sil.weiter(dt, zu, paul, anteil)
		else:
			silhouetten.erase(sil)
			if sil.spiegel:
				sil.zerspringen()
			sil.weg()


## Letzter begehbarer Bodenpunkt auf der Linie von `a` nach `b` (Relais: nicht in die Mauer, nicht hinter den Schild).
func boden_bis(a: Vector2, b: Vector2) -> Vector2:
	var p := a
	var n := maxi(1, ceili(a.distance_to(b) / 4.0))
	for i in range(1, n + 1):
		var q := a.lerp(b, float(i) / n)
		var zl := ego.karte.zelle_bei(q)
		if not ego.karte.in_karte(zl) or not ego.karte.ist_begehbar(zl) or ego.hd.ist_hoch(zl) or (not ego.spiel.endkampf and zl.x < Werte.ZONE_SPALTEN):
			break
		p = q
	return p


## Freier Platz für Paul an `p` (Boden oder Wallkrone), sonst Schritt für Schritt zu Paul zurück; INF = keiner.
func platz_bei(p: Vector2) -> Vector2:
	var von := ego._fuss2d()
	if not ego.spiel.endkampf:
		p.x = maxf(p.x, (float(Werte.ZONE_SPALTEN) + 0.5) * Werte.ZELLE)
	var start := p
	var s := 1.0
	while s > 0.15:
		var zl := ego.karte.zelle_bei(p)
		if ego.karte.in_karte(zl) and (ego.karte.ist_begehbar(zl) or _wallkrone(zl)):
			return p
		s -= 0.1
		p = von.lerp(start, s)
	return Vector2(INF, INF)


func _wallkrone(zl: Vector2i) -> bool:
	return ego.karte.in_karte(zl) and ego.hd.ist_hoch(zl) and ego.karte.inhalt(zl) == Karte.WALL


## Paul an `p` (Pixel, Fußpunkt) setzen – auf der Wallkrone oben, sonst am Boden.
func versetze(p: Vector2) -> void:
	var b := ego.brakk
	var zl := ego.karte.zelle_bei(p)
	if _wallkrone(zl):
		b.oben = true
		b.posten_zelle = zl
		b.zustand = Einheit.Zustand.AUF_POSTEN
		ego.hoehe = maxf(ego.hoehe, ego.hd.H)
		p = ego.karte.mitte(zl) + Vector2(0, 12)
	else:
		b.oben = false
		b.posten_zelle = Karte.KEINE
		b.zustand = Einheit.Zustand.BODEN
		ego.hoehe = minf(ego.hoehe, 0.0)
	ego._setze_fuss(p)


# ------------------------------------------------------------------ Dash

func _dash_start() -> void:
	var d := w("dash")
	var k := clampf(_dash_laden / float(d["laden"]), 0.0, 1.0)
	_dash_laden = -1.0
	_dash_r = Vector2(ego._vorne().x, ego._vorne().z).normalized()
	_dash_von = ego._fuss2d()
	_dash_weite = lerpf(float(d["min"]), float(d["max"]), k) * Werte.ZELLE
	_dash_weg = 0.0
	_dash = 0.0
	_dash_rest = float(d["abkling"]) * trank_faktor("kuehl")
	_dash_schon = {}
	_dash_nr += 1
	ego.brakk.unverwundbar = maxf(ego.brakk.unverwundbar, float(d["dauer"]) + 0.05)
	ego._fov_puls = maxf(ego._fov_puls, 4.0 + 3.0 * k)
	ego._trauma = minf(1.0, ego._trauma + 0.1)
	klang("paul_muenzen", "hit-thud", -8.0)


## Dash ohne Laden und Abklingzeit (Sturmlauf): `r` Richtung, `weite` in Pixeln.
func zauber_dash(r: Vector2, weite: float) -> void:
	_dash_r = r.normalized()
	_dash_von = ego._fuss2d()
	_dash_weite = weite
	_dash_weg = 0.0
	_dash = 0.0
	_dash_schon = {}
	_dash_nr += 1
	ego.brakk.unverwundbar = maxf(ego.brakk.unverwundbar, float(w("dash")["dauer"]) + 0.05)
	ego._fov_puls = maxf(ego._fov_puls, 5.0)


func _dash_weiter(dt: float) -> void:
	var d := w("dash")
	_dash += dt
	var soll := minf(_dash_weite, _dash_weite * _dash / float(d["dauer"]))
	var blockiert := false
	while _dash_weg < soll - 0.01:
		var s := minf(4.0, soll - _dash_weg)
		if not ego._luft_schritt(_dash_r * s):
			blockiert = true
			break
		_dash_weg += s
	var jetzt := ego._fuss2d()
	zauber.kontakt_dash(_dash_von, jetzt, _dash_r, _dash_nr)
	var breite := float(d["breite"]) * Werte.ZELLE
	for g: Gegner in ego.spiel.ego_gegner().duplicate():
		if not is_instance_valid(g) or g._tot or _dash_schon.has(g) or ego.spiel._geschuetzt(g):
			continue
		if Geometry2D.get_closest_point_to_segment(g.position, _dash_von, jetzt).distance_to(g.position) <= breite:
			_dash_schon[g] = true
			markiere(g, float(d["mark_sek"]))
			trifft(g, float(d["schaden"]) * f().schaden_faktor(), "dash")
			ego._funke(ego._zu3d(g.position, 0.5), 0.12, GOLD)
			ego._trauma = minf(1.0, ego._trauma + 0.08)
	if blockiert or _dash_weg >= _dash_weite - 0.01:
		_dash = -1.0
		_spur_legen(_dash_von, jetzt)


## Leuchtspur am Boden auf dem Weg des Dashs – wirkt spur_sek mit dem Effekt des aktiven Rings.
func _spur_legen(a: Vector2, b: Vector2) -> void:
	if a.distance_to(b) < 4.0:
		return
	var mi := MeshInstance3D.new()
	var q := QuadMesh.new()
	var lang := a.distance_to(b) / Werte.ZELLE
	q.size = Vector2(lang, float(w("dash")["breite"]) * 0.8)
	q.orientation = PlaneMesh.FACE_Y
	mi.mesh = q
	mi.material_override = ego.fx._mat(BrakkFx._streifen(), Color(ring_farbe(), 0.7), false)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ego.hd.add_child(mi)
	var mitte := (a + b) / 2.0
	var hoehe := ego.hd.H + 0.03 if ego.brakk.oben else 0.03
	mi.position = ego._zu3d(mitte, hoehe)
	var r := b - a
	mi.rotation.y = atan2(-r.y, r.x)
	_spuren.append({"a": a, "b": b, "rest": float(w("dash")["spur_sek"]), "knoten": mi, "schon": {}})


func _spuren_weiter(dt: float) -> void:
	var d := w("dash")
	var noch: Array = []
	for s: Dictionary in _spuren:
		s["rest"] = float(s["rest"]) - dt
		var mi: MeshInstance3D = s["knoten"]
		if float(s["rest"]) <= 0.0:
			if is_instance_valid(mi):
				mi.queue_free()
			continue
		if is_instance_valid(mi):
			(mi.material_override as StandardMaterial3D).albedo_color = Color(ring_farbe(), 0.7 * clampf(float(s["rest"]) / 0.5, 0.0, 1.0))
		if ring() != "":
			var schon: Dictionary = s["schon"]
			for g: Gegner in ego.spiel.ego_gegner().duplicate():
				if not is_instance_valid(g) or g._tot or schon.has(g):
					continue
				if Geometry2D.get_closest_point_to_segment(g.position, s["a"], s["b"]).distance_to(g.position) <= float(d["breite"]) * Werte.ZELLE:
					schon[g] = true
					ring_effekt(g, float(d["schaden"]) * f().schaden_faktor(), ring(), "dash_spur")
		noch.append(s)
	_spuren = noch


# ------------------------------------------------------------------ Münzsprung (Doppelsprung)

func _muenzsprung_geht() -> bool:
	return ego._klettern < 0.0 and ego.hoehe > ego._boden() + 0.001 and not ego._doppelt_genutzt \
		and f().frei("doppelsprung") and ego.lichtwerk._anker < 0.0 and ego.lichtwerk._haken < 0.0


## Statt der Lichtplattform ein Münzfunke unter den Füßen; die Höhe ist so begrenzt, dass Paul gerade auf die
## Wallkrone kommt (höchster Punkt `hoehe` über dem Boden).
func _muenzsprung() -> void:
	ego._zaehle("spruenge")
	ego._doppelt_genutzt = true
	var ziel := ego._boden() + float(w("doppelsprung")["hoehe"])
	ego.steig = sqrt(2.0 * EgoModus.SCHWERE * maxf(0.05, ziel - ego.hoehe))
	var fuss := ego._fuss3d()
	ego.fx._einschlag(fuss, GOLD, 1.3)
	for i in 6:
		var a := TAU * i / 6.0
		ego.fx.strahl(fuss, fuss + Vector3(cos(a) * 0.35, -0.05, sin(a) * 0.35), GOLD, 0.03, 0.18)
	var k := muenz_bild()
	ego.hd.add_child(k)
	k.position = fuss
	zauber._faellt.append({"knoten": k})   # fällt wie die Münzen des Goldregens zu Boden
	klang("paul_muenzen", "ui-klick", -8.0)


# ------------------------------------------------------------------ Oberfläche

func male_waffen(g: Vector2, wpx: float) -> void:
	if traenke.granatwerfer() and not zauber.zaubert():
		traenke.male_werfer(g, wpx)   # Sondes Granatwerfer statt der Münzhand
		return
	haende.male(ego._bild, g, wpx)


func tempo_faktor() -> float:
	if zauber.zaubert():
		return 0.6 * trank_faktor("sprint")
	return (0.75 if _dash_laden >= 0.0 else 1.0) * trank_faktor("sprint")


## Hinweis unter dem Fadenkreuz: am Automaten „[F] Gacha-Automat“ (näher als das Lichtterminal).
func hinweis() -> String:
	if gacha.vor_terminal() and (ego._terminal == null or not ego._terminal.visible):
		return ego._t(tr("[F] Gacha-Automat"))
	return ""


func leiste_tasten() -> Array:
	return LEISTE


func leiste_info(was: String) -> Array:
	match was:
		"muenze":
			if traenke.granatwerfer():
				return [0.0, "%d" % traenke.magazin, _links]
			return [clampf(_takt / maxf(0.01, takt_sek()), 0.0, 1.0), "", _links]
		"dash":
			if _dash_laden >= 0.0:
				return [0.0, "%d %%" % roundi(100.0 * _dash_laden / float(w("dash")["laden"])), true]
			return [_dash_rest / (float(w("dash")["abkling"]) * trank_faktor("kuehl")), "", _dash >= 0.0]
		"elem_q", "elem_x", "elem_v":
			var n := zauber.slots.count(was.substr(5).to_upper())
			return [0.0, "×%d" % n if n > 0 else "", false]
		"zauber":
			if zielt:
				return [0.0, tr("zielen"), true]
			return [zauber.abkling / maxf(0.01, zauber.abkling_voll), vorschau.spell_name(), zauber.zaubert()]
		"blink":
			return [_blink_rest / (float(w("blink")["abkling"]) * trank_faktor("kuehl")), "", false]
	return [0.0, "", false]


func leiste_farbe() -> Color:
	return ring_farbe()


func glyphe(art: String, mitte: Vector2, px: float, farbe: Color) -> bool:
	if not GLYPHEN.has(art):
		return false
	var ton := Color.WHITE if farbe == EgoModus.LICHT or farbe == BrakkHolo.HOLO_TEXT else farbe.lightened(0.35)
	if art == "zauber" and not zauber.slots.is_empty() and not vorschau.gelernt():
		ton = Color(0.45, 0.45, 0.5, 0.9)   # noch nicht gelernt: grau
	if PaulSymbole.zeichne(ego._bild, leiste_symbol(art), mitte, 1.0, ton):
		return true
	var e := art.substr(5).to_upper() if art.begins_with("elem_") else ""
	if e != "" and farbe == EgoModus.LICHT:
		farbe = PaulZauber.FARBE[e]   # bereite Elemente in ihrer Farbe
	male_glyphe(ego._bild, art, mitte, px, farbe)
	return true


## Symbol eines Leistenfelds (PaulSymbole): auf [R] das des eingelegten Zaubers, ohne Slots der Koffer.
func leiste_symbol(art: String) -> String:
	if art == "zauber":   # keine Slots: der geschlossene Koffer
		var s := zauber.spell_jetzt()
		return s if s != "" else "koffer"
	return art


static func male_glyphe(ci: CanvasItem, art: String, mitte: Vector2, px: float, farbe: Color) -> void:
	var b: Array = GLYPHEN[art]
	var o := (mitte - Vector2((b[0] as String).length(), b.size()) * px / 2.0).round()
	for y in b.size():
		var z: String = b[y]
		for x in z.length():
			if z[x] != ".":
				ci.draw_rect(Rect2(o + Vector2(x, y) * px, Vector2(px, px)), farbe if z[x] == "#" else farbe.darkened(0.4))


## Jetons unten links neben dem Werte-Fenster (rechts daneben die Tränke), über [R] die drei Slots, rechts die Ringe.
func male_leisten(g: Vector2) -> void:
	var bild := ego._bild
	var s := 46.0
	var abst := 10.0
	var breite := LEISTE.size() * s + (LEISTE.size() - 1) * abst
	var y := roundf(g.y * 0.86) - 34.0 - 16.0 - s
	var rx := roundf((g.x - breite) / 2.0) + LEISTE.find("R") * (s + abst)
	for i in 3:
		var r := Rect2(rx + 1.0 + i * 15.0, y - 36.0, 14.0, 14.0)   # über dem Zaubernamen der Leiste
		bild.draw_rect(r.grow(1.0), Color(0.04, 0.05, 0.08, 0.75))
		if i < zauber.slots.size():
			var e: String = zauber.slots[i]
			male_glyphe(bild, "elem_" + e.to_lower(), r.get_center(), 2.0, PaulZauber.FARBE[e])
	for i in 3:   # darunter je Größe (klein, mittel, groß) die Abklingzeit als Balken
		var ab: Array = zauber.abkling_von(i + 1)
		var b := Rect2(rx + 1.0 + i * 15.0, y - 19.0, 14.0, 3.0)
		bild.draw_rect(b, Color(0.04, 0.05, 0.08, 0.75))
		var k := clampf(float(ab[0]) / maxf(0.01, float(ab[1])), 0.0, 1.0)
		bild.draw_rect(Rect2(b.position, Vector2(b.size.x * (1.0 - k), b.size.y)), Color(GOLD, 0.9) if k <= 0.0 else Color(0.6, 0.6, 0.65, 0.8))
	var sil := haupt()
	if sil != null:   # über [Shift]: Silhouette mit Restzeit-Ring
		var m := Vector2(roundf((g.x - breite) / 2.0) + LEISTE.find("shift") * (s + abst) + s / 2.0, y - 14.0)
		var k := clampf(sil.rest_sek / float(w("blink")["silhouette_sek"]), 0.0, 1.0)
		bild.draw_circle(m, 11.0, Color(0.04, 0.05, 0.08, 0.75))
		bild.draw_arc(m, 10.0, -PI / 2.0, -PI / 2.0 + TAU * k, 24, Color(PaulSilhouette.FARBE, 0.95), 2.0)
		var c := Color(PaulSilhouette.FARBE, 0.6 if sil.rest_sek > float(w("silhouette")["flackern"]) or int(sil.rest_sek * 8.0) % 2 == 0 else 0.2)
		bild.draw_circle(m + Vector2(0, -3.5), 2.5, c)
		bild.draw_rect(Rect2(m + Vector2(-3.0, -0.5), Vector2(6.0, 6.0)), c)
		if silhouetten.size() > 1:
			Stil.schreibe(bild, m + Vector2(13.0, 0.0), "×%d" % silhouetten.size(), 12, PaulSilhouette.FARBE)
	if ego.touch == null:
		var pop := clampf(1.0 - float(Time.get_ticks_msec() - _jeton_ms) / 250.0, 0.0, 1.0)
		var o := Vector2(164.0, g.y - 10.0 - 36.0)
		bild.draw_rect(Rect2(o, Vector2(78.0, 36.0)), Color(0.04, 0.05, 0.08, 0.62))
		var t := PaulZauber.bild("jeton")
		var gr := 24.0 * (1.0 + 0.25 * pop)
		var m := o + Vector2(18.0, 18.0)
		if t != null:
			bild.draw_texture_rect(t, Rect2(m - Vector2(gr, gr) / 2.0, Vector2(gr, gr)), false)
		else:
			bild.draw_circle(m, gr / 2.0, FARBE)
		Stil.schreibe(bild, Vector2(o.x + 34.0, m.y), "%d" % jetons, 18, FARBE.lightened(0.4 * pop))
		var k := float(Time.get_ticks_msec() - _verlust_ms) / 1200.0
		if k < 1.0:   # verlorene Jetons: rot, fällt nach unten und verblasst
			Stil.schreibe(bild, Vector2(o.x + 34.0, o.y - 12.0 + 26.0 * k * k), tr("−%d Jetons") % _verlust_n, 16, Color(1.0, 0.35, 0.3, 1.0 - k))
		traenke.male_leiste(bild, o + Vector2(84.0, 0.0))
	ego.ringwerk._ringleiste(g)


func male_oben(g: Vector2) -> void:
	if ego._hud_aus() or not ego._frei():
		return
	var px := maxf(2.0, floorf(g.y / 150.0))
	vorschau.male(ego._bild, g, px)
	zauber.male(ego._bild, g, px)
	_male_hinweis(g, px)
	if _dash_laden >= 0.0:
		var m := (g / 2.0).round()
		var k := clampf(_dash_laden / float(w("dash")["laden"]), 0.0, 1.0)
		var rr := 15.0 * px
		ego._bild.draw_arc(m, rr, PI * 0.65, PI * 1.35, 24, Color(1, 1, 1, 0.12), px * 0.6)
		ego._bild.draw_arc(m, rr, PI * 1.35 - PI * 0.7 * k, PI * 1.35, 24, Color(ring_farbe(), 0.85), px * 0.8)


## Hinweis unter dem Fadenkreuz: „Relais“ (Zielpunkt auf einer Silhouette), „Köder“ (Falschgeld darauf).
func _male_hinweis(g: Vector2, px: float) -> void:
	if (_dash_rest <= 0.0 or _blink_rest <= 0.0) and zauber.kontakt_voraus():
		_male_hinweis_text(g, px, tr("Kontakt"), Color("ffb070"))
		return
	var spell := zauber.spell_jetzt()
	if spell == "" or not (PaulZauber.FLAECHE.has(spell) or spell in ["gluecksbombe", "falschgeld"]) or silhouetten.is_empty():
		return
	if silhouette_bei(ziel_boden(9.0)) == null:
		return
	_male_hinweis_text(g, px, tr("Köder") if spell == "falschgeld" else tr("Relais"), PaulSilhouette.FARBE)


func _male_hinweis_text(g: Vector2, px: float, text: String, farbe: Color) -> void:
	var m := (g / 2.0).round() + Vector2(9.0 * px, 0.0)   # rechts neben dem Fadenkreuz
	var c := Color(farbe, 0.95)
	var b := 1.5 * px
	var d := maxf(1.0, px * 0.4)
	for i in 2:   # zwei Pfeile gegeneinander (⇄)
		var yy := m.y - b * 0.7 + i * b * 1.4
		var r := 1.0 if i == 0 else -1.0
		var mx := m.x + b
		ego._bild.draw_line(Vector2(mx - b * r, yy), Vector2(mx + b * r, yy), c, d)
		ego._bild.draw_line(Vector2(mx + b * r, yy), Vector2(mx + b * r * 0.3, yy - b * 0.6 * r), c, d)
	Stil.schreibe(ego._bild, m + Vector2(b * 2.0 + 6.0, 0.0), text, 16, c)


func werte_zeilen() -> Dictionary:
	var schaden := muenz_schaden()
	var pro_sek := 1.0 / maxf(0.01, takt_sek())
	var kombi := zauber.kombi()
	var zt := tr("Zauber: %s") % (kombi if kombi != "" else "–")
	if zauber.abkling > 0.0:
		zt += " · %d s" % ceili(zauber.abkling)
	var dom := zauber.dominant()
	var zusatz: Array = [
		[tr("Münze: %s") % (EgoModus.ring_kurz(ring()) if ring() != "" else tr("ohne Ring")), ring_farbe()],
		[zt, PaulZauber.FARBE[dom] if dom != "" else Stil.TEXT_BLASS],
		[tr("Jetons %d") % jetons, FARBE],
	]
	if not traenke.aktiv.is_empty():   # Wirkung je Trank steht in der Tafel des Automaten
		zusatz.append([tr("Tränke %d") % traenke.aktiv.size(), GOLD])
	if gold_faktor > 1.005:
		zusatz.append([tr("Goldmunition +%d %%") % roundi((gold_faktor - 1.0) * 100.0), GOLD])
	return {"zeilen": [
		["schaden", tr("Schaden"), "%.0f" % schaden, []],
		["takt", tr("Würfe/s"), Sprache.komma("%.1f" % pro_sek), []],
		["dps", tr("Schaden/s"), "%.0f" % (schaden * pro_sek), []],
	], "zusatz": zusatz}
