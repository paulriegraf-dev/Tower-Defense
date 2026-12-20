class_name TurmBild
extends Node2D
## Neue Grafik (16.11.): ein Turm als Bild im Stil der Truppen (Pixel ×2).
## Steht y-sortiert zwischen den Figuren, damit er Figuren dahinter verdeckt. Position = Fußpunkt des Turms.
## Gefechtsturm: 8 Richtungen, dreht sich zum Ziel und spielt beim Schuss seine Animation; Stufe 2 und 3 mit eigenem Bild.

const GEF_ZEILE := {"S": 0, "E": 1, "N": 2, "W": 3, "SE": 4, "NE": 5, "NW": 6, "SW": 7}
const GEF_SCHUSS_SEK := 0.75
const GEF_STUFE_BILD_SEK := 0.05   # Stufe 2/3: vier Schussbilder (Blitz, Rückstoß, Rauch, Ruhe) je so lang
## Mündung je Blick (Spalte im Blatt, Reihenfolge wie GEF_ZEILE) und Stufenreihe, in Pixeln des 68er-Bilds (16.11.)
const MUENDUNG := [
	[Vector2(32, 26), Vector2(56, 24), Vector2(38, 21), Vector2(12, 24), Vector2(58, 35), Vector2(54, 17), Vector2(14, 17), Vector2(12, 35)],
	[Vector2(34, 25), Vector2(56, 27), Vector2(36, 20), Vector2(12, 27), Vector2(58, 35), Vector2(56, 16), Vector2(12, 16), Vector2(12, 35)],
	[Vector2(33, 26), Vector2(61, 25), Vector2(34, 15), Vector2(7, 25), Vector2(57, 40), Vector2(58, 11), Vector2(10, 11), Vector2(11, 40)],
	[Vector2(36, 36), Vector2(62, 24), Vector2(35, 12), Vector2(7, 24), Vector2(54, 36), Vector2(57, 13), Vector2(12, 13), Vector2(16, 36)],
	[Vector2(36, 34), Vector2(60, 25), Vector2(36, 12), Vector2(9, 25), Vector2(53, 33), Vector2(52, 15), Vector2(14, 15), Vector2(16, 33)],
]
const GEF_ANKER := Vector2(33, 55)
## Bild und Fußpunkt (Pixel im Bild) je Turmart
const BILDER := {
	"lanze": ["tuerme/lanze.png", Vector2(28, 61)],
	"lan_s2": ["tuerme/lan_s2.png", Vector2(28, 61)],
	"lan_durchschlag": ["tuerme/lan_durchschlag.png", Vector2(29, 61)],
	"lan_doppel": ["tuerme/lan_doppel.png", Vector2(29, 61)],
	"frost": ["tuerme/frost.png", Vector2(30, 59)],
	"heil": ["tuerme/heil.png", Vector2(27, 61)],
	"funk": ["tuerme/funk.png", Vector2(31, 61)],
}

## animiertes Blatt je Turmart – Zeilen Stufe 1, 2, dann die Stufe-3-Fähigkeiten in der Reihenfolge `s3`,
## Spalten 4 Ruhebilder + 4 Pulsbilder, Zelle 64. Fehlt das Blatt, gilt BILDER (Standbild, Stufen als Punkte).
const BLAETTER := {
	"frost": {"blatt": "tuerme/frost_v2.png", "anker": Vector2(30, 59), "s3": ["schockfrost", "sproede", "laehmung"], "s4": ["speicher"]},
	"funk": {"blatt": "tuerme/funk_v2.png", "anker": Vector2(31, 61), "s3": ["verstaerker", "peilsender", "einsatz"], "s4": ["netz"]},
	"heil": {"blatt": "tuerme/heil_v2.png", "anker": Vector2(27, 61), "s3": ["lazarett", "instand", "weitbereich", "schutzpuls"], "s4": ["munition"]},
	"lanze": {"blatt": "tuerme/lanze_v2.png", "anker": Vector2(28, 61), "s3": ["durchschlag", "doppelstrahl", "thermo"], "s4": ["fokus"]},
}
const GEF_REIHE := {"doppelschuss": 1, "bresche": 3, "salve": 4}   # Zeile in gef_stufen.png (Stufe 2: 0, sonst 2)
## Aufsatz der Stufe-2-Wahl neben dem Sockel: Zeile je Turmart, Spalte = Reihenfolge in Werte.TURM_STUFE_2_WAHL (werkzeuge/turm_blaetter.py)
const AUFSATZ_BLATT := "tuerme/aufsaetze.png"
const AUFSATZ_ZEILE := {"geschuetz": 0, "lanze": 1, "frost": 2, "heil": 3, "funk": 4}
const RUHE_SEK := 0.2    # je Ruhebild
const HOLO_BIND_SEK := 0.09   # Holo-Reiter: je Bild der Bindungs-Animation
const PULS_SEK := 0.08   # je Pulsbild (nach `puls()` bzw. `feuert()`)
## Schildgenerator (keine Stufen): 4 Ruhebilder nebeneinander, Kern pulst; sonst das Standbild
const SCHILD_BLATT := "tuerme/schild_v2.png"


