class_name NemesisBossSonde
extends NemesisBoss
## C3 (26.11., Paul): Befehl 24 – Sonde 7 tritt zu Minute 14 selbst an (35 %). Kein Benannter: eigener Datensatz
## („Sonde 7“, Titel „Kommandantin“), sie wird geborgen statt ausgeschaltet. Figur bis zu den Generierungen am 30.11.:
## ihr Porträt als schwebendes Bild (Platzhalter).
##  - Bewegung: schnell (Tempo × 1,25), schwebt mit Akku – 6 s in der Luft, dann 2 s am Boden (ihr Fenster); stößt sich von
##    Wallkronen ab, Seitwärts-Schub und Sprung.
##  - „mg“ Feuerstoß: eine rote Bahn läuft durch Brakk, dann wandern die Einschläge ihrer MP darüber – quer heraus.
##    Phase 2: gleich danach eine zweite Bahn quer dazu durch seine neue Stelle.
##  - „schub“ Luftsturz: sie steigt auf, Kreis und wachsender Schatten am Ziel, dann Sturzflug in 0,22 s; danach kniet sie
##    am Boden (ihr Fenster). Phase 2: Doppelsturz, der zweite zielt vor Brakk.
##  - „sturz“ Granaten: sie steigt und wirft eine nach der anderen im Bogen auf Brakks Stelle (wer läuft, dem laufen sie
##    nach; Phase 2: jede zweite vor ihn), der letzte Rückstoß trägt sie auf eine Krone.
##  - „ueberflug“ Tiefflug: breite Bahn quer über den Platz, sie fliegt sie ab und lässt einen Granatenteppich fallen.
##    Phase 2: Rückflug durch Brakks neue Stelle.
##  - Schrotstoß als Reaktion, wenn Brakk näher als 2 Felder kommt (0,5 s Pumpen, Rückstoß, dann gleich die Granaten).
##  - Phase 2: Heil-Impuls (einmal, 2 s Kanal, bricht bei 8 % Schaden), Scheuchfeld (10 s Sprengungen auf Brakks Weg),
##    Verstärkungsruf als letzter der Reihe (einmal: 3–4 Eliten; solange sie stehen, schwebt sie, schießt nicht und weicht
##    nicht aus).

const BILD := "res://assets/sprites/tutorial/sonde7_boss.png"   # das alte Sonde-Bild als Figur (sonde7.png ist jetzt das Porträt); später die neue Spielfigur aus Block F1
const ROT := Color("ff3b3b")
const CYAN := Color("6ee6ff")
const GRUEN := Color("7dff6a")

var bild: Sprite2D = null
var sbild := SondeBossBild.new()   # eigenes Boss-Blatt im aktuellen Design (Seite + Front, Schweben/Flug)
var _akku := 0.0                 # läuft in der Luft hoch, am Boden zurück
var am_boden := false
var _boden_rest := 0.0
var _hoehe := 0.0                # gerade (zum Steigen und Sinken)
var _boden_glatt := 0.0          # Grund unter ihr (Boden 0 / Wallkrone H), weich nachgeführt – kein Sprung über Wallkanten
var phase2 := false
var _p2_angriffe := 0
var heil_genutzt := false
var heil_gebrochen := false
var _heil_schaden := 0.0
var ruf_genutzt := false
var eliten: Array = []
var _schrot_in := 0.0
var _danach_sturz := false
var _stoss := {}                 # Rückstoß auf Brakk: {"r", "rest", "tempo"}
var _scheuch := {}               # {"rest", "in", "marke": Vector2 | INF, "marke_t"}
var akku_protokoll: Array = []   # Prüfung: je [Zeit des Wechsels in Sekunden des Duells, "luft" | "boden"]
var _uhr := 0.0
var luft := NemesisSondeLuft.new(self)   # Bilder in der Luft: Bahnen, Schatten, Strahl, Leuchtspur, Granaten
var neigung_fest := 0.0          # Sturz und Tiefflug: feste Neigung (Grad), 0 = nach der Bewegung
var _granaten: Array = []        # fliegende Granaten: {"p", "in", "r", "anteil", "gruppe"}
var _gruppe_traf := -2           # Tiefflug, der Brakk schon traf (je Flug höchstens ein Treffer)
var _wippen := 0.0


func tempo_mal() -> float:
	return Werte.BOSS_SONDE_TEMPO_MAL


func takt(_grund: float) -> float:
	return Werte.HERAUSFORDERER_AKTION_TAKT.x * 1.4


func sprung_anteil(_grund: float) -> float:
	return 0.5


func wall_abkling() -> float:
	return Werte.BOSS_SONDE_KRONE_SEK


func einrichten_figur(e: Einheit) -> void:
	var schild := e.get_node_or_null("Frontschild") as CanvasItem
	if schild != null:
		schild.visible = false
	# Boss-Blätter im aktuellen Design mit Schweben, Flug, Abheben/Landen und den Moves
	# (nemesis_sonde_bild.gd); fehlen sie, die Spielfigur aus Block F1 wie bisher.
	if sbild.anziehen(self, e):
		e.set_meta("treffer_radius", Werte.BOSS_SONDE_TREFFER_R)   # etwas breiter (Figur samt Düsen)
		e.set_meta("treffer_mitte", Werte.BOSS_SONDE_TREFFER_MITTE)
		return
	# Vorgabe Paul: „nicht nur der komische Platzhalter-Kopf“ – die Spielfigur aus Block F1 (Blatt mit Stehen, Laufen, Angriff,
	# Q/E/R), etwas größer als eine Truppe; vorher das alte Porträt als schwebendes Bild. Treffer: Mitte in Schwebehöhe
	# und ein größerer Trefferradius (order24._ziele_pflegen, EgoModus._ziel_mitte/_ziel_radius).
	if Werte.FIGUREN.has("sonde7") and ResourceLoader.exists(str(Werte.FIGUREN["sonde7"]["blatt"])):
		var d: Dictionary = (Werte.FIGUREN["sonde7"] as Dictionary).duplicate(true)
		e._sprite.einrichten(d)
		e._sprite.scale *= 1.25
		e._sprite.visible = true
		e.set_meta("treffer_radius", 0.55)
		return
	e._sprite.visible = false
	bild = Sprite2D.new()
	bild.texture = load(BILD)
	bild.scale = Vector2.ONE * 0.95
	e.add_child(bild)


