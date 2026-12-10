class_name Marke
extends RefCounted
## Marke des Spiels – Technoclan-Siegel (b4) und Schriftzug in „Brakk Holo Hoch“.
## Eine Quelle für den Namen: project.godot `application/config/name`, gelesen über ProjectSettings. Der Kurzname (Icons,
## Manifest, Homescreen) steht als Konstante daneben. Namensänderung: config/name (und ggf. KURZNAME) ändern, dann einmal
## `werkzeuge/marke_bauen.gd` laufen lassen (Splash, Bilder der Ladeseite, Icons, Manifest, Tipps in web/shell.html).
## Der Ordner der Spielstände hängt nicht mehr am Namen (project.godot `custom_user_dir_name`, fest).
##
## Zwei Anordnungen, Maße im UI-Raster 640×360 (1 Siegelpixel = 1 UI-Pixel = 3 Bildschirmpixel bei 1080p):
## - hoch: Siegel über dem Schriftzug, mittig – Web-Ladeseite, Boot-Splash, Titelbild, Ladebild stehen exakt gleich.
## - quer: Siegel links, Schriftzug rechts – Hauptliste oben links (statt des alten Logos).

const Stil := preload("res://scripts/ui/ui_stil.gd")

const KURZNAME := "TD Battler"   # sprache: fest (Eigenname)
const BESCHREIBUNG := "Tower Defense im Browser"     # im Manifest: Name – Beschreibung   # sprache: fest (nur im Web-Manifest, nicht im Spiel)
const GRUND := Color("140a22")                       # Grundfarbe überall (Ladeseite, Splash, Titel, Ladebild)

const SIEGEL := "res://assets/neu/marke/siegel_128.png"
const SIEGEL_LEER := "res://assets/neu/marke/siegel_128_leer.png"   # ohne Kern-Licht: zum Füllen von unten
const SIEGEL_64 := "res://assets/neu/marke/siegel_64.png"
const SIEGEL_32 := "res://assets/neu/marke/siegel_32.png"
const SIEGEL_16 := "res://assets/neu/marke/siegel_16.png"

const RASTER := Vector2(640, 360)
const HOCH_SIEGEL := Rect2(256, 62, 128, 128)
const HOCH_NAME_Y := 208.0
const HOCH_NAME_GROSS := 24          # 24 = 1 Schriftpixel je UI-Pixel (Holo-Schrift: 24 Schriftpixel je Geviert)
const LINIE := Rect2(250, 236, 140, 1)
const PROZENT_Y := 246.0
const TIPP_Y := 278.0
const AUFFORDERUNG_Y := 248.0
const QUER_ORT := Vector2(14, 10)
const QUER_SIEGEL := 64.0
const QUER_NAME_GROSS := 16
# Sechseck des 128er-Siegels (Siegelpixel): Mitte senkrecht, Halbbreite, Abstand der Spitze – für die Füllkante
const HEX_MITTE_Y := 64.5
const HEX_HALB := 48.0
const HEX_SPITZE := 55.43

static var _bilder := {}


static func spielname() -> String:
	return str(ProjectSettings.get_setting("application/config/name", "TD Battler"))   # sprache: fest (Eigenname)


static func textur(pfad: String) -> Texture2D:
	if not _bilder.has(pfad):
		_bilder[pfad] = load(pfad) if ResourceLoader.exists(pfad) else null
	return _bilder[pfad]


## Siegel in `r` (UI-Pixel); `fuellung` < 1: leere Fassung, von unten in ganzen Siegelzeilen mit Licht gefüllt, an der
## Füllhöhe eine feine Leuchtkante über die Breite des Sechsecks.
static func siegel(ci: CanvasItem, r: Rect2, fuellung: float = 1.0, alpha: float = 1.0) -> void:
	var voll := textur(SIEGEL)
	if voll == null:
		return
	var weiss := Color(1, 1, 1, alpha)
	if fuellung >= 1.0:
		ci.draw_texture_rect(voll, r, false, weiss)
		return
	var leer := textur(SIEGEL_LEER)
	ci.draw_texture_rect(leer if leer != null else voll, r, false, weiss if leer != null else Color(0.3, 0.3, 0.35, alpha))
	var n := voll.get_height()
	var s := r.size.y / n
	var zeilen := floori(n * clampf(fuellung, 0.0, 1.0))
	if zeilen <= 0:
		return
	var y0 := n - zeilen
	ci.draw_texture_rect_region(voll, Rect2(r.position.x, r.position.y + y0 * s, r.size.x, zeilen * s), Rect2(0, y0, voll.get_width(), zeilen), weiss)
	var dy := absf(y0 - 0.5 - HEX_MITTE_Y)   # Mitte der Zeile über der Füllung
	var halb := HEX_HALB if dy <= HEX_SPITZE / 2.0 else HEX_HALB * (HEX_SPITZE - dy) / (HEX_SPITZE / 2.0)
	if halb > 1.0:
		var mx := r.position.x + r.size.x / 2.0
		var ky := r.position.y + (y0 - 1) * s
		ci.draw_rect(Rect2(mx - halb * s, ky, 2.0 * halb * s, s), Color(Stil.HOLO_TEXT, 0.75 * alpha))
		ci.draw_rect(Rect2(mx - halb * s, ky - 2.0 * s, 2.0 * halb * s, 2.0 * s), Color(Stil.HOLO, 0.18 * alpha))


