class_name PaulZauber
extends RefCounted
## Pauls Koffer-Zauber (Teil von EgoPaul): drei Element-Slots – [Q] Geld, [X] Chaos, [V] Zauber. [R] wirkt, was in
## den Slots liegt: ein Element ist ein kleiner, zwei ein mittlerer, drei ein großer Zauber (KOMBI, sortiert); danach
## sind die Slots leer. Jede Größe hat ihre eigene Abklingzeit, laufende Wirkungen dürfen sich überlagern.
## Rollen: Q Schaden und Geld, X Bewegung und Kontrolle, V Vorbereitung. Kleine und neue mittlere Zauber stehen in
## PaulKlein, Zahltag, Kurssturz, Sturmlauf und Echo-Sturm in PaulGross, die übrigen Mischzauber in PaulMisch,
## Goldregen, Glücksbombe, Bannkreis und Jackpot hier.
## Spielautomat (PaulWalzen): Beim Zaubern drehen drei Walzen zufällig. Zeigen alle ein Element des Zaubers, ist es ein
## Jackpot = Multicast: der Zauber kommt noch einmal (×2, ab Stufe „automat“ ×3, ab Stufe „paulslot“ ×4), an der
## Silhouette, falls eine steht. Zwei Treffer: Kleiner Gewinn (stärker, Jetons). Die Walzen halten nichts auf.
## Stillgelegt hinter `zauber.walzen_timing` (PaulAutomat): jeder Zauber hält eine drehende Walze an, die dritte wirkt
## ihren großen Zauber gratis, drei gleiche sind der Paulslot.
## Jeder Zauber wirkt über einen Wirkort (`_ort`): Ziel am Fadenkreuz, Herkunft Paul oder eine Silhouette. Flächenzauber
## springen auf einer Silhouette weiter (Relais) und wirken an jeder Silhouette noch einmal schwächer (Echo); die
## Glücksbombe springt von einer Silhouette weiter, auf der sie landet.

const FARBE := {"Q": Color("ffd66b"), "X": Color("b08fb0"), "V": Color("70d0da")}
const KOMBI := {"Q": "muenzfaecher", "X": "wuerfelwurf", "V": "doppelgaenger",
	"QQ": "geldwirbel", "XX": "gluecksbombe", "VV": "bannkreis", "QX": "schnellfeuer", "QV": "falschgeld", "VX": "zaubertrick",
	"QQQ": "goldregen", "XXX": "inflation", "VVV": "spiegel", "QQX": "zahltag", "QQV": "schmiergeld", "QXX": "kurssturz",
	"VXX": "sturmlauf", "QVV": "pfaendung", "VVX": "echosturm", "QVX": "jackpot"}
const SPELL_NAME := {"muenzfaecher": "Münzfächer", "wuerfelwurf": "Würfelwurf", "doppelgaenger": "Doppelgänger",
	"geldwirbel": "Geldwirbel", "gluecksbombe": "Glücksbombe", "bannkreis": "Bannkreis", "schnellfeuer": "Schnellfeuer",
	"falschgeld": "Falschgeld", "zaubertrick": "Zaubertrick",
	"goldregen": "Goldregen", "inflation": "Inflation", "spiegel": "Spiegelkabinett", "schmiergeld": "Schmiergeld",
	"pfaendung": "Pfändung", "jackpot": "Jackpot", "zahltag": "Zahltag", "kurssturz": "Kurssturz", "sturmlauf": "Sturmlauf",
	"echosturm": "Echo-Sturm"}
const KLEIN := ["muenzfaecher", "wuerfelwurf", "doppelgaenger", "geldwirbel", "schnellfeuer"]   # PaulKlein
const GROSS := ["zahltag", "kurssturz", "sturmlauf", "echosturm"]                           # PaulGross
const SOFORT := ["geldwirbel"]   # beginnen gleich beim Zaubern und laden selbst (eigenes „cast“)
const FLAECHE := ["goldregen", "bannkreis", "schmiergeld", "pfaendung"]   # Echo an jeder Silhouette, Relais am Zielpunkt
const GESCHOSSE := ["bombe"]                                 # Kontakt: Dash stößt sie an, Blink kopiert sie
const OHNE_PAULSLOT := ["zaubertrick", "doppelgaenger", "schnellfeuer", "sturmlauf", "zahltag"]   # versetzen Paul oder wirken auf ihn
const GOLD := Color("ffd66b")
const FX := "res://assets/neu/ego/paul/fx/"
const Stil := preload("res://scripts/ui/ui_stil.gd")

