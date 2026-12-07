shader_type canvas_item;
// Пост-обработка пиксельной диорамы: ограничение палитры (постеризация)
// и лёгкий дизеринг. Накладывается на SubViewportContainer.
// Хотите свою палитру — замените этот шейдер или подайте текстуру-палитру.

uniform float color_levels : hint_range(2.0, 32.0) = 10.0;
uniform float dither_strength : hint_range(0.0, 1.0) = 0.35;
uniform float saturation : hint_range(0.0, 2.0) = 1.05;

float bayer4(vec2 p) {
	int x = int(mod(p.x, 4.0));
	int y = int(mod(p.y, 4.0));
	int idx = x + y * 4;
	float m[16] = float[16](0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0,
		3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0);
	return m[idx] / 16.0 - 0.5;
}

void fragment() {
	vec4 c = texture(TEXTURE, UV);
	float g = dot(c.rgb, vec3(0.299, 0.587, 0.114));
	c.rgb = mix(vec3(g), c.rgb, saturation);
	vec2 px = UV / TEXTURE_PIXEL_SIZE;
	float d = bayer4(px) * dither_strength / color_levels;
	c.rgb = floor((c.rgb + d) * color_levels + 0.5) / color_levels;
	COLOR = c;
}
