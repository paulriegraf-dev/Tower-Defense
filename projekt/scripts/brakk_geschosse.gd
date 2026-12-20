class_name BrakkGeschosse
extends Node
## Ausweichen im Brakk-Mode (Classic und Rogue).
## Schüsse auf Brakk fliegen hier als echte Geschosse mit Tempo, Richtung und Trefferbereich; Brakks Trefferbereich ist
## der Rumpf (Werte.BRAKK_RUMPF). Verfehlt ein Geschoss, fliegt es weiter und schlägt in der nächsten Mauer oder am Ende
## seiner Bahn sichtbar ein. Ohne Flugzeit wird telegrafiert: Scharfschütze mit rotem Zielstrahl, Geschütz- und
## Lanzenturm mit Aufglühen, dann Schuss auf die Stelle, an der Brakk beim Aufglühen stand.
## Nur Schüsse auf Brakk laufen hierüber – die 2D-Logik aller anderen Figuren bleibt, wie sie ist.
## Zeit: Echtzeit-Sekunden (Spiel-delta / BRAKK_TEMPO), in der Zeitlupe entsprechend langsamer.

var spiel: Node = null
var karte: Karte = null
## Für den headless-Test (werkzeuge/ausweichtest.gd): ohne Spiel liefert ziel_fn Brakks Lage
## ({"pos": Vector2, "sprung": Felder über dem Boden, "durchlass": bool}) und treffer_fn nimmt (Schaden, Art) entgegen.
var ziel_fn: Callable
var treffer_fn: Callable
var zufall := RandomNumberGenerator.new()
var vorhalt := Werte.BRAKK_VORHALT
var _brakk_v := Vector2.ZERO   # Brakks Laufgeschwindigkeit (Bildpunkte je Echtzeit-Sekunde, geglättet) für den Vorhalt
var _brakk_alt := Vector2.INF

var geschosse: Array = []      # fliegende Geschosse (Dictionary)
var zielstrahlen: Array = []   # Scharfschützen, die gerade zielen
var gluehen: Array = []        # Türme, die gerade aufglühen
var braende: Array = []        # Brandflächen des Plasmas: {"mitte", "r", "rest", "dps", "quelle"}
var wuerfe: Array = []         # Würfe auf eine Stelle (Sperrbrand, Ausräuchern)
var spaeter_liste: Array = []  # {"t", "was": Callable} – verzögerte Schüsse (Doppelblitz)
var treffer_von := Vector2.INF # woher der letzte Treffer kam (für den Randblitz der Ego-Sicht) …
var treffer_ms := -100000      # … und wann (ms)
var abgefeuert := 0            # Zähler für den Test
var getroffen := 0
var _von_oben := false         # der Treffer, der gerade gerechnet wird, ist Fläche oder Wurf (geht am Holo-Schild vorbei)
var gruppen_treffer := {}      # I-3: Treffer je Gruppe (Salve des Herausforderers)
var verglueht := 0               # J-3: Prüfung – so viele Geschosse sind am Ende ihrer Lebensdauer verglüht

var _knoten: Array = []        # 3D-Bilder: [Node3D, Restzeit, Dauer, Art]
var _mat: StandardMaterial3D = null
var bild: BrakkGeschossbild     # Köpfe, Aufblitzen, Einschläge (Teil-Datei)
var _stein_schatten: Array = [] # BE2: Bodenschatten der Schleudersteine, die auf Brakk fliegen (wiederverwendet)
const VORBLITZ_SEK := 0.25      # BE2 (Paul 2.12.): Sphäre und Technogunner blitzen so lange vor dem Schuss auf
const SCHATTEN_MAX := 8         # BE2: Bodenschatten unter Würfen und Plasmabällen gleichzeitig
const STEIN_FARBE := Color("e8945a")        # BE2: Myriaden (Kupfer-Glut)
const DURCHSCHUSS_HUELLE := Color("e8945a")  # BE2: Durchschuss (Nemesis) – Glut statt blassem Beige
const MYR_LASER := Color("e8945a")           # BE2: Myr-Laserturm auf Brakk


func _init() -> void:
	bild = BrakkGeschossbild.new(self)


func einrichten(p_spiel: Node) -> void:
	spiel = p_spiel
	karte = spiel.karte
	zufall.randomize()


## E4 (26.11.): Steht Brakk in einer Zuflucht, schießen Türme (`turm`) und Stellungen (Schütze auf einem Erdwall) nicht
## auf ihn; Bodentruppen schon.
func _zuflucht_sperrt(von: Vector2, turm: bool) -> bool:
	if spiel == null or spiel.order24 == null or not spiel.order24.brakk_in_zuflucht():
		return false
	return turm or karte.inhalt(karte.zelle_bei(von)) == Karte.WALL


## C1 (26.11.): Lichtwand des Kampfplatzes zwischen `von` und `nach`? Der Punkt an der Wand, sonst INF.
func _lichtwand(von: Vector2, nach: Vector2) -> Vector2:
	if spiel == null or spiel.order24 == null:
		return Vector2.INF
	return spiel.order24.lichtwand_schnitt(von, nach)


## Ist dieses Ziel Brakk im Brakk-Mode? (Classic: Brakk selbst; Rogue: sein Stellvertreter in der Gegnerliste)
func ist_brakk(ziel: Variant) -> bool:
	if spiel == null or ziel == null or not is_instance_valid(ziel):
		return false
	if spiel.order24 != null and ziel == spiel.order24.brakk_ziel:
		return true
	return ziel == spiel.kommandant and (ziel as Kommandant).ego


# ------------------------------------------------------------------ Abfeuern

## In Befehl 24 fliegen Laser und Battlesphären-Schüsse langsamer (Regelpaket geschoss_tempo), damit man
## gegen viele Schützen zugleich noch reagieren kann. Plasma bleibt (ist schon gut lesbar). Classic unverändert.
func _tempo_mal(art: String) -> float:
	if spiel == null or spiel.order24 == null or art == "plasma" or art.begins_with("hf_"):   # Herausforderer – feste Flugzeiten
		return 1.0
	return spiel.order24.wf("geschoss_tempo") / 100.0


## Fliegendes Geschoss (`art`: laser, sph, plasma) von `von` (Mündungshöhe `von_h` in Feldern) auf Brakk.
## `typ` bestimmt den Schadensfaktor (Werte.BRAKK_AUSWEICH_SCHADEN), `quelle` die Schadensquelle (Statistik).
## `genau` – Anteil der Streuung (Nemesis: Eliten treffen sicherer), sonst 1.
## `punkt` – auf diese Stelle statt auf Brakk (Unterdrückungsfeuer im Kegel; ohne Vorhalt und Streuung).
func schiesse(art: String, von: Vector2, von_h: float, schaden: float, typ: String, quelle: String, genau: float = 1.0, punkt: Vector2 = Vector2.INF) -> void:
	var z := _ziel()
	if z.is_empty() or _zuflucht_sperrt(von, false):   # E4: Stellungen sehen Brakk in der Zuflucht nicht
		return
	var w: Dictionary = Werte.BRAKK_GESCHOSS[art]
	var ziel: Vector2 = z["pos"] if punkt == Vector2.INF else punkt
	if vorhalt > 0.0 and punkt == Vector2.INF:
		var flug := von.distance_to(ziel) / (float(w["tempo"]) * _tempo_mal(art) * Werte.ZELLE)
		ziel += (z.get("v", Vector2.ZERO) as Vector2) * flug * vorhalt
	var r :=(ziel - von).normalized() if ziel.distance_to(von) > 1.0 else Vector2.RIGHT
	if punkt == Vector2.INF:
		ziel += Vector2(-r.y, r.x) * zufall.randf_range(-1.0, 1.0) * Werte.BRAKK_STREUUNG * genau * Werte.ZELLE   # Streuung quer zur Bahn
	r = (ziel - von).normalized() if ziel.distance_to(von) > 1.0 else r
	var d_ziel := maxf(von.distance_to(ziel), 1.0)
	var boden := art == "plasma" or art == "hf_kugel"
	var lang := d_ziel if boden else _bahn_ende(von, r, d_ziel)
	var wand := _lichtwand(von, von + r * lang)
	var vor_ziel := false
	if wand != Vector2.INF:   # C1 (26.11.): der Schuss endet an der Lichtwand des Kampfplatzes
		lang = maxf(1.0, von.distance_to(wand))
		vor_ziel = lang < d_ziel   # erst hinter Brakk hinaus: er trifft wie sonst
		if vor_ziel:
			ziel = wand
	var rumpf_h := float(z.get("fuss", 0.0)) + 0.5
	var g := {"art": art, "von": von, "r": r, "s": 0.0, "lang": lang, "d_ziel": d_ziel,
		"tempo": float(w["tempo"]) * _tempo_mal(art) * Werte.ZELLE, "radius": float(w["radius"]) * Werte.ZELLE,
		"h0": von_h, "h1": (float(z.get("fuss", 0.0)) if boden else rumpf_h), "boden": boden,
		"schaden": schaden, "typ": typ, "quelle": quelle, "leucht": null}
	if vor_ziel:
		g["harmlos"] = true
		g["brand_sek"] = 0.0
	abgefeuert += 1
	if spiel != null:
		var flug := lang / float(g["tempo"])
		if boden:
			spiel.effekte.warnung(ziel, flug * Werte.BRAKK_TEMPO)   # Vorwarnkreis am Landepunkt (Draufsicht, Minikarte)
			_ring(_zu3d(ziel, 0.04), float(w["einschlag"]), _farbe(art), flug)   # … und in der Ego-Sicht
		g["bild"] = _geschoss_bild(art, float(w["dicke"]))
		if boden:
			g["schatten"] = _schatten_bild()   # BE2: Bodenschatten unter dem Plasmaball
		_geschoss_bild_setzen(g)
	geschosse.append(g)


