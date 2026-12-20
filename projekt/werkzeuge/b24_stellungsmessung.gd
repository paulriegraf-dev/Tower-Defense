extends SceneTree
## Befehl 24 – Schießen die Stellungen der Fabriken zurück? (Messung und Prüfung)
##
##   godot --headless --path . --fixed-fps 60 -s werkzeuge/b24_stellungsmessung.gd -- stand [Samen] [erste|zweite]
##   godot --headless --path . --fixed-fps 60 -s werkzeuge/b24_stellungsmessung.gd -- test
##   godot --headless --path . --fixed-fps 60 -s werkzeuge/b24_stellungsmessung.gd -- lauf [Samen] [Minuten] [Startminute]
##
## stand: Ein Bot-Brakk steht je 4 s in 4, 6, 8, 10, 12 Feldern vor jeder Fabrik (frei, auf einem Wall, hinter einem Wall)
##   und am Myriaden-HQ. Er beschießt die Stellungen mit 1 Schaden (sie fallen nicht). Je Platz: Reichweite, Sicht, Ziel,
##   Schüsse und Schaden der Stellungen, dazu, wie viele von ihnen Brakk selbst treffen könnte (Grundschuss, Blicklinie).
##   Streife, Jagd und Bosse sind aus. „erste“/„zweite“ misst nur die halbe Fabrikliste.
## lauf: normaler Fahrplan ohne Bosse. Der Bot greift reihum Fabriken aus 6 bis 12 Feldern an (dps 110) und wechselt alle
##   20 s den Platz; Schaden und Treffer der Stellungen je Minute und je Abstand.

const DISTANZEN := [4, 6, 8, 10, 12]
const HALTEN := 4.0
const BOT_DPS := 110.0


## Merkt sich, wer Brakk trifft.
class MessZiel extends Order24.BrakkZiel:
	var mess: Object

	func nimm_schaden(menge: float, dauer: bool = false) -> void:
		var vor := 0.0
		for x: float in o24.schaden_an_brakk.values():
			vor += x
		var q := str(spiel.schadensquelle)
		super.nimm_schaden(menge, dauer)
		var nach := 0.0
		for x: float in o24.schaden_an_brakk.values():
			nach += x
		if nach > vor:
			mess.call("_treffer", q, nach - vor)


var spiel: Node
var o: Order24
var karte: Karte
var warte := 10
var art := "stand"
var samen := 1
var wuerfel := RandomNumberGenerator.new()   # eigene Folge: gleiche Plätze, auch wenn sich das Spiel ändert
var haelfte := ""
var minuten := 8.0
var ab_minute := 0.0
var plaetze: Array = []
var nr := -1
var bis := 0.0
var jetzt := {}
var fertig: Array = []
var posten_bis := {}            # Einheit-ID -> Fabrik (war zuletzt in einer Stellung)
var schuesse := {}              # Einheit-ID -> letzter Schuss
var minute := {}
var weiten := {}
var leer := {}
var bot_kills := 0
var gestellt := false


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	art = a[0] if a.size() > 0 else "stand"
	samen = int(a[1]) if a.size() > 1 else 1
	if art == "stand":
		haelfte = a[2] if a.size() > 2 else ""
	else:
		minuten = float(a[2]) if a.size() > 2 else 8.0
		ab_minute = float(a[3]) if a.size() > 3 else 0.0
	seed(samen)
	wuerfel.seed = samen
	Nemesis.datei = "user://nemesis_stellung.json"
	Nemesis.zuruecksetzen()
	OS.set_environment("TD_KARTE_NAME", "szenario_order24")
	Werte.lade_karte("szenario_order24")
	var r: Dictionary = (Werte.KARTE_REGELN.get("order24", {}) as Dictionary).duplicate()
	r["karte"] = "3-zitadelle"
	r["geheim_ab"] = 0
	r["herausforderer"] = false
	if art != "lauf":
		r["patrouille"] = 0
		r["jagd_start"] = 5000
		r["vorstoss_start"] = 6000
	Order24.test_werte = r
	var main_skript: GDScript = load("res://scripts/main.gd")
	main_skript.set("naechster_start", "normal")
	spiel = load("res://main.tscn").instantiate()
	root.add_child(spiel)
	spiel.protokoll_an = false


