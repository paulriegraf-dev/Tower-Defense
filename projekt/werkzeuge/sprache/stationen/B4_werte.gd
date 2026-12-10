extends RefCounted
## Station B4: alle Anzeigetexte aus werte.gd und karten/*.json, ohne Partie.
## „tabellen“: jeder Text aus den Konstanten von Werte, so übersetzt, wie eine Anzeige es tut (Sprache.t).
## „funktionen“: was die Textfunktionen von Werte zurückgeben (Ansagen, Herausforderungen, Ziele, Ringtexte …).
## „karten“: name/beschreibung/ansage/einfuehrung der mitgelieferten Karten und Szenarien.
## Auf Deutsch muss alles gleich bleiben, auf Englisch findet der Spürhund jeden Rest.

const Tour := preload("res://werkzeuge/sprache/sprachtour.gd")
const D := preload("res://werkzeuge/sprache/sprachdaten.gd")

## Konstanten, die nur Kennungen enthalten (Namen von Werten, Modellnamen).
const OHNE_KONSTANTEN := ["BOSS_TAFEL", "MODELL_SCHLUESSEL", "STANDARD_MODELL"]
## Felder in Tabellen, die Kennungen oder Pfade sind.
const OHNE_FELDER := ["konst", "blatt", "bild", "id", "familie", "special", "ziel"]

var _box: VBoxContainer
var _platzhalter := RegEx.create_from_string("\\{[a-z_]+\\}")


func ablauf(tour: Tour) -> void:
	var c := Control.new()
	c.size = Vector2(1920, 1080)
	tour.root.add_child(c)
	_box = VBoxContainer.new()
	c.add_child(_box)

	var texte := {}
	var konst := (Werte as GDScript).get_script_constant_map()
	for name: String in konst:
		if name in OHNE_KONSTANTEN:
			continue
		_sammle(konst[name], texte)
	# Stand in Spalte 1 der Turm-/Nest-Tabellen: kurze Kleinwörter („gilt“, „abgew.“), die wie_text nicht erkennt
	for karte: String in Werte.BESATZUNG_KARTE_TURM:
		for turm: String in Werte.BESATZUNG_KARTE_TURM[karte]:
			texte[str(Werte.BESATZUNG_KARTE_TURM[karte][turm][0])] = true
	for karte: String in Werte.MG_BESATZUNG_KARTE:
		texte[str(Werte.MG_BESATZUNG_KARTE[karte][0])] = true
	for t: String in texte:
		var s := Sprache.t(t)
		# Platzhalternamen wie {laser_durch} sind Kennungen; im Spiel steht dort eine Zahl (siehe „funktionen“).
		# Auf Englisch ausgeblendet, damit der Spürhund sie nicht für deutsche Wörter hält.
		if Sprache.wahl != "de":
			s = _platzhalter.sub(s, "{}", true)
		_zeige(s)
	await tour.aufnehmen("tabellen")
	_leeren()

	for h: Array in Werte.HERAUSFORDERUNGEN:
		_zeige(Werte.herausforderung_name(str(h[0])))
		_zeige(Werte.herausforderung_text(str(h[0])))
	for z: Array in Werte.ZIELE:
		_zeige(Werte.ziel_name(str(z[0])))
		_zeige(Werte.ziel_text(str(z[0])))
	for st: Array in Werte.WELLENSTILE:
		_zeige(Werte.wellenstil_name(str(st[0])))
		_zeige(Werte.wellenstil_text(str(st[0])))
	_zeige(Werte.turm4_text())
	_zeige(Werte.elite_text())
	for nr in range(1, 21):
		_zeige(Werte.ansage(nr))
	for stufe in [1, 2]:
		for af: String in Werte.RING_SPELLS:
			for spell: String in Werte.RING_SPELLS[af]:
				for ring: String in Werte.RING_SPELLS[af][spell]:
					_zeige(Werte.ring_spell_text(Werte.ring_spell(af, spell, ring), stufe))
		for af: String in Werte.RING_GRUND:
			for ring: String in Werte.RING_GRUND[af]:
				_zeige(Werte.ring_grund_text(Werte.ring_grund(af, ring), stufe))
		for ring: String in Werte.HOLOTOR["ringe"]:
			_zeige(Werte.holotor_text(ring, stufe))
	for paar: String in Werte.HOLOTOR["paare"]:
		_zeige(Werte.holotor_paar_text(paar))
	var gut := Werte.karten_daten("paulland")
	for kaputt: Dictionary in _kaputte_karten(gut):
		_zeige(Werte.karte_gueltig(kaputt))
	await tour.aufnehmen("funktionen")
	_leeren()

	for k: Dictionary in D.karten_texte():
		_zeige(Sprache.t(str(k["text"])))
	await tour.aufnehmen("karten")


func _sammle(v: Variant, texte: Dictionary) -> void:
	if v is String:
		var s: String = v
		if D.wie_text(s) and not s.to_upper() == s.replace(" ", "_"):
			texte[s] = true
	elif v is Array:
		for x: Variant in v:
			_sammle(x, texte)
	elif v is Dictionary:
		for k: Variant in v:
			if str(k) in OHNE_FELDER:
				continue
			_sammle((v as Dictionary)[k], texte)


func _zeige(t: String) -> void:
	if t.strip_edges() == "":
		return
	var l := Label.new()
	l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	l.text = t
	_box.add_child(l)


func _leeren() -> void:
	for n in _box.get_children():
		n.free()


## Je eine kaputte Abwandlung einer gültigen Karte für jede Meldung von Werte.karte_gueltig().
func _kaputte_karten(gut: Dictionary) -> Array:
	var aus: Array = []
	var k: Dictionary
	k = gut.duplicate(true); k.erase("basis"); aus.append(k)
	k = gut.duplicate(true); k["spalten"] = "x"; aus.append(k)
	k = gut.duplicate(true); k["spalten"] = 99; aus.append(k)
	k = gut.duplicate(true); k["zonenbauten_zeilen"] = [1]; aus.append(k)
	k = gut.duplicate(true); k["ausgaenge"] = {}; aus.append(k)
	k = gut.duplicate(true); k["checkpoints"] = [[1, 1]]; aus.append(k)
	k = gut.duplicate(true); k["fels"] = 3; aus.append(k)
	k = gut.duplicate(true); k["fels"] = [3]; aus.append(k)
	k = gut.duplicate(true); k["checkpoint_bereiche"] = [[1, 1], [1, 1]]; aus.append(k)
	k = gut.duplicate(true); k["regeln"] = 3; aus.append(k)
	k = gut.duplicate(true); k["regeln"] = {"mods": 3}; aus.append(k)
	return aus
