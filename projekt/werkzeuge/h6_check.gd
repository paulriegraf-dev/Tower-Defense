extends SceneTree
## H6 (Block H, nur Prüfung, headless): Befehl-24-Objekte als Bilder, Zündleuchte blinkt, Funken des Beams, Klang-Hook.

var fehler := 0


func pruefe(ok: bool, text: String) -> void:
	print("%s %s" % ["OK  " if ok else "FEHL", text])
	if not ok:
		fehler += 1


func _initialize() -> void:
	var welt := Node3D.new()
	root.add_child(welt)
	var paket := Node3D.new()
	welt.add_child(paket)
	pruefe(Befehl24Objekte.medkit(paket) and paket.get_child(0) is Sprite3D, "Med-Kit als Bild")
	var s := paket.get_child(0) as Sprite3D
	pruefe(absf(s.pixel_size * float(s.texture.get_image().get_used_rect().size.y) - 0.42) < 0.01, "Med-Kit 0,42 hoch")
	var kn := Node3D.new()
	welt.add_child(kn)
	pruefe(Befehl24Objekte.ladung(kn) and kn.get_child_count() == 1, "Sprengladung als Bild")
	var zu := Befehl24Objekte.zuender(welt, Vector3(1, 2, 3))
	pruefe(zu != null and zu.position == Vector3(1, 2, 3), "Ladung auf dem Wall als Bild")
	pruefe(Befehl24Objekte.zuender_blinken(zu, true) and (zu.get_node("An") as Node3D).visible and not (zu.get_node("Aus") as Node3D).visible, "Zündleuchte an")
	Befehl24Objekte.zuender_blinken(zu, false)
	pruefe(not (zu.get_node("An") as Node3D).visible and (zu.get_node("Aus") as Node3D).visible and zu.visible, "Zündleuchte aus, Ladung bleibt sichtbar")
	var an := (zu.get_node("An") as Sprite3D).texture.get_image()
	var aus := (zu.get_node("Aus") as Sprite3D).texture.get_image()
	var anders := 0
	for y in an.get_height():
		for x in an.get_width():
			if an.get_pixel(x, y) != aus.get_pixel(x, y):
				anders += 1
	pruefe(anders >= 6 and anders < 120, "erloschene Leuchte: %d Punkte anders" % anders)
	var alter := Node3D.new()
	pruefe(not Befehl24Objekte.zuender_blinken(alter, true), "alter Kasten: Rückfall aufs Blinken des Knotens")
	var t := Befehl24Objekte.terminal(welt, Vector3(5, 0, 5))
	pruefe(t != null and t is Sprite3D, "Ringterminal als Bild")
	var vorher := welt.get_child_count()
	Befehl24Objekte.funken(welt, Vector3.ZERO, Color("70d0da"))
	pruefe(welt.get_child_count() - vorher == Befehl24Objekte.FUNKEN, "%d Pixelfunken" % (welt.get_child_count() - vorher))
	for i in 70:
		await process_frame
	pruefe(welt.get_child_count() == vorher, "Funken nach dem Aufsteigen wieder weg")
	pruefe(Befehl24Objekte.beam_klang() in ["beamen", "tc-arc"], "Klang-Hook: %s" % Befehl24Objekte.beam_klang())
	print("H6 CHECK %s" % ("OK" if fehler == 0 else "FEHLER (%d)" % fehler))
	quit()
