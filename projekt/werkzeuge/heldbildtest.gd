extends SceneTree
## 7.12. (Block B1): Ego-Bilder und Symbole von Sonde 7 und Irrtürmer headless prüfen.
##
##   godot --headless --path . -s werkzeuge/heldbildtest.gd
##   godot --headless --path . -s werkzeuge/heldbildtest.gd -- bilder <Ordner>   (schreibt die Zellen mit Ärmel als PNG)
##
## Prüft: alle Bilder laden, Bildzahl und Zellgröße stimmen, jeder Anker liegt im Bild (und auf einem Bildpunkt bzw.
## dicht daneben), die Ärmel reichen bis an den Rand der vergrößerten Zelle, die Symbole decken jede Aktion der
## Belegung ab (eigene oder Brakks), die 13×12-Glyphen haben das Maß. Brakk: seine Bilder und Symbole unverändert
## (Anker, Arten, Dateien), im Brakk-Mode mit Brakk kein Kit und kein Heldenbild.
## Am Ende „TEST HELDBILD OK“ oder die Fehler.

var fehler: Array[String] = []
var spiel: Node = null
var warte := 12


func pruefe(ok: bool, text: String) -> void:
	print("%s %s" % ["OK  " if ok else "FEHL", text])
	if not ok:
		fehler.append(text)


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	var ordner := ""
	if a.size() >= 2 and a[0] == "bilder":
		ordner = a[1]
	_bilder(ordner)
	_symbole()
	_brakk_dateien()
	# Brakk-Mode mit Brakk starten: kein Kit, kein Heldenbild
	Werte.anfuehrer = "brakk"
	var main_skript: GDScript = load("res://scripts/main.gd")
	main_skript.set("naechster_start", "brakk")
	spiel = load("res://main.tscn").instantiate()
	root.add_child(spiel)
	spiel.protokoll_an = false


func _process(_d: float) -> bool:
	if warte > 0:
		warte -= 1
		return false
	var ego: EgoModus = spiel.ego
	if ego == null:
		pruefe(false, "Brakk-Mode startet nicht")
	else:
		pruefe(ego.kit == null, "Brakk: kein Kit")
		pruefe(ego.waffen is BrakkWaffenbild and ego.waffen.da(), "Brakk: eigene Pistolenbilder")
	# Lexikon: Karten von Sonde 7 bauen (MP/Laser, Schild, kein Doppel-Lasergewehr) und Symbole zuordnen
	var lex := Lexikon.new()
	var karten: Array = lex._sonde_karten() + lex._irrtuermer_karten()
	var namen: Array = karten.map(func(k: Dictionary) -> String: return str(k.get("name", "")))
	pruefe(namen.has("Maschinenpistole") and namen.has("Schild") and not namen.has("Doppel-Lasergewehr"), "Lexikon: Sonde-Karten %s" % str(namen))
	pruefe(namen.has("Cockpit") and not namen.has("Aufsatz"), "Lexikon: Cockpit-Karte statt Aufsatz (B3)")
	var mit := 0
	var ohne: Array = []
	for k: Dictionary in karten:
		var sb: Dictionary = k.get("bild", {})
		if sb.has("held_symbol"):   # nur Fähigkeitskarten (PliPlop und Verbund sind Erklärkarten)
			if HeldSymbole.hat(str(sb["held_symbol"])):
				mit += 1
			else:
				ohne.append(sb["held_symbol"])
	pruefe(ohne.is_empty() and mit >= 14, "Lexikon: %d Fähigkeitskarten mit Heldensymbol, ohne: %s" % [mit, str(ohne)])
	lex.free()
	print("TEST HELDBILD OK" if fehler.is_empty() else "TEST HELDBILD FEHLER: %s" % ", ".join(fehler))
	quit(0 if fehler.is_empty() else 1)
	return true


func _bilder(ordner: String) -> void:
	_cockpit_bilder()
	# 7.12. (B2): Sondengewehr und Luftschlag haben Bilder (statt Platzhaltern aus Code)
	for name: String in ["mp", "schrot", "sondengewehr", "luftschlag"]:
		pruefe(HeldWaffenbild.BILDER.has(name) and HeldWaffenbild.da(name), "Sonde 7: Bild für %s" % name)
	for name: String in HeldWaffenbild.BILDER:
		var d: Dictionary = HeldWaffenbild.BILDER[name]
		var c := int(d["zelle"])
		var n := int(d["n"])
		pruefe(ResourceLoader.exists(d["pfad"]), "%s: Datei %s" % [name, d["pfad"]])
		var tex: Texture2D = load(d["pfad"])
		pruefe(tex != null and tex.get_width() == c * n and tex.get_height() == c, "%s: %d Bilder zu %d×%d (%s)" % [name, n, c, c, str(tex.get_size()) if tex != null else "–"])
		var liste := HeldWaffenbild.bilder(name)
		pruefe(liste.size() == n, "%s: %d Zellen gebaut" % [name, liste.size()])
		if liste.is_empty():
			continue
		var img := tex.get_image()
		if img.is_compressed():
			img.decompress()
		for was: String in (d["anker"] as Dictionary):
			var p: Vector2 = d["anker"][was]
			var drin := p.x >= 0 and p.y >= 0 and p.x < c and p.y < c
			var nah := false
			for dy in range(-4, 5):
				for dx in range(-4, 5):
					var q := Vector2i(p) + Vector2i(dx, dy)
					if q.x >= 0 and q.y >= 0 and q.x < c and q.y < c and img.get_pixel(q.x, q.y).a > 0.0:
						nah = true
			if was == "holo":
				nah = true   # 8.12.: der Holo-Ring steht frei über der Hand
			pruefe(drin and nah, "%s: Anker %s %s im Bild, an der Figur" % [name, was, str(p)])
		# Ärmel: unten in der vergrößerten Zelle Bildpunkte (sonst wäre nichts verlängert)
		var z0 := (liste[0] as ImageTexture).get_image()
		var unten := 0
		for x in z0.get_width():
			if z0.get_pixel(x, z0.get_height() - 1).a > 0.0:
				unten += 1
		pruefe(unten > 8, "%s: Ärmel reichen bis an den Rand (%d Punkte in der letzten Zeile)" % [name, unten])
		if ordner != "":
			DirAccess.make_dir_recursive_absolute(ordner)
			for i in liste.size():
				(liste[i] as ImageTexture).get_image().save_png("%s/%s_%d.png" % [ordner, name, i])


