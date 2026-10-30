extends Node3D
# 탐라도 — 고도 버전 (1회차: 지형 · 오브젝트 · 3D 무관 · 리니지식 터치 이동)

const STEP_TIME := 0.42            # 한 칸 걷는 시간 (리니지 템포)
const TEX_ORDER := ["water", "sand", "grass", "path", "stone", "dark", "rock", "grass2", "web", "mount", "cave"]
const CAM_WIDTH := 10.0            # 화면 가로에 보이는 월드 폭

var map := {}
var W := 0
var H := 0
var tiles := PackedByteArray()
var block := PackedByteArray()
var astar := AStarGrid2D.new()

var cam: Camera3D
var hero: Node3D
var hero_anim: AnimationPlayer
var gx := 0
var gy := 0
var stepping := false
var step_from := Vector2i()
var step_t := 0.0
var path: Array = []
var dest := Vector2i(-1, -1)
var holding := false
var hold_pos := Vector2()
var face := PI / 4
var zone_label: Label
var tap_mark: MeshInstance3D
var tap_t := 0.0
var shot_mode := false
var sun: DirectionalLight3D

func _ready() -> void:
	shot_mode = "--screenshot" in OS.get_cmdline_user_args()
	map = JSON.parse_string(FileAccess.get_file_as_string("res://data/map_tamra.json"))
	W = int(map.w); H = int(map.h)
	tiles = PackedByteArray(map.tiles)
	block = PackedByteArray(map.block)
	_setup_astar()
	_env()
	_terrain()
	_deco()
	_npcs()
	_hero()
	_camera()
	_hud()
	if shot_mode:
		_screenshot()

# ---------------- 환경 · 빛 ----------------
func _env() -> void:
	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.09, 0.2, 0.32)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.66, 0.72, 0.82)
	env.ambient_light_energy = 0.6
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 1.05
	env.glow_enabled = true
	env.glow_intensity = 0.35
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.08
	env.adjustment_saturation = 0.95
	we.environment = env
	add_child(we)
	sun = DirectionalLight3D.new()
	sun.light_energy = 1.5
	sun.light_color = Color(1.0, 0.95, 0.86)
	sun.shadow_enabled = not shot_mode   # 빌드 서버(그래픽카드 없음) 확인용 캡처에선 그림자 끔
	sun.shadow_blur = 1.5
	sun.directional_shadow_max_distance = 45.0
	add_child(sun)
	sun.basis = Basis.looking_at(Vector3(1.0, -1.6, 0.25).normalized(), Vector3.UP)   # 화면 왼쪽 위에서 비춤
	var rim := DirectionalLight3D.new()
	rim.light_energy = 0.45
	rim.light_color = Color(0.75, 0.85, 1.0)
	add_child(rim)
	rim.basis = Basis.looking_at(Vector3(-0.8, -0.6, -1.0).normalized(), Vector3.UP)

# ---------------- 지형 ----------------
func _terrain() -> void:
	var imgs: Array[Image] = []
	for n in TEX_ORDER:
		var im: Image = (load("res://data/tex/%s.png" % n) as Texture2D).get_image()
		if im.is_compressed(): im.decompress()
		im.convert(Image.FORMAT_RGB8)
		if im.get_width() != 512: im.resize(512, 512)
		im.generate_mipmaps()
		imgs.append(im)
	var arr := Texture2DArray.new()
	arr.create_from_images(imgs)
	var tmap := ImageTexture.create_from_image(Image.create_from_data(W, H, false, Image.FORMAT_R8, tiles))
	# 경계 비틀기용 노이즈
	var n1 := FastNoiseLite.new(); n1.frequency = 0.03; n1.seed = 3
	var n2 := FastNoiseLite.new(); n2.frequency = 0.03; n2.seed = 9
	var n3 := FastNoiseLite.new(); n3.frequency = 0.02; n3.seed = 21
	var a := n1.get_seamless_image(256, 256); var b := n2.get_seamless_image(256, 256); var c := n3.get_seamless_image(256, 256)
	var nimg := Image.create(256, 256, false, Image.FORMAT_RGB8)
	for y in 256:
		for x in 256:
			nimg.set_pixel(x, y, Color(a.get_pixel(x, y).r, b.get_pixel(x, y).r, c.get_pixel(x, y).r))
	var mat := ShaderMaterial.new()
	mat.shader = load("res://scripts/terrain.gdshader")
	mat.set_shader_parameter("tilemap", tmap)
	mat.set_shader_parameter("noise_tex", ImageTexture.create_from_image(nimg))
	mat.set_shader_parameter("ground", arr)
	mat.set_shader_parameter("map_size", Vector2(W, H))
	var pm := PlaneMesh.new()
	pm.size = Vector2(W + 40, H + 40)
	var mi := MeshInstance3D.new()
	mi.mesh = pm
	mi.material_override = mat
	mi.position = Vector3(W / 2.0, 0, H / 2.0)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)

