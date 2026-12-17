class_name BrakkUebung
extends RefCounted
## Übungsgelände-Extras (Brakk-Tutorial, Hangar): drei abgegrenzte Bereiche mit Torbogen (BrakkUebungsplan) –
## Schießstand (cyan) mit Pult, Parkour (gelb) und Gefecht (rot) mit Pult –, die Anzeige oben und die Bedienung.
## Gebaut und je Bild weitergeschaltet von BrakkTutorial._hangar_weiter.
## Pulte (BrakkPult): anschauen und [F] (Handy: Kontextknopf). Schießstand: Leicht / Normal / Schwer wählen, Start →
## 3-2-1 → Challenge, danach Ergebnistafel; [F] auf Start beginnt neu. Gefecht: Start → Probewelle durch die Hangartore,
## jeder Abschuss zählt Punkte (mit Serie), eine Figur an der Basis beendet die Serie. Betreten löst nichts aus.
## Parkour: wer das Startfeld unter dem Bogen verlässt, läuft auf Zeit („Los!“ am Bogen), das Zielfeld stoppt
## (Bestzeit im Profil); wer umdreht oder den Lauf verlässt, beginnt am Start neu.

const BESTZEIT := "brakk_parkour_bestzeit"
const GEFECHT_REKORD := "brakk_gefecht_rekord"
const FARBE_STAND := Color("4de0e8")
const FARBE_PARKOUR := Color("f0c040")
const FARBE_START := Color("74b3bb")
const FARBE_ZIEL := Color("f0c040")
const FARBE_GEFECHT := Color("c8322e")
const SERIE_JE := 3
const SERIE_MAX := 4
const BAU := 0                          # main.Phase.BAU
const GLEICH_WINKEL := 4.0              # Grad: so nah beieinander gilt der Blick als Gleichstand (dann das Nähere)
const TERMINAL_REICH := 2.5             # Felder (wie BrakkRinge._am_terminal)

var tut: BrakkTutorial
var spiel: Node
var anzeige: Anzeige
var start := Karte.KEINE                # Parkour
var ziel := Karte.KEINE
var lauf := -1.0                        # Parkourzeit (−1 = läuft nicht)
var _auf_start := false
var _bogen_parkour: Label3D
var _ziel_schild: Label3D
var _letzte_zeit := -1.0
var stand_pult: BrakkPult
var gefecht_pult: BrakkPult
var gefecht := false
var gefecht_zeit := 0.0
var gefecht_punkte := 0
var gefecht_serie := 0
var _beobachtet := {}                   # Gegner -> [Leben, Punkte]
var _ziel: Array = []                   # [Pult, Tasten-id] der Taste, die [F] gerade drücken würde
var boegen := {}                        # Bereich -> [Mitte (Felder), Schild]


## Vorwärmen: Kacheln, Zielfiguren und Klänge des Übungsgeländes im Hintergrund laden, bevor der Einstieg fertig ist
## (EinstiegBereit wartet darauf); die geladenen Dateien bleiben gehalten.
const VORWAERMEN: Array[String] = [
	"res://assets/neu/ego/hangar/boden_hex.png", "res://assets/neu/ego/hangar/boden_rost.png",
	"res://assets/neu/ego/hangar/wand_paneel.png",
	"res://assets/neu/ego/schiessstand/ziel_hund.png", "res://assets/neu/ego/schiessstand/ziel_schild.png",
	"res://assets/neu/ego/schiessstand/ziel_flink.png", "res://assets/neu/ego/schiessstand/ziel_geisel.png",
	"res://assets/neu/ego/schiessstand/ziel_sprenger.png", "res://assets/neu/ego/schiessstand/ziel_sphaere.png",
	"res://assets/ton/stand-ziel-hoch.wav", "res://assets/ton/stand-treffer.wav",
	"res://assets/ton/stand-serie.wav", "res://assets/ton/stand-ende.wav"]
