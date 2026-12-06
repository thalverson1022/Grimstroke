shader_type canvas_item;

void fragment() {
	vec3 art = texture(TEXTURE, UV).rgb;
	float blue = smoothstep(0.025, 0.34, art.b - art.r);
	COLOR.rgb = mix(COLOR.rgb, vec3(art.b, art.g * 0.28, art.r * 0.55), blue);
}