var kit: EgoPaul
var ego: EgoModus
var misch: PaulMisch
var klein: PaulKlein
var fx: PaulFx                    # Sprite-Sheet-Effekte der Zauber
var gross: PaulGross
var automat := PaulAutomat.new()   # Timing-Fassung, nur mit „walzen_timing“
var walzen := PaulWalzen.new()     # Zufallsfassung (Standard)
var rng := RandomNumberGenerator.new()
var slots: Array[String] = []
var _ab: Array[float] = [0.0, 0.0, 0.0]        # Rest der Abklingzeit je Größe (klein, mittel, groß)
var _ab_voll: Array[float] = [1.0, 1.0, 1.0]
## Abklingzeit der Größe, die die Slots gerade ergeben (leer: klein).
var abkling: float:
	get:
		return _ab[_groesse() - 1]
	set(wert):
		_ab[_groesse() - 1] = wert
var abkling_voll: float:
	get:
		return _ab_voll[_groesse() - 1]
var _cast := -1.0                 # läuft: Sekunden seit Beginn des Zauberns
var _cast_dauer := 0.9
var _gewirkt := false
var _spell := ""
var _halb := false
var _element := "Q"               # Element des laufenden Zaubers (Farbe)
var _wieder: Array = []           # [Rest-Sekunden, Zauber, Ort] – Gratiszauber der Walzen, Jackpot-Teile
var _multi: Array = []            # [Rest-Sekunden, Zauber, Bonus] – Multicast-Wiederholungen (an der Silhouette)
var _walzen_t := -1.0             # läuft: Sekunden seit Beginn der Zufallswalzen
var _walzen_dauer := 0.9          # bis die dritte Walze steht
var _walzen_stopp := 0
var jackpot := false              # die laufenden Walzen enden im Jackpot
var kleiner := false              # … im Kleinen Gewinn
var _klein_gezeigt := false
var _mal := 1                     # Multicast-Faktor des laufenden Jackpots
var _bonus := 1.0                 # Stärke des laufenden Zaubers (Kleiner Gewinn)
var multi_zahl := 0               # so oft hat ein Multicast gewirkt (Prüfung)
var letzte_kombi := ""            # zuletzt gewirkte Kombination (sortiert)
var letzt_mittel := ""            # zuletzt gewirkter mittlerer Zauber (Echo-Sturm)
var paulslot := false             # drei gleiche Walzen: bis Wellenende zaubert Paul von selbst
var _slot_t := 0.0
var gratis_zahl := 0              # so oft haben die Walzen gratis gezaubert (Prüfung)
var paulslot_zahl := 0            # so oft hat der Paulslot gezaubert (Prüfung)
var ziel_fest := {}               # bestätigter Zielort des letzten Zauberns (EgoPaul.zauber_setzen); leer: Fadenkreuz
var gewirkt_zahl := 0             # so oft hat ein Zauber gewirkt (Prüfung; ohne Echos)
var regen: Array = []             # {p, r, rest, takt, schaden, n, spawn, puls, echo, illusion}
var bomben: Array = []            # Glücksbomben: {art, p, r, tempo, rest, staerke, knoten, t, …}; im Bogen mit „bogen“
var kreise: Array = []            # {p, r, rest, voll, tempo, knoten, echo}
var texte: Array = []             # {p3, text, farbe, t}
var _faellt: Array = []           # fallende Münzen des Goldregens {knoten}
static var _tex := {}
static var _wolke_tex: Texture2D


func _init(p_kit: EgoPaul) -> void:
	kit = p_kit
	ego = p_kit.ego
	rng.randomize()
	misch = PaulMisch.new(self)
	klein = PaulKlein.new(self)
	gross = PaulGross.new(self)
	fx = PaulFx.new(ego)
	fx.vorwaermen()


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


## Größe des Zaubers aus den Slots: 1 klein, 2 mittel, 3 groß (leer: 1).
func _groesse() -> int:
	return clampi(slots.size(), 1, 3)


## Rest und volle Abklingzeit einer Größe (1–3).
func abkling_von(groesse: int) -> Array:
	return [_ab[groesse - 1], _ab_voll[groesse - 1]]


## Kombination als sortierter Text (z. B. "QQX").
func kombi() -> String:
	var s := slots.duplicate()
	s.sort()
	return "".join(s)


## Zauber, den die Slots gerade ergeben (leer: keine Slots).
func spell_jetzt() -> String:
	if slots.is_empty():
		return ""
	return str(KOMBI[kombi()])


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


## Element, zu dem ein Zauber gehört (Farbe): das häufigste seiner Kombination.
static func element_von(spell: String) -> String:
	for k: String in KOMBI:
		if KOMBI[k] == spell:
			var beste := "Q"
			for e: String in ["Q", "X", "V"]:
				if k.count(e) > k.count(beste):
					beste = e
			return beste
	return "Q"


## Warum [R] gerade nicht geht ("" = es geht): keine Elemente, Abklingzeit.
func warum_nicht() -> String:
	if slots.is_empty():
		return tr("Erst ein Element wählen ([Q], [X], [V]).") if kit.f().frei("elem_x") else tr("Erst [Q] drücken.")
	if abkling > 0.0:
		return tr("Abklingzeit %d s") % ceili(abkling)
	return ""


