class_name EgoSonde
extends EgoKit
## 20.11.: Schritt 6b – Kit von Sonde 7 im Brakk-Mode: Luft und Schützin. Alle Zahlen in Werte.SONDE7, Belegung in
## Werte.ANFUEHRER_EGO (Leertaste halten schweben, loslassen sinken, doppelt fallen lassen · Shift Schub · Q Teleport ·
## E Schild · V Schrotflinte · X Sondengewehr · R Luftschlag · C Ringfeld wie bei Brakk).
## 7.12. (Block B1, Paul): Linksklick Maschinenpistole (weiß-lila Energiegeschosse, 8.12.: Magazin, trägt den aktiven Ring
## = Ring-Signatur), Rechtsklick halten Laser auf ein Ziel (folgt ihm, Hitze), E Schild für Sonde 7 und Truppen um sie.
## Bilder: MP und Schrotflinte aus `assets/neu/ego/sonde/` über HeldWaffenbild (`bild`); Sondengewehr, Luftschlag und
## der Rückfall ohne Bild sind Platzhalter aus Code (unten im Bild).
## 8.12. (Paul): MP im Boomer-Shooter-Stil (rechts unten, Mündung zur Mitte), Magazin (Werte.SONDE7.mp: magazin,
## nachladen – leer lädt sie von selbst nach, Bilder 5–7, Waffe sackt kurz weg), härterer Schuss. Die Ringe sitzen in der
## Rüstung: beim Ringwechsel (Mausrad) senkt sich die MP, der linke Handschuh hebt sich und projiziert den Holo-Ring.

const Stil := preload("res://scripts/ui/ui_stil.gd")
const SONDE_FARBE := Color("6ee6ff")
const GRANATE_SCHWERE := 9.0
const LILA := Color("b08fb0")            # 7.12. (B1): Schweif der MP-Geschosse (Technoclan-Violett)
const SCHILD_FARBE := Color("70d0da")    # 7.12. (B1): Schild und Treffer-Ring des Sondengewehrs (Technoclan-Cyan)
## 7.12. (B2): in `sonde_sondengewehr.wav` lädt der Kern bis 1,1 s, dann knallt der Schuss. Das Laden startet so weit
## vorn, dass es mit der Ladezeit voll ist, der Schuss klingt erst beim Loslassen (ab hier).
const SONDENGEWEHR_SCHUSS := 1.1
const LADE_KLANG := "sondengewehr_laden"   # 7.12. (B2): Kennung des gehaltenen Ladeklangs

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
var _laden := -1.0               # Sondengewehr lädt (Sekunden)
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
var hbild: HeldWaffenbild         # 7.12. (B1): MP- und Schrotflinten-Bild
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
var _schwebt_bild := -10          # 7.12. (B2): in diesem Bild zuletzt gestiegen/geschwebt (Düsen-Klang)
var mp_kugeln := 0                # 8.12. (Paul): Magazin der MP
var _mp_laden := 0.0              # läuft: Rest-Sekunden des Nachladens
var hlinks: HeldWaffenbild        # 8.12.: linker Handschuh (Holo-Ring beim Ringwechsel)
var _holo := 0.0                  # 0..1: Handschuh oben, Holo-Ring steht
const HOLO_SEK := 1.6             # so lange steht der Holo-Ring nach einem Wechsel


func _init(p_ego: EgoModus) -> void:
	super(p_ego)
	var d: Dictionary = Werte.SONDE7["schweben"]
	akku = float(d["akku"])
	hbild = HeldWaffenbild.new(p_ego, "sonde7")
	hlinks = HeldWaffenbild.new(p_ego, "sonde7")
	mp_kugeln = int(_w("mp")["magazin"])


## 20.11. (Paul): Bild der Waffe `w` ("" = Handschuh) mit Leuchtteilen in der Farbe des aktiven Rings.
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
			if waffe == "sondengewehr":
				if gedrueckt and _nachladen <= 0.0:
					_laden = 0.0
				elif not gedrueckt:
					if _laden >= _ladezeit():
						_durchschlag()
					_laden = -1.0
			return true
		"hand_rechts":
			_rechts = gedrueckt
			if gedrueckt:
				_laser_ziel = null   # 7.12. (B1): neu festsetzen
				if waffe == "" and _nachladen <= 0.0:
					_zaehle("laser")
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
	if not gedrueckt:
		return false
	match was:
		"schub":
			_schub_start()
		"teleport":
			_teleport()
		"schild":
			_schild()   # 7.12. (B1)
		"schrot", "sondengewehr", "luftschlag":
			_rufe(was)
		_:
			return false
	return true


func _schub_start() -> void:
	var d := _w("schub")
	if _schub >= 0.0 or _schub_rest > 0.0:
		return
	if akku < float(d["akku"]) * 0.5 and not luftschlag_an():
		ego.spiel.melde("Akku leer – kein Schub.", 1.2)
		return
	if not luftschlag_an():
		akku = maxf(0.0, akku - float(d["akku"]))
	_schub = 0.0
	_schub_rest = float(d["abkling"]) * (1.0 - spell_w("schub", "abkling") / 100.0)   # 20.11. (Nachtrag): Takt-Ring
	_schub_spell()
	# 20.11. (Paul): Schub in die Richtung, in die gerade gelenkt wird (WASD bzw. Stick) – auch zur Seite und nach hinten;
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
	klang("sonde_schub", "tc-arc", -10.0)   # 7.12. (B2)


func _teleport() -> void:
	var d := _w("teleport")
	if luftschlag_an():
		ego.spiel.melde("Während des Luftschlags kein Teleport.", 1.5)
		return
	if _tele_rest > 0.0:
		ego.spiel.melde("Teleport wieder in %d s." % ceili(_tele_rest), 1.2)
		return
	var von := ego._fuss2d()
	var p := ego.ziel_welt()
	if p.x < -9000.0:
		p = von + Vector2(ego._vorne().x, ego._vorne().z).normalized() * float(d["weite"]) * Werte.ZELLE
	if p.distance_to(von) > float(d["weite"]) * Werte.ZELLE:
		p = von + (p - von).normalized() * float(d["weite"]) * Werte.ZELLE
	if not ego.spiel.endkampf:
		p.x = maxf(p.x, (float(Werte.ZONE_SPALTEN) + 0.5) * Werte.ZELLE)   # nicht hinter den Schild
	var k := ego.karte
	var z := k.zelle_bei(p)
	# kein Platz? Schritt für Schritt zurück zur Sonde
	var t := 1.0
	while t > 0.0 and not (k.in_karte(z) and (k.ist_begehbar(z) or (ego.hd.ist_hoch(z) and k.inhalt(z) == Karte.WALL))):
		t -= 0.1
		p = von.lerp(p, t / (t + 0.1))
		z = k.zelle_bei(p)
	if t <= 0.0:
		ego.spiel.melde("Dort ist kein Platz.", 1.2)
		return
	ego.spiel.effekte.flaeche(von, Werte.ZELLE * 0.6, ring_farbe())
	var b := ego.brakk
	if ego.hd.ist_hoch(z) and k.inhalt(z) == Karte.WALL:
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
	_tele_rest = float(d["abkling"]) * (1.0 - spell_w("teleport", "abkling") / 100.0)   # 20.11. (Nachtrag): Takt-Ring
	_teleport_spell(von, p)
	ego._fov_puls = maxf(ego._fov_puls, 8.0)
	ego._trauma = minf(1.0, ego._trauma + 0.15)
	_zaehle("teleport")
	klang("sonde_teleport", "tc-rail", -10.0)   # 7.12. (B2)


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
	return s


