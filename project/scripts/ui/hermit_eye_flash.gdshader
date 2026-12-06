shader_type canvas_item;

uniform float intensity : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	vec3 art = texture(TEXTURE, UV).rgb;
	// The source sprite has two magenta eyes under the hood.
	float eye_region = step(0.56, UV.x) * step(UV.x, 0.64)
		* step(0.21, UV.y) * step(UV.y, 0.24);
	float magenta = smoothstep(0.24, 0.56, min(art.r, art.b) - art.g);
	COLOR.rgb = mix(COLOR.rgb, vec3(1.0, 0.10, 0.025), intensity * eye_region * magenta);
	float eye_distance = min(distance(UV, vec2(0.578, 0.222)), distance(UV, vec2(0.625, 0.222)));
	float halo = 1.0 - smoothstep(0.006, 0.027, eye_distance);
	COLOR.r = min(1.0, COLOR.r + halo * intensity * 0.55);
}