## Zaubern, wenn ein Slot belegt und die Abklingzeit dieser Größe um ist. `fest`: bestätigter Zielort (Zielmodus) –
## dort wirkt der Zauber; leer = am Fadenkreuz. Danach sind die Slots leer. true = es wird gezaubert.
func zaubern(fest: Dictionary = {}) -> bool:
	if zaubert():
		return false
	if slots.is_empty():
		ego.spiel.melde(warum_nicht(), 1.6)
		return false
	if abkling > 0.0:
		return false
	var n := slots.size()
	var k := kombi()
	var dom := dominant()
	_spell = str(KOMBI[k])
	_halb = false
	ziel_fest = fest
	_element = element_von(_spell)
	var z := w("zauber")
	_cast_dauer = float((z["cast"] as Array)[n - 1])
	if Werte.PAUL_EGO.has(_spell):
		_cast_dauer = float(w(_spell).get("cast", _cast_dauer))
	_cast = 0.0
	_gewirkt = false
	_ab_voll[n - 1] = float((z["abkling"] as Array)[n - 1]) / kit.gold_faktor * kit.trank_faktor("kuehl")
	_ab[n - 1] = _ab_voll[n - 1]
	letzte_kombi = k
	if n == 2:
		letzt_mittel = _spell
	kit.zaehle("kombi_" + k)
	slots.clear()
	_bonus = 1.0
	if timing():
		_walze_anhalten()
	else:
		_walzen_drehen(n, k, dom)
	if not PaulPosen.zeige(ego, _spell, _element, _cast_dauer):   # Zauberpose je Zauber (paul_posen.gd)
		ego.schulter.aktion("zauber", _cast_dauer)
	kit.klang("paul_kasse", "ui-klick", -4.0)
	ego._fov_puls = maxf(ego._fov_puls, 1.5)   # Ausholen
	return true


## Zeitpunkt, an dem der Zauber wirkt (Bild „wirkt“ von 9 der Zauber-Animation; SOFORT: gleich).
func _wirkt_t() -> float:
	if SOFORT.has(_spell):
		return 0.0
	return _cast_dauer * float(w("zauber")["wirkt"]) / 9.0


func automat_frei() -> bool:
	return kit.f().frei("automat")


## Stillgelegte Timing-Walzen statt Zufall (PAUL_EGO.zauber.walzen_timing).
func timing() -> bool:
	return bool(w("zauber").get("walzen_timing", false))


## Multicast-Faktor eines Jackpots nach Heldenstufe.
func multi_faktor() -> int:
	return 4 if kit.f().frei("paulslot") else (3 if kit.f().frei("automat") else 2)


## Elemente, die auf einer Walze als Treffer zählen: klein und rein das eine Element, mittel jedes enthaltene,
## groß gemischt das stärkste.
static func treffer_elemente(n: int, k: String, dom: String) -> String:
	if n == 2:
		var aus := ""
		for e: String in ["Q", "X", "V"]:
			if k.contains(e):
				aus += e
		return aus
	if n == 3 and k.count(k[0]) != 3:
		return dom
	return k[0]


## Jackpot-Chance je Größe: klein, mittel, groß gemischt, groß rein.
func jackpot_chance(n: int, k: String) -> float:
	var c: Array = w("zauber")["chance"]
	if n == 3:
		return float(c[3]) if k.count(k[0]) == 3 else float(c[2])
	return float(c[n - 1])


## Wo die drei Walzen stehen bleiben: jede zeigt mit p = ³√Chance ein Treffer-Element (sonst ein anderes).
## Kasinotrank: Jackpot- und Kleiner-Gewinn-Chance mal Faktor (Jackpot höchstens „jackpot_max“).
func rolle_walzen(treffer: String, chance: float) -> Array[String]:
	var p := pow(chance, 1.0 / 3.0)
	var andere: Array[String] = []
	for e: String in ["Q", "X", "V"]:
		if not treffer.contains(e):
			andere.append(e)
	var hit := func() -> String: return treffer[rng.randi_range(0, treffer.length() - 1)]
	var fehl := func() -> String: return andere[rng.randi_range(0, andere.size() - 1)]
	var aus: Array[String] = []
	var kf := kit.trank_faktor("kasino")
	if kf > 1.0:
		var jp := minf(float(Werte.PAUL_EGO["traenke"]["jackpot_max"]), pow(p, 3.0) * kf)
		var kl := minf(1.0 - jp, 3.0 * p * p * (1.0 - p) * kf)
		var x := rng.randf()
		var soll := 3 if x < jp else (2 if x < jp + kl else rng.randi_range(0, 1))
		for i in 3:
			aus.append(hit.call() if i < soll else fehl.call())
		for i in range(2, 0, -1):   # mischen: wo die Treffer stehen, ist Zufall
			var j := rng.randi_range(0, i)
			var t := aus[i]
			aus[i] = aus[j]
			aus[j] = t
		return aus
	for i in 3:
		aus.append(hit.call() if rng.randf() < p else fehl.call())
	return aus


