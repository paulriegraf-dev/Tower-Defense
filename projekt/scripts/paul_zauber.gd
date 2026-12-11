class_name PaulZauber
extends RefCounted
## Pauls Koffer-Zauber (Teil von EgoPaul): drei Element-Slots – [Q] Geld, [X] Chaos, [V] Zauber –, [R] zaubert die
## sortierte Kombination (KOMBI): QQQ Goldregen, XXX Glücksbombe, VVV Bannkreis und die Mischzauber (PaulMisch). Eine
## Kombination ohne Zauber wirkt als Zauber des stärksten Elements mit halber Kraft (Gleichstand: das zuletzt gewählte).
## Die Slots bleiben. Beim Zaubern drehen drei Walzen über Paul; zeigen alle das Element des Zaubers, ist es ein Jackpot
## und der Zauber kommt noch einmal (ab „multi3“ ×3, ab „multi4“ ×4) – an der Silhouette, falls eine steht. Zeigen zwei
## davon das Element: Kleiner Gewinn (Jetons, stärker). Die Walzen halten den Zauber nie auf.
## Jeder Zauber wirkt über einen Wirkort (`_ort`): Ziel am Fadenkreuz, Herkunft Paul oder eine Silhouette. Flächenzauber
## springen auf einer Silhouette weiter (Relais) und wirken an jeder Silhouette noch einmal schwächer (Echo); langsame
## Geschosse springen weiter, wenn sie eine Silhouette berühren.

const FARBE := {"Q": Color("ffd66b"), "X": Color("b08fb0"), "V": Color("70d0da")}
const SPELL := {"Q": "goldregen", "X": "gluecksbombe", "V": "bannkreis"}
const KOMBI := {"QQQ": "goldregen", "XXX": "gluecksbombe", "VVV": "bannkreis",
	"QQX": "falschgeld", "QQV": "schmiergeld", "QXX": "inflation", "VXX": "zaubertrick",
	"QVV": "einsatz", "VVX": "spiegel", "QVX": "jackpot"}
const SPELL_NAME := {"goldregen": "Goldregen", "gluecksbombe": "Glücksbombe", "bannkreis": "Bannkreis",
	"falschgeld": "Falschgeld", "schmiergeld": "Schmiergeld", "inflation": "Inflation", "zaubertrick": "Zaubertrick",
	"einsatz": "Einsatz", "spiegel": "Spiegelkabinett", "jackpot": "Jackpot"}
const FLAECHE := ["goldregen", "bannkreis", "schmiergeld"]   # Echo an jeder Silhouette, Relais am Zielpunkt
const GESCHOSSE := ["bombe", "falschgeld"]                   # Kontakt: Dash stößt sie an, Blink kopiert sie
const GOLD := Color("ffd66b")
const FX := "res://assets/neu/ego/paul/fx/"
const Stil := preload("res://scripts/ui/ui_stil.gd")

var kit: EgoPaul
var ego: EgoModus
var misch: PaulMisch
var automat := PaulAutomat.new()
var rng := RandomNumberGenerator.new()
var slots: Array[String] = []
var abkling := 0.0                # Rest der gemeinsamen Abklingzeit (Sekunden)
var abkling_voll := 1.0
var _cast := -1.0                 # läuft: Sekunden seit Beginn des Zauberns
var _cast_dauer := 0.9
var _gewirkt := false
var _spell := ""
var _halb := false
var _element := "Q"               # Element des laufenden Zaubers (Farbe, Walzen)
var _bonus := 1.0                 # Kleiner Gewinn: stärker
var _wieder: Array = []           # [Rest-Sekunden, Zauber, halb, Bonus] – Wiederholungen nach einem Jackpot
var _walzen_t := -1.0             # läuft: Sekunden seit Beginn der Walzen
var _walzen_dauer := 0.9          # bis die dritte Walze steht
var _walzen_stopp := 0            # so viele Walzen stehen schon (Ton, QVX-Minizauber)
var _qvx := false                 # QVX: jede Walze wirkt ihren Minizauber
var _walzen: Array[String] = []   # wo die drei Walzen stehen bleiben
var jackpot := false              # die letzten Walzen: Jackpot …
var klein := false                # … oder Kleiner Gewinn
var _klein_gezeigt := false
var _mal := 1                     # so oft wirkt der Zauber (Jackpot: Multicast)
var ziel_fest := {}               # bestätigter Zielort des letzten Zauberns (EgoPaul.zauber_setzen); leer: Fadenkreuz
var gewirkt_zahl := 0             # so oft hat ein Zauber gewirkt (Prüfung; ohne Echos)
var minis := 0                    # QVX-Minizauber (Prüfung)
var regen: Array = []             # {p, r, rest, takt, schaden, n, spawn, puls, echo, illusion}
var bomben: Array = []            # langsame Geschosse (Glücksbombe, Falschgeld): {art, p, r, tempo, rest, staerke, knoten, t, …}
var kreise: Array = []            # {p, r, rest, voll, tempo, knoten, echo}
var texte: Array = []             # {p3, text, farbe, t}
var _faellt: Array = []           # fallende Münzen des Goldregens {knoten}
static var _tex := {}


