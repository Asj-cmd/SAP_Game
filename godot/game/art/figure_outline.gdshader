// PT6-12: the thin dark line round a figure (REVIEW). An inverted hull: the
// body drawn again, back faces only, pushed out along its normals, so only a
// rim shows past the silhouette. Set as the figure material's `next_pass` by
// ArtTheme.figure_material; figures only, never the house, props or cash.
// Width in world units (1 unit = 1 cm), grown with view distance so the line
// stays visible far away without swallowing a figure close up.
shader_type spatial;
render_mode unshaded, cull_front, skip_vertex_transform, shadows_disabled, specular_disabled;

uniform vec4 outline_colour : source_color = vec4(0.15, 0.12, 0.1, 1.0);
uniform float width_near = 0.7;
uniform float width_far = 6.0;
uniform float dist_near = 300.0;
uniform float dist_far = 4000.0;

void vertex() {
	vec3 at = (MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 n = normalize(MODELVIEW_NORMAL_MATRIX * NORMAL);
	float t = clamp((-at.z - dist_near) / (dist_far - dist_near), 0.0, 1.0);
	VERTEX = at + n * mix(width_near, width_far, t);
	NORMAL = n;
}

void fragment() {
	ALBEDO = outline_colour.rgb;
}
