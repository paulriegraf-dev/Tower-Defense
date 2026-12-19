extends SceneTree
## 2.12. (UI Block K): Bilder und Texte der Übersicht [I], der Formationen [H] und der Anführerwahl.
##   set TD_OFFLINE=1
##   godot --path . --windowed --resolution 1920x1080 --position 1920,0 -s werkzeuge/uebersichtbild.gd -- <Ausgabeordner> [karte=<name>] [boden=1] [frei=0] [klein=1]
## Ohne karte: Startmenü – alle Reiter der Übersicht, Anführerwahl (Normal- und Brakk-Modus), dazu texte.json mit allen
## Einträgen. Mit karte: Sandbox auf dieser Karte – Reiter Regeln und alle Formationen;
## boden=1 legt dafür ein Sumpffeld an (keine mitgelieferte Karte hat Gelände) – nur dann gibt es die Karte „Gelände“.
## klein=1: Fenster 1280×720. frei=0: ohne den Code „allesfrei“ (gesperrte Anführer). Läuft im eigenen APPDATA, ändert das Profil dort.

var aus := "user://"
var karte := ""
var klein := false
var boden := false
var frei := true
var synergie := false             # 9.12.: nur die Karten „Ringsynergien“ und MP/Prellbolzen der Helden
var nur: PackedStringArray = []
var s: Node
var auftraege: Array = []      # [Name, Callable]
var i := 0
var warte := 90


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("karte="):
			karte = a.get_slice("=", 1)
		elif a == "klein=1":
			klein = true
		elif a == "boden=1":
			boden = true
		elif a == "frei=0":
			frei = false
		elif a.begins_with("karten="):   # nur diese Einträge: karten=2:Truppenturm,4:Anführer Irrtürmer
			nur = a.get_slice("=", 1).split(",")
		elif a == "synergie=1":
			synergie = true
		else:
			aus = a
	DirAccess.make_dir_recursive_absolute(aus)
	OS.set_environment("TD_GRAFIK", "hd")
	Werte.vollbild = false
	var cfg := ConfigFile.new()
	cfg.load(Werte.EINSTELLUNGEN)
	cfg.set_value("grafik", "vollbild", false)
	cfg.set_value("ton", "musik_prozent", 0)
	cfg.set_value("ton", "effekte_prozent", 0)
	cfg.save(Werte.EINSTELLUNGEN)
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)   # das Projekt startet im Vollbild
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, true)
	Engine.max_fps = 30
	if frei and not Profil.hat_code("allesfrei"):
		Profil.loese_code("allesfrei")
	if karte != "":
		(load("res://scripts/main.gd") as GDScript).set("naechster_start", "sandbox")
		OS.set_environment("TD_KARTE_NAME", karte)
	s = load("res://main.tscn").instantiate()
	root.add_child(s)
	current_scene = s
	if not nur.is_empty():
		_plan_nur()
	elif synergie:
		_plan_synergie()
	elif karte == "":
		_plan_menue()
	else:
		_plan_karte()


## 9.12. (Ringsynergien): Karten der Helden – Ringsynergien, dazu MP (Sonde 7) und Prellbolzen (Irrtürmer).
func _plan_synergie() -> void:
	auftraege.append(["", func() -> void:
		s._lexikon.visible = true
		_texte()])
	for r: int in [5, 6, 7]:
		for name: String in ["Ringsynergien", "Maschinenpistole", "Prellbolzen", "Düsen"]:
			_lexikon_bild_name(r, name, "synergie_%d_%s" % [r, name.to_lower()])


## Reiter:Name[:Knoten] je ein Bild; „auf“ als Knoten öffnet alle Abschnitte.
func _plan_nur() -> void:
	auftraege.append(["", func() -> void: s._lexikon.visible = true])
	for n: String in nur:
		var t := n.split(":")
		_lexikon_bild_name(int(t[0]), t[1], "" if t.size() > 2 else "nur_%s" % t[1].to_lower().replace(" ", "_"))
		if t.size() > 2:
			auftraege.append(["nur_%s_%s" % [t[1].to_lower().replace(" ", "_"), t[2]], func() -> void:
				var lx: Lexikon = s._lexikon
				var e: Dictionary = lx._daten[lx._reiter][lx._wahl[lx._reiter]]
				if t[2] == "auf":
					for i in (e["abschnitte"] as Array).size():
						var offen: Dictionary = lx._auf.get_or_add("%s/0" % Lexikon._kennung(e), {})
						offen[i] = true
				else:
					lx._knoten[Lexikon._kennung(e)] = int(t[2])])


