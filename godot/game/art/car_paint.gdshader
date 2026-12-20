shader_type spatial;
render_mode cull_disabled;

// PT20-6: a model's own texture repainted. A texel greyer than `grey_saturation`
// with a linear luminance between `level_low` and `level_high` is paint: it takes
// `paint` (keeping its own light and shade, `source_level` = the source's plain
// paint) and the paint's gloss. Everything else (lights, chrome, tyres, badges)
// keeps the source's colour with `other_roughness`. One material per colour,
// shared by every copy (ExteriorBuilder.paint_material).

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform bool use_normal = false;
uniform vec4 paint : source_color = vec4(0.5, 0.5, 0.5, 1.0);
uniform float source_level = 0.35;
uniform float grey_saturation = 0.12;
uniform float level_low = 0.15;
uniform float level_high = 0.6;
uniform float paint_roughness = 0.2;
uniform float paint_metallic = 0.35;
uniform float paint_specular = 0.8;
uniform float other_roughness = 0.6;
uniform float other_metallic = 0.1;

void fragment() {
	vec3 c = texture(albedo_tex, UV).rgb;
	float l = dot(c, vec3(0.2126, 0.7152, 0.0722));
	float hi = max(c.r, max(c.g, c.b));
	float lo = min(c.r, min(c.g, c.b));
	float sat = (hi - lo) / max(hi, 0.0001);
	float m = 1.0 - smoothstep(grey_saturation * 0.5, grey_saturation, sat);
	m *= smoothstep(level_low - 0.03, level_low, l) * (1.0 - smoothstep(level_high, level_high + 0.03, l));
	vec3 painted = paint.rgb * clamp(l / source_level, 0.0, 1.6);
	ALBEDO = mix(c, painted, m);
	ROUGHNESS = mix(other_roughness, paint_roughness, m);
	METALLIC = mix(other_metallic, paint_metallic, m);
	SPECULAR = mix(0.5, paint_specular, m);
	if (use_normal) {
		NORMAL_MAP = texture(normal_tex, UV).rgb;
	}
}