func _init(p_kit: EgoPaul) -> void:
	kit = p_kit
	ego = p_kit.ego
	rng.randomize()
	misch = PaulMisch.new(self)


func w(schluessel: String) -> Dictionary:
	return Werte.PAUL_EGO[schluessel]


static func bild(name: String) -> Texture2D:
	if not _tex.has(name):
		var pfad := FX + name + ".png"
		var t: Texture2D = null
		if ResourceLoader.exists(pfad):
			t = load(pfad) as Texture2D
		else:
			var img := Image.load_from_file(ProjectSettings.globalize_path(pfad))
			t = ImageTexture.create_from_image(img) if img != null else null
		_tex[name] = t
	return _tex[name]


# ------------------------------------------------------------------ Slots und Zaubern

## [Q] / [X] / [V]: Element in den nächsten Slot (voll: das älteste fällt heraus).
func element(e: String) -> void:
	slots.append(e)
	while slots.size() > 3:
		slots.pop_front()
	kit.klang("ui-klick-neu", "ui-klick", -8.0)


func zaubert() -> bool:
	return _cast >= 0.0


## Kombination als sortierter Text (z. B. "QQX").
func kombi() -> String:
	var s := slots.duplicate()
	s.sort()
	return "".join(s)


## Zauber, den die Slots gerade ergeben (leer: noch keine drei; sonst ggf. der Ersatz mit halber Kraft).
func spell_jetzt() -> String:
	if slots.size() < 3:
		return ""
	return str(KOMBI.get(kombi(), SPELL[dominant()]))


## Stärkstes Element der Slots (Gleichstand: das zuletzt gewählte).
func dominant() -> String:
	var beste := ""
	var n := 0
	for i in range(slots.size() - 1, -1, -1):
		var c := slots.count(slots[i])
		if c > n:
			n = c
			beste = slots[i]
	return beste


## Warum [R] gerade nicht geht ("" = es geht): fehlende Elemente, Abklingzeit.
func warum_nicht() -> String:
	if slots.size() < 3:
		return tr("Noch ein Element.") if slots.size() == 2 else tr("Noch %d Elemente.") % (3 - slots.size())
	if abkling > 0.0:
		return tr("Abklingzeit %d s") % ceili(abkling)
	return ""


## Zaubern, wenn drei Slots belegt sind und die Abklingzeit um ist. `fest`: bestätigter Zielort (Zielmodus) – dort
## wirken Zauber, Walzen-Minizauber und Multicast-Wiederholungen; leer = am Fadenkreuz. true = es wird gezaubert.
func zaubern(fest: Dictionary = {}) -> bool:
	if zaubert():
		return false
	if slots.size() < 3:
		ego.spiel.melde(tr("Erst drei Elemente wählen ([Q], [X], [V]).") if kit.f().frei("elem_x") else tr("Erst dreimal [Q] drücken."), 1.6)
		return false
	if abkling > 0.0:
		return false
	var d := w("zauber")
	var dom := dominant()
	var rein := slots.count(dom) == 3
	_spell = str(KOMBI.get(kombi(), ""))
	_halb = _spell == ""
	if _halb:
		_spell = str(SPELL[dom])
		ego.spiel.melde(tr("%s noch nicht gelernt – %s mit halber Kraft.") % [kombi(), tr(str(SPELL_NAME[_spell]))], 1.8)
	ziel_fest = fest
	_element = dom
	_cast_dauer = float(d["cast"])
	_cast = 0.0
	_gewirkt = false
	abkling_voll = float(w(_spell).get("abkling", d["abkling"])) / kit.gold_faktor * kit.trank_faktor("kuehl")
	abkling = abkling_voll
	_qvx = _spell == "jackpot"
	_walzen = rolle_walzen(dom, rein)
	_walzen_dauer = _cast_dauer
	if _qvx:   # eigene Walzen: jede zeigt gleich wahrscheinlich Q, X oder V
		_walzen.clear()
		for i in 3:
			_walzen.append(["Q", "X", "V"][rng.randi_range(0, 2)])
		_walzen_dauer = float(w("jackpot")["walzen"])
	jackpot = _walzen.count(_walzen[0]) == 3 if _qvx else _walzen.count(dom) == 3
	klein = not _qvx and not jackpot and _walzen.count(dom) == 2
	_klein_gezeigt = false
	var basis := _walzen_dauer
	if _walzen[0] == _walzen[1] and (_qvx or _walzen[0] == dom):   # Spannung: die dritte Walze läuft länger aus
		_walzen_dauer += float(d["spannung"])
	automat.start(_walzen, dom, _spell, _qvx, basis, _walzen_dauer)
	_mal = 1
	_bonus = float(w("kleiner_gewinn")["staerke"]) if klein else 1.0
	_walzen_t = 0.0
	_walzen_stopp = 0
	_wieder.clear()
	kit.zaehle("kombi_" + kombi())
	if jackpot and _qvx:
		kit.zaehle("jackpots")
	elif jackpot:
		kit.zaehle("jackpots")
		var mal := 4 if kit.f().frei("multi4") else (3 if kit.f().frei("multi3") else 2)
		_mal = mal
		var wirkt := _wirkt_t()
		for i in mal - 1:
			_wieder.append([wirkt + float(d["multi_pause"]) * (i + 1), _spell, _halb, _bonus])
	ego.schulter.aktion("zauber", _cast_dauer)
	kit.klang("paul_kasse", "ui-klick", -4.0)
	kit.klang("paul_walzen_lauf")
	ego._fov_puls = maxf(ego._fov_puls, 1.5)   # Ausholen
	return true