# ---------------- 오브젝트 (같은 모델은 MultiMesh로 한꺼번에) ----------------
var _ph_mats := {}
func _ph_material(tex: String) -> Material:
	if _ph_mats.has(tex): return _ph_mats[tex]
	var m := StandardMaterial3D.new()
	var p := "res://assets/ph/%s.jpg" % tex
	if ResourceLoader.exists(p): m.albedo_texture = load(p)
	m.uv1_triplanar = true
	m.uv1_scale = Vector3(1.2, 1.2, 1.2)
	m.roughness = 0.9
	if tex == "thatch_roof_angled": m.albedo_color = Color(1.0, 0.85, 0.55)
	_ph_mats[tex] = m
	return m

func _parts(scene: Node, xf := Transform3D()) -> Array:
	var out := []
	var t: Transform3D = xf * ((scene as Node3D).transform if scene is Node3D else Transform3D())
	if scene is MeshInstance3D and scene.mesh:
		var mesh = scene.mesh
		for s in mesh.get_surface_count():
			var sm: Material = mesh.surface_get_material(s)
			if sm and sm.resource_name.begins_with("ph_"):
				mesh.surface_set_material(s, _ph_material(sm.resource_name.substr(3)))
		out.append([mesh, t])
	for ch in scene.get_children():
		out += _parts(ch, t)
	return out

func _model(name: String) -> Node:
	var p := "res://assets/models/%s.glb" % name
	if not ResourceLoader.exists(p): return null
	return (load(p) as PackedScene).instantiate()

func _deco() -> void:
	var KIND := {"house": "choga", "giwa": "giwa", "tree": ["tree1", "tree2"], "pine": "tree2", "rock": ["rock1", "rock2"],
		"fence": "fence", "wall_s": "stonewall", "shrub": "shrub1", "fern": "fern", "barrels": "barrels", "crate": "crate", "lantern": "lantern"}
	var groups := {}
	for d in map.deco:
		var k: String = d[0]
		if not KIND.has(k): continue
		var m = KIND[k]
		var h := hash(str(d[1]) + "," + str(d[2]))
		if m is Array: m = m[h % m.size()]
		var x: float = d[1]; var y: float = d[2]
		if k == "house" or k == "giwa":
			x -= 0.5; y -= 0.5
		var rot := 0.0 if k in ["house", "giwa", "fence", "wall_s"] else float(h % 628) / 100.0
		# 16×16칸 구역별로 나눠야 화면 밖 구역은 그리지 않음
		var key := "%s|%d|%d" % [m, int(x) / 16, int(y) / 16]
		if not groups.has(key): groups[key] = []
		groups[key].append(Transform3D(Basis(Vector3.UP, rot), Vector3(x, 0, y)))
	var parts_of := {}
	for key in groups:
		var m: String = key.split("|")[0]
		if not parts_of.has(m):
			var inst = _model(m)
			parts_of[m] = _parts(inst) if inst else []
			if inst: inst.free()
		for part in parts_of[m]:
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.mesh = part[0]
			mm.instance_count = groups[key].size()
			for i in groups[key].size():
				mm.set_instance_transform(i, groups[key][i] * part[1])
			var mmi := MultiMeshInstance3D.new()
			mmi.multimesh = mm
			mmi.visibility_range_end = 95.0   # 카메라가 60 떨어져 있어서 그보다 넉넉히
			add_child(mmi)