## Schuss mit Ansage – der Mündungsstern blitzt VORBLITZ_SEK vorher in der Farbe des Besitzers auf,
## dann fliegt das Geschoss (gezielt auf Brakks Stelle beim Abschuss). Battlesphäre (classic) und Technogunner/MG.
## `wer` = der Schütze: fällt er in der Ansage, fällt auch der Schuss aus.
func schiesse_vorblitz(wer: Node, art: String, von: Vector2, von_h: float, schaden: float, typ: String, quelle: String, genau: float = 1.0) -> void:
	if _ziel().is_empty() or _zuflucht_sperrt(von, false):
		return
	var sch := BrakkGeschossbild.schema_von(art)
	aufblitzen(von, BrakkGeschossbild.blitzfarbe(sch) if sch != "" else _farbe(art), von_h)
	spaeter(VORBLITZ_SEK, _nach_vorblitz.bind(wer, art, von, von_h, schaden, typ, quelle, genau))


func _nach_vorblitz(wer: Variant, art: String, von: Vector2, von_h: float, schaden: float, typ: String, quelle: String, genau: float) -> void:
	if wer != null:   # der Schütze ist in der Ansage gefallen: kein Schuss (Variant: ein freigegebener Knoten kommt hier an)
		if not is_instance_valid(wer):
			return
		if "leben" in wer and float(wer.get("leben")) <= 0.0:
			return
		if "_tot" in wer and bool(wer.get("_tot")):
			return
	schiesse(art, von, von_h, schaden, typ, quelle, genau)


## Myr-Laserturm (Zonenbau „laser“) trifft Brakk ohne Flugzeit – bisher nur als 2D-Linie am Boden,
## aus der Ego-Sicht unsichtbar. Jetzt Mündungsstern und ein Kupfer-Strahl mit hellem Kern in 3D (nur Bild).
func strahl_myr(von: Vector2, nach: Vector2) -> void:
	if _hd() == null:
		return
	var a := _zu3d(von, 0.75)
	var b := _zu3d(nach, float(_ziel().get("fuss", 0.0)) + 0.5)
	aufblitzen(von, MYR_LASER, 0.75)
	_balken(a, b, MYR_LASER, 0.07, 0.16)
	_kern(_balken(a, b, Color("eed7d1"), 0.025, 0.16))


## Leuchtspur (Minigun des Gunner-Bosses) – Linie wie bisher, dazu läuft ein heller Kopf entlang.
func leuchtspur(a: Vector3, b: Vector3, farbe: Color, dicke: float, dauer: float) -> void:
	_balken(a, b, farbe, dicke, dauer)
	if bild != null:
		bild.spur(a, b, dauer)


## Scharfschütze: 0,6 s roter Zielstrahl in fester Richtung, dann Hitscan entlang der Linie.
## eigene Ladezeit `sek`, Breite (`breite_mal`), Farbe (Durchschuss hell und dick, Markierung
## orange) und `bei_treffer` (wird mit dem Trefferpunkt gerufen).
func scharf(wer: Node2D, von: Vector2, von_h: float, weite: float, schaden: float, quelle: String, sek: float = Werte.BRAKK_SCHARF_ZIEL_SEK,
		breite_mal: float = 1.0, farbe: Color = Color(1.0, 0.12, 0.1), bei_treffer: Callable = Callable()) -> void:
	var z := _ziel()
	if z.is_empty() or _zuflucht_sperrt(von, false):   # E4: Stellungen sehen Brakk in der Zuflucht nicht
		return
	var r := ((z["pos"] as Vector2) - von).normalized()
	abgefeuert += 1
	var ende := von + r * weite
	var wand := _lichtwand(von, ende)
	if wand != Vector2.INF:
		ende = wand   # C1: endet an der Lichtwand
	zielstrahlen.append({"wer": wer, "von": von, "h": von_h, "ende": ende, "t": 0.0, "schaden": schaden,
		"quelle": quelle, "ziel_h": float(z.get("fuss", 0.0)) + 0.5, "bild": null, "sek": sek, "breite_mal": breite_mal, "farbe": farbe, "bei_treffer": bei_treffer})


## Wurf auf eine Stelle – Sperrbrand (flach, kurz) und Ausräuchern (hoher Bogen über einen Wall,
## langsam, mit Schatten am Boden). Vorwarnkreis für die ganze Flugzeit; beim Aufschlag Schaden im Umkreis (nicht im
## Sprung, nicht im Tumble) und ein Brandfeld für `brand_sek`.
func wurf(von: Vector2, punkt: Vector2, flug: float, radius: float, brand_sek: float, dps: float, schaden: float, quelle: String, hoch: bool, ring_h: float = 0.04) -> void:
	abgefeuert += 1
	var wand := _lichtwand(von, punkt)
	if wand != Vector2.INF:   # C1: landet an der Lichtwand und tut drinnen niemandem etwas
		punkt = wand
		schaden = 0.0
		dps = 0.0
		brand_sek = 0.0
	var w := {"von": von, "nach": punkt, "t": 0.0, "flug": maxf(0.1, flug), "r": radius, "brand": brand_sek, "dps": dps, "schaden": schaden,
		"quelle": quelle, "hoch": hoch, "bild": null, "schatten": null}
	if spiel != null:
		spiel.effekte.warnung(punkt, flug * Werte.BRAKK_TEMPO)
		_ring(_zu3d(punkt, ring_h), radius / Werte.ZELLE, _farbe("plasma"), flug)   # J-1: auf der Krone in Kronenhöhe
		w["bild"] = _geschoss_bild("plasma", float((Werte.BRAKK_GESCHOSS["plasma"] as Dictionary)["dicke"]) * (1.4 if hoch else 1.0))
		if w["bild"] != null and (w["bild"] as Node).has_meta("neu") and hoch:   # hoher Wurf etwas größer (wie vorher × 1,4)
			(w["bild"] as Node).set_meta("groesse", float((w["bild"] as Node).get_meta("groesse", 0.28)) * 1.4)
		w["schatten"] = _schatten_bild()   # BE2: auch flache Würfe werfen einen Bodenschatten
	wuerfe.append(w)