func angriff_name(art: String) -> String:
	match art:
		"mg":
			return tr("Feuerstoß")
		"schub":
			return tr("Luftsturz")
		"sturz":
			return tr("Granaten")
		"ueberflug":
			return tr("Tiefflug")
	return ""


## Abheben über dem Feld, auf dem sie gerade steht (Meta „hebt_ab“; HdAnsicht/EgoModus zählen die Wallkrone des Felds
## selbst dazu). 9.12. (Paul: „wobbelt extrem, verschwindet in Erdwall und Boden“): Die Höhe zählt jetzt gegen den weich
## nachgeführten Grund – vorher sprang das Bild über jeder Wallkante um die ganze Wallhöhe (1,6 Felder) – und ohne das
## zusätzliche Sinus-Wippen (die Schwebe-Zeilen des Blatts wippen schon selbst).
func schwebe() -> float:
	var grund := _grund_hier()
	if h != null and h.einheit != null and is_instance_valid(h.einheit):
		h.einheit.set_meta("grund_bezug", grund)   # gegen diese Krone zählt „hebt_ab“ (HdAnsicht, EgoModus) – kein Bild Versatz an Wallkanten
	return maxf(0.0, hoehe_welt() - grund)


## Höhe ihrer Mitte über null (Welt), für Mündungen und Kegel.
func hoehe_welt() -> float:
	return _boden_glatt + _hoehe + _wipp()


## Weiches Auf und Ab im Schweben; am Boden und im Sturz keins.
func _wipp() -> float:
	if neigung_fest != 0.0:
		return 0.0
	return sin(_wippen * TAU / Werte.BOSS_SONDE_WIPPEN_SEK) * Werte.BOSS_SONDE_WIPPEN * clampf(_hoehe - 0.3, 0.0, 1.0)


## Wallkrone unter ihrem Feld (wie HdAnsicht sie fürs Bild nimmt).
func _grund_hier() -> float:
	var hd: Variant = spiel.get("hd") if spiel != null else null
	var e := h.einheit if h != null else null
	if hd == null or e == null or not is_instance_valid(e):
		return 0.0
	return float(hd.H) if hd._hoch(o24.karte.zelle_bei(e.position)) else 0.0


## Soll-Grund: am Boden das eigene Feld; in der Luft die höchste Krone in ihrer Breite, damit sie nicht halb in einem
## Wall daneben steckt.
func _grund_soll() -> float:
	var hier := _grund_hier()
	var hd: Variant = spiel.get("hd") if spiel != null else null
	var e := h.einheit
	if hd == null or e == null:
		return hier
	# Sprung auf eine Krone: schon im Flug auf deren Höhe steigen (sonst sprang das Bild beim Betreten der Krone hoch)
	if str(h._aktion.get("art", "")) == "sprung" and h._aktion.has("nach") and hd._hoch(o24.karte.zelle_bei(h._aktion["nach"] as Vector2)):
		return maxf(hier, float(hd.H))
	if am_boden and _hoehe < SondeBossBild.HOCH_AB:
		return hier
	var r := Werte.BOSS_SONDE_WALL_ABSTAND * Werte.ZELLE
	for d: Vector2 in [Vector2(r, 0), Vector2(-r, 0), Vector2(0, r), Vector2(0, -r)]:
		if hd._hoch(o24.karte.zelle_bei(e.position + d)):
			return maxf(hier, float(hd.H))
	return hier


func steht() -> bool:
	return am_boden and not h.greift_an()


func feuer_frei() -> bool:
	return str(h.angriff.get("art", "")) == "ruf" and str(h.angriff.get("teil", "")) == "typ"


## Geborgen statt gefallen: Bei null Leben bleibt sie mit einem Rest liegen (kampfunfähig), der Herausforderer beendet
## das Duell. Im Heil-Impuls zählt der Schaden.
func vor_treffer(menge: float) -> float:
	var e := h.einheit
	if str(h.angriff.get("art", "")) == "heil" and str(h.angriff.get("teil", "")) == "typ":
		_heil_schaden += menge
	if menge >= e.leben:
		e.kampfunfaehig = true
		return maxf(0.0, e.leben - 1.0)
	return menge


func gewichte(abstand_felder: float, _letzte: Array) -> Dictionary:
	if _danach_sturz:
		return {"sturz": 1.0}
	if phase2 and not ruf_genutzt and _p2_angriffe >= Werte.BOSS_SONDE_RUF_NACH:
		return {"ruf": 1.0}   # immer der letzte der Reihe
	var g := {"mg": 1.2, "schub": 1.0 if abstand_felder >= 3.0 else 0.5, "sturz": 1.0, "ueberflug": 1.0}
	if phase2:
		if _scheuch.is_empty():
			g["scheuch"] = 0.9
		if not heil_genutzt:
			g["heil"] = 1.4
	return g


## P1: Feuerstoß → Luftsturz · Granaten, Tiefflug (Druck) · Luftsturz · [Feuerstoß | Granaten] → Tiefflug.
## P2: einmal der Heil-Impuls, dann Scheuchfeld · Doppelsturz · Feuerstoß, Tiefflug (Druck) · Verstärkungsruf · Granaten →
## Doppelsturz. Jeder Sturz endet am Boden: Das ist ihr verwundbarer Takt, die Druckphasen dazwischen verbringt sie oben.
func abfolge(phase2: bool) -> Array:
	var f := Werte.BOSS_ABFOLGE_FENSTER * (Werte.BOSS_ABFOLGE_P2_FENSTER if phase2 else 1.0)
	var b := Werte.BOSS_ABFOLGE_BEWEGUNG
	if not phase2:
		return [s("mg", f, b, {"dann": "schub"}), s("sturz", f, b, {"druck": true}), s("ueberflug", f, b, {"druck": true}), s("schub", f, b), s(["mg", "sturz"], f, b, {"dann": "ueberflug"})]
	return [s("scheuch", f, b), s("schub", f, b), s("mg", f, b, {"druck": true}), s("ueberflug", f, b, {"druck": true}), s("ruf", f, b), s("sturz", f, b, {"dann": "schub"})]


func anker_zwang() -> bool:
	return true


func eroeffnung(phase2: bool) -> Array:
	return [s("heil", Werte.BOSS_ABFOLGE_FENSTER * Werte.BOSS_ABFOLGE_P2_FENSTER, Werte.BOSS_ABFOLGE_BEWEGUNG)] if phase2 else []


func kann(art: String, _abstand: float) -> bool:
	match art:
		"ruf":
			return phase2 and not ruf_genutzt and _p2_angriffe >= Werte.BOSS_SONDE_RUF_NACH   # immer der letzte der Reihe
		"heil":
			return phase2 and not heil_genutzt
		"scheuch":
			return phase2 and _scheuch.is_empty()
	return true


