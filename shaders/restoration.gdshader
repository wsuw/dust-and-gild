shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

uniform sampler3D mask_tex : filter_linear, repeat_disable;
uniform sampler2D wood_albedo_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D wood_roughness_tex : filter_linear_mipmap, repeat_enable;

uniform mat4 part_to_piece = mat4(1.0);
uniform vec3 aabb_min = vec3(-0.5, 0.0, -0.5);
uniform vec3 aabb_size = vec3(1.0, 1.0, 1.0);

uniform vec3 grime_tint : source_color = vec3(0.24, 0.22, 0.18);
uniform vec3 old_paint_tint : source_color = vec3(0.32, 0.36, 0.31);
uniform vec3 wood_tint : source_color = vec3(0.95, 0.88, 0.78);
uniform vec3 paint_color : source_color = vec3(0.36, 0.21, 0.12);
uniform float paint_roughness : hint_range(0.05, 1.0) = 0.20;
uniform float paint_metallic : hint_range(0.0, 1.0) = 0.04;
uniform float triplanar_scale = 2.4;

uniform float flash_intensity : hint_range(0.0, 2.0) = 0.0;
uniform float highlight_pulse : hint_range(0.0, 1.0) = 0.0;
uniform vec3 highlight_color : source_color = vec3(1.0, 0.76, 0.28);
uniform float before_preview : hint_range(0.0, 1.0) = 0.0;

varying vec3 v_piece_pos;
varying vec3 v_piece_nrm;

float hash31(vec3 p) {
	p = fract(p * 0.1031);
	p += dot(p, p.yzx + 33.33);
	return fract((p.x + p.y) * p.z);
}

float noise3d(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float n000 = hash31(i + vec3(0.0, 0.0, 0.0));
	float n100 = hash31(i + vec3(1.0, 0.0, 0.0));
	float n010 = hash31(i + vec3(0.0, 1.0, 0.0));
	float n110 = hash31(i + vec3(1.0, 1.0, 0.0));
	float n001 = hash31(i + vec3(0.0, 0.0, 1.0));
	float n101 = hash31(i + vec3(1.0, 0.0, 1.0));
	float n011 = hash31(i + vec3(0.0, 1.0, 1.0));
	float n111 = hash31(i + vec3(1.0, 1.0, 1.0));
	return mix(
		mix(mix(n000, n100, f.x), mix(n010, n110, f.x), f.y),
		mix(mix(n001, n101, f.x), mix(n011, n111, f.x), f.y),
		f.z
	);
}

vec4 triplanar_sample(sampler2D tex, vec3 pos, vec3 nrm, float scale) {
	vec3 w = abs(nrm);
	w = pow(w, vec3(4.0));
	w /= max(w.x + w.y + w.z, 0.0001);
	vec4 tx = texture(tex, pos.yz * scale);
	vec4 ty = texture(tex, pos.xz * scale);
	vec4 tz = texture(tex, pos.xy * scale);
	return tx * w.x + ty * w.y + tz * w.z;
}

void vertex() {
	v_piece_pos = (part_to_piece * vec4(VERTEX, 1.0)).xyz;
	v_piece_nrm = normalize((part_to_piece * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 uvw = clamp((v_piece_pos - aabb_min) / max(aabb_size, vec3(0.001)), vec3(0.001), vec3(0.999));
	vec2 mask = texture(mask_tex, uvw).rg;
	float sanded = smoothstep(0.15, 0.85, mask.r) * (1.0 - before_preview);
	float painted = smoothstep(0.15, 0.85, mask.g) * sanded;

	// Natural wood via triplanar projection (zero UV stretching on CAD GLBs)
	vec3 wood_col = triplanar_sample(wood_albedo_tex, v_piece_pos, v_piece_nrm, triplanar_scale).rgb * wood_tint;
	float wood_r = triplanar_sample(wood_roughness_tex, v_piece_pos, v_piece_nrm, triplanar_scale).r;

	// Procedural weathered grime + flaking old vintage paint
	float n1 = noise3d(v_piece_pos * 12.0);
	float n2 = noise3d(v_piece_pos * 34.0);
	float flake = smoothstep(0.42, 0.62, n1 * 0.72 + n2 * 0.28);
	float dust_top = smoothstep(0.2, 0.9, v_piece_nrm.y) * 0.35;
	vec3 dirty_col = mix(grime_tint * (0.75 + 0.35 * n2), old_paint_tint, flake * 0.75);
	dirty_col = mix(dirty_col, vec3(0.44, 0.42, 0.37), dust_top);
	dirty_col = mix(wood_col * 0.42, dirty_col, 0.86);

	// Stage 1 -> Stage 2: Dirty old layer sanded into warm natural wood
	vec3 col_stage = mix(dirty_col, wood_col, sanded);
	float rough_stage = mix(0.94, clamp(wood_r * 0.85 + 0.22, 0.42, 0.78), sanded);

	// Stage 2 -> Stage 3: Bare wood sprayed with satin oil / high-gloss lacquer / gilded finish
	vec3 finish_col = mix(paint_color, paint_color * (0.68 + wood_col * 0.52), 1.0 - paint_metallic * 0.75);
	vec3 final_col = mix(col_stage, finish_col, painted);
	float final_rough = mix(rough_stage, paint_roughness, painted);
	float final_metal = mix(0.0, paint_metallic, painted);

	ALBEDO = final_col;
	ROUGHNESS = final_rough;
	METALLIC = final_metal;
	CLEARCOAT = painted * 0.82;
	CLEARCOAT_ROUGHNESS = 0.08;

	// Emissive polish flash on auto-complete + interactive tool highlight pulse
	vec3 glow = vec3(0.0);
	if (flash_intensity > 0.001) {
		glow += vec3(1.0, 0.84, 0.42) * flash_intensity * 0.65;
	}
	if (highlight_pulse > 0.001) {
		float fresnel = pow(1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), 2.2);
		glow += highlight_color * highlight_pulse * (0.18 + fresnel * 0.55);
	}
	EMISSION = glow;
}
