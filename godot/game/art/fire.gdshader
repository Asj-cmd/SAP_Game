shader_type spatial;
// PT15-15: the losers' bin fire in the match end sequence (only there, D2): a
// flame drawn on a quad that turns about UP to face the camera. Scrolling value
// noise in a teardrop that narrows upward, licks breaking off near the top,
// pale yellow at the hot core through orange to dark red at the edges. Runs on
// its own clock (TIME); no light, no particles. `seed` sets one flame apart from
// the next.
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;

uniform float seed = 0.0;
uniform float speed = 1.0;
uniform float strength = 1.15;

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
	// Turned about UP only, to face the camera (as BaseMaterial3D's
	// BILLBOARD_FIXED_Y), keeping the node's scale.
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
	float t = TIME * speed + seed * 5.3;
	// Licks rising: noise scrolled upward, finer noise faster on top of it.
	float n = fbm(vec2(x * 4.0 + seed * 7.1, y * 3.0 - t * 2.6));
	float m = fbm(vec2(x * 9.0 - seed * 3.3, y * 6.0 - t * 4.1));
	// The flame sways more the higher it goes.
	float sway = (n - 0.5) * 0.38 * y;
	// Its half width: full at the foot, narrowing to nothing at the top.
	float half_width = 0.44 * pow(max(1.0 - y, 0.0), 0.7) * (0.7 + 0.55 * m);
	float body = smoothstep(0.0, 0.07, half_width - abs(x + sway));
	// Hottest low and in the middle; the licks thin out toward the top.
	float heat = body * clamp(1.2 - y * 1.15 + (n - 0.5) * 1.0, 0.0, 1.0);
	// The foot sits inside the bin: fade it in.
	heat *= smoothstep(0.0, 0.1, y);
	if (heat < 0.05) {
		discard;
	}
	vec3 deep = vec3(0.72, 0.1, 0.02);
	vec3 mid = vec3(1.0, 0.42, 0.05);
	vec3 core = vec3(1.0, 0.86, 0.5);
	vec3 colour = mix(deep, mid, smoothstep(0.08, 0.45, heat));
	colour = mix(colour, core, smoothstep(0.55, 0.9, heat));
	ALBEDO = colour * strength;
	ALPHA = clamp(heat * 1.7, 0.0, 1.0);
}