func _process(delta: float) -> bool:
	if warte > 0:
		warte -= 1
		return false
	o = spiel.order24
	if o == null:
		return false
	if not o.laeuft:
		o.verrat_ueberspringen = true
		return false
	karte = spiel.karte
	if not o.brakk_ziel is MessZiel:
		_ziel_tauschen()
		if ab_minute > 0.0:
			o.zeit = ab_minute * 60.0
	var k: Kommandant = spiel.kommandant
	k.leben = k.max_leben
	var echt := delta / maxf(Engine.time_scale, 0.01)
	_posten_merken(k)
	if art == "stand":
		return _stand(k, echt)
	if art == "test":
		return _test(k)
	return _lauf(k, echt)


func _ziel_tauschen() -> void:
	var alt := o.brakk_ziel
	var neu := MessZiel.new()
	neu.mess = self
	for f: String in ["o24", "spiel", "karte", "typ", "daten", "rolle", "visible"]:
		neu.set(f, alt.get(f))
	o.brakk_ziel = neu
	spiel.gegner[spiel.gegner.find(alt)] = neu
	alt.free()


## Besatzung der Stellungen eines Lagers.
func _besatzung(f: Vector2i = Karte.KEINE) -> Array[Einheit]:
	var aus: Array[Einheit] = []
	for x: Variant in spiel.einheiten:
		if not is_instance_valid(x) or x == spiel.kommandant:
			continue
		var e := x as Einheit
		if e.zustand == Einheit.Zustand.AUF_POSTEN and karte.ausbau.get(e.posten_zelle, Karte.FREI) == Karte.STELLUNG:
			var z := o.lager_von(e.posten_zelle)
			if z != Karte.KEINE and (f == Karte.KEINE or z == f):
				aus.append(e)
	return aus


func _posten_merken(k: Kommandant) -> void:
	for e in _besatzung():
		var id := e.get_instance_id()
		posten_bis[id] = o.lager_von(e.posten_zelle)
		if float(schuesse.get(id, -100.0)) != e.letzter_schuss:
			schuesse[id] = e.letzter_schuss
			if e.letztes_ziel == o.brakk_ziel:
				_schuss(e, k)


func _schuss(e: Einheit, _k: Kommandant) -> void:
	if art == "stand":
		if not jetzt.is_empty() and (jetzt["lage"] == "Myr-HQ" or o.lager_von(e.posten_zelle) == jetzt["f"]):
			jetzt["schuesse"] += 1
	elif art == "lauf":
		var m := int(o.zeit / 60.0) + 1
		_m(m)["schuesse"] += 1


func _m(m: int) -> Dictionary:
	if not minute.has(m):
		minute[m] = {"schuesse": 0, "treffer": 0, "schaden": 0.0, "rest": 0.0, "sek": 0.0, "voll": 0.0}
	return minute[m]


func _treffer(quelle: String, menge: float) -> void:
	var id := int(quelle.get_slice("#", 1)) if quelle.contains("#") else 0
	var wer: Object = instance_from_id(id) if id != 0 else null
	# nur wer gerade oben steht (oder eben dort gefallen ist) – Nachtragende verlassen ihre Stellung und jagen
	var stellung := posten_bis.has(id) and (wer == null or (wer as Einheit).zustand == Einheit.Zustand.AUF_POSTEN)
	if art == "stand":
		if not jetzt.is_empty():
			var eigen: bool = stellung and (jetzt["lage"] == "Myr-HQ" or posten_bis[id] == jetzt["f"])
			jetzt["schaden" if eigen else ("andere" if stellung else "rest")] += menge
			if eigen:
				jetzt["treffer"] += int(menge >= 3.0)
		return
	if art == "test":
		return
	var m := _m(int(o.zeit / 60.0) + 1)
	if not stellung:
		m["rest"] += menge
		return
	m["treffer"] += int(menge >= 3.0)   # Brandflächen zählen je Bild, nicht als Treffer
	m["schaden"] += menge
	var d := _eimer()
	weiten[d]["treffer"] += int(menge >= 3.0)
	weiten[d]["schaden"] += menge


# ------------------------------------------------------------------ Schusslinie von Brakk

