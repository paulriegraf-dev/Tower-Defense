class_name FigurBrakk
extends FigurKit
## Brakk als Held im Normalmodus. Werte (Platzhalter): Werte.FIGUR_BRAKK, Meister-Karten: Werte.HELD_MEISTER["brakk"].
##   Normalangriff Doppelblaster.
##   [Q] Ladeschuss: kurz laden (steht still), dann ein durchschlagender Strahl in Richtung des Ziels. Wälle halten ihn auf.
##   [E] Lichtsäule: gezielt auf ein Feld, brennt dort eine Zeit lang alles im Umkreis.
##   [R] Klonmaschine (main.stelle_klonmaschine, Pause über mehrere Runden).
## Aura „Kommando“ und die Aura-Karten: held_aura.gd. Meisterstück „Doppelgänger“: held_doppel.gd läuft und zeigt sich,
## der Schaden seiner Schüsse, Strahlen und Säulen steht hier.

const STRAHL := Color("a66bff")
const KERN := Color("8ff0ff")

var laden_rest := 0.0
var _lade_ziel := Vector2.ZERO
var saeulen: Array = []         # [{"pos", "ruf", "rest", "takt", "weg": Array[Vector2], "lang", "bild": HeldFx}]
var _schuss_nr := 0
var hitze := 0.0                # Hitzestau: Sekunden Dauerfeuer
var _letzter_schuss := 99.0
var ueberhitzt := 0.0
var doppel: HeldDoppel = null


func _init(p_k: Kommandant, id: String) -> void:
	super(p_k, id)
	quelle = "fabrik:-1,-1"     # wie im Brakk-Modus: Schadensliste, Erfolge und Profil kennen Brakk so


func weiter(delta: float) -> void:
	super.weiter(delta)
	if laden_rest > 0.0:
		laden_rest -= delta
		if laden_rest <= 0.0:
			_ladeschuss()
	_letzter_schuss += delta
	if hat("hitzestau"):
		_hitzestau(delta)
	_doppel_weiter(delta)
	for s: Dictionary in saeulen:
		_saeule_weiter(s, delta)
	saeulen = saeulen.filter(func(s: Dictionary) -> bool: return float(s["rest"]) > 0.0)


func steht_still() -> bool:
	return laden_rest > 0.0


func waffe_frei() -> bool:
	return laden_rest <= 0.0 and ueberhitzt <= 0.0


func takt_faktor() -> float:
	var h := perk("hitzestau")
	return 1.0 if h.is_empty() else 1.0 + float(h["mehr"]) * clampf(hitze / float(h["sek"]), 0.0, 1.0)


func _hitzestau(delta: float) -> void:
	var h := perk("hitzestau")
	if ueberhitzt > 0.0:
		ueberhitzt -= delta
		return
	hitze = hitze + delta if _letzter_schuss < 1.0 else maxf(0.0, hitze - delta * 2.0)
	if hitze >= float(h["sek"]):
		hitze = 0.0
		ueberhitzt = float(h["pause"])
		HeldFx.zeige(spiel, "funken", k.position, Color("ffb37a"), 0.0, 1.0, 14.0)
		Ton.am_ort(spiel, "abkuehlen", k.position)


func schuss(ziel: Gegner) -> void:
	_letzter_schuss = 0.0
	_schuss_nr += 1
	Ton.am_ort(spiel, "brakk-schuss-a" if _schuss_nr % 2 == 0 else "brakk-schuss-b", k.position, "tc-pistol")
	var von: Vector2 = spiel.bild_punkt(k.position, muendung() - k.position)
	var nach := ziel.position + Vector2(0, -8)
	var quer := (nach - von).orthogonal().normalized() * 3.0
	for s: float in [-1.0, 1.0]:   # Doppelblaster: zwei Läufe
		spiel.strahl(von + quer * s, nach + quer * s, KERN, 2.0)
	var pos := ziel.position
	ziel.nimm_schaden(float(d["schaden"]))
	var p := perk("querschlaeger")
	if not p.is_empty() and _schuss_nr % int(p["jeder"]) == 0:
		_querschlag(ziel, pos, p)
	_doppel_schuss(ziel)


# ------------------------------------------------------------ Doppelgänger