## Zeitpunkt, an dem der Zauber wirkt (Bild „wirkt“ von 9 der Zauber-Animation).
func _wirkt_t() -> float:
	return _cast_dauer * float(w("zauber")["wirkt"]) / 9.0


## Wo die drei Walzen stehen bleiben: jede zeigt mit Wahrscheinlichkeit p das Element des Zaubers (sonst eins der
## beiden anderen) – p = 1/3 gibt einen Jackpot in 27 Würfen, reine Kombination p = ³√(1/9) gibt einen in 9.
## Kasinotrank: Jackpot- und Kleiner-Gewinn-Chance mal Faktor (Jackpot höchstens „jackpot_max“), danach die Walzen.
func rolle_walzen(dom: String, rein: bool) -> Array[String]:
	var p := pow(1.0 / 9.0, 1.0 / 3.0) if rein else 1.0 / 3.0
	var andere: Array[String] = []
	for e: String in ["Q", "X", "V"]:
		if e != dom:
			andere.append(e)
	var aus: Array[String] = []
	var k := kit.trank_faktor("kasino")
	if k > 1.0:
		var jp := minf(float(kit.traenke.w()["jackpot_max"]), pow(p, 3.0) * k)
		var kl := minf(1.0 - jp, 3.0 * p * p * (1.0 - p) * k)
		var x := rng.randf()
		var soll := 3 if x < jp else (2 if x < jp + kl else rng.randi_range(0, 1))
		for i in 3:
			aus.append(dom if i < soll else andere[rng.randi_range(0, 1)])
		for i in range(2, 0, -1):   # mischen: wo die Treffer stehen, ist Zufall
			var j := rng.randi_range(0, i)
			var t := aus[i]
			aus[i] = aus[j]
			aus[j] = t
		return aus
	for i in 3:
		aus.append(dom if rng.randf() < p else andere[rng.randi_range(0, 1)])
	return aus


func weiter(dt: float) -> void:
	abkling = maxf(0.0, abkling - dt)
	kit._fest = ziel_fest   # Zauber, Walzen und Wiederholungen am bestätigten Ort
	automat.weiter(dt)
	if _cast >= 0.0:
		_cast += dt
		if not _gewirkt and _cast >= _wirkt_t():
			_gewirkt = true
			wirke(_spell, _halb, _bonus)
			kit.traenke.glueck_planen(_spell, _halb, _bonus)
		if _cast >= _cast_dauer:
			_cast = -1.0
	if _walzen_t >= 0.0:
		var vorher := _walzen_t
		_walzen_t += dt
		while _walzen_stopp < 3 and _walzen_t >= automat.stopp(_walzen_stopp):
			_walzen_stopp += 1
			kit.klang("paul_walze", "ui-klick-neu", -10.0)   # Platzhalter, bis es paul_walze.ogg gibt
			if _qvx:
				_jackpot_walze(_walzen_stopp - 1)
		if jackpot and vorher < _walzen_dauer and _walzen_t >= _walzen_dauer:
			kit.klang("paul_jackpot", "paul_glitzer")
			automat.gewinn(true)
			ego._trauma = minf(1.0, ego._trauma + 0.12)
		if klein and not _klein_gezeigt and _walzen_t >= _walzen_dauer:
			_klein_gezeigt = true
			kit.jeton(int(w("kleiner_gewinn")["jetons"]))
			kit.klang("paul_kleingewinn", "ui-klick", -8.0)
			automat.gewinn(false)
		if _walzen_t > _walzen_dauer + float(w("zauber")["walzen_stehen"]):
			_walzen_t = -1.0
	var noch: Array = []
	for e: Array in _wieder:
		e[0] = float(e[0]) - dt
		if float(e[0]) <= 0.0:
			var sil := kit.haupt()   # Wiederholungen wirken an der Silhouette, falls eine steht
			wirke(str(e[1]), bool(e[2]), float(e[3]), sil)
			if sil == null:
				ego.schulter.aktion("zauber", _cast_dauer * 0.5)
		else:
			noch.append(e)
	_wieder = noch
	kit._fest = {}
	_regen_weiter(dt)
	_bomben_weiter(dt)
	_kreise_weiter(dt)
	misch.weiter(dt)
	for t: Dictionary in texte:
		t["t"] = float(t["t"]) + dt
	texte = texte.filter(func(t: Dictionary) -> bool: return float(t["t"]) < 1.3)


## Ein Zauber wirkt (vom Zaubern, als Jackpot-Wiederholung). `sil`: an dieser Silhouette statt an Paul.
func wirke(spell: String, halb: bool, bonus: float = 1.0, sil: PaulSilhouette = null) -> void:
	gewirkt_zahl += 1
	_wirke_ort(_ort(spell, halb, bonus, sil))
	var farbe: Color = FARBE[_element_von(spell)]
	if sil != null:
		ego.fx.strahl(ego._fuss3d() + Vector3(0, 0.6, 0), sil.position + Vector3(0, 0.6, 0), PaulSilhouette.FARBE, 0.05, 0.2)
		ego.fx._einschlag(sil.position + Vector3(0, 0.6, 0), farbe, 1.2)
	else:
		kit.wirk_blitz(farbe)