func _ladezeit() -> float:
	return float(_w("sondengewehr")["laden"]) / (1.0 + spell_w("sondengewehr", "laden") / 100.0)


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
	w = spell_w("teleport", "markieren")   # 7.12. (B1, Paul 7.12.): Zielring – Gegner am Ziel markiert (vorher „erfassen“)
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
			ego._strahl(_mitte3d(g), _mitte3d(h), ring_farbe())
			_waffen_treffer(h, schaden * du / 100.0, quelle, mit_ring, false)


## Waffe rufen: volle Ladung; dieselbe Taste nochmal steckt sie weg (Rest verfällt, Cooldown läuft).
func _rufe(w: String) -> void:
	if not Werte.SONDE7_WAFFEN.has(w):
		return   # 7.12. (B1): z. B. das entfallene „doppellaser“ aus alten Aufrufen
	if waffe == w:
		_wegstecken()
		return
	if w == "luftschlag":
		if _luft_welle == int(ego.spiel.welle):
			ego.spiel.melde("Der Luftschlag geht einmal je Runde.", 1.5)
			return
	elif float(cd.get(w, 0.0)) > 0.0:
		ego.spiel.melde("%s wieder in %d s." % [str(Werte.SONDE7_WAFFEN_NAME[w]), ceili(float(cd[w]))], 1.2)
		return
	if waffe != "":
		_wegstecken()
	waffe = w
	magazin = roundi(float(_w(w)["magazin"]) * (1.0 + spell_w(w, "magazin") / 100.0))   # 20.11. (Nachtrag): Takt-Ring
	_laden = -1.0
	_takt_l = 0.0
	_takt_r = 0.0
	if w == "luftschlag":
		_luft_welle = int(ego.spiel.welle)
		_luft_bis = Time.get_ticks_msec() + int((float(_w("luftschlag")["sek"]) + spell_w("luftschlag", "dauer")) * 1000.0)   # 20.11. (Nachtrag): Wirbel-Ring
		ego.steig = 0.0
		_fallen_lassen = false
	_zaehle("waffe_" + w)
	Ton.spiele(ego.spiel, "ui-klick", 0.0)
	ego.spiel.melde("%s gerufen – Magazin %d." % [str(Werte.SONDE7_WAFFEN_NAME[w]), magazin], 1.5)


## Waffe weg (leer oder vorzeitig): Hand wieder da, Cooldown läuft (Luftschlag: keiner, einmal je Runde).
func _wegstecken() -> void:
	if waffe == "":
		return
	if waffe != "luftschlag":
		cd[waffe] = float(_w(waffe)["abkling"])
	waffe = ""
	magazin = 0
	_laden = -1.0


func _verbrauche(n: int = 1) -> void:
	magazin -= n
	if magazin <= 0:
		_wegstecken()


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
		_schwebt_bild = Engine.get_process_frames()   # 7.12. (B2): Düsen-Klang
		# steigt von selbst auf Schwebehöhe (Leertaste: höher), schwebt ohne Akku
		var soll := oben_max if halten else maxf(float(_w("luftschlag")["hoehe"]), b)
		ego.hoehe = move_toward(ego.hoehe, soll, float(d["steigen"]) * echt)
		ego.steig = 0.0
		ego.hoehe = maxf(ego.hoehe, b)
		return true
	if halten and akku > 0.0:
		_schwebt_bild = Engine.get_process_frames()   # 7.12. (B2): Düsen-Klang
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
	if _schub_bremse > 0.0:
		for g: Gegner in ego.spiel.ego_gegner():
			if is_instance_valid(g) and not g._tot and g.position.distance_to(ego._fuss2d()) <= Werte.ZELLE * 0.7:
				g.gebremst = maxf(g.gebremst, _schub_bremse)   # 20.11. (Nachtrag): Gelspur
	if _schub >= float(d["dauer"]):
		_schub = -1.0
		if _schub_brand > 0.0:
			brand_bei(ego._fuss2d(), _schub_brand, float(_w("hand")["buendel_schaden"]) * _sf() * 0.3)   # 20.11. (Nachtrag): Brandspur am Ziel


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
	_schild_t = maxf(0.0, _schild_t - echt)   # 7.12. (B1): Zeit um, Schild weg
	for w: String in cd.keys():
		cd[w] = maxf(0.0, float(cd[w]) - echt)
	_schub_weiter(echt)
	ego.brakk.luft = ego.hoehe > ego._boden() + 0.3   # in der Luft: Fernkämpfer sehen sie
	if ego.brakk.luft and int(ego.spiel.phase) == 1:
		f().zaehle_zeit("luft_sek", echt)   # Sieg-Übersicht: Zeit in der Luft
	if waffe == "luftschlag" and not luftschlag_an():
		_wegstecken()
	if _laden >= 0.0:
		_laden += echt
	_sondenblick_weiter()
	glut_weiter(echt)   # 20.11. (Nachtrag)
	_takt_l -= echt
	_takt_r -= echt
	if _mp_laden > 0.0:   # 8.12. (Paul): Magazin – Nachladen läuft
		_mp_laden -= echt
		if _mp_laden <= 0.0:
			_mp_laden = 0.0
			mp_kugeln = int(_w("mp")["magazin"])
	var holo_soll := 1.0 if Time.get_ticks_msec() - ring_wechsel_ms() < int(HOLO_SEK * 1000.0) else 0.0
	_holo = move_toward(_holo, holo_soll, echt / (0.28 if holo_soll > 0.0 else 0.4))
	var feuert_laser := false
	if frei and _nachladen <= 0.0:
		match waffe:
			"":
				# 7.12. (B1): rechts halten = Laser (hat Vorrang), sonst links die MP im Takt
				if _rechts and _sperre <= 0.0:
					feuert_laser = true
					_laser()
				elif _links and _takt_l <= 0.0 and _mp_laden <= 0.0:
					_mp()
			"schrot":
				if _links and _takt_l <= 0.0:
					_schrot(int(_w("schrot")["kugeln"]))
					_verbrauche()
			"luftschlag":
				if (_links or _rechts) and _takt_l <= 0.0:
					_granate()
	_laser_an = feuert_laser
	if not feuert_laser:
		_laser_ziel = null
	if feuert_laser:
		_hitze += echt / _hitze_sek()   # 20.11. (Nachtrag): 6 s Dauerfeuer, ab Stufe 5 8 s
		if _hitze >= 1.0:
			_hitze = 0.0
			_sperre = float(_w("hitze")["pause"])
			Ton.spiele(ego.spiel, "hit-thud", -8.0)
			ego.spiel.melde("Überhitzt – %s s Pause." % BrakkFortschritt._zahl(_w("hitze")["pause"]), 1.0)
	else:
		_hitze = maxf(0.0, _hitze - echt / _hitze_sek() * float(_w("hitze")["kuehl"]))   # kühlt doppelt so schnell
	_strahl_zeigen(waffe == "" and feuert_laser)
	_geschosse_weiter(echt)
	_klaenge_weiter()


