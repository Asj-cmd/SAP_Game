shader_type spatial;
render_mode cull_disabled;
// PT22-5: the leafy crest that breaks a hedge's outline (ExteriorBuilder
// `_place_fringe`, `_crest_card`). Each card is a strip of the hedge's own leaf
// texture, sunk into the hedge at its base: COLOR.g runs across it (0..1) and
// COLOR.a up it (0 at the base), so the visible part is a low mound whose top
// edge is cut ragged along the leaves (where the texture is dark, between
// leaves, it cuts deeper; a bright leaf pokes a little over the line). COLOR.r
// is the card's shade. A card on a garden hedge carries the fence's outward
// direction in UV2 and is dropped for a camera a short way outside it, like the
// hedge it sits on (fence_cutaway.gdshader); a street hedge's cards carry zero
// and always draw.

uniform vec4 albedo : source_color = vec4(1.0);
uniform sampler2D albedo_texture : source_color, filter_linear_mipmap, repeat_enable;
uniform float cut_reach = 600.0;

varying vec3 world_position;

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 outward = vec3(UV2.x, 0.0, UV2.y);
	float beyond = dot(CAMERA_POSITION_WORLD - world_position, outward);
	if (beyond > 0.0 && beyond < cut_reach) {
		discard;
	}
	vec4 leaf = texture(albedo_texture, UV);
	float across = clamp(COLOR.g, 0.0, 1.0);
	// A broad, flat-topped mound (a sharper one read as a row of teeth).
	float mound = pow(sin(3.14159 * across), 0.3);
	float edge = mound * 0.9 - COLOR.a;
	float lum = dot(leaf.rgb, vec3(0.3, 0.59, 0.11));
	ALBEDO = albedo.rgb * leaf.rgb * COLOR.r;
	ALPHA = clamp(0.5 + edge * 4.0 + (lum - 0.26) * 2.2, 0.0, 1.0);
	ALPHA_SCISSOR_THRESHOLD = 0.5;
	ROUGHNESS = 1.0;
}