## Beim Zaubern: die Zufallswalzen drehen; Jackpot plant den Multicast, Kleiner Gewinn macht den Zauber stärker.
func _walzen_drehen(n: int, k: String, dom: String) -> void:
	var z := w("zauber")
	var treffer := treffer_elemente(n, k, dom)
	var aus := rolle_walzen(treffer, jackpot_chance(n, k))
	var hits := 0
	for e: String in aus:
		if treffer.contains(e):
			hits += 1
	jackpot = hits == 3
	kleiner = hits == 2
	_klein_gezeigt = false
	_walzen_dauer = maxf(_cast_dauer, float(z["walzen_min"]))
	var basis := _walzen_dauer
	if treffer.contains(aus[0]) and treffer.contains(aus[1]):   # Spannung: die dritte Walze läuft länger aus
		_walzen_dauer += float(z["spannung"])
	walzen.start(aus, treffer, _spell, false, basis, _walzen_dauer)
	_walzen_t = 0.0
	_walzen_stopp = 0
	_mal = 1
	if kleiner:
		_bonus = float(w("kleiner_gewinn")["staerke"])
		kit.zaehle("kleine_gewinne")   # Run-Protokoll (BrakkProtokoll: Zähler je Runde)
	if jackpot:
		_mal = multi_faktor()
		kit.zaehle("jackpots")
		for i in _mal - 1:
			_multi.append([_walzen_dauer + float(z["multi_pause"]) * i, _spell, _bonus])
	kit.klang("paul_walzen_lauf")


func _walzen_weiter(dt: float) -> void:
	walzen.weiter(dt)
	if _walzen_t < 0.0:
		return
	var vorher := _walzen_t
	_walzen_t += dt
	while _walzen_stopp < 3 and _walzen_t >= walzen.stopp(_walzen_stopp):
		_walzen_stopp += 1
		kit.klang("paul_walze", "ui-klick-neu", -10.0)
	if jackpot and vorher < _walzen_dauer and _walzen_t >= _walzen_dauer:
		kit.klang("paul_jackpot", "paul_glitzer")
		walzen.gewinn(true)
		texte.append({"p3": ego._fuss3d() + Vector3(0, 2.0, 0), "text": tr("JACKPOT ×%d") % _mal, "farbe": GOLD, "t": 0.0, "gross": true})
		ego._trauma = minf(1.0, ego._trauma + 0.12)
		ego._einfrieren(0.06)
	if kleiner and not _klein_gezeigt and _walzen_t >= _walzen_dauer:
		_klein_gezeigt = true
		kit.jeton(int(w("kleiner_gewinn")["jetons"]))
		kit.klang("paul_kleingewinn", "ui-klick", -8.0)
		walzen.gewinn(false)
	if _walzen_t > _walzen_dauer + float(w("zauber")["walzen_stehen"]):
		_walzen_t = -1.0


## Der Zauber hält die drehende Walze an; steht die dritte: ihr großer Zauber gratis, drei gleiche: Paulslot.
func _walze_anhalten() -> void:
	if not automat_frei():
		return
	var aus := automat.rast()
	kit.klang("paul_walze", "ui-klick-neu", -8.0)
	if aus.size() < 3:
		return
	var s := aus.duplicate()
	s.sort()
	var spell := str(KOMBI.get("".join(s), ""))
	if spell != "":
		automat.krone = spell
		_wieder.append([_wirkt_t() + 0.45, spell, ziel_fest])
	gratis_zahl += 1
	kit.zaehle("walzen_voll")
	var drei := aus.count(aus[0]) == 3
	automat.gewinn(drei)
	if drei and kit.f().frei("paulslot"):
		paulslot = true
		_slot_t = float(w("zauber")["paulslot_takt"])
		kit.zaehle("jackpots")
		kit.klang("paul_jackpot", "paul_glitzer")
		texte.append({"p3": ego._fuss3d() + Vector3(0, 2.0, 0), "text": tr("PAULSLOT!"), "farbe": GOLD, "t": 0.0, "gross": true})
		ego._einfrieren(0.08)
	else:
		kit.klang("paul_kleingewinn", "ui-klick", -6.0)