func _doppel_weiter(delta: float) -> void:
	var da: bool = hat("doppelgaenger") and spiel.im_kampf() and not k.gefallen
	if not da:
		_doppel_weg()
		return
	if not is_instance_valid(doppel):
		doppel = HeldDoppel.neu(k)
	doppel.weiter(delta)


func _doppel_weg() -> void:
	if is_instance_valid(doppel):
		doppel.verschwinde()
	doppel = null


## Er schießt mit, am liebsten auf ein anderes Ziel in Reichweite, aber in dieselbe Richtung wie Brakk.
func _doppel_schuss(erstes: Gegner) -> void:
	if not is_instance_valid(doppel):
		return
	var ort := doppel.position
	var ziel: Gegner = null
	for g: Gegner in spiel.gegner:
		if g != erstes and is_instance_valid(g) and not g._tot and (g.position.x < ort.x) == k._sprite.flip_h and not spiel._geschuetzt(g) and g.position.distance_to(ort) <= k.reichweite_jetzt() * Werte.ZELLE \
				and karte.sicht_frei(ort, g.position) and (ziel == null or g.position.distance_to(ort) < ziel.position.distance_to(ort)):
			ziel = g
	if ziel == null:
		if not is_instance_valid(erstes) or erstes._tot:
			return
		ziel = erstes
	doppel.bild.flip_h = ziel.position.x < ort.x
	doppel.bild.angriff(float(d["angriff_dauer"]) / takt_faktor())
	spiel.strahl(spiel.bild_punkt(ort, doppel.muendung() - ort), ziel.position + Vector2(0, -8), HeldKopie.FARBE, 2.0)
	_quelle_setzen("karte")
	ziel.nimm_schaden(float(d["schaden"]) * float(perk("doppelgaenger")["anteil"]))


func _querschlag(erster: Gegner, von: Vector2, p: Dictionary) -> void:
	var schon: Array = [erster]
	for i in int(p["weitere"]):
		var bester: Gegner = null
		for g: Gegner in spiel.gegner:
			if is_instance_valid(g) and not g._tot and not g in schon and not spiel._geschuetzt(g) \
					and g.position.distance_to(von) <= float(p["weite"]) * Werte.ZELLE and (bester == null or g.position.distance_to(von) < bester.position.distance_to(von)):
				bester = g
		if bester == null:
			return
		schon.append(bester)
		HeldFx.strahl(spiel, von + Vector2(0, -8), bester.position + Vector2(0, -8), 4.0, KERN, 0.22)
		HeldFx.zeige(spiel, "einschlag", bester.position, KERN, 0.0, 0.6)
		von = bester.position
		_quelle_setzen("karte")
		bester.nimm_schaden(float(d["schaden"]))


# ------------------------------------------------------------ Q/E/R

func braucht_ziel(t: String) -> Dictionary:
	match t:
		"q":
			return {"art": "linie", "weite": 0.0 if hat("durchschlag") else float(d["q"]["weite"]), "breite": float(d["q"]["breite"])}
		"e":
			return {"art": "kreis", "weite": float(d["e"]["weite"]), "radius": float(d["e"]["radius"])}
	return {"art": "feld", "weite": 0.0}


func grund(t: String) -> String:
	if t == "r":
		if k.klon_rest > 0:
			return tr_n("Die Klonmaschine lädt noch: bereit in %d Runde.", "Die Klonmaschine lädt noch: bereit in %d Runden.", k.klon_rest) % k.klon_rest
		return ""
	if not spiel.im_kampf():
		return tr("Erst in der Welle.")
	if t == "q" and q_rest > 0.0:
		return tr("Ladeschuss wieder in %d s.") % ceili(q_rest)
	if t == "e" and e_rest > 0.0:
		return tr("Lichtsäule wieder in %d s.") % ceili(e_rest)
	return ""


