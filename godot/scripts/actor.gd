extends Node3D
# 2D 그림(리니지식 스프라이트) 캐릭터: 걷기 들썩임 · 공격 찌르기 · 맞으면 붉게 · 쓰러지면 사라짐
const HEIGHT := {"hero": 1.75, "npc_guide": 1.6, "npc_shop": 1.55, "npc_smith": 1.6, "m_bandit": 1.65, "m_bandit_ar": 1.65,
	"m_bandit_boss": 2.0, "m_dokkaebi": 1.85, "m_skeleton": 1.65, "m_skel_knight": 1.9, "m_wonggwi": 1.65, "m_imugi": 1.7,
	"m_rat": 0.6, "m_dog": 1.0, "m_wolf": 1.15, "m_boar": 1.15, "m_tiger": 1.45, "m_spider": 1.0, "m_spider_k": 1.4, "scarecrow": 1.5}
var spr: Sprite3D
var anim := "idle"
var t := 0.0
var cx := 0.0
var w := 0.0

func setup(name: String, meta: Dictionary) -> void:
	spr = Sprite3D.new()
	spr.texture = load("res://assets/sprites/%s.png" % name)
	spr.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	spr.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	spr.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	spr.shaded = false
	spr.centered = false
	var h: float = HEIGHT.get(name, 1.6)
	spr.pixel_size = h / float(meta.h)
	cx = float(meta.cx); w = float(meta.w)
	spr.offset = Vector2(-cx, 0)   # 몸 가운데가 발 자리
	add_child(spr)

func play_anim(a: String, restart := false) -> void:
	if a == anim and not restart: return
	if a != "death": spr.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	anim = a; t = 0.0

func _process(dt: float) -> void:
	t += dt
	var cam := get_viewport().get_camera_3d()
	if cam:   # 화면 오른쪽으로 향하면 좌우 뒤집기 (원본은 왼쪽을 봄)
		var f := global_transform.basis.x.dot(cam.global_transform.basis.x)
		if abs(f) > 0.05: spr.flip_h = f > 0
		spr.offset.x = -(w - cx) if spr.flip_h else -cx
	var p := Vector3.ZERO
	var col := Color.WHITE
	match anim:
		"walk":
			p.y = abs(sin(t * TAU * 1.2)) * 0.07
		"attack":
			var k: float = sin(clamp(t / 0.35, 0.0, 1.0) * PI)
			p = Vector3(0.32 * k, 0.04 * k, 0)
			if t > 0.5: anim = "idle"
		"hit":
			col = Color(1, 0.45, 0.45) if t < 0.18 else Color.WHITE
			p.x = -0.08 * sin(clamp(t / 0.2, 0.0, 1.0) * PI)
			if t > 0.3: anim = "idle"
		"death":
			var k: float = clamp(t / 1.0, 0.0, 1.0)
			col = Color(0.6, 0.4, 0.4, 1.0 - k)
			p.y = -0.25 * k
			spr.alpha_cut = SpriteBase3D.ALPHA_CUT_DISABLED
		_:
			p.y = sin(t * 2.0) * 0.008
	spr.position = p
	spr.modulate = col