func weiter(dt: float) -> void:
	for i in 3:
		_ab[i] = maxf(0.0, _ab[i] - dt)
	if timing():
		automat.tempo = 1.0 / float(w("zauber")["walzen_takt"]) / kit.trank_faktor("kasino")
		automat.stehen_sek = float(w("zauber")["walzen_stehen"])
		if automat_frei():
			automat.weiter(dt)
	else:
		_walzen_weiter(dt)
	kit._fest = ziel_fest   # der Zauber wirkt am bestätigten Ort
	if _cast >= 0.0:
		_cast += dt
		if not _gewirkt and _cast >= _wirkt_t():
			_gewirkt = true
			wirke(_spell, _halb, _bonus)
			kit.traenke.glueck_planen(_spell, _halb, _bonus)
		if _cast >= _cast_dauer:
			_cast = -1.0
	var noch: Array = []
	for e: Array in _wieder:
		e[0] = float(e[0]) - dt
		if float(e[0]) <= 0.0:
			kit._fest = e[2]
			wirke(str(e[1]), false)
			kit._fest = ziel_fest
		else:
			noch.append(e)
	_wieder = noch
	var mnoch: Array = []
	for e: Array in _multi:
		e[0] = float(e[0]) - dt
		if float(e[0]) <= 0.0:
			var sil := kit.haupt()   # Wiederholungen wirken an der Silhouette, falls eine steht
			wirke(str(e[1]), false, float(e[2]), sil)
			multi_zahl += 1
			kit.zaehle("multicast")
			if sil == null and not PaulPosen.zeige(ego, str(e[1]), element_von(str(e[1])), _cast_dauer * 0.5):   # Multicast: Pose nachgezogen
				ego.schulter.aktion("zauber", _cast_dauer * 0.5)
		else:
			mnoch.append(e)
	_multi = mnoch
	kit._fest = {}
	if paulslot:
		_slot_t -= dt
		if _slot_t <= 0.0:
			_slot_t += float(w("zauber")["paulslot_takt"])
			_paulslot_zauber()
	_regen_weiter(dt)
	_bomben_weiter(dt)
	_kreise_weiter(dt)
	klein.weiter(dt)
	gross.weiter(dt)
	misch.weiter(dt)
	fx.weiter(dt)
	for t: Dictionary in texte:
		t["t"] = float(t["t"]) + dt
	texte = texte.filter(func(t: Dictionary) -> bool: return float(t["t"]) < 1.3)


## Paulslot: ein zufälliger Zauber auf den nächsten Gegner in Reichweite (ohne Gegner: nichts).
func _paulslot_zauber() -> void:
	var ziel: Gegner = null
	for g: Gegner in ego.spiel.ego_gegner():
		if not is_instance_valid(g) or g._tot or ego.spiel._geschuetzt(g):
			continue
		if g.position.distance_to(ego._fuss2d()) <= 9.0 * Werte.ZELLE and (ziel == null or g.position.distance_to(ego._fuss2d()) < ziel.position.distance_to(ego._fuss2d())):
			ziel = g
	if ziel == null:
		return
	var arten: Array = []
	for spell: String in KOMBI.values():
		if not OHNE_PAULSLOT.has(spell) and not arten.has(spell):
			arten.append(spell)
	var spell: String = arten[rng.randi_range(0, arten.size() - 1)]
	var kam := ego.hd.kamera.global_position
	kit._fest = {"p": ziel.position, "fuss": ego._fuss2d(), "kam": kam, "blick": (ego._ziel_mitte(ziel) - kam).normalized()}
	wirke(spell, false)
	kit._fest = {}
	paulslot_zahl += 1
	automat.krone = spell
	texte.append({"p3": ego._zu3d(ziel.position, 1.4), "text": tr(str(SPELL_NAME[spell])), "farbe": GOLD, "t": 0.0})


## Wellenende: Köder und Schmiergeld weg, der Paulslot hört auf.
func runde_ende() -> void:
	misch.runde_ende()
	paulslot = false


## Ein Zauber wirkt (vom Zaubern, gratis von den Walzen, vom Paulslot). `sil`: an dieser Silhouette statt an Paul.
func wirke(spell: String, halb: bool, bonus: float = 1.0, sil: PaulSilhouette = null) -> void:
	gewirkt_zahl += 1
	_wirke_ort(_ort(spell, halb, bonus, sil))
	var farbe: Color = FARBE[element_von(spell)]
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
		"jackpot":
			_jackpot(o)
		_:
			if KLEIN.has(spell):
				klein.wirke(o)
			elif GROSS.has(spell):
				gross.wirke(o)
			else:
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


## QVX Jackpot: die drei Grundzauber klein nacheinander am Ziel (Goldregen, Glücksbombe, Bannkreis), dazu der
## Ringregen – jeder gekaufte Ring wirkt einmal.
func _jackpot(o: Dictionary) -> void:
	var d := w("jackpot")
	for i in 3:
		var m := o.duplicate()
		m["quelle"] = "jackpot"
		match i:
			0:
				m["spell"] = "goldregen"
				m["radius"] = float(d["regen_radius"])
				m["sek"] = float(d["regen_sek"])
				_goldregen(m)
			1:
				m["spell"] = "gluecksbombe"
				m["schaden"] = float(d["bombe"])
				m["stufe"] = 1   # immer „normal“
				_bombe(m)
			2:
				m["spell"] = "bannkreis"
				m["radius"] = float(d["kreis_radius"])
				m["sek"] = float(d["kreis_sek"])
				_bannkreis(m)
	misch.ringregen(o["ziel"])
	texte.append({"p3": ego._zu3d(o["ziel"], 1.6), "text": tr("JACKPOT!"), "farbe": GOLD, "t": 0.0, "gross": true})
	kit.zaehle("jackpots")
	kit.klang("paul_jackpot", "paul_glitzer")
	ego._einfrieren(0.08)