## Sprengfalle des Fallenstellers – liegt still, blinkt `zuender` Sekunden, dann Knall.
## beim Legen ein einziger Ton. Vorher piepte sie mit dem Menü-Klick (in 3 s 19-mal) – klang nach Menü.
func falle(punkt: Vector2, zuender: float, radius: float, schaden: float, quelle: String) -> void:
	abgefeuert += 1
	var w := {"von": punkt, "nach": punkt, "t": 0.0, "flug": zuender, "r": radius, "brand": 0.0, "dps": 0.0, "schaden": schaden,
		"quelle": quelle, "hoch": false, "falle": true, "bild": null, "schatten": null}
	if spiel != null:
		Ton.am_ort(spiel, "sprengladung_an", punkt, "tc-arc")
		spiel.effekte.warnung(punkt, zuender * Werte.BRAKK_TEMPO)
		_ring(_zu3d(punkt, 0.04), radius / Werte.ZELLE, Color("ff9a3d"), zuender)
		var hd := _hd()
		if hd != null:
			var m := MeshInstance3D.new()
			var box := BoxMesh.new()
			box.size = Vector3(0.22, 0.12, 0.22)
			m.mesh = box
			m.material_override = _leucht_mat(Color("ff9a3d"), 0.95)
			hd.add_child(m)
			m.position = _zu3d(punkt, 0.07)
			w["schatten"] = m
	wuerfe.append(w)


## etwas nach `sek` echten Sekunden ausführen (Doppelblitz: Schuss nach dem Tumble-Fenster).
func spaeter(sek: float, was: Callable) -> void:
	spaeter_liste.append({"t": sek, "was": was})


## Mündungsblitz (Doppelblitz-Ankündigung). BE2: als kräftiger Pixel-Stern (BrakkGeschossbild.blitz), sichtbar bis etwa
## 10 Felder; `h` Mündungshöhe in Feldern, `gross` Größe (Laservisier wächst). Über der Obergrenze die Kugel wie vorher.
func aufblitzen(wo: Vector2, farbe: Color, h: float = 0.5, gross: float = 1.0) -> void:
	if bild == null or not bild.blitz(_zu3d(wo, h), farbe, gross):
		_blitz(_zu3d(wo, h), farbe, 0.35)


## Kegel am Boden (Unterdrückungsfeuer): zwei Randlinien und die Mitte, verblassen über `dauer`.
func kegel_bild(von: Vector2, richtung: Vector2, winkel_grad: float, weite: float, farbe: Color, dauer: float) -> void:
	if _hd() == null:
		return
	for g: float in [-winkel_grad, 0.0, winkel_grad]:
		var ende := von + richtung.rotated(deg_to_rad(g)) * weite
		_balken(_zu3d(von, 0.06), _zu3d(ende, 0.06), farbe, 0.05 if g == 0.0 else 0.035, dauer)


## Geschütz- oder Lanzenturm auf Brakk: Aufglühen, dann Schuss auf die Stelle von jetzt. `breite` in Bildpunkten.
func turm(z: Vector2i, von: Vector2, art: String, schaden: float, weite: float, breite: float, strahlen: int, quelle: String) -> void:
	var ziel := _ziel()
	if ziel.is_empty() or _zuflucht_sperrt(von, true):   # E4: Türme sehen Brakk in der Zuflucht nicht
		return
	var r := ((ziel["pos"] as Vector2) - von).normalized()
	var ende := von + r * weite
	var wand := _lichtwand(von, ende)
	if wand != Vector2.INF:
		ende = wand   # C1: Türme draußen treffen nur die Lichtwand
	for i in strahlen:
		abgefeuert += 1
		gluehen.append({"z": z, "von": von, "ende": ende, "t": -0.35 * i, "art": art, "schaden": schaden,
			"breite": breite, "quelle": quelle, "ziel_h": float(ziel.get("fuss", 0.0)) + 0.5, "bild": null, "zweiter": i > 0})


# ------------------------------------------------------------------ Ablauf

func _physics_process(_takt: float) -> void:
	var delta := Werte.sim_schritt()   # 9a: feste Schrittweite, unabhaengig von Tempo und Bildrate
	if spiel == null:
		return
	if spiel.phase != 1:
		leeren()
		return
	weiter(delta / Werte.BRAKK_TEMPO)


func weiter(dt: float) -> void:
	var z := _ziel()
	if not z.is_empty() and dt > 0.0:
		var p: Vector2 = z["pos"]
		if _brakk_alt != Vector2.INF and p.distance_to(_brakk_alt) < Werte.ZELLE:
			_brakk_v = _brakk_v.lerp((p - _brakk_alt) / dt, 0.25)
		_brakk_alt = p
	var noch: Array = []
	for g: Dictionary in geschosse:
		if _geschoss_weiter(g, dt, z):
			noch.append(g)
	geschosse = noch
	noch = []
	for s: Dictionary in zielstrahlen:
		s["t"] = float(s["t"]) + dt
		if s["wer"] != null and (not is_instance_valid(s["wer"]) or (s["wer"] is Einheit and (s["wer"] as Einheit).leben <= 0.0)):
			_bild_weg(s)
			continue   # der Schütze ist gefallen
		if float(s["t"]) >= float(s.get("sek", Werte.BRAKK_SCHARF_ZIEL_SEK)):
			_bild_weg(s)
			var bm := float(s.get("breite_mal", 1.0))
			var tp := _hitscan(s["von"], s["ende"], Werte.BRAKK_SCHARF_BREITE * bm * Werte.ZELLE, float(s["schaden"]), "scharfschuetze", str(s["quelle"]), z)
			var sa := _zu3d(s["von"], float(s["h"]))
			var sb := _zu3d(s["ende"], float(s["ziel_h"]))
			if bm <= 1.0:
				_balken(sa, sb, Color("9dff8a"), 0.05 * bm, 0.14 * bm)
			else:   # BE2: Durchschuss – Glut-Hülle mit weißem Kern statt blassem Beige (Kontrast auf Gras)
				_balken(sa, sb, DURCHSCHUSS_HUELLE, 0.05 * bm, 0.14 * bm)
				_kern(_balken(sa, sb, Color.WHITE, 0.018 * bm, 0.14 * bm))
			var cb: Variant = s.get("bei_treffer", Callable())
			if tp != Vector2.INF and cb is Callable and (cb as Callable).is_valid():
				(cb as Callable).call(tp)   # Nemesis – Markierung nach einem Treffer
			continue
		_zielstrahl_bild(s)
		noch.append(s)
	zielstrahlen = noch
	noch = []
	for t: Dictionary in gluehen:
		t["t"] = float(t["t"]) + dt
		if karte != null and spiel != null and not karte.turm_aktiv(t["z"]):
			_bild_weg(t)
			continue   # Turm gefallen oder lahmgelegt
		if float(t["t"]) >= Werte.BRAKK_TURM_GLUEHEN:
			_bild_weg(t)
			_turm_feuer(t, z)
			continue
		if float(t["t"]) >= 0.0:
			_glueh_bild(t)
		noch.append(t)
	gluehen = noch
	for b: Dictionary in braende:
		b["rest"] = float(b["rest"]) - dt
		if not z.is_empty() and not bool(z["durchlass"]) and float(z["sprung"]) <= Werte.BRAKK_SPRUNG_BODEN \
				and (z["pos"] as Vector2).distance_to(b["mitte"]) <= float(b["r"]) + Werte.BRAKK_RUMPF * Werte.ZELLE \
				and not (bool(b.get("boss", false)) and float(z.get("fuss", 0.0)) > 0.8):   # sein Feuer am Boden reicht nicht auf den Wall
			_von_oben = true
			_treffe_gezaehlt("brand" if bool(b.get("boss", false)) else "", float(b["dps"]) * dt, str(b.get("typ", "plasmawerfer")), str(b["quelle"]), b["mitte"], false)   # C2: Brandfächer zählt wie seine Treffer (J-7: als „brand“)
			_von_oben = false
	braende = braende.filter(func(b: Dictionary) -> bool: return float(b["rest"]) > 0.0)
	noch = []
	for w: Dictionary in wuerfe:
		w["t"] = float(w["t"]) + dt
		if float(w["t"]) >= float(w["flug"]):
			_wurf_landet(w, z)
			continue
		_wurf_bild(w)
		noch.append(w)
	wuerfe = noch
	var faellig: Array = []
	for s: Dictionary in spaeter_liste:
		s["t"] = float(s["t"]) - dt
		if float(s["t"]) <= 0.0:
			faellig.append(s)
	for s: Dictionary in faellig:
		spaeter_liste.erase(s)
		if (s["was"] as Callable).is_valid():
			(s["was"] as Callable).call()
	_bilder_weiter(dt)
	if bild != null:
		bild.weiter(dt)
	_stein_schatten_weiter()


