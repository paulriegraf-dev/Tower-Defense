extends SceneTree
## Sprachtest (Fahrplan Abschnitt 6.3), headless, ohne Spielstart:
##   godot --headless --path . -s werkzeuge/sprache/sprachtest.gd
## Prüft: Umschalten de → en → de, Kontext, Mehrzahl, Sprache.komma, gespeicherte Wahl, TD_SPRACHE, Verhalten bei
## SPRACHWAHL_FREI = false ohne Debug (Eintrag im Startmenü wie vorher), Fehlt-Protokoll. Endet mit Fehlercode 1 bei
## einem Fehler. Schreibt user://einstellungen.cfg um und stellt sie am Ende wieder her (eigenen APPDATA-Ordner nutzen).

var _fehler := 0
var _gut := 0


func _initialize() -> void:
	_starte.call_deferred()


func _starte() -> void:
	var code: Variant = await _alles()
	quit(code if code is int else 1)   # Laufzeitfehler im Test zählen als Fehler


func _pruefe(ok: bool, was: String) -> void:
	if ok:
		_gut += 1
		print("  ok      " + was)
	else:
		_fehler += 1
		print("  FEHLER  " + was)


func _gleich(ist: Variant, soll: Variant, was: String) -> void:
	_pruefe(ist == soll, "%s: %s%s" % [was, str(ist), "" if ist == soll else " (erwartet: %s)" % str(soll)])


