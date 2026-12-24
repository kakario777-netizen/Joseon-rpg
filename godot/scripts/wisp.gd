extends Node3D
# 도깨비불 — 사람 모양 그림이 아니라 떠다니는 푸른 불덩이 (점 단위로 일렁이는 불꽃)
var tall := 1.75
var anim := "idle"
var t := randf() * 10.0
var at := 0.0
var q: MeshInstance3D
var glow: MeshInstance3D
var mat: ShaderMaterial
static var _sh: Shader
static var _gsh: Shader

func _ready() -> void:
	if _sh == null:
		_sh = Shader.new()
		_sh.code = """shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
uniform float tm = 0.0;
uniform float life = 1.0;
uniform float hot = 0.0;
float h2(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
float ns(vec2 p) { vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h2(i), h2(i + vec2(1, 0)), f.x), mix(h2(i + vec2(0, 1)), h2(i + vec2(1, 1)), f.x), f.y); }
void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
}
void fragment() {
	vec2 g = vec2(44.0, 60.0);
	vec2 u = (floor(UV * g) + 0.5) / g;            // 캐릭터 그림과 비슷한 점 크기
	vec2 p = vec2(u.x - 0.5, 0.74 - u.y);          // 불씨 중심이 원점
	float up = max(p.y, 0.0);
	p.x += (ns(vec2(u.y * 5.0 + tm * 3.2, 3.0)) - 0.5) * 0.55 * up;   // 꼬리가 바람에 휘청
	float w = 0.25 * (1.0 - smoothstep(0.0, 0.7, up));
	float d = p.y > 0.0 ? abs(p.x) / max(w, 0.001) : length(p * vec2(1.0, 1.25)) / 0.25;
	d += up * 0.75 + (ns(vec2(u.x * 9.0, u.y * 9.0 + tm * 5.0)) - 0.5) * (0.35 + up * 1.4);
	d /= max(life, 0.01);
	if (d > 1.0) discard;
	vec3 c = vec3(0.07, 0.16, 0.42);
	if (d < 0.84) c = vec3(0.12, 0.38, 0.78);
	if (d < 0.62) c = vec3(0.30, 0.72, 0.98);
	if (d < 0.42) c = vec3(0.68, 0.95, 1.0);
	if (d < 0.22) c = vec3(1.0, 1.0, 0.96);
	ALBEDO = mix(c, vec3(1.0, 0.85, 0.75), hot);
}"""
		_gsh = Shader.new()
		_gsh.code = """shader_type spatial;
render_mode unshaded, blend_add, shadows_disabled, depth_draw_never;
uniform float k = 1.0;
void fragment() { float d = length(UV - 0.5) * 2.0; ALBEDO = vec3(0.16, 0.42, 0.85); ALPHA = pow(max(1.0 - d, 0.0), 1.6) * 0.6 * k; }"""
	mat = ShaderMaterial.new(); mat.shader = _sh
	q = MeshInstance3D.new(); var qm := QuadMesh.new(); qm.size = Vector2(1.35, 1.84); q.mesh = qm; q.material_override = mat
	q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(q)
	glow = MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(1.9, 1.5); glow.mesh = pm
	var gm := ShaderMaterial.new(); gm.shader = _gsh; glow.material_override = gm; glow.position.y = 0.04; add_child(glow)

func play_anim(a: String, restart := false) -> void:
	if a == anim and not restart: return
	anim = a; at = 0.0

func _process(dt: float) -> void:
	t += dt; at += dt
	var p := Vector3(0, 0.95 + sin(t * 2.3) * 0.09, 0); var life := 1.0; var hot := 0.0
	match anim:
		"attack":   # 부풀었다가 달려들어 부딪친다
			var k := clampf(at / 0.45, 0.0, 1.0)
			p.x += sin(k * PI) * 0.75; life = 1.0 + 0.3 * sin(k * PI)
			if at > 0.5: anim = "idle"
		"hit":
			hot = 1.0 if at < 0.12 else 0.0; p.x -= 0.15 * sin(clampf(at / 0.25, 0.0, 1.0) * PI)
			if at > 0.3: anim = "idle"
		"death":
			life = 1.0 - clampf(at / 0.9, 0.0, 1.0); p.y -= 0.4 * (1.0 - life)
	q.position = p
	mat.set_shader_parameter("tm", t); mat.set_shader_parameter("life", life); mat.set_shader_parameter("hot", hot)
	glow.material_override.set_shader_parameter("k", life * (0.85 + 0.15 * sin(t * 7.0)))