## Wirkort: Ziel am Fadenkreuz (Boden, höchstens „weite“ Felder), Richtung, Herkunft. An einer Silhouette wirkt ein
## Flächenzauber auf ihr, ein Geschoss fliegt von ihr zum Fadenkreuz.
func _ort(spell: String, halb: bool, bonus: float, sil: PaulSilhouette = null) -> Dictionary:
	var weite := (float(w(spell).get("weite", 9.0)) if Werte.PAUL_EGO.has(spell) else 9.0) * kit.trank_faktor("weite")
	var ziel := kit.ziel_boden(weite)
	var o := {"spell": spell, "halb": halb, "staerke": _staerke(halb) * bonus, "von": ego._fuss2d(), "ziel": ziel,
		"r": kit.ziel_richtung2d(), "echo": false, "illusion": false, "sil": sil}
	if sil != null:
		o["von"] = sil.fuss2d
		o["illusion"] = true
		if FLAECHE.has(spell):
			o["ziel"] = sil.fuss2d
		else:
			var r := ziel - sil.fuss2d
			if r.length() > Werte.ZELLE * 0.5:
				o["r"] = r.normalized()
	return o


func _wirke_ort(o: Dictionary) -> void:
	var spell := str(o["spell"])
	if FLAECHE.has(spell) and o["sil"] == null and not bool(o["echo"]) and not o.has("glueck"):
		var s := kit.silhouette_bei(o["ziel"])
		if s != null:
			# Relais: der Zielpunkt liegt auf der Silhouette – von ihr aus weiter in Blickrichtung
			var r: Vector2 = s.fuss2d - ego._fuss2d()
			r = r.normalized() if r.length() > 1.0 else (o["r"] as Vector2)
			o["ziel"] = kit.boden_bis(s.fuss2d, s.fuss2d + r * float(w("silhouette")["relais_weite"]) * Werte.ZELLE)
			o["illusion"] = true
			o["relais"] = s
			kit.zaehle("relais")
			ego.fx.strahl(s.position + Vector3(0, 0.6, 0), ego._zu3d(o["ziel"], 0.3), PaulSilhouette.FARBE, 0.06, 0.25)
	match spell:
		"goldregen":
			_goldregen(o)
		"gluecksbombe":
			_bombe(o)
		"bannkreis":
			_bannkreis(o)
		_:
			misch.wirke(o)
	if FLAECHE.has(spell) and not bool(o["echo"]) and not o.has("glueck"):
		for s: PaulSilhouette in kit.silhouetten:
			if not s.sichtbar() or s.fuss2d.distance_to(o["ziel"]) < float(w("silhouette")["radius"]) * Werte.ZELLE:
				continue
			var e := o.duplicate()
			e["ziel"] = s.fuss2d
			e["staerke"] = float(o["staerke"]) * float(w("silhouette")["echo"])
			e["echo"] = true
			e["illusion"] = true
			_wirke_ort(e)


## QVX: eine Walze steht – ihr Minizauber am Fadenkreuz (Echo an der Silhouette). Drei gleiche: an der letzten Walze
## stattdessen der volle Zauber des Elements und der Ringregen.
func _jackpot_walze(i: int) -> void:
	var d := w("jackpot")
	var e: String = _walzen[i]
	if jackpot:
		if i < 2:
			return
		wirke(str(SPELL[e]), false)
		misch.ringregen(kit.ziel_boden(9.0))
		texte.append({"p3": ego._zu3d(kit.ziel_boden(9.0), 1.6), "text": tr("JACKPOT!"), "farbe": GOLD, "t": 0.0, "gross": true})
		ego._einfrieren(0.08)
		return
	minis += 1
	var o := _ort(str(SPELL[e]), false, 1.0)
	o["quelle"] = "jackpot"
	match e:
		"Q":
			o["radius"] = float(d["regen_radius"])
			o["sek"] = float(d["regen_sek"])
		"X":
			o["schaden"] = float(d["bombe"])
			o["stufe"] = 1   # immer „normal“
		"V":
			o["radius"] = float(d["kreis_radius"])
			o["sek"] = float(d["kreis_sek"])
	_wirke_ort(o)
	kit.wirk_blitz(FARBE[e])


## Kontakt: ein Dash durch ein langsames Geschoss stößt es in Dash-Richtung weiter (schneller, weiter).
func kontakt_dash(a: Vector2, b: Vector2, r: Vector2, dash_nr: int) -> void:
	var d := w("kontakt")
	for g: Dictionary in bomben:
		if int(g.get("dash_nr", -1)) == dash_nr or not GESCHOSSE.has(str(g["art"])):
			continue
		var nah := Geometry2D.get_closest_point_to_segment(g["p"], a, b)
		if nah.distance_to(g["p"]) > float(d["abstand"]) * Werte.ZELLE:
			continue
		g["dash_nr"] = dash_nr
		g["r"] = r
		g["tempo"] = float(g["tempo"]) * float(d["dash_tempo"])
		g["rest"] = maxf(0.0, float(g["rest"])) + float(d["dash_weite"]) / float(g["tempo"])
		kit.zaehle("kontakte")
		ego._funke(ego._zu3d(g["p"], 0.4), 0.15, GOLD)
		ego.fx._einschlag(ego._zu3d(g["p"], 0.4), Color("ffb070"), 0.8)
		kit.klang("paul_muenzen", "hit-thud", -6.0)