func erzwungen() -> String:
	if _danach_sturz:
		return "sturz"
	return "ruf" if kann("ruf", 0.0) else ""   # nach BOSS_SONDE_RUF_NACH Angriffen in Phase 2, wo die Abfolge auch steht


func ring_angriff(_art: String) -> String:
	return ""


func fenster_mal(art: String) -> float:
	return 0.1 if art == "schrot" else 1.0   # nach dem Schrotstoß direkt die Granaten


## So lange (s) liegt die Markierung des Angriffs am Boden.
func boden_sek(art: String) -> float:
	match art:
		"mg":
			var lauf := (Werte.BOSS_SONDE_MG_VOR + Werte.BOSS_SONDE_MG_HINTER) / Werte.BOSS_SONDE_MG_TEMPO
			return Werte.BOSS_SONDE_MG_ANSAGE + lauf + (Werte.BOSS_SONDE_MG_ANSAGE_2 + lauf if phase2 else 0.0)
		"schub":
			return Werte.BOSS_SONDE_SCHUB_ANSAGE + (Werte.BOSS_SONDE_SCHUB_ANSAGE_2 if phase2 else 0.0)
		"sturz":
			return Werte.BOSS_SONDE_STURZ_STEIGEN + Werte.BOSS_SONDE_STURZ_TAKT * _sturz_schuesse() + Werte.BOSS_SONDE_STURZ_FLUG
		"ueberflug":
			return Werte.BOSS_SONDE_FLUG_ANSAGE + 1.2 + (Werte.BOSS_SONDE_FLUG_ANSAGE_2 + 1.2 if phase2 else 0.0)
	return -1.0


# ------------------------------------------------------------------ Angriffe

func beginne(art: String) -> bool:
	var a := h.angriff
	var e := h.einheit
	var k := _brakk()
	if phase2 and art != "ruf":
		_p2_angriffe += 1
	match art:
		"mg":
			_abheben()
			a["um"] = Werte.BOSS_SONDE_MG_ANSAGE
			_bahn_mg(k, (k.position - e.position).normalized(), Werte.BOSS_SONDE_MG_ANSAGE)
			Ton.am_ort(spiel, "boss_telegraph", e.position, "tc-arc")
			return true
		"schub":
			a["teil"] = "typ"
			_sturz_ansagen(k.position, Werte.BOSS_SONDE_SCHUB_ANSAGE)
			return true
		"sturz":
			_danach_sturz = false
			_abheben()
			a["teil"] = "typ"
			a["phase"] = "steigen"
			a["angesagt"] = Werte.BOSS_SONDE_STURZ_FLUG   # so lange liegt der Zielkreis jeder Granate
			Ton.am_ort(spiel, "boss_duesenstart", e.position, "tc-arc")
			_protokoll("sturz", {"brakk": k.position, "schuesse": _sturz_schuesse()})
			return true
		"ueberflug":
			_abheben()
			a["teil"] = "typ"
			_flug_ansagen(k, Werte.BOSS_SONDE_FLUG_ANSAGE)
			return true
		"schrot":
			a["um"] = Werte.BOSS_SONDE_SCHROT_PUMPE
			Ton.am_ort(spiel, "tc-heavy", e.position)   # das Pumpen
			Ton.am_ort(spiel, "ui-klick", e.position)
			_flaeche(e.position, Werte.BOSS_SONDE_SCHROT_NAH + 1.0, Werte.BOSS_SONDE_SCHROT_PUMPE)
			return true
		"heil":
			heil_genutzt = true
			_heil_schaden = 0.0
			heil_gebrochen = false
			a["teil"] = "typ"
			a["phase"] = "heil"
			a["angesagt"] = Werte.BOSS_SONDE_HEIL_SEK
			_ring(e.position, 1.2, GRUEN, Werte.BOSS_SONDE_HEIL_SEK)
			_protokoll("heil_start")
			return true
		"scheuch":
			a["um"] = 0.6
			Ton.am_ort(spiel, "boss_telegraph", e.position, "alert")
			return true
		"ruf":
			a["um"] = Werte.BOSS_SONDE_RUF_ANSAGE
			spiel.melde(tr("Sonde 7: „Alle Einheiten – zu mir!“"), 3.0)
			Ton.spiele(spiel, "funkspruch", 2.0, 0.0, "alert")
			return true
	return false


func feuer(art: String, k: Kommandant) -> bool:
	var a := h.angriff
	var e := h.einheit
	match art:
		"mg":
			a["teil"] = "typ"
			a["phase"] = "strafen"
			a["t"] = 0.0
			return true
		"schrot":
			if e.position.distance_to(k.position) <= (Werte.BOSS_SONDE_SCHROT_NAH + 1.0) * Werte.ZELLE and k.unverwundbar <= 0.0:
				_treffe(Werte.BOSS_SONDE_SCHROT_ANTEIL, e.position)
				_stossen(e.position, Werte.BOSS_SONDE_STOSS)
			var weg := (e.position - k.position).normalized()
			var nach := e.position + weg * Werte.BOSS_SONDE_SCHROT_ZURUECK * Werte.ZELLE
			if not h._begehbar(o24.karte.zelle_bei(nach)):
				nach = e.position
			h._aktion = {"art": "lauf", "t": 0.0, "sek": 0.2, "von": e.position, "nach": nach}
			Ton.am_ort(spiel, "hit-boom", e.position)
			_danach_sturz = true
			h._bis_angriff = 0.0
			_protokoll("schrot")
			return true
		"scheuch":
			_scheuch = {"rest": Werte.BOSS_SONDE_SCHEUCH_SEK, "in": 0.0, "marke": Vector2.INF, "marke_t": 0.0}
			_protokoll("scheuch")
			return true
		"ruf":
			ruf_genutzt = true
			a["teil"] = "typ"
			a["phase"] = "ruf"
			a["t"] = 0.0
			_eliten_rufen()
			return true
	return false


func _sturz_schuesse() -> int:
	return Werte.BOSS_SONDE_STURZ_ZAHL_WUT if phase2 else Werte.BOSS_SONDE_STURZ_ZAHL


