shader_type canvas_item;

uniform float intensity : hint_range(0.0, 1.0) = 0.0;
varying vec4 actor_tint;

void vertex() {
	actor_tint = COLOR;
}

void fragment() {
	vec2 tip = vec2(0.905, 0.057);
	vec2 base = vec2(0.79, 0.375);
	vec2 axis = base - tip;
	float along = clamp(dot(UV - tip, axis) / dot(axis, axis), 0.0, 1.0);
	float distance_to_horn = length(UV - (tip + along * axis));
	float width = mix(0.007, 0.017, along);
	float bloom = (1.0 - smoothstep(width, width + 0.038, distance_to_horn)) * intensity;
	float core = (1.0 - smoothstep(width * 0.55, width * 1.15, distance_to_horn)) * intensity;
	float art_alpha = COLOR.a;
	float halo_alpha = bloom * 0.60 * (1.0 - art_alpha) * actor_tint.a;
	vec3 glow = vec3(0.71, 0.29, 1.0);
	COLOR.rgb = mix(COLOR.rgb, vec3(0.92, 0.76, 1.0), core * art_alpha * 0.7);
	COLOR.rgb += glow * bloom * art_alpha * 0.36;
	COLOR.rgb = mix(COLOR.rgb, glow, halo_alpha / max(0.0001, art_alpha + halo_alpha));
	COLOR.a = art_alpha + halo_alpha;
}