## Träfe Brakks Grundschuss (12 Felder, aus Augenhöhe) die Truppe auf der Stellung? Wälle halten ihn wie _strahl_bis auf.
func _brakk_trifft(k: Kommandant, e: Einheit) -> bool:
	var h: float = spiel.hd.H if spiel.hd != null else 0.8
	var a := k.position / float(Werte.ZELLE)
	var b := e.position / float(Werte.ZELLE)
	var ha := (h if k.oben else 0.0) + EgoModus.AUGE
	var hb := h + 0.45
	var d := a.distance_to(b)
	if d > EgoModus.SCHUSS_WEITE:
		return false
	var n := int(d / 0.04)
	for i in range(1, n):
		var p := a.lerp(b, float(i) / n)
		var z := Vector2i(floori(p.x), floori(p.y))
		if z == e.posten_zelle or (k.oben and z == karte.zelle_bei(k.position)):
			continue
		if karte.feld.get(z, Karte.FREI) == Karte.WALL and lerpf(ha, hb, float(i) / n) <= h:
			return false
	return true


# ------------------------------------------------------------------ stand

func _stand(k: Kommandant, _echt: float) -> bool:
	if not gestellt:
		k.position = karte.mitte(o.brakk_start())
		if o.zeit < 12.0:
			return false   # Besatzung läuft in die Stellungen
		gestellt = true
		_plaetze_suchen()
		print("B24S Formation %s · Brakk: Grundschuss %.0f Felder, Ladestrahl %.0f Felder, ohne Abfall des Schadens über die Weite" % [str(Order24.test_werte["karte"]), EgoModus.SCHUSS_WEITE, EgoModus.LANZE_WEITE])
		for f: Vector2i in o.fabrik_hp:
			var b := _besatzung(f)
			print("B24S %s %s %s: %d Stellungen besetzt, Reichweite %s, Leben %s, Schaden %s" % [o.lager_name(f), str(f), str(spiel.fabriken[f]["typ"]), b.size(),
				str(b.map(func(e: Einheit) -> float: return snappedf(e.reichweite_jetzt(), 0.1))), str(b.map(func(e: Einheit) -> int: return roundi(e.max_leben))), str(b.map(func(e: Einheit) -> float: return snappedf(float(e.daten["schaden"]), 0.1)))])
	if nr < 0 or o.zeit >= bis:
		if not jetzt.is_empty():
			fertig.append(jetzt)
		nr += 1
		if nr >= plaetze.size():
			_stand_auswerten()
			Nemesis.zuruecksetzen()
			quit(0)
			return true
		jetzt = plaetze[nr]
		bis = o.zeit + HALTEN
		jetzt["ab"] = o.zeit
	k.position = karte.mitte(jetzt["z"] as Vector2i)
	k.oben = jetzt["lage"] == "auf Wall"
	if k.oben:
		k.posten_zelle = jetzt["z"]
	if spiel.ego != null:
		spiel.ego.hoehe = spiel.hd.H if k.oben else 0.0
	var liste := _besatzung(Karte.KEINE if jetzt["lage"] == "Myr-HQ" else jetzt["f"])
	if not jetzt.has("posten") and o.zeit - float(jetzt["ab"]) > 1.0:
		jetzt["posten"] = liste.size()
		for e in liste:
			var d := e.position.distance_to(k.position) / Werte.ZELLE
			var weite := d <= e.reichweite_jetzt()
			var sicht := karte.sicht_von_wall(e.posten_zelle, e.position, k.position)
			jetzt["reicht"] += int(weite)
			jetzt["sicht"] += int(sicht)
			jetzt["ziel"] += int(weite and sicht)
			jetzt["trifft"] += int(_brakk_trifft(k, e))
			jetzt["beides"] += int(_brakk_trifft(k, e) and weite and sicht)
	# Brakk schießt: vier Treffer je Sekunde mit 1 Schaden auf die nächste Stellung, die er treffen kann
	if o.zeit - float(jetzt["ab"]) > 1.0 and o.zeit >= float(jetzt.get("naechster", 0.0)):
		jetzt["naechster"] = o.zeit + 0.25
		_treffe(k, liste, 1.0)
	return false


func _treffe(k: Kommandant, liste: Array[Einheit], menge: float) -> Einheit:
	var bester: Einheit = null
	for e in liste:
		if e.leben > 0.0 and (bester == null or e.position.distance_to(k.position) < bester.position.distance_to(k.position)) and _brakk_trifft(k, e):
			bester = e
	if bester == null:
		return null
	var t: Variant = o._ziele.get("e%d" % bester.get_instance_id())
	if t == null:
		return null
	spiel.schuss_herkunft = k.position
	o.treffer(t as Order24.TechnoZiel, menge)
	spiel.schuss_herkunft = Vector2.INF
	return bester


