shader_type spatial;
render_mode unshaded, cull_front, shadows_disabled, depth_draw_never;

void vertex() {
	vec4 clip = PROJECTION_MATRIX * MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	vec3 dir = MODELVIEW_NORMAL_MATRIX * NORMAL;
	vec2 radial = (MODELVIEW_MATRIX * vec4(VERTEX, 0.0)).xy;
	vec2 edge = dir.xy + 0.65 * radial / max(length(radial), 0.0001);
	clip.xy += edge / max(length(edge), 0.001) * 4.5 * clip.w / VIEWPORT_SIZE;
	POSITION = clip;
}

void fragment() {
	ALBEDO = vec3(0.26, 1.0, 0.74);
}