static var _gehalten: Array[Resource] = []


static func vorwaermen() -> void:
	if not _gehalten.is_empty():
		return
	for p: String in VORWAERMEN:
		if ResourceLoader.exists(p):
			ResourceLoader.load_threaded_request(p)
	EinstiegBereit.anmelden(BrakkUebung._vorgewaermt)


## 0..1: Anteil der fertig geladenen Dateien (fertige werden übernommen und gehalten).
static func _vorgewaermt() -> float:
	var fertig := 0
	for p: String in VORWAERMEN:
		var st := ResourceLoader.load_threaded_get_status(p)
		if st == ResourceLoader.THREAD_LOAD_LOADED:
			var r := ResourceLoader.load_threaded_get(p)
			if r != null and not _gehalten.has(r):
				_gehalten.append(r)
		if st != ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			fertig += 1
	return float(fertig) / float(VORWAERMEN.size())


func _init(t: BrakkTutorial) -> void:
	tut = t
	spiel = t.spiel
	var ebene := CanvasLayer.new()
	ebene.layer = 20
	ebene.name = "UebungAnzeige"   # sprache: fest (Knotenname)
	tut.add_child(ebene)
	anzeige = Anzeige.new()
	anzeige.uebung = self
	anzeige.set_anchors_preset(Control.PRESET_FULL_RECT)
	anzeige.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ebene.add_child(anzeige)


# ------------------------------------------------------------------ Aufbau

## Bereiche, Bögen und Pulte bauen (einmal, sobald die Halle steht).
func einrichten(hangar: BrakkHangar, plan: BrakkUebungsplan) -> void:
	_schiessstand(hangar, plan)
	_parkour(hangar, plan)
	_gefecht_bauen(hangar, plan)


func _schiessstand(hangar: BrakkHangar, plan: BrakkUebungsplan) -> void:
	var ss := tut._ss
	if ss == null:
		return
	var d := ss.richtung
	var quer := Vector2(-d.y, d.x)
	var s := Vector2(ss.stand) + Vector2(0.5, 0.5)
	if not ss.bahnen.is_empty() and plan != null and plan.zellen.has("stand"):
		var bogen := BrakkUebungsplan.stand_bogen(ss.stand, d)
		hangar.bereich(plan.zellen["stand"], FARBE_STAND, [[bogen, 2.6]])
		boegen["stand"] = [bogen, hangar.torbogen(bogen, quer, 2.2, FARBE_STAND, tut.tr("SCHIESSSTAND"))]
	elif ss.bahnen.is_empty() or ss.bahnen[0]["halb"] == 0.0:
		s = Vector2(tut._brakk_zelle()) + Vector2(0.5, 0.5) + d   # feste Figuren: Pult vor Brakks Start
	# Pult neben dem Schützenplatz, auf der Seite zum Start, Vorderseite zur Bahnmitte (frei von Theke und Kisten)
	var seite := -1.0 if quer.dot(Vector2(tut._brakk_zelle()) + Vector2(0.5, 0.5) - s) < 0.0 else 1.0
	var tasten: Array = []
	if Werte.SCHIESSSTAND_STUFEN:
		for st: String in ["leicht", "normal", "schwer"]:
			tasten.append({"id": st, "text": tut.tr(BrakkTutorial.STUFEN_NAME[st]), "farbe": BrakkTutorial.STUFEN_FARBE[st]})
	tasten.append({"id": "start", "text": tut.tr("START"), "farbe": FARBE_ZIEL})
	stand_pult = BrakkPult.new()
	hangar.add_child(stand_pult)
	stand_pult.bauen(s + quer * seite * 2.0, -quer * seite, tasten, FARBE_STAND)
	stand_pult.gewaehlt = tut._stufe