## 7.12. (Block B2): gehaltene Klänge – Laser-Schleife, solange er feuert; Düsen-Schleife (leise), solange sie steigt oder
## schwebt; Laden des Sondengewehrs vom Ladebeginn bis voll. Alle enden sofort mit der Aktion.
func _klaenge_weiter() -> void:
	var sp := ego.spiel
	Ton.halte(sp, "sonde_laser_schleife", _laser_an)
	Ton.halte(sp, "sonde_schweben_schleife", _schwebt_bild >= Engine.get_process_frames() - 1)
	var lz := _ladezeit()
	Ton.halte(sp, "sonde_sondengewehr", waffe == "sondengewehr" and _laden >= 0.0 and _laden < lz, 0.0,
		maxf(0.0, SONDENGEWEHR_SCHUSS - lz), LADE_KLANG)


func _klaenge_aus() -> void:
	for k: String in ["sonde_laser_schleife", "sonde_schweben_schleife"]:
		Ton.halte(ego.spiel, k, false)
	Ton.halte(ego.spiel, "sonde_sondengewehr", false, 0.0, 0.0, LADE_KLANG)


## 7.12. (B1): Schaden-Bonus, solange der Schild hält (Zielring am Schild).
func _schild_bonus() -> float:
	return 1.0 + _schild_w("schaden_plus") / 100.0 if schild_an() else 1.0

func gefallen() -> void:
	ego.brakk.luft = false
	_links = false
	_rechts = false
	_laden = -1.0
	_fallen_lassen = false
	_laser_ziel = null
	_schild_t = 0.0   # 7.12. (B1)
	_laser_an = false
	_klaenge_aus()   # 7.12. (B2)
	mp_kugeln = int(_w("mp")["magazin"])   # 8.12.: steht mit vollem Magazin wieder auf
	_mp_laden = 0.0
	if waffe == "luftschlag":
		_wegstecken()


func beenden() -> void:
	_klaenge_aus()   # 7.12. (B2)
	for gs: Dictionary in _geschosse:
		(gs["knoten"] as Node).queue_free()
	_geschosse.clear()
	if _strahl != null:
		_strahl.queue_free()
	if _strahl_kern != null:
		_strahl_kern.queue_free()
	if _blick_bis > 0:
		ego.hd.umriss_an = _umriss_vorher
	if is_instance_valid(ego.brakk):
		ego.brakk.luft = false


func _zaehle(was: String) -> void:
	f().zaehler[was] = int(f().zaehler.get(was, 0)) + 1


func _sf() -> float:
	return f().schaden_faktor()


# ------------------------------------------------------------------ Hand

func _hand3d(links: bool) -> Vector3:
	return ego.hd.kamera.global_position + ego._blick() * 0.5 + ego._rechts() * (-0.18 if links else 0.18) - Vector3(0, 0.15, 0)


## Erster Gegner auf der Blicklinie bis `weite` (Mauern halten auf): [Gegner, Abstand] oder [null, Ende].
func _erster(weite: float, r: Vector3 = Vector3.ZERO) -> Array:
	var von := ego.hd.kamera.global_position
	if r == Vector3.ZERO:
		r = ego._schuss_blick()
	var bis := ego._strahl_bis(von, r, weite)
	var bester: Gegner = null
	var beste := bis
	for g: Gegner in ego.spiel.ego_gegner():
		if not is_instance_valid(g) or g._tot:
			continue
		var c := ego._zu3d(g.position, (ego.hd.H if ego.hd.ist_hoch(ego.karte.zelle_bei(g.position)) else 0.0) + 0.42)
		var t := (c - von).dot(r)
		if t <= 0.0 or t >= beste:
			continue
		if (von + r * t).distance_to(c) <= 0.36:
			beste = t
			bester = g
	return [bester, beste]


## 7.12. (Block B1): Mündung der MP in 3D (aus dem Bild, sonst die alte Hand). B2: auch Sondengewehr und Luftschlag.
func _muendung3d() -> Vector3:
	return hbild.welt("muendung", _hand3d(false)) if hbild.gezeichnet() == ("mp" if waffe == "" else waffe) else _hand3d(false)


## 7.12. (Block B1): Maschinenpistole – ein Schuss mit kleiner Streuung auf den ersten Gegner der Linie; Kern weiß,
## Schweif lila (mit Ring: halb in Ringfarbe). Trägt den aktiven Ring (Effekt und Schaden der Ringstufe).
func _mp() -> void:
	var d := _w("mp")
	_takt_l = float(d["takt"])
	var s := float(d["streuung"])
	var r := ego._schuss_blick().rotated(Vector3.UP, deg_to_rad(randf_range(-1.0, 1.0) * s)).rotated(ego._rechts(), deg_to_rad(randf_range(-1.0, 1.0) * s * 0.6))
	var weite := float(d["weite"])
	var e := _erster(weite, r)
	var ende := ego.hd.kamera.global_position + r * float(e[1])
	var schweif := LILA.lerp(ring_farbe(), 0.5) if ring() != "" else LILA
	ego.fx.schuss(_muendung3d(), ende, schweif, e[0] != null or float(e[1]) < weite - 0.01, Color.WHITE)
	if e[0] != null:
		var g: Gegner = e[0]
		trifft(g, float(d["schaden"]) * _sf() * float(ring_wert(ring(), "schaden", 1.0)) * _schild_bonus(), "mp", ring())
		if not is_instance_valid(g) or g._tot:
			ego._treffer_gefuehl(ende, true)
	hbild.schuss()
	_blitz = 0.05
	ego._kick += 0.009   # 8.12.: etwas mehr Rückstoß (härterer Schuss)
	klang("sonde_mp_schuss", "brakk-schuss-b", -6.0)   # 7.12. (B2): je Schuss, Abstand ≥ 0,06 s (Ton.ABSTAND_JE)
	mp_kugeln -= 1
	if mp_kugeln <= 0:
		mp_nachladen()


## 8.12. (Paul): Magazin leer – nachladen (Bilder 5–7, Klang „sonde_mp_nachladen“).
func mp_nachladen() -> void:
	if _mp_laden > 0.0 or mp_kugeln >= int(_w("mp")["magazin"]):
		return
	_mp_laden = float(_w("mp")["nachladen"])
	klang("sonde_mp_nachladen")


## 7.12. (Block B1): Laser (Rechtsklick halten) – setzt sich auf den ersten Gegner unter dem Fadenkreuz und folgt ihm,
## solange er sichtbar und in Weite ist; trifft im Takt. Ohne Ziel endet der Strahl an der Wand bzw. in der Weite.
func _laser() -> void:
	var d := _w("laser")
	var weite := float(d["weite"])
	if not _laser_haelt(_laser_ziel, weite):
		_laser_ziel = null
	if _laser_ziel == null:
		var e := _erster(weite)
		_laser_ziel = e[0]
		_laser_ende = ego.hd.kamera.global_position + ego._schuss_blick() * float(e[1])
	if _laser_ziel != null:
		_laser_ende = _mitte3d(_laser_ziel)
	_strahl_bis = _laser_ende
	if _takt_laser > 0.0:
		return
	_takt_laser = float(d["takt"])
	if _laser_ziel != null:
		var g := _laser_ziel
		trifft(g, float(d["schaden"]) * _sf() * _schild_bonus(), "laser_hand")
		if not is_instance_valid(g) or g._tot:
			ego._treffer_gefuehl(_laser_ende, true)
			_laser_ziel = null