## Kontakt: ein Blink durch ein langsames Geschoss legt eine Kopie an die neue Silhouette (gleiche Richtung, schwächer).
func kontakt_blink(a: Vector2, b: Vector2, sil: PaulSilhouette) -> void:
	if sil == null:
		return
	var d := w("kontakt")
	for g: Dictionary in bomben.duplicate():
		if bool(g.get("kopie", false)) or not GESCHOSSE.has(str(g["art"])):
			continue
		var nah := Geometry2D.get_closest_point_to_segment(g["p"], a, b)
		if nah.distance_to(g["p"]) > float(d["abstand"]) * Werte.ZELLE:
			continue
		var k := geschoss(str(g["art"]), sil.fuss2d, g["r"], float(g["tempo"]), maxf(0.3, float(g["rest"])), float(g["staerke"]) * float(d["blink_staerke"]), true, g["tex"], float(g["groesse"]))
		for f: String in ["stufe", "schaden", "quelle"]:
			if g.has(f):
				k[f] = g[f]
		k["p"] = sil.fuss2d
		k["kopie"] = true
		(k["relais"] as Dictionary)[sil] = true   # nicht gleich an derselben Silhouette weiterspringen
		g["kopie"] = true
		kit.zaehle("kontakte")
		ego.fx._einschlag(sil.position + Vector3(0, 0.4, 0), PaulSilhouette.FARBE, 0.8)


## Liegt ein langsames Geschoss auf dem Weg eines Dashs oder Blinks in Blickrichtung? (Hinweis am Fadenkreuz)
func kontakt_voraus() -> bool:
	var von := ego._fuss2d()
	var r := Vector2(ego._vorne().x, ego._vorne().z).normalized()
	var bis := von + r * float(w("dash")["max"]) * Werte.ZELLE
	for g: Dictionary in bomben:
		if GESCHOSSE.has(str(g["art"])) and Geometry2D.get_closest_point_to_segment(g["p"], von, bis).distance_to(g["p"]) <= float(w("kontakt")["abstand"]) * Werte.ZELLE:
			return true
	return false


func _element_von(spell: String) -> String:
	for e: String in SPELL:
		if SPELL[e] == spell:
			return e
	return _element


## Faktor auf den Schaden eines Zaubers (Heldenstufe, Goldene Munition, halbe Kraft).
func _staerke(halb: bool) -> float:
	return kit.f().schaden_faktor() * kit.gold_faktor * kit.trank_faktor("kraft") * (float(w("zauber")["halb"]) if halb else 1.0)


## Dauer eines Echos: wie die Stärke kürzer (nur Kontrollzauber ohne Schaden).
func echo_faktor(o: Dictionary) -> float:
	return float(w("silhouette")["echo"]) if bool(o["echo"]) else 1.0


# ------------------------------------------------------------------ Goldregen

func _goldregen(o: Dictionary) -> void:
	var d := w("goldregen")
	var p: Vector2 = o["ziel"]
	var sek := float(o.get("sek", d["sek"]))
	var r := float(o.get("radius", d["radius"])) * Werte.ZELLE * kit.trank_faktor("weite")
	var echo := bool(o["echo"])
	regen.append({"p": p, "r": r, "rest": sek, "takt": 0.0, "schaden": float(d["schaden"]) * float(o["staerke"]), "n": 0,
		"spawn": 0.0, "puls": 0.0, "echo": echo, "illusion": bool(o["illusion"]), "quelle": str(o.get("quelle", "goldregen"))})
	ego.spiel.effekte.welle(p, r * (0.8 if echo else 1.0), Color(GOLD, 0.5) if echo else GOLD, "funk", 0.5)
	if not echo:
		kit.klang("paul_muenzregen", "gold_zaehlen", -6.0)


