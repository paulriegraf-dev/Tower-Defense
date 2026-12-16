class_name NemesisSniperDunkel
extends RefCounted
## Phase 2 des Scharfschützen-Bosses: „Jagd im Dunkeln“. Das Licht wird gedämpft, im Wechsel ist er
## BOSS_SNIPER_DUNKEL_SEK unsichtbar und BOSS_SNIPER_HELL_SEK sichtbar. Im Dunkeln fehlen Figur, Umriss, Lebensbalken
## und Namensschild (alles hängt an der Sichtbarkeit der Figur); seine KI sieht unverändert.
## Sichtbar wird er trotzdem: während jedes Angriffs (Ausholen = Mündungsglühen bis zum Schuss), BOSS_SNIPER_NACHGLUEHEN s
## danach und je Treffer von Brakk BOSS_SNIPER_TREFFER_SEK s (stapelbar bis BOSS_SNIPER_TREFFER_MAX, nur als Umriss).
## Im Dunkeln kein Laservisier (kann_laser()). Übergänge blenden in BOSS_SNIPER_BLENDE s, mit Ton.

const UMRISS := Color(0.75, 0.55, 1.0, 0.6)

var boss: NemesisBossScharf
var an := false
var dunkel := false            # gerade die unsichtbare Hälfte des Wechsels
var _takt := 0.0               # Sekunden in der laufenden Hälfte
var _nach := 0.0               # Nachglühen nach einem Angriff
var _treffer := 0.0            # Sichtbarkeit durch Treffer (Umriss)
var _leben := -1.0
var _licht := 1.0              # aktuelle Helligkeit (1 = normal)
var _sicht := 1.0              # 0 = unsichtbar, 1 = sichtbar (geblendet)
var protokoll: Array = []      # Prüfung: je {"was", "bei"}


func _init(p_boss: NemesisBossScharf) -> void:
	boss = p_boss


func start() -> void:
	if an:
		return
	an = true
	dunkel = true
	_takt = 0.0
	_leben = _einheit().leben if _einheit() != null else -1.0
	boss.spiel.melde(boss.tr("„Licht aus. Ich sehe dich trotzdem.“"), 3.5)
	Ton.spiele(boss.spiel, "boss_telegraph")
	protokoll.append({"was": "dunkel", "bei": boss.o24.zeit})


## Das Laservisier nur, solange er sichtbar ist.
func kann_laser() -> bool:
	return not (an and dunkel)


func weiter(dt: float) -> void:
	if not an:
		return
	var e := _einheit()
	if e == null:
		return
	_takt += dt
	if _takt >= (Werte.BOSS_SNIPER_DUNKEL_SEK if dunkel else Werte.BOSS_SNIPER_HELL_SEK):
		_takt = 0.0
		dunkel = not dunkel
		Ton.spiele(boss.spiel, "boss_telegraph")
		protokoll.append({"was": "dunkel" if dunkel else "hell", "bei": boss.o24.zeit})
	if e.leben < _leben:
		_treffer = minf(_treffer + Werte.BOSS_SNIPER_TREFFER_SEK, Werte.BOSS_SNIPER_TREFFER_MAX)
	_leben = e.leben
	var greift := not boss.h.angriff.is_empty() and str(boss.h.angriff.get("teil", "")) != "fenster"
	if greift:
		_nach = Werte.BOSS_SNIPER_NACHGLUEHEN
	else:
		_nach = maxf(0.0, _nach - dt)
	_treffer = maxf(0.0, _treffer - dt)
	var voll := not dunkel or greift or _nach > 0.0
	var soll := 1.0 if voll else (UMRISS.a if _treffer > 0.0 else 0.0)
	var schritt := dt / maxf(0.01, Werte.BOSS_SNIPER_BLENDE)
	_sicht = move_toward(_sicht, soll, schritt)
	_licht = move_toward(_licht, Werte.BOSS_SNIPER_LICHT if dunkel else 1.0, schritt)
	_anwenden(e, voll)


func aus() -> void:
	if not an:
		return
	an = false
	dunkel = false
	_sicht = 1.0
	_licht = 1.0
	var e := _einheit()
	if e != null:
		_anwenden(e, true)


func _anwenden(e: Einheit, voll: bool) -> void:
	var s: Figur = e._sprite
	if s != null:
		s.visible = _sicht > 0.02
		s.self_modulate = Color.WHITE if voll and _sicht >= 1.0 else Color(UMRISS if not voll else Color.WHITE, _sicht)
	var hd = boss.spiel.get("hd")
	var env: Environment = hd.get("_umgebung") if hd != null else null
	if env != null:
		env.adjustment_enabled = _licht < 0.999
		env.adjustment_brightness = _licht


func _einheit() -> Einheit:
	var e = boss.h.einheit if boss.h != null else null
	return e as Einheit if e != null and is_instance_valid(e) else null
