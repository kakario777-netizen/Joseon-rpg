extends Node3D
# 2D 그림(리니지식) 캐릭터 — 8방향 그림 한 장(남·남서·서·북서·북·북동·동·남동 순)
# 걷기 들썩임 · 공격 찌르기 · 맞으면 붉게 · 쓰러지면 흐려짐
const PX := 1.75 / 79.0                 # 그림 1픽셀 = 땅 몇 칸 (주인공 키 1.75칸 기준, 모두 같은 비율)
const SCALE := {"m_bandit_boss": 1.2, "m_skel_knight": 1.1}
var spr: Sprite3D
var anim := "idle"
var t := 0.0
var cxs: Array = []
var foot := 0.0
var tall := 1.75            # 화면에 보이는 키(칸) — 이름을 머리 위에 띄울 때
var cw := 0.0
var dir_i := 0
var ch := 0.0
var anims := {}            # 동작 프레임 그림이 있으면: 이름 → [시작 줄, 장수]
var row := 0
var atk_t: Array = []      # 공격 장마다 보여 줄 시간(초)
var hit_f: Array = []      # 방향마다 때리는 장면 번호 (몬스터)
var hit_at := 0.3         # 공격 시작부터 때리는 장면까지
var atk_speed := 1.0       # 가속탕이면 빨라진다
var tint := Color.WHITE     # 색만 바꿔 쓰는 몬스터
var push := Vector3.ZERO   # 때리거나 맞을 때 몸이 밀리는 거리 (저절로 돌아옴)
var veil := 1.0             # 큰 몬스터가 주인공 앞을 가리면 비침
var veil_to := 1.0
var shadow: MeshInstance3D
var cast: Sprite3D
const CAST_B := Basis(Vector3(0.7071, 0, -0.7071), Vector3(-0.24, 0, 0.07), Vector3(0, 1, 0))   # 리니지처럼 짧게, 발밑에서 왼쪽으로 살짝
const FPS := {"idle": 3.0, "walk": 11.0, "attack": 12.0, "death": 6.0, "hit": 12.0}
const WORLD := 0.5         # 0 A.D. 단위 → 게임 칸

func setup(name: String, meta: Dictionary) -> void:
	spr = Sprite3D.new()
	spr.texture = load("res://assets/sprites/%s.png" % name)
	spr.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	spr.alpha_cut = SpriteBase3D.ALPHA_CUT_DISABLED
	spr.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR
	spr.shaded = false
	spr.centered = false
	spr.region_enabled = true
	cw = float(meta.w)
	ch = float(meta.h)
	cxs = meta.cx
	foot = float(meta.get("foot", meta.h))
	anims = meta.get("anims", {}); atk_t = meta.get("atk_t", []); hit_f = meta.get("hit_f", []); hit_at = 0.36
	if meta.has("target"):   # 실제 키(칸)에 맞춤
		spr.pixel_size = float(meta.target) / float(meta.solid_h)
	elif meta.has("unit_px"):
		spr.pixel_size = WORLD / float(meta.unit_px) * SCALE.get(name, 1.0)
	else:
		spr.pixel_size = PX * SCALE.get(name, 1.0)
	spr.modulate = tint; add_child(spr)
	tall = float(meta.target) if meta.has("target") else foot * spr.pixel_size
	var tgt := float(meta.get("target", 2.0))   # 발밑 그림자 (땅에 서 있는 느낌)
	var sh := MeshInstance3D.new(); var pm := PlaneMesh.new()
	pm.size = Vector2(clamp(tgt * 0.38, 0.4, 2.0), clamp(tgt * 0.2, 0.22, 1.1)); pm.material = _shadow_mat()
	sh.mesh = pm; sh.rotation.y = PI / 4; sh.position = Vector3(0, 0.035, 0)
	sh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(sh); shadow = sh
	# 비친 그림자: 같은 그림을 땅에 눕혀 오른쪽 뒤로 늘임 (해는 왼쪽 앞) — 리니지처럼 몸 모양 그대로
	cast = Sprite3D.new(); cast.texture = spr.texture; cast.centered = false; cast.region_enabled = true
	cast.pixel_size = spr.pixel_size; cast.shaded = false; cast.double_sided = true
	cast.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD; cast.modulate = Color(0, 0, 0, 1)
	cast.material_override = _cast_mat(spr.texture)
	add_child(cast)
	if name.contains("scarecrow"): cast.queue_free(); cast = null   # 벌린 팔이 가는 점선처럼 깔려서 발밑 그늘만
	_set_dir(0)

func _set_dir(i: int) -> void:
	dir_i = i
	_region()

func _region() -> void:
	var h := ch if anims.size() else float(spr.texture.get_height())
	spr.region_rect = Rect2(dir_i * cw, row * h, cw, h)
	spr.offset = Vector2(-float(cxs[dir_i]), -(h - 1.0 - foot) if anims.size() else 0.0)
	if cast: cast.region_rect = spr.region_rect; cast.offset = spr.offset

func play_anim(a: String, restart := false) -> void:
	if a == anim and not restart: return
	anim = a; t = 0.0

