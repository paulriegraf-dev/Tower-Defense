extends SceneTree
## 02.12. (Paul): Die Batterie belegt zwei Felder, mit der Pilotenfabrik drei.
##   godot --headless --path . --fixed-fps 60 -s werkzeuge/batterietest.gd
## Prüft: Lage in allen vier Richtungen, Bauverbot, wenn eins der Felder belegt ist, Abriss und Erstattung über jedes Feld,
## Zerstörung und Ausfall über das zweite Feld, Speichern und Laden, Phantom-Protokoll (neu mit drei, alt mit zwei Feldern)
## und dass die Piloten einsteigen und die Batterie schießt.

const LAGE := {"rechts": [Vector2i(1, 0), Vector2i(-1, 0)], "links": [Vector2i(-1, 0), Vector2i(1, 0)],
	"unten": [Vector2i(0, 1), Vector2i(-1, 0)], "oben": [Vector2i(0, -1), Vector2i(-1, 0)]}

var bot: BotApi
var s: Node
var k: Karte
var fehler := 0
var schritt := 0
var bilder := 0
var z := Vector2i(14, 8)
var geschossen := false


func _initialize() -> void:
	OS.set_environment("TD_MODELL", "")
	OS.set_environment("TD_GRAFIK", "neu")
	OS.set_environment("TD_KARTE_NAME", "paulland")
	Labor.sperren()
	(load("res://scripts/main.gd") as GDScript).set("naechster_start", "sandbox")
	Werte.setze_anfuehrer("brakk")
	Zufall.gewuenscht = 4242
	s = load("res://main.tscn").instantiate()
	root.add_child(s)
	bot = BotApi.new(s)


func _pruefe(ok: bool, text: String) -> void:
	print(("OK   " if ok else "FEHL ") + text)
	if not ok:
		fehler += 1


func _leer() -> bool:
	return k.feld.is_empty() and k.paar.is_empty() and k.batterie_teil.is_empty() and k.teil_von.is_empty() and s.fabriken.is_empty()


func _regeln() -> void:
	for r: String in LAGE:
		var p: Vector2i = z + LAGE[r][0]
		var t: Vector2i = z + LAGE[r][1]
		var a := bot.baue(z, "batterie", r)
		_pruefe(a["ok"] and k.feld.size() == 3 and k.inhalt(z) == Karte.BATTERIE and k.inhalt(p) == Karte.FABRIK and k.inhalt(t) == Karte.BATTERIE_TEIL,
			"%s: Batterie %s, zweites Feld %s, Fabrik %s" % [r, z, t, p])
		_pruefe(not k.ist_begehbar(t) and k.haupt(t) == z and k.haupt(p) == p, "%s: zweites Feld sperrt und zeigt auf das Hauptfeld" % r)
		_pruefe(s.erstattung(z) == s.erstattung(t) and s.erstattung(z) == s.erstattung(p), "%s: gleiche Erstattung über jedes Feld (%d)" % [r, s.erstattung(t)])
		for wo: Vector2i in [z, t, p]:
			if k.feld.is_empty():
				bot.baue(z, "batterie", r)
			s.reisse_ab(wo)
			_pruefe(_leer(), "%s: Abriss über %s räumt alles" % [r, wo])
		for wo: Vector2i in [p, t]:
			bot.baue(wo, "wall")
			_pruefe(not bot.baue(z, "batterie", r)["ok"] and k.feld.size() == 1, "%s: belegtes Feld %s verhindert den Bau" % [r, wo])
			s.reisse_ab(wo)
	bot.baue(z, "batterie", "rechts")
	var teil: Vector2i = k.batterie_teil[z]
	k.beschiesse(teil, 100000.0)
	_pruefe(k.ausgefallen.has(z) and k.ausgefallen.has(k.paar[z]) and not k.ausgefallen.has(teil), "Beschuss auf das zweite Feld: Batterie und Fabrik fallen aus")
	s.repariere(z, true)
	_pruefe(k.ausgefallen.is_empty(), "Reparatur hebt den Ausfall auf")
	var von := k.mitte(teil) + Vector2(-3.0 * Werte.ZELLE, 0)
	_pruefe(k.gebaeude_in_reichweite(von, 4.0 * Werte.ZELLE) == z, "Von der Seite des zweiten Felds ist die Batterie ein Ziel")
	# Speichern und Laden (Zwischenstand und Phantome nutzen dasselbe Format)
	var stand: Dictionary = Phantom._stand(s._zellen_jetzt(), {})
	stand = JSON.parse_string(JSON.stringify(stand))
	s._setze_stand(stand)
	_pruefe(k.feld.size() == 3 and k.batterie_teil.get(z) == teil and k.paar.has(z), "Speichern und Laden: drei Felder")
	k.schade(teil, 100000.0)
	_pruefe(_leer(), "Zerstörung über das zweite Feld räumt alles")
	# Protokoll eines Phantoms: neu mit drei, alt mit zwei Feldern
	for neu: bool in [true, false]:
		var zellen := {}
		var a := {"a": "bau", "typ": "batterie", "x": z.x, "y": z.y, "px": z.x + 1, "py": z.y}
		if neu:
			a["tx"] = teil.x
			a["ty"] = teil.y
		Phantom._wende_an(zellen, {}, a)
		s._setze_stand(Phantom._stand(zellen, {}))
		_pruefe(k.feld.size() == (3 if neu else 2) and k.inhalt(z) == Karte.BATTERIE, "Phantom-Protokoll %s: %d Felder" % ["neu" if neu else "alt", k.feld.size()])
		Phantom._wende_an(zellen, {}, {"a": "abriss", "x": z.x + 1, "y": z.y})
		_pruefe(zellen.is_empty(), "Phantom-Protokoll %s: Abriss räumt" % ("neu" if neu else "alt"))
		s.reisse_ab(z)
		_pruefe(_leer(), "Abriss im alten und neuen Stand räumt alles")


func _process(_d: float) -> bool:
	bilder += 1
	match schritt:
		0:
			if bilder < 10 or not bot.bereit():
				return false
			k = s.karte
			s.sandbox_springe(8)
			_regeln()
			bot.baue(z, "batterie", "rechts")
			_pruefe(bot.welle_starten()["ok"], "Welle gestartet")
			bilder = 0
			schritt = 1
		1:
			geschossen = geschossen or k.batterie_schuss.has(z)
			if geschossen or bilder > 60 * 120:
				_pruefe(k.besatzung_drin(z) == int(Werte.BATTERIE["plaetze"]), "Alle Piloten sitzen in der Batterie (%d)" % k.besatzung_drin(z))
				_pruefe(geschossen, "Die Batterie schießt (nach %.0f s)" % (bilder / 60.0))
				print("TEST BATTERIE %s (%d Fehler)" % ["OK" if fehler == 0 else "FEHLGESCHLAGEN", fehler])
				quit(0 if fehler == 0 else 1)
				return true
	return false
