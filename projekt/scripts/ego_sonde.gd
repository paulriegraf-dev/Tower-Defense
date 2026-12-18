class_name EgoSonde
extends EgoKit
## Kit von Sonde 7 im Brakk-Mode: Luft und Schützin. Alle Zahlen in Werte.SONDE7, Belegung in
## Werte.ANFUEHRER_EGO (Leertaste halten schweben, loslassen sinken, doppelt fallen lassen · Shift Schub · Q Teleport ·
## E Schild · V Schrotflinte · X Schild und Pistole · R Luftschlag · C Ringfeld wie bei Brakk).
## Linksklick Maschinenpistole (weiß-lila Energiegeschosse, 8.12.: Magazin, trägt den aktiven Ring
## = Ring-Signatur), Rechtsklick halten Laser auf ein Ziel (folgt ihm, Hitze), E Schild für Sonde 7 und Truppen um sie.
## Bilder: MP und Schrotflinte aus `assets/neu/ego/sonde/` über HeldWaffenbild (`bild`); Sondengewehr, Luftschlag und
## der Rückfall ohne Bild sind Platzhalter aus Code (unten im Bild).
## Schild und Pistole statt Sondengewehr (links Energieschild aus dem Arm, rechts Handpistole,
## Rechtsklick halten Schild hoch, Shift Schildstoß), alle Waffen frei wechselbar mit kurzer Wechselsperre (Werte.SONDE7.wechsel),
## jede mit eigenem Magazin; Teleport mit Energie-Silhouette als Vorschau, hält auf Erdwälle; Waffen kleiner und tiefer.
## MP im Boomer-Shooter-Stil (rechts unten, Mündung zur Mitte), Magazin (Werte.SONDE7.mp: magazin,
## nachladen – leer lädt sie von selbst nach, Bilder 5–7, Waffe sackt kurz weg), härterer Schuss. Die Ringe sitzen in der
## Rüstung: beim Ringwechsel (Mausrad) senkt sich die MP, der linke Handschuh hebt sich und projiziert den Holo-Ring.

const Stil := preload("res://scripts/ui/ui_stil.gd")
const SONDE_FARBE := Color("6ee6ff")
const GRANATE_SCHWERE := 9.0
const LILA := Color("b08fb0")            # Schweif der MP-Geschosse (Technoclan-Violett)
const SCHILD_FARBE := Color("70d0da")    # Schild (Technoclan-Cyan)
const HOLOSCHILD := "res://assets/neu/ego/sonde/holoschild.png"   # Holo-Schild aus dem Arm-Emitter (PixelLab), 2 Bilder nebeneinander (Abtastzeilen)
static var _tex_holoschild: Texture2D = null
## welches Bild die Schrotflinte zeigt – "schrot_kern" (Energiekern, vier Läufe) oder "schrot" (vorherige)
static var SCHROT_BILD := "schrot_kern"

var akku := 5.0
var _fallen_lassen := false      # doppelt Leertaste: frei fallen bis zum Boden
var _tipp_ms := -100000
var _schub := -1.0               # läuft: Sekunden seit Beginn
var _schub_r := Vector2.ZERO
var _schub_rest := 0.0
var _tele_rest := 0.0
var waffe := ""                  # "" = Hand
var magazin := 0
var cd := {}                     # Waffe -> Rest-Cooldown
var _luft_welle := -1
var _luft_bis := 0
var _links := false
var _rechts := false
var _takt_l := 0.0
var _takt_r := 0.0
var _hitze := 0.0
var _sperre := 0.0
var _laden := -1.0               # (früher Sondengewehr) – ungenutzt
var _nachladen := 0.0
var _blick_bis := 0
var _umriss_vorher := true
var _geschosse: Array = []       # {p, v, art, knoten}
var _blitz := 0.0
var _rueck := 0.0
var _strahl: MeshInstance3D = null
var _strahl_bis := Vector3.ZERO
var _strahl_an := false
var _bilder := {}
var hbild: HeldWaffenbild         # MP- und Schrotflinten-Bild
var _strahl_kern: MeshInstance3D = null
var _laser_an := false            # Laser feuert gerade (Rechtsklick, nicht gesperrt)
var _laser_ziel: Gegner = null    # darauf sitzt der Laser fest
var _laser_ende := Vector3.ZERO
var _takt_laser := 0.0
var _schild_rest := 0.0           # Abklingzeit des Schilds
var _schild_t := 0.0              # so viele Sekunden hält der Schild noch (Spielzeit)
var _schild_hp := 0.0
var _schild_max := 1.0
var _schild_start := -100000      # ms: Puls beim Aufbau
var _schild_treffer := -100000    # ms: letzter Treffer auf den Schild (Funken)
var _schild_ring := ""            # Ring beim Auslösen (wirkt, solange der Schild hält, und beim Bruch)
var _schild_st := 1
var _schwebt_bild := -10          # in diesem Bild zuletzt gestiegen/geschwebt (Düsen-Klang)
var mp_kugeln := 0                # Magazin der MP
var _mp_laden := 0.0              # läuft: Rest-Sekunden des Nachladens
var _mp_laden_voll := 1.0         # Länge dieses Nachladens (Taktring kürzt)
var _mp_feuer_s := 0.0            # so lange schon MP-Dauerfeuer (Wirbelring: Anlauf)
var hlinks: HeldWaffenbild        # linker Handschuh (Holo-Ring beim Ringwechsel)
var _holo := 0.0                  # 0..1: Handschuh oben, Holo-Ring steht
var munition := {}                # Waffe -> Schuss im Magazin (Schrotflinte, Pistole)
var _w_laden := {}                # Waffe -> Rest-Sekunden des Nachladens
var _vor_luft := ""               # Waffe vor dem Luftschlag (danach wieder in der Hand)
var _wechsel_rest := 0.0          # Wechselsperre
var _wechsel_t := 1.0             # 0..1: die neue Waffe hebt sich (feuert erst bei 1)
var _schild_hoch := false         # Schild und Pistole: Rechtsklick hält den Schild hoch
var _sh_energie := -1.0
var _sh_pause := 0.0              # bis die Energie wieder lädt
var _sh_sperre := 0.0             # gebrochen: so lange kein Schild
var _sh_treffer := -100000        # ms: letzter abgefangener Treffer
var _sh_hoch_k := 0.0             # 0..1: wie weit der Schild oben ist (Bild)
var _stoss_rest := 0.0            # Abklingzeit des Schildstoßes
var _stoss_ms := -100000          # ms: letzter Schildstoß (Bild)
var _tele_vorschau := false       # Teleport-Taste gehalten: Silhouette am Ziel
var _stoss_dash := false          # Schildstoß läuft als Schub
var _stoss_schon := {}            # in diesem Schildstoß schon getroffen
const HOLO_SEK := 1.6             # so lange steht der Holo-Ring nach einem Wechsel
# Ringsynergien (Werte.RING_GRUND, RING_SYNERGIE)
var _laser_auf := 0.0             # so lange sitzt der Laser schon auf demselben Ziel (Wirbel, Ziel, Brand)
var _laser_auf_ziel: Gegner = null
var _laser_n := 0                 # Laser-Treffer (Sprung: jeder 10.)
var _laser_brand := 0.0           # bis zum nächsten Brandfeld am Laserziel
var _laser_schild := 0.0          # bis zum nächsten Truppenschild am Laserziel
var _ueberdruck := false          # Paar „Überdruck“: dieser Schuss kostet keine Kugel
var _sig_n := 0                   # Signatur „Feuerkraft“: MP-Treffer seit der letzten Mini-Granate
var _war_luft := false            # Düsen: Landung erkennen
var _schub_extra := 0             # Wirbelring am Schub: so viele Schübe noch ohne Abklingzeit
var _truppen_t := 0.0             # Truppenbezug: Technogunner-Schild alle paar Sekunden
var _blitzschild_ms := -100000


func _init(p_ego: EgoModus) -> void:
	super(p_ego)
	var d: Dictionary = Werte.SONDE7["schweben"]
	akku = float(d["akku"])
	hbild = HeldWaffenbild.new(p_ego, "sonde7")
	hlinks = HeldWaffenbild.new(p_ego, "sonde7")
	mp_kugeln = int(_w("mp")["magazin"])


## Bild der Waffe `w` ("" = Handschuh) mit Leuchtteilen in der Farbe des aktiven Rings.
func _waffenbild(w: String) -> Texture2D:
	var schluessel := w + "|" + ring()
	if not _bilder.has(schluessel):
		var img := _male_waffe(w) if w != "" else _male_handschuh()
		if ring() != "":
			var ziel := ring_farbe()
			for y in img.get_height():
				for x in img.get_width():
					var c := img.get_pixel(x, y)
					if c.a > 0.0 and c.b > 0.85 and c.g > 0.8 and c.r < 0.7:   # die cyanfarbenen Leuchtteile
						img.set_pixel(x, y, ziel.lightened(0.25) if c.r > 0.55 else ziel)
		_bilder[schluessel] = ImageTexture.create_from_image(img)
	return _bilder[schluessel]


func f() -> BrakkFortschritt:
	return ego.brakk.fortschritt


## Aktiver Ring (Mausrad) – wirkt an der MP, färbt Schweif und Laser.
func ring() -> String:
	return f().aktiv()


func ring_farbe() -> Color:
	return ego._ring_farbe(ring()) if ring() != "" else SONDE_FARBE


func luftschlag_an() -> bool:
	return waffe == "luftschlag" and Time.get_ticks_msec() < _luft_bis


func _w(schluessel: String) -> Dictionary:
	return Werte.SONDE7[schluessel]


# ------------------------------------------------------------------ Aktionen

func aktion(was: String, gedrueckt: bool) -> bool:
	match was:
		"hand_links":
			_links = gedrueckt
			return true
		"hand_rechts":
			_rechts = gedrueckt
			if gedrueckt:
				_laser_ziel = null   # neu festsetzen
				if waffe == "" and _nachladen <= 0.0:
					_zaehle("laser")
				elif waffe == "schildpistole":
					_zaehle("schild_hoch")
				_rechts_druck()
			return true
		"schweben":
			if gedrueckt:
				var jetzt := Time.get_ticks_msec()
				if jetzt - _tipp_ms <= int(float(_w("schweben")["doppel"]) * 1000.0) and ego.hoehe > ego._boden() + 0.05 and not luftschlag_an():
					_fallen_lassen = true   # doppelt: fallen lassen
				else:
					_fallen_lassen = false
				_tipp_ms = jetzt
			return true
		"teleport":
			# gedrückt halten zeigt die Energie-Silhouette am Ziel, Loslassen springt
			if gedrueckt:
				if _tele_rest > 0.0 or luftschlag_an():
					_teleport()   # meldet, warum nicht
				else:
					_tele_vorschau = true
			elif _tele_vorschau:
				_tele_vorschau = false
				_teleport()
			return true
	if not gedrueckt:
		return false
	match was:
		"schub":
			if waffe == "schildpistole":
				_schildstoss()   # mit Schild und Pistole presst Shift die Gegner zurück
			else:
				_schub_start()
		"schild":
			_schild()
		"schrot", "schildpistole", "luftschlag":
			_rufe(was)
		_:
			return false
	return true


func _schub_start() -> void:
	var d := _w("schub")
	if _schub >= 0.0 or (_schub_rest > 0.0 and _schub_extra <= 0):
		return
	var extra := _schub_rest > 0.0   # Wirbelring – ein weiterer Schub aus der Ladung
	if akku < float(d["akku"]) * 0.5 and not luftschlag_an():
		ego.spiel.melde(tr("Akku leer – kein Schub."), 1.2)
		return
	if not luftschlag_an():
		akku = maxf(0.0, akku - float(d["akku"]))
	_schub = 0.0
	if extra:
		_schub_extra -= 1
	else:
		_schub_rest = float(d["abkling"]) * (1.0 - spell_w("schub", "abkling") / 100.0)   # Takt-Ring
		_schub_extra = maxi(0, int(spell_w("schub", "ladungen")) - 1)
	_schub_spell()
	if ego.schulter_an():
		ego.schulter.aktion("schub", 0.45)
	# Schub in die Richtung, in die gerade gelenkt wird (WASD bzw. Stick) – auch zur Seite und nach hinten;
	# ohne Lenkung nach vorn
	var lenk := Vector2.ZERO
	if Input.is_physical_key_pressed(KEY_W):
		lenk.y += 1.0
	if Input.is_physical_key_pressed(KEY_S):
		lenk.y -= 1.0
	if Input.is_physical_key_pressed(KEY_D):
		lenk.x += 1.0
	if Input.is_physical_key_pressed(KEY_A):
		lenk.x -= 1.0
	if ego.touch != null:
		lenk += ego.touch.stick()
	var vor := Vector2(ego._vorne().x, ego._vorne().z).normalized()
	var seit := Vector2(ego._rechts().x, ego._rechts().z).normalized()
	_schub_r = vor if lenk.length() < 0.2 else (vor * lenk.y + seit * lenk.x).normalized()
	ego._fov_puls = maxf(ego._fov_puls, 4.0)
	_zaehle("schub")
	klang("sonde_schub", "tc-arc", -10.0)


func _teleport() -> void:
	var d := _w("teleport")
	if luftschlag_an():
		ego.spiel.melde(tr("Während des Luftschlags kein Teleport."), 1.5)
		return
	if _tele_rest > 0.0:
		ego.spiel.melde(tr("Teleport wieder in %d s.") % ceili(_tele_rest), 1.2)
		return
	var von := ego._fuss2d()
	var ziel := _tele_ziel()
	if ziel.is_empty():
		ego.spiel.melde(tr("Dort ist kein Platz."), 1.2)
		return
	var p: Vector2 = ziel["p"]
	var z := ego.karte.zelle_bei(p)
	ego.spiel.effekte.flaeche(von, Werte.ZELLE * 0.6, ring_farbe())
	var b := ego.brakk
	if bool(ziel["oben"]):
		b.oben = true
		b.posten_zelle = z
		b.zustand = Einheit.Zustand.AUF_POSTEN
		ego.hoehe = maxf(ego.hoehe, ego.hd.H)
	else:
		b.oben = false
		b.posten_zelle = Karte.KEINE
		b.zustand = Einheit.Zustand.BODEN
	ego._setze_fuss(p)
	ego.spiel.effekte.flaeche(p, Werte.ZELLE * 0.6, ring_farbe())
	_tele_rest = float(d["abkling"]) * (1.0 - spell_w("teleport", "abkling") / 100.0)   # Takt-Ring
	if ego.schulter_an():
		ego.schulter.verbergen(0.1)   # verschwindet am Start, erscheint am Ziel
		ego.fx._einschlag(ego._zu3d(von, 0.5), ring_farbe(), 1.6)
		ego.fx._einschlag(ego._zu3d(p, 0.5), ring_farbe(), 1.6)
	_teleport_spell(von, p)
	ego._fov_puls = maxf(ego._fov_puls, 8.0)
	ego._trauma = minf(1.0, ego._trauma + 0.15)
	_zaehle("teleport")
	klang("sonde_teleport", "tc-rail", -10.0)


## Ziel des Teleports – {"p": Punkt, "oben": auf einem Erdwall} oder {} (kein Platz). Zielt das Fadenkreuz
## auf eine Mauer (Krone oder Seite) oder landet der Punkt höchstens ein halbes Feld daneben, geht es oben auf den Wall:
## das ist meist der Grund für den Teleport.
func _tele_ziel() -> Dictionary:
	var d := _w("teleport")
	var k := ego.karte
	var weite := float(d["weite"]) * Werte.ZELLE
	var von := ego._fuss2d()
	var kam := ego.hd.kamera.global_position
	var r := ego._blick()
	var t := ego._strahl_bis(kam, r, float(d["weite"]) + 2.0)
	var p3 := kam + r * (t + 0.03)
	var zw := Vector2i(floori(p3.x), floori(p3.z))
	var p := Vector2.INF
	if k.in_karte(zw) and ego.hd.ist_hoch(zw) and k.inhalt(zw) == Karte.WALL:
		p = k.mitte(zw)
	else:
		p = ego.ziel_welt(true)
		if p.x < -9000.0:
			p = von + Vector2(ego._vorne().x, ego._vorne().z).normalized() * weite
	if p.distance_to(von) > weite:
		p = von + (p - von).normalized() * weite
	if not ego.spiel.endkampf:
		p.x = maxf(p.x, (float(Werte.ZONE_SPALTEN) + 0.5) * Werte.ZELLE)   # nicht hinter den Schild
	var oben := func(c: Vector2i) -> bool: return k.in_karte(c) and ego.hd.ist_hoch(c) and k.inhalt(c) == Karte.WALL
	var z := k.zelle_bei(p)
	if not oben.call(z):
		# ein Erdwall knapp daneben: lieber oben drauf
		var beste := Werte.ZELLE * 0.75
		var wall := Karte.KEINE
		for dy in range(-1, 2):
			for dx in range(-1, 2):
				var c := z + Vector2i(dx, dy)
				var ab := Rect2(Vector2(c) * Werte.ZELLE, Vector2.ONE * Werte.ZELLE).grow(0.0).get_center().distance_to(p) - Werte.ZELLE * 0.5
				if oben.call(c) and ab < beste and k.mitte(c).distance_to(von) <= weite + Werte.ZELLE * 0.75:
					beste = ab
					wall = c
		if wall != Karte.KEINE:
			p = k.mitte(wall)
			z = wall
	if oben.call(z):
		return {"p": p, "oben": true}
	# kein Platz? Schritt für Schritt zurück zur Sonde
	var s := 1.0
	var start := p
	while s > 0.0 and not (k.in_karte(z) and (k.ist_begehbar(z) or oben.call(z))):
		s -= 0.1
		p = von.lerp(start, maxf(0.0, s))
		z = k.zelle_bei(p)
	if s <= 0.0:
		return {}
	return {"p": p, "oben": oben.call(z)}


