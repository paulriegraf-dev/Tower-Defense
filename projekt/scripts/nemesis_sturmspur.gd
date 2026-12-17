class_name NemesisSturmspur
## Boss-Sturm (alle Bosse, nemesis_bossbild.gd): der Boss bleibt aufrecht und läuft; der Boden reagiert auf jeden
## schweren Schritt mit Staub, einem kurzen Riss (Blatt „bodenriss“ der Bodenwelle) und einem Wackeln der Kamera,
## das mit dem Abstand zu Brakk abnimmt. Nur Bild und Klang, keine Wirkung aufs Spiel.

const RISS_SEK := 1.1            # so lange bleibt ein Riss liegen (blendet aus)
const STOSS_NAH := 0.22          # Kamerawackeln direkt neben dem Boss ...
const STOSS_FELDER := 9.0        # ... bis zu diesem Abstand auf 0
const STAUB := Color(0.62, 0.52, 0.38)


## Ein Schritt des stürmenden Bosses `e` (Fußpunkt `e.position`).
static func schritt(e: Einheit, links: bool) -> void:
	var spiel: Node = e.spiel
	if spiel == null:
		return
	var seite := Vector2(0.0, Werte.ZELLE * (0.18 if links else -0.18)).rotated(e.rotation)
	var p := e.position + seite
	if spiel.get("effekte") != null:
		spiel.effekte.flaeche(p, Werte.ZELLE * 0.42, STAUB)
	Ton.am_ort(spiel, "hit-thud", p)
	var ego: EgoModus = spiel.get("ego")
	if ego == null:
		return
	var k: Node2D = spiel.get("kommandant")
	if k != null and is_instance_valid(k):
		var nah := 1.0 - clampf(k.position.distance_to(p) / (STOSS_FELDER * Werte.ZELLE), 0.0, 1.0)
		ego._trauma = minf(1.0, maxf(ego._trauma, STOSS_NAH * nah))
	var bg: BrakkGeschosse = spiel.get("brakk_geschosse")
	if bg == null or ego.hd == null or not ResourceLoader.exists(NemesisBodenwelle.RISS_BLATT):
		return
	var tex: Texture2D = load(NemesisBodenwelle.RISS_BLATT)
	var s := Sprite3D.new()
	s.texture = tex
	s.hframes = NemesisBodenwelle.RISS_BILDER
	s.frame = 2 + (randi() % 3)
	s.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	s.billboard = BaseMaterial3D.BILLBOARD_DISABLED
	s.shaded = false
	s.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	s.pixel_size = 0.7 / float(tex.get_width() / NemesisBodenwelle.RISS_BILDER)
	s.render_priority = 3
	ego.hd.add_child(s)
	s.position = bg._zu3d(p, 0.05)
	s.rotation = Vector3(-PI * 0.5, randf_range(0.0, TAU), 0.0)
	var tw := s.create_tween()
	tw.tween_interval(RISS_SEK * 0.6)
	tw.tween_property(s, "modulate:a", 0.0, RISS_SEK * 0.4)
	tw.tween_callback(s.queue_free)