## Sitzt der Laser noch auf `g`? Lebt, ist in Weite, im Bild und nicht hinter einer Mauer.
func _laser_haelt(g: Gegner, weite: float) -> bool:
	if g == null or not is_instance_valid(g) or g._tot or ego.spiel._geschuetzt(g):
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
	var truppen := float(d["truppen"]) * mal
	for e: Einheit in ego.ringwerk._truppen_um(ego._fuss2d(), float(d["radius"])):
		e.ring_schild = maxf(e.ring_schild if jetzt < e.ring_schild_bis else 0.0, truppen)
		e.ring_schild_bis = maxi(e.ring_schild_bis, jetzt + int(_schild_t * 1000.0))   # Truppen: Echtzeit wie Einheit.ring_schild_bis
		ego.spiel.effekte.welle(e.position, Werte.ZELLE * 0.55, SCHILD_FARBE, "heil", 0.8)
	ego.spiel.effekte.welle(ego._fuss2d(), float(d["radius"]) * Werte.ZELLE, SCHILD_FARBE, "funk", 0.6)
	ego._fov_puls = maxf(ego._fov_puls, 3.0)
	_zaehle("schild")
	if Ton.da("sonde_schild_auf"):
		klang("sonde_schild_auf")   # 7.12. (B2)
	else:
		Ton.spiele(ego.spiel, "schild_auf", 0.0, 0.0, "tc-arc")


## Treffer auf Sonde 7: der Schild nimmt den Verlust zuerst (BrakkWall.nach_treffer, vor „gefallen“).
func nach_treffer(k: Kommandant, verlust: float) -> void:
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
	var k := MeshInstance3D.new()
	var kugel := SphereMesh.new()
	kugel.radius = radius
	kugel.height = radius * 2.0
	k.mesh = kugel
	k.material_override = ego._leucht(farbe, 0.95, 3.0)
	ego.hd.add_child(k)
	k.position = p
	_geschosse.append({"p": p, "v": v, "art": art, "knoten": k, "weg": 0.0, "farbe": farbe})


func _geschosse_weiter(dt: float) -> void:
	var noch: Array = []
	for gs: Dictionary in _geschosse:
		var platzt := false
		var schritte := maxi(1, ceili((gs["v"] as Vector3).length() * dt / 0.08))
		for i in schritte:
			var alt: Vector3 = gs["p"]
			if str(gs["art"]) == "granate":
				gs["v"] = (gs["v"] as Vector3) - Vector3(0, GRANATE_SCHWERE * dt / float(schritte), 0)
			var neu: Vector3 = alt + (gs["v"] as Vector3) * dt / float(schritte)
			gs["weg"] = float(gs["weg"]) + alt.distance_to(neu)
			var z := Vector2i(floori(neu.x), floori(neu.z))
			var mauer := ego.hd.ist_hoch(z) and neu.y <= ego.hd.H and not (ego.brakk.oben and z == ego.karte.zelle_bei(ego._fuss2d()))
			var schild: bool = not ego.spiel.endkampf and neu.x < float(Werte.ZONE_SPALTEN)
			if neu.y <= 0.02 or mauer or schild or float(gs["weg"]) > 20.0 or _gegner_bei(neu) != null:
				gs["p"] = alt if mauer else neu
				platzt = true
				break
			gs["p"] = neu
		if str(gs["art"]) == "granate" and HeldWaffenbild.da("luftschlag"):
			# 7.12. (B2): Leuchtspur hinter der Granate (kurze Stücke, die verblassen)
			ego.fx.strahl(gs.get("spur", gs["p"]), gs["p"], gs["farbe"], 0.05, 0.3)
			gs["spur"] = gs["p"]
		(gs["knoten"] as Node3D).position = gs["p"]
		if platzt:
			_platzt(gs)
			(gs["knoten"] as Node).queue_free()
		else:
			noch.append(gs)
	_geschosse = noch


func _gegner_bei(p: Vector3) -> Gegner:
	for g: Gegner in ego.spiel.ego_gegner():
		if not is_instance_valid(g) or g._tot:
			continue
		var c := ego._zu3d(g.position, (ego.hd.H if ego.hd.ist_hoch(ego.karte.zelle_bei(g.position)) else 0.0) + 0.42)
		if c.distance_to(p) <= 0.4:
			return g
	return null


func _platzt(gs: Dictionary) -> void:
	var p3: Vector3 = gs["p"]
	var p := ego._zu2d(p3)
	var schaden := 0.0
	var radius := 0.0
	var quelle := str(gs["art"])
	var mit_ring := ""
	var d2 := _w("luftschlag")   # 7.12. (B1): nur noch Granaten (das Energiebündel ist weg)
	radius = float(d2["radius"]) * Werte.ZELLE
	schaden = float(d2["schaden"]) * _sf()
	quelle = "luftschlag"
	ego._trauma = minf(1.0, ego._trauma + 0.2)
	klang("sonde_granate_einschlag", "hit-boom", -6.0)   # 7.12. (B2)
	ego.spiel.effekte.flaeche(p, radius, ring_farbe())
	ego._funke(p3, 0.2 if quelle == "luftschlag" else 0.12)
	var kill := false
	var n := 0
	for g: Gegner in ego.spiel.ego_gegner().duplicate():
		if not is_instance_valid(g) or g._tot or ego.spiel._geschuetzt(g) or g.position.distance_to(p) > radius:
			continue
		if quelle == "luftschlag":
			_waffen_treffer(g, schaden, quelle)   # 20.11. (Nachtrag): Ring-Wirkung am Luftschlag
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
		var na := spell_w("luftschlag", "nachschlag")   # Sprung-Ring: zweiter Einschlag dahinter
		var v: Vector3 = gs["v"]
		if na > 0.0 and Vector2(v.x, v.z).length() > 0.01:
			var p2 := p + Vector2(v.x, v.z).normalized() * Werte.ZELLE
			ego.spiel.effekte.flaeche(p2, radius * 0.7, ring_farbe())
			for g: Gegner in ego.spiel.ego_gegner().duplicate():
				if is_instance_valid(g) and not g._tot and not ego.spiel._geschuetzt(g) and g.position.distance_to(p2) <= radius * 0.7:
					_waffen_treffer(g, schaden * na / 100.0, quelle)