func _parkour(hangar: BrakkHangar, plan: BrakkUebungsplan) -> void:
	var k: Karte = spiel.karte
	var platz := tut._platz
	if platz == Karte.KEINE or tut._wall_a.is_empty():
		return
	start = platz
	for dx: int in [-16, -15, -17, -18, -14]:
		var z := platz + Vector2i(dx, 0)
		if k.in_karte(z) and k.ist_begehbar(z) and k.ist_frei(z):
			ziel = z
			break
	if ziel == Karte.KEINE:
		return
	var zellen: Array[Vector2i] = plan.parkour_zellen(platz) if plan != null else []
	if zellen.is_empty():
		for x in range(ziel.x, platz.x + 1):
			for dy in [-1, 0, 1]:
				zellen.append(Vector2i(x, platz.y + dy))
	var bogen := BrakkUebungsplan.parkour_bogen(platz)
	var ende := Vector2(float(ziel.x), float(platz.y) + 0.5)
	hangar.bereich(zellen, FARBE_PARKOUR, [[bogen, 3.4], [ende, 3.4]])
	_bogen_parkour = hangar.torbogen(bogen, Vector2(0, 1), 2.8, FARBE_PARKOUR, tut.tr("PARKOUR"))
	boegen["parkour"] = [bogen, _bogen_parkour]
	hangar.feld_marke(tut._feld3(start), FARBE_START)
	hangar.feld_marke(tut._feld3(ziel), FARBE_ZIEL)
	_schild(hangar, tut.tr("START"), start, FARBE_START)
	_ziel_schild = hangar.schild("", tut._feld3(ziel), 1.6)
	_ziel_schild.font_size = 30
	_ziel_schild.modulate = FARBE_ZIEL


func _gefecht_bauen(hangar: BrakkHangar, plan: BrakkUebungsplan) -> void:
	if plan == null or plan.gefecht == Karte.KEINE:
		return
	var g := Vector2(plan.gefecht) + Vector2(0.5, 0.5)
	var zum_start := Vector2(tut._brakk_zelle()) + Vector2(0.5, 0.5) - g
	var d := Vector2(signf(zum_start.x), 0.0) if absf(zum_start.x) >= absf(zum_start.y) else Vector2(0.0, signf(zum_start.y))
	var bogen := g + d * 1.5
	hangar.bereich(plan.zellen["gefecht"], FARBE_GEFECHT, [[bogen, 2.0]])
	boegen["gefecht"] = [bogen, hangar.torbogen(bogen, Vector2(-d.y, d.x), 1.7, FARBE_GEFECHT, tut.tr("GEFECHT"))]
	gefecht_pult = BrakkPult.new()
	hangar.add_child(gefecht_pult)
	gefecht_pult.bauen(g - d * 0.3, d, [{"id": "gefecht", "text": tut.tr("START"), "farbe": FARBE_GEFECHT}], FARBE_GEFECHT)


func _schild(hangar: BrakkHangar, text: String, z: Vector2i, farbe: Color) -> void:
	var l := hangar.schild(text, tut._feld3(z), 0.3)
	l.font_size = 18
	l.modulate = farbe


# ------------------------------------------------------------------ Je Bild

func weiter(echt: float) -> void:
	if spiel.kommandant == null:
		return
	var hier := tut._brakk_zelle()
	_ziel = f_ziel()
	for p: BrakkPult in [stand_pult, gefecht_pult]:
		if p != null:
			p.im_blick = str(_ziel[1]) if not _ziel.is_empty() and _ziel[0] == p else ""
			p.weiter(echt)
	_parkour_weiter(hier, echt)
	_gefecht(echt)
	_tafeln()
	anzeige.queue_redraw()


