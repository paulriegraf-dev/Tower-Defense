extends SceneTree
## 9.12. (Paul): Bodeneffekte und Mündungen headless prüfen – Lanzen-Pfützenlinie nur auf begehbaren Feldern und nur bis
## kurz hinter den letzten Gegner, Pfützen zeichnet die Bodenebene (BodenFeuer), Laserkristall der Lanze, Bildpunkt.
##   godot --headless --path . --fixed-fps 60 -s werkzeuge/bodeneffekttest.gd
## Am Ende „TEST BODENEFFEKT OK“ oder die Fehler.

var spiel: Node
var warte := 40
var fehler: Array[String] = []


func _initialize() -> void:
	Werte.setze_anfuehrer("irrtuermer")
	var main_skript: GDScript = load("res://scripts/main.gd")
	main_skript.set("naechster_start", "sandbox")
	spiel = load("res://main.tscn").instantiate()
	root.add_child(spiel)
	spiel.protokoll_an = false


func pruefe(ok: bool, text: String) -> void:
	print("%s %s" % ["OK  " if ok else "FEHL", text])
	if not ok:
		fehler.append(text)


func _process(_dt: float) -> bool:
	if warte > 0:
		warte -= 1
		return false
	Werte.setze_anfuehrer("irrtuermer")
	_alles()
	print("TEST BODENEFFEKT OK" if fehler.is_empty() else "TEST BODENEFFEKT FEHLER (%d)" % fehler.size())
	quit(0 if fehler.is_empty() else 1)
	return true


func _alles() -> void:
	var k: Karte = spiel.karte
	var sw: StufenV2 = spiel.stufenwerk
	var b: Vector2i = k.basis
	var z := b + Vector2i(-9, -2)
	for dx in range(-9, 1):
		for dy in [-1, 0, 1]:
			var c := z + Vector2i(dx, dy)
			if c != z and k.inhalt(c) != Karte.FREI and not k.ist_basis(c):
				k.entferne(c)
	if k.inhalt(z) != Karte.FREI:
		k.entferne(z)
	k.setze(z, Karte.WALL)
	k.baue_aus(z, Karte.TURM, "lanze")
	k.turm_stufe[z] = 3
	k.turm_faehigkeit[z] = "doppelstrahl"
	k.setze(z + Vector2i(-3, 0), Karte.WALL)   # ein Wall in der Strahllinie
	# Plasmawerfer mit Plasmaleitung im Turm (Besatzung) als Partner
	var e := Einheit.new()
	spiel.figuren.add_child(e)
	e.start(spiel, k, "plasmawerfer", z + Vector2i(0, 1))
	spiel.einheiten.append(e)
	e.wahl2 = "plasmaleitung"
	e.zustand = Einheit.Zustand.IM_TURM
	e.posten_zelle = z
	pruefe(sw.verbund_turm(e) == z, "Plasmawerfer mit Plasmaleitung gehört zum Lanzenturm")
	var g := Gegner.new()
	spiel.figuren.add_child(g)
	g.start(spiel, k, "hund", 1.0, z + Vector2i(-5, 0), k.erstes_ziel())
	spiel.gegner.append(g)
	g.position = k.mitte(z + Vector2i(-5, 0))
	g.set_process(false)
	g.set_physics_process(false)
	sw.pfuetzen.clear()
	var von := k.mitte(z)
	var ende := von + Vector2(-1, 0) * 9.0 * Werte.ZELLE
	sw.lanzen_linie(z, von, ende, 10.0)
	var weitest := 0.0
	var auf_wall := false
	for p: Dictionary in sw.pfuetzen:
		weitest = maxf(weitest, von.distance_to(p["ort"]))
		auf_wall = auf_wall or k.feld.has(k.zelle_bei(p["ort"]))
	pruefe(not sw.pfuetzen.is_empty(), "Lanze mit Plasmaleitung legt eine Pfützenlinie (%d)" % sw.pfuetzen.size())
	pruefe(not auf_wall, "keine Pfütze auf dem Wall in der Linie")
	pruefe(weitest <= 5.0 * Werte.ZELLE + Werte.ZELLE * 0.6 + 1.0, "Linie endet kurz hinter dem letzten Gegner (%.1f Felder statt 9)" % (weitest / Werte.ZELLE))
	# Bodenebene: Pfützen kommen in die Plasma-Lache von effekte.gd (nicht mehr StufenZeichen)
	var ef: Effekte = spiel.effekte
	ef._male_boden()
	pruefe(ef._plasma != null and not ef._plasma._felder.is_empty(), "Pfützen liegen in der Bodenebene (BodenFeuer, %d Felder)" % ef._plasma._felder.size())
	# Laserkristall: oberhalb des Fußes, beim Doppelstrahl zwei verschiedene
	var k0 := TurmBild.lanze_kristall(k, z, 0)
	var k1 := TurmBild.lanze_kristall(k, z, 1)
	pruefe(k0.y < -60.0 and k1.y < -60.0 and k0.x < k1.x, "Laserkristall: Doppelstrahl links %s / rechts %s (über dem Fuß)" % [k0, k1])
	k.turm_faehigkeit[z] = ""
	k.turm_stufe[z] = 1
	pruefe(TurmBild.lanze_kristall(k, z, 1) == TurmBild.lanze_kristall(k, z, 0), "Stufe 1: ein Kristall")
	# Bildpunkt: ohne HD-Ansicht fuss + versatz, mit HD ein Punkt in der Deckschicht nördlich des Fußes
	var bp: Vector2 = spiel.bild_punkt(von, Vector2(0, -40))
	pruefe(bp.y < von.y, "Bildpunkt liegt über dem Fuß (%s → %s)" % [von, bp])
	# Einheit: Mündung im Bild
	var m := e._bild_muendung()
	pruefe(m.is_finite(), "Mündung der Einheit im Bild: %s" % m)
	g.queue_free()
	e.queue_free()