func wirke(t: String, punkt: Vector2) -> String:
	if t == "r":
		var vorher := k.klon_rest
		var text: String = spiel.stelle_klonmaschine(karte.zelle_bei(punkt))
		if k.klon_rest > vorher:
			k._sprite.flip_h = punkt.x < k.position.x
			k._sprite.einmal(Figur.R, float(d["faehigkeit_sek"][2]))
		return text
	k._sprite.flip_h = punkt.x < k.position.x
	if t == "q":
		q_rest = float(d["q"]["abkling"])
		laden_rest = float(d["q"]["laden"])
		_lade_ziel = punkt
		k._sprite.einmal(Figur.Q, float(d["faehigkeit_sek"][0]))
		if is_instance_valid(doppel):
			doppel.bild.flip_h = punkt.x < doppel.position.x
			doppel.bild.einmal(Figur.Q, float(d["faehigkeit_sek"][0]))
		Ton.am_ort(spiel, "ladestrahl_laden", k.position)
	else:
		e_rest = float(d["e"]["abkling"])
		k._sprite.einmal(Figur.E, float(d["faehigkeit_sek"][1]))
		_rufe_saeule(in_weite(punkt, float(d["e"]["weite"])))
		if is_instance_valid(doppel):   # seine Säule steht zwei Felder weiter vorn am Gegnerweg
			doppel.bild.einmal(Figur.E, float(d["faehigkeit_sek"][1]))
			_rufe_saeule(gegnerweg_zurueck(in_weite(punkt, float(d["e"]["weite"])), 2)[-1], float(perk("doppelgaenger")["anteil"]))
		var sp := perk("spiegelsaeule")
		if not sp.is_empty():
			var gespiegelt := spiegel_punkt(in_weite(punkt, float(d["e"]["weite"])), float(sp["weite"]))
			if gespiegelt != Vector2.INF:
				_rufe_saeule(gespiegelt, float(sp["anteil"]))
	notiere(t, punkt)
	return ""


## Punkt höchstens `weite` Felder vom Helden entfernt.
func in_weite(punkt: Vector2, weite: float) -> Vector2:
	return k.position + (punkt - k.position).limit_length(weite * Werte.ZELLE)


## Ladeschuss: Strahl bis zum ersten Wall bzw. bis zur Reichweite; trifft jeden Gegner auf der Linie einmal.
func _ladeschuss() -> void:
	if not spiel.im_kampf():
		return
	var ende := _strahl_ab(k.position, muendung(), 1.0)
	if is_instance_valid(doppel):
		_strahl_ab(doppel.position, doppel.muendung(), float(perk("doppelgaenger")["anteil"]))
	if hat("sammelruf"):
		for e in k.gesammelt:   # die Truppen der Aura stürmen mit
			if is_instance_valid(e):
				e.folge = null
				e.sturm_bis = float(d["sturm_sek"])
				e.sturm_ziel = karte.zelle_bei(ende)
		k.gesammelt.clear()


## Ein Ladeschuss von `ort` aus, der aus `lauf` kommt, mit `mal`-facher Kraft. Rückgabe: sein Ende.
func _strahl_ab(ort: Vector2, lauf: Vector2, mal: float) -> Vector2:
	var q: Dictionary = d["q"]
	var durch := perk("durchschlag")
	var splitter := perk("splitterladung")
	var ri := (_lade_ziel - ort).normalized()
	if ri == Vector2.ZERO:
		ri = Vector2.LEFT if k._sprite.flip_h else Vector2.RIGHT
	var ende := strahl_ende(ri, ort)
	if not splitter.is_empty() and ort.distance_to(_lade_ziel) < ort.distance_to(ende):
		ende = _lade_ziel
	var schaden := float(q["schaden"]) * float(durch.get("mal", 1.0)) * mal
	_treffe_linie(ort, ende, float(q["breite"]) * Werte.ZELLE, schaden, [])
	var von: Vector2 = spiel.bild_punkt(ort, lauf - ort)
	HeldFx.strahl(spiel, von, ende + Vector2(0, -8), 18.0 if mal >= 1.0 else 12.0, STRAHL, 0.35)
	HeldFx.zeige(spiel, "einschlag", ende, STRAHL.lightened(0.4))
	Ton.am_ort(spiel, "ladestrahl_loesen", k.position)
	if not splitter.is_empty():
		var schon: Array = []
		for i in int(splitter["splitter"]):
			var r := ri.rotated(TAU * (i + 0.5) / float(splitter["splitter"]))
			var bis := ende + r * float(splitter["weite"]) * Werte.ZELLE
			_treffe_linie(ende, bis, 10.0, schaden * float(splitter["anteil"]), schon)
			HeldFx.strahl(spiel, ende + Vector2(0, -8), bis + Vector2(0, -8), 8.0, STRAHL, 0.3)
	return ende