## Infotafeln an den Pulten und am Parkour.
func _tafeln() -> void:
	if stand_pult != null:
		var st := tut._stufe
		stand_pult.gewaehlt = st
		stand_pult.info.text = "%s · %s\n%s" % [tut.tr(BrakkTutorial.STUFEN_NAME[st]),
			tut.tr("Rekord %d") % int(Profil.einstellung(tut._rekord_name(st), 0)), tut.tr(BrakkTutorial.STUFEN_SATZ[st])]
		var laeuft := tut._challenge > 0.0 or tut._zaehlen > 0.0
		stand_pult.setze_text("start", tut.tr("NOCHMAL") if tut._ergebnis >= 0 and not laeuft else tut.tr("START"))
		stand_pult.tafel.visible = tut._ergebnis >= 0 and not laeuft
		if stand_pult.tafel.visible:
			stand_pult.tafel.text = "%s\n%s" % [tut.tr("ERGEBNIS: %d PUNKTE") % tut._ergebnis,
				tut.tr("Rekord %d · [F] auf Nochmal") % int(Profil.einstellung(tut._rekord_name(st), 0))]
	if gefecht_pult != null:
		gefecht_pult.info.text = "%s\n%s" % [tut.tr("Probewelle durchs Tor"),
			tut.tr("Rekord %d") % int(Profil.einstellung(GEFECHT_REKORD, 0))]
	if _ziel_schild != null:
		var best := float(Profil.einstellung(BESTZEIT, 0.0))
		var zeile := tut.tr("Bestzeit %.2f s") % best if best > 0.0 else tut.tr("noch keine Bestzeit")
		_ziel_schild.text = tut.tr("ZIEL") + "\n" + (tut.tr("Zeit %.2f s") % _letzte_zeit + " · " if _letzte_zeit > 0.0 else "") + zeile
	if _bogen_parkour != null:
		_bogen_parkour.text = tut.tr("LOS!") if lauf >= 0.0 else tut.tr("PARKOUR")


## Die Pulttaste, die [F] drücken würde: [Pult, id] oder []. Angeschaut muss sie sein; steht Brakk zugleich am
## Lichtterminal, gilt das genauer Angeschaute, bei Gleichstand das Nähere.
func f_ziel() -> Array:
	var ego: EgoModus = spiel.ego
	if ego == null or spiel.hd == null or ego.hilfe != null or (ego._terminal != null and ego._terminal.visible):
		return []
	var kamera: Camera3D = (spiel.hd as Node).get("kamera")
	var fuss: Vector2 = (ego._fuss2d() - spiel.karte.position) / float(Werte.ZELLE)
	var bestes: Array = []
	for p: BrakkPult in [stand_pult, gefecht_pult]:
		if p == null:
			continue
		var t := p.taste_im_blick(kamera, fuss)
		if not t.is_empty() and (bestes.is_empty() or float(t[1]) < float(bestes[2])):
			bestes = [p, t[0], t[1], t[2]]
	if bestes.is_empty():
		return []
	var term := _terminal(kamera, fuss)
	if not term.is_empty():
		var w := float(bestes[2])
		var tw := float(term[0])
		if tw + GLEICH_WINKEL < w or (absf(tw - w) <= GLEICH_WINKEL and float(term[1]) < float(bestes[3])):
			return []   # das Lichtterminal ist gemeint
	return [bestes[0], bestes[1]]


## Lichtterminal in Reichweite? [Blickwinkel in Grad, Abstand in Feldern] oder [].
func _terminal(kamera: Camera3D, fuss: Vector2) -> Array:
	var k: Karte = spiel.karte
	var ego: EgoModus = spiel.ego
	if spiel.phase != BAU or k.basis == Karte.KEINE or ego.brakk.oben:
		return []
	var m := (k.mitte(k.basis) - k.position) / float(Werte.ZELLE)
	var abstand := fuss.distance_to(m)
	if abstand > TERMINAL_REICH:
		return []
	var zu := Vector3(m.x, 1.0, m.y) - kamera.global_position
	return [rad_to_deg((-kamera.global_basis.z).angle_to(zu)), abstand]


## Text der Taste im Blick für Hinweis und Kontextknopf („“ = keine).
func f_text() -> String:
	if _ziel.is_empty():
		return ""
	return (_ziel[0] as BrakkPult).text_von(str(_ziel[1]))


