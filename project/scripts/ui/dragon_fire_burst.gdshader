shader_type canvas_item;
render_mode blend_add;

uniform float progress : hint_range(0.0, 1.0) = 0.0;
uniform float strength : hint_range(0.0, 1.0) = 1.0;

float random_cell(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 cell = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(random_cell(cell), random_cell(cell + vec2(1.0, 0.0)), f.x),
		mix(random_cell(cell + vec2(0.0, 1.0)), random_cell(cell + vec2(1.0)), f.x), f.y);
}

void fragment() {
	vec2 p = (UV - vec2(0.5, 0.67)) * vec2(1.7, 1.2);
	float elapsed = progress;
	float radius = mix(0.16, 0.68, smoothstep(0.0, 0.56, elapsed));
	float roll = noise(vec2(p.x * 7.0, p.y * 5.0 + elapsed * 12.0));
	roll = mix(roll, noise(vec2(p.x * 17.0, p.y * 13.0 + elapsed * 19.0)), 0.34);
	float falloff = 1.0 - smoothstep(radius * 0.1, radius, length(p * vec2(0.85, 1.16)));
	float flame = smoothstep(0.11, 0.65, falloff * 0.74 + roll * 0.57 - 0.20) * falloff;
	float envelope = smoothstep(0.0, 0.09, elapsed) * (1.0 - smoothstep(0.32, 1.0, elapsed));
	vec3 heat = mix(vec3(0.72, 0.08, 0.015), vec3(1.0, 0.43, 0.06), smoothstep(0.12, 0.60, flame));
	heat = mix(heat, vec3(1.0, 0.89, 0.58), smoothstep(0.52, 0.95, flame) * (1.0 - elapsed));
	float spark = 0.0;
	for (int i = 0; i < 24; i++) {
		float seed = float(i);
		float side = random_cell(vec2(seed, 3.0)) * 2.0 - 1.0;
		float speed = 0.20 + random_cell(vec2(seed, 8.0)) * 0.48;
		vec2 offset = vec2(side * (0.07 + elapsed * speed), -elapsed * speed - random_cell(vec2(seed, 5.0)) * 0.21);
		spark += 1.0 - smoothstep(0.003, 0.012, length(p - offset));
	}
	float embers = spark * smoothstep(0.05, 0.19, elapsed) * (1.0 - elapsed) * strength;
	COLOR = vec4(mix(heat, vec3(1.0, 0.72, 0.21), clamp(embers, 0.0, 1.0)),
		clamp(flame * envelope * strength + embers * strength, 0.0, 0.95));
}