# ------------------------------------------------------------------ Ring-Wirkung je Spell (20.11., Nachtrag)

var _schub_bremse := 0.0
var _schub_brand := 0.0


## Spells färbt der aktive Ring (Werte.RING_SPELLS).
func spell_ring() -> String:
	return ring()


func schutz() -> float:
	var s := super()
	if luftschlag_an():
		s = maxf(s, spell_w("luftschlag", "schutz") / 100.0)
	if _mp_feuer_s > 0.0:
		s = maxf(s, grund_w("mp_schutz") / 100.0)   # Wallring an der MP – solange sie feuert
	if ego.brakk.luft:
		s = maxf(s, spell_w("schweben", "schutz_luft") / 100.0)   # Wallring an den Düsen
	return s


## der aktive Ring verändert MP und Laser (Werte.RING_GRUND).
func grund_ringe() -> Array:
	return [ring()] if ring() != "" else []


func _schub_spell() -> void:
	var w := spell_w("schub", "schutz_nach")
	if w > 0.0:
		schutz_fuer(float(_w("schub")["dauer"]) + 1.0, w / 100.0)
	_schub_bremse = spell_w("schub", "spur_bremse")
	_schub_brand = spell_w("schub", "spur_brand")
	if _schub_brand > 0.0:
		brand_bei(ego._fuss2d(), _schub_brand, float(_w("hand")["buendel_schaden"]) * _sf() * 0.3)


func _teleport_spell(von: Vector2, p: Vector2) -> void:
	var bd := float(_w("hand")["buendel_schaden"]) * _sf()
	var w := spell_w("teleport", "blitz")
	if w > 0.0:
		var erstes: Gegner = ego.spiel.gegner_in_reichweite(p, 2.0 * Werte.ZELLE, true)
		if erstes != null:
			ego._strahl(ego._zu3d(p, 0.6), _mitte3d(erstes), ring_farbe())
			trifft(erstes, bd * 0.5, "ring")
			if is_instance_valid(erstes) and int(w) > 1:
				kette(erstes, int(w) - 1, bd * 0.5)
	w = spell_w("teleport", "bremse_ziel")
	if w > 0.0:
		bremse_umkreis(p, 1.5, w)
	w = spell_w("teleport", "hitzestoss")
	if w > 0.0:
		hitzestoss(von, 1.5, bd * w / 100.0)
	w = spell_w("teleport", "schutz_nach")
	if w > 0.0:
		schutz_fuer(2.0, w / 100.0)
	w = spell_w("teleport", "markieren")   # Zielring – Gegner am Ziel markiert (vorher „erfassen“)
	if w > 0.0:
		for g: Gegner in ego.spiel.ego_gegner():
			if is_instance_valid(g) and not g._tot and not ego.spiel._geschuetzt(g) and g.position.distance_to(p) <= 2.0 * Werte.ZELLE:
				if g.markiert <= 0.0 or g.markiert_brakk:
					g.markier_faktor = float(_w("teleport")["mark_bonus"])
					g.markiert_brakk = false   # zählt auch für Sonde 7s eigene Treffer
				g.markiert = maxf(g.markiert, w)
				ego.spiel.effekte.welle(g.position, Werte.ZELLE * 0.4, ring_farbe(), "funk", 0.4)


## Treffer einer gerufenen Waffe mit der Ring-Wirkung an ihr (Bremse, Glut, Durchschlag).
func _waffen_treffer(g: Gegner, schaden: float, quelle: String, mit_ring: String = "", durch_erlaubt: bool = true) -> void:
	if not is_instance_valid(g) or g._tot:
		return
	var w := waffe if waffe != "" else quelle
	trifft(g, schaden, quelle, mit_ring)
	if not is_instance_valid(g):
		return
	var b := spell_w(w, "bremse_treffer")
	if b > 0.0 and not g._tot:
		g.gebremst = maxf(g.gebremst, b)
	var gl := spell_w(w, "glut")
	if gl > 0.0:
		glut(g, schaden * gl / 100.0, 3.0)
	var du := spell_w(w, "durch")
	if du > 0.0 and durch_erlaubt:
		var h := dahinter(g, ego._fuss2d())
		if h != null:
			if h.markiert > 0.0 and syn("praezision"):
				du = 100.0   # Paar „Präzision“
			ego._strahl(_mitte3d(g), _mitte3d(h), ring_farbe())
			_waffen_treffer(h, schaden * du / 100.0, quelle, mit_ring, false)


## Waffe wechseln – frei, sobald die Stufe erreicht ist; dieselbe Taste nochmal = zurück zur MP. Zwischen
## zwei Wechseln die Wechselsperre. Der Luftschlag (Ulti) geht einmal je Runde, ohne Sperre; danach die Waffe von vorher.
func _rufe(w: String) -> void:
	if ego.schulter_an() and w == "schildpistole":
		ego.schulter.aktion("schild", 0.6)
	if not Werte.SONDE7_WAFFEN.has(w):
		return   # alte Aufrufe (Sondengewehr, Doppel-Lasergewehr)
	if w == "luftschlag":
		if waffe == "luftschlag":
			return
		if _luft_welle == int(ego.spiel.welle):
			ego.spiel.melde(tr("Der Luftschlag geht einmal je Runde."), 1.5)
			return
		_vor_luft = waffe
		waffe = w
		magazin = roundi(float(_w(w)["magazin"]) * (1.0 + spell_w(w, "magazin") / 100.0))   # Takt-Ring
		_takt_l = 0.0
		_wechsel_t = 0.4
		_luft_welle = int(ego.spiel.welle)
		_luft_bis = Time.get_ticks_msec() + int((float(_w("luftschlag")["sek"]) + spell_w("luftschlag", "dauer")) * 1000.0)   # Wirbel-Ring
		ego.steig = 0.0
		_fallen_lassen = false
		_zaehle("waffe_" + w)
		Ton.spiele(ego.spiel, "ui-klick", 0.0)
		ego.spiel.melde(tr("Luftschlag – %d Granaten.") % magazin, 1.5)
		return
	if waffe == "luftschlag":
		ego.spiel.melde(tr("Erst nach dem Luftschlag."), 1.0)
		return
	var ziel := "" if waffe == w else w
	if _wechsel_rest > 0.0:
		ego.spiel.melde(tr("Waffenwechsel in %s s.") % Sprache.komma(str(snappedf(_wechsel_rest, 0.1))), 0.8)
		return
	_wechsel_zu(ziel)


func _wechsel_zu(ziel: String) -> void:
	waffe = ziel
	_wechsel_rest = float(_w("wechsel")["sek"])
	_wechsel_t = 0.0
	_takt_l = 0.0
	_laser_ziel = null
	_schild_hoch = false
	if ziel != "" and not munition.has(ziel):
		munition[ziel] = _magazin_voll(ziel)
	_zaehle("waffe_" + (ziel if ziel != "" else "mp"))
	klang("sonde_mp_nachladen", "ui-klick", -6.0)
	ego.spiel.melde(str(Werte.SONDE7_WAFFEN_NAME[ziel]), 0.8)


func _magazin_voll(w: String) -> int:
	return roundi(float(_w(w)["magazin"]) * (1.0 + spell_w(w, "magazin") / 100.0))   # Takt-Ring an der Schrotflinte


## Luftschlag vorbei: die Waffe von vorher wieder in der Hand.
func _wegstecken() -> void:
	if waffe != "luftschlag":
		return
	waffe = _vor_luft
	_vor_luft = ""
	magazin = 0
	_wechsel_t = 0.0


func _verbrauche(n: int = 1) -> void:
	magazin -= n
	if magazin <= 0:
		_wegstecken()


## Schuss aus dem Magazin von Schrotflinte oder Pistole; leer: lädt von selbst nach.
func _schuss_weg(w: String, n: int = 1) -> void:
	munition[w] = maxi(0, int(munition.get(w, 0)) - n)
	if int(munition[w]) <= 0 and float(_w_laden.get(w, 0.0)) <= 0.0:
		_w_laden[w] = float(_w(w)["nachladen"])
		klang("sonde_mp_nachladen", "hit-thud", -8.0)


func _laedt(w: String) -> bool:
	return float(_w_laden.get(w, 0.0)) > 0.0


# ------------------------------------------------------------------ Schweben und Schub

## Leertaste halten: steigen und schweben (Akku), loslassen: sinken, doppelt: fallen lassen. Luftschlag: ohne Akku.
func vor_fallen(echt: float) -> bool:
	var d := _w("schweben")
	var b := ego._boden()
	var halten := ego.taste_gehalten("leertaste") and ego._frei()
	var oben_max := float(d["hoehe"])
	if _fallen_lassen:
		if ego.hoehe <= b + 0.001 and ego.steig <= 0.0:
			_fallen_lassen = false
		return false   # Schwere wie bei Brakk
	if luftschlag_an():
		_schwebt_bild = Engine.get_process_frames()   # Düsen-Klang
		# steigt von selbst auf Schwebehöhe (Leertaste: höher), schwebt ohne Akku
		var soll := oben_max if halten else maxf(float(_w("luftschlag")["hoehe"]), b)
		ego.hoehe = move_toward(ego.hoehe, soll, float(d["steigen"]) * echt)
		ego.steig = 0.0
		ego.hoehe = maxf(ego.hoehe, b)
		return true
	if halten and akku > 0.0:
		_schwebt_bild = Engine.get_process_frames()   # Düsen-Klang
		ego.hoehe = minf(maxf(oben_max, b), ego.hoehe + float(d["steigen"]) * echt)
		ego.steig = 0.0
		akku = maxf(0.0, akku - echt)
		return true
	if ego.hoehe > b + 0.001:
		ego.hoehe = maxf(b, ego.hoehe - float(d["sinken"]) * echt)
		ego.steig = 0.0
		return true
	akku = minf(float(d["akku"]), akku + float(d["akku"]) / float(d["laden"]) * echt)
	return false


func _schub_weiter(echt: float) -> void:
	if _schub < 0.0:
		return
	var d := _w("schub")
	_schub += echt
	var s := _schub_r * float(d["felder"]) / float(d["dauer"]) * Werte.ZELLE * echt
	ego._luft_schritt(Vector2(s.x, 0.0))
	ego._luft_schritt(Vector2(0.0, s.y))
	if _stoss_dash:
		_stoss_im_lauf()   # Schildstoß = Schub mit vorgehaltenem Schild – wer im Weg steht, wird weggepresst
	if _schub_bremse > 0.0:
		for g: Gegner in ego.spiel.ego_gegner():
			if is_instance_valid(g) and not g._tot and g.position.distance_to(ego._fuss2d()) <= Werte.ZELLE * 0.7:
				g.gebremst = maxf(g.gebremst, _schub_bremse)   # Gelspur
	if _schub >= float(d["dauer"]) * (1.25 if _stoss_dash else 1.0):
		_schub = -1.0
		if _stoss_dash:
			_stoss_dash = false
			_stoss_kegel()   # am Ende des Schubs: Kegel vor ihr
		if _schub_brand > 0.0:
			brand_bei(ego._fuss2d(), _schub_brand, float(_w("hand")["buendel_schaden"]) * _sf() * 0.3)   # Brandspur am Ziel


# ------------------------------------------------------------------ Ablauf

func weiter(echt: float, frei: bool) -> void:
	_schub_rest = maxf(0.0, _schub_rest - echt)
	_tele_rest = maxf(0.0, _tele_rest - echt)
	_nachladen = maxf(0.0, _nachladen - echt)
	_blitz = maxf(0.0, _blitz - echt)
	_rueck = maxf(0.0, _rueck - echt * 5.0)
	_sperre = maxf(0.0, _sperre - echt)
	_schild_rest = maxf(0.0, _schild_rest - echt)
	_takt_laser -= echt
	_schild_t = maxf(0.0, _schild_t - echt)   # Zeit um, Schild weg
	for w: String in cd.keys():
		cd[w] = maxf(0.0, float(cd[w]) - echt)
	# Wechselsperre, Heben der neuen Waffe, Nachladen je Waffe, Schild-Energie, Schildstoß
	_wechsel_rest = maxf(0.0, _wechsel_rest - echt)
	_wechsel_t = move_toward(_wechsel_t, 1.0, echt / float(_w("wechsel")["heben"]))
	for w: String in _w_laden.keys():
		if float(_w_laden[w]) > 0.0:
			_w_laden[w] = float(_w_laden[w]) - echt
			if float(_w_laden[w]) <= 0.0:
				_w_laden[w] = 0.0
				munition[w] = _magazin_voll(w)
	_stoss_rest = maxf(0.0, _stoss_rest - echt)
	_sh_sperre = maxf(0.0, _sh_sperre - echt)
	_sh_pause = maxf(0.0, _sh_pause - echt)
	if _sh_energie < 0.0:
		_sh_energie = _sh_max()
	_schild_hoch = waffe == "schildpistole" and _rechts and frei and _sh_sperre <= 0.0 and _sh_energie > 0.0 and _wechsel_t >= 1.0
	if not _schild_hoch and _sh_pause <= 0.0 and _sh_sperre <= 0.0:
		_sh_energie = minf(_sh_max(), _sh_energie + float(_w("schildpistole")["schild"]["laden"]) * echt)
	_sh_hoch_k = move_toward(_sh_hoch_k, 1.0 if (_schild_hoch or _stoss_dash) else 0.0, echt / 0.12)
	_schub_weiter(echt)
	ego.brakk.luft = ego.hoehe > ego._boden() + 0.3   # in der Luft: Fernkämpfer sehen sie
	if ego.brakk.luft and int(ego.spiel.phase) == 1:
		f().zaehle_zeit("luft_sek", echt)   # Sieg-Übersicht: Zeit in der Luft
	if waffe == "luftschlag" and not luftschlag_an():
		_wegstecken()
	glut_weiter(echt)
	_takt_l -= echt
	_takt_r -= echt
	if _mp_laden > 0.0:   # Magazin – Nachladen läuft
		_mp_laden -= echt
		if _mp_laden <= 0.0:
			_mp_laden = 0.0
			mp_kugeln = int(_w("mp")["magazin"])
	var holo_soll := 1.0 if Time.get_ticks_msec() - ring_wechsel_ms() < int(HOLO_SEK * 1000.0) else 0.0
	_holo = move_toward(_holo, holo_soll, echt / (0.36 if holo_soll > 0.0 else 0.45))
	var feuert_laser := false
	_mp_feuer_s = _mp_feuer_s + echt if (frei and waffe == "" and _links and not _rechts and _mp_laden <= 0.0) else 0.0   # Wirbelring
	if frei and _nachladen <= 0.0 and _wechsel_t >= 1.0:
		match waffe:
			"":
				# rechts halten = Laser (hat Vorrang), sonst links die MP im Takt
				if _rechts and _sperre <= 0.0:
					feuert_laser = true
					_laser()
				elif _links and _takt_l <= 0.0 and _mp_laden <= 0.0:
					_mp()
			"schrot":
				if _links and _takt_l <= 0.0 and not _laedt("schrot") and int(munition.get("schrot", 0)) > 0:
					_schrot(int(_w("schrot")["kugeln"]))
					_schuss_weg("schrot")
			"schildpistole":
				if _links and _takt_l <= 0.0 and not _laedt("schildpistole") and int(munition.get("schildpistole", 0)) > 0:
					_pistole()
			"luftschlag":
				if (_links or _rechts) and _takt_l <= 0.0:
					_granate()
	_laser_an = feuert_laser
	if not feuert_laser:
		_laser_ziel = null
	# wie lange sitzt der Laser auf demselben Ziel (Wirbel-, Ziel-, Brandring)
	# Ein freigegebenes Objekt ist in Godot 4 gleich null; „!= null“ davor würde die Prüfung nie greifen lassen.
	if not is_instance_valid(_laser_ziel):
		_laser_ziel = null
	if not is_instance_valid(_laser_auf_ziel):
		_laser_auf_ziel = null
	if feuert_laser and _laser_ziel != null and _laser_ziel == _laser_auf_ziel:
		_laser_auf += echt
	else:
		_laser_auf = 0.0
		_laser_auf_ziel = _laser_ziel
	_laser_brand -= echt
	_laser_schild -= echt
	_landung_weiter()
	_truppen_weiter(echt)
	if feuert_laser:
		_hitze += echt / _hitze_sek()   # 6 s Dauerfeuer, ab Stufe 5 8 s
		if _hitze >= 1.0:
			_hitze = 0.0
			_sperre = float(_w("hitze")["pause"])
			Ton.spiele(ego.spiel, "hit-thud", -8.0)
			ego.spiel.melde(tr("Überhitzt – %s s Pause.") % BrakkFortschritt._zahl(_w("hitze")["pause"]), 1.0)
	else:
		_hitze = maxf(0.0, _hitze - echt / _hitze_sek() * float(_w("hitze")["kuehl"]))   # kühlt doppelt so schnell
	_strahl_zeigen(waffe == "" and feuert_laser)
	if ego.schulter_an():
		if _schild_hoch:
			ego.schulter.feuer("schild", 4, 0.15, false)   # Schild hochgehalten
		if ego.hoehe > ego._boden() + 0.05 and not _fallen_lassen:
			ego.schulter.schleife("schweben")   # Schweben und Luftschlag: Düsen-Schleife, die Figur folgt der Höhe
	_geschosse_weiter(echt)
	_klaenge_weiter()


