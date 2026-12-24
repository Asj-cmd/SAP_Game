shader_type spatial;
// LIGHTING TEST: colour x light worked out in Blender. No live light reaches it.
render_mode unshaded, cull_back;
uniform sampler2D colour_map : source_color, filter_linear_mipmap_anisotropic, repeat_enable, hint_default_white;
uniform sampler2D light_map : filter_linear_mipmap, repeat_disable, hint_default_white;
uniform vec4 tint = vec4(1.0);
uniform vec3 uv_scale = vec3(1.0);
uniform vec3 uv_offset = vec3(0.0);
uniform bool triplanar = false;
uniform bool from_image = true; // else the light is in CUSTOM0
uniform bool scissor = false;
uniform float light_max = 1.0;
uniform float detail = 1.0;     // how much of the texture's pattern shows
uniform vec3 plain = vec3(1.0); // the colour it fades to
uniform float exposure = 1.0;
varying vec3 place;
varying vec3 facing;
varying vec4 lit;
void vertex() {
	place = VERTEX * uv_scale + uv_offset;
	place *= vec3(1.0, -1.0, 1.0);
	facing = pow(abs(NORMAL), vec3(4.0));
	facing /= dot(facing, vec3(1.0));
	lit = CUSTOM0;
	if (!triplanar) UV = UV * uv_scale.xy + uv_offset.xy;
}
// The picture's own curve, then the game's Filmic curve (white 6) undone, so the
// grade does not darken it a second time.
vec3 graded(vec3 x) {
	vec3 y = 0.655 * (1.0 - exp(-x * 1.35)); // the game's grade clips above 0.66
	const float A = 0.88; const float B = 0.6; const float C = 0.1; const float D = 0.002; const float F = 0.06;
	float w = (6.0 * (A * 6.0 + C * B) + D) / (6.0 * (A * 6.0 + B) + F) - 0.0333333;
	vec3 t = y * w + 0.0333333;
	vec3 a = A * (1.0 - t); vec3 b = B * (C - t); vec3 c = D - t * F;
	return (-b + sqrt(max(b * b - 4.0 * a * c, vec3(0.0)))) / (2.0 * a);
}
void fragment() {
	vec4 c;
	if (triplanar) {
		c = texture(colour_map, place.xy) * facing.z + texture(colour_map, place.xz) * facing.y
			+ texture(colour_map, place.zy * vec2(-1.0, 1.0)) * facing.x;
	} else {
		c = texture(colour_map, UV);
	}
	// ... and its unshaded colour images arrive as sRGB too.
	if (OUTPUT_IS_SRGB) c.rgb = pow(c.rgb, vec3(2.2));
	if (scissor && c.a < 0.5) discard;
	vec3 a = mix(plain, c.rgb * tint.rgb * COLOR.rgb, detail);
	vec3 l = from_image ? texture(light_map, UV2).rgb : lit.rgb;
	if (from_image) l *= l;
	vec3 x = graded((a + vec3(0.015)) * l * light_max * exposure);
	// Compatibility's unshaded output is taken as sRGB as it is.
	ALBEDO = OUTPUT_IS_SRGB ? mix(1.055 * pow(x, vec3(1.0 / 2.4)) - 0.055, 12.92 * x, lessThan(x, vec3(0.0031308))) : x;
}