## Wurf schlägt auf – Schaden im Umkreis, dann Brandfeld.
func _wurf_landet(w: Dictionary, z: Dictionary) -> void:
	_bild_weg(w)
	if w.get("schatten") != null and is_instance_valid(w["schatten"]):
		(w["schatten"] as Node).queue_free()
	var wo: Vector2 = w["nach"]
	var r := float(w["r"])
	if not z.is_empty() and not bool(z["durchlass"]) and float(z["sprung"]) <= Werte.BRAKK_SPRUNG_BODEN \
			and (not w.has("ebene") or absf(float(z.get("boden", 0.0)) - float(w["ebene"])) < 0.5) \
			and (z["pos"] as Vector2).distance_to(wo) <= r + Werte.BRAKK_RUMPF * Werte.ZELLE:
		getroffen += 1
		_von_oben = true
		_treffe_gezaehlt(str(w.get("zaehl", "")), float(w["schaden"]), str(w.get("typ", "plasmawerfer")), str(w["quelle"]), w["von"], true)   # C2: Mörser zählt wie seine Treffer (J-7: als „moerser“)
		_von_oben = false
	if float(w["brand"]) > 0.0:
		braende.append({"mitte": wo, "r": r, "rest": float(w["brand"]), "dps": float(w["dps"]), "quelle": w["quelle"]})
	if spiel != null:
		if float(w["brand"]) > 0.0:
			spiel.effekte.brand(wo, r, float(w["brand"]) * Werte.BRAKK_TEMPO)
		spiel.effekte.flaeche(wo, r, _farbe("plasma"))
		_blitz(_zu3d(wo, 0.2), _farbe("plasma"), 0.8)
		Ton.am_ort(spiel, "hit-boom", wo)


## Ball auf der Wurfbahn (Bogen: hoch beim Ausräuchern) und sein Schatten am Boden. Falle: blinkt, schneller zum Ende.
func _wurf_bild(w: Dictionary) -> void:
	if bool(w.get("falle", false)):
		var rest := float(w["flug"]) - float(w["t"])
		if w.get("schatten") != null and is_instance_valid(w["schatten"]):
			(w["schatten"] as Node3D).visible = fmod(float(w["t"]), clampf(rest / 3.0, 0.15, 0.6)) < 0.08 + clampf(rest / 6.0, 0.0, 0.25)
		return
	var a := float(w["t"]) / float(w["flug"])
	var p := (w["von"] as Vector2).lerp(w["nach"] as Vector2, a)
	var h := _wurf_h(w, a)
	if w.get("bild") != null and is_instance_valid(w["bild"]) and (w["bild"] as Node).has_meta("neu"):
		# neuer Pixel-Kopf; der Schweif folgt dem Bogen (frühere Lagen derselben Flugbahn)
		var punkte: Array = []
		var schritt := BrakkGeschossbild.SCHWEIF_ABSTAND * Werte.ZELLE / maxf(1.0, (w["von"] as Vector2).distance_to(w["nach"] as Vector2))
		for i in BrakkGeschossbild.SCHWEIF + 1:
			var ai := a - i * maxf(schritt, 0.02)
			if ai < 0.0:
				break
			punkte.append(_zu3d((w["von"] as Vector2).lerp(w["nach"] as Vector2, ai), _wurf_h(w, ai)))
		bild.setzen(w["bild"] as Node3D, punkte)
	elif w.get("bild") != null and is_instance_valid(w["bild"]):
		var kopf := (w["bild"] as Node3D).get_child(0) as Node3D
		kopf.position = _zu3d(p, h)
		((w["bild"] as Node3D).get_child(1) as Node3D).visible = false
	if w.get("schatten") != null and is_instance_valid(w["schatten"]):
		(w["schatten"] as Node3D).position = _zu3d(p, 0.03)
		(w["schatten"] as Node3D).scale = Vector3.ONE * lerpf(0.6, 1.2, a)


## Höhe eines Wurfs (Felder) beim Anteil `a` der Flugzeit.
func _wurf_h(w: Dictionary, a: float) -> float:
	return lerpf(0.5, 0.05, a) + (2.0 if bool(w["hoch"]) else 1.0) * 4.0 * a * (1.0 - a)   # BE2: hoch 2,0 statt 3,5 – der Ball bleibt im Bild


func _schatten_bild() -> Node3D:
	var hd := _hd()
	if hd == null or _schatten_zahl() >= SCHATTEN_MAX:
		return null
	var m := MeshInstance3D.new()
	var c := CylinderMesh.new()
	c.top_radius = 0.3
	c.bottom_radius = 0.3
	c.height = 0.01
	m.mesh = c
	var mat := _leucht_mat(Color(0, 0, 0), 0.45)
	m.material_override = mat
	hd.add_child(m)
	return m


## Ein Geschoss ein Stück weiter. false = es ist weg (Treffer oder Einschlag).
func _geschoss_weiter(g: Dictionary, dt: float, z: Dictionary) -> bool:
	if g.has("lenk"):
		return _lenk_weiter(g, dt, z)   # C3: Lenkgeschoss von Sonde 7
	if g.has("rest_sek"):   # J-3: begrenzte Lebensdauer (Abpraller des Plasmawerfers) – dann verglüht er
		g["rest_sek"] = float(g["rest_sek"]) - dt
		if float(g["rest_sek"]) <= 0.0:
			var wo := (g["von"] as Vector2) + (g["r"] as Vector2) * float(g["s"])
			_bild_weg(g)
			if spiel != null:
				_blitz(_zu3d(wo, _hoehe(g, float(g["s"]))), _farbe(str(g["art"])), 0.3)
			verglueht += 1
			return false
	var von: Vector2 = g["von"]
	var r: Vector2 = g["r"]
	var s_alt := float(g["s"])
	var s_neu := minf(s_alt + float(g["tempo"]) * dt, float(g["lang"]))
	g["s"] = s_neu
	if not z.is_empty() and not bool(g.get("harmlos", false)) and not bool(z["durchlass"]) and not ((bool(g["boden"]) or bool(g.get("flach", false))) and float(z["sprung"]) > Werte.BRAKK_SPRUNG_BODEN):   # C2: flache Schüsse (Ringsalve) – darüber springen
		var wo_er: Vector2 = z.get("ort", z["pos"]) if g.has("hoehen") else z["pos"]   # mit Schusshöhen zählt der Fußpunkt der Figur
		var p := Geometry2D.get_closest_point_to_segment(wo_er, von + r * s_alt, von + r * s_neu)
		if p.distance_to(wo_er) <= float(g["radius"]) + Werte.BRAKK_RUMPF * Werte.ZELLE \
				and (not g.has("hoehen") or NemesisHoehe.trifft(z, _hoehe(g, von.distance_to(p)))):
			getroffen += 1
			_treffe_gezaehlt(str(g.get("zaehl", "")), float(g["schaden"]), str(g["typ"]), str(g["quelle"]), von, true)   # H-11: Treffer zählen unter ihrer Art
			if g.has("bei_treffer"):
				(g["bei_treffer"] as Callable).call(float(g["schaden"]))   # Boss-Präsenz 5: der Schütze zählt mit (Minigun)
			_einschlag_bild(p, _hoehe(g, von.distance_to(p)), g, true)
			if g.has("gruppe"):   # die Salve des Herausforderers trifft nur einmal (I-3: höchstens „gruppe_max“-mal)
				var schon := int(gruppen_treffer.get(g["gruppe"], 0)) + 1
				gruppen_treffer[g["gruppe"]] = schon
				if schon >= int(g.get("gruppe_max", 1)):
					for x: Dictionary in geschosse:
						if x.get("gruppe", -1) == g["gruppe"]:
							x["harmlos"] = true
			if bool(g["boden"]):
				_plasma_landet(g, p, z, false)
			return false
	if s_neu >= float(g["lang"]):
		var ende := von + r * s_neu
		if int(g.get("abprall", 0)) > 0:
			_abprallen(g, ende)   # C2: Plasmawerfer – vom Erdwall oder der Lichtwand zurück
			_geschoss_bild_setzen(g)
			return true
		if bool(g.get("luft", false)):   # frei in der Luft verglüht er ohne Einschlag (NemesisHoehe)
			_bild_weg(g)
			return false
		_einschlag_bild(ende, _hoehe(g, s_neu), g, false)
		if bool(g["boden"]):
			_plasma_landet(g, ende, z, true)
		if g.has("brand_ende"):
			_brand_legen(ende, g["brand_ende"] as Dictionary, str(g["quelle"]))
		return false
	_geschoss_bild_setzen(g)
	return true