## Landung der Düsen – Brand- und Gelring.
func _landung_weiter() -> void:
	var luft := ego.brakk.luft
	if _war_luft and not luft:
		var p := ego._fuss2d()
		var w := spell_w("schweben", "lande_brand")
		if w > 0.0:
			brand_bei(p, w, float(_w("hand")["buendel_schaden"]) * _sf() * 0.3)
		w = spell_w("schweben", "lande_bremse")
		if w > 0.0:
			bremse_umkreis(p, 1.5, w)
	_war_luft = luft


## gehaltene Klänge – Laser-Schleife, solange er feuert; Düsen-Schleife (leise), solange sie steigt oder
## schwebt; Laden des Sondengewehrs vom Ladebeginn bis voll. Alle enden sofort mit der Aktion.
func _klaenge_weiter() -> void:
	var sp := ego.spiel
	Ton.halte(sp, "sonde_laser_schleife", _laser_an)
	Ton.halte(sp, "sonde_schweben_schleife", _schwebt_bild >= Engine.get_process_frames() - 1)


func _klaenge_aus() -> void:
	for k: String in ["sonde_laser_schleife", "sonde_schweben_schleife"]:
		Ton.halte(ego.spiel, k, false)


## Schaden-Bonus, solange der Schild hält (Zielring am Schild).
func _schild_bonus() -> float:
	return 1.0 + _schild_w("schaden_plus") / 100.0 if schild_an() else 1.0

func gefallen() -> void:
	ego.brakk.luft = false
	_links = false
	_rechts = false
	_laden = -1.0
	_fallen_lassen = false
	_laser_ziel = null
	_schild_t = 0.0
	_laser_an = false
	_schild_hoch = false
	_tele_vorschau = false
	_klaenge_aus()
	mp_kugeln = int(_w("mp")["magazin"])   # steht mit vollem Magazin wieder auf
	_mp_laden = 0.0
	if waffe == "luftschlag":
		_wegstecken()


func beenden() -> void:
	_klaenge_aus()
	for gs: Dictionary in _geschosse:
		(gs["knoten"] as Node).queue_free()
	_geschosse.clear()
	if _strahl != null:
		_strahl.queue_free()
	if _strahl_kern != null:
		_strahl_kern.queue_free()
	for m: MeshInstance3D in _laser_teile:
		if is_instance_valid(m):
			m.queue_free()
	_laser_teile.clear()
	if is_instance_valid(ego.brakk):
		ego.brakk.luft = false


func _zaehle(was: String) -> void:
	f().zaehler[was] = int(f().zaehler.get(was, 0)) + 1


func _sf() -> float:
	return f().schaden_faktor()


# ------------------------------------------------------------------ Hand

## Lichtgesten (Treppe, Holotor): in der Schulter aus der linken Hand der Figur.
func licht_hand3d(std: Vector3) -> Vector3:
	return ego.schulter.hand3d(0) if ego.schulter_an() else std


func _hand3d(links: bool) -> Vector3:
	if ego.schulter_an():
		return ego.schulter.hand3d(0 if links else 1)   # Schulter: Hand der Figur
	return ego.hd.kamera.global_position + ego._blick() * 0.5 + ego._rechts() * (-0.18 if links else 0.18) - Vector3(0, 0.15, 0)


## Erster Gegner auf der Linie ab `von` bis `weite` (Mauern halten auf): [Gegner, Abstand] oder [null, Ende]. Ohne
## Angabe wie EgoModus._schuss_strahl: Ego von der Kamera durchs Fadenkreuz, Schulter von der Hand zum Zielpunkt.
func _erster(weite: float, r: Vector3 = Vector3.ZERO, von: Vector3 = Vector3.INF) -> Array:
	if von == Vector3.INF:
		var sv := ego._schuss_strahl(1, weite, 0.36)
		von = sv[0]
		if r == Vector3.ZERO:
			r = sv[1]
	if r == Vector3.ZERO:
		r = ego._schuss_blick()
	var bis := ego._strahl_bis(von, r, weite)
	var bester: Gegner = null
	var beste := bis
	for g: Gegner in ego.spiel.ego_gegner():
		if not is_instance_valid(g) or g._tot:
			continue
		var c := ego._ziel_mitte(g)
		var t := (c - von).dot(r)
		if t <= 0.0 or t >= beste:
			continue
		if (von + r * t).distance_to(c) <= ego._ziel_radius(g, 0.36):
			beste = t
			bester = g
	return [bester, beste]


## Mündung der MP in 3D (aus dem Bild, sonst die alte Hand). B2: auch Sondengewehr und Luftschlag.
func _muendung3d() -> Vector3:
	if ego.schulter_an():
		return _hand3d(false)   # MP, Pistole und Granaten aus der rechten Hand
	var name := "mp" if waffe == "" else ("pistole" if waffe == "schildpistole" else waffe)
	return hbild.welt("muendung", _hand3d(false)) if hbild.gezeichnet() == name else _hand3d(false)


## Maschinenpistole – ein Schuss mit kleiner Streuung auf den ersten Gegner der Linie; Kern weiß,
## Schweif lila (mit Ring: halb in Ringfarbe). Trägt den aktiven Ring (Effekt und Schaden der Ringstufe).
func _mp() -> void:
	var d := _w("mp")
	# Vorgabe Paul: „Takt-/Wirbelring bei den Helden nicht über Hitze“ – Takt = MP schneller (und lädt schneller nach),
	# Wirbel = Dauerfeuer läuft an (bis ×anlauf nach 2 s)
	var anlauf := lerpf(1.0, float(ring_wert(ring(), "anlauf", 1.0)), clampf(_mp_feuer_s / 2.0, 0.0, 1.0))
	_takt_l = float(d["takt"]) * float(ring_wert(ring(), "takt", 1.0)) / anlauf
	var s := float(d["streuung"]) * (1.0 - grund_w("mp_streuung") / 100.0)   # Zielring – engere Streuung
	var weite := float(d["weite"])
	var sv := ego._schuss_strahl(1, weite, 0.36)
	var von: Vector3 = sv[0]
	var r := (sv[1] as Vector3).rotated(Vector3.UP, deg_to_rad(randf_range(-1.0, 1.0) * s)).rotated(ego._rechts(), deg_to_rad(randf_range(-1.0, 1.0) * s * 0.6))
	var e := _erster(weite, r, von)
	var ende := von + r * float(e[1])
	var schweif := LILA.lerp(ring_farbe(), 0.85) if ring() != "" else LILA   # Schüsse in der Ringfarbe
	ego.fx.schuss(_muendung3d(), ende, schweif, e[0] != null or float(e[1]) < weite - 0.01, Color.WHITE)
	if e[0] != null:
		var g: Gegner = e[0]
		var sch := float(d["schaden"]) * _sf() * float(ring_wert(ring(), "schaden", 1.0)) * _schild_bonus()
		var mk := grund_w("mp_mark")
		var sch1 := sch * (1.0 + mk / 100.0) if mk > 0.0 and g.markiert > 0.0 else sch   # Zielring – Markierte nehmen mehr
		trifft(g, sch1, "mp", ring())
		var gl := grund_w("mp_glut")
		if gl > 0.0:
			glut(g, sch1 * gl / 100.0, 2.0)   # Glutstrahlring – Nachglühen
		_signatur_treffer(ego._zu2d(ende), sch)
		if not is_instance_valid(g) or g._tot:
			ego._treffer_gefuehl(ende, true)
		# Durchschlagring – die Kugel geht durch weitere Gegner (Anteile je Ringstufe, wie bei Brakk)
		var weitere: Array = ring_wert(ring(), "weitere", [])
		if not weitere.is_empty():
			var t0 := float(e[1])
			var dahinter: Array = []
			for g2: Gegner in ego.spiel.ego_gegner():
				if not is_instance_valid(g2) or g2._tot or g2 == g:
					continue
				var c := ego._ziel_mitte(g2)
				var t := (c - von).dot(r)
				if t > t0 and t < weite and (von + r * t).distance_to(c) <= ego._ziel_radius(g2, 0.36):
					dahinter.append([t, g2])
			dahinter.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) < float(b[0]))
			var vorher := ende
			for i in mini(weitere.size(), dahinter.size()):
				var g2: Gegner = dahinter[i][1]
				var c2 := ego._ziel_mitte(g2)
				# Vorgabe Paul: „nur eine Lebensleiste“ – der Durchschuss sichtbar – Leuchtspur weiter bis zum nächsten Gegner, Funke
				ego.fx.schuss(vorher, c2, ring_farbe(), true, Color.WHITE)
				ego._funke(c2, 0.1, ring_farbe())
				vorher = c2
				var anteil := 1.0 if g2.markiert > 0.0 and syn("praezision") else float(weitere[i])   # Paar „Präzision“
				trifft(g2, sch * anteil, "mp", ring())
	hbild.schuss()
	if ego.schulter_an():
		ego.schulter.feuer("mp")   # ruhige Schleife, je Schuss nur Rückstoß
	_blitz = 0.05
	ego._kick += 0.009   # etwas mehr Rückstoß (härterer Schuss)
	klang("sonde_mp_schuss", "brakk-schuss-b", -6.0)   # je Schuss, Abstand ≥ 0,06 s (Ton.ABSTAND_JE)
	# Paar „Überdruck“ – angelaufen kostet jeder zweite Schuss keine Kugel
	_ueberdruck = not _ueberdruck if (_mp_feuer_s >= 2.0 and syn("ueberdruck")) else false
	if not _ueberdruck:
		mp_kugeln -= 1
	if mp_kugeln <= 0:
		mp_nachladen()


## Magazin leer – nachladen (Bilder 5–7, Klang „sonde_mp_nachladen“).
func mp_nachladen() -> void:
	if _mp_laden > 0.0 or mp_kugeln >= int(_w("mp")["magazin"]):
		return
	_mp_laden = float(_w("mp")["nachladen"]) * float(ring_wert(ring(), "takt", 1.0))   # Taktring lädt schneller
	_mp_laden_voll = _mp_laden
	klang("sonde_mp_nachladen")


## Laser (Rechtsklick halten) – setzt sich auf den ersten Gegner unter dem Fadenkreuz und folgt ihm,
## solange er sichtbar und in Weite ist; trifft im Takt. Ohne Ziel endet der Strahl an der Wand bzw. in der Weite.
func _laser() -> void:
	var d := _w("laser")
	var weite := float(d["weite"])
	if not _laser_haelt(_laser_ziel, weite):
		_laser_ziel = null
	if ego.schulter_an():
		ego.schulter.feuer("mp", 3, 0.15, false)   # Laser halten: MP-Streifen auf der Zielpose, Strahl aus der linken Hand
	if _laser_ziel == null:
		var sv := ego._schuss_strahl(0, weite, 0.36)
		var e := _erster(weite, sv[1], sv[0])
		_laser_ziel = e[0]
		_laser_ende = (sv[0] as Vector3) + (sv[1] as Vector3) * float(e[1])
	if _laser_ziel != null and is_instance_valid(_laser_ziel) and not _laser_ziel._tot:
		_laser_ende = _mitte3d(_laser_ziel)
	_strahl_bis = _laser_ende
	if _takt_laser > 0.0:
		return
	_takt_laser = float(d["takt"])
	if _laser_ziel != null and is_instance_valid(_laser_ziel):
		var g := _laser_ziel
		var sch := float(d["schaden"]) * _sf() * _schild_bonus() * (1.0 + grund_w("laser_schaden") / 100.0)
		sch *= lerpf(1.0, 1.0 + grund_w("laser_anlauf") / 100.0, clampf(_laser_auf / 3.0, 0.0, 1.0))   # Wirbelring
		trifft(g, sch, "laser_hand")
		_laser_ring(g, sch)
		if not is_instance_valid(g) or g._tot:
			ego._treffer_gefuehl(_laser_ende, true)
			_laser_ziel = null


## was der aktive Ring am Laser verändert (Werte.RING_GRUND sonde7).
func _laser_ring(g: Gegner, sch: float) -> void:
	if not is_instance_valid(g):
		return
	_laser_n += 1
	var r := ring()
	var du := grund_w("laser_durch")
	if du > 0.0 and not g._tot:
		var h := dahinter(g, ego._fuss2d())
		if h != null:
			if h.markiert > 0.0 and syn("praezision"):
				du = 100.0
			if _laser_n % 3 == 0:
				ego._strahl(_mitte3d(g), _mitte3d(h), ring_farbe())
			trifft(h, sch * du / 100.0, "laser_hand")
	if _laser_auf >= grund_w("laser_mark") and grund_w("laser_mark") > 0.0:
		markiere(g, 1.0)   # Zielring: nach 1 s markiert, solange er sitzt
	if r == "abpraller" and _laser_n % 10 == 0 and not g._tot:
		kette(g, 1, sch * 3.0)
	if r == "plasmagel" and not g._tot:
		g.gebremst = maxf(g.gebremst, 0.5)
	if r == "brandfeld" and _laser_brand <= 0.0:
		_laser_brand = 2.0
		brand_bei(g.position, 0.5, sch / float(_w("laser")["takt"]) * 0.2)
	var sw := grund_w("laser_schild")
	if sw > 0.0 and _laser_schild <= 0.0:
		_laser_schild = 1.0
		var jetzt := Time.get_ticks_msec()
		for e: Einheit in ego.ringwerk._truppen_um(g.position, 1.5):
			e.ring_schild = minf((e.ring_schild if jetzt < e.ring_schild_bis else 0.0) + sw, sw * 4.0)
			e.ring_schild_bis = jetzt + 2500
			ego.spiel.effekte.welle(e.position, Werte.ZELLE * 0.45, SCHILD_FARBE, "heil", 0.4)


## nach je N MP-Treffern eine Mini-Granate am Treffer.
func _signatur_treffer(p: Vector2, sch: float) -> void:
	if not signatur():
		return
	var d := RingSynergie.signatur_daten("sonde7")
	_sig_n += 1
	if _sig_n < int(d["jeder"]):
		return
	_sig_n = 0
	var rad := float(d["radius"]) * Werte.ZELLE
	ego.spiel.effekte.flaeche(p, rad, ring_farbe())
	ego.spiel.effekte.welle(p, rad, ring_farbe(), "funk", 0.35)
	ego.fx._einschlag(ego._zu3d(p, 0.4), ring_farbe(), 1.4)
	for g: Gegner in ego.spiel.ego_gegner().duplicate():
		if is_instance_valid(g) and not g._tot and not ego.spiel._geschuetzt(g) and g.position.distance_to(p) <= rad:
			trifft(g, sch * float(d["mal"]), "mp")
	klang("sonde_granate_einschlag", "hit-boom", -12.0)


## springt ein Blitz, bekommen Truppen um sie einen Schild.
func blitz_gesprungen(_von: Vector2) -> void:
	if not syn("blitzschild") or Time.get_ticks_msec() - _blitzschild_ms < 500:
		return
	_blitzschild_ms = Time.get_ticks_msec()
	var d := syn_d("blitzschild")
	var jetzt := Time.get_ticks_msec()
	for e: Einheit in ego.ringwerk._truppen_um(ego._fuss2d(), float(d["radius"])):
		e.ring_schild = maxf(e.ring_schild if jetzt < e.ring_schild_bis else 0.0, e.max_leben * float(d["anteil"]))
		e.ring_schild_bis = maxi(e.ring_schild_bis, jetzt + int(float(d["sek"]) * 1000.0))
		ego.spiel.effekte.welle(e.position, Werte.ZELLE * 0.5, ego._ring_farbe("abpraller"), "heil", 0.5)


