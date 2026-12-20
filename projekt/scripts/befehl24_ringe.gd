class_name BefehlRinge
extends RefCounted
## Befehl 24 – Sprung- und Durchschlagring werden spät schwächer (`o24.ringdaempfer`): Gegen die dichten Wellen trifft
## jeder Schuss sonst vier und mehr Ziele. Der Abschlag gilt nur für die zusätzlichen Ziele, wächst von daempf_ab bis
## daempf_voll gleichmäßig an und lässt den ersten Treffer und alle anderen Ringe in Ruhe.

const RINGE: Array[String] = ["abpraller", "durchschuss"]

var o24: Order24


func _init(e: Order24) -> void:
	o24 = e


## 0 = noch kein Abschlag, 1 = voll.
func anteil() -> float:
	return clampf((o24.plan_zeit() - o24.wf("daempf_ab")) / maxf(1.0, o24.wf("daempf_voll") - o24.wf("daempf_ab")), 0.0, 1.0)


func spruenge(n: int) -> int:
	return mini(n, int(o24.w("b24_sprung_max")))


## Faktor auf den Schaden des Sprungs Nummer `i` (0 = der erste).
func sprung_mal(i: int) -> float:
	var stufen: Array = o24.w("b24_sprung_mal")
	return lerpf(1.0, float(stufen[mini(i, stufen.size() - 1)]) / 100.0, anteil())


## Faktor auf den Schaden am Gegner Nummer `i` hinter dem ersten (1 = der nächste dahinter).
func durch_mal(i: int) -> float:
	return lerpf(1.0, maxf(0.0, 1.0 - o24.wf("b24_durch_abfall") / 100.0 * float(i)), anteil())


## Werte-Fenster: so viel machen die zusätzlichen Treffer gerade (Prozent des ersten Treffers), `d` = Werte der Ringstufe.
func stand(ring: String, d: Dictionary) -> String:
	var teile: Array[String] = []
	if ring == "durchschuss":
		for i in (d["weitere"] as Array).size():
			teile.append("%d %%" % roundi(100.0 * float(d["weitere"][i]) * durch_mal(i + 1)))
	else:
		for i in spruenge(int(d["spruenge"])):
			teile.append("%d %%" % roundi(100.0 * float(d["sprung_anteil"]) * sprung_mal(i)))
	return Sprache.t("jetzt %s") % " · ".join(teile)


## Zusatz für Ringkarte und [I] ("" = dieser Ring wird nicht schwächer).
static func hinweis(ring: String) -> String:
	match ring:
		"abpraller":
			return Sprache.t("in Befehl 24 späte Sprünge schwächer")
		"durchschuss":
			return Sprache.t("in Befehl 24 später Durchschlag schwächer")
	return ""