## Bild und Ausschnitt des Schildgenerators auf `z` (karte.gd und hd_ansicht.gd zeichnen ihn).
static func schild_bild(k: Karte) -> Texture2D:
	return k.neu_bild(SCHILD_BLATT if ResourceLoader.exists(Werte.NEU + SCHILD_BLATT) else "tuerme/schild.png")


static func schild_quelle(z: Vector2i) -> Rect2:
	if not ResourceLoader.exists(Werte.NEU + SCHILD_BLATT):
		return Rect2(0, 0, 64, 64)
	return Rect2(posmod(int(Time.get_ticks_msec() / 1000.0 / RUHE_SEK) + z.x * 3 + z.y * 5, 4) * 64, 0, 64, 64)

## Bildmaßstab je Turmart (Standard 2) – Truppenturm 70 %, PliPlop 75 %
const MASSSTAB := {"truppen": 1.4, "pliplop": 1.5}

static func massstab(art: String) -> float:
	return float(MASSSTAB.get(art, 2.0))


var karte: Karte
const KIPP_FAHRT := 0.07     # PliPlop rollt: so weit lehnt er sich in die Fahrt (Bogenmaß) …
const KIPP_STOSS := 2.4      # … Schwung der Neigung und der Stauchung beim Anfahren, Abbiegen und Bremsen …
const STAUCH_STOSS := 1.5
const STAUB_WEG := 15.0      # … und alle so viele Bildpunkte ein Staubwölkchen
var zelle := Vector2i.ZERO
var blick := 0         # Zeile im Gefechtsturm-Blatt
var schuss := -1.0     # Sekunden seit dem letzten Schuss (< 0 = Ruhe)
var _beiwerk_stand := 0
var _bild: Sprite2D    # das Turmbild selbst (Sprite, damit die HD-2D-Ansicht es übernehmen kann)
var _krone: Sprite2D = null    # Stufe 4 – goldene Krone …
var _zusatz: Sprite2D = null   # … und eine Zusatzform je Turmart (Platzhalter.turm4_zusatz)
var _punkte: Sprite2D = null   # Truppenturm – Werkschutz-Punkte (auch in HD-2D)
var _aufsatz: Sprite2D = null  # Formturm – Aufsatz der Stufe-2-Wahl
var _neben: Sprite2D = null    # Truppenturm – Anbauten des Nebenpfads
var _hub := 0.0                # … und so viele Bildpunkte hebt er sich beim Stampfen (negativ = staucht sich)
var _stampf_tw: Tween = null
var tf: Turmfeuer = null       # PliPlop – Rollen, Reiter, Treffer (main setzt es)
var _pp_aufsatz: Sprite2D = null   # Aufsätze je Pfad (PliplopBild) …
var _pp_gesicht: Sprite2D = null   # … Gesicht auf dem Display …
var _pp_aufsatz2: Sprite2D = null   # Aufsätze des Nebenpfads
var _fahrt := Vector2.ZERO         # PliPlop rollt: Fahrtrichtung im letzten Bild (ZERO = steht)
var _kipp := 0.0                   # Neigung (Bogenmaß) und Stauchung als gedämpfte Federn, nur Bild …
var _kipp_v := 0.0
var _stauch := 0.0
var _stauch_v := 0.0
var _staub_ort := Vector2.INF      # … und wo das letzte Staubwölkchen lag
var _staub_seite := 1.0
var _pp_reiter: Array[Sprite2D] = []   # … und die Holo-Reiter des Karussells


## Der Turm schießt auf `ziel` (Weltkoordinaten): zum Ziel drehen und die Schuss-Animation starten.
func feuert(ziel: Vector2) -> void:
	var r := ziel - (position + Vector2(0, -24))
	var w := rad_to_deg(atan2(r.x, r.y))
	var namen := ["S", "SE", "E", "NE", "N", "NW", "W", "SW"]   # sprache: fest
	blick = GEF_ZEILE[namen[posmod(roundi(w / 45.0), 8)]]
	schuss = 0.0


## Turm ohne Richtung (Frost, Heil …) pulst einmal – die Pulsbilder seines Blatts.
func puls() -> void:
	schuss = 0.0


func _ready() -> void:
	_bild = Sprite2D.new()
	_bild.centered = false
	_bild.scale = Vector2(2, 2)
	_bild.region_enabled = true
	add_child(_bild)


