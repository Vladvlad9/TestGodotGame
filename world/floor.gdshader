shader_type spatial;

void fragment() {
	vec2 p = UV * 10.0;
	vec2 dist = abs(fract(p + 0.5) - 0.5);
	float line = 1.0 - smoothstep(0.006, 0.016, min(dist.x, dist.y));
	float tile = mod(floor(p.x) + floor(p.y), 2.0);
	vec3 base = mix(vec3(0.24, 0.34, 0.42), vec3(0.30, 0.41, 0.49), tile);
	vec2 edge = min(p, 10.0 - p);
	float border = 1.0 - smoothstep(0.09, 0.10, min(edge.x, edge.y));
	ALBEDO = mix(base * (1.0 - line * 0.55), vec3(1.0, 0.46, 0.09), border);
}