func weiter_angriff(dt: float, k: Kommandant) -> void:
	var a := h.angriff
	var t := float(a["t"])
	var e := h.einheit
	match str(a.get("phase", "")):
		"strafen":
			h.anvisiert = e.position
			_strafen(dt, k)
		"kreuz":   # Phase 2: die zweite Bahn liegt quer
			h.anvisiert = e.position
			if t >= Werte.BOSS_SONDE_MG_ANSAGE_2:
				a["phase"] = "strafen"
				a["t"] = 0.0
		"steigen":   # Granaten: sie steigt
			_hoehe = move_toward(_hoehe, Werte.BOSS_SONDE_STURZ_HOEHE, dt * Werte.BOSS_SONDE_STURZ_HOEHE / Werte.BOSS_SONDE_STURZ_STEIGEN)
			if t >= Werte.BOSS_SONDE_STURZ_STEIGEN:
				a["phase"] = "sturz"
				a["t"] = 0.0
				a["schuss"] = 0
		"sturz":
			var n := _sturz_schuesse()
			var nr := int(a["schuss"])
			if nr < n and t >= Werte.BOSS_SONDE_STURZ_TAKT * nr:
				a["schuss"] = nr + 1
				_granate_werfen(k, nr, nr == n - 1)
			if a.has("rueck_t"):
				a["rueck_t"] = float(a["rueck_t"]) + dt
				e.position = (a["rueck_von"] as Vector2).lerp(a["rueck_nach"], ease(clampf(float(a["rueck_t"]) / 0.45, 0.0, 1.0), 0.4))
			if nr >= n and t >= Werte.BOSS_SONDE_STURZ_TAKT * n + Werte.BOSS_SONDE_STURZ_FLUG * 0.5:
				h.fenster()
		"aufstieg":   # Luftsturz: sie steigt, Kreis und Schatten liegen am Ziel
			_hoehe = lerpf(float(a["von_h"]), Werte.BOSS_SONDE_SCHUB_HOEHE, 1.0 - pow(1.0 - clampf(t / (float(a["ansage"]) * 0.7), 0.0, 1.0), 2.0))
			if t >= float(a["ansage"]):
				a["phase"] = "einflug"
				a["t"] = 0.0
				a["von"] = e.position
				a["von_h"] = _hoehe
				a["von_grund"] = _boden_glatt
				a["spur"] = bg._zu3d(e.position, hoehe_welt() + 0.5)
				neigung_fest = 42.0
				Ton.am_ort(spiel, "boss_sturzflug", a["ziel"], "tc-arc")
		"einflug":
			_einflug(t, k)
		"gelandet":   # der Aufprall, dann der zweite Sturz oder ihr Fenster am Boden
			if phase2 and not bool(a.get("zweiter", false)):
				if t >= 0.16:
					a["zweiter"] = true
					_sturz_ansagen(h.vorhersage(0.4, Werte.BOSS_SONDE_SCHUB_VORHALT), Werte.BOSS_SONDE_SCHUB_ANSAGE_2)
			elif t >= 0.3:
				h.fenster()
		"anflug":   # Tiefflug: die Bahn liegt, sie geht auf Flughöhe
			_hoehe = move_toward(_hoehe, Werte.BOSS_SONDE_FLUG_HOEHE, dt * 2.4)
			if t >= float(a["ansage"]):
				a["phase"] = "flug"
				a["t"] = 0.0
				a["von"] = e.position
				a["spur"] = bg._zu3d(e.position, hoehe_welt() + 0.4)
				a["gefallen"] = 0
				neigung_fest = 8.0
				Ton.am_ort(spiel, "boss_sturzflug", e.position, "tc-arc")
		"flug":
			_ueberflug(t, k)
		"heil":
			e._sprite.bewegt(false)
			if _heil_schaden >= Werte.BOSS_SONDE_HEIL_BRUCH * e.max_leben:
				heil_gebrochen = true
				_protokoll("heil_gebrochen", {"schaden": _heil_schaden})
				spiel.melde(tr("Heil-Impuls gebrochen!"), 2.0)
				h.fenster()
			elif t >= Werte.BOSS_SONDE_HEIL_SEK:
				e.leben = minf(e.max_leben, e.leben + Werte.BOSS_SONDE_HEIL_ANTEIL * e.max_leben)
				spiel.effekte.flaeche(e.position, Werte.ZELLE * 1.2, GRUEN)
				_protokoll("heil", {"leben": e.leben})
				h.fenster()
		"ruf":   # sie schwebt, schießt nicht, weicht nicht aus
			_hoehe = move_toward(_hoehe, Werte.BOSS_SONDE_SCHWEBE, dt * 2.0)
			eliten = eliten.filter(func(x: Variant) -> bool: return Nemesis.lebt(x))
			if eliten.is_empty() or t >= Werte.BOSS_SONDE_RUF_MAX:
				_protokoll("ruf_ende", {"dauer": t, "eliten": eliten.size()})
				_p2_angriffe = 0
				_akku = 0.0
				h.fenster()


# ------------------------------------------------------------------ Strafing

## Setzt die Bahn der Einschläge durch Brakk in Richtung `r` (im Platz).
func _bahn_mg(k: Kommandant, r: Vector2, ansage: float) -> void:
	var a := h.angriff
	if r == Vector2.ZERO:
		r = Vector2.RIGHT
	a["von_mg"] = _im_platz(k.position, -r, Werte.BOSS_SONDE_MG_VOR)
	a["nach_mg"] = _im_platz(k.position, r, Werte.BOSS_SONDE_MG_HINTER)
	a["getroffen"] = false
	a["letzter"] = -1
	var lauf := (a["von_mg"] as Vector2).distance_to(a["nach_mg"]) / Werte.ZELLE / Werte.BOSS_SONDE_MG_TEMPO
	luft.bahn(a["von_mg"], a["nach_mg"], Werte.BOSS_SONDE_MG_BREITE, ansage, lauf)
	_protokoll("mg", {"von": a["von_mg"], "nach": a["nach_mg"], "ansage": ansage})


## Der Punkt `weit` Felder von `p` in Richtung `r`, höchstens bis an den Rand des Platzes.
func _im_platz(p: Vector2, r: Vector2, weit: float) -> Vector2:
	if not h.kampfplatz.aktiv():
		return p + r * weit * Werte.ZELLE
	var rand := h.kampfplatz.rechteck.grow(-0.4 * Werte.ZELLE)
	var q := p
	for i in int(weit * 4.0):
		var n := q + r * 0.25 * Werte.ZELLE
		if not rand.has_point(n):
			break
		q = n
	return q


