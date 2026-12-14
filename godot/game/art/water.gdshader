// PT15-13: pool water for the Compatibility renderer. Two copies of one
// tiling normal map scroll across each other in world space (no tangents, no
// depth or screen texture), the surface bends its normal by them, and the
// colour goes from a deep blue-green looking down to a paler, sky-lit green at
// a grazing look (a fresnel term), with faint bright ripple crests.
shader_type spatial;
render_mode cull_back;

uniform vec3 deep_colour : source_color = vec3(0.04, 0.27, 0.36);
uniform vec3 shallow_colour : source_color = vec3(0.32, 0.62, 0.66);
uniform vec3 crest_colour : source_color = vec3(0.85, 0.95, 0.95);
uniform sampler2D ripples : hint_normal, filter_linear_mipmap, repeat_enable;
// World units (cm) per ripple-map tile is 1 / ripple_scale.
uniform float ripple_scale = 0.006;
uniform float ripple_speed = 0.035;
uniform float ripple_strength = 0.35;
uniform float roughness_value = 0.06;

varying vec3 world_point;

void vertex() {
	world_point = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 uv = world_point.xz * ripple_scale;
	vec2 drift = vec2(TIME * ripple_speed, TIME * ripple_speed * 0.6);
	vec3 a = texture(ripples, uv + drift).rgb * 2.0 - 1.0;
	vec3 b = texture(ripples, uv * 1.7 + vec2(-drift.y, drift.x) * 1.3).rgb * 2.0 - 1.0;
	vec2 slope = (a.xy + b.xy) * 0.5 * ripple_strength;
	vec3 world_normal = normalize(vec3(slope.x, 1.0, slope.y));
	NORMAL = normalize((VIEW_MATRIX * vec4(world_normal, 0.0)).xyz);
	float facing = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float fresnel = pow(1.0 - facing, 3.0);
	float crest = smoothstep(0.55, 0.9, (a.x + b.y) * 0.5 + 0.5) * 0.25;
	vec3 colour = mix(deep_colour, shallow_colour, clamp(fresnel * 1.4 + 0.15, 0.0, 1.0));
	ALBEDO = mix(colour, crest_colour, crest);
	ROUGHNESS = roughness_value;
	METALLIC = 0.0;
	SPECULAR = 0.6;
}