## Wie weit der Strahl in Richtung `ri` kommt (auch für die Vorschau beim Zielen). `ort` INF = von Brakk aus.
func strahl_ende(ri: Vector2, ort := Vector2.INF) -> Vector2:
	var von := k.position if ort == Vector2.INF else ort
	if hat("durchschlag"):
		var p := von
		while karte.in_karte(karte.zelle_bei(p + ri * 16.0)):
			p += ri * 16.0
		return p
	var weite := float(d["q"]["weite"]) * Werte.ZELLE
	var ende := von
	for i in range(1, int(weite / 16.0) + 1):
		var p := von + ri * 16.0 * i
		if not karte.in_karte(karte.zelle_bei(p)) or not (karte.sicht_von_wall(k.posten_zelle, k.position, p) if k.oben and von == k.position else karte.sicht_frei(von, p)):
			break
		ende = p
	return ende


func _treffe_linie(von: Vector2, nach: Vector2, halb: float, schaden: float, schon: Array) -> void:
	for g: Gegner in spiel.gegner.duplicate():
		if not is_instance_valid(g) or g._tot or g in schon or spiel._geschuetzt(g):
			continue
		if Geometry2D.get_closest_point_to_segment(g.position, von, nach).distance_to(g.position) <= halb + 10.0:
			schon.append(g)
			_quelle_setzen("q")
			g.nimm_schaden(schaden)


# ------------------------------------------------------------ Lichtsäule

func _rufe_saeule(pos: Vector2, mal := 1.0) -> void:
	var e: Dictionary = d["e"]
	var sek := float(e["sek"])
	var weg: Array[Vector2] = [pos]
	var wander := perk("wandersaeule")
	if not wander.is_empty():
		sek *= float(wander["sek_mal"])
		weg = gegnerweg_zurueck(pos, int(wander["felder"]))
	Ton.am_ort(spiel, "saeule", pos)
	saeulen.append({"pos": pos, "ruf": float(e["ruf"]), "rest": sek, "lang": sek, "mal": mal, "takt": 0.0, "weg": weg, "bild": null})


func _saeule_weiter(s: Dictionary, delta: float) -> void:
	if not spiel.im_kampf():
		s["rest"] = 0.0
	elif float(s["ruf"]) > 0.0:
		s["ruf"] = float(s["ruf"]) - delta
		return
	if s["bild"] == null and float(s["rest"]) > 0.0:
		s["bild"] = HeldFx.zeige(spiel, "saeule", s["pos"], Color("cfa8ff") if float(s["mal"]) >= 1.0 else HeldKopie.FARBE, 100000.0)
	s["rest"] = float(s["rest"]) - delta
	if float(s["rest"]) <= 0.0:
		if is_instance_valid(s["bild"]):
			(s["bild"] as Node).queue_free()
		return
	var weg: Array = s["weg"]
	if weg.size() > 1:
		var t := (1.0 - float(s["rest"]) / float(s["lang"])) * (weg.size() - 1)
		var i := mini(int(t), weg.size() - 2)
		s["pos"] = (weg[i] as Vector2).lerp(weg[i + 1], t - i)
	if is_instance_valid(s["bild"]):
		(s["bild"] as Node2D).position = s["pos"]
	s["takt"] = float(s["takt"]) - delta
	if float(s["takt"]) <= 0.0:
		s["takt"] = float(s["takt"]) + float(d["e"]["takt"])
		_quelle_setzen("e")
		spiel.schuss_herkunft = Vector2.INF   # von oben: kein Schildträger deckt
		for g: Gegner in spiel.gegner.duplicate():
			if is_instance_valid(g) and not g._tot and not spiel._geschuetzt(g) and g.position.distance_to(s["pos"]) <= float(d["e"]["radius"]) * Werte.ZELLE:
				g.nimm_schaden(float(d["e"]["schaden"]) * float(s["mal"]))


## Punkte von `pos` den Gegnerweg zurück zum Start, `felder` weit (nur `pos`, wenn der Weg zu fern liegt).
func gegnerweg_zurueck(pos: Vector2, felder: int) -> Array[Vector2]:
	var aus: Array[Vector2] = [pos]
	var nah := -1
	for i in karte.pfad.size():
		if nah < 0 or karte.mitte(karte.pfad[i]).distance_to(pos) < karte.mitte(karte.pfad[nah]).distance_to(pos):
			nah = i
	if nah >= 0 and karte.mitte(karte.pfad[nah]).distance_to(pos) <= Werte.ZELLE * 2.0:
		for j in range(1, felder + 1):
			if nah - j >= 0:
				aus.append(karte.mitte(karte.pfad[nah - j]))
	return aus