## Laser (7.12., B1: dick, aus der MP-Mündung): Saum in Ringfarbe und weißer Kern, jedes Bild neu ausgerichtet.
func _strahl_zeigen(an: bool) -> void:
	if _strahl == null:
		_strahl = MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(0.085, 0.085, 1.0)
		_strahl.mesh = box
		ego.hd.add_child(_strahl)
		_strahl_kern = MeshInstance3D.new()
		var kern := BoxMesh.new()
		kern.size = Vector3(0.03, 0.03, 1.0)
		_strahl_kern.mesh = kern
		_strahl_kern.material_override = ego._leucht(Color.WHITE, 0.95, 4.0)
		ego.hd.add_child(_strahl_kern)
	_strahl.visible = an
	_strahl_kern.visible = an
	if not an:
		_strahl_an = false
		return
	if not _strahl_an or Engine.get_process_frames() % 20 == 0:
		_strahl.material_override = ego._leucht(ring_farbe(), 0.55, 3.0)   # Farbe des aktiven Rings
	_strahl_an = true
	var a := _muendung3d()
	var b := _strahl_bis
	var lang := maxf(0.05, a.distance_to(b))
	var hoch := Vector3.UP if absf((b - a).normalized().y) < 0.99 else Vector3.RIGHT
	for m: MeshInstance3D in [_strahl, _strahl_kern]:
		m.position = (a + b) / 2.0
		m.scale = Vector3(1.0 + 0.25 * sin(Time.get_ticks_msec() / 30.0), 1.0, lang)
		m.look_at_from_position(m.position, b, hoch)


# ------------------------------------------------------------------ Waffen

func _rechts_druck() -> void:
	if _nachladen > 0.0:
		return
	match waffe:
		"schrot":
			_schrot_alles()
		"sondengewehr":
			_sondenblick()
		"luftschlag":
			if _takt_l <= 0.0:
				_granate()


## Schrotflinte: `kugeln` Kugeln im Fächer, kurz und breit.
func _schrot(kugeln: int) -> void:
	var d := _w("schrot")
	_takt_l = float(d["takt"])
	_rueck = 1.0
	_blitz = 0.08
	var blick := ego._schuss_blick()
	var muendung := hbild.welt("muendung", _hand3d(false)) if hbild.gezeichnet() == "schrot" else _hand3d(false)
	var getroffen := 0
	var streu := float(d["streuung"]) * (1.0 - spell_w("schrot", "streuung") / 100.0)   # 20.11. (Nachtrag): Ziel-Ring
	var brand := spell_w("schrot", "treffer_brand")
	for i in kugeln:
		var r := blick.rotated(Vector3.UP, deg_to_rad(randf_range(-1.0, 1.0) * streu)).rotated(ego._rechts(), deg_to_rad(randf_range(-0.4, 0.4) * streu))
		var e := _erster(float(d["weite"]), r)
		ego._strahl(muendung, ego.hd.kamera.global_position + r * float(e[1]), Color("ffd9a0").lerp(ring_farbe(), 0.75) if ring() != "" else Color("ffd9a0"))
		if e[0] != null:
			if brand > 0.0 and getroffen == 0:
				brand_bei((e[0] as Gegner).position, brand, float(d["schaden"]) * _sf())   # 20.11. (Nachtrag): Brand-Ring
			_waffen_treffer(e[0], float(d["schaden"]) * _sf(), "schrot")
			getroffen += 1
	ego._kick += 0.05
	ego._trauma = minf(1.0, ego._trauma + 0.2)
	hbild.schuss()   # 7.12. (B1): Schuss-, Rückstoß-, Rauch- und Nachladebilder
	klang("sonde_schrot", "hit-pboom", -6.0)   # 7.12. (B2)


## Rechts: das ganze Magazin auf einmal, Rückstoß nach hinten oben – genau eine Mauerhöhe, ohne Akku. Danach Nachladen.
func _schrot_alles() -> void:
	var d := _w("schrot")
	_schrot(magazin * int(d["kugeln"]))
	ego.steig = sqrt(2.0 * EgoModus.SCHWERE * ego.hd.H)   # genau eine Mauerhöhe
	ego.hoehe = maxf(ego.hoehe, ego._boden() + 0.01)
	ego._flug = -Vector2(ego._vorne().x, ego._vorne().z).normalized() * 4.0
	_fallen_lassen = true   # der Sprung folgt der Schwere, nicht dem Schweben
	ego._trauma = minf(1.0, ego._trauma + 0.5)
	ego._kick += 0.12
	_zaehle("schrot_alles")
	magazin = 0
	_wegstecken()
	_nachladen = float(d["nachladen"])


## Sondengewehr links (nach dem Aufladen losgelassen): Durchschlag durch alle Gegner in einer Linie.
func _durchschlag() -> void:
	var d := _w("sondengewehr")
	var von := ego.hd.kamera.global_position
	var r := ego._schuss_blick()
	var weite := ego._strahl_bis(von, r, float(d["weite"]))
	var muendung := _muendung3d()
	if HeldWaffenbild.da("sondengewehr"):
		# 7.12. (B2): leuchtende Cyan-Kugel mit weißem Kern und kurzem Schweif; den Einschlag zeigt der Cyan-Ring der Fläche
		ego.fx.schuss(muendung, von + r * weite, SCHILD_FARBE if ring() == "" else SCHILD_FARBE.lerp(ring_farbe(), 0.5), false, Color.WHITE)
	else:
		ego._strahl(muendung, von + r * weite, ring_farbe().lightened(0.5))
		ego._strahl(muendung + Vector3(0, 0.015, 0), von + r * weite, Color.WHITE)
	var kill := false
	var letzter: Gegner = null
	var direkt := {}       # 7.12. (B1): direkt getroffen (keine Fläche obendrauf)
	var punkte: Array = []
	for g: Gegner in ego.spiel.ego_gegner().duplicate():
		if not is_instance_valid(g) or g._tot:
			continue
		var c := ego._zu3d(g.position, (ego.hd.H if ego.hd.ist_hoch(ego.karte.zelle_bei(g.position)) else 0.0) + 0.42)
		var t := (c - von).dot(r)
		if t > 0.0 and t <= weite and (von + r * t).distance_to(c) <= 0.45:
			direkt[g] = true
			punkte.append(g.position)
			_waffen_treffer(g, float(d["schaden"]) * _sf(), "sondengewehr", "", false)   # 20.11. (Nachtrag): Ring-Wirkung
			kill = kill or (not is_instance_valid(g) or g._tot)
			letzter = g if is_instance_valid(g) else letzter
	kill = _sonden_flaeche(punkte, direkt, d) or kill
	var bl := spell_w("sondengewehr", "blitz")
	if bl > 0.0 and letzter != null:
		kette(letzter, int(bl), float(d["schaden"]) * _sf() * 0.3)   # Sprung-Ring
	_rueck = 1.0
	_blitz = 0.1
	ego._kick += 0.08
	ego._fov_puls = maxf(ego._fov_puls, 6.0)
	ego._treffer_gefuehl(von + r * weite, kill)
	Ton.halte(ego.spiel, "sonde_sondengewehr", false, 0.0, 0.0, LADE_KLANG)
	klang("sonde_sondengewehr", "tc-rail", -4.0, SONDENGEWEHR_SCHUSS)   # 7.12. (B2): der Schussteil der Datei
	hbild.schuss()   # 7.12. (B2): Schuss- und Rückstoßbilder
	_verbrauche()