func _npcs() -> void:
	for n in map.npcs:
		var inst = _model("npc_" + str(n.id))
		if inst == null: continue
		add_child(inst)
		inst.position = Vector3(n.x, 0, n.y)
		inst.rotation.y = -PI / 4
		var ap: AnimationPlayer = inst.find_child("AnimationPlayer", true, false)
		if ap and ap.has_animation("idle"): ap.play("idle")
		var lb := Label3D.new()
		lb.text = n.name
		lb.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		lb.no_depth_test = true
		lb.font_size = 64
		lb.outline_size = 8
		lb.modulate = Color(0.6, 1, 0.95)
		lb.position = Vector3(0, 2.0, 0)
		lb.pixel_size = 0.005
		inst.add_child(lb)

# ---------------- 주인공 ----------------
func _hero() -> void:
	var sp: Dictionary = map.spawn
	gx = int(floor(sp.x)); gy = int(floor(sp.y))
	hero = _model("hero") as Node3D
	if hero == null:   # 모델이 아직 없으면 임시 기둥
		hero = MeshInstance3D.new()
		var cm := CapsuleMesh.new(); cm.height = 1.6; cm.radius = 0.25
		(hero as MeshInstance3D).mesh = cm
	add_child(hero)
	hero_anim = hero.find_child("AnimationPlayer", true, false)
	if hero_anim:
		if hero_anim.has_animation("walk"): hero_anim.get_animation("walk").loop_mode = Animation.LOOP_LINEAR
		_play("idle")
	_place_hero(Vector2(gx + 0.5, gy + 0.5))
	tap_mark = MeshInstance3D.new()
	var tm := TorusMesh.new(); tm.inner_radius = 0.38; tm.outer_radius = 0.46; tm.rings = 24
	tap_mark.mesh = tm
	var tmm := StandardMaterial3D.new(); tmm.albedo_color = Color(1, 0.88, 0.45); tmm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	tmm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	tap_mark.material_override = tmm
	tap_mark.visible = false
	add_child(tap_mark)

func _play(a: String) -> void:
	if hero_anim and hero_anim.has_animation(a) and hero_anim.current_animation != a:
		hero_anim.play(a, 0.12)

func _place_hero(p: Vector2) -> void:
	hero.position = Vector3(p.x, 0, p.y)
	hero.rotation.y = -face

# ---------------- 카메라 (리니지 각도 직교) ----------------
func _camera() -> void:
	cam = Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.keep_aspect = Camera3D.KEEP_WIDTH
	cam.size = CAM_WIDTH
	cam.near = 0.1
	cam.far = 200.0
	add_child(cam)
	_follow()

func _follow() -> void:
	var t := hero.position
	cam.position = t + Vector3(1, 0.8165, 1).normalized() * 60.0
	cam.look_at(t, Vector3.UP)

# ---------------- 칸 · 길찾기 ----------------
func _setup_astar() -> void:
	astar.region = Rect2i(0, 0, W, H)
	astar.cell_size = Vector2(1, 1)
	astar.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	astar.default_compute_heuristic = AStarGrid2D.HEURISTIC_CHEBYSHEV
	astar.default_estimate_heuristic = AStarGrid2D.HEURISTIC_CHEBYSHEV
	astar.update()
	for y in H:
		for x in W:
			if block[y * W + x]: astar.set_point_solid(Vector2i(x, y), true)
	for n in map.npcs:
		astar.set_point_solid(Vector2i(int(floor(n.x)), int(floor(n.y))), true)

func walkable(x: int, y: int) -> bool:
	return x >= 0 and y >= 0 and x < W and y < H and block[y * W + x] == 0

func _nearest_free(t: Vector2i) -> Vector2i:
	if walkable(t.x, t.y): return t
	for r in range(1, 4):
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				if walkable(t.x + dx, t.y + dy): return Vector2i(t.x + dx, t.y + dy)
	return Vector2i(-1, -1)