## `pos` am nächsten Erdwall gespiegelt (INF = keiner nah genug oder außerhalb der Karte).
func spiegel_punkt(pos: Vector2, weite: float) -> Vector2:
	var bester := Vector2.INF
	for z: Vector2i in karte.feld:
		if karte.feld[z] == Karte.WALL and karte.mitte(z).distance_to(pos) < minf(weite * Werte.ZELLE, bester.distance_to(pos)):
			bester = karte.mitte(z)
	if bester == Vector2.INF:
		return bester
	var p := bester * 2.0 - pos
	return p if karte.in_karte(karte.zelle_bei(p)) and p.distance_to(pos) > 8.0 else Vector2.INF


# ------------------------------------------------------------ Klonmaschine (klonmaschine.gd)

## Fehlkopie: Statt eines geklonten Gegners entsteht eine Kopie, die für dich kämpft. true = erledigt.
func klon_gegner(g: Gegner) -> bool:
	var p := perk("fehlkopie")
	if p.is_empty():
		return false
	HeldKopie.neu(spiel, g.daten, g.position, float(p["sek"]), float(p["schaden"]), float(p["takt"]), float(p["weite"]), true, quelle)
	return true


## Fließband: jede Truppe wird doppelt geklont, dafür mit weniger Leben.
func klon_truppe(e: Einheit) -> void:
	var p := perk("fliessband")
	spiel.klone_einheit(e)
	if p.is_empty():
		return
	var ab: int = spiel.einheiten.size() - 1
	spiel.klone_einheit(e)
	for i in range(ab, spiel.einheiten.size()):
		var c: Einheit = spiel.einheiten[i]
		if c.klon:
			c.max_leben *= float(p["leben"])
			c.leben = minf(c.leben, c.max_leben)


# ------------------------------------------------------------ Rahmen

func ladung(t: String) -> float:
	return (1.0 - float(k.klon_rest) / float(Werte.KLON_ABKLINGZEIT_RUNDEN)) if t == "r" else super.ladung(t)


func anzeige() -> Array:
	return [["Q", _sek(q_rest)], ["E", _sek(e_rest)], ["R", tr("%d R.") % k.klon_rest if k.klon_rest > 0 else ""]]


func tod_bild() -> void:
	HeldFx.zeige(spiel, "beam", k.position, STRAHL.lightened(0.35))


func faellt() -> void:
	super.faellt()
	_doppel_weg()
	laden_rest = 0.0
	for s: Dictionary in saeulen:
		if is_instance_valid(s["bild"]):
			(s["bild"] as Node).queue_free()
	saeulen.clear()


func neue_runde() -> void:
	super.neue_runde()
	faellt()
	hitze = 0.0
	ueberhitzt = 0.0


func steuer_text() -> String:
	return tr("Klick = hinlaufen, halten = führen, Erdwall = hochklettern · [Q] Ladeschuss · [E] Lichtsäule · [R] Klonmaschine · [C] zu ihm springen")


func zeichne(ci: CanvasItem) -> void:
	if laden_rest > 0.0:
		var t := 1.0 - laden_rest / float(d["q"]["laden"])
		var m := muendung() - k.position
		ci.draw_circle(m, 3.0 + 7.0 * t, Color(STRAHL, 0.35 + 0.3 * t))
		ci.draw_circle(m, 1.5 + 3.5 * t, Color(KERN, 0.9))
	for s: Dictionary in saeulen:
		var p: Vector2 = s["pos"]
		ci.draw_arc(p - k.position, float(d["e"]["radius"]) * Werte.ZELLE, 0.0, TAU, 48, Color(STRAHL, 0.55 if float(s["ruf"]) <= 0.0 else 0.9), 2.0)
	if hat("hitzestau") and (hitze > 0.5 or ueberhitzt > 0.0):
		var h := 1.0 if ueberhitzt > 0.0 else hitze / float(perk("hitzestau")["sek"])
		ci.draw_rect(Rect2(-16, -76, 32, 4), Color(0, 0, 0, 0.6))
		ci.draw_rect(Rect2(-15, -75, 30.0 * h, 2), Color("ff6a3a") if ueberhitzt > 0.0 else Color("ffb37a"))
