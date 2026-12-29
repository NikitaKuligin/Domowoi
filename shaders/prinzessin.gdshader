// Bewegt die Arme der Froschprinzessin (gesteuert von frog_npc.gd). Das Modell hat kein Skelett, aber Oberarm, Unterarm und Hand sind eigene Teile.
// Am Ende löst sie sich auf (weg): immer mehr Bildpunkte fehlen. Echte Durchsichtigkeit würde das Innere des Modells zeigen.
// Im Mesh zeigt +z nach vorn, +y nach oben, ihr rechter Arm liegt bei -x. Füße bei y = 0, sie ist 1 hoch.
shader_type spatial;

uniform sampler2D farbe : source_color, filter_linear_mipmap, repeat_enable;
uniform float rauheit = 0.8;
uniform bool arme = false; // nur bei Armen und Händen

uniform vec2 schulter = vec2(0.14, 0.68); // Drehpunkte: Abstand von der Mitte, Höhe
uniform vec2 ellbogen = vec2(0.21, 0.53);
uniform float schwung_winkel = 0.5; // beim Gehen (Radiant)
uniform float arm_hoch = 1.55; // so weit hebt sie den Arm zum Winken

instance uniform float schwung = 0.0; // -1..1: rechter Arm hinten .. vorn, der linke umgekehrt
instance uniform float winken = 0.0; // 0 = Arm unten, 1 = Arm oben (rechts)
instance uniform float weg = 0.0; // 0 = ganz da, 1 = verschwunden
instance uniform float welle = 0.0; // -1..1: Unterarm nach innen .. außen beim Winken

vec2 drehen(vec2 v, float a) {
	return vec2(v.x * cos(a) - v.y * sin(a), v.x * sin(a) + v.y * cos(a));
}

void vertex() {
	if (arme) {
		float seite = VERTEX.x < 0.0 ? -1.0 : 1.0;
		float rechts = seite < 0.0 ? winken : 0.0;
		vec3 p = vec3(VERTEX.x * seite, VERTEX.yz); // nach außen = +x
		vec3 n = vec3(NORMAL.x * seite, NORMAL.yz);
		// Ellbogen: beim Winken geknickt, beim Gehen ganz leicht nach vorn
		float unten = smoothstep(0.548, 0.512, p.y);
		float knick = (0.75 + 0.4 * welle) * rechts * unten;
		p.xy = drehen(p.xy - ellbogen, knick) + ellbogen;
		n.xy = drehen(n.xy, knick);
		float beugen = 0.15 * abs(schwung) * (1.0 - rechts) * unten;
		p.zy = drehen(p.zy - vec2(0.0, ellbogen.y), beugen) + vec2(0.0, ellbogen.y);
		// Schulter
		float hoch = arm_hoch * rechts;
		p.xy = drehen(p.xy - schulter, hoch) + schulter;
		n.xy = drehen(n.xy, hoch);
		float vor = -schwung_winkel * schwung * seite * (1.0 - rechts);
		p.zy = drehen(p.zy - vec2(0.0, schulter.y), vor) + vec2(0.0, schulter.y);
		n.zy = drehen(n.zy, vor);
		VERTEX = vec3(p.x * seite, p.yz);
		NORMAL = vec3(n.x * seite, n.yz);
	}
}

void fragment() {
	if (fract(52.9829189 * fract(dot(floor(FRAGCOORD.xy), vec2(0.06711056, 0.00583715)))) < weg) {
		discard;
	}
	ALBEDO = texture(farbe, UV).rgb;
	ROUGHNESS = rauheit;
}
