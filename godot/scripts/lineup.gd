extends Control
# 캐릭터 어셋 모음 사진 (확인용): -- --lineup 출력폴더
const LIST := [["hero", "주인공(무관)"], ["npc_guide", "길잡이 복실"], ["npc_shop", "주막 상인"], ["npc_smith", "대장장이"],
	["m_bandit", "산적"], ["m_bandit_ar", "산적 몽둥이"], ["m_bandit_boss", "산적 두목"], ["m_dokkaebi", "도깨비"],
	["m_skeleton", "해골"], ["m_skel_knight", "해골 무사"], ["m_wonggwi", "원귀"], ["m_imugi", "이무기"],
	["m_rat", "쥐"], ["m_dog", "들개"], ["m_wolf", "늑대"], ["m_boar", "멧돼지"],
	["m_tiger", "창귀(호랑이)"], ["m_spider", "거미"], ["m_spider_k", "거미 여왕"], ["scarecrow", "허수아비"]]
const CELL := Vector2i(300, 380)
var out := "/tmp"

func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	out = a[a.find("--lineup") + 1]
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var bg := ColorRect.new(); bg.color = Color(0.16, 0.15, 0.14); bg.set_anchors_preset(Control.PRESET_FULL_RECT); add_child(bg)
	var vp := SubViewport.new()
	vp.size = CELL; vp.own_world_3d = true; vp.msaa_3d = Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(vp)
	var env := WorldEnvironment.new(); env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR; env.environment.background_color = Color(0.32, 0.36, 0.3)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.environment.ambient_light_color = Color(0.66, 0.72, 0.82)
	env.environment.ambient_light_energy = 0.6; env.environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	vp.add_child(env)
	var sun := DirectionalLight3D.new(); sun.light_energy = 1.5; vp.add_child(sun)
	sun.basis = Basis.looking_at(Vector3(1.0, -1.6, 0.25).normalized(), Vector3.UP)
	var rim := DirectionalLight3D.new(); rim.light_energy = 0.45; vp.add_child(rim)
	rim.basis = Basis.looking_at(Vector3(-0.8, -0.6, -1.0).normalized(), Vector3.UP)
	var cam := Camera3D.new(); cam.projection = Camera3D.PROJECTION_ORTHOGONAL; vp.add_child(cam)
	for view in [["game", Vector3(1, 0.8165, 1)], ["front", Vector3(1, 0.12, 0.35)]]:
		var shots := []
		for it in LIST:
			var p := "res://assets/models/%s.glb" % it[0]
			if not ResourceLoader.exists(p): shots.append(null); continue
			var n: Node3D = load(p).instantiate()
			vp.add_child(n)
			n.rotation.y = -PI / 4 if view[0] == "game" else -0.33
			var ap: AnimationPlayer = n.find_child("AnimationPlayer", true, false)
			if ap and ap.has_animation("idle"): ap.play("idle")
			await get_tree().process_frame
			var bb := _aabb(n)
			var c := bb.get_center()
			cam.size = max(bb.size.y * 1.25, max(bb.size.x, bb.size.z) * 1.0, 1.0)
			cam.position = c + view[1].normalized() * 30.0
			cam.look_at(c, Vector3.UP)
			for i in 3: await get_tree().process_frame
			shots.append([ImageTexture.create_from_image(vp.get_texture().get_image()), bb.size.y])
			n.queue_free()
		var grid := GridContainer.new(); grid.columns = 5; grid.position = Vector2(10, 10)
		grid.add_theme_constant_override("h_separation", 6); grid.add_theme_constant_override("v_separation", 6)
		add_child(grid)
		for i in LIST.size():
			var v := VBoxContainer.new(); grid.add_child(v)
			var tr := TextureRect.new(); tr.custom_minimum_size = CELL
			if shots[i]: tr.texture = shots[i][0]
			v.add_child(tr)
			var l := Label.new()
			l.text = "%s  %s  (키 %.2f)" % [LIST[i][1], LIST[i][0], shots[i][1] if shots[i] else 0.0]
			l.add_theme_font_size_override("font_size", 19)
			v.add_child(l)
		for i in 3: await get_tree().process_frame
		get_viewport().get_texture().get_image().save_png("%s/assets_%s.png" % [out, view[0]])
		print("shot: lineup ", view[0])
		grid.queue_free()
	get_tree().quit()

func _aabb(n: Node) -> AABB:
	var r := AABB(); var first := true
	for m in n.find_children("*", "MeshInstance3D", true, false):
		var b: AABB = (m as MeshInstance3D).global_transform * (m as MeshInstance3D).get_aabb()
		if first: r = b; first = false
		else: r = r.merge(b)
	return r