func _process(delta: float) -> void:
	if schuss >= 0.0:
		schuss += delta
		if schuss >= GEF_SCHUSS_SEK:
			schuss = -1.0
	var ist_pp := str(karte.turm_art.get(zelle, "")) == "pliplop"
	var plop: bool = ist_pp and karte.plop_rest > 0.0 and karte.spiel.held_aura.plop(zelle)   # Großer Plop
	var form: Vector2i = karte.spiel.held_aura.plop_form(zelle) if plop else Karte.KEINE   # „Formwandel“
	var b := bild_info(karte, zelle if form == Karte.KEINE else form, blick, schuss, 1.0)
	var pp := ist_pp and form == Karte.KEINE and Platzhalter.pp_neu()
	if pp:
		b = _pp_zustand(b)
		_pp_federn(delta)
	var ms := massstab(str(karte.turm_art.get(zelle if form == Karte.KEINE else form, "")))
	if plop:
		ms *= karte.spiel.held_aura.plop_groesse()
	_bild.scale = Vector2(ms, ms)
	_bild.texture = TruppenGrafik.turm_licht(b["bild"], karte, zelle)   # Besatzung
	_bild.region_rect = b["quelle"]
	_bild.offset = -(b["anker"] as Vector2)
	_bild.modulate = b["farbe"] if not plop else (b["farbe"] as Color).lightened(0.25 + 0.15 * sin(Time.get_ticks_msec() / 90.0))   # Freude-Leuchten
	_truppen_neben(b, ms)
	if _hub != 0.0:
		_bild.offset.y -= maxf(0.0, _hub) / ms
		_bild.scale.y = ms * (1.0 + minf(0.0, _hub) * 0.03)
	_aufsatz_pflegen(b, ms, plop)
	_stufe4(b)
	if pp or _pp_aufsatz != null:
		_pp_beiwerk(b, ms, pp)
	_werkschutz_punkte()
	var stand := [karte.turm_art.get(zelle), karte.turm_stufe.get(zelle), karte.turm_aktiv(zelle)].hash()
	if stand != _beiwerk_stand:
		_beiwerk_stand = stand
		queue_redraw()


## PliPlop – Neigung beim Rollen: Der Kasten bleibt beim Anfahren zurück, lehnt sich in die Fahrt, kippt beim Bremsen nach
## vorn und schwingt aus. Jede Änderung der Fahrtrichtung stößt die Federn an. Dazu Staub an den Rädern. Nur Bild.
func _pp_federn(delta: float) -> void:
	if tf == null:
		return
	var r: Array = tf.pp_roll_punkt(zelle)
	var rollt: bool = r[0] != Vector2.INF
	var jetzt: Vector2 = r[1] if rollt else Vector2.ZERO
	if not rollt and tf.pp_ankunft.has(zelle):   # eben angekommen: Dieses Bild ist neu, die Fahrt kannte nur das alte
		_fahrt = tf.pp_ankunft[zelle]
		_kipp = KIPP_FAHRT * _fahrt.x
		tf.pp_ankunft.erase(zelle)
	if jetzt != _fahrt:
		var ruck := jetzt - _fahrt
		_kipp_v -= ruck.x * KIPP_STOSS
		_stauch_v -= ruck.length() * STAUCH_STOSS
		if tf.pp_flughoehe(zelle) <= 0.0:
			var vorn := jetzt if rollt else -_fahrt
			for seite: float in [-1.0, 1.0]:
				_staub(position - vorn * 10.0 + vorn.orthogonal() * 11.0 * seite, 0.9)
		_fahrt = jetzt
	if rollt and float(tf.pp_rollt[zelle]["flug"]) <= 0.0 and (_staub_ort == Vector2.INF or position.distance_to(_staub_ort) > STAUB_WEG):
		_staub_seite = -_staub_seite
		_staub(position - jetzt * 14.0 + jetzt.orthogonal() * 7.0 * _staub_seite, 0.75)
	var ziel := KIPP_FAHRT * jetzt.x
	if absf(_kipp - ziel) + absf(_kipp_v) * 0.1 + absf(_stauch) + absf(_stauch_v) * 0.1 < 0.004:
		_kipp = ziel
		_kipp_v = 0.0
		_stauch = 0.0
		_stauch_v = 0.0
	else:
		var schritte := ceili(minf(delta, 0.25) / 0.016)   # kleine Schritte: bleibt auch bei vierfachem Tempo ruhig
		var dt := minf(delta, 0.25) / maxi(1, schritte)
		for i in schritte:
			_kipp_v += ((ziel - _kipp) * 170.0 - _kipp_v * 9.0) * dt
			_kipp += _kipp_v * dt
			_stauch_v += (-_stauch * 260.0 - _stauch_v * 13.0) * dt
			_stauch += _stauch_v * dt
	rotation = _kipp
	scale = Vector2(1.0 - _stauch * 0.5, 1.0 + _stauch)


func _staub(ort: Vector2, groesse: float) -> void:
	_staub_ort = position
	HeldFx.zeige(karte.spiel, "staub", ort - Vector2(0, 24), Color.WHITE, 0.0, groesse)   # position liegt 24 unter der Feldmitte


