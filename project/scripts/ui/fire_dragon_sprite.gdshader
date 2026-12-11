shader_type canvas_item;

varying vec4 tint;

void vertex() {
	tint = COLOR;
}

void fragment() {
	vec4 sprite = texture(TEXTURE, UV);
	// The supplied frame has a near-black matte instead of an alpha channel.
	float value = max(sprite.r, max(sprite.g, sprite.b));
	sprite.a *= smoothstep(0.027, 0.079, value);
	COLOR = sprite * tint;
}
