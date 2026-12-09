extends SceneTree

const Stil := preload("res://scripts/ui/ui_stil.gd")
## 9.12. (Paul: „Schriftart und Schriftlänge im Lichtterminal gegenchecken – nirgends Überlagerungen, nicht zu lang“):
## Prüft die Texte des Lichtterminals (Reiter Ringe) und aller Hilfe-Kapitel je Held.
##
##   godot --headless --path . --fixed-fps 60 -s werkzeuge/terminaltest.gd -- brakk|sonde7|irrtuermer normal|uebung [bildordner]
##
## Stil.protokoll merkt jeden geschriebenen Text mit seinem Rechteck. Fehler: zwei Texte überlagern sich, ein Text ragt
## aus der Tafel, ein Text liegt halb auf einem Knopf, der nicht seiner ist, der Hilfetext passt nicht in sein Feld.
## Mit Bildordner (im Fenster, xvfb) speichert er je Seite ein Bild.

var spiel: Node
var ego: EgoModus
var held := "brakk"
var modus := "normal"
var ordner := ""
var warte := 30
var schritt := 0
var _t := 0
var fehler: Array[String] = []
var seiten := 0
var _kapitel := 0
var _hilfe: BrakkHilfe = null


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	if a.size() >= 1:
		held = a[0]
	if a.size() >= 2:
		modus = a[1]
	if a.size() >= 3:
		ordner = a[2]
		DirAccess.make_dir_recursive_absolute(ordner)
	BrakkTutorial.direkt = modus == "uebung"
	Werte.setze_anfuehrer("brakk" if modus == "uebung" else held)
	var main_skript: GDScript = load("res://scripts/main.gd")
	main_skript.set("naechster_start", "brakk")
	if modus == "befehl24":   # Befehl 24 (große Karte; Feld-Zeilen dort mit Myriaden-Takt)
		Nemesis.datei = "user://nemesis_terminaltest.json"
		Nemesis.zuruecksetzen()
		OS.set_environment("TD_KARTE_NAME", Werte.ORDER24_KARTE_NAME)
		Werte.lade_karte(Werte.ORDER24_KARTE_NAME)
		var r: Dictionary = (Werte.KARTE_REGELN.get("order24", {}) as Dictionary).duplicate()
		r["herausforderer"] = false
		Order24.test_werte = r
		main_skript.set("naechster_start", "normal")
	spiel = load("res://main.tscn").instantiate()
	root.add_child(spiel)
	spiel.protokoll_an = false


func _process(_dt: float) -> bool:
	if paused and schritt == 0:
		var h: Variant = spiel.get("_hud")
		if h != null:
			h.pause_aus()
		paused = false
	if warte > 0:
		warte -= 1
		return false
	if ego == null:
		ego = spiel.ego
		if ego == null:
			return false
		warte = 60
		_vorbereiten()
		return false
	_t += 1
	match schritt:
		0:
			if modus == "uebung" and held != "brakk" and ego.anfuehrer() != held:
				ego.wechsle_anfuehrer(held)
				warte = 20
				return false
			ego.ringwerk._terminal_auf()
			schritt = 1
			_t = 0
		1:
			if _t == 2:
				Stil.protokoll = []
				ego._terminal.queue_redraw()
			elif _t == 4:
				_pruefe_terminal()
				_bild("ringe")
				ego.ringwerk._terminal_zu()
				BrakkHilfe.oeffne(spiel, true, 0)
				_hilfe = ego.hilfe
				_kapitel = 0
				schritt = 2
				_t = 0
		2:
			if _hilfe == null or not is_instance_valid(_hilfe):
				fehler.append("Hilfe nicht offen")
				return _ende()
			if _t == 1:
				_hilfe._waehle(_kapitel, false)
				_hilfe._gezeigt = _hilfe._text.text.length()
				_hilfe._text.visible_characters = -1
				_hilfe._zeit = 5.0
			elif _t == 3:
				Stil.protokoll = []
				_hilfe._flaeche.queue_redraw()
			elif _t == 5:
				_pruefe_hilfe()
				_bild("hilfe_%d" % _kapitel)
				_kapitel += 1
				_t = 0
				if _kapitel >= _hilfe._liste.size():
					return _ende()
	return false


func _vorbereiten() -> void:
	for nd: Node in root.find_children("*", "", true, false):
		if nd is BrakkTutorial and modus != "uebung":
			(nd as BrakkTutorial)._ablehnen()
	var f := ego.brakk.fortschritt
	f.stufe = 9
	f.alle_frei = true
	f.ringe.clear()
	f.held_st.clear()
	f.held_bez.clear()
	f.held_runde.clear()
	# die längsten Namen und Texte zuerst (Durchschuss, Feuerteam, Plasmagel, Markierung, Bollwerk)
	for r: String in (["durchschuss", "feuerteam", "plasmagel", "markierung"] if held == "irrtuermer" else ["durchschuss", "feuerteam", "plasmagel", "markierung", "bollwerk"]):
		if not BrakkFortschritt.RINGE.has(r):
			continue
		f.ringe.append(r)
		f.ring_stufen[r] = 2
		f.held_st.append(2)
		f.held_bez.append(175)
		f.held_runde.append(1)
	f.gewaehlt = 0
	spiel.budget = 99999