# ------------------------------------------------------------------ C2 (26.11.): Abpraller und Brandfächer

## C3: Lenkgeschoss (Sonde 7) – fliegt sichtbar mit `tempo` (Felder je Sekunde wie hier) los in Richtung `r`, dreht sich
## höchstens `dreh` Grad je Sekunde zu Brakk, lebt `sek` Sekunden (wie hier). Ein Erdwall oder die Lichtwand fängt es;
## im Tumble zieht es vorbei.
func lenk(von: Vector2, r: Vector2, schaden: float, quelle: String, tempo: float, dreh: float, sek: float) -> Dictionary:
	abgefeuert += 1
	var g := {"art": "hf_salve", "von": von, "r": r.normalized(), "s": 0.0, "lang": 1.0, "d_ziel": 1.0, "tempo": tempo * Werte.ZELLE,
		"radius": 0.14 * Werte.ZELLE, "h0": 1.0, "h1": 1.0, "boden": false, "schaden": schaden, "typ": "herausforderer", "quelle": quelle,
		"leucht": null, "lenk": deg_to_rad(dreh), "alter": 0.0, "lenk_sek": sek}
	if spiel != null:
		g["bild"] = _geschoss_bild("hf_salve", 16.0)
		_geschoss_bild_setzen(g)
	geschosse.append(g)
	return g


func _lenk_weiter(g: Dictionary, dt: float, z: Dictionary) -> bool:
	g["alter"] = float(g["alter"]) + dt
	var pos: Vector2 = g["von"]
	var r: Vector2 = g["r"]
	if float(g["alter"]) >= float(g["lenk_sek"]):
		_einschlag_bild(pos, 1.0, g, false)   # verfallen
		return false
	if not z.is_empty():
		var soll := ((z["pos"] as Vector2) - pos).normalized()
		r = r.rotated(clampf(r.angle_to(soll), -float(g["lenk"]) * dt, float(g["lenk"]) * dt))
	var neu := pos + r * float(g["tempo"]) * dt
	if _sperrt(pos, neu):
		_einschlag_bild(pos, 1.0, g, false)   # Erdwall oder Lichtwand
		return false
	if not z.is_empty() and not bool(z["durchlass"]):
		var p := Geometry2D.get_closest_point_to_segment(z["pos"], pos, neu)
		if p.distance_to(z["pos"]) <= float(g["radius"]) + Werte.BRAKK_RUMPF * Werte.ZELLE:
			getroffen += 1
			_treffe_brakk(float(g["schaden"]), str(g["typ"]), str(g["quelle"]), pos, true)
			_einschlag_bild(p, 1.0, g, true)
			return false
	g["von"] = neu
	g["r"] = r
	g["s"] = 0.0
	_geschoss_bild_setzen(g)
	return true


## Liegt zwischen a und b eine Mauer, ein Gebäude, Fels, der Kartenrand oder die Lichtwand?
func _sperrt(a: Vector2, b: Vector2) -> bool:
	var c := karte.zelle_bei(b)
	return not karte.in_karte(c) or not karte.ist_frei(c) or _lichtwand(a, b) != Vector2.INF


## Wie weit fliegt ein Abpraller von `von` in Richtung `r`, bis ihn etwas aufhält (Bildpunkte, höchstens `hoechstens`)?
## Steht er anfangs auf einem Wall, zählt erst das nächste Hindernis.
func abprall_bahn(von: Vector2, r: Vector2, hoechstens: float = 20.0 * Werte.ZELLE) -> float:
	var st := Werte.ZELLE * 0.1
	var s := 0.0
	var frei := karte.ist_frei(karte.zelle_bei(von))
	while s < hoechstens:
		if karte.ist_frei(karte.zelle_bei(von + r * s)):
			frei = true
		if frei and _sperrt(von + r * s, von + r * (s + st)):
			return maxf(s, st)
		s += st
	return hoechstens


## Am Hindernis: Richtung spiegeln (an der getroffenen Seite) und neu losfliegen.
func _abprallen(g: Dictionary, ende: Vector2) -> void:
	var r: Vector2 = g["r"]
	var st := Werte.ZELLE * 0.25
	var neu := r
	if _sperrt(ende, ende + Vector2(signf(r.x) * st, 0.0)):
		neu.x = -neu.x
	if _sperrt(ende, ende + Vector2(0.0, signf(r.y) * st)):
		neu.y = -neu.y
	if neu == r:
		neu = -r
	neu = neu.normalized()
	g["abprall"] = int(g["abprall"]) - 1
	g["von"] = ende
	g["r"] = neu
	g["s"] = 0.0
	g["lang"] = abprall_bahn(ende, neu)
	g["d_ziel"] = maxf(1.0, float(g["lang"]))
	g["harmlos"] = false
	_blitz(_zu3d(ende, float(g["h1"])), _farbe(str(g["art"])), 0.35)
	if spiel != null:
		Ton.am_ort(spiel, "hit-pboom", ende)


## Brandfeld an der Landestelle: {"r", "sek", "dps", "max"} – liegen schon `max` dieser Quelle, verlischt das älteste.
func _brand_legen(wo: Vector2, b: Dictionary, quelle: String) -> void:
	var eigene := braende.filter(func(x: Dictionary) -> bool: return str(x["quelle"]) == quelle and bool(x.get("boss", false)))
	while eigene.size() >= int(b["max"]):
		braende.erase(eigene.pop_front())
	braende.append({"mitte": wo, "r": float(b["r"]), "rest": float(b["sek"]), "dps": float(b["dps"]), "quelle": quelle, "typ": "herausforderer", "boss": true})
	if spiel != null:
		spiel.effekte.brand(wo, float(b["r"]), float(b["sek"]) * Werte.BRAKK_TEMPO)
		spiel.effekte.flaeche(wo, float(b["r"]), Color("ff8a3d"))


## Plasmaball am Boden: Einschlag mit kleiner Fläche (nur wenn er Brakk nicht schon direkt getroffen hat) und Brandfläche.
func _plasma_landet(g: Dictionary, wo: Vector2, z: Dictionary, flaeche: bool) -> void:
	var w: Dictionary = Werte.BRAKK_GESCHOSS[str(g["art"])]
	var radius := float(w["einschlag"]) * Werte.ZELLE
	if flaeche and not z.is_empty() and not bool(z["durchlass"]) and float(z["sprung"]) <= Werte.BRAKK_SPRUNG_BODEN \
			and (z["pos"] as Vector2).distance_to(wo) <= radius + Werte.BRAKK_RUMPF * Werte.ZELLE:
		getroffen += 1
		_von_oben = true
		_treffe_brakk(float(g["schaden"]), str(g["typ"]), str(g["quelle"]), g["von"], true)
		_von_oben = false
	var brand_sek := float(g.get("brand_sek", w["brand_sek"]))   # der Brandring gibt auch der Kugel Feuer
	if brand_sek > 0.0:   # die schwere Kugel des Herausforderers hinterlässt sonst nichts
		braende.append({"mitte": wo, "r": radius, "rest": brand_sek, "dps": float(g["schaden"]) * float(g.get("brand_anteil", w["brand_anteil"])), "quelle": g["quelle"]})
	if g.has("danach"):
		(g["danach"] as Callable).call_deferred(wo)   # erst nach dem Durchlauf der Geschossliste
	if spiel != null:
		if brand_sek > 0.0:
			spiel.effekte.brand(wo, radius, brand_sek * Werte.BRAKK_TEMPO)
		spiel.effekte.flaeche(wo, radius, _farbe(str(g["art"])))