## Weicher lila Schein hinter dem Kern (Titel: das Siegel leuchtet).
static func schein(ci: CanvasItem, mitte: Vector2, staerke: float) -> void:
	if staerke <= 0.0:
		return
	for i in 5:
		ci.draw_circle(mitte, 20.0 + i * 9.0, Color(Stil.HOLO, 0.035 * staerke))
	ci.draw_circle(mitte, 12.0, Color(Stil.HOLO_TEXT, 0.05 * staerke))


## Schriftzug in der Holo-Schrift mit lila Glühen; `zeit` >= 0: eine helle Abtastzeile läuft ab und zu hindurch.
## `links` = Text beginnt bei mitte.x (sonst mittig). Gibt die Breite zurück.
static func schriftzug(ci: CanvasItem, mitte: Vector2, groesse: int, alpha: float = 1.0, zeit: float = -1.0, links: bool = false) -> float:
	var text := spielname().to_upper()
	var w := Stil.titel_breite(text, groesse)
	var p := Vector2(mitte.x if links else roundf(mitte.x - w / 2.0), mitte.y)
	for o: Vector2 in [Vector2(-1, 0), Vector2(1, 0), Vector2(0, -1), Vector2(0, 1)]:
		Stil.titel(ci, p + o, text, groesse, Color(Stil.HOLO, 0.32 * alpha))
	Stil.titel(ci, p, text, groesse, Color(Stil.HOLO_TEXT, alpha))
	if zeit >= 0.0:
		var h := roundf(groesse * 0.6)
		var lauf := fposmod(zeit, 3.2) / 0.9   # alle 3,2 s einmal von oben nach unten
		if lauf < 1.0:
			var y := roundf(mitte.y - h / 2.0 + lauf * h)
			ci.draw_rect(Rect2(p.x - 2.0, y, w + 4.0, 1.0), Color(Stil.HOLO_HELL, 0.45 * alpha))
	return w


## Marke hoch an ihrem festen Ort (Siegel über dem Schriftzug). `schein` > 0: das Siegel leuchtet (Titelbild).
static func hoch(ci: CanvasItem, fuellung: float = 1.0, alpha: float = 1.0, zeit: float = -1.0, glanz: float = 0.0) -> void:
	schein(ci, HOCH_SIEGEL.get_center(), glanz * alpha)
	siegel(ci, HOCH_SIEGEL, fuellung, alpha)
	schriftzug(ci, Vector2(RASTER.x / 2.0, HOCH_NAME_Y), HOCH_NAME_GROSS, alpha, zeit)


## Rechteck der Marke quer (Siegel + Schriftzug) ab `ort`.
static func quer_groesse() -> Vector2:
	return Vector2(QUER_SIEGEL + 6.0 + Stil.titel_breite(spielname().to_upper(), QUER_NAME_GROSS), QUER_SIEGEL)


## Marke quer: Siegel (64er) links, Schriftzug rechts mit Leuchtlinie darunter wie die Titel im Startmenü.
static func quer(ci: CanvasItem, ort: Vector2, alpha: float = 1.0, zeit: float = -1.0) -> void:
	var s := textur(SIEGEL_64)
	if s != null:
		ci.draw_texture_rect(s, Rect2(ort, Vector2(QUER_SIEGEL, QUER_SIEGEL)), false, Color(1, 1, 1, alpha))
	var x := ort.x + QUER_SIEGEL + 6.0
	var cy := ort.y + QUER_SIEGEL / 2.0 - 2.0
	var w := schriftzug(ci, Vector2(x, cy), QUER_NAME_GROSS, alpha, zeit, true)
	ci.draw_rect(Rect2(x, cy + 9.0, w + 10.0, 1.0), Color(Stil.HOLO_TEXT, 0.85 * alpha))
	ci.draw_rect(Rect2(x, cy + 10.0, w + 10.0, 2.0), Color(Stil.HOLO_HELL, 0.22 * alpha))


## Dünne Holo-Linie unter der Marke: `anteil` gefüllt; `puls`: ganz gefüllt, ruhig pulsierend, ein Lichtpunkt wandert.
static func linie(ci: CanvasItem, anteil: float, alpha: float, zeit: float, puls: bool = false) -> void:
	var r := LINIE
	ci.draw_rect(Rect2(r.position.x, r.position.y - 1.0, r.size.x, 3.0), Color(Stil.HOLO, 0.10 * alpha))
	ci.draw_rect(r, Color(Stil.HOLO, 0.35 * alpha))
	if puls:
		var a := 0.55 + 0.35 * sin(zeit * 2.4)
		ci.draw_rect(r, Color(Stil.HOLO_TEXT, a * alpha))
		var px := r.position.x + fposmod(zeit * 70.0, r.size.x)
		ci.draw_rect(Rect2(roundf(px) - 6.0, r.position.y, 12.0, 1.0), Color(Color.WHITE, 0.8 * alpha))
		return
	var w := roundf(r.size.x * clampf(anteil, 0.0, 1.0))
	if w > 0.0:
		ci.draw_rect(Rect2(r.position, Vector2(w, 1.0)), Color(Stil.HOLO_TEXT, 0.95 * alpha))
		ci.draw_rect(Rect2(r.position.x + w - 1.0, r.position.y - 1.0, 2.0, 3.0), Color(Color.WHITE, alpha))


## Feine Abtastzeilen (jede dritte UI-Zeile ein Hauch heller) – Grund von Ladebild und Ladeseite.
static func abtastzeilen(ci: CanvasItem, r: Rect2, alpha: float) -> void:
	var y := r.position.y + 1.0
	while y < r.end.y:
		ci.draw_rect(Rect2(r.position.x, y, r.size.x, 1.0), Color(Stil.HOLO, 0.045 * alpha))
		y += 3.0