# ---------------- 입력: 터치 이동 ----------------
func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventScreenTouch:
		holding = e.pressed
		hold_pos = e.position
		if e.pressed: _set_dest(e.position, true)
	elif e is InputEventScreenDrag:
		hold_pos = e.position

func _screen_to_tile(sp: Vector2) -> Vector2i:
	var o := cam.project_ray_origin(sp)
	var n := cam.project_ray_normal(sp)
	if abs(n.y) < 0.0001: return Vector2i(-1, -1)
	var p := o + n * (-o.y / n.y)
	return Vector2i(int(floor(p.x)), int(floor(p.z)))

func _set_dest(sp: Vector2, mark: bool) -> void:
	var t := _nearest_free(_screen_to_tile(sp))
	if t.x < 0: return
	if t != dest:
		dest = t
		path = []
	if mark:
		tap_mark.position = Vector3(t.x + 0.5, 0.03, t.y + 0.5)
		tap_mark.visible = true
		tap_t = 0.6

# ---------------- 매 프레임 ----------------
func _process(dt: float) -> void:
	if tap_t > 0:
		tap_t -= dt
		(tap_mark.material_override as StandardMaterial3D).albedo_color.a = clamp(tap_t / 0.6, 0, 1)
		if tap_t <= 0: tap_mark.visible = false
	if stepping:
		step_t += dt
		var k: float = clamp(step_t / STEP_TIME, 0.0, 1.0)
		_place_hero(Vector2(step_from).lerp(Vector2(gx, gy), k) + Vector2(0.5, 0.5))
		if k >= 1.0: stepping = false
	if not stepping:
		if holding: _set_dest(hold_pos, false)
		_think()
	_play("walk" if stepping else "idle")
	_follow()
	_update_zone()

func _think() -> void:
	if dest.x < 0 or (dest.x == gx and dest.y == gy):
		dest = Vector2i(-1, -1) if not holding else dest
		return
	if path.is_empty() or Vector2i(path[0]) != Vector2i(gx, gy):
		path = astar.get_id_path(Vector2i(gx, gy), dest) if not astar.is_point_solid(dest) else []
		if path.is_empty():
			dest = Vector2i(-1, -1)
			return
	if path.size() < 2:
		dest = Vector2i(-1, -1)
		return
	var nx := Vector2i(path[1])
	path.remove_at(0)
	step_from = Vector2i(gx, gy)
	face = atan2(nx.y - gy, nx.x - gx)
	gx = nx.x; gy = nx.y
	step_t = 0.0
	stepping = true

# ---------------- 화면 글자 ----------------
func _hud() -> void:
	var cl := CanvasLayer.new()
	add_child(cl)
	zone_label = Label.new()
	zone_label.position = Vector2(20, 40)
	zone_label.add_theme_font_size_override("font_size", 30)
	zone_label.add_theme_color_override("font_outline_color", Color.BLACK)
	zone_label.add_theme_constant_override("outline_size", 8)
	cl.add_child(zone_label)

func _update_zone() -> void:
	var name: String = map.name
	var v = map.village
	if v and gx >= v.x and gx < v.x + v.w and gy >= v.y and gy < v.y + v.h:
		name = "탐라 마을 (안전지대)"
	else:
		for z in map.zones:
			if not z.all and gx >= z.x and gx < z.x + z.w and gy >= z.y and gy < z.y + z.h:
				name = z.name
				break
	zone_label.text = name

# ---------------- 빌드 서버 확인용 화면 저장 ----------------
func _screenshot() -> void:
	var args := OS.get_cmdline_user_args()
	var out: String = args[args.find("--screenshot") + 1] if args.find("--screenshot") + 1 < args.size() else "user://shot.png"
	print("shot: waiting")
	for i in 6: await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png(out)
	print("shot: saved ", out)
	# 조금 걸어간 모습도
	dest = Vector2i(gx - 4, gy - 6)
	for i in 40: await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png(out.replace(".png", "_walk.png"))
	print("shot: saved walk")
	get_tree().quit()