func _neu(f: Vector2i, lage: String, soll: int, z: Vector2i) -> Dictionary:
	return {"f": f, "lage": lage, "soll": soll, "z": z, "reicht": 0, "sicht": 0, "ziel": 0, "trifft": 0, "beides": 0, "schuesse": 0, "treffer": 0, "schaden": 0.0, "andere": 0.0, "rest": 0.0}


func _plaetze_suchen() -> void:
	var liste := o.fabrik_hp.keys()
	liste.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return a.x < b.x)
	if haelfte != "":
		liste = liste.slice(0, 2) if haelfte == "erste" else liste.slice(2)
	for f: Vector2i in liste:
		for d: int in DISTANZEN:
			for lage: String in ["frei", "auf Wall", "hinter Wall"]:
				var z := _platz(f, d, lage)
				if z != Karte.KEINE:
					plaetze.append(_neu(f, lage, d, z))
				else:
					print("B24S kein Platz: %s %s %d Felder" % [o.lager_name(f), lage, d])
	if haelfte != "zweite":
		var hq: Vector2i = Werte.ANGRIFFS_ZELLE
		for r in range(1, 5):
			for dy in range(-r, r + 1):
				var z := hq + Vector2i(r, dy)
				if karte.in_karte(z) and karte.ist_begehbar(z) and karte.ist_frei(z):
					plaetze.append(_neu(_naechste_fabrik(z), "Myr-HQ", 0, z))
					return


func _naechste_fabrik(z: Vector2i) -> Vector2i:
	var beste := Karte.KEINE
	for f: Vector2i in o.fabrik_hp:
		if beste == Karte.KEINE or Vector2(f - z).length() < Vector2(beste - z).length():
			beste = f
	return beste


## Platz im Abstand d (±0,7): frei = höchstens der Wall des Lagers dazwischen; hinter Wall = ein Wall gleich vor Brakk.
func _platz(f: Vector2i, d: int, lage: String) -> Vector2i:
	var liste: Array[Vector2i] = []
	for y in Werte.ZEILEN:
		for x in range(Werte.ZONE_SPALTEN, Werte.SPALTEN):
			var z := Vector2i(x, y)
			if absf(Vector2(z - f).length() - d) > 0.7 or o._im_schild(karte.mitte(z)):
				continue
			if lage == "auf Wall":
				if karte.inhalt(z) == Karte.WALL and not karte.ausbau.has(z):
					liste.append(z)
				continue
			if not karte.ist_begehbar(z) or not karte.ist_frei(z):
				continue
			var fremd := _waelle_dazwischen(z, f)
			var vorn := karte.inhalt(karte.zelle_bei(karte.mitte(z).move_toward(karte.mitte(f), Werte.ZELLE))) == Karte.WALL
			if (lage == "frei" and fremd == 0) or (lage == "hinter Wall" and vorn and fremd > 0):
				liste.append(z)
	return liste[wuerfel.randi_range(0, liste.size() - 1)] if not liste.is_empty() else Karte.KEINE


func _waelle_dazwischen(z: Vector2i, f: Vector2i) -> int:
	var n := {}
	for i in range(1, 200):
		var c := karte.zelle_bei(karte.mitte(z).lerp(karte.mitte(f), i / 200.0))
		if c != z and karte.inhalt(c) == Karte.WALL and o.lager_von(c) != f:
			n[c] = true
	return n.size()


