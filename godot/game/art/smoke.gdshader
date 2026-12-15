shader_type spatial;
// PT15-15: the smoke over the losers' bin fire in the match end sequence (only
// there, D2): a soft grey plume drawn on a tall quad that turns about UP to
// face the camera. Noise scrolled slowly upward inside a column that widens
// and drifts as it rises, fading in over the bin and out at the top. Runs on
// its own clock (TIME).
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;

uniform float seed = 0.0;
uniform float speed = 1.0;
// (The first frames: at 0.5 with a darker grey the plume did not show against
// the brick wall at all.)
uniform float opacity = 0.85;
uniform vec3 low_colour = vec3(0.42, 0.41, 0.4);
uniform vec3 high_colour = vec3(0.78, 0.78, 0.78);

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x),
		mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), u.x), u.y);
}

float fbm(vec2 p) {
	float total = 0.0;
	float amp = 0.5;
	for (int k = 0; k < 4; k++) {
		total += amp * noise(p);
		p *= 2.03;
		amp *= 0.5;
	}
	return total;
}

void vertex() {
	// Turned about UP only, to face the camera (as in fire.gdshader).
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(
		vec4(normalize(cross(vec3(0.0, 1.0, 0.0), INV_VIEW_MATRIX[2].xyz)), 0.0),
		vec4(0.0, 1.0, 0.0, 0.0),
		vec4(normalize(cross(INV_VIEW_MATRIX[0].xyz, vec3(0.0, 1.0, 0.0))), 0.0),
		MODEL_MATRIX[3]);
	MODELVIEW_MATRIX = MODELVIEW_MATRIX * mat4(
		vec4(length(MODEL_MATRIX[0].xyz), 0.0, 0.0, 0.0),
		vec4(0.0, length(MODEL_MATRIX[1].xyz), 0.0, 0.0),
		vec4(0.0, 0.0, length(MODEL_MATRIX[2].xyz), 0.0),
		vec4(0.0, 0.0, 0.0, 1.0));
}

void fragment() {
	float y = 1.0 - UV.y;   // 0 at the quad's foot, 1 at its top
	float x = UV.x - 0.5;
	float t = TIME * speed + seed * 3.1;
	// The column leans and wanders more the higher it gets.
	float drift = (fbm(vec2(y * 1.4 - t * 0.25, seed)) - 0.5) * 0.55 * y;
	float n = fbm(vec2((x + drift) * 3.2 + seed, y * 2.4 - t * 0.6));
	float half_width = 0.1 + 0.32 * y;
	float plume = 1.0 - smoothstep(half_width * 0.35, half_width, abs(x + drift));
	float fade = smoothstep(0.0, 0.18, y) * (1.0 - smoothstep(0.5, 1.0, y));
	float alpha = plume * fade * smoothstep(0.22, 0.6, n) * opacity;
	if (alpha < 0.01) {
		discard;
	}
	ALBEDO = mix(low_colour, high_colour, smoothstep(0.0, 0.8, y));
	ALPHA = alpha;
}