## Truppen um Sonde 7 feuern schneller.
func truppen_takt(e: Einheit) -> float:
	var d := RingSynergie.truppen("sonde7")
	if d.is_empty() or e.position.distance_to(ego._fuss2d()) > float(d["radius"]) * Werte.ZELLE:
		return 1.0
	return 1.0 / (1.0 + float(d["takt"]))


## Technogunner um Sonde 7 bekommen alle paar Sekunden einen Schild.
func _truppen_weiter(echt: float) -> void:
	_truppen_t -= echt
	if _truppen_t > 0.0:
		return
	var d := RingSynergie.truppen("sonde7")
	_truppen_t = float(d.get("schild_sek", 5.0))
	var jetzt := Time.get_ticks_msec()
	for e: Einheit in ego.ringwerk._truppen_um(ego._fuss2d(), float(d["radius"])):
		if e.truppe_typ == str(d["schild_typ"]) and (e.ring_schild <= 0.0 or jetzt >= e.ring_schild_bis):
			e.ring_schild = e.max_leben * float(d["schild"])
			e.ring_schild_bis = jetzt + int(_truppen_t * 1000.0)


## Sitzt der Laser noch auf `g`? Lebt, ist in Weite, im Bild und nicht hinter einer Mauer.
func _laser_haelt(ziel: Variant, weite: float) -> bool:
	# Variant statt Object: schon die Übergabe eines freigegebenen Objekts an einen Object-Parameter ist ein Skriptfehler.
	if ziel == null or not is_instance_valid(ziel) or not (ziel is Gegner):
		return false
	var g := ziel as Gegner
	if g._tot or ego.spiel._geschuetzt(g):
		return false
	var von := ego.hd.kamera.global_position
	var c := _mitte3d(g)
	var dv := c - von
	var lang := dv.length()
	if lang > weite + 0.5 or lang < 0.05 or not ego.hd.kamera.is_position_in_frustum(c):
		return false
	return ego._strahl_bis(von, dv / lang, lang) >= lang - 0.35


# ------------------------------------------------------------------ Schild (7.12., Block B1)

func schild_an() -> bool:
	return _schild_t > 0.0 and _schild_hp > 0.0


## Ring-Wirkung am Schild mit dem Ring beim Auslösen.
func _schild_w(art: String) -> float:
	var e := Werte.ring_spell(ego.anfuehrer(), "schild", _schild_ring)
	if str(e.get("art", "")) != art:
		return 0.0
	return Werte.ring_spell_wert(e, _schild_st)


## E: Schild für Sonde 7 (fängt Schaden zuerst ab) und eigene Truppen im Umkreis.
func _schild() -> void:
	if _schild_rest > 0.0:
		ego.spiel.melde(tr("Schild wieder in %d s.") % ceili(_schild_rest), 1.2)
		return
	var d := _w("schild")
	_schild_ring = spell_ring()
	_schild_st = spell_ring_stufe()
	var mal := 1.0 + _schild_w("schild_plus") / 100.0
	var jetzt := Time.get_ticks_msec()
	_schild_max = float(d["selbst"]) * mal
	_schild_hp = _schild_max
	_schild_t = float(d["sek"])
	_schild_rest = float(d["abkling"]) * (1.0 - _schild_w("abkling") / 100.0)
	_schild_start = jetzt
	if ego.schulter_an():
		ego.schulter.aktion("schild", 0.7)
	var truppen := float(d["truppen"]) * mal
	for e: Einheit in ego.ringwerk._truppen_um(ego._fuss2d(), float(d["radius"])):
		e.ring_schild = maxf(e.ring_schild if jetzt < e.ring_schild_bis else 0.0, truppen)
		e.ring_schild_bis = maxi(e.ring_schild_bis, jetzt + int(_schild_t * 1000.0))   # Truppen: Echtzeit wie Einheit.ring_schild_bis
		ego.spiel.effekte.welle(e.position, Werte.ZELLE * 0.55, SCHILD_FARBE, "heil", 0.8)
	ego.spiel.effekte.welle(ego._fuss2d(), float(d["radius"]) * Werte.ZELLE, SCHILD_FARBE, "funk", 0.6)
	ego._fov_puls = maxf(ego._fov_puls, 3.0)
	_zaehle("schild")
	if Ton.da("sonde_schild_auf"):
		klang("sonde_schild_auf")
	else:
		Ton.spiele(ego.spiel, "schild_auf", 0.0, 0.0, "tc-arc")


## Treffer auf Sonde 7: der Schild nimmt den Verlust zuerst (BrakkWall.nach_treffer, vor „gefallen“).
func nach_treffer(k: Kommandant, verlust: float) -> void:
	if verlust > 0.0 and _schild_hoch:
		# Schild hoch (Rechtsklick mit Schild und Pistole) fängt „schutz“ % ab, solange Energie da ist
		var sd: Dictionary = _w("schildpistole")["schild"]
		var fang := minf(verlust * float(sd["schutz"]) / 100.0, _sh_energie)
		k.leben += fang
		verlust -= fang
		_sh_energie -= fang
		_sh_pause = float(sd["pause"])
		_sh_treffer = Time.get_ticks_msec()
		if _sh_energie <= 0.0:
			_sh_energie = 0.0
			_sh_sperre = float(sd["sperre"])
			_schild_hoch = false
			ego.spiel.melde(tr("Schild gebrochen – %s s.") % Sprache.komma(str(sd["sperre"])), 1.2)
			Ton.spiele(ego.spiel, "schild_bruch", 0.0, 0.0, "hit-boom")
		else:
			Ton.spiele(ego.spiel, "schild_treffer", -4.0, 0.0, "hit-thud")
	if verlust <= 0.0 or not schild_an():
		return
	var ab := minf(verlust, _schild_hp)
	k.leben += ab
	_schild_hp -= ab
	_schild_treffer = Time.get_ticks_msec()
	if _schild_hp <= 0.0:
		_schild_bruch()
	else:
		Ton.spiele(ego.spiel, "schild_treffer", 0.0, 0.0, "hit-thud")


## Schild durch Schaden gebrochen: Gel-Ring bremst, Sprung-Ring wirft einen Blitz.
func _schild_bruch() -> void:
	_schild_t = 0.0
	var d := _w("schild")
	var p := ego._fuss2d()
	ego.spiel.melde(tr("Schild gebrochen!"), 1.2)
	Ton.spiele(ego.spiel, "schild_bruch", 0.0, 0.0, "hit-thud")
	ego._trauma = minf(1.0, ego._trauma + 0.15)
	var w := _schild_w("bruch_bremse")
	if w > 0.0:
		bremse_umkreis(p, float(d["bruch_radius"]), w)
	w = _schild_w("bruch_blitz")
	if w > 0.0:
		var erstes: Gegner = ego.spiel.gegner_in_reichweite(p, 3.0 * Werte.ZELLE, true)
		if erstes != null:
			var s := float(d["blitz_schaden"]) * _sf()
			ego._strahl(ego._zu3d(p, 0.6), _mitte3d(erstes), SCHILD_FARBE)
			trifft(erstes, s, "schild")
			if is_instance_valid(erstes) and int(w) > 1:
				var vorher: String = ego.spiel.brakk_quelle
				ego.spiel.brakk_quelle = "schild"
				ego._brakk_sprung(erstes, int(w) - 1, s)
				ego.spiel.brakk_quelle = vorher


func _schiesse_geschoss(art: String, p: Vector3, v: Vector3, radius: float, farbe: Color) -> void:
	if art == "granate":
		_schiesse_granate(p, v, farbe)
		return
	var k: MeshInstance3D = null
	while k == null and not _kugeln_frei.is_empty():
		var alt: MeshInstance3D = _kugeln_frei.pop_back()
		if is_instance_valid(alt) and alt.get_parent() == ego.hd:
			k = alt
	if k == null:
		k = MeshInstance3D.new()
		k.mesh = SphereMesh.new()
		k.material_override = ego._leucht(farbe, 0.95, 3.0)
		ego.hd.add_child(k)
	var kugel := k.mesh as SphereMesh
	kugel.radius = radius
	kugel.height = radius * 2.0
	var km := k.material_override as StandardMaterial3D
	km.albedo_color = Color(farbe, 0.95)
	km.emission = farbe
	k.visible = true
	k.position = p
	_geschosse.append({"p": p, "v": v, "art": art, "knoten": k, "weg": 0.0, "farbe": farbe})


## Verbrauchte Leuchtkugeln bleiben versteckt liegen und werden beim nächsten Schuss neu eingestellt.
const KUGEL_VORRAT := 32
var _kugeln_frei: Array[MeshInstance3D] = []


## Vorgabe Paul: „Projektile des Granatwerfers nachziehen“ – Granate als kleiner Körper – dunkle Hülle, leuchtender
## Kern und ein Leuchtband in der Ringfarbe, dreht sich im Flug um die Längsachse und zeigt in Flugrichtung;
## dahinter eine doppelte Leuchtspur und ab und zu ein Funke.
func _schiesse_granate(p: Vector3, v: Vector3, farbe: Color) -> void:
	var teile := Granate.koerper(ego, farbe)
	var wurzel: Node3D = teile[0]
	var dreh: Node3D = teile[1]
	ego.hd.add_child(wurzel)
	wurzel.position = p
	_geschosse.append({"p": p, "v": v, "art": "granate", "knoten": wurzel, "dreh": dreh, "weg": 0.0, "farbe": farbe, "funke": 0.0})


func _geschosse_weiter(dt: float) -> void:
	var noch: Array = []
	for gs: Dictionary in _geschosse:
		var platzt := false
		var schritte := maxi(1, ceili((gs["v"] as Vector3).length() * dt / 0.08))
		for i in schritte:
			var alt: Vector3 = gs["p"]
			if str(gs["art"]) == "granate":
				gs["v"] = (gs["v"] as Vector3) - Vector3(0, GRANATE_SCHWERE * dt / float(schritte), 0)
				if i == 0:
					_granate_lenken(gs, dt)   # Zielring
			var neu: Vector3 = alt + (gs["v"] as Vector3) * dt / float(schritte)
			gs["weg"] = float(gs["weg"]) + alt.distance_to(neu)
			var z := Vector2i(floori(neu.x), floori(neu.z))
			var mauer := ego.hd.ist_hoch(z) and neu.y <= ego.hd.H and not (ego.brakk.oben and z == ego.karte.zelle_bei(ego._fuss2d()))
			if mauer and str(gs["art"]) == "granate" and spell_hat("luftschlag", "durch_wall") and neu.y > 0.1:
				mauer = false   # Durchschlagring – Granaten fliegen durch Erdwälle
			var schild: bool = not ego.spiel.endkampf and neu.x < float(Werte.ZONE_SPALTEN)
			if neu.y <= 0.02 or mauer or schild or float(gs["weg"]) > 20.0 or _gegner_bei(neu) != null:
				gs["p"] = alt if mauer else neu
				platzt = true
				break
			gs["p"] = neu
		if str(gs["art"]) == "granate" and HeldWaffenbild.da("luftschlag"):
			Granate.spur(ego, gs, dt)   # Leuchtspur hinter der Granate (doppelt: Saum + heller Kern)
		(gs["knoten"] as Node3D).position = gs["p"]
		if gs.has("dreh"):
			var vv: Vector3 = gs["v"]
			if vv.length() > 0.01:
				(gs["knoten"] as Node3D).look_at(gs["p"] + vv, Vector3.UP if absf(vv.normalized().y) < 0.98 else Vector3.RIGHT)
			(gs["dreh"] as Node3D).rotate_z(dt * 14.0)
		if platzt:
			_platzt(gs)
			var kn: Node = gs["knoten"]
			if kn is MeshInstance3D and str(gs["art"]) != "granate" and _kugeln_frei.size() < KUGEL_VORRAT:
				(kn as MeshInstance3D).visible = false
				_kugeln_frei.append(kn)
			else:
				kn.queue_free()
		else:
			noch.append(gs)
	_geschosse = noch


## die Granate lenkt waagerecht leicht zum nächsten Markierten.
func _granate_lenken(gs: Dictionary, dt: float) -> void:
	var w := spell_w("luftschlag", "lenken")
	if w <= 0.0:
		return
	var p := ego._zu2d(gs["p"])
	var bester: Gegner = null
	var beste := w * Werte.ZELLE
	for g: Gegner in ego.spiel.ego_gegner():
		if is_instance_valid(g) and not g._tot and g.markiert > 0.0 and g.position.distance_to(p) < beste:
			beste = g.position.distance_to(p)
			bester = g
	if bester == null:
		return
	var v: Vector3 = gs["v"]
	var waag := Vector2(v.x, v.z)
	var soll := (bester.position - p).normalized() * waag.length()
	waag = waag.lerp(soll, clampf(dt * 4.0, 0.0, 1.0))
	gs["v"] = Vector3(waag.x, v.y, waag.y)


func _gegner_bei(p: Vector3) -> Gegner:
	for g: Gegner in ego.spiel.ego_gegner():
		if not is_instance_valid(g) or g._tot:
			continue
		var c := ego._ziel_mitte(g)
		if c.distance_to(p) <= ego._ziel_radius(g, 0.4):
			return g
	return null


func _platzt(gs: Dictionary) -> void:
	var p3: Vector3 = gs["p"]
	var p := ego._zu2d(p3)
	var schaden := 0.0
	var radius := 0.0
	var quelle := str(gs["art"])
	var mit_ring := ""
	var d2 := _w("luftschlag")   # nur noch Granaten (das Energiebündel ist weg)
	radius = float(d2["radius"]) * Werte.ZELLE * (1.0 + spell_w("luftschlag", "flaeche") / 100.0)   # Glutstrahlring
	schaden = float(d2["schaden"]) * _sf()
	quelle = "luftschlag"
	ego._trauma = minf(1.0, ego._trauma + 0.2)
	klang("sonde_granate_einschlag", "hit-boom", -6.0)
	ego.spiel.effekte.flaeche(p, radius, ring_farbe())
	ego._funke(p3, 0.2 if quelle == "luftschlag" else 0.12, ring_farbe())
	var kill := false
	var n := 0
	for g: Gegner in ego.spiel.ego_gegner().duplicate():
		if not is_instance_valid(g) or g._tot or ego.spiel._geschuetzt(g) or g.position.distance_to(p) > radius:
			continue
		if quelle == "luftschlag":
			_waffen_treffer(g, schaden, quelle)   # Ring-Wirkung am Luftschlag
		else:
			trifft(g, schaden, quelle, mit_ring)
		n += 1
		kill = kill or g._tot
	if n > 0:
		ego._treffer_gefuehl(p3, kill)
	if quelle == "luftschlag":
		var br := spell_w("luftschlag", "treffer_brand")   # Brand-Ring
		if br > 0.0:
			brand_bei(p, br, schaden * 0.25)
		if syn("dampf"):
			var dd := syn_d("dampf")   # Paar „Dampf“ – Dampfwolke: bremst und brennt
			pfuetze(p, float(dd["radius"]), 2.5, float(dd["bremse"]), schaden * float(dd["brand_anteil"]), Color("e8f4ff"))
		var na := spell_w("luftschlag", "nachschlag")   # Sprung-Ring: zweiter Einschlag dahinter
		var v: Vector3 = gs["v"]
		if na > 0.0 and Vector2(v.x, v.z).length() > 0.01:
			var p2 := p + Vector2(v.x, v.z).normalized() * Werte.ZELLE
			ego.spiel.effekte.flaeche(p2, radius * 0.7, ring_farbe())
			for g: Gegner in ego.spiel.ego_gegner().duplicate():
				if is_instance_valid(g) and not g._tot and not ego.spiel._geschuetzt(g) and g.position.distance_to(p2) <= radius * 0.7:
					_waffen_treffer(g, schaden * na / 100.0, quelle)


## Laser (7.12., B1: dick, aus der MP-Mündung): Saum in Ringfarbe und weißer Kern, jedes Bild neu ausgerichtet.
## Vorgabe Paul: „Rechtsklick-Animation und Projektil anpassen“ – Laser als Pixel-Strahl wie Brakks Ladestrahl – Saum in
## Ringfarbe (atmet), weißer Kern, Lichtpunkte, die zur Mündung hin- und zum Ziel laufen, Funken und Glut am Treffpunkt.
## Vorher zwei Kästen (BoxMesh), die als harter Balken im Bild standen.
var _laser_teile: Array[MeshInstance3D] = []
var _laser_funke := 0.0


