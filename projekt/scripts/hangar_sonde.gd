class_name HangarSonde
extends Node3D
## Auftritt von Sonde 7 im Hangar – einmal je Spielstart, nach der Schau. Das mittlere Tor hinter dem Podest
## fährt hoch, wer oben steht, tritt zur Seite, Sonde 7 schwebt aus dem Tor aufs Podest und landet; die Reihen davor
## salutieren (Salut-Bilder `<blatt>_salut.png`, PixelLab). Danach schließt das Tor, Sonde 7 bleibt oben stehen.
## Ein Klick oder eine Taste überspringt den Auftritt (Endstand sofort). hangar.gd ruft weiter() und zeichnet das Namensschild.
## Bei jedem weiteren Besuch steht sie schon oben. Steht sie, ist sie anklickbar: Kontur in Lila unter der Maus, einmal je
## Besuch ein Puls, alle 8–12 s eine Geste; gewählt schwebt sie über dem Podest (Jetpack-Schein), funkt und zeigt ihren
## Steckbrief (hangar_tafeln.gd).

const BLATT := "res://assets/neu/truppen/sonde_boss_front.png"   # Sonde 7 von vorn (SondeBossBild, Zellen 80)
const ZELLE := 80
const FUSS_LEER := 14
const PIXEL := 0.064
const ZEILE_STEHEN := 0
const ZEILE_SCHWEBEN := 3
const ZEILE_LANDEN := 8
const BILDER := 9
const TOR_AUF := [0.3, 1.8]        # Sekunden: Tor fährt hoch
const PLATZ_AB := 0.6              # oben treten sie zur Seite
const FLUG := [1.5, 3.4]           # aus dem Tor bis über das Podest
const LANDUNG := [3.4, 4.0]
const SALUT := [3.7, 6.6]
const TOR_ZU := [4.6, 5.8]
const ENDE := 6.8
const START := Vector3(0.0, 0.7, -9.55)
const ZIEL := Vector3(0.0, 2.35, -6.05)
const SCHWEBE := 0.55               # so hoch über dem Podest, bevor sie landet
const ZEILE_ABHEBEN := 9
const ZEILE_RUF := 12               # Geste: Ruf an die Truppe (Ruhe-Geste und Appell)
const LILA := Color("a86bff")
const GEWAEHLT_HOCH := 0.45         # gewählt schwebt sie so hoch
const APPELL_SEK := 2.5
const HOEHE := 3.0                  # Kopf über den Füßen (Klickfläche, Namensschild)
const FIGUR_SHADER := preload("res://scripts/hangar_figur.gdshader")

static var gezeigt := false         # einmal je Spielstart

var hangar: Node = null
var tor: MeshInstance3D = null      # mittleres Tor (hangar._raum)
var licht: MeshInstance3D = null    # Schein im offenen Tor
var bild: Sprite3D = null
var t := -1.0                       # -1: noch nicht begonnen
var fertig := false
var _platz_frei := false
var hover := false                  # Maus über ihr (hangar.gd)
var gewaehlt := false
var klicks := 0                     # Funksprüche in diesem Besuch
var _stoff: ShaderMaterial = null   # Kontur wie die Figuren, sobald sie steht
var _schein: MeshInstance3D = null  # Jetpack-Schein unter ihr, solange sie schwebt
var _puls := -1.0                   # Zeit seit dem Puls (einmal je Besuch)
var _geste := 0.0                   # > 0: die Ruf-Geste läuft (s)
var _ruhe := 10.0                   # bis zur nächsten Geste (s)
var _hoch := 0.0                    # 0 = steht, 1 = schwebt gewählt
var _appell := 0.0                  # > 0: die Reihen salutieren noch (s)
var _appell_zuletzt := -9.0
var _uhr := 0.0