func _symbole() -> void:
	var t := HeldSymbole.textur()
	pruefe(t != null and t.get_width() == HeldSymbole.ZELLE * HeldSymbole.ARTEN.size() and t.get_height() == HeldSymbole.ZELLE, "Symbole: %d Felder zu 32×32" % HeldSymbole.ARTEN.size())
	for af: String in ["sonde7", "irrtuermer"]:
		var tasten: Dictionary = Werte.ANFUEHRER_EGO[af]["tasten"]
		for k: String in tasten:
			var was := str(tasten[k])
			pruefe(HeldSymbole.hat(was), "%s: Symbol für %s (%s)" % [af, was, k])
			pruefe(HeldSymbole.hat_glyphe(was), "%s: 13×12-Glyphe für %s" % [af, was])
	for was: String in HeldSymbole.GLYPHEN:
		var b: Array = HeldSymbole.GLYPHEN[was]
		var ok := b.size() == 12
		for z: String in b:
			ok = ok and z.length() == 13
		pruefe(ok, "Glyphe %s ist 13×12" % was)


## Brakks Bilder, Anker und Symbole wie vor B1.
func _brakk_dateien() -> void:
	pruefe(BrakkWaffenbild.ANKER["rechts"]["muendung"] == Vector2(44, 44) and BrakkWaffenbild.ANKER["links"]["muendung"] == Vector2(16, 14), "Brakk: Pistolen-Anker unverändert")
	pruefe(BrakkSymbole.ARTEN == ["tumble", "anker", "lanze", "ulti", "saeule", "zeitlupe", "treppe", "ringfeld", "sprung"], "Brakk: Symbol-Arten unverändert")
	pruefe(BrakkSymbole.textur() != null and BrakkSymbole.textur().get_width() == 320, "Brakk: symbole_eckig.png unverändert (320×32)")
	pruefe(Werte.ANFUEHRER_EGO["brakk"]["tasten"]["E"] == "treppe" and Werte.ANFUEHRER_EGO["brakk"]["tasten"]["links"] == "pistolen", "Brakk: Belegung unverändert")


## 7.12. (B3): Cockpit-Rahmen 344×192 mit durchsichtigem Fenster, vier Türme 128×128; die Mündung liegt auf dem Turm.
func _cockpit_bilder() -> void:
	var rahmen: Texture2D = load(EgoCockpit.ORDNER + "cockpit_rahmen.png") if ResourceLoader.exists(EgoCockpit.ORDNER + "cockpit_rahmen.png") else null
	pruefe(rahmen != null and Vector2(rahmen.get_size()) == EgoCockpit.RAHMEN_GROESSE, "Cockpit: Rahmen %s" % (str(rahmen.get_size()) if rahmen != null else "fehlt"))
	if rahmen != null:
		var img := rahmen.get_image()
		var mitte := EgoCockpit.FENSTER.get_center()
		pruefe(img.get_pixelv(Vector2i(mitte)).a < 0.1, "Cockpit: Fenster in der Mitte durchsichtig")
		pruefe(img.get_pixelv(Vector2i(EgoCockpit.RADAR)).a > 0.9 and img.get_pixel(172, EgoCockpit.PULT_OBEN + 4).a > 0.9, "Cockpit: Pult und Radar deckend")
	for a: String in EgoCockpit.ARTEN:
		var pfad := EgoCockpit.ORDNER + "turm_%s.png" % a
		var t: Texture2D = load(pfad) if ResourceLoader.exists(pfad) else null
		pruefe(t != null and t.get_size() == Vector2(128, 128), "Cockpit: Turm %s %s" % [a, str(t.get_size()) if t != null else "fehlt"])
		if t != null:
			var img := t.get_image()
			var punkte: Array = [EgoCockpit.MUENDUNG[a]]
			if EgoCockpit.LAEUFE.has(a):   # Doppellauf: beide Läufe statt der Lücke dazwischen
				var l: Vector2 = EgoCockpit.LAEUFE[a]
				punkte = [punkte[0] + Vector2(-l.x, l.y), punkte[0] + l]
			for m: Vector2 in punkte:
				var nah := false
				for dy in range(-3, 4):
					for dx in range(-3, 4):
						var q := Vector2i(m) + Vector2i(dx, dy)
						if q.x >= 0 and q.y >= 0 and q.x < 128 and q.y < 128 and img.get_pixelv(q).a > 0.5:
							nah = true
				pruefe(nah, "Cockpit: Mündung %s %s liegt auf dem Turm" % [a, str(m)])
	for a: String in EgoCockpit.ARTEN:
		var au: Array = EgoCockpit.AUSSEN[a]
		pruefe(ResourceLoader.exists(Werte.NEU + str(au[0])), "Cockpit: Außenbild %s (%s)" % [a, str(au[0])])