## PliPlop – rollt er ([E] der Figur), fährt das Bild den Rollweg entlang (Blatt „rollen“, Richtung
## der Fahrt); liegt die Breitwalze K.o., ist er grau.
func _pp_zustand(b: Dictionary) -> Dictionary:
	var ort := karte.mitte(zelle) + Vector2(0, 24)
	if tf != null:
		var r: Array = tf.pp_roll_punkt(zelle)
		if r[0] != Vector2.INF:
			ort = (r[0] as Vector2) + Vector2(0, 24)
			var dir: Vector2 = r[1]
			var namen := ["S", "SE", "E", "NE", "N", "NW", "W", "SW"]   # sprache: fest
			var w := rad_to_deg(atan2(dir.x, dir.y))
			var reihe := int(Platzhalter.PP_NEU_ZEILE[namen[posmod(roundi(w / 45.0), 8)]])
			var nr := int(Time.get_ticks_msec() / 100) % 7
			b["pp_blatt"] = Platzhalter.pp_blatt("rollen", Werte.pp_pfad(str(karte.turm_faehigkeit.get(zelle, ""))), int(karte.turm_stufe.get(zelle, 1)))
			b["bild"] = karte.neu_bild(b["pp_blatt"])
			b["anker"] = (b["anker"] as Vector2) + Vector2(0, tf.pp_flughoehe(zelle) / 2.0)
			b["quelle"] = Rect2(nr * Platzhalter.PP_NEU_ZELLE, reihe * Platzhalter.PP_NEU_ZELLE, Platzhalter.PP_NEU_ZELLE, Platzhalter.PP_NEU_ZELLE)
	if position != ort:
		position = ort
	if karte.pp_ko.has(zelle):
		b["farbe"] = (b["farbe"] as Color) * Color(0.5, 0.5, 0.56)
	return b


## Aufsätze, Gesicht und Holo-Reiter über dem Grundbild (Sprite2D, damit HD-2D sie zeigt).
func _pp_beiwerk(b: Dictionary, ms: float, an: bool) -> void:
	if _pp_aufsatz == null:
		_pp_aufsatz = _pp_sprite()
		_pp_aufsatz2 = _pp_sprite()
		_pp_gesicht = _pp_sprite()
		for i in 3:
			var r := _pp_sprite()
			r.visible = false
			r.texture = karte.neu_bild("fx/holo_reiter.png")
			r.region_enabled = true
			_pp_reiter.append(r)
	var pfad := Werte.pp_pfad(str(karte.turm_faehigkeit.get(zelle, "")))
	var stufe := int(karte.turm_stufe.get(zelle, 1))
	var off := -(b["anker"] as Vector2)
	var farbe: Color = b["farbe"]
	for sp: Sprite2D in [_pp_aufsatz, _pp_aufsatz2, _pp_gesicht]:
		sp.scale = Vector2(ms, ms)
		sp.offset = off
		sp.modulate = Color(1, 1, 1, farbe.a)
	# hat der Pfad ein eigenes Blatt (PixelLab, 8 Richtungen), trägt das Bild die Aufsätze schon selbst
	_pp_aufsatz.texture = PliplopBild.aufsatz(pfad, stufe) if an and not Platzhalter.pp_eigenes_blatt(pfad, stufe) else null
	_pp_aufsatz.visible = _pp_aufsatz.texture != null
	var neben: Dictionary = karte.pp_neben.get(zelle, {})
	_pp_aufsatz2.texture = PliplopBild.aufsatz(str(neben.get("pfad", "")), int(neben.get("stufe", 0)) + 1, true) if an and not neben.is_empty() else null
	_pp_aufsatz2.visible = _pp_aufsatz2.texture != null
	var ausdruck := PliplopBild.ausdruck(pfad, stufe)
	var jetzt := Time.get_ticks_msec()
	if karte.pp_ko.has(zelle):
		ausdruck = "ko"
	elif karte.plop_rest > 0.0:
		ausdruck = "freude"
	elif (tf != null and jetzt - int(tf.pp_treffer_ms.get(zelle, -100000)) < 180) or (jetzt + zelle.x * 977) % 4200 < 130:
		ausdruck = "blinzeln"   # bei Treffer und ab und zu
	var zeile := int((b["quelle"] as Rect2).position.y / Platzhalter.PP_NEU_ZELLE)
	# auch auf den Pfadblättern das Gesicht aus Code (Ausdruck je Pfad, Blinzeln, Freude, K.o.)
	if not an:
		_pp_gesicht.texture = null
	elif Platzhalter.pp_eigenes_blatt(pfad, stufe):   # Pfadblatt – Display je Bild eingemessen
		var q: Rect2 = b["quelle"]
		_pp_gesicht.texture = PliplopBild.gesicht_blatt(str(b.get("pp_blatt", "")).get_file().get_basename(), zeile, int(q.position.x / Platzhalter.PP_NEU_ZELLE), ausdruck)
	else:
		_pp_gesicht.texture = PliplopBild.gesicht(ausdruck, zeile)
	_pp_gesicht.visible = _pp_gesicht.texture != null
	var reiter: Array = tf.pp_reiter.get(zelle, []) if (an and tf != null and (pfad == "karussell" or str(neben.get("pfad", "")) == "karussell") and not tf.pp_rollt.has(zelle)) else []
	for i in 3:
		var r := _pp_reiter[i]
		var e: Einheit = reiter[i] if i < reiter.size() and is_instance_valid(reiter[i]) else null
		r.visible = e != null and Karussell.TRUPPEN.has(e.truppe_typ)
		if not r.visible:
			continue
		# Holo-Reiter im Look seiner Truppe: vier Ruhebilder, beim Binden baut er sich in fünf Bildern auf
		var seit := tf.karussell.bindung_sek(zelle, e)
		var spalte := 4 + int(seit / HOLO_BIND_SEK) if seit < HOLO_BIND_SEK * 5.0 else (jetzt / 140 + i) % 4
		r.region_rect = Rect2(spalte * 48, Karussell.TRUPPEN.find(e.truppe_typ) * 48, 48, 48)
		r.flip_h = i == 1
		r.scale = Vector2(ms, ms)
		# Flimmern über die Helligkeit, nicht über Alpha: HD-2D schneidet alles unter 0,5 Alpha weg
		r.modulate = Color(Color.WHITE * (0.95 + 0.1 * sin(jetzt / 70.0 + i * 2.0)), 0.9)
		# Auf den Sattel (Kopf oben ≈ Zeile 11 des Blatts; Unterkante des Reiters = Zeile 40 seiner Zelle). Die Höhe steckt im
		# offset, nicht in position: HD-2D legt die Position auf den Boden (ein Versatz nach oben würde dort nach Norden rutschen).
		var x := 0.0 if reiter.size() < 2 else ((-13.0 if i == 0 else 13.0) if reiter.size() == 2 else (i - 1) * 19.0)
		r.position = Vector2(x * ms, 0.0)
		r.offset = Vector2(-24.0, 11.0 - (b["anker"] as Vector2).y - 40.0)