func _regen_weiter(dt: float) -> void:
	var d := w("goldregen")
	var noch: Array = []
	for rg: Dictionary in regen:
		rg["rest"] = float(rg["rest"]) - dt
		rg["takt"] = float(rg["takt"]) - dt
		rg["spawn"] = float(rg["spawn"]) - dt
		rg["puls"] = float(rg["puls"]) - dt
		var p: Vector2 = rg["p"]
		var r := float(rg["r"])
		var echo := bool(rg["echo"])
		if float(rg["puls"]) <= 0.0:
			rg["puls"] = 0.45
			ego.spiel.effekte.flaeche(p, r * (0.8 if echo else 1.0), Color(GOLD, 0.22 if echo else 0.45))
		while float(rg["spawn"]) <= 0.0:
			rg["spawn"] = float(rg["spawn"]) + (0.12 if echo else 0.05)
			var a := rng.randf() * TAU
			var q := p + Vector2(cos(a), sin(a)) * sqrt(rng.randf()) * r * (0.8 if echo else 1.0)
			_muenze_faellt(ego._zu3d(q, rng.randf_range(2.2, 3.0)), echo)
		if float(rg["takt"]) <= 0.0:
			rg["takt"] = float(rg["takt"]) + float(d["takt"])
			kit.illusion = bool(rg["illusion"])
			for g: Gegner in ego.spiel.ego_gegner().duplicate():
				if not is_instance_valid(g) or g._tot or ego.spiel._geschuetzt(g) or g.position.distance_to(p) > r:
					continue
				kit.trifft(g, float(rg["schaden"]), str(rg["quelle"]))
				rg["n"] = int(rg["n"]) + 1
				if int(rg["n"]) % int(d["jeton_jeder"]) == 0:
					kit.jeton(1)
			kit.illusion = false
		if float(rg["rest"]) > 0.0:
			noch.append(rg)
	regen = noch
	var fallen: Array = []
	for m: Dictionary in _faellt:
		var k: Sprite3D = m["knoten"]
		if not is_instance_valid(k):
			continue
		k.position.y -= 7.0 * dt
		k.frame = (k.frame + 1) % k.hframes if Engine.get_process_frames() % 3 == 0 else k.frame
		if k.position.y <= 0.05:
			k.queue_free()
		else:
			fallen.append(m)
	_faellt = fallen


func _muenze_faellt(p3: Vector3, blass: bool = false) -> void:
	if _faellt.size() > 90:
		return
	var k := kit.muenz_bild()
	ego.hd.add_child(k)
	k.position = p3
	if blass:
		k.modulate = Color(1, 1, 1, 0.5)
		k.transparent = true
		k.alpha_cut = SpriteBase3D.ALPHA_CUT_DISABLED
	_faellt.append({"knoten": k})


# ------------------------------------------------------------------ langsame Geschosse (Glücksbombe, Falschgeld)

func _bombe(o: Dictionary) -> void:
	var d := w("gluecksbombe")
	var b := geschoss("bombe", o["von"], o["r"], float(d["tempo"]), float(d["sek"]), float(o["staerke"]), bool(o["illusion"]), bild("bombe"), 0.4)
	for f: String in ["stufe", "schaden", "quelle"]:
		if o.has(f):
			b[f] = o[f]
	kit.klang("paul_muenzen", "hit-thud", -10.0)


## Ein langsames Geschoss rollt von `von` in Richtung `r`; am Ende Knall (Bombe) oder Münzhaufen (Falschgeld).
func geschoss(art: String, von: Vector2, r: Vector2, tempo: float, sek: float, staerke: float, illusion: bool, tex: Texture2D, groesse: float) -> Dictionary:
	var k := Sprite3D.new()
	k.texture = tex if tex != null else PlaceholderTexture2D.new()
	k.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	k.shaded = false
	k.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	k.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	k.pixel_size = groesse / 32.0
	if art == "falschgeld":
		k.hframes = 4
		k.pixel_size = groesse / 16.0
	ego.hd.add_child(k)
	var start := von + r * 0.35 * Werte.ZELLE
	var b := {"art": art, "p": start, "r": r, "tempo": tempo, "rest": sek, "staerke": staerke, "knoten": k, "t": 0.0,
		"funke": 0.0, "relais": {}, "illusion": illusion, "tex": tex, "groesse": groesse}
	bomben.append(b)
	return b


func _bomben_weiter(dt: float) -> void:
	var noch: Array = []
	for b: Dictionary in bomben:
		b["rest"] = float(b["rest"]) - dt
		b["t"] = float(b["t"]) + dt
		var p: Vector2 = b["p"]
		var halt := float(b["rest"]) <= 0.0
		if not halt:
			var neu := p + (b["r"] as Vector2) * float(b["tempo"]) * Werte.ZELLE * dt
			if not ego.karte.ist_begehbar(ego.karte.zelle_bei(neu)) or ego.hd.ist_hoch(ego.karte.zelle_bei(neu)):
				halt = true   # rollt gegen eine Mauer
			else:
				b["p"] = neu
				p = neu
				_relais_geschoss(b)
				p = b["p"]
				for g: Gegner in ego.spiel.ego_gegner():
					if is_instance_valid(g) and not g._tot and not ego.spiel._geschuetzt(g) and g.position.distance_to(p) <= Werte.ZELLE * 0.45:
						halt = true
						break
		var k: Sprite3D = b["knoten"]
		if is_instance_valid(k):
			var t := float(b["t"])
			if b["art"] == "bombe":
				k.position = ego._zu3d(p, 0.2 + absf(sin(t * 11.0)) * 0.08)
				k.modulate = Color.WHITE.lerp(Color("ff8a3d"), 0.5 + 0.5 * sin(t * 30.0)) if float(b["rest"]) < 0.4 else Color.WHITE
			else:
				k.position = ego._zu3d(p, 0.35 + absf(sin(t * 7.0)) * 0.12)
				k.frame = int(t * 12.0) % 4
		b["funke"] = float(b["funke"]) - dt
		if float(b["funke"]) <= 0.0 and is_instance_valid(k):
			b["funke"] = 0.09
			ego.fx.strahl(k.position + Vector3(0, 0.2, 0), k.position + Vector3(rng.randf_range(-0.1, 0.1), 0.34, rng.randf_range(-0.1, 0.1)), Color("ffb070") if b["art"] == "bombe" else GOLD, 0.03, 0.1)
		if halt:
			if b["art"] == "bombe":
				_explodiert(b)
			else:
				misch.koeder_legen(p, float(b["staerke"]), bool(b["illusion"]))
			if is_instance_valid(k):
				k.queue_free()
		else:
			noch.append(b)
	bomben = noch


