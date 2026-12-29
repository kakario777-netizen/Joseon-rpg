// 탐라도 지형: 칸 종류 지도를 읽어 실사 텍스처를 자연스럽게 섞음
shader_type spatial;
render_mode diffuse_burley;

uniform sampler2D tilemap : filter_nearest;               // R = 칸 종류
uniform sampler2D noise_tex : repeat_enable, filter_linear;
uniform sampler2DArray ground : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform vec2 map_size = vec2(256.0, 256.0);

varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

int ttype(vec2 p) {
	ivec2 c = clamp(ivec2(floor(p)), ivec2(0), ivec2(map_size) - 1);
	return int(texelFetch(tilemap, c, 0).r * 255.0 + 0.5);
}

vec3 tex(int t, vec2 p) {
	if (t >= 18) {   // 동안경굴 2층: 18 얕은 물 · 19 신당 돌바닥 · 20 젖은 바위 · 21 붉은 돌바닥
		int l2 = t == 19 ? 18 : (t == 21 ? 19 : 17);
		vec3 c2 = texture(ground, vec3(p * (l2 == 17 ? 0.25 : 0.3), float(l2))).rgb;
		if (t == 18) {   // 바닥이 비치는 발목 깊이 물 + 느린 물비늘
			vec2 q = p * 0.16 + vec2(TIME * 0.012, -TIME * 0.009);
			float r1 = texture(noise_tex, q).r - 0.5; float r2 = texture(noise_tex, q * 1.7 + vec2(-TIME * 0.02, 0.3)).g - 0.5;
			float g = 1.0 - smoothstep(0.0, 0.035, abs(r1 + r2 * 0.7));
			c2 = texture(ground, vec3((p + vec2(r1, r2) * 0.5) * 0.25, 17.0)).rgb * vec3(0.36, 0.60, 0.66) + vec3(0.006, 0.024, 0.032) + vec3(0.05, 0.15, 0.17) * g;
		}
		return c2;
	}
	float sc = t == 4 ? 0.4 : (t == 0 ? 0.12 : 0.25);   // 돌바닥은 촘촘히, 물은 크게
	int layer = t == 11 ? 10 : (t >= 12 ? t - 1 : t);   // 11 = 동굴 빈 곳(어둡게), 12~16 = 보리·유채·흰모래·검은모래·현무암
	vec3 c = texture(ground, vec3(p * sc, float(layer))).rgb;
	if (t == 11) c *= 0.12;
	if (t == 14) {   // 흰 모래: 밋밋하지 않게 물결 자국과 얼룩
		float n = texture(noise_tex, p * 0.05).r; float w = sin((p.x + p.y * 0.35) * 3.2 + n * 14.0);
		c *= 0.7 + 0.11 * smoothstep(-0.2, 1.0, w) + (n - 0.5) * 0.35;
	}
	return c;
}

void fragment() {
	vec2 p = wpos.xz;
	vec2 n1 = texture(noise_tex, p * 0.045).rg - 0.5;
	vec2 n2 = texture(noise_tex, p * 0.11 + vec2(0.37, 0.71)).rg - 0.5;
	int a = ttype(p + n1 * 1.6);
	int b = ttype(p + n2 * 1.1 + n1 * 0.6);
	vec3 c = tex(a, p);
	if (b != a) c = mix(c, tex(b, p), 0.5);
	float lit = 1.0 + (texture(noise_tex, p * 0.018).b - 0.5) * 0.3;
	// 물가 젖은 흙
	vec2 pw = p + n1 * 1.6;   // 칸 모양 톱니가 안 보이게 땅과 같은 굽이로 번지게
	if (a != 0 && (ttype(pw + vec2(0.6, 0.0)) == 0 || ttype(pw + vec2(0.0, 0.6)) == 0 || ttype(pw - vec2(0.6, 0.0)) == 0 || ttype(pw - vec2(0.0, 0.6)) == 0)) lit *= 0.82;
	if (a != 18 && a >= 18 && (ttype(pw + vec2(0.35, 0.0)) == 18 || ttype(pw + vec2(0.0, 0.35)) == 18 || ttype(pw - vec2(0.35, 0.0)) == 18 || ttype(pw - vec2(0.0, 0.35)) == 18)) lit *= 0.62;
	if (a == 0) {
		float w = sin(TIME * 1.3 + p.x * 0.9 + p.y * 1.3) * 0.5 + 0.5;
		c *= 0.85 + 0.2 * w;
		ROUGHNESS = 0.12;
		SPECULAR = 0.7;
	} else {
		ROUGHNESS = 0.95;
		SPECULAR = 0.2;
	}
	ALBEDO = c * lit * vec3(0.92, 0.94, 0.9);
}