## 7.12. (Block B1, Paul 7.12.): Jeder Treffer des Sondengewehrs wirkt in einer kleinen Fläche („flaeche“ Felder):
## Gegner daneben nehmen von voll in der Mitte bis „rand“ × Schaden am Rand; kurzer Cyan-Ring am Treffer. true = Kill.
func _sonden_flaeche(punkte: Array, direkt: Dictionary, d: Dictionary) -> bool:
	var fl := float(d["flaeche"]) * Werte.ZELLE
	var schon := {}
	var kill := false
	for p: Vector2 in punkte:
		ego.spiel.effekte.welle(p, fl, SCHILD_FARBE, "funk", 0.35)
		for h: Gegner in ego.spiel.ego_gegner().duplicate():
			if not is_instance_valid(h) or h._tot or direkt.has(h) or schon.has(h) or ego.spiel._geschuetzt(h):
				continue
			var ab := h.position.distance_to(p)
			if ab > fl:
				continue
			schon[h] = true
			_waffen_treffer(h, float(d["schaden"]) * _sf() * lerpf(1.0, float(d["rand"]), clampf(ab / fl, 0.0, 1.0)), "sondengewehr", "", false)
			kill = kill or not is_instance_valid(h) or h._tot
	return kill


## Rechts: Sondenblick – Gegner durch Wände sichtbar (Umrisse), so gesehene nehmen von Truppen mehr Schaden.
func _sondenblick() -> void:
	var d := _w("sondengewehr")
	if _blick_bis <= 0:
		_umriss_vorher = ego.hd.umriss_an
	_blick_bis = Time.get_ticks_msec() + int((float(d["blick_sek"]) + spell_w("sondengewehr", "blick_dauer")) * 1000.0)   # 20.11. (Nachtrag): Ziel-Ring
	ego.hd.umriss_an = true
	ego.spiel.effekte.welle(ego._fuss2d(), float(d["blick_weite"]) * Werte.ZELLE, ring_farbe(), "funk", 0.8)
	_zaehle("sondenblick")
	Ton.spiele(ego.spiel, "alert", -10.0)
	_verbrauche()


func _sondenblick_weiter() -> void:
	if _blick_bis <= 0:
		return
	var jetzt := Time.get_ticks_msec()
	if jetzt >= _blick_bis:
		_blick_bis = 0
		ego.hd.umriss_an = _umriss_vorher
		return
	var weite := float(_w("sondengewehr")["blick_weite"]) * Werte.ZELLE
	for g: Gegner in ego.spiel.ego_gegner():
		if is_instance_valid(g) and not g._tot and g.position.distance_to(ego._fuss2d()) <= weite:
			g.sondenblick_bis = jetzt + 250   # gesehen, solange der Blick läuft (kurz nachwirkend)


## Luftschlag: Granate im Bogen, hoher Flächenschaden in Ringfarbe.
func _granate() -> void:
	var d := _w("luftschlag")
	_takt_l = float(d["takt"])
	_schiesse_geschoss("granate", _muendung3d(), (ego._schuss_blick() + Vector3(0, 0.15, 0)).normalized() * float(d["tempo"]), 0.12, ring_farbe())
	_rueck = 1.0
	_blitz = 0.08
	ego._kick += 0.04
	klang("sonde_granatwerfer", "hit-thud", -4.0)   # 7.12. (B2)
	hbild.schuss()   # 7.12. (B2): jede Granate = Schussbild + Rückstoß
	_verbrauche()


# ------------------------------------------------------------------ Oberfläche

func tempo_faktor() -> float:
	return 1.0


func hinweis() -> String:
	if _nachladen > 0.0:
		return "Nachladen %.1f s" % _nachladen
	if waffe == "" and _mp_laden > 0.0:
		return "MP lädt nach"   # 8.12.
	return ""


func male_waffen(g: Vector2, wpx: float) -> void:
	# 7.12. (Block B1): MP und Schrotflinte als Bild (HeldWaffenbild); fehlt es, die Platzhalter wie bisher
	if waffe == "" and HeldWaffenbild.da("mp"):
		_male_mp(g, wpx)
		return
	if waffe == "schrot" and HeldWaffenbild.da("schrot"):
		_male_schrot(g, wpx)
		_male_holo(g, hbild.px(wpx))   # 8.12.
		return
	if waffe == "sondengewehr" and HeldWaffenbild.da("sondengewehr"):
		_male_sondengewehr(g, wpx)   # 7.12. (B2)
		_male_holo(g, hbild.px(wpx))   # 8.12.
		return
	if waffe == "luftschlag" and HeldWaffenbild.da("luftschlag"):
		_male_luftschlag(g, wpx)   # 7.12. (B2)
		_male_holo(g, hbild.px(wpx))   # 8.12.
		return
	var bild := ego._bild
	var wipp := Vector2(cos(ego._gang * 0.5) * 3.0, absf(sin(ego._gang * 0.5)) * 4.0) if ego._geht else Vector2.ZERO
	var schwank := (ego._sway + Vector2(0, 7.0 * ego._delle)) * wpx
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
				_hitze_balken(Vector2(pos.x + ts.x * 0.5, pos.y - 5.0 * wpx), ts.x * 0.8, wpx)   # 20.11. (Nachtrag): Hitze an der Waffe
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
	if waffe == "sondengewehr" and _laden >= 0.0:
		var zitter := clampf(_laden / _ladezeit(), 0.0, 1.0)
		pos2 += Vector2(sin(Time.get_ticks_msec() / 20.0), cos(Time.get_ticks_msec() / 23.0)) * zitter * 1.5 * wpx
	bild.draw_texture_rect(tex2, Rect2(pos2.round(), ts2), false)
	var mund2 := pos2 + Vector2(ts2.x * 0.5, 3.0 * wpx)
	bild.draw_circle(mund2, 2.0 * wpx, Color(ring_farbe(), 0.6))
	if _blitz > 0.0:
		ego._muendungsblitz(mund2, wpx, ring_farbe())


## 7.12. (Block B1): MP – 0 Ruhe · 1 Schuss · 2–4 Rückstoß · 5–7 Nachladen · 8 Laser. Mündungslicht aus Code,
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
		var k := 1.0 - _mp_laden / float(_w("mp")["nachladen"])
		nr = 5 if k < 0.3 else (6 if k < 0.65 else 7)
		extra = Vector2(6.0, 22.0) * sin(clampf(k, 0.0, 1.0) * PI)
	elif t < takt:
		nr = 1 if t < takt * 0.3 else 2 + mini(2, int((t / takt - 0.3) / 0.7 * 3.0))
	extra += Vector2(26.0, 46.0) * hw   # Ringwechsel: die MP senkt sich nach rechts unten
	hbild.zeichne("mp", nr, g, p, hbild.rueck(takt) * 0.6, extra)
	var m := hbild.punkt("muendung")
	if nr == 1:
		hbild.licht(m, p, 1.0, LILA.lerp(ring_farbe(), 0.5) if ring() != "" else LILA)
	if _laser_an:
		hbild.licht(m, p, 0.75 + 0.25 * sin(Time.get_ticks_msec() / 40.0), ring_farbe())
	_hitze_balken(m + Vector2(18.0 * p, -8.0 * p), 22.0 * p, wpx)
	_magazin_anzeige(hbild.punkt("dps") + Vector2(-8.0 * p, -50.0 * p), p, 1.0 - hw)
	_male_holo(g, p)


