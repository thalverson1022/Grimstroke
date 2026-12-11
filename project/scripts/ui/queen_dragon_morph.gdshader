shader_type canvas_item;

uniform float progress : hint_range(0.0, 1.0) = 0.0;
uniform float pulse : hint_range(0.0, 1.0) = 0.0;
uniform bool emerging = false;

varying vec4 tint;

void vertex() {
	tint = COLOR;
	float tension = sin(progress * PI);
	VERTEX.x += sin(UV.y * 21.0 - TIME * 12.0) * (tension * 13.0 + pulse * 5.0);
	VERTEX.y += sin(UV.x * 17.0 + TIME * 9.0) * (tension * 8.0 + pulse * 3.0);
}

void fragment() {
	vec4 paint = texture(TEXTURE, UV);
	float ice = UV.y * 0.54 + 0.23
		+ sin(UV.x * 57.0 + UV.y * 31.0) * 0.11
		+ sin(UV.x * 119.0 - UV.y * 84.0) * 0.06;
	float edge = smoothstep(-0.055, 0.055, ice - progress);
	float rim = (1.0 - smoothstep(0.0, 0.095, abs(ice - progress))) * sin(progress * PI);
	float shimmer = pulse * pow(0.5 + 0.5 * sin(UV.y * 24.0 - TIME * 10.0), 5.0);
	paint.rgb = mix(paint.rgb, vec3(0.53, 0.86, 1.0), clamp(rim * 0.75 + shimmer * 0.34, 0.0, 1.0));
	paint.a *= emerging ? 1.0 - edge : edge;
	COLOR = paint * tint;
}