func _strafen(dt: float, k: Kommandant) -> void:
	var a := h.angriff
	var e := h.einheit
	var von: Vector2 = a["von_mg"]
	var nach: Vector2 = a["nach_mg"]
	var r := (nach - von).normalized()
	var lang := von.distance_to(nach)
	var weg := float(a["t"]) * Werte.BOSS_SONDE_MG_TEMPO * Werte.ZELLE
	# sie fliegt die Bahn ein Stück mit, solange ihr Abstand reicht
	if e.position.distance_to(k.position) > 4.0 * Werte.ZELLE:
		var neu := e.position + r * 1.6 * Werte.ZELLE * dt
		if h._begehbar(o24.karte.zelle_bei(neu)):
			e.position = neu
	var nr := int(minf(weg, lang) / (0.55 * Werte.ZELLE))
	if nr > int(a["letzter"]):
		a["letzter"] = nr
		var p := von + r * nr * 0.55 * Werte.ZELLE + Vector2(-r.y, r.x) * randf_range(-0.28, 0.28) * Werte.ZELLE
		luft.schuss(p)
		if nr % 2 == 0:
			Ton.am_ort(spiel, "tc-blaster", p)
	if not bool(a["getroffen"]) and _auf_bahn(k.position, von, r, weg, Werte.BOSS_SONDE_MG_BREITE * 0.5) and _trifft_unten(k, e.position):
		a["getroffen"] = true
		_treffe(Werte.BOSS_SONDE_MG_ANTEIL, e.position)
		_protokoll("mg_treffer", {"quer": absf((k.position - von).dot(Vector2(-r.y, r.x))) / Werte.ZELLE})
	if weg < lang:
		return
	luft.feuer_aus()
	if phase2 and not bool(a.get("quer", false)):
		a["quer"] = true
		a["phase"] = "kreuz"
		a["t"] = 0.0
		var q := Vector2(-r.y, r.x)
		if bg._brakk_v.dot(q) < 0.0:
			q = -q   # die Einschläge kommen ihm in Laufrichtung hinterher
		Ton.am_ort(spiel, "boss_telegraph", e.position, "tc-arc")
		_bahn_mg(k, q, Werte.BOSS_SONDE_MG_ANSAGE_2)
	else:
		h.fenster()


## Steht `p` auf der Bahn, während die Front gerade darüberläuft?
func _auf_bahn(p: Vector2, von: Vector2, r: Vector2, weg: float, halb: float) -> bool:
	var d := p - von
	return absf(d.dot(Vector2(-r.y, r.x))) <= (halb + Werte.BRAKK_RUMPF) * Werte.ZELLE and absf(d.dot(r) - weg) <= 0.45 * Werte.ZELLE


## Trifft eine Wirkung am Boden Brakk – nicht im Tumble, nicht im Sprung, nicht hinter einem Wall zu `von`?
func _trifft_unten(k: Kommandant, von: Vector2) -> bool:
	return k.unverwundbar <= 0.0 and _brakk_sprung() <= Werte.BRAKK_SPRUNG_BODEN and o24.karte.sicht_frei(von, k.position)


# ------------------------------------------------------------------ Luftsturz

func _abheben() -> void:
	if am_boden:
		am_boden = false
		_akku = 0.0
		akku_protokoll.append([_uhr, "luft"])
	NemesisFx.spiele(spiel, "landung", h.einheit.position, h.boden_h(h.einheit.position), 0.7)


func _sturz_ansagen(ziel: Vector2, ansage: float) -> void:
	var a := h.angriff
	if h.kampfplatz.aktiv():
		var rand := h.kampfplatz.rechteck.grow(-0.5 * Werte.ZELLE)
		ziel = ziel.clamp(rand.position, rand.end)
	_abheben()
	neigung_fest = 0.0
	a["phase"] = "aufstieg"
	a["t"] = 0.0
	a["ansage"] = ansage
	a["angesagt"] = ansage
	a["ziel"] = ziel
	a["von_h"] = _hoehe
	_flaeche(ziel, Werte.BOSS_SONDE_SCHUB_RADIUS, ansage + Werte.BOSS_SONDE_SCHUB_FLUG)
	luft.schatten(ziel, Werte.BOSS_SONDE_SCHUB_RADIUS, ansage + Werte.BOSS_SONDE_SCHUB_FLUG)
	Ton.am_ort(spiel, "boss_duesenstart", h.einheit.position, "tc-arc")
	_protokoll("sturz_ansage", {"ziel": ziel, "t": _uhr})


func _einflug(t: float, k: Kommandant) -> void:
	var a := h.angriff
	var e := h.einheit
	var f := clampf(t / Werte.BOSS_SONDE_SCHUB_FLUG, 0.0, 1.0)
	var ziel: Vector2 = a["ziel"]
	var z := pow(f, 1.6)   # sie wird schneller
	var von: Vector2 = a["von"]
	var halt := ziel - (ziel - von).limit_length(0.9 * Werte.ZELLE)   # sie kommt am Rand der Kreismitte auf, nicht in Brakks Augen
	e.position = von.lerp(halt, z)
	_hoehe = lerpf(float(a["von_h"]), 0.0, z)
	_boden_glatt = lerpf(float(a["von_grund"]), h.boden_h(halt), z)
	var hier := bg._zu3d(e.position, hoehe_welt() + 0.5)
	luft.strahl(a["spur"], hier)
	a["spur"] = hier
	if f < 1.0:
		return
	if e.position.distance_to(k.position) < 0.9 * Werte.ZELLE:
		e.position = k.position + (von - k.position).normalized() * 0.9 * Werte.ZELLE   # nie in Brakk hinein
	neigung_fest = 0.0
	luft.einschlag(ziel, Werte.BOSS_SONDE_SCHUB_RADIUS)
	Ton.am_ort(spiel, "hit-boom", ziel)
	var weit := k.position.distance_to(ziel) / Werte.ZELLE
	var traf := k.unverwundbar <= 0.0 and _brakk_sprung() <= Werte.BRAKK_SPRUNG_BODEN and weit <= Werte.BOSS_SONDE_SCHUB_RADIUS + Werte.BRAKK_RUMPF
	if traf:
		_treffe(Werte.BOSS_SONDE_SCHUB_ANTEIL, ziel)
		_stossen(ziel, Werte.BOSS_SONDE_STOSS)
	_protokoll("schub", {"ziel": ziel, "flug": t, "t": _uhr, "traf": traf, "abstand": weit})
	_abstellen()
	am_boden = true
	_boden_rest = Werte.BOSS_SONDE_SCHUB_BODEN
	_schrot_in = maxf(_schrot_in, Werte.BOSS_SONDE_SCHUB_BODEN + 0.4)   # kniend wehrt sie sich nicht: Brakk darf heran
	a["phase"] = "gelandet"
	a["t"] = 0.0


