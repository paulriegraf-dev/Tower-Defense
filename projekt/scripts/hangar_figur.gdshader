shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
// 02.12. (Block N3): Hangar-Figur – steht genau bildschirmparallel (jeder Bildpunkt gleich groß), nächster Nachbar,
// dünne Kontur in Bildschirmpixeln und Randlicht von oben. `auftauchen` baut die Figur von den Füßen her auf (Beam).

uniform sampler2D bild : source_color, filter_nearest, repeat_disable;
uniform vec4 feld = vec4(0.0, 0.0, 1.0, 1.0);   // Ausschnitt: links, oben, rechts, unten (UV)
uniform vec2 mitte = vec2(0.0);                 // Mitte des Bilds gegen den Fuß (Sprite3D.offset)
uniform vec4 ton : source_color = vec4(1.0);
uniform vec4 rand : source_color = vec4(1.0);
uniform float weit = 0.3;                       // Breite der Kontur in Bildpunkten der Figur
uniform float randlicht = 0.35;
uniform float weiss = 0.0;
uniform float auftauchen = 1.0;

void vertex() {
	// Fläche ringsum um einen Bildpunkt größer: Kontur auch dort, wo die Figur bis an den Rand ihres Ausschnitts reicht
	vec2 k = 1.0 + 2.0 / ((feld.zw - feld.xy) * vec2(textureSize(bild, 0)));
	VERTEX.xy = mitte + (VERTEX.xy - mitte) * k;
	vec2 um = (feld.xy + feld.zw) * 0.5;
	UV = um + (UV - um) * k;
	float gx = length(MODEL_MATRIX[0].xyz);
	float gy = length(MODEL_MATRIX[1].xyz);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0] * gx, INV_VIEW_MATRIX[1] * gy, INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
}

float da(vec2 uv) {
	if (uv.x < feld.x || uv.y < feld.y || uv.x >= feld.z || uv.y >= feld.w) {
		return 0.0;
	}
	float grenze = mix(feld.w, feld.y, auftauchen);
	return uv.y < grenze ? 0.0 : step(0.5, texture(bild, uv).a);
}

void fragment() {
	vec2 p = 1.0 / vec2(textureSize(bild, 0));
	if (da(UV) > 0.5) {
		vec3 f = texture(bild, UV).rgb * ton.rgb;
		if (da(UV - vec2(0.0, p.y)) < 0.5) {
			f = mix(f, rand.rgb, randlicht * rand.a);
		}
		ALBEDO = mix(f, vec3(1.0), weiss);
	} else if (da(UV - vec2(p.x, 0.0)) * da(UV + vec2(p.x, 0.0)) * da(UV - vec2(0.0, p.y)) * da(UV + vec2(0.0, p.y)) > 0.5) {
		ALBEDO = vec3(0.02, 0.01, 0.03);   // einzelnes Loch im Blatt: dunkel füllen statt umranden
	} else {
		float nah = 0.0;
		vec2 w = p * weit;
		nah = max(nah, max(da(UV + vec2(w.x, 0.0)), da(UV - vec2(w.x, 0.0))));
		nah = max(nah, max(da(UV + vec2(0.0, w.y)), da(UV - vec2(0.0, w.y))));
		if (nah < 0.5 || rand.a < 0.02) {
			discard;
		}
		ALBEDO = rand.rgb * rand.a;
	}
}