func _turm_feuer(t: Dictionary, z: Dictionary) -> void:
	var von: Vector2 = t["von"]
	var ende: Vector2 = t["ende"]
	var lanze := str(t["art"]) == "lanze"
	var farbe := Color("ff8a3d") if lanze else Color("7fe0ff")
	var p := _hitscan(von, ende, float(t["breite"]), float(t["schaden"]), str(t["art"]), str(t["quelle"]), z)
	if spiel == null:
		return
	if lanze:
		Ton.am_ort(spiel, "lanze", von, "tc-arc")
		spiel.effekte.strahl(von, ende, farbe, 6.0)
		_balken(_zu3d(von, 0.9), _zu3d(ende, float(t["ziel_h"])), farbe, 0.09, 0.18)
	else:
		Ton.am_ort(spiel, "tc-heavy", von)
		var bis: Vector2 = p if p != Vector2.INF else ende
		spiel.effekte.leuchtschuss(von, 40.0, bis, float(t["ziel_h"]) * Werte.ZELLE, farbe, 0.08, 14.0)
		_balken(_zu3d(von, 0.9), _zu3d(bis, float(t["ziel_h"])), farbe, 0.035, 0.1)
		if p == Vector2.INF:
			spiel.effekte.fx("treffer_c", ende, 0.5)
			_blitz(_zu3d(ende, 0.1), farbe, 0.25)


## Treffer ohne Flugzeit entlang einer Linie. Ergebnis: Trefferpunkt (INF = verfehlt).
func _hitscan(von: Vector2, ende: Vector2, breite: float, schaden: float, typ: String, quelle: String, z: Dictionary) -> Vector2:
	if z.is_empty() or bool(z["durchlass"]):
		return Vector2.INF
	var p := Geometry2D.get_closest_point_to_segment(z["pos"], von, ende)
	if p.distance_to(z["pos"]) > breite + Werte.BRAKK_RUMPF * Werte.ZELLE:
		return Vector2.INF
	getroffen += 1
	_treffe_brakk(schaden, typ, quelle, von, true)
	return p


## Schaden an Brakk – Rogue über den Stellvertreter (dort gelten brakk_schaden und die Statistik je Quelle).
func _treffe_brakk(menge: float, typ: String, quelle: String, von: Vector2, blitz: bool) -> void:
	menge *= float(Werte.BRAKK_AUSWEICH_SCHADEN.get(typ, 1.0))
	if blitz:
		treffer_von = von
		treffer_ms = Time.get_ticks_msec()
	if treffer_fn.is_valid():
		treffer_fn.call(menge, typ)
		return
	var k: Kommandant = spiel.kommandant
	if k == null or k.gefallen:
		return
	if spiel.order24 != null:
		var alt_q: String = spiel.schadensquelle
		var alt_b: String = spiel.brakk_quelle
		spiel.schadensquelle = quelle
		spiel.brakk_quelle = ""
		spiel.order24.brakk_ziel.nimm_schaden(spiel.order24.geschuetze.treffer(menge, typ, von, _von_oben))   # Holo-Schild am Geschütz
		spiel.schadensquelle = alt_q
		spiel.brakk_quelle = alt_b
	else:
		k.nimm_fernschaden(menge)   # Ruine deckt wie bisher


## H-11/J-7: Ein Treffer an Brakk, für die Zählung des Herausforderers unter `zaehl` (leer: unter dem laufenden Angriff).
func _treffe_gezaehlt(zaehl: String, menge: float, typ: String, quelle: String, von: Vector2, blitz: bool) -> void:
	var hf: NemesisHerausforderer = spiel.order24.herausforderer if zaehl != "" and spiel != null and spiel.order24 != null else null
	if hf != null:
		hf.zaehl_art = zaehl
	_treffe_brakk(menge, typ, quelle, von, blitz)
	if hf != null:
		hf.zaehl_art = ""


## Brakks Lage: Bodenpunkt, Füße über dem Boden (Sprung), absolute Fußhöhe, ob Geschosse durchgehen. {} = kein Ziel.
func _ziel() -> Dictionary:
	if ziel_fn.is_valid():
		var t: Dictionary = ziel_fn.call()
		return t
	var k: Kommandant = spiel.kommandant
	if k == null or k.gefallen:
		return {}
	var e: EgoModus = spiel.ego
	if e != null and e.kit is EgoPaul and (e.kit as EgoPaul).traenke.beute.rauch > 0.0:
		return {}   # Pauls Rauch: Gegner zielen nicht auf ihn
	var fuss := e.hoehe if e != null else 0.0
	return {"pos": k.position, "sprung": (fuss - e._boden()) if e != null else 0.0, "fuss": fuss, "durchlass": k.unverwundbar > 0.0, "v": _brakk_v,
		"ort": e._fuss2d() if e != null else k.position, "boden": e._boden() if e != null else 0.0}


## Bahn hinter dem Zielpunkt: weiter bis zur ersten Mauer (oder einem Gebäude), höchstens 4 Felder.
func _bahn_ende(von: Vector2, r: Vector2, d_ziel: float) -> float:
	var hoechstens := d_ziel + 4.0 * Werte.ZELLE
	if karte == null:
		return hoechstens
	var schritt := Werte.ZELLE * 0.2
	var s := d_ziel
	var start_frei := karte.ist_frei(karte.zelle_bei(von + r * s))   # steht Brakk auf dem Wall, zählt erst die nächste Mauer
	while s < hoechstens:
		s += schritt
		var c := karte.zelle_bei(von + r * s)
		if not karte.in_karte(c):
			return s
		var frei := karte.ist_frei(c)
		if frei:
			start_frei = true
		elif start_frei:
			return s
	return hoechstens


func _hoehe(g: Dictionary, s: float) -> float:
	return maxf(0.05, lerpf(float(g["h0"]), float(g["h1"]), s / float(g["d_ziel"])))


func _farbe(art: String) -> Color:
	match art:
		"plasma":
			return Color("ff8ad8")
		"sph":
			return Color("ff4fd8")
		"hf_salve", "hf_bolzen":
			return Color("ff2a2a")
		"hf_leucht":
			return Color("ffd27a")   # Boss-Präsenz 7: Leuchtspur des Technogunners
		"hf_kugel":
			return Color("ff6a2a")
		"hf_plasma":
			return Color("ff8ad8")   # C2: Abpraller und Brandfächer des Plasmawerfers
		"hf_doppel":
			return Color("b46bff")
	return Color("ff5a4a")   # Laser auf Brakk: rot, gut vom eigenen Cyan zu unterscheiden


func leeren() -> void:
	for g: Dictionary in geschosse:
		_bild_weg(g)   # BE2: vorher blieben Geschosse, die beim Phasenwechsel flogen, als stehendes Bild zurück
	geschosse.clear()
	for s: Dictionary in zielstrahlen:
		_bild_weg(s)
	for t: Dictionary in gluehen:
		_bild_weg(t)
	zielstrahlen.clear()
	gluehen.clear()
	braende.clear()
	for w: Dictionary in wuerfe:
		_bild_weg(w)
		if w.get("schatten") != null and is_instance_valid(w["schatten"]):
			(w["schatten"] as Node).queue_free()
	wuerfe.clear()
	spaeter_liste.clear()
	if bild != null:
		bild.leeren()
	for m: Variant in _stein_schatten:
		if is_instance_valid(m):
			(m as Node3D).visible = false


func _exit_tree() -> void:
	leeren()
	for m: Variant in _stein_schatten:   # BE2: die Steinschatten hängen unter der HD-Ansicht
		if is_instance_valid(m):
			(m as Node).queue_free()
	_stein_schatten.clear()
	for k: Array in _knoten:
		if is_instance_valid(k[0]):
			(k[0] as Node).queue_free()
	_knoten.clear()


# ------------------------------------------------------------------ 3D-Bilder (Ego-Sicht)

func _hd() -> Node3D:
	if spiel == null or spiel.hd == null or not is_instance_valid(spiel.hd):
		return null
	return spiel.hd


func _zu3d(p: Vector2, h: float) -> Vector3:
	return Vector3(p.x / Werte.ZELLE, h, (p.y - Werte.KARTE_OBEN) / Werte.ZELLE)