func _stand_auswerten() -> void:
	print("B24S Fabrik | Lage | Felder | besetzt | in Reichweite | Sicht | Ziel | Brakk trifft | davon erwidert | Schüsse | Treffer | Schaden/s | andere Lager/s | Türme, Boden/s")
	for p: Dictionary in fertig:
		print("B24S %s %s | %s | %.1f | %d | %d | %d | %d | %d | %d | %d | %d | %.1f | %.1f | %.1f" % [o.lager_name(p["f"]), str(spiel.fabriken.get(p["f"], {}).get("typ", "?")), p["lage"], Vector2((p["z"] as Vector2i) - (p["f"] as Vector2i)).length(),
			int(p.get("posten", 0)), p["reicht"], p["sicht"], p["ziel"], p["trifft"], p["beides"], p["schuesse"], p["treffer"], float(p["schaden"]) / HALTEN, float(p["andere"]) / HALTEN, float(p["rest"]) / HALTEN])
	print("B24S Summe je Abstand: Felder | Plätze | besetzt | Brakk trifft | davon erwidert | Schüsse | Schaden/s")
	for lage: String in ["frei", "auf Wall", "hinter Wall", "Myr-HQ"]:
		for d: int in DISTANZEN + [0]:
			var s := fertig.filter(func(p: Dictionary) -> bool: return p["lage"] == lage and int(p["soll"]) == d)
			if s.is_empty():
				continue
			var sum := {"posten": 0, "trifft": 0, "beides": 0, "schuesse": 0, "schaden": 0.0}
			for p: Dictionary in s:
				for x: String in sum:
					sum[x] += p.get(x, 0)
			print("B24S SUMME %s | %d | %d | %d | %d | %d | %d | %.1f" % [lage, d, s.size(), sum["posten"], sum["trifft"], sum["beides"], sum["schuesse"], float(sum["schaden"]) / HALTEN / s.size()])
	print("B24S FERTIG")


# ------------------------------------------------------------------ lauf

var _lauf_nr := 0
var _lauf_f := Karte.KEINE

func _eimer() -> int:
	var d := 99.0
	if _lauf_f != Karte.KEINE:
		d = (spiel.kommandant as Kommandant).position.distance_to(karte.mitte(_lauf_f)) / Werte.ZELLE
	var i := clampi(roundi(d / 2.0) * 2, 4, 14)
	if not weiten.has(i):
		weiten[i] = {"sek": 0.0, "treffer": 0, "schaden": 0.0}
	return i


func _lauf(k: Kommandant, echt: float) -> bool:
	var ende := (ab_minute + minuten) * 60.0
	if o.zeit >= ende or o.vorbei:
		_lauf_auswerten()
		Nemesis.zuruecksetzen()
		quit(0)
		return true
	if nr < 0 or o.zeit >= bis or not o.fabrik_hp.has(_lauf_f):
		nr += 1
		bis = o.zeit + 20.0
		var liste := o.fabrik_hp.keys()
		if not liste.is_empty():
			_lauf_f = liste[(nr / 2) % liste.size()]
			var z := Karte.KEINE
			for versuch in 8:
				z = _platz(_lauf_f, [8, 10, 6, 12][(nr + versuch) % 4], "frei" if (nr + versuch) % 3 != 2 else "auf Wall")
				if z != Karte.KEINE:
					break
			if z != Karte.KEINE:
				jetzt = {"z": z}
	if jetzt.has("z"):
		var z: Vector2i = jetzt["z"]
		k.position = karte.mitte(z)
		k.oben = karte.inhalt(z) == Karte.WALL
		if k.oben:
			k.posten_zelle = z
		if spiel.ego != null:
			spiel.ego.hoehe = spiel.hd.H if k.oben else 0.0
	weiten[_eimer()]["sek"] += echt
	var m := _m(int(o.zeit / 60.0) + 1)
	m["sek"] += echt
	m["voll"] += echt * _besatzung().size()
	if o.zeit >= float(jetzt.get("naechster", 0.0)):
		jetzt["naechster"] = o.zeit + 0.25
		var e := _treffe(k, _besatzung(_lauf_f), BOT_DPS * 0.25)
		if e != null and e.leben <= 0.0:
			bot_kills += 1
		elif e == null and o.fabrik_hp.has(_lauf_f):
			var t: Variant = o._ziele.get("f%d,%d" % [_lauf_f.x, _lauf_f.y])
			if t != null:
				o.treffer(t as Order24.TechnoZiel, BOT_DPS * 0.05)   # die Fabrik selbst nur nebenbei
	return false