func _pp_sprite() -> Sprite2D:
	var sp := Sprite2D.new()
	sp.centered = false
	add_child(sp)
	return sp


## Aufsatz der Stufe-2-Wahl am Sockel. Er steht links vorn (Heilturm: rechts); zielt der Gefechtsturm nach links,
## wechselt er auf die andere Seite, damit das Rohr frei bleibt.
func _aufsatz_pflegen(b: Dictionary, ms: float, plop: bool) -> void:
	var art := str(karte.turm_art.get(zelle, ""))
	var wahl := str(karte.turm_wahl2.get(zelle, ""))
	var da := wahl != "" and int(karte.turm_stufe.get(zelle, 1)) >= 2 and AUFSATZ_ZEILE.has(art) and not plop
	if _aufsatz == null:
		if not da:
			return
		_aufsatz = _pp_sprite()
		_aufsatz.region_enabled = true
	_aufsatz.visible = da
	if not da:
		return
	var anker: Vector2 = b["anker"]
	var seite := art == "geschuetz" and blick in [GEF_ZEILE["W"], GEF_ZEILE["SW"]]
	_aufsatz.texture = karte.neu_bild(AUFSATZ_BLATT)
	_aufsatz.region_rect = Rect2((Werte.TURM_STUFE_2_WAHL[art] as Dictionary).keys().find(wahl) * 68, int(AUFSATZ_ZEILE[art]) * 68, 68, 68)
	_aufsatz.flip_h = seite
	_aufsatz.scale = Vector2(ms, ms)
	_aufsatz.offset = Vector2(anker.x - 68.0 if seite else -anker.x, -anker.y)
	_aufsatz.modulate = b["farbe"]


## Stufe-4-Formturm (Irrtürmer) – Krone über dem Turm und eine goldene Zusatzform je Turmart.
## Beide sind Sprite2D, also auch in der HD-2D-Ansicht zu sehen; der goldene Rahmen am Boden kommt aus _beiwerk.
func _stufe4(b: Dictionary) -> void:
	var st4 := int(karte.turm_stufe.get(zelle, 1)) >= 4
	if st4 and _krone == null:
		_krone = Platzhalter.kronen_sprite(0.0, 2.0)
		add_child(_krone)
		_zusatz = Sprite2D.new()
		_zusatz.texture = Platzhalter.turm4_zusatz(str(karte.turm_art.get(zelle, "geschuetz")))
		_zusatz.centered = false
		_zusatz.scale = Vector2(2, 2)
		add_child(_zusatz)
	if _krone == null:
		return
	_krone.visible = st4
	var art := str(karte.turm_art.get(zelle, "geschuetz"))
	_zusatz.visible = st4 and not art in ["pliplop", "truppen"] and not eigene_form4(art, str(karte.turm_stufe4.get(zelle, "")))   # die tragen ihren Ausbau schon im Bild
	var oben := (b["anker"] as Vector2).y   # Bildpixel vom Fußpunkt bis zur Oberkante (das Bild ist zweifach skaliert)
	if str(karte.turm_art.get(zelle, "")) == "pliplop":
		# PliPlop ist 1,5-fach skaliert und sein Blatt hat oben leere Zeilen – Krone direkt über die Aufsätze
		oben = (oben - 2.0) * massstab("pliplop") / 2.0
		if tf != null and not (tf.pp_reiter.get(zelle, []) as Array).is_empty():
			oben += 24.0   # über den Holo-Reitern
	if str(karte.turm_art.get(zelle, "")) == "truppen":
		oben = oben * massstab("truppen") / 2.0 + 8.0   # über den Besatzungspunkten
	_krone.offset = Vector2(-8, -11 - oben - 2.0)
	_zusatz.offset = Vector2(6, -oben * 0.7)