func _leucht_mat(farbe: Color, alpha: float) -> StandardMaterial3D:
	if _mat == null:
		_mat = StandardMaterial3D.new()
		_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var m := _mat.duplicate() as StandardMaterial3D
	m.albedo_color = Color(farbe, alpha)   # gemischt statt addiert: sonst überstrahlt alles weiß und die Farbe der Waffe geht verloren
	return m


## Leuchtender Balken von a nach b, verblasst über `dauer` (dauer 0 = bleibt, bis man ihn wegnimmt).
func _balken(a: Vector3, b: Vector3, farbe: Color, dicke: float, dauer: float) -> MeshInstance3D:
	var hd := _hd()
	if hd == null:
		return null
	# Strahlen auf Brakk enden kurz vor seinem Auge (sonst füllt der Balken das halbe Bild)
	var auge: Vector3 = (hd as HdAnsicht).kamera.global_position
	var nah := Geometry3D.get_closest_point_to_segment(auge, a, b)
	if nah.distance_to(auge) < 0.6:
		b = a + (b - a).normalized() * maxf(0.05, a.distance_to(nah) - 1.5)
	var m := MeshInstance3D.new()
	var box := BoxMesh.new()
	var lang := maxf(0.01, a.distance_to(b))
	box.size = Vector3(dicke, dicke, lang)
	m.mesh = box
	m.material_override = _leucht_mat(farbe, 0.9)
	hd.add_child(m)
	m.position = (a + b) / 2.0
	if lang > 0.02:
		m.look_at_from_position(m.position, b, Vector3.UP if absf((b - a).normalized().y) < 0.99 else Vector3.RIGHT)
	if dauer > 0.0:
		_knoten.append([m, dauer, dauer, "weg"])
	return m


## Kurzer Lichtball, der aufgeht und verblasst (Einschlag).
func _blitz(wo: Vector3, farbe: Color, groesse: float) -> void:
	var hd := _hd()
	if hd == null:
		return
	if bild != null:
		groesse = bild.hoechstens(wo, groesse)   # ein Treffer an Brakk sitzt direkt vor seiner Kamera
	var m := MeshInstance3D.new()
	var kugel := SphereMesh.new()
	kugel.radius = groesse * 0.5
	kugel.height = groesse
	m.mesh = kugel
	m.material_override = _leucht_mat(farbe, 0.9)
	hd.add_child(m)
	m.position = wo
	_knoten.append([m, 0.22, 0.22, "blitz"])


func _bilder_weiter(dt: float) -> void:
	var noch: Array = []
	for k: Array in _knoten:
		var n: Node3D = k[0]
		k[1] = float(k[1]) - dt
		if not is_instance_valid(n):
			continue
		if float(k[1]) <= 0.0:
			n.queue_free()
			continue
		var a := float(k[1]) / float(k[2])
		var mat := (n as MeshInstance3D).material_override as StandardMaterial3D
		mat.albedo_color.a = 0.9 * a
		if str(k[3]) == "blitz":
			n.scale = Vector3.ONE * (1.0 + 1.5 * (1.0 - a))
		noch.append(k)
	_knoten = noch


func _bild_weg(e: Dictionary) -> void:
	if e.get("bild") != null and is_instance_valid(e["bild"]):
		if bild != null and (e["bild"] as Node).has_meta("neu"):
			bild.zurueck(e["bild"] as Node3D)   # Kopf mit Schweif: in den Vorrat (brakk_geschossbild.gd)
		else:
			(e["bild"] as Node).queue_free()
	e["bild"] = null
	if e.has("art") and e.get("schatten") != null and is_instance_valid(e["schatten"]):   # BE2: Schatten des Plasmaballs
		(e["schatten"] as Node).queue_free()
		e["schatten"] = null


## Fliegendes Geschoss in 3D: farbiger Leuchtkopf und ein Schweif, der hinter ihm herzieht.
func _geschoss_bild(art: String, dicke: float) -> Node3D:
	var hd := _hd()
	if hd == null:
		return null
	if bild != null and bild.kann(art):
		return bild.kopf(art)   # BE2: Pixel-Kopf mit Glutschweif in der Farbe des Besitzers
	var farbe := _farbe(art)
	var n := Node3D.new()
	var kopf := MeshInstance3D.new()
	var kugel := SphereMesh.new()
	kugel.radius = dicke / Werte.ZELLE * 0.5
	kugel.height = kugel.radius * 2.0
	kopf.mesh = kugel
	kopf.material_override = _leucht_mat(farbe, 0.7)
	var kern := MeshInstance3D.new()   # heller Kern, durch die Hülle sichtbar
	var k2 := SphereMesh.new()
	k2.radius = kugel.radius * 0.5
	k2.height = k2.radius * 2.0
	kern.mesh = k2
	kern.material_override = _leucht_mat(farbe.lightened(0.7), 1.0)
	kopf.add_child(kern)
	n.add_child(kopf)
	var schweif := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(kugel.radius * 0.9, kugel.radius * 0.9, 1.0)
	schweif.mesh = box
	schweif.material_override = _leucht_mat(farbe, 0.55)
	n.add_child(schweif)
	hd.add_child(n)
	return n


## Paul (27.11.): ein fliegendes Geschoss umfärben (Klon: blau).
func faerben(g: Dictionary, farbe: Color) -> void:
	var n: Variant = g.get("bild")
	if n == null or not is_instance_valid(n) or (n as Node).get_child_count() < 2:
		return
	if (n as Node).has_meta("neu"):
		bild.faerben(n as Node3D, farbe)
		return
	var kopf := (n as Node).get_child(0) as MeshInstance3D
	kopf.material_override = _leucht_mat(farbe, 0.7)
	if kopf.get_child_count() > 0:
		(kopf.get_child(0) as MeshInstance3D).material_override = _leucht_mat(farbe.lightened(0.7), 1.0)
	((n as Node).get_child(1) as MeshInstance3D).material_override = _leucht_mat(farbe, 0.55)


func _geschoss_bild_setzen(g: Dictionary) -> void:
	var n: Variant = g.get("bild")
	if n == null or not is_instance_valid(n):
		return
	var von: Vector2 = g["von"]
	var r: Vector2 = g["r"]
	var s := float(g["s"])
	if g.get("schatten") != null and is_instance_valid(g["schatten"]):   # BE2: Schatten unter dem Plasmaball
		(g["schatten"] as Node3D).position = _zu3d(von + r * s, float(_ziel().get("fuss", 0.0)) + 0.03)
		(g["schatten"] as Node3D).scale = Vector3.ONE * lerpf(0.6, 1.2, clampf(s / maxf(1.0, float(g["lang"])), 0.0, 1.0))
	if (n as Node).has_meta("neu"):
		var punkte: Array = []
		for i in int((n as Node).get_meta("schweif", BrakkGeschossbild.SCHWEIF)) + 1:   # Boss-Präsenz 7: Boss-Köpfe mit längerem Schweif
			var si := s - i * BrakkGeschossbild.SCHWEIF_ABSTAND * Werte.ZELLE
			if si < 0.0:
				break
			punkte.append(_zu3d(von + r * si, _hoehe(g, si)))
		bild.setzen(n as Node3D, punkte)
		return
	var lang := Werte.ZELLE * (0.6 if str(g["art"]) == "plasma" else 0.9)
	var a := _zu3d(von + r * maxf(0.0, s - lang), _hoehe(g, maxf(0.0, s - lang)))
	var b := _zu3d(von + r * s, _hoehe(g, s))
	var kopf := (n as Node3D).get_child(0) as Node3D
	var schweif := (n as Node3D).get_child(1) as Node3D
	kopf.position = b
	var l := a.distance_to(b)
	schweif.visible = l > 0.02
	if l > 0.02:
		schweif.scale = Vector3(1.0, 1.0, l)
		schweif.look_at_from_position((a + b) / 2.0, b, Vector3.UP if absf((b - a).normalized().y) < 0.99 else Vector3.RIGHT)