## Relais für Geschosse: berührt es eine Silhouette, fliegt es von ihr aus zum Fadenkreuz weiter, „relais_weite“ weiter.
func _relais_geschoss(b: Dictionary) -> void:
	var d := w("silhouette")
	var schon: Dictionary = b["relais"]
	for s: PaulSilhouette in kit.silhouetten:
		if schon.has(s) or not s.sichtbar() or (b["p"] as Vector2).distance_to(s.fuss2d) > float(d["radius"]) * Werte.ZELLE:
			continue
		schon[s] = true
		var ziel := kit.ziel_boden(9.0)
		var r := ziel - s.fuss2d
		b["p"] = s.fuss2d
		if r.length() > float(d["radius"]) * Werte.ZELLE:
			b["r"] = r.normalized()
		b["rest"] = float(b["rest"]) + float(d["relais_weite"]) / float(b["tempo"])
		b["illusion"] = true
		kit.zaehle("relais")
		ego.fx._einschlag(s.position + Vector3(0, 0.5, 0), PaulSilhouette.FARBE, 1.0)
		return


## Gewürfelt wird erst beim Knall: Rohrkrepierer, Volltreffer oder Riesenknall (mit Rückstoß).
func _explodiert(b: Dictionary) -> void:
	var stufen: Array = w("gluecksbombe")["stufen"]
	var x := rng.randf()
	var st: Array = stufen[stufen.size() - 1]
	if b.has("stufe"):
		st = stufen[int(b["stufe"])]
	else:
		for s: Array in stufen:
			x -= float(s[1])
			if x < 0.0:
				st = s
				break
	var i := stufen.find(st)
	var p: Vector2 = b["p"]
	var r := float(st[3]) * Werte.ZELLE * kit.trank_faktor("weite")
	var farbe: Color = [Color("c8b89a"), GOLD, Color("ff8a3d")][clampi(i, 0, 2)]
	var schaden := float(b.get("schaden", st[2])) * float(b["staerke"])
	ego.spiel.effekte.welle(p, r, farbe, "funk", 0.6)
	ego.spiel.effekte.flaeche(p, r, farbe)
	var p3 := ego._zu3d(p, 0.3)
	ego.fx._einschlag(p3, farbe, 1.0 + i * 0.8)
	kit.illusion = bool(b["illusion"])
	for g: Gegner in ego.spiel.ego_gegner().duplicate():
		if not is_instance_valid(g) or g._tot or ego.spiel._geschuetzt(g) or g.position.distance_to(p) > r + Werte.ZELLE * 0.2:
			continue
		kit.trifft(g, schaden, str(b.get("quelle", "gluecksbombe")))
		if float(st[4]) > 0.0 and is_instance_valid(g) and not g._tot and not BrakkFortschritt.gross(g):
			kit.presse(g, p, float(st[4]) * Werte.ZELLE)
	kit.illusion = false
	ego._trauma = minf(1.0, ego._trauma + [0.1, 0.3, 0.6][clampi(i, 0, 2)])
	Ton.spiele(ego.spiel, "hit-boom", [-12.0, -6.0, 0.0][clampi(i, 0, 2)])
	if i == 2:
		ego._einfrieren(0.1)
	texte.append({"p3": p3 + Vector3(0, 0.6, 0), "text": tr(str(st[0])) + "!", "farbe": farbe, "t": 0.0})


# ------------------------------------------------------------------ Bannkreis

func _bannkreis(o: Dictionary) -> void:
	var d := w("bannkreis")
	var p: Vector2 = o["ziel"]
	var halb := bool(o["halb"])
	var radius := float(o.get("radius", d["radius"])) * kit.trank_faktor("weite")
	var r := radius * Werte.ZELLE
	var sek := float(o.get("sek", d["sek"])) * (float(w("zauber")["halb"]) if halb else 1.0) * echo_faktor(o)
	var tempo := 1.0 - (1.0 - float(d["tempo"])) * (float(w("zauber")["halb"]) if halb else 1.0)
	var mi := flach_bild(bild("bannkreis"), radius * (0.8 if bool(o["echo"]) else 1.0), FARBE["V"])
	mi.position = ego._zu3d(p, 0.03)
	kreise.append({"p": p, "r": r, "rest": sek, "voll": sek, "tempo": tempo, "knoten": mi, "echo": bool(o["echo"])})
	ego.spiel.effekte.welle(p, r, Color(FARBE["V"], 0.5) if bool(o["echo"]) else FARBE["V"], "frost", 0.5)
	if not bool(o["echo"]):
		kit.klang("paul_glitzer", "ui-klick", -6.0)


