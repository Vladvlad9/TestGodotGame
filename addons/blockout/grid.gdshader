shader_type spatial;

uniform vec4 base_color : source_color = vec4(0.55,0.6,0.65,1.0);
uniform vec3 dimensions = vec3(1.);
uniform float cell = 1.;
uniform bool show_grid = true;
uniform sampler2D surface_map : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform bool has_texture = false;
uniform vec2 tile_size = vec2(1.0);
uniform float angle = 0.0;
uniform sampler2D normal_tex : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D ao_tex : hint_default_white, repeat_enable;
uniform sampler2D rough_tex : hint_default_white, repeat_enable;
uniform sampler2D spec_tex : hint_default_white, repeat_enable;
uniform sampler2D height_tex : hint_default_black, repeat_enable;
uniform bool gloss = false;
uniform bool use_normal = false;
uniform float height_scale = 0.;
varying vec3 signed_normal;
varying vec3 local_point;
varying vec3 face;

void vertex() {
	local_point = VERTEX + dimensions * 0.5;
	signed_normal = NORMAL;
	face = abs(NORMAL);
}

void fragment() {
	vec2 uv = face.y > 0.5 ? local_point.xz : (face.x > 0.5 ? local_point.zy : local_point.xy);
	vec2 span = face.y > 0.5 ? dimensions.xz : (face.x > 0.5 ? dimensions.zy : dimensions.xy);
	vec2 pixel = max(fwidth(uv), vec2(0.00001));
	vec2 edge = min(uv, span - uv);
	vec2 line_dist = abs(fract(uv / cell + 0.5) - 0.5) * cell;
	vec2 line = (1.0 - smoothstep(vec2(0.0), pixel + cell * 0.008, line_dist)) * (1.0 - smoothstep(vec2(0.10), vec2(0.35), pixel / cell));
	vec2 rim = 1.0 - smoothstep(vec2(0.), pixel + 0.008, edge);
	float ink = max(max(line.x, line.y) * 0.45, max(rim.x, rim.y) * 0.75);
	vec3 surface_color = base_color.rgb;
	ROUGHNESS = 0.95;
	AO = 1.0;
	SPECULAR = 0.5;
	NORMAL_MAP = vec3(0.5,0.5,1.0);
	if (has_texture) {
		vec2 image_uv = uv;
		if (face.y > 0.5) {
			if (signed_normal.y < 0.0) {
				image_uv.y = span.y - uv.y;
			}
		} else {
			image_uv.y = span.y - uv.y;
			if (signed_normal.z < -0.5 || signed_normal.x > 0.5) {
				image_uv.x = span.x - uv.x;
			}
		}
		float c = cos(angle);
		float s = sin(angle);
		mat2 rot = mat2(vec2(c,s),vec2(-s,c));
		vec2 st = (rot * image_uv) / tile_size;
		if (height_scale > 0.0) {
			vec2 slope = vec2(dot(VIEW,TANGENT), -dot(VIEW,BINORMAL));
			st += (rot * slope) * (texture(height_tex,st).r - 0.5) * height_scale / tile_size;
		}
		surface_color = texture(surface_map, st).rgb;
		AO = texture(ao_tex, st).r;
		float r = texture(rough_tex, st).r;
		ROUGHNESS = gloss ? 1.0 - r : r;
		SPECULAR = texture(spec_tex, st).r * 0.5;
		if (use_normal) {
			vec2 xy = texture(normal_tex, st).rg * 2.0 - 1.0;
			NORMAL_MAP = vec3(rot * xy * 0.5 + 0.5, 1.0);
		}
	}
	ALBEDO = surface_color * (show_grid ? 1.0 - ink : 1.0);
}
