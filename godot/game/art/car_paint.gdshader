shader_type spatial;
render_mode cull_disabled;

// PT20-6: a model's own texture repainted. A texel greyer than `grey_saturation`
// with a luma between `level_low` and `level_high` is paint: it takes `paint`
// (keeping `detail` of its own light and shade, `source_level` = the source's
// plain paint) and the paint's gloss. Everything else (lights, chrome, tyres,
// badges) keeps the source's colour with `other_roughness`. One material per
// colour, shared by every copy (ExteriorBuilder.paint_material).
//
// The texture and the paint are read RAW (sRGB numbers, no source_color hint)
// and turned linear here, so the thresholds and `source_level` are sRGB luma.
// On the GT 730M's Compatibility path a hinted texture or colour arrived still
// in sRGB numbers and was lit as if linear (the body's grey read 0.64, not
// 0.37): the car drew flat white and a paint washed out (seen, PT20-6). By hand
// it is the same on every GPU.

uniform sampler2D albedo_raw : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform bool use_normal = false;
uniform vec4 paint = vec4(0.5, 0.5, 0.5, 1.0);
uniform float source_level = 0.64;
uniform float detail = 1.0;
uniform float grey_saturation = 0.12;
uniform float level_low = 0.45;
uniform float level_high = 0.72;
uniform float paint_roughness = 0.2;
uniform float paint_metallic = 0.35;
uniform float paint_specular = 0.8;
uniform float other_roughness = 0.6;
uniform float other_metallic = 0.1;

vec3 to_linear(vec3 c) {
	return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), c));
}

void fragment() {
	vec3 c = texture(albedo_raw, UV).rgb;
	float l = dot(c, vec3(0.2126, 0.7152, 0.0722));
	float hi = max(c.r, max(c.g, c.b));
	float lo = min(c.r, min(c.g, c.b));
	float sat = (hi - lo) / max(hi, 0.0001);
	float m = 1.0 - smoothstep(grey_saturation * 0.5, grey_saturation, sat);
	m *= smoothstep(level_low - 0.03, level_low, l) * (1.0 - smoothstep(level_high, level_high + 0.03, l));
	float shade = mix(1.0, clamp(l / source_level, 0.0, 1.6), detail);
	vec3 painted = to_linear(paint.rgb) * shade;
	ALBEDO = mix(to_linear(c), painted, m);
	ROUGHNESS = mix(other_roughness, paint_roughness, m);
	METALLIC = mix(other_metallic, paint_metallic, m);
	SPECULAR = mix(0.5, paint_specular, m);
	if (use_normal) {
		NORMAL_MAP = texture(normal_tex, UV).rgb;
	}
}