## Nach einem Flug: auf einer Krone steht sie wie in einer Stellung, sonst auf dem nächsten freien Feld im Platz.
func _abstellen() -> void:
	var e := h.einheit
	var z := o24.karte.zelle_bei(e.position)
	if h._begehbar(z):
		e.zustand = Einheit.Zustand.BODEN
	elif o24.karte.inhalt(z) == Karte.WALL and not o24.karte.ausbau.has(z) and (not h.kampfplatz.zu() or h.kampfplatz.innen(z)):
		e.zustand = Einheit.Zustand.AUF_POSTEN
		h._wall_rest = randf_range(Werte.HERAUSFORDERER_WALL_SEK.x, Werte.HERAUSFORDERER_WALL_SEK.y)
	elif h.kampfplatz.aktiv():
		e.zustand = Einheit.Zustand.BODEN
		h._aktion = {"art": "lauf", "t": 0.0, "sek": 0.2, "von": e.position, "nach": o24.karte.mitte(h.kampfplatz._frei_innen(z))}


# ------------------------------------------------------------------ Granaten

## Eine Granate im Bogen: auf Brakks Stelle, in Phase 2 jede zweite vor ihn. Der letzte Rückstoß trägt sie zurück.
func _granate_werfen(k: Kommandant, nr: int, letzte: bool) -> void:
	var e := h.einheit
	var ziel := k.position
	if phase2 and nr % 2 == 1:
		ziel = h.vorhersage(Werte.BOSS_SONDE_STURZ_FLUG, 2.2)
	if _granaten.any(func(g: Dictionary) -> bool: return (g["p"] as Vector2).distance_to(ziel) < 0.5 * Werte.ZELLE):
		ziel += Vector2.RIGHT.rotated(randf() * TAU) * 0.8 * Werte.ZELLE   # er steht: die nächste daneben
	_granate_faellt(ziel, Werte.BOSS_SONDE_STURZ_FLUG, Werte.BOSS_SONDE_STURZ_RADIUS, Werte.BOSS_SONDE_STURZ_ANTEIL, -1)
	luft.granate(ziel, Werte.BOSS_SONDE_STURZ_FLUG, 1.5)
	Ton.am_ort(spiel, "tc-grenade", e.position)
	if not letzte:
		return
	var weg := (e.position - k.position).normalized() if e.position.distance_to(k.position) > 1.0 else Vector2.RIGHT
	var nach := e.position + weg * Werte.BOSS_SONDE_STURZ_RUECK * Werte.ZELLE
	var krone := _krone_bei(nach)
	if krone != Karte.KEINE:
		nach = o24.karte.mitte(krone)
		h._wall_rest = randf_range(Werte.HERAUSFORDERER_WALL_SEK.x, Werte.HERAUSFORDERER_WALL_SEK.y)
		e.zustand = Einheit.Zustand.AUF_POSTEN
	elif not h._begehbar(o24.karte.zelle_bei(nach)):
		nach = o24.karte.mitte(h.kampfplatz._frei_innen(o24.karte.zelle_bei(nach))) if h.kampfplatz.aktiv() else e.position
	h.angriff["rueck_von"] = e.position   # weiter_angriff() trägt sie dorthin, noch im Angriff
	h.angriff["rueck_nach"] = nach
	h.angriff["rueck_t"] = 0.0
	_protokoll("sturz_rueck", {"krone": krone != Karte.KEINE})


## Eine Granate schlägt nach `sek` bei `p` auf. `gruppe` ≥ 0: aus der Gruppe trifft höchstens eine (Tiefflug, die
## Bahn liegt schon), sonst bekommt sie ihren eigenen Zielkreis.
func _granate_faellt(p: Vector2, sek: float, radius: float, anteil: float, gruppe: int) -> void:
	_granaten.append({"p": p, "in": sek, "r": radius, "anteil": anteil, "gruppe": gruppe})
	if gruppe < 0:
		_flaeche(p, radius, sek)


func _granaten_weiter(dt: float, k: Kommandant) -> void:
	for g: Dictionary in _granaten.duplicate():
		g["in"] = float(g["in"]) - dt
		if float(g["in"]) > 0.0:
			continue
		_granaten.erase(g)
		var p: Vector2 = g["p"]
		var gr := int(g["gruppe"])
		luft.knall(p, 0.85 if gr < 0 else 1.1)
		var weit := k.position.distance_to(p) / Werte.ZELLE
		if k.unverwundbar <= 0.0 and _brakk_sprung() <= Werte.BRAKK_SPRUNG_BODEN and weit <= float(g["r"]) + Werte.BRAKK_RUMPF and gr != _gruppe_traf:
			if gr >= 0:
				_gruppe_traf = gr
			h.treffe_als("ueberflug" if gr >= 0 else "sturz", h.schaden() * float(g["anteil"]), p)
			_protokoll("granate_treffer", {"abstand": weit, "r": float(g["r"])})


# ------------------------------------------------------------------ Tiefflug

## Die Bahn: von ihr durch Brakk bis an den Rand des Platzes.
func _flug_ansagen(k: Kommandant, ansage: float) -> void:
	var a := h.angriff
	var e := h.einheit
	var r := (k.position - e.position).normalized()
	if e.position.distance_to(k.position) < 1.5 * Werte.ZELLE:   # er steht unter ihr: die Bahn führt durch die Platzmitte
		r = (h.kampfplatz.rechteck.get_center() - k.position).normalized() if h.kampfplatz.aktiv() else Vector2.RIGHT
	a["nach_flug"] = _im_platz(k.position, r, 20.0)
	a["phase"] = "anflug"
	a["t"] = 0.0
	a["ansage"] = ansage
	a["angesagt"] = ansage
	h._salven += 1
	a["gruppe"] = h._salven
	var flug := e.position.distance_to(a["nach_flug"]) / Werte.ZELLE / Werte.BOSS_SONDE_FLUG_TEMPO
	luft.bahn(e.position, a["nach_flug"], Werte.BOSS_SONDE_FLUG_BREITE, ansage, flug + Werte.BOSS_SONDE_FLUG_FALL)
	Ton.am_ort(spiel, "boss_duesenstart", e.position, "tc-arc")
	_protokoll("flug_ansage", {"von": e.position, "nach": a["nach_flug"], "ansage": ansage})