## Truppenturm: Kisten bzw. Platten des Nebenpfads am Sockel (Stufe 1 links, Stufe 2 auf beiden Seiten).
func _truppen_neben(b: Dictionary, ms: float) -> void:
	var neben: Dictionary = karte.pp_neben.get(zelle, {}) if str(karte.turm_art.get(zelle, "")) == "truppen" else {}
	if neben.is_empty():
		if _neben != null:
			_neben.visible = false
		return
	if _neben == null:
		_neben = _pp_sprite()
	_neben.visible = true
	_neben.texture = karte.neu_bild("tuerme/truppen_neben_%s%d.png" % [neben["pfad"], int(neben["stufe"])])
	_neben.scale = Vector2(ms, ms)
	_neben.offset = -(b["anker"] as Vector2)
	_neben.modulate = b["farbe"]


## Stampfwerk des Truppenturms: der Turm hebt sich `sek` lang an und schlägt dann auf.
func stampfe(sek: float) -> void:
	if _stampf_tw != null:
		_stampf_tw.kill()
	_stampf_tw = create_tween()
	_stampf_tw.tween_property(self, "_hub", 9.0, sek * 0.8).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_stampf_tw.tween_property(self, "_hub", -3.0, sek * 0.2).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_stampf_tw.tween_property(self, "_hub", 0.0, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## Truppenturm – so viele Punkte über dem Tor, wie Werkschutz-Truppen gerade leben (von höchstens).
func _werkschutz_punkte() -> void:
	if str(karte.turm_art.get(zelle, "")) != "truppen":
		if _punkte != null:
			_punkte.visible = false
		return
	if _punkte == null:
		_punkte = Sprite2D.new()
		_punkte.centered = false
		_punkte.scale = Vector2(2, 2)
		add_child(_punkte)
	var max_n := int(karte.werkschutz_max.get(zelle, karte.turm_wert(zelle, "werkschutz", 2)))   # im Normalmodus Gunner-Plätze
	var n := mini(max_n, int(karte.werkschutz_zahl.get(zelle, max_n)))   # Punkte = Besatzung im Turm (frisch gebaut: voll)
	_punkte.visible = true
	_punkte.texture = Platzhalter.punkte(n, max_n)
	_punkte.offset = Vector2(-float(max_n * 5 + 1) / 2.0, -61.0 * massstab("truppen") / 2.0 - 7.0)


func _draw() -> void:
	_beiwerk(self, karte, zelle, Vector2.ZERO, 1.0, true)


## Vorgabe Paul: Laser aus dem Laserkristall – Mitte des Kristalls im Lanzen-Blatt (64er Feld) je Zeile – Stufe 1, 2,
## Durchschlag, Doppelstrahl (zwei Kristalle), Thermoschock, Fokusstrahl. Gemessen an den hellen Glutpunkten des Blatts.
const LANZE_KRISTALL := [[Vector2(29, 10)], [Vector2(29.4, 11.5)], [Vector2(30, 12.6)], [Vector2(24.3, 8.3), Vector2(34.8, 8.3)], [Vector2(31, 11)], [Vector2(30.5, 12)]]


## Versatz des Laserkristalls `nr` (Doppelstrahl: 0 links, 1 rechts) vom Fußpunkt in Weltpixeln (y nach oben negativ).
static func lanze_kristall(k: Karte, z: Vector2i, nr: int = 0) -> Vector2:
	var zeile := blatt_zeile("lanze", int(k.turm_stufe.get(z, 1)), str(k.turm_faehigkeit.get(z, "")), str(k.turm_stufe4.get(z, "")))
	var liste: Array = LANZE_KRISTALL[zeile]
	var c: Vector2 = liste[clampi(nr, 0, liste.size() - 1)]
	return (c - Vector2(BLAETTER["lanze"]["anker"])) * massstab("lanze")


## Wo dieser Kristall im Bild steht. Das Turmbild sitzt 24 Punkte unter der Zellmitte; HD-2D rechnet das selbst ein.
static func kristall_punkt(k: Karte, z: Vector2i, nr: int = 0) -> Vector2:
	var fuss := Vector2(0, 24) if k.spiel.hd == null else Vector2.ZERO
	return k.spiel.bild_punkt(k.mitte(z), lanze_kristall(k, z, nr) + fuss)


## Zeile im Blatt einer Turmart aus BLAETTER: Stufe 1, 2, dann je Stufe-3-Fähigkeit, dann die Stufe-4-Formen mit eigenem Bild.
## Verwandlungen ohne eigenes Bild behalten das ihrer Stufe 3.
static func blatt_zeile(art: String, stufe: int, faehigkeit: String, form4: String = "") -> int:
	if stufe <= 2:
		return maxi(0, stufe - 1)
	var s3: Array = BLAETTER[art]["s3"]
	var s4: Array = BLAETTER[art]["s4"]
	if stufe >= 4 and form4 in s4:
		return 2 + s3.size() + s4.find(form4)
	return 2 + maxi(0, s3.find(faehigkeit))


## Zeile des Gefechtsturms in gef_stufen.png (ab Stufe 2).
static func gef_reihe(stufe: int, faehigkeit: String, form4: String = "") -> int:
	if stufe <= 2:
		return 0
	return int(GEF_REIHE.get(form4 if stufe >= 4 and GEF_REIHE.has(form4) else faehigkeit, 2))


## Hat die Stufe-4-Form ein eigenes Bild (statt Stufe-3-Bild mit goldener Zusatzform)?
static func eigene_form4(art: String, form4: String) -> bool:
	return GEF_REIHE.has(form4) if art == "geschuetz" else (BLAETTER.has(art) and form4 in (BLAETTER[art]["s4"] as Array))


## Mündung des Gefechtsturms (nach `feuert`): [Bodenpunkt in Weltkoordinaten, Höhe über dem Boden in Weltpixeln].
func muendung() -> Array:
	var stufe := int(karte.turm_stufe.get(zelle, 1))
	var r := gef_reihe(stufe, str(karte.turm_faehigkeit.get(zelle, "")), str(karte.turm_stufe4.get(zelle, "")))
	var m: Vector2 = MUENDUNG[r][clampi(blick, 0, 7)]
	return [position + Vector2((m.x - GEF_ANKER.x) * 2.0, 0.0), (GEF_ANKER.y - m.y) * 2.0]


## Bild des Truppenturms mit `hat` Stufen im Hauptpfad `pfad` (Werte.TRUPPENTURM_PFADE; sonst das Grundbild).
static func truppen_bild(pfad: String, hat: int) -> String:
	if hat < 1 or not Werte.TRUPPENTURM_PFADE.has(pfad):
		return "tuerme/truppen.png"
	return "tuerme/truppen_%s%d.png" % [pfad[0], mini(hat, 3)]


## Bild, Ausschnitt, Fußpunkt im Bild und Färbung des Turms auf `z`.
static func bild_info(k: Karte, z: Vector2i, p_blick: int, p_schuss: float, alpha: float) -> Dictionary:
	var art: String = k.turm_art.get(z, k.turm_form(z))
	if art == "":
		art = "geschuetz"
	var stufe := int(k.turm_stufe.get(z, 1))
	var faehigkeit := str(k.turm_faehigkeit.get(z, ""))
	var aktiv := alpha < 1.0 or k.turm_aktiv(z)
	var b := {"farbe": Color(1, 1, 1, alpha) if aktiv else Color(0.45, 0.45, 0.52, alpha), "quelle": Rect2(0, 0, 64, 64)}
	if art == "truppen":   # Truppenturm: je Hauptpfad und Stufe ein Bild
		b["bild"] = k.neu_bild(truppen_bild(faehigkeit, stufe - 1))
		b["anker"] = Vector2(32, 61)
		return b
	if art == "pliplop":   # PliPlop 3cK als Turm, Platzhalter aus Code, Aufsatz je Pfad, 8 Richtungen
		var ring := str(Werte.PLIPLOP_TURM.get(faehigkeit, {}).get("ring", ""))
		var pfad_farbe := str(Werte.PLIPLOP_TURM.get(Werte.pp_pfad(faehigkeit), {}).get("farbe", ""))
		if Platzhalter.pp_neu():
			# neuer PliPlop – abgestellt (Stützen aus), beim Schuss das Schussbild; Pfad leicht in seiner Ringfarbe
			var schuss := p_schuss >= 0.0 and p_schuss < 0.35
			b["pp_blatt"] = Platzhalter.pp_blatt("schuss" if schuss else "stuetzen", Werte.pp_pfad(faehigkeit), stufe)   # Blatt je Pfad
			b["bild"] = k.neu_bild(b["pp_blatt"])
			b["anker"] = Platzhalter.PP_NEU_ANKER
			var nr := mini(6, int(p_schuss / 0.05)) if schuss else 6
			b["quelle"] = Rect2(nr * Platzhalter.PP_NEU_ZELLE, Platzhalter.pp_neu_zeile(clampi(p_blick, 0, 7)) * Platzhalter.PP_NEU_ZELLE, Platzhalter.PP_NEU_ZELLE, Platzhalter.PP_NEU_ZELLE)
			if pfad_farbe != "":
				b["farbe"] = (b["farbe"] as Color) * Color.WHITE.lerp(Color(pfad_farbe), 0.18)
			return b
		b["bild"] = Platzhalter.pliplop(ring)
		b["anker"] = Platzhalter.PP_ANKER
		b["quelle"] = Rect2(0, clampi(p_blick, 0, 7) * Platzhalter.PP_ZELLE, Platzhalter.PP_ZELLE, Platzhalter.PP_ZELLE)
		return b
	if art == "lanze" and not _hat_blatt("lanze"):
		var bildname := "lanze"
		if stufe == 2:
			bildname = "lan_s2"
		elif stufe >= 3:
			bildname = "lan_doppel" if faehigkeit == "doppelstrahl" else "lan_durchschlag"
		b["bild"] = k.neu_bild(BILDER[bildname][0])
		b["anker"] = BILDER[bildname][1]
	elif _hat_blatt(art):   # Stufenbild + Ruhe-/Pulsanimation
		var t: Dictionary = BLAETTER[art]
		var zeile := blatt_zeile(art, stufe, faehigkeit, str(k.turm_stufe4.get(z, "")))
		var spalte := 4 + int(p_schuss / PULS_SEK) if p_schuss >= 0.0 and p_schuss < PULS_SEK * 4.0 \
			else posmod(int(Time.get_ticks_msec() / 1000.0 / RUHE_SEK) + z.x * 3 + z.y * 5, 4)
		b["bild"] = k.neu_bild(t["blatt"])
		b["anker"] = t["anker"]
		b["quelle"] = Rect2(spalte * 64, zeile * 64, 64, 64)
	elif BILDER.has(art):
		b["bild"] = k.neu_bild(BILDER[art][0])
		b["anker"] = BILDER[art][1]
	else:
		# Gefechtsturm (auch als Rückfall für unbekannte Arten)
		b["anker"] = Vector2(33, 55)
		if stufe >= 2:
			var r := gef_reihe(stufe, faehigkeit, str(k.turm_stufe4.get(z, "")))
			var f := -1 if p_schuss < 0.0 else int(p_schuss / GEF_STUFE_BILD_SEK)
			if f >= 0 and f < 4:
				# Schussbilder mit Mündungsblitz und Rückstoß (assets/neu/tuerme/gef_stufen_schuss.png)
				b["bild"] = k.neu_bild("tuerme/gef_stufen_schuss.png")
				b["quelle"] = Rect2(p_blick * 68, (r * 4 + f) * 68, 68, 68)
			else:
				b["bild"] = k.neu_bild("tuerme/gef_stufen.png")
				b["quelle"] = Rect2(p_blick * 68, r * 68, 68, 68)
		else:
			var f := 0 if p_schuss < 0.0 else mini(8, int(p_schuss / GEF_SCHUSS_SEK * 9.0))
			b["bild"] = k.neu_bild("tuerme/gef_frames.png")
			b["quelle"] = Rect2(f * 68, p_blick * 68, 68, 68)
	return b


static func _hat_blatt(art: String) -> bool:
	return BLAETTER.has(art) and ResourceLoader.exists(Werte.NEU + str(BLAETTER[art]["blatt"]))


## Zeichnet den Turm auf `z` mit Fußpunkt `fuss` (in Koordinaten von `ci`) – für die Bauvorschau der Karte.
static func zeichne(ci: CanvasItem, k: Karte, z: Vector2i, fuss: Vector2, p_blick: int, p_schuss: float, alpha: float) -> void:
	var b := bild_info(k, z, p_blick, p_schuss, alpha)
	_beiwerk(ci, k, z, fuss, alpha, false)
	var q: Rect2 = b["quelle"]
	var ms := massstab(str(k.turm_art.get(z, k.turm_form(z))))
	ci.draw_texture_rect_region(b["bild"], Rect2(fuss - (b["anker"] as Vector2) * ms, q.size * ms), q, b["farbe"])


## Schatten, Stufenpunkte (Türme ohne eigenes Stufenbild) und das rote Kreuz, wenn der Turm außer Betrieb ist.
static func _beiwerk(ci: CanvasItem, k: Karte, z: Vector2i, fuss: Vector2, alpha: float, mit_kreuz: bool) -> void:
	var art: String = k.turm_art.get(z, k.turm_form(z))
	var stufe := int(k.turm_stufe.get(z, 1))
	ci.draw_rect(Rect2(fuss + Vector2(-26, -6), Vector2(52, 10)), Color(0, 0, 0, 0.22 * alpha))
	if art != "geschuetz" and art != "lanze" and art != "" and not _hat_blatt(art):   # Blätter zeigen die Stufe selbst
		for i in stufe - 1:
			ci.draw_rect(Rect2(fuss + Vector2(-11 + i * 12, -2), Vector2(8, 6)), Color("ffd34d") * Color(1, 1, 1, alpha))
	if stufe >= 4:   # Stufe 4 – goldener Rahmen am Boden
		ci.draw_rect(Rect2(fuss + Vector2(-28, -8), Vector2(56, 14)), Color("ffd34d") * Color(1, 1, 1, alpha), false, 2.0)
	if mit_kreuz and not k.turm_aktiv(z):
		var m := fuss + Vector2(0, -40)
		ci.draw_line(m + Vector2(-14, -14), m + Vector2(14, 14), Color("ff5a64"), 4.0)
		ci.draw_line(m + Vector2(14, -14), m + Vector2(-14, 14), Color("ff5a64"), 4.0)
