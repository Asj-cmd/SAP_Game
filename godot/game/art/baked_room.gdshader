shader_type spatial;
// PT29-1: a finished room: its colours times light worked out beforehand
// (tools/rooms). No live light reaches it, so it costs next to nothing to draw.
render_mode unshaded, cull_back, shadows_disabled;
uniform sampler2D colour_map : source_color, filter_linear_mipmap_anisotropic, repeat_enable, hint_default_white;
uniform sampler2D light_map : filter_linear, repeat_disable, hint_default_white;
uniform bool from_image = true; // else the light is in CUSTOM0
uniform float light_max = 1.0;
uniform float exposure = 1.0;
uniform vec3 wall_tint = vec3(1.0); // the other family's walls (the paint finish.py marks)
varying vec3 lit;
varying vec3 tint; // the corner's colour with the other family's paint, linear

void vertex() {
	lit = CUSTOM0.rgb;
	// Stored as sRGB: 8 bits are too few for dark linear ones.
	tint = pow(COLOR.rgb, vec3(2.2)) * mix(wall_tint, vec3(1.0), COLOR.a);
}

// The picture's own curve, then the game's Filmic curve (white 6) undone, so the
// grade does not darken it a second time.
vec3 graded(vec3 x) {
	vec3 y = 0.655 * (1.0 - exp(-x * 1.35)); // the game's grade clips above 0.66
	const float A = 0.88; const float B = 0.6; const float C = 0.1; const float D = 0.002; const float F = 0.06;
	float w = (6.0 * (A * 6.0 + C * B) + D) / (6.0 * (A * 6.0 + B) + F) - 0.0333333;
	vec3 t = y * w + 0.0333333;
	vec3 a = A * (1.0 - t);
	vec3 b = B * (C - t);
	vec3 c = D - t * F;
	return (-b + sqrt(max(b * b - 4.0 * a * c, vec3(0.0)))) / (2.0 * a);
}

void fragment() {
	vec3 c = texture(colour_map, UV).rgb;
	// Compatibility's unshaded colours arrive as sRGB, and are taken as sRGB.
	// (PT30-2: this polynomial is within a shade of c^2.2 and far cheaper on an old card.)
	if (OUTPUT_IS_SRGB) c *= c * (c * 0.305306 + 0.682171) + 0.012523;
	c *= tint;
	vec3 light = lit;
	if (from_image) {
		light = texture(light_map, UV2).rgb;
		light *= light;
	}
	vec3 x = graded((c + vec3(0.004)) * light * light_max * exposure);
	ALBEDO = OUTPUT_IS_SRGB ? mix(1.055 * pow(x, vec3(1.0 / 2.4)) - 0.055, 12.92 * x, lessThan(x, vec3(0.0031308))) : x;
}