func _plan_menue() -> void:
	auftraege.append(["", func() -> void:
		s._lexikon.visible = true
		_texte()])

	for r in Lexikon.REITER.size():
		_lexikon_bild(r, 0, -1, "uebersicht_%d_%s" % [r, str(Lexikon.REITER[r]).to_lower().replace(" ", "")])
	_lexikon_bild(1, 0, 2, "uebersicht_1_truppen_stufe2")
	_lexikon_bild(1, 0, 6, "uebersicht_1_truppen_stufe3")
	_lexikon_bild(1, 3, 1, "uebersicht_1_kommandant_brakk")
	_lexikon_bild(2, 4, 0, "uebersicht_2_geschuetzturm")
	_lexikon_bild_name(2, "Batterie", "uebersicht_2_batterie")   # 10.12.: Batterie-Pfade
	for kn in [1, 5, 7]:
		auftraege.append(["uebersicht_2_batterie_pfad%d" % kn, func() -> void:
			s._lexikon._knoten["Batterie"] = kn])
	_lexikon_bild_name(2, str(Werte.TURMARTEN["pliplop"]["name"]), "uebersicht_2_pliplop")
	for kn in [1, 5, 9]:
		auftraege.append(["uebersicht_2_pliplop_pfad%d" % kn, func() -> void:
			s._lexikon._knoten[str(Werte.TURMARTEN["pliplop"]["name"])] = kn])
	_lexikon_bild_name(2, "MG-Stellung", "uebersicht_2_mg")
	for kn in [2, 4, 6]:
		auftraege.append(["uebersicht_2_mg_%d" % kn, func() -> void:
			var lx: Lexikon = s._lexikon
			var klick := InputEventMouseButton.new()
			klick.button_index = MOUSE_BUTTON_LEFT
			klick.pressed = true
			klick.position = (lx._baum(lx._daten[2][lx._wahl[2]])["rechtecke"][kn] as Rect2).get_center()
			lx._gui_input(klick)])
	_lexikon_bild(3, 1, -1, "uebersicht_3_verhalten")
	_lexikon_bild(5, 1, -1, "uebersicht_5_brakk_zweite")
	auftraege.append(["", func() -> void:
		s._lexikon.visible = false
		s._menue._titel = false
		s._menue._zeige_anfuehrer("spielen", func() -> void: pass)])
	auftraege.append(["anfuehrer_normal", func() -> void: pass])
	auftraege.append(["", func() -> void: s._menue._zeige_anfuehrer("brakk", func() -> void: pass, true)])
	auftraege.append(["anfuehrer_brakk", func() -> void: pass])


func _plan_karte() -> void:
	auftraege.append(["", func() -> void:
		if boden:
			s.karte.boden[Vector2i(12, 6)] = "sumpf"
		s._lexikon.visible = true
		print("GELÄNDE ", (s._lexikon._daten[3] as Array).any(func(e: Dictionary) -> bool: return str(e["name"]) == "Gelände"))])
	_lexikon_bild(3, 99, -1, "regeln_%s%s" % [karte, "_mit_gelaende" if boden else ""])
	auftraege.append(["", func() -> void:
		s._lexikon.visible = false
		s._nachschlag.umschalten()])
	for n in Nachschlag.TEXTE.size():
		auftraege.append(["formation_%d" % (n + 1), func() -> void:
			s._nachschlag._wahl = n
			s._nachschlag._zeige_vorschau()])


func _lexikon_bild(r: int, wahl: int, knoten: int, name: String) -> void:
	auftraege.append([name, func() -> void:
		var lx: Lexikon = s._lexikon
		lx._modus = 1 if r >= 5 else 0
		lx._reiter = r
		lx._wahl[r] = mini(wahl, (lx._daten[r] as Array).size() - 1)
		lx._scroll = 0.0
		if knoten >= 0:
			lx._knoten[lx._daten[r][lx._wahl[r]]["name"]] = knoten])


func _lexikon_bild_name(r: int, name: String, bild: String) -> void:
	auftraege.append([bild, func() -> void:
		var lx: Lexikon = s._lexikon
		lx._modus = 1 if r >= 5 else 0
		lx._reiter = r
		var liste: Array = lx._daten[r]
		for k in liste.size():
			if str(liste[k]["name"]) == name:
				lx._wahl[r] = k
		lx._scroll = 0.0])


## Alle Texte der Übersicht als Liste (Reiter, Eintrag, Stufe, Abschnitt, Zeile).
func _texte() -> void:
	var zeilen: Array = []
	var lx: Lexikon = s._lexikon

	for r in lx._daten.size():
		for e: Dictionary in lx._daten[r]:
			var bloecke: Array = []
			if e.has("pfad"):
				for k: Dictionary in e["pfad"]:
					bloecke.append([str(k["kurz"]), k["abschnitte"]])
			else:
				bloecke.append(["", e["abschnitte"]])
			zeilen.append([Lexikon.REITER[r], e["name"], "", "(unter)", [str(e["unter"])]])
			for b: Array in bloecke:
				for a: Array in b[1]:
					zeilen.append([Lexikon.REITER[r], e["name"], b[0], str(a[0]), a[2]])
	var f := FileAccess.open(aus.path_join("texte.json"), FileAccess.WRITE)
	f.store_string(JSON.stringify(zeilen, "\t"))
	f.close()
	print("TEXTE ", zeilen.size())


func _process(_d: float) -> bool:
	if karte != "" and s._hud != null and paused and not s._lexikon.visible:
		s._hud.pause_aus()
		paused = false
	if warte > 0:
		warte -= 1
		if klein and warte == 80:   # erst nach dem Aufbau, main.gd stellt das Fenster beim Start selbst ein
			root.size = Vector2i(1280, 720)
		return false
	if i > 0 and str(auftraege[i - 1][0]) != "":
		var pfad := aus.path_join(str(auftraege[i - 1][0]) + ".png")
		root.get_viewport().get_texture().get_image().save_png(pfad)
		print("BILD ", pfad)
	if i >= auftraege.size():
		quit()
		return true
	(auftraege[i][1] as Callable).call()
	warte = 60 if str(auftraege[i][0]).begins_with("anfuehrer") or str(auftraege[i][0]).begins_with("formation") else 10
	i += 1
	return false
