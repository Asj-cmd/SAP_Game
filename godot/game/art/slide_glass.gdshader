shader_type spatial;
// PT21-4 REDO (PT21-3's sliding glass doors): the pane of a panel parked over a
// wall. A dark, cool, mostly clear tint, so the wall reads through it, plus a
// faint diagonal sheen (two bands, a wide and a thin, every `period` cm along
// the wall and up) so it reads as glass and not as nothing. World-space, so it
// needs no UVs and the bands run on across stacked panels.
// Colours are plain numbers (no source_color hint: the dev GPU lights hinted
// colours as their raw sRGB numbers).
render_mode blend_mix, cull_back, specular_schlick_ggx;

uniform vec3 tint = vec3(0.07, 0.10, 0.13);
uniform float clear_alpha = 0.2;
uniform vec3 sheen = vec3(0.55, 0.6, 0.62);
uniform float sheen_alpha = 0.16;
uniform float period = 170.0;

varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float band(float t, float from, float to) {
	float soft = (to - from) * 0.35;
	return smoothstep(from, from + soft, t) * (1.0 - smoothstep(to - soft, to, t));
}

void fragment() {
	// Along the wall (x or z: the other is constant on a pane) plus up.
	float t = fract((world_pos.x + world_pos.z + world_pos.y * 0.8) / period);
	float s = max(band(t, 0.10, 0.20), band(t, 0.25, 0.28) * 0.7);
	ALBEDO = mix(tint, sheen, s);
	ALPHA = clear_alpha + s * sheen_alpha;
	ROUGHNESS = 0.15;
	SPECULAR = 0.5;
}