func _process(dt: float) -> void:
	if shadow: shadow.global_rotation = Vector3(0, PI / 4, 0)
	if cast: cast.global_transform = Transform3D(CAST_B, global_position + Vector3(0, 0.03, 0)); cast.visible = spr.visible and spr.modulate.a > 0.4
	t += dt
	var cam := get_viewport().get_camera_3d()
	if cam:   # 바라보는 방향 → 화면 방향 → 8방향 그림 고르기
		var f := global_transform.basis.x
		var sx := f.dot(cam.global_transform.basis.x)
		var sy := -f.dot(Vector3(cam.global_transform.basis.y.x, 0, cam.global_transform.basis.y.z).normalized())
		var th := atan2(sy, sx)                       # 0 = 동, PI/2 = 남(화면 아래)
		var i := posmod(int(round((th - PI / 2) / (PI / 4))), 8)
		if i != dir_i: _set_dir(i)
	if anims.size():
		_frames()
		return
	var p := Vector3.ZERO
	var col := Color.WHITE
	match anim:
		"walk":
			p.y = abs(sin(t * TAU * 1.2)) * 0.06
		"attack":
			var k: float = sin(clamp(t / 0.35, 0.0, 1.0) * PI)
			p = Vector3(0.3 * k, 0.04 * k, 0)
			if t > 0.5: anim = "idle"
		"hit":
			col = Color(1, 0.45, 0.45) if t < 0.18 else Color.WHITE
			p.x = -0.08 * sin(clamp(t / 0.2, 0.0, 1.0) * PI)
			if t > 0.3: anim = "idle"
		"death":
			var k: float = clamp(t / 1.0, 0.0, 1.0)
			col = Color(0.6, 0.4, 0.4, 1.0 - k)
			p.y = -0.2 * k
		_:
			p.y = sin(t * 2.0) * 0.006
	spr.position = p
	spr.modulate = col

var _beat := -1
func _mob_beat(n: int) -> void:   # 몬스터 공격 박자: 때리는 장면이 언제나 hit_at초에 나오고, 그 장면에서 잠깐 버틴다
	var h := clampi(int(hit_f[dir_i]), 1, n - 1)
	if h == _beat: return
	_beat = h; atk_t = []; var rest := n - 1 - h
	for i in n: atk_t.append(hit_at / h if i < h else ((0.2 if rest > 0 else 0.4) if i == h else 0.2 / rest))

func _frames() -> void:
	# 프레임 그림으로 움직이기 (맞기는 서기 그림 + 붉은 번쩍임)
	var a := anim if anims.has(anim) else "idle"
	var r: Array = anims[a]
	var n := int(r[1])
	var f := int(t * FPS.get(anim, 8.0))
	var done: float = n / FPS.attack + 0.1
	if a == "attack" and hit_f.size() == 8: _mob_beat(n)
	if a == "attack" and atk_t.size() == n:   # 장마다 다른 박자: 들고 → 멈칫 → 한순간에 내려침 → 버팀
		var u := t * atk_speed; f = 0; done = 0.0
		for i in n:
			if u >= done: f = i
			done += float(atk_t[i])
		done /= atk_speed
	if a == "attack" or a == "death": f = min(f, n - 1)
	else: f = f % n
	if a == "attack" and t > done: anim = "idle"; t = 0.0
	if anim == "hit" and t > 0.3: anim = "idle"
	var nr := int(r[0]) + f
	if nr != row: row = nr; _region()
	spr.modulate = tint * Color(1, 0.45, 0.45) if anim == "hit" and t < 0.18 else tint
	veil = move_toward(veil, veil_to, get_process_delta_time() * 3.0); spr.modulate.a *= veil
	push = push.lerp(Vector3.ZERO, clampf(get_process_delta_time() * 14.0, 0.0, 1.0))
	spr.position = global_transform.basis.inverse() * push

static var _sm: ShaderMaterial = null
static func _shadow_mat() -> ShaderMaterial:
	if _sm: return _sm
	var sh := Shader.new()
	sh.code = """shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
uniform float strength = 0.72;
const float BAYER[16] = float[](0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0, 3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0);
void fragment() {
	float d = length(UV - vec2(0.5)) * 2.0;
	float a = (1.0 - smoothstep(0.25, 1.0, d)) * strength;
	ivec2 p = ivec2(FRAGCOORD.xy) % 4;
	if (a <= (BAYER[p.y * 4 + p.x] + 0.5) / 16.0) discard;   // 촘촘한 점으로 반투명 효과(투명 섞기 없이)
	ALBEDO = vec3(0.07, 0.06, 0.05);
}"""
	_sm = ShaderMaterial.new(); _sm.shader = sh
	return _sm

static var _cast_sh: Shader = null
static func _cast_mat(tex: Texture2D) -> ShaderMaterial:
	if _cast_sh == null:
		_cast_sh = Shader.new()
		_cast_sh.code = """shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
uniform sampler2D tex : filter_linear;
uniform float strength = 0.5;
const float BAYER[16] = float[](0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0, 3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0);
void fragment() {
	if (texture(tex, UV).a < 0.5) discard;
	ivec2 p = ivec2(FRAGCOORD.xy) % 4;
	if (strength <= (BAYER[p.y * 4 + p.x] + 0.5) / 16.0) discard;
	ALBEDO = vec3(0.06, 0.05, 0.04);
}"""
	var m := ShaderMaterial.new(); m.shader = _cast_sh; m.set_shader_parameter("tex", tex)
	return m
