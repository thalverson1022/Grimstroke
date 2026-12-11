shader_type canvas_item;

uniform float cooling : hint_range(0.0, 1.0) = 0.0;
uniform float dissolve : hint_range(0.0, 1.0) = 0.0;
varying vec4 tint;

void vertex() {
	tint = COLOR;
}

void fragment() {
	vec4 sprite = texture(TEXTURE, UV);
	vec3 rgb = sprite.rgb;
	// Match the fire form's matte removal before darkening the flames.
	sprite.a *= smoothstep(0.027, 0.079, max(rgb.r, max(rgb.g, rgb.b)));
	float warmth = smoothstep(0.09, 0.46, rgb.r - rgb.b);
	vec2 patch = floor(UV * vec2(19.0, 12.0));
	float threshold = fract(sin(dot(patch, vec2(79.1, 31.7))) * 43758.5);
	float extinguished = smoothstep(threshold * 0.68, threshold * 0.68 + 0.28, cooling);
	float intensity = dot(rgb, vec3(0.299, 0.587, 0.114));
	vec3 ash = intensity * vec3(0.36, 0.42, 0.52);
	rgb = mix(rgb * mix(vec3(1.0), vec3(0.66, 0.74, 0.87), cooling), ash, warmth * extinguished);
	vec2 grain = floor(UV * vec2(106.0, 80.0));
	float fleck = fract(sin(dot(grain, vec2(37.9, 113.3))) * 7931.7);
	float breakup = UV.y * 0.52 + fleck * 0.38 + threshold * 0.08;
	float edge = smoothstep(dissolve - 0.036, dissolve, breakup) * (1.0 - smoothstep(dissolve, dissolve + 0.085, breakup));
	rgb = mix(rgb, vec3(0.63, 0.84, 1.0), edge * smoothstep(0.0, 0.1, dissolve));
	sprite.a *= smoothstep(dissolve - 0.045, dissolve + 0.012, breakup) * (1.0 - smoothstep(0.97, 1.0, dissolve));
	COLOR = vec4(rgb, sprite.a) * tint;
}
