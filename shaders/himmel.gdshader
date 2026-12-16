// Himmel aus dem HDR-Panorama (qwantani_noon_puresky_2k).
// yaw dreht das Panorama, sodass die Sonne im Bild dort steht, wo das Sonnenlicht (Knoten Sun) herkommt.
// gloom (0..1) blendet zum trüben Sumpfhimmel über, gesteuert von wetter.gd.
shader_type sky;

uniform sampler2D panorama : filter_linear, repeat_enable; // HDR: linear, also kein source_color
uniform float yaw = 4.2743;
uniform float energy = 1.0;
uniform vec3 gloom_color : source_color = vec3(0.55, 0.6, 0.52);
uniform float gloom : hint_range(0.0, 1.0) = 0.0;

void sky() {
	vec3 d = EYEDIR;
	float c = cos(yaw);
	float s = sin(yaw);
	d = vec3(c * d.x - s * d.z, d.y, s * d.x + c * d.z);
	vec2 uv = vec2(atan(d.x, -d.z) / TAU + 0.5, acos(clamp(d.y, -1.0, 1.0)) / PI);
	vec3 col = textureLod(panorama, uv, 0.0).rgb * energy; // textureLod: keine Naht dort, wo atan umspringt
	float light = clamp(dot(col, vec3(0.3, 0.59, 0.11)), 0.0, 1.5);
	COLOR = mix(col, gloom_color * (0.6 + 0.4 * light), gloom);
}