func _strahl_zeigen(an: bool) -> void:
	if _laser_teile.is_empty():
		var fx := ego.fx
		_laser_teile.append(fx._quad(fx._streifen(), Color.WHITE, Vector2(1, 1), false))   # Saum
		_laser_teile.append(fx._quad(fx._streifen(), Color.WHITE, Vector2(1, 1), false))   # Kern
		for i in 4:
			_laser_teile.append(fx._quad(fx._funke(), Color.WHITE, Vector2(3, 3) * BrakkFx.PIXEL * 1.4, true))   # Lichtpunkte
		_laser_teile.append(fx._quad(fx._blitz(), Color.WHITE, Vector2(12, 12) * BrakkFx.PIXEL * 1.2, true))   # Glut am Ende
		(_laser_teile[6].material_override as StandardMaterial3D).uv1_scale = Vector3(0.25, 1, 1)
	for m: MeshInstance3D in _laser_teile:
		m.visible = an
	if not an:
		_strahl_an = false
		return
	_strahl_an = true
	var jetzt := Time.get_ticks_msec() / 1000.0
	var farbe := ring_farbe()
	var a := _hand3d(true) if ego.schulter_an() else _muendung3d()
	var b := _strahl_bis
	var atem := 0.5 + 0.5 * sin(jetzt * 26.0)
	var heiss := clampf((_hitze - 0.6) / 0.4, 0.0, 1.0)   # kurz vor dem Überhitzen wird er unruhig und rötlich
	var saum := farbe.lerp(Color(1.0, 0.45, 0.3), heiss)
	ego.fx._richte(_laser_teile[0], a, b, 0.07 + 0.025 * atem + 0.02 * heiss * randf())
	(_laser_teile[0].material_override as StandardMaterial3D).albedo_color = Color(saum, 0.75)
	ego.fx._richte(_laser_teile[1], a, b, 0.022 + 0.008 * atem)
	(_laser_teile[1].material_override as StandardMaterial3D).albedo_color = Color(1, 1, 1, 0.95)
	for i in 4:
		var k := fmod(jetzt * 2.6 + i * 0.25, 1.0)
		_laser_teile[2 + i].global_position = a.lerp(b, k)
		(_laser_teile[2 + i].material_override as StandardMaterial3D).albedo_color = Color(saum.lightened(0.5), 1.0 - k * 0.6)
	_laser_teile[6].global_position = b + (ego.hd.kamera.global_position - b).normalized() * 0.12
	_laser_teile[6].scale = Vector3.ONE * (0.8 + 0.5 * atem)
	(_laser_teile[6].material_override as StandardMaterial3D).albedo_color = Color(saum.lightened(0.3), 0.9)
	_laser_funke -= get_physics_dt_echt()
	if _laser_funke <= 0.0:
		_laser_funke = 0.09
		ego.fx._einschlag(b, saum, 0.6, "einschlag" if _laser_ziel != null else "funken")


func get_physics_dt_echt() -> float:
	return 1.0 / maxf(1.0, float(Engine.get_frames_per_second()))


# ------------------------------------------------------------------ Waffen

func _rechts_druck() -> void:
	if _nachladen > 0.0:
		return
	match waffe:
		"schrot":
			if not _laedt("schrot") and int(munition.get("schrot", 0)) > 0 and _wechsel_t >= 1.0:
				_schrot_alles()
		"luftschlag":
			if _takt_l <= 0.0:
				_granate()


## Schrotflinte: `kugeln` Kugeln im Fächer, kurz und breit.
func _schrot(kugeln: int) -> void:
	var d := _w("schrot")
	_takt_l = float(d["takt"])
	_rueck = 1.0
	_blitz = 0.08
	var sv := ego._schuss_strahl(1, float(d["weite"]), 0.36)
	var von: Vector3 = sv[0]
	var blick: Vector3 = sv[1]
	var muendung := hbild.welt("muendung", _hand3d(false)) if hbild.gezeichnet().begins_with("schrot") and not ego.schulter_an() else _hand3d(false)
	if ego.schulter_an():
		ego.schulter.aktion("schrot", 0.55)   # Einzelschuss mit Wucht: einmal ganz
	var getroffen := 0
	var streu := float(d["streuung"]) * (1.0 - spell_w("schrot", "streuung") / 100.0)   # Ziel-Ring
	var brand := spell_w("schrot", "treffer_brand")
	var warm := Color("ffb070").lerp(ring_farbe(), 0.85) if ring() != "" else Color("ffb070")
	ego.fx.muendung(muendung, warm.lightened(0.3), float(d["blitz_gross"]))
	for i in kugeln:
		var r := blick.rotated(Vector3.UP, deg_to_rad(randf_range(-1.0, 1.0) * streu)).rotated(ego._rechts(), deg_to_rad(randf_range(-0.4, 0.4) * streu))
		var e := _erster(float(d["weite"]), r, von)
		# Vorgabe Paul: „Schrotschüsse unsauber“ – je Kugel ein kurzer heller Leuchtsplitter, der im Fächer fliegt (fx.schuss
		# wie bei der MP, Kopf weiß, Schweif warm bzw. Ringfarbe), statt starrer Linien von der Mündung bis ans Ziel
		var ende := von + r * float(e[1])
		var start := muendung + (ende - muendung).normalized() * randf_range(0.0, 0.25)
		if i < 16:   # beim Magazin-Dump nicht 64 Splitter
			ego.fx.kugel(start, ende, warm, e[0] != null and i % 2 == 0, Color("fff4e0"), float(d["kugel_tempo"]) * randf_range(0.85, 1.15),
				float(d["kugel_schweif"]), float(d["kugel_gross"]))
		if e[0] != null:
			if brand > 0.0 and getroffen == 0:
				brand_bei((e[0] as Gegner).position, brand, float(d["schaden"]) * _sf())   # Brand-Ring
			_waffen_treffer(e[0], float(d["schaden"]) * _sf(), "schrot")
			getroffen += 1
	ego._kick += float(d["kick"])
	ego._trauma = minf(1.0, ego._trauma + float(d["trauma"]))
	hbild.schuss()   # Schuss-, Rückstoß-, Rauch- und Nachladebilder
	klang("sonde_schrot", "hit-pboom", -6.0)


## Rechts: das ganze Magazin auf einmal, Rückstoß nach hinten oben – genau eine Mauerhöhe, ohne Akku. Danach Nachladen.
func _schrot_alles() -> void:
	var d := _w("schrot")
	_schrot(int(munition.get("schrot", 0)) * int(d["kugeln"]))
	ego.steig = sqrt(2.0 * EgoModus.SCHWERE * ego.hd.H)   # genau eine Mauerhöhe
	ego.hoehe = maxf(ego.hoehe, ego._boden() + 0.01)
	ego._flug = -Vector2(ego._vorne().x, ego._vorne().z).normalized() * 4.0
	_fallen_lassen = true   # der Sprung folgt der Schwere, nicht dem Schweben
	ego._trauma = minf(1.0, ego._trauma + 0.5)
	ego._kick += 0.12
	_zaehle("schrot_alles")
	_schuss_weg("schrot", int(munition.get("schrot", 0)))   # leer – lädt von selbst nach


## Energie des hochgehaltenen Schilds (Schutz-Ring: mehr).
func _sh_max() -> float:
	return float(_w("schildpistole")["schild"]["energie"]) * (1.0 + spell_w("schildpistole", "schild_plus") / 100.0)


## Handpistole – ein präziser Einzelschuss auf den ersten Gegner der Linie (Kern weiß, Schweif cyan).
func _pistole() -> void:
	var d := _w("schildpistole")
	_takt_l = float(d["takt"])
	var s := float(d["streuung"])
	var weite := float(d["weite"])
	var sv := ego._schuss_strahl(1, weite, 0.36)
	var von: Vector3 = sv[0]
	var r := (sv[1] as Vector3).rotated(Vector3.UP, deg_to_rad(randf_range(-1.0, 1.0) * s)).rotated(ego._rechts(), deg_to_rad(randf_range(-1.0, 1.0) * s * 0.6))
	var e := _erster(weite, r, von)
	var ende := von + r * float(e[1])
	if ego.schulter_an():
		ego.schulter.feuer("schild", 4)   # Pistole hinter dem Schild: Schildpose, je Schuss Rückstoß
	ego.fx.schuss(_muendung3d(), ende, SCHILD_FARBE.lerp(ring_farbe(), 0.85) if ring() != "" else SCHILD_FARBE, e[0] != null or float(e[1]) < weite - 0.01, Color.WHITE)
	var schaden := float(d["schaden"]) * _sf() * _schild_bonus()
	var getroffen: Gegner = null
	if e[0] != null:
		var g: Gegner = e[0]
		getroffen = g
		_waffen_treffer(g, schaden, "schildpistole")
		if not is_instance_valid(g) or g._tot:
			ego._treffer_gefuehl(ende, true)
	# Plasmakugel – platzt am Ziel oder an der Wand, trifft alle anderen in der Fläche anteilig
	if e[0] != null or float(e[1]) < weite - 0.01:
		var mitte := ego._zu2d(ende)
		var rad := float(d["flaeche"]) * Werte.ZELLE
		for g2: Gegner in ego.spiel.ego_gegner():
			if not is_instance_valid(g2) or g2._tot or g2 == getroffen or g2.position.distance_to(mitte) > rad:
				continue
			_waffen_treffer(g2, schaden * float(d["flaeche_anteil"]), "schildpistole")
		ego.fx._einschlag(ende, SCHILD_FARBE.lerp(ring_farbe(), 0.85) if ring() != "" else SCHILD_FARBE, 1.8)
		ego.spiel.effekte.welle(mitte, rad, SCHILD_FARBE.lerp(ring_farbe(), 0.85) if ring() != "" else SCHILD_FARBE, "funk", 0.3)
	hbild.schuss()
	_blitz = 0.05
	ego._kick += 0.012
	klang("sonde_mp_schuss", "brakk-schuss-b", -4.0)
	_schuss_weg("schildpistole")


## Schildstoß (Shift mit Schild und Pistole) wie der Schildträger – Gegner im Kegel vor Sonde 7 nehmen
## Schaden, werden zurückgepresst und kurz festgehalten; Große und Eliten nur Schaden. Ring: Bremse, Glut, Blitz, Markieren.
func _schildstoss() -> void:
	var d: Dictionary = _w("schildpistole")["stoss"]
	if _stoss_rest > 0.0:
		ego.spiel.melde(tr("Schildstoß wieder in %d s.") % ceili(_stoss_rest), 0.8)
		return
	if _sh_sperre > 0.0:
		ego.spiel.melde(tr("Schild gebrochen."), 0.8)
		return
	# mit dem Schub kombiniert – Sonde 7 stürmt mit vorgehaltenem Schild nach vorn (ohne Akku), presst weg,
	# wer im Weg steht, und am Ende alle im Kegel vor ihr
	_stoss_schon.clear()
	_stoss_dash = true
	_schub = 0.0
	_schub_r = Vector2(ego._vorne().x, ego._vorne().z).normalized()
	_stoss_rest = float(d["abkling"]) * (1.0 - spell_w("schildpistole", "abkling") / 100.0)
	_stoss_ms = Time.get_ticks_msec()
	ego._fov_puls = maxf(ego._fov_puls, 7.0)
	ego._kick += 0.03
	_zaehle("schildstoss")
	klang("sonde_schub", "tc-arc", -8.0)


## Während des Stoß-Schubs: Gegner direkt vor ihr (0,8 Felder) werden einmal getroffen und weggepresst.
func _stoss_im_lauf() -> void:
	var d: Dictionary = _w("schildpistole")["stoss"]
	var von := ego._fuss2d()
	for g: Gegner in ego.spiel.ego_gegner().duplicate():
		if not is_instance_valid(g) or g._tot or ego.spiel._geschuetzt(g) or _stoss_schon.has(g):
			continue
		var rel := g.position - von
		if rel.length() <= Werte.ZELLE * 0.8 and (rel.length() < Werte.ZELLE * 0.3 or absf(_schub_r.angle_to(rel)) < PI * 0.45):
			_stoss_treffer(g, von, d)


## Am Ende des Stoß-Schubs: Kegel vor ihr („weite“, „winkel“).
func _stoss_kegel() -> void:
	var d: Dictionary = _w("schildpistole")["stoss"]
	var von := ego._fuss2d()
	var vor := Vector2(ego._vorne().x, ego._vorne().z).normalized()
	var weite := float(d["weite"]) * Werte.ZELLE
	var halb := deg_to_rad(float(d["winkel"]) / 2.0)
	for g: Gegner in ego.spiel.ego_gegner().duplicate():
		if not is_instance_valid(g) or g._tot or ego.spiel._geschuetzt(g) or _stoss_schon.has(g):
			continue
		var rel := g.position - von
		if rel.length() > weite or (rel.length() > Werte.ZELLE * 0.4 and absf(vor.angle_to(rel)) > halb):
			continue
		_stoss_treffer(g, von, d)
	var bl := spell_w("schildpistole", "blitz")
	var erste: Array = _stoss_schon.keys().filter(func(x: Variant) -> bool: return is_instance_valid(x) and not (x as Gegner)._tot)
	if bl > 0.0 and not erste.is_empty():
		kette(erste[0], int(bl), float(d["schaden"]) * _sf() * 0.3)
	_stoss_ms = Time.get_ticks_msec()
	ego.spiel.effekte.welle(von + vor * weite * 0.55, weite * 0.6, SCHILD_FARBE, "funk", 0.35)
	ego._kick += 0.05
	ego._fov_puls = maxf(ego._fov_puls, 5.0)
	ego._trauma = minf(1.0, ego._trauma + (0.25 if not _stoss_schon.is_empty() else 0.1))
	Ton.spiele(ego.spiel, "schild_treffer", 0.0, 0.0, "hit-thud")
	if not _stoss_schon.is_empty():
		klang("sonde_schrot", "hit-pboom", -10.0)


func _stoss_treffer(g: Gegner, von: Vector2, d: Dictionary) -> void:
	_stoss_schon[g] = true
	_waffen_treffer(g, float(d["schaden"]) * _sf(), "schildstoss")
	if not is_instance_valid(g) or g._tot:
		return
	if FigurKit.stossbar(g):
		_presse(g, von, float(d["stoss"]) * Werte.ZELLE)
		g.betaeubt = maxf(g.betaeubt, float(d["betaeubt"]))
	var mk := spell_w("schildpistole", "markieren")
	if mk > 0.0:
		if g.markiert <= 0.0 or g.markiert_brakk:
			g.markier_faktor = float(_w("teleport")["mark_bonus"])
			g.markiert_brakk = false
		g.markiert = maxf(g.markiert, mk)
	ego.spiel.effekte.welle(g.position, Werte.ZELLE * 0.35, SCHILD_FARBE, "funk", 0.25)


## Gegner von `von` wegpressen, höchstens bis vor ein Hindernis (wie FigurKit.stosse).
func _presse(g: Gegner, von: Vector2, weite: float) -> void:
	var richtung := (g.position - von).normalized()
	if richtung == Vector2.ZERO:
		richtung = Vector2(ego._vorne().x, ego._vorne().z).normalized()
	var ziel := g.position
	var s := 0.0
	while s < weite:
		s = minf(weite, s + 4.0)
		var neu := g.position + richtung * s
		if not ego.karte.ist_begehbar(ego.karte.zelle_bei(neu)):
			break
		ziel = neu
	if ziel != g.position:
		g.position = ziel
		g.plane_neu()


## Luftschlag: Granate im Bogen, hoher Flächenschaden in Ringfarbe.
func _granate() -> void:
	var d := _w("luftschlag")
	_takt_l = float(d["takt"])
	var blick: Vector3 = ego._schuss_strahl(1, 12.0, 0.12)[1]
	_schiesse_geschoss("granate", _muendung3d(), (blick + Vector3(0, 0.15, 0)).normalized() * float(d["tempo"]), 0.12, ring_farbe())
	if ego.schulter_an():
		ego.schulter.aktion("schrot", 0.45)   # Granatwerfer: Einzelschuss mit Wucht
	_rueck = 1.0
	_blitz = 0.08
	ego._kick += 0.05
	ego._trauma = minf(1.0, ego._trauma + 0.08)   # Vorgabe Paul: „mehr knallen“ – jeder Abschuss rüttelt
	klang("sonde_granatwerfer", "hit-thud", -4.0)
	hbild.schuss()   # jede Granate = Schussbild + Rückstoß
	_verbrauche()


# ------------------------------------------------------------------ Oberfläche

func tempo_faktor() -> float:
	return float(_w("schildpistole")["schild"]["tempo"]) if _schild_hoch else 1.0   # Schild hoch = langsamer


func hinweis() -> String:
	if _nachladen > 0.0:
		return tr("Nachladen %.1f s") % _nachladen
	if waffe == "" and _mp_laden > 0.0:
		return tr("MP lädt nach")
	if waffe in ["schrot", "schildpistole"] and _laedt(waffe):
		return tr("Nachladen %.1f s") % float(_w_laden[waffe])
	return ""