## 8.12. (Paul): Ringe in der Rüstung – beim Ringwechsel hebt sich der linke Handschuh und projiziert den Holo-Ring
## (bei jeder Waffe; die MP senkt sich dabei nach rechts, siehe _male_mp).
func _male_holo(g: Vector2, p: float) -> void:
	var hw := UiBewegung.weich(_holo)
	if hw <= 0.0 or not HeldWaffenbild.da("hand_holo"):
		return
	hlinks.zeichne("hand_holo", 0, g, p, 0.0, Vector2(-10.0, 70.0) * (1.0 - hw) + Vector2(0.0, -12.0) * hw)
	male_holo_ring(hlinks.punkt("emitter"), hlinks.punkt("holo"), clampf((_holo - 0.25) / 0.75, 0.0, 1.0), f().ringe[clampi(f().gewaehlt, 0, f().ringe.size() - 1)] if not f().ringe.is_empty() else "", p)


## 8.12. (Paul): Magazin der MP – schmale Leiste (Kugeln) und Zahl an der Waffe; beim Nachladen läuft sie voll.
func _magazin_anzeige(lo: Vector2, p: float, alpha: float) -> void:
	if alpha <= 0.01 or ego._hud_aus():
		return
	var ci := ego._bild
	var voll := int(_w("mp")["magazin"])
	var anteil := float(mp_kugeln) / float(voll)
	if _mp_laden > 0.0:
		anteil = 1.0 - _mp_laden / float(_w("mp")["nachladen"])
	var breite := 26.0 * p
	var r := Rect2(lo, Vector2(breite, 2.0 * p))
	ci.draw_rect(r.grow(p * 0.5), Color(0.04, 0.05, 0.08, 0.75 * alpha))
	var farbe := Color(1.0, 0.45, 0.35) if (_mp_laden <= 0.0 and anteil < 0.25) else ring_farbe()
	ci.draw_rect(Rect2(r.position, Vector2(r.size.x * anteil, r.size.y)), Color(farbe, (0.5 if _mp_laden > 0.0 else 0.95) * alpha))
	Stil.schreibe(ci, lo + Vector2(breite + 4.0 * p, p), "…" if _mp_laden > 0.0 else str(mp_kugeln), 16, Color(Color.WHITE, 0.9 * alpha))


## 7.12. (Block B1): Schrotflinte – 1 Schuss · 2–4 Rückstoß · 8 Rauch · 5–7 Nachladen bis zum nächsten Schuss.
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
	hbild.zeichne("schrot", nr, g, p, hbild.rueck(0.2))
	if nr == 1:
		hbild.licht(hbild.punkt("muendung"), p, 1.0, Color.WHITE.lerp(ring_farbe(), 0.6) if ring() != "" else SCHILD_FARBE)


## 7.12. (Block B2): Sondengewehr – 5–7 Kern lädt (während der Ladezeit), 8 voll geladen, 1 Schuss, 2–4 Rückstoß.
func _male_sondengewehr(g: Vector2, wpx: float) -> void:
	var p := hbild.px(wpx)
	var t := hbild.seit_schuss()
	var lz := _ladezeit()
	var nr := 0
	var extra := Vector2.ZERO
	if t < 0.06:
		nr = 1
	elif t < 0.2:
		nr = 2 + mini(2, int((t - 0.06) / 0.047))
	elif _laden >= lz:
		nr = 8
		extra = Vector2(sin(Time.get_ticks_msec() / 20.0), cos(Time.get_ticks_msec() / 23.0)) * 0.25   # voll: zittert
	elif _laden >= 0.0:
		nr = 5 + mini(2, int(_laden / maxf(0.01, lz) * 3.0))
	hbild.zeichne("sondengewehr", nr, g, p, hbild.rueck(0.25), extra)
	var m := hbild.punkt("muendung")
	if nr == 1:
		hbild.licht(m, p, 1.0, SCHILD_FARBE)
	elif nr == 8:
		hbild.licht(m, p, 0.5 + 0.2 * sin(Time.get_ticks_msec() / 60.0), SCHILD_FARBE)


## 7.12. (Block B2): Luftschlag – solange die Sonde oben ist: 1 Schuss je Granate, 2–4 Rückstoß, 5–7 Trommel lädt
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
	hbild.zeichne("luftschlag", nr, g, p, hbild.rueck(0.2))
	if nr == 1:
		hbild.licht(hbild.punkt("muendung"), p, 1.0, ring_farbe())


## 20.11. (Nachtrag): Hitzebalken über der Laserwaffe – füllt sich beim Feuern, rot ab 75 % und während der Sperre.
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


## 20.11. (Nachtrag): Sekunden Dauerfeuer bis zur Überhitzung (Werte.SONDE7["hitze"], ab Stufe "spaet_ab" länger).
func _hitze_sek() -> float:
	var h := _w("hitze")
	return float(h["sek_spaet"] if f().stufe >= int(h["spaet_ab"]) else h["sek"])


## Über allem: Ladering, Lasermarke, Schild, Luftschlag-Zeit, Nachladen (Hitze: Balken an der Waffe, 20.11. Nachtrag).
func male_oben(g: Vector2) -> void:
	if ego._hud_aus() or not ego._frei():
		return
	_schild_bild(g)   # 7.12. (B1)
	var bild := ego._bild
	var m := (g / 2.0).round()
	var px := maxf(2.0, floorf(g.y / 150.0))
	if waffe == "sondengewehr" and _laden >= 0.0:
		var a := clampf(_laden / _ladezeit(), 0.0, 1.0)
		var rr := 12.0 * px
		bild.draw_arc(m, rr, 0.0, TAU, 40, Color(1, 1, 1, 0.14), px * 0.6)
		bild.draw_arc(m, rr, -PI / 2.0, -PI / 2.0 + TAU * a, 40, Color.WHITE if a >= 1.0 else ring_farbe(), px)
		if a >= 1.0:
			Stil.schreibe_mittig(bild, m - Vector2(0, rr + 6.0 * px), "loslassen", 16, Color.WHITE)
	var kam := ego.hd.kamera
	for gv: Variant in ([_laser_ziel] if _laser_an and _laser_ziel != null else []):   # 7.12. (B1): Marke am Laserziel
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
		Stil.schreibe_mittig(bild, Vector2(g.x / 2.0, g.y * 0.62), "LUFTSCHLAG %d s · %d Granaten" % [ceili(rest), magazin], 20, ring_farbe())
	if _blick_bis > 0:
		Stil.schreibe_mittig(bild, Vector2(g.x / 2.0, g.y * 0.16), "SONDENBLICK %d s" % ceili(float(_blick_bis - Time.get_ticks_msec()) / 1000.0), 18, ring_farbe())


