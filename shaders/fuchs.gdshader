// Bewegt Beine, Schwanz und Kopf des Fuchses (gesteuert von fuchs_gang.gd). Das Modell hat kein Skelett.
// Gerechnet wird in den Maßen des ganzen Modells: +z = vorn, +y = oben, Pfoten bei y = 0. Alle Teile (auch Augen und Zähne) benutzen denselben Shader.
shader_type spatial;

uniform mat4 ins_modell; // vom Mesh in die Maße des Modells
uniform mat4 ins_mesh; // und zurück
uniform vec4 farbe : source_color = vec4(1.0);
uniform float rauheit = 0.8;

uniform float bein_winkel = 0.55; // größter Ausschlag (Radiant)
uniform float huefte = 0.032; // Drehpunkt der Beine (Höhe)
uniform float vorderbein = -0.017; // und ihre Lage (z)
uniform float hinterbein = -0.055;
uniform float pfote_heben = 0.006;
uniform vec2 hals = vec2(-0.02, 0.043); // Drehpunkt des Kopfes (z, y)

instance uniform float schritt = 0.0; // Phase des Schritts (Radiant)
instance uniform float tempo = 0.0; // 0 = steht, 1 = läuft
instance uniform float schnuppern = 0.0; // 0 = Kopf oben, 1 = Nase am Boden
instance uniform float wedeln = 0.0; // Phase des Schwanzes
instance uniform float kurve = 0.0; // so stark biegt sich der Rücken in die Kurve, positiv = nach links (+x)
instance uniform float blick = 0.0; // so weit ist der Kopf zur Seite gedreht (Radiant), positiv = nach links
uniform float mitte = -0.036; // Mitte des Körpers (z), darum dreht er sich

// Dreht v = (z, y) um den Winkel a, positiv = nach vorn unten.
vec2 drehen(vec2 v, float a) {
	return vec2(v.x * cos(a) + v.y * sin(a), v.y * cos(a) - v.x * sin(a));
}

void vertex() {
	vec3 p = (ins_modell * vec4(VERTEX, 1.0)).xyz;
	vec3 n = mat3(ins_modell) * NORMAL;

	float schwanz = smoothstep(-0.066, -0.078, p.z);
	float bein = smoothstep(0.036, 0.022, p.y) * smoothstep(0.0005, 0.003, abs(p.x)) * (1.0 - schwanz);
	bool vorn = p.z > -0.037;
	// Trab: vorn links läuft mit hinten rechts
	float phase = schritt + (vorn == (p.x > 0.0) ? 0.0 : PI);
	float a = -bein_winkel * sin(phase) * tempo * bein;
	vec2 drehpunkt = vec2(vorn ? vorderbein : hinterbein, huefte);
	p.zy = drehen(p.zy - drehpunkt, a) + drehpunkt;
	n.zy = drehen(n.zy, a);
	p.y += pfote_heben * max(0.0, cos(phase)) * tempo * bein; // die Pfote, die nach vorn geht

	// Schwanz schwingt, die Spitze am meisten
	float weit = clamp((-0.066 - p.z) / 0.066, 0.0, 1.0);
	p.x += sin(wedeln - weit * 1.5) * weit * weit * 0.022;
	p.y += weit * weit * tempo * 0.014; // beim Laufen gestreckt

	// Kopf und Hals
	float kopf = smoothstep(-0.024, -0.008, p.z) * smoothstep(0.036, 0.047, p.y);
	float k = kopf * (schnuppern * 1.0 + sin(schritt * 2.0) * 0.06 * tempo);
	p.zy = drehen(p.zy - hals, k) + hals;
	n.zy = drehen(n.zy, k);
	p.xz = drehen(p.xz - vec2(0.0, hals.x), blick * kopf) + vec2(0.0, hals.x);
	n.xz = drehen(n.xz, blick * kopf);

	// Rücken biegen: ein Bogen, Schwanz und Nase laufen gerade weiter
	float d = p.z - mitte;
	float nah = clamp(d, -0.04, 0.04);
	p.x += kurve * nah * (2.0 * d - nah);

	VERTEX = (ins_mesh * vec4(p, 1.0)).xyz;
	NORMAL = normalize(mat3(ins_mesh) * n);
}

void fragment() {
	ALBEDO = COLOR.rgb * farbe.rgb;
	ROUGHNESS = rauheit;
}