func male_waffen(g: Vector2, wpx: float) -> void:
	# MP und Schrotflinte als Bild (HeldWaffenbild); fehlt es, die Platzhalter wie bisher
	if waffe == "" and HeldWaffenbild.da("mp"):
		_male_mp(g, wpx)
		return
	if waffe == "schrot" and (HeldWaffenbild.da(SCHROT_BILD) or HeldWaffenbild.da("schrot")):
		_male_schrot(g, wpx)
		_male_holo(g, hbild.px(wpx))
		return
	if waffe == "schildpistole" and HeldWaffenbild.da("pistole"):
		_male_schildpistole(g, wpx)   # Schild links, Pistole rechts
		return
	if waffe == "luftschlag" and HeldWaffenbild.da("luftschlag"):
		_male_luftschlag(g, wpx)
		_male_holo(g, hbild.px(wpx))
		return
	var bild := ego._bild
	var wipp := Vector2(cos(ego._gang * 0.5) * 3.0, absf(sin(ego._gang * 0.5)) * 4.0) if ego._geht else Vector2.ZERO
	var schwank := (ego._sway + Vector2(0, 7.0 * ego._delle) + ego.lebendig.hand()) * wpx
	if waffe == "":
		# Hand: zwei Handschuhe mit Emitter – links der Farblaser, rechts das Energiebündel (Platzhalter aus Code)
		var tex: Texture2D = _waffenbild("")
		var ts := Vector2(tex.get_size()) * wpx * 1.2
		var farbe := ring_farbe()
		for seite: int in [-1, 1]:
			var x := g.x * (0.22 if seite < 0 else 0.78) - ts.x * 0.5
			var rueck := _rueck if seite > 0 else (0.25 if _laser_an else 0.0)
			var pos := Vector2(x, g.y - ts.y + 8.0 * wpx) + Vector2(wipp.x * seite, wipp.y) + schwank + Vector2(0, rueck * 6.0) * wpx
			bild.draw_set_transform(pos.round() + Vector2(ts.x * 0.5, 0), 0.0, Vector2(float(seite), 1.0))
			bild.draw_texture_rect(tex, Rect2(Vector2(-ts.x * 0.5, 0), ts), false)
			bild.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
			var mund := pos + Vector2(ts.x * 0.5, 6.0 * wpx)
			if seite < 0:
				var heiss := _sperre > 0.0
				bild.draw_circle(mund, (3.0 + 2.0 * _hitze) * wpx, Color(1.0, 0.3, 0.2, 0.8) if heiss else Color(farbe, 0.7))
				_hitze_balken(Vector2(pos.x + ts.x * 0.5, pos.y - 5.0 * wpx), ts.x * 0.8, wpx)   # Hitze an der Waffe
			else:
				var puls := 0.7 + 0.3 * sin(Time.get_ticks_msec() / 90.0)
				var bereit := clampf(1.0 - _takt_l / float(_w("mp")["takt"]), 0.0, 1.0)
				bild.draw_circle(mund, (2.0 + 4.0 * bereit * puls) * wpx, Color(farbe, 0.35 + 0.4 * bereit))
				bild.draw_circle(mund, 1.5 * wpx, Color.WHITE)
				if _blitz > 0.0:
					ego._muendungsblitz(mund, wpx, farbe)
		return
	var tex2: Texture2D = _waffenbild(waffe)
	var ts2 := Vector2(tex2.get_size()) * wpx * 1.4
	var pos2 := Vector2(g.x * 0.66 - ts2.x * 0.5, g.y - ts2.y + 6.0 * wpx) + wipp + schwank + Vector2(_rueck * 3.0, _rueck * 8.0) * wpx
	bild.draw_texture_rect(tex2, Rect2(pos2.round(), ts2), false)
	var mund2 := pos2 + Vector2(ts2.x * 0.5, 3.0 * wpx)
	bild.draw_circle(mund2, 2.0 * wpx, Color(ring_farbe(), 0.6))
	if _blitz > 0.0:
		ego._muendungsblitz(mund2, wpx, ring_farbe())


## MP – 0 Ruhe · 1 Schuss · 2–4 Rückstoß · 5–7 Nachladen · 8 Laser. Mündungslicht aus Code,
## Hitzebalken über der Mündung. 8.12. (Paul): Nachladen mit Magazin (die MP sackt weg und kommt wieder), Zähler an der
## Waffe; beim Ringwechsel senkt sie sich nach rechts, der linke Handschuh hebt sich mit dem Holo-Ring.
func _male_mp(g: Vector2, wpx: float) -> void:
	var p := hbild.px(wpx)
	var takt := float(_w("mp")["takt"])
	var t := hbild.seit_schuss()
	var nr := 0
	var extra := Vector2.ZERO
	var hw := UiBewegung.weich(_holo)
	if _laser_an:
		nr = 8
		extra = Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)) * 0.35   # der Laser zittert in der Hand
	elif _mp_laden > 0.0:
		var k := 1.0 - _mp_laden / maxf(0.01, _mp_laden_voll)
		nr = 5 if k < 0.3 else (6 if k < 0.65 else 7)
		extra = Vector2(6.0, 22.0) * sin(clampf(k, 0.0, 1.0) * PI)
	elif t < takt:
		nr = 1 if t < takt * 0.3 else 2 + mini(2, int((t / takt - 0.3) / 0.7 * 3.0))
	# beim Ringwechsel zieht Sonde 7 die Pistole – die MP gleitet zuerst nach rechts unten aus dem Bild,
	# dann kommt die Pistole von unten herein (links der Handschuh mit dem Holo-Ring); zurück in umgekehrter Folge
	var mp_weg := clampf(hw * 2.0, 0.0, 1.0)
	var pist_da := clampf(hw * 2.0 - 1.0, 0.0, 1.0)
	if hw > 0.0 and HeldWaffenbild.da("pistole"):
		extra += Vector2(40.0, 120.0) * UiBewegung.weich(mp_weg)
	else:
		extra += Vector2(26.0, 46.0) * hw
	extra += _wechsel_versatz()
	if pist_da > 0.0 and HeldWaffenbild.da("pistole"):
		hbild.zeichne("pistole", 0, g, p, 0.0, Vector2(12.0, 80.0) * (1.0 - UiBewegung.weich(pist_da)))
		_male_holo(g, p)
		return
	hbild.zeichne("mp", nr, g, p, hbild.rueck(takt) * 0.6, extra)
	# die Lichtschlitze erlöschen mit dem Magazin; beim Nachladen sackt die MP weg, die Schlitze sind dunkel
	# und laufen von unten nach oben wieder voll (die neue Zelle lädt)
	var leer := Color("2a2238")
	if _mp_laden > 0.0:
		var kl := clampf(1.0 - _mp_laden / maxf(0.01, _mp_laden_voll), 0.0, 1.0)
		hbild.fuellung(nr, clampf((kl - 0.25) / 0.7, 0.0, 1.0), leer)
	else:
		hbild.fuellung(nr, float(mp_kugeln) / float(_w("mp")["magazin"]), leer)
	# Vorgabe Paul: „Überhitzung in die Waffe integriert“ – die Lichtleisten glühen beim Laser von Cyan über Orange nach Rot,
	# überhitzt blinken sie rot und aus der Mündung steigt Dampf
	if _hitze > 0.05 or _sperre > 0.0:
		var heiss := Color(1.0, 0.62, 0.2).lerp(Color(1.0, 0.18, 0.12), clampf((_hitze - 0.5) / 0.5, 0.0, 1.0))
		var a := clampf((_hitze - 0.15) * 1.3, 0.0, 0.95)
		if _sperre > 0.0:
			heiss = Color(1.0, 0.15, 0.1)
			a = 0.9 if fmod(Time.get_ticks_msec() / 140.0, 2.0) < 1.0 else 0.35
		hbild.zelle_faerben(nr, Color(heiss, a))
	var m := hbild.punkt("muendung")
	if _sperre > 0.0 and m != Vector2.INF:
		var jetzt_s := Time.get_ticks_msec() / 1000.0
		for i in 5:
			var t_d := fmod(jetzt_s * 0.9 + i * 0.2, 1.0)
			ego._bild.draw_circle(m + Vector2(sin(jetzt_s * 3.0 + i) * 4.0 * p, -t_d * 26.0 * p), (2.0 + 4.0 * t_d) * p, Color(0.8, 0.8, 0.85, 0.35 * (1.0 - t_d)))
	if nr == 1:
		hbild.licht(m, p, 1.0, LILA.lerp(ring_farbe(), 0.5) if ring() != "" else LILA)
	if _laser_an:
		hbild.licht(m, p, 0.75 + 0.25 * sin(Time.get_ticks_msec() / 40.0), ring_farbe())
	_magazin_anzeige(hbild.punkt("dps") + Vector2(-8.0 * p, -50.0 * p), p, 1.0 - hw)
	_male_holo(g, p)


## Ringe in der Rüstung – beim Ringwechsel hebt sich der linke Handschuh und projiziert den Holo-Ring
## (bei jeder Waffe; die MP senkt sich dabei nach rechts, siehe _male_mp).
func _male_holo(g: Vector2, p: float) -> void:
	var hw := UiBewegung.weich(_holo)
	if hw <= 0.0 or not HeldWaffenbild.da("hand_holo"):
		return
	hlinks.zeichne("hand_holo", 0, g, p, 0.0, Vector2(-10.0, 70.0) * (1.0 - hw) + Vector2(0.0, -12.0) * hw)
	male_holo_ring(hlinks.punkt("emitter"), hlinks.punkt("holo"), clampf((_holo - 0.25) / 0.75, 0.0, 1.0), f().ringe[clampi(f().gewaehlt, 0, f().ringe.size() - 1)] if not f().ringe.is_empty() else "", p)


## Magazin der MP – schmale Leiste (Kugeln) und Zahl an der Waffe; beim Nachladen läuft sie voll.
func _magazin_anzeige(lo: Vector2, p: float, alpha: float) -> void:
	if alpha <= 0.01 or ego._hud_aus():
		return
	var ci := ego._bild
	var voll := int(_w("mp")["magazin"])
	var anteil := float(mp_kugeln) / float(voll)
	if _mp_laden > 0.0:
		anteil = 1.0 - _mp_laden / maxf(0.01, _mp_laden_voll)
	var breite := 26.0 * p
	var r := Rect2(lo, Vector2(breite, 2.0 * p))
	ci.draw_rect(r.grow(p * 0.5), Color(0.04, 0.05, 0.08, 0.75 * alpha))
	var farbe := Color(1.0, 0.45, 0.35) if (_mp_laden <= 0.0 and anteil < 0.25) else ring_farbe()
	ci.draw_rect(Rect2(r.position, Vector2(r.size.x * anteil, r.size.y)), Color(farbe, (0.5 if _mp_laden > 0.0 else 0.95) * alpha))
	Stil.schreibe(ci, lo + Vector2(breite + 4.0 * p, p), "…" if _mp_laden > 0.0 else str(mp_kugeln), 16, Color(Color.WHITE, 0.9 * alpha))


## Schrotflinte – 1 Schuss · 2–4 Rückstoß · 8 Rauch · 5–7 Nachladen bis zum nächsten Schuss.
func _male_schrot(g: Vector2, wpx: float) -> void:
	var p := hbild.px(wpx)
	var takt := float(_w("schrot")["takt"])
	var t := hbild.seit_schuss()
	var nr := 0
	if t < 0.05:
		nr = 1
	elif t < 0.17:
		nr = 2 + mini(2, int((t - 0.05) / 0.04))
	elif t < 0.3:
		nr = 8
	elif t < takt:
		nr = 5 + mini(2, int((t - 0.3) / maxf(0.01, takt - 0.3) * 3.0))
	if _laedt("schrot"):
		var k := 1.0 - float(_w_laden["schrot"]) / float(_w("schrot")["nachladen"])
		nr = 5 + mini(2, int(k * 3.0))
	var bild := SCHROT_BILD if HeldWaffenbild.da(SCHROT_BILD) else "schrot"
	hbild.zeichne(bild, nr, g, p, hbild.rueck(float(_w("schrot")["rueck_sek"])), _wechsel_versatz())
	if bild == "schrot_kern" and nr < 5:
		# der Energiekern dreht sich (nach dem Schuss kurz schneller), drei Lichtbögen in der Ringfarbe
		var k := hbild.punkt("kern")
		if k != Vector2.INF:
			var w := Time.get_ticks_msec() / 1000.0 * (14.0 if t < 0.3 else 5.0)
			var farbe := ring_farbe() if ring() != "" else SCHILD_FARBE
			for i in 3:
				ego._bild.draw_arc(k, 8.0 * p, w + TAU * i / 3.0, w + TAU * i / 3.0 + 1.1, 6, Color(farbe.lightened(0.4), 0.85), maxf(1.0, p * 1.2))
			ego._bild.draw_circle(k, 2.0 * p, Color(Color.WHITE, 0.7))
	if nr == 1:
		hbild.licht(hbild.punkt("muendung"), p, 1.0, Color.WHITE.lerp(ring_farbe(), 0.6) if ring() != "" else SCHILD_FARBE)


## Waffenwechsel – die neue Waffe kommt von unten ins Bild (Bildpunkte des Waffenbilds).
func _wechsel_versatz() -> Vector2:
	return Vector2(10.0, 70.0) * (1.0 - UiBewegung.weich(_wechsel_t))


## Schild und Pistole – links der Handschuh mit dem Energieschild aus dem Emitter (klein am Arm, mit
## Rechtsklick hochgerissen groß vor der linken Bildhälfte; Treffer blitzen, wenig Energie färbt ihn rot, gebrochen
## flackert er weg), rechts die Handpistole mit Rückstoß, Nachladen und Mündungslicht.
func _male_schildpistole(g: Vector2, wpx: float) -> void:
	var p := hbild.px(wpx)
	var hk := UiBewegung.weich(_sh_hoch_k)
	var hw := UiBewegung.weich(_holo)
	var stoss := 1.0 if _stoss_dash else clampf(1.0 - float(Time.get_ticks_msec() - _stoss_ms) / 260.0, 0.0, 1.0)
	var wv := _wechsel_versatz()
	if ResourceLoader.exists(HOLOSCHILD) and HeldWaffenbild.da("hand_holo"):
		# (Paul: „Hand leicht angewinkelt, aus dem Leuchtteil am Arm, wo auch die Ringe projiziert werden, kommt ein
		# Holoschild“): linker Handschuh wie beim Ringwechsel, der Emitter projiziert den Schild – klein über der Hand,
		# mit Rechtsklick groß vor die linke Bildhälfte
		var heben := maxf(hk, hw)
		var hand_extra := Vector2(-6.0, 30.0) * (1.0 - heben) + Vector2(16.0, -2.0) * hk + Vector2(18.0, -10.0) * stoss + wv
		hlinks.zeichne("hand_holo", 0, g, p, 0.0, hand_extra)
		var e := hlinks.punkt("emitter")
		if hw <= 0.01:
			if Werte.BRAKK_SONDE_SCHILD_BILD:
				_male_holoschild(e, p, hk, stoss, g, wv)
		else:
			male_holo_ring(e, hlinks.punkt("holo"), clampf((_holo - 0.25) / 0.75, 0.0, 1.0), f().ringe[clampi(f().gewaehlt, 0, f().ringe.size() - 1)] if not f().ringe.is_empty() else "", p)
	elif HeldWaffenbild.da("schild") and hw <= 0.01 and Werte.BRAKK_SONDE_SCHILD_BILD:
		# ein richtiger Schild am Unterarm – unten links gesenkt, mit Rechtsklick groß vor die linke Bildhälfte
		# gerissen; Treffer blitzen hell, wenig Energie färbt ihn rötlich, gebrochen flackert er grau
		var jetzt := Time.get_ticks_msec()
		var anteil := clampf(_sh_energie / maxf(1.0, _sh_max()), 0.0, 1.0)
		var treffer := clampf(1.0 - float(jetzt - _sh_treffer) / 200.0, 0.0, 1.0)
		var ton := Color.WHITE.lerp(Color(1.0, 0.6, 0.6), clampf((0.35 - anteil) / 0.35, 0.0, 1.0)).lightened(0.5 * treffer + 0.3 * stoss)
		if _sh_sperre > 0.0:
			ton = Color(0.55, 0.55, 0.6, 0.55 if (jetzt / 70) % 3 != 0 else 0.15)
		# Vorgabe Paul: „größer, mehr Fläche links“ – hochgerissen deckt er die linke Bildhälfte fast ganz
		var ps := p * lerpf(0.78, 1.5, hk) * (1.0 + 0.06 * stoss)   # Bild in der 192er Zelle (Schild ≈ 160 hoch)
		var lage := Vector2(2.0, 26.0) * (1.0 - hk) + Vector2(30.0, 40.0) * hk + Vector2(12.0, -6.0) * stoss + wv
		hlinks.zeichne("schild", 0, g, ps, 0.0, lage / maxf(0.01, ps / p), ton)
	elif HeldWaffenbild.da("hand_holo"):
		var heben := maxf(hk, hw)
		var hand_extra := Vector2(-6.0, 34.0) * (1.0 - heben) + Vector2(22.0, -6.0) * hk + Vector2(18.0, -10.0) * stoss + wv
		hlinks.zeichne("hand_holo", 0, g, p, 0.0, hand_extra)
		_male_energieschild(hlinks.punkt("emitter"), p, hk, stoss, g)
		if hw > 0.0:
			male_holo_ring(hlinks.punkt("emitter"), hlinks.punkt("holo"), clampf((_holo - 0.25) / 0.75, 0.0, 1.0), f().ringe[clampi(f().gewaehlt, 0, f().ringe.size() - 1)] if not f().ringe.is_empty() else "", p)
	var takt := float(_w("schildpistole")["takt"])
	var t := hbild.seit_schuss()
	var nr := 0
	var extra := wv
	if _laedt("schildpistole"):
		var k := 1.0 - float(_w_laden["schildpistole"]) / float(_w("schildpistole")["nachladen"])
		nr = 5 if k < 0.3 else (6 if k < 0.65 else 7)
	elif t < takt:
		nr = 1 if t < takt * 0.25 else 2 + mini(2, int((t / takt - 0.25) / 0.75 * 3.0))
	hbild.zeichne("pistole", nr, g, p, hbild.rueck(takt) * 0.7, extra)
	if nr == 1:
		hbild.licht(hbild.punkt("muendung"), p, 1.0, SCHILD_FARBE.lerp(ring_farbe(), 0.5) if ring() != "" else SCHILD_FARBE)


