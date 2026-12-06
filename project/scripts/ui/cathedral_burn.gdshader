shader_type canvas_item;

uniform float progress : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	vec2 pixel = floor(UV * 24.0);
	float noise = fract(sin(dot(pixel, vec2(12.9898, 78.233))) * 43758.5453);
	float front = UV.y + 0.11 * noise - mix(1.22, -0.12, progress);
	float heat = smoothstep(-0.17, -0.01, front);
	COLOR.rgb = mix(COLOR.rgb, mix(vec3(0.95, 0.19, 0.025), vec3(1.0, 0.87, 0.36), heat), heat);
	COLOR.a *= 1.0 - step(0.0, front);
}