func _ueberflug(t: float, k: Kommandant) -> void:
	var a := h.angriff
	var e := h.einheit
	var von: Vector2 = a["von"]
	var nach: Vector2 = a["nach_flug"]
	var lang := von.distance_to(nach)
	var weg := minf(lang, t * Werte.BOSS_SONDE_FLUG_TEMPO * Werte.ZELLE)
	var r := (nach - von).normalized()
	e.position = von + r * weg
	var hier := bg._zu3d(e.position, hoehe_welt() + 0.4)
	if (a["spur"] as Vector3).distance_to(hier) > 0.3:
		luft.strahl(a["spur"], hier)
		a["spur"] = hier
	var schritt := Werte.BOSS_SONDE_FLUG_ABSTAND * Werte.ZELLE
	while (int(a["gefallen"]) + 1) * schritt <= weg:
		a["gefallen"] = int(a["gefallen"]) + 1
		var p := von + r * int(a["gefallen"]) * schritt
		_granate_faellt(p, Werte.BOSS_SONDE_FLUG_FALL, Werte.BOSS_SONDE_FLUG_BREITE * 0.5, Werte.BOSS_SONDE_FLUG_ANTEIL, int(a["gruppe"]))
		luft.granate(p, Werte.BOSS_SONDE_FLUG_FALL, 0.0)
	if weg < lang:
		return
	neigung_fest = 0.0
	if phase2 and not bool(a.get("rueck", false)):
		a["rueck"] = true
		_flug_ansagen(k, Werte.BOSS_SONDE_FLUG_ANSAGE_2)
		return
	_abstellen()
	if e.position.distance_to(k.position) < 2.0 * Werte.ZELLE and h.kampfplatz.aktiv():   # nicht auf Brakk enden, der am Rand steht
		var zur_mitte := k.position + (h.kampfplatz.rechteck.get_center() - k.position).limit_length(4.0 * Werte.ZELLE)
		e.zustand = Einheit.Zustand.BODEN
		h._aktion = {"art": "lauf", "t": 0.0, "sek": 0.4, "von": e.position, "nach": o24.karte.mitte(h.kampfplatz._frei_innen(o24.karte.zelle_bei(zur_mitte)))}
	h.fenster()


## Eine Wallkrone innen nahe `p` (2 Felder), keine Stellung.
func _krone_bei(p: Vector2) -> Vector2i:
	var karte: Karte = o24.karte
	var c := karte.zelle_bei(p)
	var beste := Karte.KEINE
	var weit := INF
	for dy in range(-2, 3):
		for dx in range(-2, 3):
			var z := c + Vector2i(dx, dy)
			if karte.inhalt(z) == Karte.WALL and not karte.ausbau.has(z) and (not h.kampfplatz.zu() or h.kampfplatz.innen(z)) and Vector2(dx, dy).length() < weit:
				weit = Vector2(dx, dy).length()
				beste = z
	return beste


## Rote Fläche am Boden (Radius in Feldern) mit Ring, so lange `sek`.
func _flaeche(p: Vector2, radius: float, sek: float) -> void:
	_ring(p, radius, ROT, sek)
	h._treffbereich(p, radius, sek)
	spiel.effekte.warnung(p, _bg(sek) * Werte.BRAKK_TEMPO)


## Brakk fliegt `weit` Felder von `von` weg (über die Ego-Sicht, Mauern und Lichtwand halten ihn).
func _stossen(von: Vector2, weit: float) -> void:
	var k := _brakk()
	var r := (k.position - von).normalized() if k.position.distance_to(von) > 1.0 else Vector2.RIGHT
	_stoss = {"r": r, "rest": Werte.BOSS_SONDE_STOSS_SEK, "tempo": weit / Werte.BOSS_SONDE_STOSS_SEK}
	_protokoll("stoss")


func _eliten_rufen() -> void:
	var kp := h.kampfplatz
	var k := _brakk()
	var n := randi_range(Werte.BOSS_SONDE_RUF_ZAHL, Werte.BOSS_SONDE_RUF_ZAHL + 1)
	var arten := ["technogunner", "scharfschuetze", "plasmawerfer"]
	for i in n:
		var ziel := kp.mitte + Vector2i(randi_range(-6, 5), randi_range(-4, 3))
		var z := kp._frei_innen(ziel) if kp.aktiv() else o24.karte.zelle_bei(h.einheit.position)
		if o24.karte.mitte(z).distance_to(k.position) < 4.0 * Werte.ZELLE:
			z = kp._frei_innen(kp.mitte + Vector2i(-6 if k.position.x > o24.karte.mitte(kp.mitte).x else 5, -1 + i)) if kp.aktiv() else z
		var art: String = arten[i % arten.size()]
		var e := o24._neue_truppe(art, h._fabrik_fuer(art), 4)
		e.set_meta("kampfplatz_erlaubt", true)
		e.position = o24.karte.mitte(z)
		e._punkte.clear()
		spiel.effekte.flaeche(e.position, Werte.ZELLE * 0.8, Order24.TECHNO_FARBE)
		eliten.append(e)
	Ton.spiele(spiel, "tc-grenade", 0.0)
	_protokoll("ruf", {"eliten": n})


# ------------------------------------------------------------------ jeden Schritt