## [F]: die angeschaute Taste drücken.
func druecken() -> bool:
	var z := f_ziel()
	if z.is_empty():
		return false
	var id := str(z[1])
	Ton.spiele(spiel, "ui-klick-neu", 0.0, 0.0, "ui-klick")
	match id:
		"leicht", "normal", "schwer":
			tut._stufe = id
			tut._ergebnis = -1
		"start":
			tut.challenge_starten(tut._stufe)
		"gefecht":
			gefecht_starten()
	return true


# ------------------------------------------------------------------ Parkour

func _parkour_weiter(hier: Vector2i, echt: float) -> void:
	if start == Karte.KEINE or ziel == Karte.KEINE:
		return
	if spiel.phase != BAU:
		lauf = -1.0
		return
	if hier == start:
		_auf_start = true
		lauf = -1.0
	elif _auf_start:
		_auf_start = false
		if hier.x < start.x and absi(hier.y - start.y) <= 1:
			lauf = 0.0   # los: unter dem Bogen hinaus nach links
			Ton.spiele(spiel, "stand-ziel-hoch", -4.0, 0.0, "ui-klick")
	if lauf < 0.0:
		return
	lauf += echt
	if hier.x > start.x or absi(hier.y - start.y) > 2:
		lauf = -1.0   # umgedreht oder vom Kurs: am Start neu beginnen
		spiel.melde(tut.tr("Parkour abgebrochen – am Startbogen neu beginnen."), 2.5)
		return
	if hier == ziel:
		var best := float(Profil.einstellung(BESTZEIT, 0.0))
		_letzte_zeit = lauf
		if best <= 0.0 or lauf < best:
			Profil.setze_einstellung(BESTZEIT, lauf)
			spiel.melde(tut.tr("Parkour: neue Bestzeit %.2f s!") % lauf, 3.5)
			Ton.spiele(spiel, "stand-serie", 0.0, 0.0, "ui-klick-neu")
		else:
			spiel.melde(tut.tr("Parkour: %.2f s (Bestzeit %.2f s)") % [lauf, best], 3.0)
			Ton.spiele(spiel, "stand-ende", -4.0, 0.0, "ui-klick")
		lauf = -1.0


# ------------------------------------------------------------------ Gefecht

func gefecht_starten() -> void:
	if gefecht or spiel.phase != BAU:
		return
	tut._challenge = 0.0
	tut._zaehlen = 0.0
	gefecht = true
	gefecht_zeit = 0.0
	gefecht_punkte = 0
	gefecht_serie = 0
	_beobachtet.clear()
	spiel.melde(tut.tr("Gefecht: Sie kommen durchs Tor!"), 2.5)
	spiel.starte_welle(true)


func _gefecht(echt: float) -> void:
	if not gefecht:
		return
	gefecht_zeit += echt
	# Abschüsse zählen: jeder beobachtete Gegner, der mit Leben ≤ 0 verschwindet; wer mit Leben geht, kam durch
	for g: Gegner in spiel.gegner:
		if is_instance_valid(g) and not g.has_meta("treffer_hoehe"):
			_beobachtet[g] = [g.leben, 2 if g.max_leben > 20.0 else 1]
	for g: Variant in _beobachtet.keys():
		var e: Array = _beobachtet[g]
		if is_instance_valid(g) and spiel.gegner.has(g):
			e[0] = (g as Gegner).leben
			continue
		_beobachtet.erase(g)
		if float(e[0]) <= 0.0:
			var f := mini(SERIE_MAX, 1 + gefecht_serie / SERIE_JE)
			gefecht_punkte += int(e[1]) * f
			gefecht_serie += 1
			if mini(SERIE_MAX, 1 + gefecht_serie / SERIE_JE) > f:
				Ton.spiele(spiel, "stand-serie", -2.0, 0.0, "ui-klick-neu")
		else:
			gefecht_serie = 0
	if spiel.phase == BAU and gefecht_zeit > 1.0:
		gefecht = false
		Ton.spiele(spiel, "stand-ende", 0.0, 0.0, "ui-klick")
		var rekord := int(Profil.einstellung(GEFECHT_REKORD, 0))
		if gefecht_punkte > rekord:
			Profil.setze_einstellung(GEFECHT_REKORD, gefecht_punkte)
			spiel.melde(tut.tr("Gefecht vorbei – neuer Rekord: %d Punkte!") % gefecht_punkte, 4.0)
		else:
			spiel.melde(tut.tr("Gefecht vorbei: %d Punkte (Rekord %d).") % [gefecht_punkte, rekord], 4.0)


