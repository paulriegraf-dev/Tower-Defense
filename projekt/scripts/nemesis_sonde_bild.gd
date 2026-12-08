class_name SondeBossBild
extends RefCounted
## 8.12. (Paul): Sonde 7 als Boss im aktuellen Design (PixelLab „Sonde 7 Boss 8R“, Zellen 80 px). Zwei Blätter mit
## gleichen Zeilen: `sonde_boss.png` (Seite, Blick nach rechts) und `sonde_boss_front.png` (von vorn). Diese Klasse
## steuert das Bild selbst (Figur._process ist aus): welche Zeile, welches Blatt, Blick. Die Höhe (Schweben) kommt
## weiter über die Meta „hebt_ab“ aus NemesisBossSonde.schwebe(); die Schwebe-Zeilen zeigen dazu die Düsenflammen.

const BLATT := "res://assets/neu/truppen/sonde_boss.png"
const FRONT := "res://assets/neu/truppen/sonde_boss_front.png"
const ZELLE := 80
## Zeilen im Blatt (beide Blätter gleich) und Bilder je Zeile
enum { STEHEN, LAUFEN, MP, SCHWEBEN, FLUG, MP_LUFT, GRANATE, STURZ, LANDEN, ABHEBEN, SCHROT, HEIL, RUF, BERGUNG }
const BILDER: Array[int] = [1, 9, 11, 9, 9, 9, 11, 11, 9, 9, 9, 11, 9, 9]
const TAKT := 12.0                   # Bilder je Sekunde in Schleifen
const WECHSEL_SEK := 0.45            # Abheben / Landen einmal so lang
const HOCH_AB := 0.3                 # ab dieser Höhe (Felder) gilt sie als in der Luft

var typ: NemesisBossSonde = null
var _seite: Texture2D = null
var _front: Texture2D = null
var _zeile := STEHEN
var _t := 0.0
var _einmal := -1.0                  # > 0: Zeile läuft einmal durch, so lange (s)
var _einmal_sek := 1.0
var _halten := false                 # nach dem Durchlauf auf dem letzten Bild stehen bleiben (Bergung)
var _hoch := false
var _alt := Vector2.INF
var front := false                   # Prüfung: gerade das Front-Blatt
var zeile_jetzt := -1                # Prüfung


## Setzt beide Blätter auf die Figur. false, wenn die Bilder fehlen (dann bleibt das alte Bild).
func anziehen(p_typ: NemesisBossSonde, e: Einheit) -> bool:
	typ = p_typ
	if not ResourceLoader.exists(BLATT) or e == null or e._sprite == null:
		return false
	_seite = load(BLATT) as Texture2D
	_front = load(FRONT) as Texture2D if ResourceLoader.exists(FRONT) else null
	var d: Dictionary = (Werte.FIGUREN["sonde7"] as Dictionary).duplicate(true) if Werte.FIGUREN.has("sonde7") else {}
	d["blatt"] = BLATT
	d["zelle"] = ZELLE
	d["bilder"] = BILDER.duplicate()
	d["angriff_dauer"] = 0.6
	d["massstab"] = float(d.get("massstab", 1.5)) * 1.25
	d.erase("kennfarbe")
	e._sprite.einrichten(d)
	e._sprite.visible = true
	e._sprite.set_process(false)   # das Bild steuert weiter() (Zeilen, Blatt, Blick)
	_zeige(STEHEN, 0)
	return true


## Jeden Schritt aus NemesisBossSonde.immer().
func weiter(dt: float, k: Kommandant) -> void:
	var e := typ.h.einheit
	if e == null or not is_instance_valid(e) or _seite == null:
		return
	_t += dt
	var bewegt := _alt != Vector2.INF and e.position.distance_to(_alt) > 0.4
	var v := e.position - _alt if _alt != Vector2.INF else Vector2.ZERO
	_alt = e.position
	var hoch := typ._hoehe > HOCH_AB
	if _halten:
		_blick(e, k, Vector2.ZERO)
		_zeige(BERGUNG, BILDER[BERGUNG] - 1)
		return
	if hoch != _hoch:
		_hoch = hoch
		_spiele(ABHEBEN if hoch else LANDEN, WECHSEL_SEK)
	var a: Dictionary = typ.h.angriff
	var art := str(a.get("art", "")) if typ.h.greift_an() else ""
	var soll := -1
	match art:
		"mg":
			soll = MP_LUFT if hoch else MP
		"schrot":
			if _zeile != SCHROT or _einmal <= 0.0:
				_spiele(SCHROT, Werte.BOSS_SONDE_SCHROT_PUMPE + 0.3)
		"sturz":
			soll = GRANATE if str(a.get("phase", "")) == "sturz" else FLUG
		"schub":
			if str(a.get("phase", "")) == "einflug":
				if _zeile != STURZ or _einmal <= 0.0:
					_spiele(STURZ, Werte.BOSS_SONDE_SCHUB_FLUG)
			else:
				soll = SCHWEBEN if hoch else STEHEN
		"heil":
			if _zeile != HEIL or _einmal <= 0.0:
				_spiele(HEIL, Werte.BOSS_SONDE_HEIL_SEK)
		"ruf", "scheuch":
			if _zeile != RUF or _einmal <= 0.0:
				_spiele(RUF, 1.2)
	if _einmal > 0.0:
		_einmal -= dt
		var n := BILDER[_zeile]
		var bild := mini(int((1.0 - _einmal / _einmal_sek) * n), n - 1)
		_blick(e, k, v if art == "" else Vector2.ZERO)
		_zeige(_zeile, bild)
		if _einmal > 0.0:
			return
	if soll < 0:
		if hoch:
			soll = FLUG if bewegt else SCHWEBEN
		else:
			soll = LAUFEN if bewegt else STEHEN
	if soll != _zeile:
		_zeile = soll
		_t = 0.0
	_blick(e, k, v if art == "" else Vector2.ZERO)
	_zeige(_zeile, int(_t * TAKT) % BILDER[_zeile])


## Bergung (Duell vorbei): auf den Knien (letztes Bild der Bergungs-Zeile), Blick zu Brakk; weiter() hält es.
func bergung() -> void:
	_halten = true
	var e := typ.h.einheit if typ != null else null
	if e != null and is_instance_valid(e) and _seite != null:
		_zeige(BERGUNG, BILDER[BERGUNG] - 1)


func _spiele(zeile: int, sek: float) -> void:
	_zeile = zeile
	_einmal_sek = maxf(0.05, sek)
	_einmal = _einmal_sek
	_t = 0.0


## Blick: beim Angriff zu Brakk, sonst in Laufrichtung. Von vorn, wenn der Blick auf Brakk zeigt.
func _blick(e: Einheit, k: Kommandant, v: Vector2) -> void:
	var zu := (k.position - e.position) if k != null and is_instance_valid(k) else Vector2.ZERO
	var blick := v.normalized() if v.length() > 0.4 else zu.normalized()
	front = _front != null and zu.length() > 1.0 and blick != Vector2.ZERO and absf(rad_to_deg(blick.angle_to(zu))) < Werte.BOSS_FRONT_WINKEL
	var tex := _front if front else _seite
	if e._sprite.texture != tex:
		e._sprite.texture = tex
	if front:
		e._sprite.flip_h = false
	elif absf(blick.x) > 0.05:
		e._sprite.flip_h = blick.x < 0.0


func _zeige(zeile: int, bild: int) -> void:
	var s: Figur = typ.h.einheit._sprite
	zeile_jetzt = zeile
	s.region_rect = Rect2(bild * ZELLE, zeile * ZELLE, ZELLE, ZELLE)
