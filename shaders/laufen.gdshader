// Bewegt Beine, Schuhe und Arme von Domowoi beim Laufen (gesteuert von laufen.gd). Das Modell hat kein Skelett.
// Im Mesh zeigt +y nach vorn und +z nach unten; links und rechts unterscheidet das Vorzeichen von x.
shader_type spatial;

uniform sampler2D farbe : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D rau_metall : hint_default_white, filter_linear_mipmap, repeat_enable; // g = Rauheit, b = Metall
uniform bool vertexfarben = true;
uniform int teil = 0; // 0 = Bein, 1 = Schuh, 2 = Arm

uniform float bein_winkel = 0.6; // größter Ausschlag (Radiant)
uniform float arm_winkel = 0.5;
uniform float huefte = 0.85; // Drehpunkt der Beine (z), unter dem Kleid versteckt
uniform float knoechel = 1.28;
uniform float schulter = 0.16; // Drehpunkt der Arme (Abstand von der Mitte)
uniform float schulter_hoehe = 0.55; // und seine Höhe (z)
uniform float arm_senken = 0.45; // so weit hängen die Arme tiefer als im Modell (Radiant), auch im Stehen
uniform float fuss_heben = 0.09;

instance uniform float schwung = 0.0; // -1..1: rechtes Bein hinten .. vorn
instance uniform float heben = 0.0; // -1..1: welcher Fuß gerade nach vorn geht und deshalb angehoben ist

vec2 drehen(vec2 v, float a) {
	return vec2(v.x * cos(a) + v.y * sin(a), v.y * cos(a) - v.x * sin(a));
}

void vertex() {
	float seite = VERTEX.x < 0.0 ? -1.0 : 1.0;
	if (teil == 2) { // Arme schwingen waagerecht, entgegen dem Bein derselben Seite
		vec2 q = drehen(vec2(VERTEX.x * seite - schulter, VERTEX.z - schulter_hoehe), -arm_senken);
		VERTEX.xz = vec2((q.x + schulter) * seite, q.y + schulter_hoehe);
		vec2 m = drehen(vec2(NORMAL.x * seite, NORMAL.z), -arm_senken);
		NORMAL.xz = vec2(m.x * seite, m.y);
		float a = -arm_winkel * schwung * seite;
		vec2 p = drehen(vec2(VERTEX.y, VERTEX.x * seite - schulter), a);
		VERTEX.xy = vec2((p.y + schulter) * seite, p.x);
		vec2 n = drehen(vec2(NORMAL.y, NORMAL.x * seite), a);
		NORMAL.xy = vec2(n.y * seite, n.x);
	} else {
		float a = bein_winkel * schwung * seite;
		if (teil == 1) { // Schuh bleibt etwas flacher als das Bein
			VERTEX.yz = drehen(VERTEX.yz - vec2(0.0, knoechel), -0.7 * a) + vec2(0.0, knoechel);
			NORMAL.yz = drehen(NORMAL.yz, -0.7 * a);
		}
		VERTEX.yz = drehen(VERTEX.yz - vec2(0.0, huefte), a) + vec2(0.0, huefte);
		VERTEX.z -= fuss_heben * max(0.0, heben * seite);
		NORMAL.yz = drehen(NORMAL.yz, a);
	}
}

void fragment() {
	ALBEDO = texture(farbe, UV).rgb * (vertexfarben ? COLOR.rgb : vec3(1.0));
	vec3 rm = texture(rau_metall, UV).rgb;
	ROUGHNESS = rm.g;
	METALLIC = rm.b;
}