func _bild(name: String) -> void:
	if ordner == "":
		return
	root.get_texture().get_image().save_png("%s/terminal_%s_%s_%s.png" % [ordner, held, modus, name])


func _eintraege(ci: CanvasItem) -> Array:
	var aus: Array = []
	var schon := {}   # die Hilfe zeichnet jedes Bild neu – jeden Text nur einmal
	for e: Array in Stil.protokoll as Array:
		var schl := "%s|%s" % [str(e[1]), str((e[2] as Rect2).position.round())]
		if int(e[0]) == ci.get_instance_id() and str(e[1]).strip_edges() != "" and not schon.has(schl):
			schon[schl] = true
			aus.append(e)
	Stil.protokoll = null
	return aus


func _pruefe_terminal() -> void:
	seiten += 1
	var ci := ego._terminal
	var g := ci.get_viewport_rect().size
	var w := minf(980.0, g.x - 60.0)
	var h := minf(560.0, g.y - 90.0)
	var tafel := Rect2(((g - Vector2(w, h)) / 2.0).round(), Vector2(w, h))
	_pruefe("Ringe", _eintraege(ci), tafel, ego._knoepfe)
	if spiel.tutorial is BrakkTutorial and (spiel.tutorial as BrakkTutorial)._wurzel.visible:
		fehler.append("Ringe: der Funkspruch von Sonde 7 liegt über dem Terminal")


func _pruefe_hilfe() -> void:
	seiten += 1
	var hl := _hilfe
	var name := "Hilfe „%s“" % str(hl._liste[_kapitel]["name"])
	_pruefe(name, _eintraege(hl._flaeche), Rect2(hl._o, BrakkHilfe.GROESSE), hl._knoepfe)
	# der Fließtext (Label): passt er in sein Feld?
	var lb := hl._text
	var zeilen := lb.get_line_count()
	var noetig := float(zeilen) * float(lb.get_line_height())
	if noetig > lb.size.y + 1.0:
		fehler.append("%s: Text braucht %d Zeilen (%.0f px), Feld hat %.0f px" % [name, zeilen, noetig, lb.size.y])


func _pruefe(seite: String, liste: Array, tafel: Rect2, knoepfe: Array) -> void:
	var n0 := fehler.size()
	for i in liste.size():
		var a: Rect2 = liste[i][2]
		var ta := str(liste[i][1])
		if not tafel.grow(1.0).encloses(a):
			fehler.append("%s: „%s“ ragt aus der Tafel (%s, Tafel %s)" % [seite, _k(ta), str(a), str(tafel)])
		for j in range(i + 1, liste.size()):
			var b: Rect2 = liste[j][2]
			if _ueber(a, b):
				fehler.append("%s: „%s“ überlagert „%s“" % [seite, _k(ta), _k(str(liste[j][1]))])
		# halb auf einem fremden Knopf? (Texte im Knopf – Beschriftung – sind seine)
		for k: Array in knoepfe:
			var kr: Rect2 = k[0]
			if kr.has_point(a.get_center()):
				if not kr.grow(2.0).encloses(a):
					fehler.append("%s: Knopftext „%s“ zu lang für den Knopf (%.0f > %.0f px)" % [seite, _k(ta), a.size.x, kr.size.x])
			elif _ueber(a, kr):
				fehler.append("%s: „%s“ läuft in einen Knopf" % [seite, _k(ta)])
	print("SEITE %s: %d Texte, %d Fehler" % [seite, liste.size(), fehler.size() - n0])


## Überlappen sich zwei Rechtecke um mehr als 1 px in beiden Richtungen?
func _ueber(a: Rect2, b: Rect2) -> bool:
	return minf(a.end.x, b.end.x) - maxf(a.position.x, b.position.x) > 1.0 and minf(a.end.y, b.end.y) - maxf(a.position.y, b.position.y) > 1.0


func _k(t: String) -> String:
	return t.replace("\n", " ").left(48)


func _ende() -> bool:
	for f: String in fehler:
		print("FEHL ", f)
	print("TEST TERMINAL %s %s %s (%d Seiten, %d Fehler)" % [held, modus, "OK" if fehler.is_empty() else "FEHLER", seiten, fehler.size()])
	quit(0 if fehler.is_empty() else 1)
	return true