## Kontakt: ein Dash durch eine Glücksbombe stößt sie in Dash-Richtung weiter (schneller, weiter).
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
		if g.has("bogen"):   # im Flug: neuer Bogen in Dash-Richtung
			_bogen_neu(g, g["p"], kit.boden_bis(g["p"], (g["p"] as Vector2) + r * float(d["dash_weite"]) * Werte.ZELLE))
		else:
			g["tempo"] = float(g["tempo"]) * float(d["dash_tempo"])
			g["rest"] = maxf(0.0, float(g["rest"])) + float(d["dash_weite"]) / float(g["tempo"])
		kit.zaehle("kontakte")
		ego._funke(ego._zu3d(g["p"], 0.4), 0.15, GOLD)
		ego.fx._einschlag(ego._zu3d(g["p"], 0.4), Color("ffb070"), 0.8)
		kit.klang("paul_muenzen", "hit-thud", -6.0)


## Kontakt: ein Blink durch eine Glücksbombe legt eine Kopie an die neue Silhouette (gleiche Richtung, schwächer).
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
		if g.has("bogen"):
			_bogen_neu(k, sil.fuss2d, kit.boden_bis(sil.fuss2d, sil.fuss2d + ((g["ziel"] as Vector2) - (g["start"] as Vector2))))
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


## Faktor auf den Schaden eines Zaubers (Heldenstufe, Goldene Munition, halbe Kraft).
func _staerke(halb: bool) -> float:
	return kit.f().schaden_faktor() * kit.gold_faktor * kit.trank_faktor("kraft") * kit.trank_faktor("zauber") * (float(w("zauber")["halb"]) if halb else 1.0)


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
	var wolke: Array = []
	if not regen.any(func(alt: Dictionary) -> bool: return (alt["p"] as Vector2).distance_to(p) < r * 0.5 and not (alt["wolke"] as Array).is_empty()):
		wolke = _wolke(p, r, echo)   # Multicast und Glückstrunk an derselben Stelle: eine Wolke, sonst türmen sie sich zu einem Klotz
	regen.append({"p": p, "r": r, "rest": sek, "takt": 0.0, "schaden": float(d["schaden"]) * float(o["staerke"]), "n": 0,
		"spawn": 0.0, "puls": 0.0, "echo": echo, "illusion": bool(o["illusion"]), "quelle": str(o.get("quelle", "goldregen")),
		"voll": sek, "wolke": wolke})
	ego.spiel.effekte.welle(p, r * (0.8 if echo else 1.0), Color(GOLD, 0.5) if echo else GOLD, "funk", 0.5)
	for k in ceili(sek / 2.0):   # Sternenregen, alle 2 s neu, solange der Regen fällt
		_fx_spaeter(k * 2.0, "goldregen", ego._zu3d(p, 0.0), r / Werte.ZELLE * 2.0 / 2.6, Color(1, 1, 1, 0.5 if echo else 0.9))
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
		_wolke_weiter(rg)
		if float(rg["rest"]) > 0.0:
			noch.append(rg)
		else:
			for k: Sprite3D in rg["wolke"]:
				if is_instance_valid(k):
					k.queue_free()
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


## Goldene Wolke über dem Regen: ein paar weiche Ballen, aus denen die Münzen fallen.
func _wolke(p: Vector2, r: float, echo: bool) -> Array:
	if _wolke_tex == null:
		var img := Image.create(24, 16, false, Image.FORMAT_RGBA8)
		img.fill(Color(0, 0, 0, 0))
		for y in 16:
			for x in 24:
				var dx := (x - 11.5) / 12.0
				var dy := (y - 8.0) / 8.0
				var d := dx * dx + dy * dy
				if d < 1.0:
					img.set_pixel(x, y, Color("fff2c2") if dy < -0.2 and d < 0.6 else (Color("ffd66b") if d < 0.75 else Color("c8913a")))
		_wolke_tex = ImageTexture.create_from_image(img)
	var ballen: Array = []
	var n := 3 if echo else 6
	var hoch := float(w("goldregen")["wolke"])
	for i in n:
		var k := Sprite3D.new()
		k.texture = _wolke_tex
		k.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		k.shaded = false
		k.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		k.pixel_size = r / Werte.ZELLE / 24.0 * (0.8 + 0.3 * float(i % 3) / 2.0)   # halbe Größe: verdeckt in der Schulter-Sicht nicht den Himmel
		k.modulate = Color(1, 1, 1, 0.0)
		var a := TAU * float(i) / float(n)
		var q := p + Vector2(cos(a), sin(a)) * r * (0.15 + 0.45 * float(i % 2))
		k.position = ego._zu3d(q, hoch + 0.15 * float(i % 3))
		k.set_meta("y", k.position.y)
		ego.hd.add_child(k)
		ballen.append(k)
	return ballen