func einrichten(p_hangar: Node, p_tor: MeshInstance3D) -> void:
	hangar = p_hangar
	tor = p_tor
	var tex := load(BLATT) as Texture2D if ResourceLoader.exists(BLATT) else null
	if tex == null or tor == null:
		fertig = true
		return
	licht = MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(4.9, 5.1)
	licht.mesh = q
	var stoff := StandardMaterial3D.new()
	stoff.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	stoff.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	stoff.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	stoff.albedo_color = Color(0.62, 0.45, 1.0, 0.0)
	licht.material_override = stoff
	licht.position = Vector3(0.0, 2.6, -9.86)
	add_child(licht)
	bild = Sprite3D.new()
	bild.texture = tex
	bild.region_enabled = true
	bild.region_rect = Rect2(0, 0, ZELLE, ZELLE)
	bild.pixel_size = PIXEL
	bild.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	bild.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	bild.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	bild.offset = Vector2(0, ZELLE / 2.0 - FUSS_LEER)   # Füße am Ursprung
	bild.position = START
	bild.visible = false
	add_child(bild)
	_schein = MeshInstance3D.new()
	var sq := QuadMesh.new()
	sq.size = Vector2(1.6, 0.5)
	_schein.mesh = sq
	var ss := StandardMaterial3D.new()
	ss.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ss.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ss.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	ss.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
	ss.albedo_color = Color(LILA, 0.0)
	_schein.material_override = ss
	_schein.position = ZIEL
	add_child(_schein)
	_ruhe = randf_range(8.0, 12.0)
	if gezeigt:   # weiterer Besuch: sie steht schon oben
		hangar.sonde_platz()
		_platz_frei = true
		t = ENDE
		bild.visible = true
		weiter(0.0)


## Soll der Auftritt jetzt beginnen? (einmal je Spielstart, nicht ohne Bild)
func soll() -> bool:
	return not fertig and t < 0.0 and not gezeigt


func start() -> void:
	if fertig:
		return
	gezeigt = true
	t = 0.0


func laeuft() -> bool:
	return t >= 0.0 and not fertig


## Sichtbar oben auf dem Podest (für das Namensschild).
func steht() -> bool:
	return bild != null and bild.visible


func ueberspringen() -> void:
	if not laeuft():
		return
	t = ENDE
	weiter(0.0)


func weiter(dt: float) -> void:
	if t < 0.0 or bild == null:
		return
	if fertig:
		_stehen(dt)
		return
	t += dt
	# Tor: hoch, später wieder zu (die Oberkante bleibt, die Unterkante fährt)
	var auf := _anteil(TOR_AUF) - _anteil(TOR_ZU)
	var s := maxf(0.04, 1.0 - auf)
	tor.scale.y = s
	tor.position.y = 5.2 - 2.6 * s
	(licht.material_override as StandardMaterial3D).albedo_color.a = 0.55 * auf
	if t >= PLATZ_AB and not _platz_frei:
		_platz_frei = true
		hangar.sonde_platz()
		Ton.spiele(hangar, "ui-fenster-auf", -4.0, 0.0, "ui-klick")
	# Flug aus dem Tor, Landung auf dem Podest
	if t >= FLUG[0]:
		bild.visible = true
		var oben := ZIEL + Vector3(0, SCHWEBE, 0)
		if t < FLUG[1]:
			var a := _glatt(_anteil(FLUG))
			bild.position = START.lerp(oben, a)
			bild.region_rect = Rect2((int(t * 12.0) % BILDER) * ZELLE, ZEILE_SCHWEBEN * ZELLE, ZELLE, ZELLE)
		elif t < LANDUNG[1]:
			var a := _anteil(LANDUNG)
			bild.position = oben.lerp(ZIEL, a)
			bild.region_rect = Rect2(mini(BILDER - 1, int(a * BILDER)) * ZELLE, ZEILE_LANDEN * ZELLE, ZELLE, ZELLE)
		else:
			bild.position = ZIEL
			bild.region_rect = Rect2(0, ZEILE_STEHEN * ZELLE, ZELLE, ZELLE)
	hangar.sonde_salut(t >= SALUT[0] and t < SALUT[1])
	if t >= LANDUNG[1] and t - dt < LANDUNG[1]:
		Befehl24Objekte.funken(hangar._welt, ZIEL + Vector3(0, 0.1, 0.2), Color("c8a8ff"))
		Ton.spiele(hangar, Befehl24Objekte.beam_klang(), -8.0)
	if t >= ENDE:
		fertig = true
		hangar.sonde_salut(false)
		bild.position = ZIEL
		bild.region_rect = Rect2(0, ZEILE_STEHEN * ZELLE, ZELLE, ZELLE)
		tor.scale.y = 1.0
		tor.position.y = 2.6
		(licht.material_override as StandardMaterial3D).albedo_color.a = 0.0