func gefecht_faktor() -> int:
	return mini(SERIE_MAX, 1 + gefecht_serie / SERIE_JE)


## Anzeige oben in der Mitte: Zeit, Punkte, Serien-Multiplikator und Bestwert – nur während Challenge, Parkourlauf
## oder Gefecht; groß in der Mitte der Countdown 3-2-1; unter dem Fadenkreuz „[F] Taste“, wenn ein Pult angeschaut wird.
class Anzeige extends Control:
	var uebung: BrakkUebung

	func _draw() -> void:
		var t := uebung.tut
		var ego: EgoModus = t.spiel.ego
		if ego != null and ego._hud_aus():
			return
		if t._zaehlen > 0.0:
			BrakkHangar.Stil.schreibe_mittig(self, size / 2.0 + Vector2(0, -90), str(ceili(t._zaehlen)), 72, BrakkHangar.LICHT)
		var taste := uebung.f_text()
		if taste != "" and ego != null and ego.touch == null:
			BrakkHangar.Stil.schreibe_mittig(self, size / 2.0 + Vector2(0, 46), "[F] " + taste, 18, BrakkUebung.FARBE_ZIEL)
		var teile: Array[String] = []
		var farbe := BrakkHangar.LICHT
		if t._challenge > 0.0 and t._ss != null:
			teile = [t.tr("ZEIT %.1f") % t._challenge, t.tr("PUNKTE %d") % t._punkte, "×%d" % t._ss.faktor(),
				t.tr("REKORD %d") % int(Profil.einstellung(t._rekord_name(t._stufe), 0))]
		elif uebung.gefecht:
			farbe = BrakkUebung.FARBE_GEFECHT.lightened(0.3)
			teile = [t.tr("GEFECHT %.1f") % uebung.gefecht_zeit, t.tr("PUNKTE %d") % uebung.gefecht_punkte,
				"×%d" % uebung.gefecht_faktor(), t.tr("REKORD %d") % int(Profil.einstellung(BrakkUebung.GEFECHT_REKORD, 0))]
		elif uebung.lauf >= 0.0:
			farbe = BrakkUebung.FARBE_ZIEL
			var best := float(Profil.einstellung(BrakkUebung.BESTZEIT, 0.0))
			teile = [t.tr("PARKOUR %.2f") % uebung.lauf, t.tr("BESTZEIT %s") % ("%.2f" % best if best > 0.0 else "–")]
		if teile.is_empty():
			return
		var text := "   ".join(teile)
		var gr := 20
		var w := BrakkHangar.Stil.breite(text, gr) + 40.0
		var oben := 64.0
		if t._wurzel.visible and t._box != null:   # Funkspruch steht oben: darunter
			oben = maxf(oben, t._box.position.y + t._box.size.y + 8.0)
		var r := Rect2(roundf((size.x - w) / 2.0), oben, roundf(w), 38.0)
		BrakkHangar.Stil.platte(self, r, 4.0)
		draw_rect(Rect2(r.position + Vector2(6, r.size.y - 4), Vector2(r.size.x - 12, 2)), farbe)
		BrakkHangar.Stil.schreibe_mittig(self, r.get_center(), text, gr, farbe)