## Energieschild am linken Arm – ein richtiger Schild (Paul): Wabenfläche in Schildform (oben gerade mit Fasen, unten
## spitz zulaufend). Am Arm klein, hochgerissen (`hk` 0..1) groß vor der linken Bildhälfte, unten aus dem Bild; `stoss`
## 0..1 = Schildstoß (stößt nach vorn zur Mitte).
## Holo-Schild – Bild (2 Bilder Abtastzeilen im Wechsel) in der Schildfarbe, aus dem Emitter projiziert:
## Lichtkegel vom Emitter zur Unterkante, Rand flackert leicht. Wenig Energie färbt ihn rötlich, Treffer blitzen,
## gebrochen flackert er weg. Beim Waffenwechsel baut er sich aus dem Emitter auf.
func _male_holoschild(e: Vector2, p: float, hk: float, stoss: float, g: Vector2, wv: Vector2) -> void:
	if e == Vector2.INF:
		return
	if _tex_holoschild == null:
		_tex_holoschild = load(HOLOSCHILD)
	var jetzt := Time.get_ticks_msec()
	if _sh_sperre > 0.0 and (jetzt / 70) % 3 != 0:
		return   # gebrochen: flackert
	var ci := ego._bild
	var anteil := clampf(_sh_energie / maxf(1.0, _sh_max()), 0.0, 1.0)
	var treffer := clampf(1.0 - float(jetzt - _sh_treffer) / 200.0, 0.0, 1.0)
	var farbe := Color.WHITE.lerp(Color(1.0, 0.45, 0.4), clampf((0.35 - anteil) / 0.35, 0.0, 1.0))
	if _sh_sperre > 0.0:
		farbe = Color(0.6, 0.6, 0.65)
	var aufbau := UiBewegung.weich(clampf(_wechsel_t * 1.4, 0.0, 1.0))   # wächst aus dem Emitter
	var k := p * lerpf(0.62, 1.32, hk) * (1.0 + 0.05 * stoss) * lerpf(0.15, 1.0, aufbau)
	var bw := float(_tex_holoschild.get_width()) / 2.0
	var bh := float(_tex_holoschild.get_height())
	k *= 152.0 / bh   # Höhe wie das erste Bild (152), egal wie groß das Blatt ist
	var gr := Vector2(bw, bh) * k
	# Mitte: klein schräg über der Hand ↔ groß vor der linken Bildhälfte
	var m_klein := e + Vector2(18.0, -62.0) * p
	var m_gross := Vector2(g.x * 0.25, g.y * 0.52) + Vector2(14.0, -6.0) * p * stoss
	var m := m_klein.lerp(m_gross, hk).lerp(e, 1.0 - aufbau) + wv * p * 0.3
	var r := Rect2((m - gr * 0.5).round(), gr.round())
	var flim := 0.88 + 0.12 * sin(jetzt / 55.0) * sin(jetzt / 23.0)
	var a := (0.75 + 0.25 * hk) * flim * aufbau
	# Lichtkegel aus dem Emitter zur Unterkante
	var ul := r.position + Vector2(r.size.x * 0.3, r.size.y * 0.97)
	var ur := r.position + Vector2(r.size.x * 0.7, r.size.y * 0.97)
	var kegel := SCHILD_FARBE.lerp(Color(1.0, 0.45, 0.4), clampf((0.35 - anteil) / 0.35, 0.0, 1.0))
	ci.draw_colored_polygon(PackedVector2Array([e, ul, ur]), Color(kegel, 0.14 * a))
	ci.draw_line(e, ul, Color(kegel.lightened(0.4), 0.45 * a), maxf(1.0, p * 0.6))
	ci.draw_line(e, ur, Color(kegel.lightened(0.4), 0.45 * a), maxf(1.0, p * 0.6))
	ci.draw_circle(e, 3.0 * p, Color(kegel.lightened(0.5), 0.8 * aufbau))
	var nr := int(jetzt / 90) % 2
	ci.draw_texture_rect_region(_tex_holoschild, r, Rect2(nr * bw, 0, bw, bh), Color(farbe.lightened(0.5 * treffer + 0.3 * stoss), a))
	if treffer > 0.0:
		ci.draw_texture_rect_region(_tex_holoschild, r, Rect2(nr * bw, 0, bw, bh), Color(1.0, 1.0, 1.0, 0.5 * treffer))


func _male_energieschild(emitter: Vector2, p: float, hk: float, stoss: float, g: Vector2 = Vector2.ZERO) -> void:
	if emitter == Vector2.INF:
		return
	var jetzt := Time.get_ticks_msec()
	if _sh_sperre > 0.0 and (jetzt / 70) % 3 != 0:
		return   # gebrochen: flackert
	if g == Vector2.ZERO:
		g = ego._bild.size
	var ci := ego._bild
	var anteil := clampf(_sh_energie / maxf(1.0, _sh_max()), 0.0, 1.0)
	var treffer := clampf(1.0 - float(jetzt - _sh_treffer) / 200.0, 0.0, 1.0)
	var farbe := SCHILD_FARBE.lerp(Color(1.0, 0.35, 0.3), clampf((0.35 - anteil) / 0.35, 0.0, 1.0)).lightened(0.5 * treffer + 0.3 * stoss)
	# klein am Arm ↔ groß vor der linken Bildhälfte
	var m_klein := emitter + Vector2(10.0, -22.0) * p
	var halb_klein := Vector2(15.0, 22.0) * p
	var m_gross := Vector2(g.x * 0.27, g.y * 0.62) + Vector2(g.x * 0.08, -g.y * 0.03) * stoss
	var halb_gross := Vector2(g.x * 0.19, g.y * 0.36) * (1.0 + 0.05 * stoss)
	var m := m_klein.lerp(m_gross, hk)
	var halb := halb_klein.lerp(halb_gross, hk)
	var fase := halb.x * 0.28
	var ecken := PackedVector2Array([
		m + Vector2(-halb.x + fase, -halb.y), m + Vector2(halb.x - fase, -halb.y), m + Vector2(halb.x, -halb.y + fase),
		m + Vector2(halb.x, halb.y * 0.45), m + Vector2(0.0, halb.y), m + Vector2(-halb.x, halb.y * 0.45),
		m + Vector2(-halb.x, -halb.y + fase)])
	for i in ecken.size():
		ecken[i] = ecken[i].round()
	var flimmern := 0.85 + 0.15 * sin(jetzt / 90.0)
	ci.draw_colored_polygon(ecken, Color(farbe, (0.12 + 0.10 * hk + 0.25 * treffer) * flimmern))
	# Waben
	var wr := maxf(3.0 * p, halb.x / 4.5)
	var ww := sqrt(3.0) * wr
	var zeile := 0
	var y := m.y - halb.y
	while y <= m.y + halb.y:
		var x := m.x - halb.x + (ww * 0.5 if zeile % 2 == 1 else 0.0)
		while x <= m.x + halb.x:
			var q := Vector2(x, y)
			if Geometry2D.is_point_in_polygon(q, ecken):
				var pts := PackedVector2Array()
				for i in 7:
					var w2 := PI / 6.0 + i * PI / 3.0
					pts.append((q + Vector2(cos(w2), sin(w2)) * (wr - p)).round())
				ci.draw_polyline(pts, Color(farbe, (0.16 + 0.16 * hk) * flimmern), maxf(1.0, p * 0.5))
			x += ww
		y += wr * 1.5
		zeile += 1
	# Rand doppelt, dazu eine Mittelrippe
	var rand := ecken.duplicate()
	rand.append(ecken[0])
	ci.draw_polyline(rand, Color(farbe.lightened(0.35), 0.65 + 0.3 * hk), maxf(1.0, p * 1.2))
	var innen := PackedVector2Array()
	for e: Vector2 in rand:
		innen.append(m + (e - m) * 0.9)
	ci.draw_polyline(innen, Color(farbe, 0.3 + 0.2 * hk), maxf(1.0, p * 0.6))
	ci.draw_line(m + Vector2(0, -halb.y * 0.85), m + Vector2(0, halb.y * 0.8), Color(farbe.lightened(0.2), 0.25 + 0.2 * hk), maxf(1.0, p * 0.8))
	ci.draw_line(emitter, m + Vector2(0, halb.y * 0.3), Color(farbe, 0.45), maxf(1.0, p))   # Strahl aus dem Emitter


## Luftschlag – solange die Sonde oben ist: 1 Schuss je Granate, 2–4 Rückstoß, 5–7 Trommel lädt
## bis zur nächsten, 8 bereit.
func _male_luftschlag(g: Vector2, wpx: float) -> void:
	var p := hbild.px(wpx)
	var t := hbild.seit_schuss()
	var takt := float(_w("luftschlag")["takt"])
	var nr := 8
	if t < 0.05:
		nr = 1
	elif t < 0.17:
		nr = 2 + mini(2, int((t - 0.05) / 0.04))
	elif _takt_l > 0.0:
		nr = 5 + mini(2, int((t - 0.17) / maxf(0.01, takt - 0.17) * 3.0))
	hbild.zeichne("luftschlag", nr, g, p, hbild.rueck(0.2), _wechsel_versatz())
	var m := hbild.punkt("muendung")
	if nr == 1:
		hbild.licht(m, p, 1.0, ring_farbe())
	if t < 0.6 and m != Vector2.INF:
		# nach dem Abschuss steigt Rauch aus dem Lauf (Pixel-Klumpen, die wachsen und verblassen)
		for i in 4:
			var k := clampf((t - i * 0.06) / 0.5, 0.0, 1.0)
			if k <= 0.0 or k >= 1.0:
				continue
			var q := m + Vector2(-6.0 * k + i * 2.0, -22.0 * k - i * 3.0) * p
			var r := (2.0 + 5.0 * k) * p
			ego._bild.draw_rect(Rect2((q - Vector2(r, r)).round(), Vector2(r, r) * 2.0), Color(0.75, 0.72, 0.8, 0.35 * (1.0 - k)))


## Hitzebalken über der Laserwaffe – füllt sich beim Feuern, rot ab 75 % und während der Sperre.
func _hitze_balken(mitte_oben: Vector2, breite: float, wpx: float) -> void:
	if _hitze <= 0.01 and _sperre <= 0.0:
		return
	var bild := ego._bild
	var r := Rect2(mitte_oben.x - breite / 2.0, mitte_oben.y - 2.0 * wpx, breite, 2.0 * wpx).abs()
	bild.draw_rect(r.grow(wpx * 0.5), Color(0.04, 0.05, 0.08, 0.8))
	var anteil := 1.0 if _sperre > 0.0 else _hitze
	var rot := _sperre > 0.0 or _hitze > 0.75
	if _sperre > 0.0 and fmod(Time.get_ticks_msec() / 150.0, 2.0) < 1.0:
		rot = true
	bild.draw_rect(Rect2(r.position, Vector2(r.size.x * anteil, r.size.y)), Color(1.0, 0.3, 0.2) if rot else Color(1.0, 0.8, 0.4))


## Sekunden Dauerfeuer bis zur Überhitzung (Werte.SONDE7["hitze"], ab Stufe "spaet_ab" länger).
func _hitze_sek() -> float:
	var h := _w("hitze")
	var sek := float(h["sek_spaet"] if f().stufe >= int(h["spaet_ab"]) else h["sek"])
	return sek / maxf(0.2, 1.0 - grund_w("laser_hitze") / 100.0)   # Glutstrahl- und Taktring – heizt langsamer


## Über allem: Ladering, Lasermarke, Schild, Luftschlag-Zeit, Nachladen (Hitze: Balken an der Waffe, 20.11. Nachtrag).
func male_oben(g: Vector2) -> void:
	if ego._hud_aus() or not ego._frei():
		return
	_schild_bild(g)
	var bild := ego._bild
	var m := (g / 2.0).round()
	var px := maxf(2.0, floorf(g.y / 150.0))
	if _tele_vorschau:
		_male_tele_vorschau(bild, px)   # Energie-Silhouette am Ziel
	if waffe == "schildpistole":
		# Schild-Energie als Bogen um das Fadenkreuz, darunter der Schildstoß
		var an := clampf(_sh_energie / maxf(1.0, _sh_max()), 0.0, 1.0)
		var rr := 15.0 * px
		bild.draw_arc(m, rr, PI * 0.65, PI * 1.35, 24, Color(1, 1, 1, 0.12), px * 0.6)
		bild.draw_arc(m, rr, PI * 1.35 - PI * 0.7 * an, PI * 1.35, 24, Color(SCHILD_FARBE, 0.8) if _sh_sperre <= 0.0 else Color(1.0, 0.35, 0.3, 0.8), px * 0.8)
		if _stoss_rest > 0.0:
			Stil.schreibe_mittig(bild, m + Vector2(0, rr + 8.0 * px), tr("Stoß %d") % ceili(_stoss_rest), 14, Color(1, 1, 1, 0.6))
	var kam := ego.hd.kamera
	for gv: Variant in ([_laser_ziel] if _laser_an and _laser_ziel != null else []):   # Marke am Laserziel
		if not is_instance_valid(gv):
			continue   # im selben Bild gefallen und schon gelöscht
		var gg: Gegner = gv
		var c := _mitte3d(gg) + Vector3(0, 0.08, 0)
		if kam.is_position_behind(c):
			continue
		var s := kam.unproject_position(c)
		var k := 7.0 * px
		var farbe := ring_farbe()
		for e: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
			bild.draw_line(s + e * k, s + e * k - Vector2(e.x, 0) * 3.0 * px, farbe, px * 0.6)
			bild.draw_line(s + e * k, s + e * k - Vector2(0, e.y) * 3.0 * px, farbe, px * 0.6)
	if luftschlag_an():
		var rest := float(_luft_bis - Time.get_ticks_msec()) / 1000.0
		Stil.schreibe_mittig(bild, Vector2(g.x / 2.0, g.y * 0.62), tr("LUFTSCHLAG %d s · %d Granaten") % [ceili(rest), magazin], 20, ring_farbe())



static var _figur_tex: Texture2D = null


