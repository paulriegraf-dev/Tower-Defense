extends SceneTree
## H7 (Block H, nur Prüfung, headless): Leine der Trupps im Brakk-Modus (Normalmodus unverändert), Auswahl der nächsten
## Verdeckten für den Umriss, Lebensbalken nur für Anvisierte/Benannte, Kuppel-Glut des Plasmawerfer-Elite, Klang „beamen“.

var fehler := 0


func pruefe(ok: bool, text: String) -> void:
	print("%s %s" % ["OK  " if ok else "FEHL", text])
	if not ok:
		fehler += 1


## Spielattrappe: nur was _tempo_ungebremst() fragt.
class Attrappe extends Node:
	var brakk_modus := false
	func auf_fahnenspur(_p: Vector2) -> bool:
		return false


func _gegner(spiel: Node, karte: Karte, tempo: float, feld: int) -> Gegner:
	var g := Gegner.new()
	g.spiel = spiel
	g.karte = karte
	g.rolle = ""
	g.daten = {"tempo": tempo}
	g._weg = [Vector2i(0, 0), Vector2i(5, 0), Vector2i(10, 0), Vector2i(20, 0)]
	g._index = 2
	g.position = Vector2((feld + 0.5) * Werte.ZELLE, 0.5 * Werte.ZELLE)
	return g


func _initialize() -> void:
	var spiel := Attrappe.new()
	var karte := Karte.new()
	var hund := _gegner(spiel, karte, 3.0, 4)
	var geist := _gegner(spiel, karte, 1.0, 3)   # der langsame Schwarmgeist ein Feld dahinter
	var trupp := [hund, geist]
	hund.trupp = trupp
	geist.trupp = trupp
	spiel.brakk_modus = false
	pruefe(is_equal_approx(hund._tempo_ungebremst(), 1.0), "Normalmodus: Hund läuft im Tempo des langsamsten (unverändert)")
	spiel.brakk_modus = true
	pruefe(is_equal_approx(hund._tempo_ungebremst(), 3.0), "Brakk-Modus: 1 Feld vorn – Hund läuft in seinem Tempo")
	hund.position.x = (3.0 + Werte.BRAKK_TRUPP_LEINE + 0.5 + 0.1) * Werte.ZELLE
	pruefe(is_equal_approx(hund._tempo_ungebremst(), 1.0), "Brakk-Modus: %.0f Felder vorn – Leine, Tempo des langsamsten" % Werte.BRAKK_TRUPP_LEINE)
	hund.position.x = 0.5 * Werte.ZELLE
	pruefe(is_equal_approx(hund._tempo_ungebremst(), 3.0), "Brakk-Modus: dahinter holt der Hund auf")
	pruefe(is_equal_approx(geist._tempo_ungebremst(), 1.0), "der langsamste bleibt bei seinem Tempo")
	# Umriss: die drei nächsten
	var nah := BrakkSicht.naechste([[5.0, 11], [1.0, 12], [9.0, 13], [2.0, 14], [3.0, 15]])
	pruefe(nah.size() == Werte.BRAKK_UMRISSE_MAX and nah.has(12) and nah.has(14) and nah.has(15), "Umriss nur für die %d nächsten Verdeckten" % Werte.BRAKK_UMRISSE_MAX)
	var benannt := Node.new()
	benannt.set_meta("nemesis_umriss", Color.GOLD)
	pruefe(BrakkSicht.balken_zeigen(null, benannt) and not BrakkSicht.balken_zeigen(null, Node.new()), "Lebensbalken: Benannte ja, andere nur anvisiert")
	# Kuppel-Glut des Plasmawerfer-Elite
	var elite := load("res://assets/neu/truppen/pla_s2_elite.png") as Texture2D
	var alt := elite.get_image()
	alt.convert(Image.FORMAT_RGBA8)
	var neu := Befehl24Feindbild._bild(elite, 48).get_image()
	var glut := 0
	for y in 48:
		for x in 48:
			if neu.get_pixel(x, y) != alt.get_pixel(x, y) and neu.get_pixel(x, y).is_equal_approx(Befehl24Feindbild.GLUT):
				glut += 1
	pruefe(glut >= 6, "Plasmawerfer-Elite: Glaskuppel glüht (%d Punkte im Standbild)" % glut)
	# Lebensbalken in der Ego-Sicht: Höhe nach der obersten gefüllten Zeile (nicht der ganzen Zelle)
	var probe := Image.create(8, 16, false, Image.FORMAT_RGBA8)
	probe.fill_rect(Rect2i(2, 5, 4, 11), Color.WHITE)
	var hd := HdAnsicht.new()
	var leer: int = hd._leer_oben(ImageTexture.create_from_image(probe), Rect2(0, 0, 8, 16))
	pruefe(leer == 5, "Balkenhöhe: 5 leere Zeilen oben erkannt (%d)" % leer)
	hd.free()
	pruefe(Befehl24Objekte.beam_klang() == "beamen" and ResourceLoader.exists("res://assets/ton/beamen.ogg"), "Klang „beamen“ liegt vor und wird gespielt")
	for g: Gegner in trupp:
		g.free()
	spiel.free()
	print("H7 CHECK %s" % ("OK" if fehler == 0 else "FEHLER (%d)" % fehler))
	quit()