## Steht oben und lässt sich anklicken.
func bereit() -> bool:
	return fertig and bild != null and bild.visible


## Nach dem Auftritt: Ruhe-Geste, Schweben wenn gewählt, Appell, Kontur.
func _stehen(dt: float) -> void:
	_uhr += dt
	if _puls < 0.0:
		_puls = 0.0
	else:
		_puls += dt
	_hoch = move_toward(_hoch, 1.0 if gewaehlt else 0.0, dt / 0.45)
	bild.position = ZIEL + Vector3(0, GEWAEHLT_HOCH * _glatt(_hoch), 0)
	_appell = maxf(0.0, _appell - dt)
	if _appell <= 0.0 and _appell + dt > 0.0:
		hangar.sonde_salut(false)
	_ruhe -= dt
	if _ruhe <= 0.0 and _geste <= 0.0 and _hoch <= 0.0:
		_geste = BILDER / 10.0
		_ruhe = randf_range(8.0, 12.0)
	var zeile := ZEILE_STEHEN
	var nr := 0
	if _hoch > 0.0:
		zeile = ZEILE_SCHWEBEN if _hoch >= 1.0 or gewaehlt else ZEILE_LANDEN
		nr = int(_uhr * 12.0) % BILDER if zeile == ZEILE_SCHWEBEN else mini(BILDER - 1, int((1.0 - _hoch) * BILDER))
		if gewaehlt and _hoch < 1.0:
			zeile = ZEILE_ABHEBEN
			nr = mini(BILDER - 1, int(_hoch * BILDER))
	elif _geste > 0.0 or _appell > 0.0:
		_geste = maxf(0.0, _geste - dt)
		zeile = ZEILE_RUF
		nr = mini(BILDER - 1, int((BILDER / 10.0 - _geste) * 10.0)) if _appell <= 0.0 else mini(BILDER - 1, int((APPELL_SEK - _appell) * 10.0))
	bild.region_rect = Rect2(nr * ZELLE, zeile * ZELLE, ZELLE, ZELLE)
	(_schein.material_override as StandardMaterial3D).albedo_color.a = _hoch * (0.45 + 0.15 * sin(_uhr * 9.0))
	_schein.position = bild.position + Vector3(0, 0.15, 0.05)
	_kontur()


## Kontur und Randlicht wie bei den Figuren: Lila unter der Maus und gewählt, einmal je Besuch ein Puls.
func _kontur() -> void:
	if _stoff == null:
		_stoff = ShaderMaterial.new()
		_stoff.shader = FIGUR_SHADER
		bild.material_override = _stoff
	var g := bild.texture.get_size()
	var r := bild.region_rect
	var puls := clampf(1.0 - absf(_puls - 0.6) / 0.6, 0.0, 1.0)
	var staerke := 0.95 if hover or gewaehlt else maxf(0.12, puls * 0.9)
	_stoff.set_shader_parameter("bild", bild.texture)
	_stoff.set_shader_parameter("feld", Vector4(r.position.x / g.x, r.position.y / g.y, r.end.x / g.x, r.end.y / g.y))
	_stoff.set_shader_parameter("mitte", bild.offset * bild.pixel_size)
	_stoff.set_shader_parameter("ton", Color.WHITE)
	_stoff.set_shader_parameter("rand", Color(LILA.lightened(0.35), staerke))
	_stoff.set_shader_parameter("weit", 1.0)
	_stoff.set_shader_parameter("auftauchen", 1.0)
	_stoff.set_shader_parameter("weiss", 0.0)