func _lauf_auswerten() -> void:
	print("B24L Samen %d · Minute %.0f bis %.0f · Stellungen geleert %d · Fabriken übrig %d · Wellen %d" % [samen, ab_minute, o.zeit / 60.0, bot_kills, o.fabrik_hp.size(), o.wellen])
	print("B24L Minute | Schüsse | Treffer | Schaden Stellungen | Schaden übrige | besetzt im Schnitt")
	for m: int in minute:
		var x: Dictionary = minute[m]
		print("B24L %d | %d | %d | %.0f | %.0f | %.1f" % [m, x["schuesse"], x["treffer"], x["schaden"], x["rest"], float(x["voll"]) / maxf(0.1, x["sek"])])
	print("B24L Abstand zur Fabrik | Sekunden | Treffer | Schaden/s")
	var w := weiten.keys()
	w.sort()
	for d: int in w:
		var x: Dictionary = weiten[d]
		print("B24L WEITE %d | %.0f | %d | %.1f" % [d, x["sek"], x["treffer"], float(x["schaden"]) / maxf(0.1, x["sek"])])
	print("B24L FERTIG")


# ------------------------------------------------------------------ test

var _schritt := 0
var _ab := 0.0
var _fehler := 0
var _opfer := Karte.KEINE
var _opfer_f := Karte.KEINE
var _laeufer := false
var _strahl_ab := -1.0


func pruefe(ok: bool, text: String) -> void:
	print("%s %s" % ["OK  " if ok else "FEHL", text])
	_fehler += int(not ok)


func _test(k: Kommandant) -> bool:
	if _schritt == 0:
		k.position = karte.mitte(o.brakk_start())
		if o.zeit < 12.0:
			return false
		_test_werte()
		_test_sicht(k)
		_test_nachbesetzen()
		_schritt = 1
		_ab = o.zeit
	elif _schritt == 1:
		if not _laeufer:
			for x: Variant in spiel.fabriken[_opfer_f]["einheiten"]:
				var e := x as Einheit
				if e.posten_zelle == _opfer and e.zustand == Einheit.Zustand.ZUM_POSTEN:
					_laeufer = true
					pruefe(absf(o.zeit - _ab - o.wf("besetz_verzug")) < 1.0, "Nachbesetzung: Läufer nach %.1f s unterwegs, sichtbar und verwundbar (%s)" % [o.zeit - _ab, str(e.visible and e._schutz_rest <= 0.0)])
		var oben: Variant = karte.posten.get(_opfer)
		if _laeufer and is_instance_valid(oben) and (oben as Einheit).zustand == Einheit.Zustand.AUF_POSTEN:
			pruefe(true, "Nachbesetzung: Stellung %s nach %.1f s wieder besetzt" % [str(_opfer), o.zeit - _ab])
			_schritt = 2
		elif o.zeit - _ab > 40.0:
			pruefe(false, "Nachbesetzung: Stellung %s nach 40 s leer (Läufer %s)" % [str(_opfer), str(_laeufer)])
			_schritt = 2
		_ab = o.zeit if _schritt == 2 else _ab
	elif _schritt == 2:
		# Durchschuss aus der Stellung: erst der Laserpunkt, dann der Treffer
		var e := _scharfschuetze()
		if e == null:
			pruefe(false, "kein Scharfschütze in einer Stellung")
			_schritt = 3
			return false
		e.faehigkeit = "durchschuss"
		for x in _besatzung():
			if x != e:
				x._abkling = 9.0
		k.position = karte.mitte(e.posten_zelle + Vector2i(0, -1)) if karte.ist_frei(e.posten_zelle + Vector2i(0, -1)) else karte.mitte(e.posten_zelle + Vector2i(0, 1))
		var bg: BrakkGeschosse = spiel.brakk_geschosse
		for s: Dictionary in bg.zielstrahlen:
			if s["wer"] == e and _strahl_ab < 0.0:
				_strahl_ab = o.zeit
				pruefe(float(s["sek"]) >= 0.6, "Durchschuss: Laserpunkt %.1f s vor dem Schuss" % float(s["sek"]))
		if _strahl_ab > 0.0 or o.zeit - _ab > 15.0:
			pruefe(_strahl_ab > 0.0, "Durchschuss aus der Stellung kommt mit Ansage")
			_schritt = 3
	else:
		print("TEST STELLUNGEN %s" % ("OK" if _fehler == 0 else "FEHLER %d" % _fehler))
		Nemesis.zuruecksetzen()
		quit(0 if _fehler == 0 else 1)
		return true
	return false


func _scharfschuetze() -> Einheit:
	for e in _besatzung():
		if e.truppe_typ == "scharfschuetze":
			return e
	return null