func immer(dt: float, k: Kommandant) -> void:
	_uhr += dt
	_wippen += dt
	var e := h.einheit
	# Akku: 6 s in der Luft, 2 s am Boden – außer beim Verstärkungsruf (dann dauerhaft oben) und während eines Angriffs
	var ruf := feuer_frei()
	if not ruf:
		if am_boden:
			_boden_rest -= dt
			if _boden_rest <= 0.0:
				am_boden = false
				_akku = 0.0
				akku_protokoll.append([_uhr, "luft"])
		else:
			_akku += dt
			if _akku >= Werte.BOSS_SONDE_LUFT_SEK and not h.greift_an():
				am_boden = true
				_boden_rest = Werte.BOSS_SONDE_BODEN_SEK
				akku_protokoll.append([_uhr, "boden"])
		var fliegt_selbst := str(h.angriff.get("art", "")) in ["sturz", "schub", "ueberflug"] and str(h.angriff.get("teil", "")) == "typ"
		if not fliegt_selbst:
			neigung_fest = 0.0
			# weich (schnell in der Mitte, sanft am Ende) statt gleichförmig – die Landung setzt sauber auf
			var soll := 0.0 if am_boden else Werte.BOSS_SONDE_SCHWEBE
			if str(h._aktion.get("art", "")) != "sprung":   # im Sprung hebt sie schon der Bogen
				_hoehe = move_toward(_hoehe, soll, dt * maxf(0.8, 3.2 * minf(1.0, absf(soll - _hoehe) / 0.6)))
	if str(h.angriff.get("phase", "")) != "einflug":   # im Sturz führt _einflug() den Grund mit
		_boden_glatt = move_toward(_boden_glatt, _grund_soll(), dt * Werte.BOSS_SONDE_GRUND_TEMPO)
	if h._aktion.is_empty() or h.greift_an():
		e.set_meta("hebt_ab", schwebe())   # auch wenn ein Sprung auf den Angriff wartet (sonst blieb die alte Höhe stehen)
	if bild != null:
		bild.modulate = e._sprite.modulate   # rotes Aufleuchten der Ansage
		bild.flip_h = e._sprite.flip_h
	if str(h.angriff.get("art", "")) == "mg" and str(h.angriff.get("teil", "")) == "ansage":
		h.anvisiert = e.position
	# Rückstoß auf Brakk
	if not _stoss.is_empty() and spiel.ego != null:
		var s := (_stoss["r"] as Vector2) * float(_stoss["tempo"]) * Werte.ZELLE * dt
		spiel.ego._schritt(Vector2(s.x, 0.0))
		spiel.ego._schritt(Vector2(0.0, s.y))
		_stoss["rest"] = float(_stoss["rest"]) - dt
		if float(_stoss["rest"]) <= 0.0:
			_stoss = {}
	# Schrotstoß: Brakk zu nah
	_schrot_in -= dt
	if _schrot_in <= 0.0 and not ruf and e.position.distance_to(k.position) < Werte.BOSS_SONDE_SCHROT_NAH * Werte.ZELLE:
		var art := str(h.angriff.get("art", ""))
		if art not in ["schrot", "sturz", "heil", "ruf", "schub", "ueberflug"]:
			_schrot_in = Werte.BOSS_SONDE_SCHROT_PAUSE
			h._aktion = {}
			h.beginne_angriff("schrot")
	if _danach_sturz and not h.greift_an():
		h._bis_angriff = 0.0   # nach dem Schrotstoß gleich die Granaten
	_scheuch_weiter(dt, k)
	_granaten_weiter(dt, k)
	if str(h.angriff.get("phase", "")) != "strafen":
		luft.feuer_aus()
	sbild.weiter(dt, k)   # Bild (Zeile, Blatt, Blick)
	luft.weiter(dt)


## Scheuchfeld: alle 1,5 s eine rot markierte Sprengung auf Brakks Feld oder dem nächsten auf seinem wahrscheinlichen Weg.
func _scheuch_weiter(dt: float, k: Kommandant) -> void:
	if _scheuch.is_empty():
		return
	_scheuch["rest"] = float(_scheuch["rest"]) - dt
	_scheuch["in"] = float(_scheuch["in"]) - dt
	if _scheuch["marke"] != Vector2.INF:
		_scheuch["marke_t"] = float(_scheuch["marke_t"]) + dt
		if float(_scheuch["marke_t"]) >= Werte.BOSS_SONDE_SCHEUCH_MARKE:
			var p: Vector2 = _scheuch["marke"]
			spiel.effekte.flaeche(p, Werte.BOSS_SONDE_SCHEUCH_RADIUS * Werte.ZELLE, Color("ff9a3d"))
			luft.knall(p, 0.9)
			if k.unverwundbar <= 0.0 and _brakk_sprung() <= Werte.BRAKK_SPRUNG_BODEN and k.position.distance_to(p) <= (Werte.BOSS_SONDE_SCHEUCH_RADIUS + Werte.BRAKK_RUMPF) * Werte.ZELLE:
				_treffe(Werte.BOSS_SONDE_SCHEUCH_ANTEIL, p)
			_protokoll("scheuch_knall", {"marke": float(_scheuch["marke_t"])})
			_scheuch["marke"] = Vector2.INF
	if float(_scheuch["in"]) <= 0.0 and float(_scheuch["rest"]) > 0.0:
		_scheuch["in"] = Werte.BOSS_SONDE_SCHEUCH_TAKT
		var p := _scheuch_ziel(k)
		_scheuch["marke"] = p
		_scheuch["marke_t"] = 0.0
		_flaeche(p, Werte.BOSS_SONDE_SCHEUCH_RADIUS, Werte.BOSS_SONDE_SCHEUCH_MARKE)
	if float(_scheuch["rest"]) <= 0.0 and _scheuch["marke"] == Vector2.INF:
		_scheuch = {}


## Brakks Feld; läuft er, das Feld vor ihm; sonst halb so oft das Nachbarfeld, auf dem er sich im Lauf am meisten aufhielt.
func _scheuch_ziel(k: Kommandant) -> Vector2:
	var karte: Karte = o24.karte
	var hier := karte.zelle_bei(k.position)
	if bg._brakk_v.length() > 20.0:
		return karte.mitte(karte.zelle_bei(k.position + bg._brakk_v.normalized() * Werte.ZELLE))
	if randf() < 0.5 and h.nem.lernen != null:
		var beste := hier
		var wert := 0.0
		for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 1), Vector2i(-1, 1), Vector2i(1, -1), Vector2i(-1, -1)]:
			var z := hier + d
			var a := float(h.nem.lernen.aufenthalt.get(z, 0.0))
			if a > wert and karte.ist_begehbar(z) and karte.ist_frei(z):
				wert = a
				beste = z
		return karte.mitte(beste)
	return karte.mitte(hier)


func wut() -> void:
	phase2 = true
	var schild := h.einheit.get_node_or_null("Frontschild") as CanvasItem
	if schild != null:
		schild.visible = false


## Duell vorbei: die Eliten des Rufs beamen weg, sie selbst wird geborgen (kein [E]).
func ende() -> void:
	for x: Variant in eliten:
		if Nemesis.lebt(x):
			h.nem._wegbeamen(x as Einheit, true)
	eliten.clear()
	_scheuch = {}
	_stoss = {}
	_granaten.clear()
	luft.ende()
	var e := h.einheit
	if e != null and is_instance_valid(e) and e.kampfunfaehig:
		sbild.bergung()   # auf die Knie, bis der Beam sie holt
		e.get_tree().create_timer(Werte.HERAUSFORDERER_ENDE_LUPE_SEK + 0.4, true, false, true).timeout.connect(func() -> void:
			if is_instance_valid(e):
				h.nem._wegbeamen(e, true))