func _wolke_weiter(rg: Dictionary) -> void:
	var lebt := float(rg["voll"]) - float(rg["rest"])
	var a := clampf(minf(lebt / 0.3, float(rg["rest"]) / 0.5), 0.0, 1.0) * (0.3 if bool(rg["echo"]) else 0.6)
	var i := 0
	for k: Sprite3D in rg["wolke"]:
		if is_instance_valid(k):
			k.modulate.a = a
			k.position.y = float(k.get_meta("y")) + 0.06 * sin(lebt * 2.5 + i)
		i += 1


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


# ------------------------------------------------------------------ Glücksbombe (im Bogen geworfen)

## XX Glücksbombe: fliegt im Bogen zum Ziel und platzt bei der Landung; landet sie auf einer Silhouette, wirft die
## sie „relais_weite“ Felder weiter (von Paul weg).
func _bombe(o: Dictionary) -> void:
	var b := geschoss("bombe", o["von"], o["r"], 0.0, 99.0, float(o["staerke"]), bool(o["illusion"]), bild("bombe"), 0.4)
	for f: String in ["stufe", "schaden", "quelle"]:
		if o.has(f):
			b[f] = o[f]
	_bogen_neu(b, o["von"], o["ziel"])
	kit.klang("paul_muenzen", "hit-thud", -10.0)


## Neuer Bogen von `von` nach `ziel` (Pixel); die Flugzeit wächst mit der Strecke.
func _bogen_neu(b: Dictionary, von: Vector2, ziel: Vector2) -> void:
	var d := w("gluecksbombe")
	b["bogen"] = true
	b["start"] = von
	b["ziel"] = ziel
	b["p"] = von
	b["k"] = 0.0
	b["flug"] = float(d["flug"]) * clampf(von.distance_to(ziel) / (6.0 * Werte.ZELLE), 0.5, 1.4)


## Ein langsames Geschoss rollt von `von` in Richtung `r`; am Ende Knall.
func geschoss(art: String, von: Vector2, r: Vector2, tempo: float, sek: float, staerke: float, illusion: bool, tex: Texture2D, groesse: float) -> Dictionary:
	var k := Sprite3D.new()
	k.texture = tex if tex != null else PlaceholderTexture2D.new()
	k.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	k.shaded = false
	k.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	k.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	k.pixel_size = groesse / 32.0
	ego.hd.add_child(k)
	var start := von + r * 0.35 * Werte.ZELLE
	var b := {"art": art, "p": start, "r": r, "tempo": tempo, "rest": sek, "staerke": staerke, "knoten": k, "t": 0.0,
		"funke": 0.0, "relais": {}, "illusion": illusion, "tex": tex, "groesse": groesse}
	bomben.append(b)
	return b


func _bomben_weiter(dt: float) -> void:
	var noch: Array = []
	for b: Dictionary in bomben:
		b["t"] = float(b["t"]) + dt
		var halt := false
		var hoch := 0.2 + absf(sin(float(b["t"]) * 11.0)) * 0.08
		if b.has("bogen"):
			b["k"] = minf(1.0, float(b["k"]) + dt / float(b["flug"]))
			var k := float(b["k"])
			b["p"] = (b["start"] as Vector2).lerp(b["ziel"], k)
			hoch = 0.25 + 4.0 * float(w("gluecksbombe")["bogen"]) * k * (1.0 - k)
			if k >= 1.0 and not _relais_bogen(b):
				halt = true
		else:
			b["rest"] = float(b["rest"]) - dt
			halt = float(b["rest"]) <= 0.0
			if not halt:
				var neu: Vector2 = (b["p"] as Vector2) + (b["r"] as Vector2) * float(b["tempo"]) * Werte.ZELLE * dt
				if not ego.karte.ist_begehbar(ego.karte.zelle_bei(neu)) or ego.hd.ist_hoch(ego.karte.zelle_bei(neu)):
					halt = true   # rollt gegen eine Mauer
				else:
					b["p"] = neu
					_relais_geschoss(b)
					for g: Gegner in ego.spiel.ego_gegner():
						if is_instance_valid(g) and not g._tot and not ego.spiel._geschuetzt(g) and g.position.distance_to(b["p"]) <= Werte.ZELLE * 0.45:
							halt = true
							break
		var p: Vector2 = b["p"]
		var kn: Sprite3D = b["knoten"]
		if is_instance_valid(kn):
			kn.position = ego._zu3d(p, hoch)
			var spaet: bool = float(b["k"]) > 0.75 if b.has("bogen") else float(b["rest"]) < 0.4
			kn.modulate = Color.WHITE.lerp(Color("ff8a3d"), 0.5 + 0.5 * sin(float(b["t"]) * 30.0)) if spaet else Color.WHITE
		b["funke"] = float(b["funke"]) - dt
		if float(b["funke"]) <= 0.0 and is_instance_valid(kn):
			b["funke"] = 0.09
			ego.fx.strahl(kn.position + Vector3(0, 0.2, 0), kn.position + Vector3(rng.randf_range(-0.1, 0.1), 0.34, rng.randf_range(-0.1, 0.1)), Color("ffb070"), 0.03, 0.1)
		if halt:
			_explodiert(b)
			if is_instance_valid(kn):
				kn.queue_free()
		else:
			noch.append(b)
	bomben = noch