## Appell: die Reihen salutieren, sie ruft. Höchstens einmal je Sekunde.
func appell() -> void:
	if _uhr - _appell_zuletzt < 1.0:
		return
	_appell_zuletzt = _uhr
	_appell = APPELL_SEK
	hangar.sonde_salut(true)
	Ton.spiele(hangar, "ui-fenster-auf", -4.0, 0.0, "ui-klick")


## Was sie funkt, nach Vorrang: Neue seit dem letzten Besuch, der Herausforderer, wer Brakk zuletzt erledigt hat, ihre
## eigene Niederlage, Degradierte, niemand benannt; sonst ein Satz aus dreien. Ab dem zweiten Klick nur noch kurz.
static func funkspruch(personen: Array, aend: Dictionary, zaehler: Dictionary, klick: int) -> Array:
	if klick == 2:
		return [TranslationServer.translate("Noch etwas, Verräter?")]
	if klick > 2:
		return [TranslationServer.translate("Weggetreten.")]
	var aus: Array = []
	var neu: Array = []
	for p: Dictionary in personen:
		if (aend.get("neu", []) as Array).has(int(p.get("id", -1))):
			neu.append(str(p.get("name", "?")))
	if not neu.is_empty():
		aus.append(TranslationServer.translate("Neu in meinem Hangar: %s. Merk dir die Gesichter – sie merken sich deins.") % ", ".join(PackedStringArray(neu)))
	var hf := Hangar.herausforderer(personen)
	if not hf.is_empty() and Nemesis.hat_titel(hf, Nemesis.TITEL_HERAUSFORDERER):
		aus.append(TranslationServer.translate("%s will dich allein. Lass ihn nicht warten.") % Nemesis.anzeige_name(hf))
	for p: Dictionary in personen:
		if bool(p.get("zuletzt_erledigt", false)):
			var zeit := -1.0
			for c: Variant in (p.get("chronik", []) as Array):
				if c is Dictionary and str((c as Dictionary).get("text", "")).begins_with("hat Brakk erledigt"):
					zeit = float((c as Dictionary).get("zeit", -1.0))
			if zeit >= 0.0:
				aus.append(TranslationServer.translate("Im letzten Lauf hat %s dich nach %d:%02d erwischt. Ich habe es mir zweimal angesehen.") % [Nemesis.anzeige_name(p), int(zeit) / 60, int(zeit) % 60])
			else:
				aus.append(TranslationServer.translate("Im letzten Lauf hat %s dich erwischt. Ich habe es mir zweimal angesehen.") % Nemesis.anzeige_name(p))
			break
	var besiegt := int(zaehler.get("besiegt", 0))
	if besiegt > 0:
		var satz := Sprache.tn("Du hast mich einmal vertrieben. Das bleibt eine Ausnahme.", "Du hast mich %d-mal vertrieben. Ich zähle mit.", besiegt)
		aus.append(satz % besiegt if besiegt > 1 else satz)
	for e: Variant in (aend.get("weg", []) as Array):
		if e is Dictionary and str((e as Dictionary).get("was", "")) == "versetzt":
			aus.append(TranslationServer.translate("%s ist degradiert. Oben bleibt bei mir nur, wer gewinnt.") % str(((e as Dictionary).get("person", {}) as Dictionary).get("name", "?")))
			break
	if personen.is_empty():
		aus.append(TranslationServer.translate("Noch hat sich keiner einen Namen gemacht. Das ändert sich, sobald du Befehl 24 startest."))
	if aus.is_empty():
		aus.append(TranslationServer.translate(str((Zufall.waehle(RUHE_SAETZE) as Dictionary)["text"])))
	return aus.slice(0, 2)


const RUHE_SAETZE := [{"text": "Steh nicht rum, Verräter. Der Clan wartet nicht."}, {"text": "Jeder hier trägt eine Narbe von dir. Oder bald."},
	{"text": "Mein Hangar, meine Regeln. Du bist nur zu Besuch."}]


func _anteil(von_bis: Array) -> float:
	return clampf((t - float(von_bis[0])) / (float(von_bis[1]) - float(von_bis[0])), 0.0, 1.0)


static func _glatt(a: float) -> float:
	return a * a * (3.0 - 2.0 * a)