## Vorwarnkreis des Plasmas am Boden (Ring, pulsiert bis zum Einschlag).
func _ring(wo: Vector3, radius: float, farbe: Color, dauer: float) -> void:
	var hd := _hd()
	if hd == null:
		return
	var m := MeshInstance3D.new()
	var t := TorusMesh.new()
	t.inner_radius = radius - 0.05
	t.outer_radius = radius
	m.mesh = t
	m.scale = Vector3(1.0, 0.15, 1.0)
	m.material_override = _leucht_mat(Color(1.0, 0.25, 0.3).lerp(farbe, 0.3), 0.9)
	hd.add_child(m)
	m.position = wo
	_knoten.append([m, dauer, dauer, "ring"])


## Roter Zielstrahl des Scharfschützen: dünn, wird zum Schuss hin heller und pulsiert schneller.
func _zielstrahl_bild(s: Dictionary) -> void:
	if _hd() == null:
		return
	if s["bild"] == null:
		var bm := float(s.get("breite_mal", 1.0))
		var fz: Color = s.get("farbe", Color(1.0, 0.12, 0.1))
		s["bild"] = _balken(_zu3d(s["von"], float(s["h"])), _zu3d(s["ende"], float(s["ziel_h"])), DURCHSCHUSS_HUELLE if bm > 1.0 else fz, 0.035 * bm, 0.0)
		if bm > 1.0 and s["bild"] != null:   # BE2: Durchschuss – weißer Kern im Glut-Strahl
			var kern := _balken(_zu3d(s["von"], float(s["h"])), _zu3d(s["ende"], float(s["ziel_h"])), Color.WHITE, 0.012 * bm, 0.0)
			_kern(kern)
			if kern != null:
				kern.reparent(s["bild"] as Node3D, true)
	var m: MeshInstance3D = s["bild"]
	if m == null:
		return
	var anteil := clampf(float(s["t"]) / float(s.get("sek", Werte.BRAKK_SCHARF_ZIEL_SEK)), 0.0, 1.0)
	var puls := 0.5 + 0.5 * sin(float(s["t"]) * lerpf(20.0, 60.0, anteil))
	(m.material_override as StandardMaterial3D).albedo_color.a = lerpf(0.5, 1.0, anteil) * (0.6 + 0.4 * puls)
	m.scale = Vector3(1.0 + anteil, 1.0 + anteil, 1.0)


## Aufglühen eines Turms vor dem Schuss: wachsender Lichtball an der Mündung.
func _glueh_bild(t: Dictionary) -> void:
	var hd := _hd()
	if hd == null or bool(t["zweiter"]):
		return
	var farbe := Color("ff8a3d") if str(t["art"]) == "lanze" else Color("7fe0ff")
	if t["bild"] == null:
		var m := MeshInstance3D.new()
		var kugel := SphereMesh.new()
		kugel.radius = 0.12
		kugel.height = 0.24
		m.mesh = kugel
		m.material_override = _leucht_mat(farbe, 0.9)
		hd.add_child(m)
		m.position = _zu3d(t["von"], 0.95)
		t["bild"] = m
	var anteil := clampf(float(t["t"]) / Werte.BRAKK_TURM_GLUEHEN, 0.0, 1.0)
	(t["bild"] as Node3D).scale = Vector3.ONE * (0.4 + 1.6 * anteil)


## Einschlag: Treffer an Brakk oder verfehlt in Mauer/Boden – Lichtball und Treffer-Bild am Boden.
func _einschlag_bild(wo: Vector2, h: float, g: Dictionary, an_brakk: bool) -> void:
	_bild_weg(g)
	if spiel == null:
		return
	var art := str(g["art"])
	var farbe := _farbe(art)
	var sch := BrakkGeschossbild.schema_von(art)
	var wand := karte != null and not karte.ist_frei(karte.zelle_bei(wo))
	if an_brakk or bild == null \
			or not bild.einschlag(_zu3d(wo, h), BrakkGeschossbild.farbe(sch) if sch != "" else farbe, wand):   # BE2: G4b-Sheets
		_blitz(_zu3d(wo, h), farbe, 0.5 if art == "plasma" else (0.22 if an_brakk else 0.3))
	if not an_brakk:
		spiel.effekte.fx("treffer_p" if art != "laser" else "treffer_g", wo, 0.55 if art == "plasma" else 0.4)


# ------------------------------------------------------------------ BE2 (2.12.): Hilfen

## Heller Kern in einem Strahl: wird nach der Hülle gezeichnet (sonst verdeckt sie ihn).
func _kern(m: MeshInstance3D) -> void:
	if m != null:
		(m.material_override as StandardMaterial3D).render_priority = 1


func _schatten_zahl() -> int:
	var z := 0
	for g: Dictionary in geschosse:
		if g.get("schatten") != null and is_instance_valid(g["schatten"]):
			z += 1
	for w: Dictionary in wuerfe:
		if not bool(w.get("falle", false)) and w.get("schatten") != null and is_instance_valid(w["schatten"]):
			z += 1
	return z


## Schleudersteine, die auf Brakk fliegen (effekte.wurf): Bodenschatten in Kupfer-Dunkel, wächst bis zur Landung.
func _stein_schatten_weiter() -> void:
	if spiel == null or _hd() == null or spiel.get("effekte") == null:
		return
	var z := _ziel()
	var i := 0
	if not z.is_empty():
		for w: Array in spiel.effekte.wuerfe():
			if str(w[5]) != "stein" or (w[1] as Vector2).distance_to(z["pos"]) > Werte.ZELLE * 2.0:
				continue
			var lage: Array = spiel.effekte.wurf_lage(w)
			if not bool(lage[3]) or i >= SCHATTEN_MAX:
				continue
			if i >= _stein_schatten.size():
				var m := MeshInstance3D.new()
				var c := CylinderMesh.new()
				c.top_radius = 0.26
				c.bottom_radius = 0.26
				c.height = 0.01
				m.mesh = c
				m.material_override = _leucht_mat(Color("180610"), 0.5)
				_hd().add_child(m)
				_stein_schatten.append(m)
			var sm: MeshInstance3D = _stein_schatten[i]
			var t := clampf(float(w[2]) / maxf(0.01, float(w[3])), 0.0, 1.0)
			var h := float(z.get("fuss", 0.0)) if (lage[0] as Vector2).distance_to(z["pos"]) < Werte.ZELLE else 0.0
			sm.position = _zu3d(lage[0] as Vector2, h + 0.03)
			sm.scale = Vector3.ONE * lerpf(0.5, 1.2, t)
			sm.visible = true
			i += 1
	for k in range(i, _stein_schatten.size()):
		if is_instance_valid(_stein_schatten[k]):
			(_stein_schatten[k] as Node3D).visible = false


## BE2: Wo landet gleich etwas? [Punkt, Radius (Bildpunkte), Farbe, Restzeit] – für den Landekreis-Hinweis am unteren
## Bildrand (ego_modus._landung_hinweis), wenn der Kreis unter Brakk und damit unter dem Bild liegt.
func landepunkte() -> Array:
	var aus: Array = []
	for g: Dictionary in geschosse:
		if bool(g["boden"]) and not bool(g.get("harmlos", false)):
			var w: Dictionary = Werte.BRAKK_GESCHOSS[str(g["art"])]
			var ende: Vector2 = (g["von"] as Vector2) + (g["r"] as Vector2) * float(g["lang"])
			aus.append([ende, float(w.get("einschlag", 0.6)) * Werte.ZELLE, _farbe(str(g["art"])), (float(g["lang"]) - float(g["s"])) / float(g["tempo"])])
	for w: Dictionary in wuerfe:
		if float(w["schaden"]) > 0.0 or float(w["brand"]) > 0.0:
			aus.append([w["nach"], float(w["r"]), Color("ff9a3d") if bool(w.get("falle", false)) else _farbe("plasma"), float(w["flug"]) - float(w["t"])])
	if spiel != null and spiel.get("effekte") != null:
		for w: Array in spiel.effekte.wuerfe():
			if str(w[5]) == "stein" and bool((spiel.effekte.wurf_lage(w) as Array)[3]):   # erst nach dem Abwurf
				aus.append([w[1], Werte.ZELLE * 0.7, STEIN_FARBE, (float(w[3]) - float(w[2])) / Werte.BRAKK_TEMPO])
	return aus