func _test_werte() -> void:
	for typ: String in ["technogunner", "plasmawerfer", "scharfschuetze"]:
		for e in _besatzung():
			if e.truppe_typ != typ or bool(e.daten.get("elite", false)):
				continue
			var weite := e.reichweite_jetzt()
			var leben := e.max_leben
			var schaden := float(e.daten["schaden"])
			e.zustand = Einheit.Zustand.BODEN   # so, als stiege sie ab
			o.stellungen._werte_setzen(e)
			var ok := is_equal_approx(leben, e.max_leben * o.wf("stellung_leben_mal")) and is_equal_approx(schaden, float(e.daten["schaden"]) * o.wf("stellung_schaden_mal")) and is_equal_approx(e.leben, e.max_leben)
			pruefe(ok, "%s oben: Leben ×%.2f, Schaden ×%.2f, unten wieder normal" % [typ, leben / e.max_leben, schaden / float(e.daten["schaden"])])
			var unten := float(e.daten["reichweite"])
			e.zustand = Einheit.Zustand.AUF_POSTEN
			o.stellungen._werte_setzen(e)
			pruefe(is_equal_approx(weite, e.reichweite_jetzt()) and is_equal_approx(leben, e.max_leben), "%s: wieder oben gleiche Werte, Reichweite %.1f statt %.1f" % [typ, weite, unten + karte.posten_bonus(e.posten_zelle, e.daten)])
			if typ == "scharfschuetze":
				pruefe(weite >= EgoModus.SCHUSS_WEITE + 1.0, "Scharfschütze reicht %.1f Felder (Brakks Grundschuss %.0f)" % [weite, EgoModus.SCHUSS_WEITE])
			break


## Sucht in der laufenden Karte je ein Beispiel für jede Sichtregel.
func _test_sicht(k: Kommandant) -> void:
	var eigen := false
	var fremd := false
	var gemeldet := false
	var dicht := false
	for e in _besatzung():
		var s := e.posten_zelle
		var f := o.stellungen.lager(s)
		for y in Werte.ZEILEN:
			for x in range(Werte.ZONE_SPALTEN, Werte.SPALTEN):
				var z := Vector2i(x, y)
				if not karte.ist_begehbar(z) or not karte.ist_frei(z) or Vector2(z - s).length() > 12.0:
					continue
				k.position = karte.mitte(z)
				o.stellungen.gemeldet.clear()
				var sieht := karte.sicht_von_wall(s, e.position, k.position)
				var dazwischen := {}
				for c in o.stellungen._felder(e.position, k.position):
					if c != s and karte.inhalt(c) == Karte.WALL:
						dazwischen[c] = karte.stueck_nr(c) == karte.stueck_nr(s) and maxi(absi(c.x - f.x), absi(c.y - f.y)) <= Order24.LAGER_RADIUS
				if sieht and not dazwischen.is_empty():
					eigen = true
					if dazwischen.values().has(false):
						pruefe(false, "Sicht: %s sieht durch fremden Wall nach %s" % [str(s), str(z)])
						return
				if not sieht and not dazwischen.is_empty() and dazwischen.values().has(false):
					fremd = true
					o.stellungen.beschossen(e)
					if karte.sicht_von_wall(s, e.position, k.position):
						gemeldet = true
					else:
						dicht = true
	pruefe(eigen, "Sicht: über die Wälle des eigenen Lagers hinweg")
	pruefe(fremd, "Sicht: fremde Wallblöcke verdecken")
	pruefe(gemeldet, "Meldung: nach einem Treffer schießt das Lager über die Kronen zurück, wo die Schusslinie frei ist")
	pruefe(dicht, "Meldung: durch Wände geht es auch dann nicht")
	k.position = karte.mitte(o.brakk_start())


func _test_nachbesetzen() -> void:
	for e in _besatzung():
		var f := o.lager_von(e.posten_zelle)
		if e.fabrik_zelle == f and (spiel.kommandant as Kommandant).position.distance_to(karte.mitte(f)) > 8.0 * Werte.ZELLE:
			_opfer = e.posten_zelle
			_opfer_f = f
			e.nimm_schaden(99999.0)
			pruefe(not is_instance_valid(karte.posten.get(_opfer)), "Besatzung von %s gefallen" % str(_opfer))
			return
	pruefe(false, "keine Besatzung gefunden")