## 7.12. (Block B1): Schild – sechseckiger Cyan-Schimmer am Bildrand (stärker, je voller), beim Aufbau ein Puls von der
## Mitte nach außen, Treffer lassen den Rand aufblitzen und Funken sprühen; beim Bruch verglimmt er kurz.
func _schild_bild(g: Vector2) -> void:
	var jetzt := Time.get_ticks_msec()
	var an := schild_an()
	var seit := float(jetzt - _schild_start) / 1000.0
	var treffer := clampf(1.0 - float(jetzt - _schild_treffer) / 220.0, 0.0, 1.0)
	if not an and treffer <= 0.0:
		return
	var ci := ego._bild
	var px := maxf(2.0, floorf(g.y / 150.0))
	var anteil := clampf(_schild_hp / maxf(1.0, _schild_max), 0.0, 1.0) if an else 0.0
	var puls := 0.5 + 0.5 * sin(jetzt / 180.0)
	var a := (0.10 + 0.08 * puls) * (0.35 + 0.65 * anteil) + 0.45 * treffer
	var r := 7.0 * px
	var w := sqrt(3.0) * r
	var tiefe := 2.6 * r
	var zeile := 0
	var y := 0.0
	while y < g.y + r:
		var x := (w * 0.5) if zeile % 2 == 1 else 0.0
		while x < g.x + w:
			var rand := minf(minf(x, g.x - x), minf(y, g.y - y))
			if rand < tiefe:
				var al := a * (1.0 - maxf(0.0, rand) / tiefe)
				var pts := PackedVector2Array()
				for i in 7:
					var wk := PI / 6.0 + i * PI / 3.0
					pts.append((Vector2(x, y) + Vector2(cos(wk), sin(wk)) * (r - px)).round())
				ci.draw_polyline(pts, Color(SCHILD_FARBE.lightened(0.3 * treffer), al), px * 0.5)
			x += w
		y += r * 1.5
		zeile += 1
	if an and seit < 0.45:   # Puls beim Aufbau
		var k := seit / 0.45
		var m := g / 2.0
		var rr := lerpf(0.15, 0.75, k) * g.length()
		var pts2 := PackedVector2Array()
		for i in 7:
			var wk := PI / 6.0 + i * PI / 3.0
			pts2.append(m + Vector2(cos(wk), sin(wk)) * rr)
		ci.draw_polyline(pts2, Color(SCHILD_FARBE.lightened(0.4), 0.7 * (1.0 - k)), px * 1.5)
	if treffer > 0.0:   # Funken am Rand
		for i in 14:
			var seite := randi() % 4
			var q := Vector2(randf() * g.x, randf() * tiefe) if seite == 0 else (Vector2(randf() * g.x, g.y - randf() * tiefe) if seite == 1
				else (Vector2(randf() * tiefe, randf() * g.y) if seite == 2 else Vector2(g.x - randf() * tiefe, randf() * g.y)))
			ci.draw_rect(Rect2(q.round(), Vector2(px, px)), Color(Color.WHITE if i % 3 == 0 else SCHILD_FARBE, treffer))


## 20.11. (Nachtrag): Fähigkeiten-Leiste wie bei Brakk (ego_modus._faehigkeiten) – hier nur Rest, Text darüber, läuft.
func leiste_info(was: String) -> Array:
	var welle := int(ego.spiel.welle)
	match was:
		"schub":
			return [_schub_rest / float(_w("schub")["abkling"]), "", false]
		"teleport":
			return [0.0 if not luftschlag_an() and _tele_rest <= 0.0 else (1.0 if luftschlag_an() else _tele_rest / float(_w("teleport")["abkling"])), "", false]
		"hand_links":   # 8.12.: MP – Magazin, beim Nachladen läuft der Rest
			return [_mp_laden / float(_w("mp")["nachladen"]) if _mp_laden > 0.0 else 0.0, "%d" % mp_kugeln if _mp_laden <= 0.0 else "", false]
		"hand_rechts":   # 7.12. (B1): Laser – gesperrt nach dem Überhitzen, darüber die Hitze
			return [_sperre / float(_w("hitze")["pause"]) if _sperre > 0.0 else 0.0, ("%d %%" % roundi(_hitze * 100.0)) if _hitze > 0.05 and _sperre <= 0.0 else "", _laser_an]
		"schild":   # 7.12. (B1)
			return [0.0 if schild_an() else _schild_rest / float(_w("schild")["abkling"]), ("%d" % ceili(_schild_hp)) if schild_an() else "", schild_an()]
		"schrot", "sondengewehr", "luftschlag":
			if waffe == was:
				return [0.0, "%d" % magazin, true]
			if was == "luftschlag":
				return [1.0 if _luft_welle == welle else 0.0, "ab R.%d" % (welle + 1) if _luft_welle == welle else "", false]
			return [float(cd.get(was, 0.0)) / float(_w(was)["abkling"]), "", false]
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
	Stil.schreibe(bild, Vector2(ab.end.x + 6.0, ab.get_center().y), "Akku", 13, Stil.TEXT_BLASS)
	ego.ringwerk._ringleiste(g)


func werte_zeilen() -> Dictionary:
	var schaden := 0.0
	var pro_sek := 0.0
	match waffe:
		"":
			var d := _w("mp" if not _laser_an else "laser")   # 7.12. (B1): MP, beim Laser dessen Werte
			schaden = float(d["schaden"]) * _sf() * (float(ring_wert(ring(), "schaden", 1.0)) if not _laser_an else 1.0) * _schild_bonus()
			pro_sek = 1.0 / float(d["takt"])
		"schrot":
			schaden = float(_w("schrot")["schaden"]) * _sf() * float(_w("schrot")["kugeln"])
			pro_sek = 1.0 / float(_w("schrot")["takt"])
		"sondengewehr":
			schaden = float(_w("sondengewehr")["schaden"]) * _sf()
			pro_sek = 1.0 / _ladezeit()
		"luftschlag":
			schaden = float(_w("luftschlag")["schaden"]) * _sf()
			pro_sek = 1.0 / float(_w("luftschlag")["takt"])
	var zusatz: Array = [
		["Waffe: " + str(Werte.SONDE7_WAFFEN_NAME[waffe]) + ("" if waffe == "" else " · %d" % magazin), ring_farbe() if waffe != "" else Stil.TEXT],
		["MP: " + (EgoModus.ring_kurz(ring()) if ring() != "" else "ohne Ring") + " · %d/%d" % [mp_kugeln, int(_w("mp")["magazin"])], ring_farbe()],
		["Akku %d %%" % roundi(100.0 * akku / float(_w("schweben")["akku"])), SONDE_FARBE],
	]
	if schild_an():
		zusatz.append(["Schild %d" % ceili(_schild_hp), SCHILD_FARBE])
	return {"zeilen": [
		["schaden", "Schaden", "%.0f" % schaden, []],
		["takt", "Schüsse/s", ("%.1f" % pro_sek).replace(".", ","), []],
		["dps", "Schaden/s", "%.0f" % (schaden * pro_sek), []],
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
		EgoModus._vieleck(img, [Vector2(15, 42), Vector2(25, 42), Vector2(25, 45), Vector2(15, 45)], cyan)   # 20.11. (Paul): Leuchtband – nimmt die Ringfarbe an
	EgoModus._umranden(img)
	return img


## Mitte eines Gegners in 3D (oben auf einer Mauer entsprechend höher).
func _mitte3d(g: Gegner) -> Vector3:
	return ego._zu3d(g.position, (ego.hd.H if ego.hd.ist_hoch(ego.karte.zelle_bei(g.position)) else 0.0) + 0.42)