## Relais im Bogen: landet die Bombe auf einer Silhouette, fliegt sie von ihr aus „relais_weite“ Felder weiter.
func _relais_bogen(b: Dictionary) -> bool:
	var d := w("silhouette")
	var schon: Dictionary = b["relais"]
	for s: PaulSilhouette in kit.silhouetten:
		if schon.has(s) or not s.sichtbar() or (b["p"] as Vector2).distance_to(s.fuss2d) > float(d["radius"]) * Werte.ZELLE:
			continue
		schon[s] = true
		var r: Vector2 = s.fuss2d - (b["start"] as Vector2)
		r = r.normalized() if r.length() > 1.0 else (b["r"] as Vector2)
		_bogen_neu(b, s.fuss2d, kit.boden_bis(s.fuss2d, s.fuss2d + r * float(d["relais_weite"]) * Werte.ZELLE))
		b["illusion"] = true
		kit.zaehle("relais")
		ego.fx._einschlag(s.position + Vector3(0, 0.5, 0), PaulSilhouette.FARBE, 1.0)
		return true
	return false


## Relais für rollende Geschosse: berührt es eine Silhouette, fliegt es von ihr aus zum Fadenkreuz weiter.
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
		b["rest"] = float(b["rest"]) + float(d["relais_weite"]) / maxf(0.1, float(b["tempo"]))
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
	fx.spiele("bombe_knall", ego._zu3d(p, 0.6), r / Werte.ZELLE * 2.0 / 2.4, Color(1, 1, 1, [0.55, 0.9, 1.0][clampi(i, 0, 2)]))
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


## Flaches, drehendes Bodenbild (Bannkreis, Schmiergeld, Pfändung); ohne Datei in der Farbe.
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

## Spielautomat über Paul und Ergebnis-Texte (über allem, EgoPaul.male_oben).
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
	if not timing():
		_walzen_malen(ci, g, px)
		return
	if not automat_frei():
		return
	var schild := tr("PAULSLOT") if paulslot else ""
	if automat.stand.size() == 3 and automat.krone != "jackpot":
		schild = tr(str(SPELL_NAME.get(automat.krone, "")))
	automat.male(ci, walzen_anker(g), px, 0.92, schild)


func _walzen_malen(ci: CanvasItem, g: Vector2, px: float) -> void:
	if _walzen_t < 0.0:
		return
	var anker := walzen_anker(g)
	var aus := clampf((_walzen_dauer + float(w("zauber")["walzen_stehen"]) - _walzen_t) / 0.3, 0.0, 1.0)
	var schild := ""
	if jackpot:
		schild = "×%d" % _mal
	elif kleiner:
		schild = "+%d" % int(w("kleiner_gewinn")["jetons"])
	walzen.male(ci, anker, px, _walzen_t, aus, schild)
	if kleiner and _walzen_t >= _walzen_dauer:
		var ueber := anker - Vector2(0, PaulWalzen.oben(px) + 14.0)
		Stil.schreibe_mittig(ci, ueber, tr("Kleiner Gewinn"), 22, Color(GOLD, aus))


## Effekt nach `sek` Sekunden (Goldregen wiederholt seinen Sternenregen).
func _fx_spaeter(sek: float, name: String, wo: Vector3, gross_: float, farbe: Color) -> void:
	if sek <= 0.0:
		fx.spiele(name, wo, gross_, farbe)
		return
	ego.get_tree().create_timer(sek, false).timeout.connect(func() -> void: fx.spiele(name, wo, gross_, farbe))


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
	for rg: Dictionary in regen:
		for k: Sprite3D in rg.get("wolke", []):
			if is_instance_valid(k):
				k.queue_free()
	bomben.clear()
	kreise.clear()
	_faellt.clear()
	regen.clear()
	_wieder.clear()
	klein.beenden()
	gross.beenden()
	misch.beenden()
	fx.leeren()
	automat.zuruecksetzen()
	paulslot = false
	_multi.clear()
	_walzen_t = -1.0
	_cast = -1.0


func gefallen() -> void:
	_cast = -1.0
	_wieder.clear()
	_multi.clear()