## Flaches, drehendes Bodenbild (Bannkreis, Schmiergeld, Einsatz); ohne Datei in der Farbe.
func flach_bild(tex: Texture2D, radius_felder: float, ersatz: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2.ONE * radius_felder * 2.0
	q.orientation = PlaneMesh.FACE_Y
	mi.mesh = q
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.albedo_texture = tex
	m.albedo_color = Color(1, 1, 1, 0.0) if tex != null else Color(ersatz, 0.0)
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ego.hd.add_child(mi)
	return mi


func _kreise_weiter(dt: float) -> void:
	var d := w("bannkreis")
	var noch: Array = []
	for k: Dictionary in kreise:
		k["rest"] = float(k["rest"]) - dt
		var p: Vector2 = k["p"]
		var tempo := float(k["tempo"])
		for g: Gegner in ego.spiel.ego_gegner():
			if not is_instance_valid(g) or g._tot or g.position.distance_to(p) > float(k["r"]):
				continue
			g.frost_tempo = minf(g.frost_tempo, tempo) if g.gefroren > 0.0 else tempo
			g.gefroren = maxf(g.gefroren, 0.25)
			kit.markiere(g, float(d["mark_sek"]))
		var mi: MeshInstance3D = k["knoten"]
		if is_instance_valid(mi):
			var lebt := float(k["voll"]) - float(k["rest"])
			var a := clampf(minf(lebt / 0.25, float(k["rest"]) / 0.5), 0.0, 1.0) * (0.5 if bool(k["echo"]) else 1.0)
			var m := mi.material_override as StandardMaterial3D
			m.albedo_color.a = 0.85 * a * (0.85 + 0.15 * sin(lebt * 6.0))
			mi.rotate_y(dt * 0.6)
		if float(k["rest"]) > 0.0:
			noch.append(k)
		elif is_instance_valid(mi):
			mi.queue_free()
	kreise = noch


# ------------------------------------------------------------------ Bild

## Walzen über Paul, Jackpot und Ergebnis-Texte (über allem, EgoPaul.male_oben).
func male(ci: CanvasItem, g: Vector2, px: float) -> void:
	var kam := ego.hd.kamera
	for t: Dictionary in texte:
		var p3: Vector3 = t["p3"]
		var k := float(t["t"])
		p3.y += k * 0.5
		if kam.is_position_behind(p3):
			continue
		var s := kam.unproject_position(p3)
		if bool(t.get("gross", false)):
			Stil.holo = true
			Stil.schreibe_mittig(ci, s, str(t["text"]), 40, Color(t["farbe"], clampf((1.3 - k) / 0.4, 0.0, 1.0)))
			Stil.holo = false
		else:
			Stil.schreibe_mittig(ci, s, str(t["text"]), 22, Color(t["farbe"], clampf((1.3 - k) / 0.4, 0.0, 1.0)))
	misch.male(ci, g, px)
	if _walzen_t < 0.0:
		return
	var anker := walzen_anker(g)
	var aus := clampf((_walzen_dauer + float(w("zauber")["walzen_stehen"]) - _walzen_t) / 0.3, 0.0, 1.0)
	var schild := ""
	if jackpot and not _qvx:
		schild = "×%d" % _mal
	elif klein:
		schild = "+%d" % int(w("kleiner_gewinn")["jetons"])
	automat.male(ci, anker, px, _walzen_t, aus, schild)
	var ueber := anker - Vector2(0, PaulAutomat.oben(px) + 14.0)
	if jackpot and not _qvx and _walzen_t >= _walzen_dauer:   # QVX zeigt stattdessen den großen Schriftzug
		var puls := 0.75 + 0.25 * sin(_walzen_t * 14.0)
		Stil.holo = true
		Stil.schreibe_mittig(ci, ueber, tr("JACKPOT"), 28, Color(GOLD.lightened(0.2 * puls), aus))
		Stil.holo = false
	elif klein and _walzen_t >= _walzen_dauer:
		Stil.schreibe_mittig(ci, ueber, tr("Kleiner Gewinn"), 22, Color(GOLD, aus))


## Mitte der Walzen: von hinten über Pauls Kopf, in der Ego-Sicht als Anzeige oben mittig.
func walzen_anker(g: Vector2) -> Vector2:
	var anker := Vector2(g.x / 2.0, g.y * 0.27)
	if ego.schulter_an():
		var kam := ego.hd.kamera
		var kopf := ego._fuss3d() + Vector3(0, kit.groesse() + 0.45, 0)
		anker = Vector2(g.x / 2.0, g.y * 0.3)
		if not kam.is_position_behind(kopf):
			anker = kam.unproject_position(kopf)
	return anker


func beenden() -> void:
	for liste: Array in [bomben, kreise]:
		for e: Dictionary in liste:
			if is_instance_valid(e["knoten"]):
				(e["knoten"] as Node).queue_free()
	for m: Dictionary in _faellt:
		if is_instance_valid(m["knoten"]):
			(m["knoten"] as Node).queue_free()
	bomben.clear()
	kreise.clear()
	_faellt.clear()
	regen.clear()
	_wieder.clear()
	misch.beenden()
	_cast = -1.0
	_walzen_t = -1.0


func gefallen() -> void:
	_cast = -1.0
	_wieder.clear()