## Teleport-Vorschau – Sonde 7 als flimmernde Energie-Silhouette dort, wo sie landen wird (oben auf dem Wall,
## wenn das Ziel ein Erdwall ist), dazu ein Ring am Boden und ein Wort, falls kein Platz ist.
func _male_tele_vorschau(ci: CanvasItem, px: float) -> void:
	var ziel := _tele_ziel()
	var kam := ego.hd.kamera
	if ziel.is_empty():
		Stil.schreibe_mittig(ci, (ego._bild.size / 2.0) + Vector2(0, 22.0 * px), tr("kein Platz"), 16, Color(1.0, 0.4, 0.35))
		return
	var h := ego.hd.H if bool(ziel["oben"]) else 0.0
	var fuss := ego._zu3d(ziel["p"], h + 0.01)
	var kopf := fuss + Vector3(0, 0.95, 0)
	if kam.is_position_behind(fuss):
		return
	var a := kam.unproject_position(fuss)
	var b := kam.unproject_position(kopf)
	var hoehe := maxf(8.0, a.y - b.y)
	var jetzt := Time.get_ticks_msec()
	var farbe := ring_farbe()
	# Ring am Boden
	var rr := hoehe * 0.35
	ci.draw_arc(a, rr, 0.0, TAU, 28, Color(farbe, 0.7), maxf(1.0, px * 0.6))
	ci.draw_arc(a, rr * (0.6 + 0.4 * fmod(jetzt / 600.0, 1.0)), 0.0, TAU, 28, Color(farbe, 0.35), maxf(1.0, px * 0.5))
	if _figur_tex == null and ResourceLoader.exists("res://assets/neu/anfuehrer/sonde7.png"):
		# Silhouette: das Stehbild der Figur als helle Maske (Rand weiß, innen halbhell), gefärbt beim Zeichnen
		var src: Image = (load("res://assets/neu/anfuehrer/sonde7.png") as Texture2D).get_image()
		if src.is_compressed():
			src.decompress()
		src.convert(Image.FORMAT_RGBA8)
		var img := Image.create(56, 56, false, Image.FORMAT_RGBA8)
		for y in 56:
			for x in 56:
				if src.get_pixel(x, y).a <= 0.1:
					continue
				var rand := false
				for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
					var q := Vector2i(x, y) + d
					rand = rand or q.x < 0 or q.y < 0 or q.x >= 56 or q.y >= 56 or src.get_pixel(q.x, q.y).a <= 0.1
				img.set_pixel(x, y, Color(1, 1, 1, 1.0) if rand else Color(0.8, 0.8, 0.8, 0.6))
		_figur_tex = ImageTexture.create_from_image(img)
	var flimmern := 0.55 + 0.25 * sin(jetzt / 60.0)
	if _figur_tex != null:
		var z := 56.0
		var gr := Vector2(hoehe, hoehe) * 1.15
		var rect := Rect2(a - Vector2(gr.x * 0.5, gr.y * 0.95), gr)
		var sil := SONDE_FARBE.lerp(farbe, 0.3).lightened(0.25)
		for i in 2:   # zweimal: kräftig genug auf hellem Gras
			ci.draw_texture_rect_region(_figur_tex, rect, Rect2(0, 0, z, z), Color(sil, 0.9 * flimmern + 0.1))
		# Abtastzeilen
		var y := rect.position.y + fmod(jetzt / 20.0, 4.0 * px)
		while y < rect.end.y:
			ci.draw_line(Vector2(rect.position.x + gr.x * 0.25, y), Vector2(rect.end.x - gr.x * 0.25, y), Color(farbe, 0.12), maxf(1.0, px * 0.4))
			y += 4.0 * px
	else:
		ci.draw_rect(Rect2(a - Vector2(hoehe * 0.2, hoehe), Vector2(hoehe * 0.4, hoehe)), Color(farbe, 0.4 * flimmern))
	if bool(ziel["oben"]):
		Stil.schreibe_mittig(ci, b - Vector2(0, 6.0 * px), tr("auf den Wall"), 13, Color(farbe, 0.9))


## Schild – wie in der Schulter-Sicht ein großes Hex-Energiefeld vor der Kamera: halb durchsichtig, in der Mitte
## zart und zum Rand hin kräftiger (stärker, je voller). Beim Aufbau wachsen die Waben von der Mitte nach außen,
## Treffer laufen als helle Welle über das Feld und lassen den Rand aufblitzen; beim Bruch verglimmt er kurz.
const SCHILD_AUFBAU := 0.45   # Sekunden, bis das Feld steht
const SCHILD_WELLE := 0.4     # Sekunden, die eine Trefferwelle über das Feld läuft
func _schild_bild(g: Vector2) -> void:
	var jetzt := Time.get_ticks_msec()
	var an := schild_an()
	var seit := float(jetzt - _schild_start) / 1000.0
	var treffer := clampf(1.0 - float(jetzt - _schild_treffer) / 220.0, 0.0, 1.0)
	var welle_t := float(jetzt - _schild_treffer) / 1000.0 / SCHILD_WELLE
	if not an and treffer <= 0.0:
		return
	var ci := ego._bild
	var px := maxf(2.0, floorf(g.y / 150.0))
	var anteil := clampf(_schild_hp / maxf(1.0, _schild_max), 0.0, 1.0) if an else 0.0
	var puls := 0.5 + 0.5 * sin(jetzt / 180.0)
	var a := (0.2 + 0.1 * puls) * (0.4 + 0.6 * anteil) + 0.45 * treffer
	var r := 9.0 * px
	var w := sqrt(3.0) * r
	var m := g / 2.0
	var halb := m.length()
	var aufbau := clampf(seit / SCHILD_AUFBAU, 0.0, 1.0) if an else 1.0
	if an:   # Energiefeld: zarter Cyan-Schleier über dem ganzen Bild
		ci.draw_rect(Rect2(Vector2.ZERO, g), Color(SCHILD_FARBE, (0.04 + 0.03 * anteil) * aufbau))
	var zeile := 0
	var y := 0.0
	while y < g.y + r:
		var x := (w * 0.5) if zeile % 2 == 1 else 0.0
		while x < g.x + w:
			var d := Vector2(x, y).distance_to(m) / halb   # 0 Mitte … 1 Ecke
			if d <= aufbau * 1.05:
				var al := a * (0.45 + 0.75 * d * d)
				if welle_t < 1.0:
					al += 0.5 * maxf(0.0, 1.0 - absf(d - welle_t) * 6.0) * (1.0 - welle_t)   # Trefferwelle
				if an and aufbau < 1.0:
					al += 0.6 * maxf(0.0, 1.0 - absf(d - aufbau) * 8.0)   # Aufbaukante
				var pts := PackedVector2Array()
				for i in 7:
					var wk := PI / 6.0 + i * PI / 3.0
					pts.append((Vector2(x, y) + Vector2(cos(wk), sin(wk)) * (r - px)).round())
				ci.draw_polyline(pts, Color(SCHILD_FARBE.lightened(0.3 * treffer), minf(al, 0.85)), px * 0.5)
			x += w
		y += r * 1.5
		zeile += 1
	var tiefe := 2.6 * r
	if treffer > 0.0:   # Funken am Rand
		for i in 14:
			var seite := randi() % 4
			var q := Vector2(randf() * g.x, randf() * tiefe) if seite == 0 else (Vector2(randf() * g.x, g.y - randf() * tiefe) if seite == 1
				else (Vector2(randf() * tiefe, randf() * g.y) if seite == 2 else Vector2(g.x - randf() * tiefe, randf() * g.y)))
			ci.draw_rect(Rect2(q.round(), Vector2(px, px)), Color(Color.WHITE if i % 3 == 0 else SCHILD_FARBE, treffer))


## Fähigkeiten-Leiste wie bei Brakk (ego_modus._faehigkeiten) – hier nur Rest, Text darüber, läuft.
func leiste_info(was: String) -> Array:
	var welle := int(ego.spiel.welle)
	match was:
		"schub":
			if waffe == "schildpistole":   # Shift = Schildstoß
				return [_stoss_rest / float(_w("schildpistole")["stoss"]["abkling"]), tr("Stoß"), false]
			return [_schub_rest / float(_w("schub")["abkling"]), "", false]
		"teleport":
			return [0.0 if not luftschlag_an() and _tele_rest <= 0.0 else (1.0 if luftschlag_an() else _tele_rest / float(_w("teleport")["abkling"])), "", false]
		"hand_links":   # MP – Magazin, beim Nachladen läuft der Rest
			return [_mp_laden / maxf(0.01, _mp_laden_voll) if _mp_laden > 0.0 else 0.0, "%d" % mp_kugeln if _mp_laden <= 0.0 else "", false]
		"hand_rechts":   # Laser – gesperrt nach dem Überhitzen, darüber die Hitze
			return [_sperre / float(_w("hitze")["pause"]) if _sperre > 0.0 else 0.0, ("%d %%" % roundi(_hitze * 100.0)) if _hitze > 0.05 and _sperre <= 0.0 else "", _laser_an]
		"schild":
			return [0.0 if schild_an() else _schild_rest / float(_w("schild")["abkling"]), ("%d" % ceili(_schild_hp)) if schild_an() else "", schild_an()]
		"luftschlag":
			if waffe == was:
				return [0.0, "%d" % magazin, true]
			return [1.0 if _luft_welle == welle else 0.0, tr("ab R.%d") % (welle + 1) if _luft_welle == welle else "", false]
		"schrot", "schildpistole":   # frei wechselbar – Rest der Wechselsperre, Magazin bzw. Nachladen
			var gefuellt := int(munition.get(was, _magazin_voll(was)))
			if _laedt(was):
				return [float(_w_laden[was]) / float(_w(was)["nachladen"]), "", waffe == was]
			return [_wechsel_rest / float(_w("wechsel")["sek"]) if waffe != was else 0.0, "%d" % gefuellt, waffe == was]
	return [0.0, "", false]


func leiste_farbe() -> Color:
	return ring_farbe()


## Akku links neben der Fähigkeiten-Leiste, rechts die Ringe wie bei Brakk.
func male_leisten(g: Vector2) -> void:
	var bild := ego._bild
	var s := 46.0
	var breite := 7.0 * s + 6.0 * 10.0
	var y := roundf(g.y * 0.86) - 34.0 - 16.0 - s
	var x := roundf((g.x - breite) / 2.0)
	# Akku unter der Leiste (links neben der Lebensleiste)
	var ab := Rect2(x - 70.0, y + 4.0, 12.0, s - 8.0)
	var voll := akku / float(_w("schweben")["akku"])
	bild.draw_rect(ab.grow(2.0), Color(0.04, 0.05, 0.08, 0.75))
	bild.draw_rect(Rect2(ab.position + Vector2(0, ab.size.y * (1.0 - voll)), Vector2(ab.size.x, ab.size.y * voll)), SONDE_FARBE if not luftschlag_an() else Stil.GOLD)
	Stil.schreibe(bild, Vector2(ab.end.x + 6.0, ab.get_center().y), tr("Akku"), 13, Stil.TEXT_BLASS)
	ego.ringwerk._ringleiste(g)


func werte_zeilen() -> Dictionary:
	var schaden := 0.0
	var pro_sek := 0.0
	match waffe:
		"":
			var d := _w("mp" if not _laser_an else "laser")   # MP, beim Laser dessen Werte
			schaden = float(d["schaden"]) * _sf() * (float(ring_wert(ring(), "schaden", 1.0)) if not _laser_an else 1.0) * _schild_bonus()
			pro_sek = 1.0 / float(d["takt"])
		"schrot":
			schaden = float(_w("schrot")["schaden"]) * _sf() * float(_w("schrot")["kugeln"])
			pro_sek = 1.0 / float(_w("schrot")["takt"])
		"schildpistole":
			schaden = float(_w("schildpistole")["schaden"]) * _sf() * _schild_bonus()
			pro_sek = 1.0 / float(_w("schildpistole")["takt"])
		"luftschlag":
			schaden = float(_w("luftschlag")["schaden"]) * _sf()
			pro_sek = 1.0 / float(_w("luftschlag")["takt"])
	var zusatz: Array = [
		[tr("Waffe: %s") % tr(str(Werte.SONDE7_WAFFEN_NAME[waffe])) + ("" if waffe == "" else " · %d" % (magazin if waffe == "luftschlag" else int(munition.get(waffe, 0)))), ring_farbe() if waffe != "" else Stil.TEXT],
		[tr("MP: %s") % (EgoModus.ring_kurz(ring()) if ring() != "" else tr("ohne Ring")) + " · %d/%d" % [mp_kugeln, int(_w("mp")["magazin"])], ring_farbe()],
		[tr("Akku %d %%") % roundi(100.0 * akku / float(_w("schweben")["akku"])), SONDE_FARBE],
	]
	if schild_an():
		zusatz.append([tr("Schild %d") % ceili(_schild_hp), SCHILD_FARBE])
	if waffe == "schildpistole":
		zusatz.append([tr("Schild-Energie %d") % ceili(_sh_energie), SCHILD_FARBE])
	return {"zeilen": [
		["schaden", tr("Schaden"), "%.0f" % schaden, []],
		["takt", tr("Schüsse/s"), Sprache.komma("%.1f" % pro_sek), []],
		["dps", tr("Schaden/s"), "%.0f" % (schaden * pro_sek), []],
	], "zusatz": zusatz}


# ------------------------------------------------------------------ Platzhalter-Grafik aus Code

## Handschuh mit Emitter auf dem Handrücken (Sonde 7: Weiß und Cyan wie im Tutorial-Bild), von hinten gesehen.
static func _male_handschuh() -> Image:
	var img := Image.create(30, 40, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	EgoModus._vieleck(img, [Vector2(4, 28), Vector2(26, 26), Vector2(30, 40), Vector2(0, 40)], Color("2a3240"))   # Ärmel
	EgoModus._vieleck(img, [Vector2(5, 27), Vector2(25, 25), Vector2(26, 29), Vector2(4, 31)], Color("6ee6ff"))
	EgoModus._vieleck(img, [Vector2(6, 8), Vector2(24, 7), Vector2(26, 22), Vector2(22, 28), Vector2(8, 29), Vector2(4, 20)], Color("d8dee8"))
	for i in 4:
		var x := 6.0 + i * 4.8
		EgoModus._vieleck(img, [Vector2(x, 1 + absf(i - 1.5)), Vector2(x + 3.5, 1 + absf(i - 1.5)), Vector2(x + 4, 9), Vector2(x - 0.5, 9)], Color("c4ccd8"))
	EgoModus._vieleck(img, [Vector2(11, 12), Vector2(19, 12), Vector2(19, 19), Vector2(11, 19)], Color("3a4250"))   # Emitter
	EgoModus._vieleck(img, [Vector2(13, 14), Vector2(17, 14), Vector2(17, 17), Vector2(13, 17)], Color("6ee6ff"))
	EgoModus._umranden(img)
	return img


## Je Waffe ein einfaches Gewehrbild von hinten (Lauf nach oben), unterscheidbar an Länge, Breite und Aufsätzen.
static func _male_waffe(art: String) -> Image:
	var img := Image.create(40, 70, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var metall := Color("3a3f4c")
	var hell := Color("d8dee8")
	var cyan := Color("6ee6ff")
	# Hände und Ärmel unten
	EgoModus._vieleck(img, [Vector2(2, 58), Vector2(38, 56), Vector2(40, 70), Vector2(0, 70)], Color("2a3240"))
	EgoModus._vieleck(img, [Vector2(10, 46), Vector2(30, 46), Vector2(30, 58), Vector2(10, 58)], hell)
	match art:
		"schrot":
			EgoModus._vieleck(img, [Vector2(12, 14), Vector2(28, 14), Vector2(30, 48), Vector2(10, 48)], Color("5b4a3a"))
			EgoModus._vieleck(img, [Vector2(13, 6), Vector2(27, 6), Vector2(27, 16), Vector2(13, 16)], metall)
			EgoModus._vieleck(img, [Vector2(14, 26), Vector2(26, 26), Vector2(26, 32), Vector2(14, 32)], Color("8a7a66"))   # Pumpe
			EgoModus._vieleck(img, [Vector2(15, 7), Vector2(19, 7), Vector2(19, 10), Vector2(15, 10)], Color("23262e"))
			EgoModus._vieleck(img, [Vector2(21, 7), Vector2(25, 7), Vector2(25, 10), Vector2(21, 10)], Color("23262e"))
		"sondengewehr":
			EgoModus._vieleck(img, [Vector2(17, 0), Vector2(23, 0), Vector2(24, 48), Vector2(16, 48)], metall)
			EgoModus._vieleck(img, [Vector2(12, 22), Vector2(28, 22), Vector2(28, 30), Vector2(12, 30)], Color("23262e"))   # Zielfernrohr
			EgoModus._vieleck(img, [Vector2(14, 23), Vector2(18, 23), Vector2(18, 29), Vector2(14, 29)], cyan)
			EgoModus._vieleck(img, [Vector2(18, 2), Vector2(22, 2), Vector2(22, 20), Vector2(18, 20)], Color("9fe8ff"))
		"luftschlag":
			EgoModus._vieleck(img, [Vector2(10, 16), Vector2(30, 16), Vector2(31, 48), Vector2(9, 48)], Color("4a505e"))
			EgoModus._vieleck(img, [Vector2(12, 4), Vector2(28, 4), Vector2(29, 18), Vector2(11, 18)], metall)
			EgoModus._vieleck(img, [Vector2(15, 6), Vector2(25, 6), Vector2(25, 14), Vector2(15, 14)], Color("23262e"))   # dicker Lauf
			EgoModus._vieleck(img, [Vector2(11, 30), Vector2(29, 30), Vector2(29, 38), Vector2(11, 38)], Color("ff8a3d"))   # Trommel
	if art in ["schrot", "luftschlag"]:
		EgoModus._vieleck(img, [Vector2(15, 42), Vector2(25, 42), Vector2(25, 45), Vector2(15, 45)], cyan)   # Leuchtband – nimmt die Ringfarbe an
	EgoModus._umranden(img)
	return img


## Mitte eines Gegners in 3D (oben auf einer Mauer entsprechend höher).
func _mitte3d(g: Gegner) -> Vector3:
	return ego._ziel_mitte(g)