func _alles() -> int:
	var cfg_alt := FileAccess.get_file_as_string(Werte.EINSTELLUNGEN) if FileAccess.file_exists(Werte.EINSTELLUNGEN) else ""
	var td_alt := OS.get_environment("TD_SPRACHE")
	OS.unset_environment("TD_SPRACHE")
	var knoten := Node.new()
	root.add_child(knoten)

	print("Umschalten")
	Sprache.setze("de")
	_gleich(Sprache.wahl, "de", "Wahl")
	_gleich(TranslationServer.get_locale(), "de", "Locale bei Deutsch")
	_pruefe(TranslationServer.get_translation_object("de") == null and TranslationServer.get_translation_object("en") == null,
		"bei Deutsch keine Übersetzung im TranslationServer (Rückfall-Falle, paul_tafel.gd)")
	_gleich(knoten.tr("Zurück"), "Zurück", "tr() auf Deutsch")
	_gleich(Sprache.t("Zurück"), "Zurück", "Sprache.t() auf Deutsch")
	Sprache.setze("en")
	_gleich(TranslationServer.get_locale(), "en", "Locale bei Englisch")
	_pruefe(TranslationServer.get_translation_object("en") != null, "bei Englisch ist eine Übersetzung da")
	_gleich(knoten.tr("Zurück"), "Back", "tr() auf Englisch")
	_gleich(Sprache.t("Zurück"), "Back", "Sprache.t() auf Englisch")
	_gleich(Sprache.t("Text ohne Übersetzung"), "Text ohne Übersetzung", "unbekannter Text bleibt")
	var knopf := Button.new()
	knopf.text = "Zurück"
	root.add_child(knopf)
	await process_frame
	_gleich(knopf.text, "Zurück", "Knopf behält seinen Schlüssel")
	_pruefe(knopf.get_minimum_size().x < _knopf_breite("Zurück"), "Knopf zeigt die Übersetzung (schmaler als „Zurück“)")
	knopf.queue_free()
	TranslationServer.set_locale("xx")
	Sprache.setze("en")
	_gleich(TranslationServer.get_locale(), "xx", "zweites setze(\"en\") tut nichts")
	TranslationServer.set_locale("en")
	Sprache.setze("de")
	_pruefe(TranslationServer.get_translation_object("en") == null, "zurück auf Deutsch: Übersetzungen wieder entfernt")
	_gleich(knoten.tr("Zurück"), "Zurück", "tr() wieder Deutsch")
	Sprache.setze("fr")
	_gleich(Sprache.wahl, "de", "unbekannte Sprache wird Deutsch")

	print("Kontext")
	Sprache.setze("en")
	_gleich(Sprache.t("Leben"), "HP", "„Leben“ ohne Kontext")
	_gleich(Sprache.t("Leben", "spieler"), "Lives", "„Leben“ mit Kontext spieler")
	_gleich(knoten.tr("Leben", "spieler"), "Lives", "tr() mit Kontext")

	print("Mehrzahl")
	var probe := load("res://werkzeuge/sprache/testdaten/mehrzahl.po") as Translation
	_pruefe(probe != null, "Probe-PO lädt")
	if probe != null:
		TranslationServer.add_translation(probe)
		_gleich(Sprache.tn("%d Probetruppe", "%d Probetruppen", 1) % 1, "1 test troop", "Einzahl")
		_gleich(Sprache.tn("%d Probetruppe", "%d Probetruppen", 3) % 3, "3 test troops", "Mehrzahl")
		_gleich(knoten.tr_n("%d Probetruppe", "%d Probetruppen", 3) % 3, "3 test troops", "tr_n()")
		_gleich(Sprache.tn("%d Probetruppe", "%d Probetruppen", 2, "probe") % 2, "2 test soldiers", "Mehrzahl mit Kontext")
		TranslationServer.remove_translation(probe)
	Sprache.setze("de")
	_gleich(Sprache.tn("%d Probetruppe", "%d Probetruppen", 1) % 1, "1 Probetruppe", "Einzahl auf Deutsch")
	_gleich(Sprache.tn("%d Probetruppe", "%d Probetruppen", 4) % 4, "4 Probetruppen", "Mehrzahl auf Deutsch")

	print("Dezimalkomma")
	_gleich(Sprache.komma("%.1f s" % 1.5), "1,5 s", "Deutsch")
	Sprache.setze("en")
	_gleich(Sprache.komma("%.1f s" % 1.5), "1.5 s", "Englisch")
	Sprache.setze("de")

	print("Gespeicherte Wahl")
	Sprache.debug = true
	_schreibe_cfg({"wahl": "en"})
	Werte.lade_einstellungen()
	_gleich(Sprache.wahl, "en", "gespeichert en → en")
	Sprache.setze("de")
	Werte.speichere_einstellungen()
	_gleich(_lies_cfg(), "de", "nach dem Umschalten gespeichert")
	Werte.lade_einstellungen()
	_gleich(Sprache.wahl, "de", "gespeichert de → de")
	_schreibe_cfg({})
	_pruefe(Sprache.skriptlauf, "Skriptlauf (-s) erkannt")
	_gleich(Sprache.beim_laden("", "en"), "de", "erster Start im Skriptlauf, System Englisch → Deutsch")
	_gleich(Sprache.beim_laden("en", "en"), "en", "Skriptlauf mit gespeichertem en bleibt en")
	Werte.lade_einstellungen()
	_gleich(Sprache.wahl, "de", "Skriptlauf ohne gespeicherte Wahl lädt Deutsch")
	Sprache.skriptlauf = false   # Spielstart ohne Skript: Systemsprache
	_gleich(Sprache.beim_laden("", "de"), "de", "erster Start, System Deutsch")
	_gleich(Sprache.beim_laden("", "fr"), "en", "erster Start, System Französisch")
	_gleich(Sprache.beim_laden("", "en"), "en", "erster Start, System Englisch")
	Sprache.skriptlauf = true

	print("TD_SPRACHE")
	_schreibe_cfg({"wahl": "de"})
	OS.set_environment("TD_SPRACHE", "en")
	Werte.lade_einstellungen()
	_gleich(Sprache.wahl, "en", "TD_SPRACHE=en schlägt gespeichertes de")
	OS.set_environment("TD_SPRACHE", "de")
	Werte.lade_einstellungen()
	_gleich(Sprache.wahl, "de", "TD_SPRACHE=de")
	OS.unset_environment("TD_SPRACHE")

	print("Startmenü, Wahl sichtbar (Debug)")
	_schreibe_cfg({"wahl": "de"})
	var m := Startmenue.new()
	m._seite = "einstellungen"
	m._baue()
	var e := _eintrag(m)
	_gleich(str(e[0]), "Sprache: Deutsch", "Eintrag")
	_gleich(str(e[2]), "Deutsch / English", "Unterzeile")
	m._sprache()
	_gleich(Sprache.wahl, "en", "Klick schaltet auf Englisch")
	_gleich(_lies_cfg(), "en", "und speichert")
	e = _eintrag(m)
	_gleich(str(e[0]), "Language: English", "Eintrag nach dem Umschalten (Menü neu aufgebaut)")
	m._sprache()
	_gleich(Sprache.wahl, "de", "zweiter Klick: Deutsch")
	_gleich(str(_eintrag(m)[0]), "Sprache: Deutsch", "Eintrag wieder deutsch")

	print("SPRACHWAHL_FREI = false, ohne Debug (Web-Version)")
	_gleich(Werte.SPRACHWAHL_FREI, false, "Werte.SPRACHWAHL_FREI")
	Sprache.debug = false
	_pruefe(not Sprache.sichtbar(), "Sprachwahl unsichtbar")
	_gleich(Sprache.beim_laden("en", "en"), "de", "gespeichertes en gilt nicht")
	_gleich(Sprache.beim_laden("", "en"), "de", "englisches System startet deutsch")
	_schreibe_cfg({"wahl": "en"})
	Werte.lade_einstellungen()
	_gleich(Sprache.wahl, "de", "lade_einstellungen mit gespeichertem en")
	_schreibe_cfg({})
	Werte.speichere_einstellungen()
	_gleich(_lies_cfg(), "", "speichert keine Sprache (die erste Wahl nach der Freigabe bleibt frei)")
	m._baue()
	e = _eintrag(m)
	_gleich(str(e[0]), "Sprache: Deutsch", "Eintrag wie vorher")
	_gleich(str(e[2]), "Weitere Sprachen folgen.", "Unterzeile wie vorher")
	m._sprache()
	_gleich(Sprache.wahl, "de", "Klick schaltet nicht um")
	_gleich(m._meldung, "Weitere Sprachen folgen.", "Klick zeigt den Hinweis wie vorher")
	m.free()
	Sprache.debug = OS.is_debug_build()

	print("Fehlt-Protokoll")
	Sprache.setze("en")
	Sprache.fehlt_mitschreiben()
	Sprache.t("Zurück")
	Sprache.t("Leben", "spieler")
	Sprache.t("Fehlt-Probe eins")
	knoten.tr("Fehlt-Probe zwei", "probe")
	Sprache.tn("%d Fehlt-Probe", "%d Fehlt-Proben", 2)
	var fehlt := Sprache.fehlt()
	_pruefe(fehlt.has("Fehlt-Probe eins"), "unbekannter Text (Sprache.t) mitgeschrieben")
	_pruefe(fehlt.has("probe|Fehlt-Probe zwei"), "unbekannter Text mit Kontext (tr) mitgeschrieben")
	_pruefe(fehlt.has("%d Fehlt-Probe"), "unbekannte Mehrzahl mitgeschrieben")
	_pruefe(not fehlt.has("Zurück") and not fehlt.has("spieler|Leben"), "übersetzte Texte nicht mitgeschrieben")
	_gleich(Sprache.t("Zurück"), "Back", "Übersetzung läuft mit Fehlt-Protokoll weiter")
	Sprache.setze("de")
	Sprache.t("Fehlt-Probe deutsch")
	_pruefe(not Sprache.fehlt().has("Fehlt-Probe deutsch"), "auf Deutsch wird nichts mitgeschrieben")
	_pruefe(TranslationServer.get_translation_object("en") == null, "auf Deutsch auch das Fehlt-Protokoll entfernt")

	# aufräumen
	knoten.queue_free()
	if cfg_alt != "":
		var f := FileAccess.open(Werte.EINSTELLUNGEN, FileAccess.WRITE)
		f.store_string(cfg_alt)
		f.close()
	else:
		DirAccess.remove_absolute(Werte.EINSTELLUNGEN)
	if td_alt != "":
		OS.set_environment("TD_SPRACHE", td_alt)
	print("")
	print("ERGEBNIS: %d ok, %d Fehler – %s" % [_gut, _fehler, "GRÜN" if _fehler == 0 else "ROT"])
	return 0 if _fehler == 0 else 1


func _knopf_breite(text: String) -> float:
	var b := Button.new()
	b.text = text
	b.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	root.add_child(b)
	var w := b.get_minimum_size().x
	b.free()
	return w


func _eintrag(m: Startmenue) -> Array:
	for e: Array in m._eintraege:
		if e[1] is Callable and (e[1] as Callable).get_method() == "_sprache":
			return e
	return ["", null, ""]


func _schreibe_cfg(sprache: Dictionary) -> void:
	var c := ConfigFile.new()
	c.load(Werte.EINSTELLUNGEN)
	if c.has_section_key("sprache", "wahl"):
		c.erase_section_key("sprache", "wahl")
	if sprache.has("wahl"):
		c.set_value("sprache", "wahl", sprache["wahl"])
	c.save(Werte.EINSTELLUNGEN)


func _lies_cfg() -> String:
	var c := ConfigFile.new()
	c.load(Werte.EINSTELLUNGEN)
	return str(c.get_value("sprache", "wahl", ""))
