extends Node3D
# 탐라도 — 고도 버전 (리니지식 싱글 RPG)
# 세계(지형·오브젝트·몬스터) · 규칙(전투·아이템·퀘스트) · 입력. 화면 UI는 ui.gd

const BUILD := 0                   # 빌드할 때 번호가 들어간다 (.github/workflows/godot-apk.yml)
const STEP_TIME := 0.42            # 한 칸 걷는 시간
const ATK_CD := 1.0                # 내 공격 간격
const MOB_CD := 1.6                # 몬스터 공격 간격
const LEASH := 4                   # 몬스터가 자기 구역 밖으로 쫓아가는 칸 수
const TEX_ORDER := ["water", "sand", "grass", "path", "stone", "dark", "rock", "grass2", "web", "mount", "cave", "barley", "canola", "whitesand", "blacksand", "basalt", "cavefloor", "cave2_floor", "cave2_flag", "cave2_blood"]
const CAM_WIDTH := 10.0   # 가로 화면: 세로로 보이는 땅 크기
const ACTIVE_R := 16               # 몬스터 3D 모델을 띄우는 거리(칸)
const DIRS := [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 1), Vector2i(-1, -1), Vector2i(1, -1), Vector2i(-1, 1)]
const T_WATER := 0
const MOB_MODEL := {"rat": "m_rat", "boar": "m_boar", "dog": "m_dog", "wolf": "m_wolf", "changgwi": "m_tiger", "bandit": "m_bandit",
	"bandit_ar": "m_bandit_ar", "bandit_boss": "m_bandit_boss", "dokkaebi": "px_dokkaebi", "spider": "m_spider", "spider_k": "m_spider_k",
	"skeleton": "m_skeleton", "wonggwi": "m_wonggwi", "skel_knight": "m_skel_knight", "imugi": "m_imugi", "scarecrow": "scarecrow",
	"dokkaebibul": "m_dokkaebibul", "seokjangseung": "m_seokjangseung", "dokkaebi_mudang": "m_dokkaebi_mudang", "gwigeom": "m_gwigeom",
	"kkoma": "px_dokkaebi", "hound": "m_dog", "dokkaebi_ar": "px_dokkaebi_ar", "dokkaebi_jang": "px_dokkaebi_jang", "gangsi": "px_gangsi", "udugwi": "px_udugwi"}
const MOB_LOOK := {"kkoma": [0.64, Color(1.25, 0.86, 0.72)], "hound": [1.12, Color(0.5, 0.47, 0.5)]}   # 있는 그림을 크기·색만 바꿔 쓰는 몬스터

var G := {}                        # 게임 데이터 (아이템·몬스터·퀘스트…)
var P := {}                        # 플레이어 (저장되는 값)
var map := {}
var W := 0
var H := 0
var tiles := PackedByteArray()
var block := PackedByteArray()
var astar := AStarGrid2D.new()
var world: Node3D
var ui
var cam: Camera3D
var sun: DirectionalLight3D
var env: Environment
var torch: OmniLight3D
var terrain_mat: ShaderMaterial
var ground_arr: Texture2DArray
var noise_tex: ImageTexture

# 주인공 상태 (저장 안 함)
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
var target = null
var talk_to = null
var cd := 0.0
var atk_anim := 0.0
const HIT_AT := 0.29              # 공격 시작부터 칼이 닿기까지
var hit_t := -1.0; var hit_m = null; var swung := false
var hurt := 0.0
var dying := 0.0
var regen := 0.0
var save_t := 0.0
var think_t := 0.0
var active_t := 0.0
var paused := true
var shot_mode := false

var mobs: Array = []
var occ := {}                      # 칸 → 몬스터
var drops: Array = []
var npcs: Array = []
var portals: Array = []
var tap_mark: MeshInstance3D
var tap_t := 0.0
var ring: MeshInstance3D
var _models := {}
var _ph_mats := {}
var _pix: Font = preload("res://assets/fonts/Galmuri11.ttf")   # 원작의 굴림 비트맵 글씨 느낌
const LB_PX := 0.00463   # 48pt 글자가 폰(1080)에서 점 하나 = 화면 2점이 되는 크기
var sfx_pool: Array = []
var sfx_cache := {}
var bgm: AudioStreamPlayer
var cur_bgm := ""
var shake := 0.0
const GRADE_COL := [Color(0.92, 0.9, 0.85), Color(0.92, 0.9, 0.85), Color(0.92, 0.9, 0.85), Color(0.92, 0.9, 0.85)]   # 리니지처럼 등급 색 없음
const GRADE_NAME := ["일반", "고급", "희귀", "전설"]
const SLOTS := ["wpn", "shield", "helm", "arm", "cloak", "glove", "boots", "ring1", "ring2", "amulet"]
var B := {}                 # balance.json — 드롭률·경험치 배율 등 (마지막 조정용)
var pick = null             # 주우러 가는 바닥 아이템
var is_night := false
var night_k := 0.0

class Mob:
	var kind: String
	var d: Dictionary
	var zone: Dictionary
	var gx := 0
	var gy := 0
	var from := Vector2i()
	var t := 0.0
	var dur := 0.5
	var stepping := false
	var node: Node3D
	var anim: AnimationPlayer
	var hp := 0
	var alive := true
	var dead := 0.0
	var aggro := false
	var cd := 0.0
	var atk := 0.0
	var strike := -1.0   # 때리는 장면까지 남은 시간
	var wander := 0.0
	var dir := 0.0
	var label: Label3D

# ======================================================================
func _ready() -> void:
	if "--lineup" in OS.get_cmdline_user_args():
		get_window().content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
		set_process(false); add_child(load("res://scripts/lineup.gd").new()); return
	shot_mode = "--screenshot" in OS.get_cmdline_user_args()
	G = JSON.parse_string(FileAccess.get_file_as_string("res://data/game_data.json"))
	B = JSON.parse_string(FileAccess.get_file_as_string("res://data/balance.json"))
	_env()
	_audio()
	_build_ground_resources()
	world = Node3D.new(); add_child(world)
	cam = Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.keep_aspect = Camera3D.KEEP_HEIGHT
	cam.size = CAM_WIDTH
	cam.v_offset = -CAM_WIDTH * 10.0 / 720.0   # 주인공 몸이 화면 한가운데 (HUD가 구석으로 갈라져 가운데가 비었음)
	cam.far = 200.0; cam.cull_mask = 0xFFFFF & ~TEXT_LAYER
	add_child(cam)
	_hero_node()
	ui = load("res://scripts/ui.gd").new()
	ui.main = self
	add_child(ui)
	_load_game()
	if not shot_mode: enter_map(P.map, Vector2(P.x, P.y))
	if shot_mode:
		_screenshot()
	else:
		ui.show_title()

# ---------------- 저장 ----------------
func new_player(name := "", cls := "mugwan", stats := {}) -> Dictionary:
	var C: Dictionary = G.classes.mugwan
	var sp: Dictionary = home_pos()
	var p := {"name": name, "cls": cls, "map": "tamra", "x": sp.x, "y": sp.y, "lv": 1, "exp": 0,
		"hp": C.hp, "mhp": C.hp, "mp": C.mp, "mmp": C.mp, "str": C.str, "dex": C.dex, "con": C.con, "wis": 9, "int": 8, "cha": 12,
		"gold": 120, "inv": {"potion_s": 10, "return_tal": 2, "jumeokbap": 5}, "food": 100.0, "wpn": mk("wood_sword"), "arm": mk("cloth_armor"), "shield": null, "helm": null, "cloak": null, "glove": null, "boots": null,
		"ring1": null, "ring2": null, "amulet": null, "haste": 0.0, "law": 0, "clock": 0.0, "mapv": 2, "hot": ["potion_s", "haste", "teleport", "return_tal", "jumeokbap", "", "", ""],
		"bag": [], "qdone": [], "qid": "", "qcnt": 0}
	for k in stats: p[k] = stats[k]
	if stats.has("con"):
		p.mhp = int(C.hp) + int(stats.con) - 14; p.hp = p.mhp
		p.mmp = int(C.mp) + int((int(stats.wis) - 9) / 3); p.mp = p.mmp
	return p

# 저장 파일(JSON)은 숫자를 전부 소수로 돌려준다 → 정수로 되돌림 (안 하면 이어하기 뒤 레벨업 계산에서 오류)
func _ints(v):
	if v is float and v == floorf(v): return int(v)
	if v is Array: return v.map(func(e): return _ints(e))
	if v is Dictionary:
		for k in v: v[k] = _ints(v[k])
	return v

func _load_game() -> void:
	P = new_player()
	if FileAccess.file_exists("user://save.json"):
		var s = JSON.parse_string(FileAccess.get_file_as_string("user://save.json"))
		if s is Dictionary:
			for k in s: P[k] = s[k] if k in ['x', 'y', 'food', 'haste', 'clock'] else _ints(s[k])
			if P.hp <= 0: P.hp = int(ceil(P.mhp * 0.5))
			if not s.has("mapv") and P.map == "tamra":   # 옛 지도 저장 → 새 우도 마을에서 시작
				var hp := home_pos(); P.x = hp.x; P.y = hp.y
			if P.has("ring"):   # 옛 저장: 가락지 한 칸 → 두 칸
				P.ring1 = P.ring; P.erase("ring")

func mk(id: String, idd := true) -> Dictionary:
	# 장비 한 점: 강화 수치, 확인 여부, 축복(1)·보통(0)·저주(-1)
	return {"id": id, "en": 0, "idd": idd, "bc": 0}

var fallen := false   # 죽음 창이 떠 있는 동안
func save() -> void:
	if P.name == "": return
	P.x = gx + 0.5; P.y = gy + 0.5
	var f := FileAccess.open("user://save.json", FileAccess.WRITE)
	var o: Dictionary = P
	if dying > 0 or P.hp <= 0 or fallen:   # 쓰러진 채 꺼도 다시 켜면 마을에서 깨어난다
		var hp := home_pos(); o = P.duplicate(); o.map = "tamra"; o.x = hp.x; o.y = hp.y; o.hp = int(ceil(P.mhp * 0.5))
	if f: f.store_string(JSON.stringify(o))

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_WM_CLOSE_REQUEST: save()
	if (what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_APPLICATION_FOCUS_OUT) and ui: ui.touch_reset()   # 다른 앱에 갔다 오면 스틱이 눌린 채 남지 않게
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and ui: ui.go_back()   # 폰 뒤로 가기: 열린 창부터 닫는다

# ---------------- 소리 ----------------
func _audio() -> void:
	for bn in ["BGM", "SFX"]:
		if AudioServer.get_bus_index(bn) < 0:
			AudioServer.add_bus(); AudioServer.set_bus_name(AudioServer.bus_count - 1, bn)
	var cf := ConfigFile.new(); cf.load("user://settings.cfg")
	for bn in ["BGM", "SFX"]:
		set_volume(bn, float(cf.get_value("sound", bn, 0.8)), false)
	for i in 18:
		var p := AudioStreamPlayer.new(); p.bus = "SFX"; add_child(p); sfx_pool.append(p)
	bgm = AudioStreamPlayer.new(); bgm.volume_db = -9.0; bgm.bus = "BGM"; add_child(bgm)

func get_volume(bn: String) -> float:
	var i := AudioServer.get_bus_index(bn)
	return 0.0 if AudioServer.is_bus_mute(i) else db_to_linear(AudioServer.get_bus_volume_db(i))

func set_volume(bn: String, v: float, keep := true) -> void:
	var i := AudioServer.get_bus_index(bn)
	AudioServer.set_bus_mute(i, v <= 0.01)
	AudioServer.set_bus_volume_db(i, linear_to_db(max(v, 0.01)))
	if keep:
		var cf := ConfigFile.new(); cf.load("user://settings.cfg"); cf.set_value("sound", bn, v); cf.save("user://settings.cfg")

# 같은 소리가 여러 벌(이름_1, 이름_2 …)이면 방금 낸 것을 빼고 번갈아 낸다
var sfx_var := {}   # 이름 → [벌 수, 방금 낸 번호]
func sfx(name: String, vol := 0.0, pv := 0.08, pitch := 1.0) -> void:
	if not sfx_var.has(name):
		var c := 0
		while ResourceLoader.exists("res://assets/sfx/%s_%d.ogg" % [name, c + 1]): c += 1
		sfx_var[name] = [c, 0]
	var sv: Array = sfx_var[name]
	if sv[0] > 1:
		sv[1] = (int(sv[1]) - 1 + randi_range(1, int(sv[0]) - 1)) % int(sv[0]) + 1 if sv[1] > 0 else randi_range(1, int(sv[0]))
		name = "%s_%d" % [name, sv[1]]
	if not sfx_cache.has(name):
		sfx_cache[name] = null
		for ext in ["ogg", "wav"]:
			var path := "res://assets/sfx/%s.%s" % [name, ext]
			if ResourceLoader.exists(path): sfx_cache[name] = load(path); break
	if sfx_cache[name] == null: return
	for p in sfx_pool:
		if not p.playing:
			p.stream = sfx_cache[name]; p.volume_db = vol; p.pitch_scale = pitch * (1.0 + randf_range(-pv, pv)); p.play(); return

# 몬스터 소리: 종류 → [소리 이름, 높낮이]. 공격 = a_이름, 죽음 = d_이름
const MOB_SND := {"rat": ["rat", 1.0], "boar": ["boar", 1.0], "dog": ["dog", 1.0], "hound": ["dog", 0.86], "wolf": ["wolf", 1.0], "changgwi": ["tiger", 1.0],
	"bandit": ["bandit", 1.0], "bandit_ar": ["bandit", 1.1], "bandit_boss": ["bandit", 0.82], "dokkaebi": ["dokkaebi", 1.0], "dokkaebi_ar": ["dokkaebi", 1.16],
	"dokkaebi_jang": ["dokkaebi", 0.84], "kkoma": ["kkoma", 1.0], "dokkaebi_mudang": ["mudang", 1.0], "spider": ["spider", 1.15], "spider_k": ["spider", 0.85],
	"skeleton": ["skel", 1.0], "wonggwi": ["ghost", 1.0], "skel_knight": ["knight", 1.0], "gwigeom": ["knight", 0.85], "imugi": ["imugi", 1.0],
	"dokkaebibul": ["wisp", 1.0], "seokjangseung": ["golem", 1.0], "gangsi": ["gangsi", 1.0], "udugwi": ["udugwi", 1.0], "scarecrow": ["straw", 1.0]}
# 칼이 닿는 소리: 여기 없는 몬스터는 살을 베는 소리(hit)
const HIT_SND := {"skeleton": "hit_bone", "gangsi": "hit_bone", "seokjangseung": "hit_stone", "skel_knight": "hit_armor", "gwigeom": "hit_armor",
	"scarecrow": "hit_straw", "wonggwi": "hit_ghost", "dokkaebibul": "hit_ghost"}
var _cry_at := 0.0
func _mob_sfx(m: Mob, k: String) -> void:   # k: "a" 공격, "d" 죽음. 멀수록 작게
	if not MOB_SND.has(m.kind): return
	var boss: bool = m.d.get("boss", false); var now := Time.get_ticks_msec() / 1000.0
	if k == "a" and not boss:   # 여럿이 몰려도 시끄럽지 않게
		if now - _cry_at < 0.18 or randf() > 0.7: return
	_cry_at = now
	var e: Array = MOB_SND[m.kind]
	sfx("%s_%s" % [k, e[0]], (-3.0 if boss else -6.0) + (0.0 if k == "a" else 1.5) - 1.6 * maxi(0, cheb(m.gx, m.gy, gx, gy) - 1), 0.06, e[1])

# 발소리: 밟은 땅에 따라
const STEP_SND := {18: "water", 1: "sand", 14: "sand", 15: "sand", 4: "stone", 6: "stone", 10: "stone", 16: "stone", 17: "stone", 19: "stone", 20: "stone", 21: "stone"}
var _step_n := 0
func _step_sfx() -> void:
	_step_n = (_step_n + 1 + randi() % 2) % 4
	sfx("step_%s_%d" % [STEP_SND.get(int(tiles[gy * W + gx]), "grass"), _step_n + 1], -20.0, 0.07)   # 계속 나는 소리라 아주 작게

# 주변 소리: 두 개를 번갈아 서서히 바꿈
var _amb_p: Array = []
var _amb_i := 0
var _amb_cur := ""
var _amb_want := ""
var _amb_hold := 0
var _amb_tw: Tween
func _ambience() -> void:
	var w := "field"
	if map.get("look", "") == "cave2": w = "cave2"
	elif map.type == "cave": w = "cave"
	elif in_village(gx, gy): w = "village"
	elif _zone_name() == "곶자왈 숲": w = "forest"
	else:
		var sea := false
		for a in range(-7, 8, 7):
			for b in range(-7, 8, 7):
				if tiles[clampi(gy + b, 0, H - 1) * W + clampi(gx + a, 0, W - 1)] == 0: sea = true
		w = "sea" if sea else ("night" if is_night else "field")
	if w != _amb_want: _amb_want = w; _amb_hold = 0; return   # 잠깐 지나칠 땐 안 바꿈
	_amb_hold += 1
	if w == _amb_cur or (_amb_hold < 2 and _amb_cur != ""): return
	_amb_cur = w
	var path := "res://assets/sfx/amb_%s.ogg" % w
	if not ResourceLoader.exists(path): return
	if _amb_p.is_empty():
		for i in 2: var p := AudioStreamPlayer.new(); p.bus = "SFX"; p.volume_db = -50.0; add_child(p); _amb_p.append(p)
	var old: AudioStreamPlayer = _amb_p[_amb_i]; _amb_i = 1 - _amb_i
	var nw: AudioStreamPlayer = _amb_p[_amb_i]
	var st = load(path); st.set("loop", true); nw.stream = st; nw.volume_db = -50.0; nw.play()
	if _amb_tw: _amb_tw.kill()
	_amb_tw = create_tween().set_parallel(true)
	_amb_tw.tween_property(nw, "volume_db", -12.0, 2.0).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	_amb_tw.tween_property(old, "volume_db", -50.0, 2.0).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	_amb_tw.chain().tween_callback(old.stop)

var music_lock := ""   # 엔딩처럼 장면 음악이 나올 땐 자동 전환 멈춤
var _bgm_tw: Tween
func _play_bgm(kind: String) -> void:
	if kind == cur_bgm: return
	cur_bgm = kind
	var st = null
	for ext in ["ogg", "mp3"]:
		var path := "res://assets/bgm/%s.%s" % [kind, ext]
		if ResourceLoader.exists(path): st = load(path); break
	if _bgm_tw: _bgm_tw.kill()
	_bgm_tw = create_tween()
	if bgm.playing: _bgm_tw.tween_property(bgm, "volume_db", -40.0, 0.8)   # 앞 곡은 서서히 줄이고
	_bgm_tw.tween_callback(func():
		if st == null: bgm.stop(); return
		st.set("loop", kind != "ending")
		bgm.stream = st; bgm.volume_db = -40.0; bgm.play())
	if st: _bgm_tw.tween_property(bgm, "volume_db", -9.0, 1.2)   # 새 곡은 서서히 키움

# ---------------- 환경 · 빛 ----------------
# 리니지 색감: 전체를 어둡고 칙칙하게(채도↓·밝기↓·흙빛), 가장자리 살짝 어둡게. UI는 안 건드림(UI보다 아래 층)
const TEXT_LAYER := 1 << 9
var text_vp: SubViewport
var text_cam: Camera3D
var grade_mat: ShaderMaterial
# 곳마다 밝기·빛 색 (리니지처럼 밝은 들판은 밝고, 숲·무덤은 그늘지고, 동굴은 횃불·몸 주변만 보임)
const ZONE_LIGHT := {}   # 리니지 원작: 낮 바깥은 지역 상관없이 같은 밝기
const LIGHT_SRC := {"lantern": [3.2, 0.6], "firepit": [4.5, 1.0], "cave_torch": [3.5, 0.6], "bongsu": [5.0, 0.9], "imugi_altar": [6.0, 0.5, Color(0.35, 0.75, 1.0)],
	"c2_brazier_blue": [4.2, 0.8, Color(0.3, 0.7, 1.0)], "c2_brazier_red": [5.0, 1.0, Color(1.0, 0.35, 0.2)], "c2_crystal_a": [3.0, 0.7, Color(0.25, 0.9, 1.0)], "c2_mushroom": [1.8, 0.45, Color(0.3, 1.0, 0.75)]}
var light_pts: Array = []
var _amb := 1.0
var _amb_tint := Color(1, 1, 1)
func _light_update(dt: float) -> void:
	if grade_mat == null or cam == null or hero == null: return
	var want := 1.0; var wt := Color(1, 1, 1); var hr := 0.0
	if map.get("type", "") == "cave":
		want = 0.68; wt = Color(0.95, 0.92, 0.88); hr = 0.0   # 원작 던전: 고르게 어둡고 다 보임, 등불만 밝음
		if map.get("look", "") == "cave2": want = 0.66; wt = Color(0.80, 0.95, 1.02)   # 2층: 물빛이 도는 푸른 어둠
	else:
		var zl = ZONE_LIGHT.get(_zone_name(), null)
		if zl != null: want = zl[0]; wt = zl[1]
		if night_k > 0.0:
			want = lerp(want, 0.5, night_k); wt = wt.lerp(Color(0.82, 0.86, 0.95), night_k); hr = 0.27 * night_k   # 밤: 바깥 전체 어둡고 회색빛, 발밑 랜턴 타원
	var kk: float = 1.0 if shot_mode else clampf(dt * 1.5, 0.0, 1.0)
	_amb = lerp(_amb, want, kk); _amb_tint = _amb_tint.lerp(wt, kk)
	var vs := get_viewport().get_visible_rect().size
	grade_mat.set_shader_parameter("amb", _amb)
	grade_mat.set_shader_parameter("amb_tint", Vector3(_amb_tint.r, _amb_tint.g, _amb_tint.b))
	grade_mat.set_shader_parameter("aspect", vs.x / vs.y)
	var hu := cam.unproject_position(hero.global_position) / vs
	var ppu := (cam.unproject_position(hero.global_position + Vector3(0.7071, 0, -0.7071)) - cam.unproject_position(hero.global_position)).length() / vs.y
	grade_mat.set_shader_parameter("hero", Vector3(hu.x, hu.y, hr))
	var arr: Array = []; var lcol := PackedColorArray()
	if _amb < 0.97:
		for lp in light_pts:
			if lp[0].distance_squared_to(hero.global_position) > 26.0 * 26.0: continue
			var u := cam.unproject_position(lp[0]) / vs
			if u.x < -0.3 or u.x > 1.3 or u.y < -0.3 or u.y > 1.3: continue
			arr.append(Vector4(u.x, u.y, lp[1] * ppu, lp[2])); lcol.append(lp[3])
			if arr.size() >= 16: break
	if _amb < 0.97:   # 어두운 곳에서는 바닥 물건 자리만 제 밝기로
		for d in drops:
			if arr.size() >= 16: break
			var u2 := cam.unproject_position(d.node.position + Vector3(0, 0.2, 0)) / vs
			if u2.x < 0.0 or u2.x > 1.0 or u2.y < 0.0 or u2.y > 1.0: continue
			arr.append(Vector4(u2.x, u2.y, 0.62 * ppu, 0.0)); lcol.append(Color.BLACK)
	while arr.size() < 16: arr.append(Vector4()); lcol.append(Color.BLACK)
	grade_mat.set_shader_parameter("light_c", lcol)
	grade_mat.set_shader_parameter("lights", arr)
	grade_mat.set_shader_parameter("light_n", arr.filter(func(v): return v.z > 0.0).size())
func _grade() -> void:
	var cl := CanvasLayer.new(); cl.layer = -1
	var cr := ColorRect.new(); cr.set_anchors_preset(Control.PRESET_FULL_RECT); cr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sh := Shader.new()
	sh.code = """shader_type canvas_item;
uniform sampler2D scr : hint_screen_texture, filter_linear;
uniform float bright = 0.74;
uniform float sat = 0.62;
uniform float contrast = 1.1;
uniform vec3 tint = vec3(1.04, 0.97, 0.86);
uniform float vig = 0.32;
uniform float amb = 1.0;
uniform vec3 amb_tint = vec3(1.0);
uniform vec3 hero = vec3(0.5, 0.5, 0.0);
uniform float aspect = 2.0;
uniform vec4 lights[16];
uniform vec4 light_c[16];
uniform int light_n = 0;
void fragment() {
	vec3 c = texture(scr, SCREEN_UV).rgb;
	float l = dot(c, vec3(0.299, 0.587, 0.114));
	c = mix(vec3(l), c, sat);
	c = (c - 0.5) * contrast + 0.5;
	c *= bright * tint;
	float L = amb;
	vec3 warm = vec3(0.0);
	if (hero.z > 0.0) {
		float d = length((SCREEN_UV - hero.xy) * vec2(aspect, 2.3));   // 땅에 비친 납작한 타원
		L = max(L, 0.92 * (1.0 - smoothstep(hero.z * 0.35, hero.z, d)));
	}
	for (int i = 0; i < light_n; i++) {
		vec4 q = lights[i];
		float d = length((SCREEN_UV - q.xy) * vec2(aspect, 2.0));
		float f = 1.0 - smoothstep(q.z * 0.2, q.z, d);
		L = max(L, f * 0.95);
		warm += light_c[i].rgb * f * f * q.w;
	}
	vec3 lt = mix(amb_tint, vec3(1.0), clamp((L - amb) / max(1.0 - amb, 0.01), 0.0, 1.0));
	c = c * L * lt + c * warm * 0.35;
	vec2 dv = (SCREEN_UV - 0.5) * vec2(1.0, 0.8);
	c *= 1.0 - vig * smoothstep(0.25, 0.75, length(dv) * 1.4);
	COLOR = vec4(clamp(c, 0.0, 1.0), 1.0);
}"""
	grade_mat = ShaderMaterial.new(); grade_mat.shader = sh; cr.material = grade_mat
	cl.add_child(cr); add_child(cl)
	# 이름·피해 숫자는 따로 그려서 색 보정과 어둠 위에 얹는다 (밤에도 또렷하게)
	text_vp = SubViewport.new(); text_vp.transparent_bg = true; text_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	text_vp.msaa_3d = Viewport.MSAA_DISABLED; text_vp.handle_input_locally = false; add_child(text_vp)
	text_cam = Camera3D.new(); text_cam.cull_mask = TEXT_LAYER
	var te := Environment.new(); te.background_mode = Environment.BG_COLOR; te.background_color = Color(0, 0, 0, 0); text_cam.environment = te
	text_vp.add_child(text_cam)
	var tr := TextureRect.new(); tr.texture = text_vp.get_texture(); tr.set_anchors_preset(Control.PRESET_FULL_RECT); tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE; tr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST; cl.add_child(tr)

func _env() -> void:
	var we := WorldEnvironment.new()
	env = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.09, 0.2, 0.32)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.66, 0.72, 0.82)
	env.ambient_light_energy = 0.6
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 1.05
	env.glow_enabled = true
	env.glow_intensity = 0.35
	env.adjustment_enabled = false
	_grade()
	we.environment = env
	add_child(we)
	sun = DirectionalLight3D.new()
	sun.light_energy = 1.5
	sun.light_color = Color(1.0, 0.95, 0.86)
	sun.shadow_enabled = not shot_mode
	sun.shadow_blur = 1.5
	sun.directional_shadow_max_distance = 45.0
	add_child(sun)
	sun.basis = Basis.looking_at(Vector3(1.0, -1.6, 0.25).normalized(), Vector3.UP)
	var rim := DirectionalLight3D.new()
	rim.light_energy = 0.45
	rim.light_color = Color(0.75, 0.85, 1.0)
	add_child(rim)
	rim.basis = Basis.looking_at(Vector3(-0.8, -0.6, -1.0).normalized(), Vector3.UP)
	torch = OmniLight3D.new()
	torch.light_color = Color(1.0, 0.75, 0.45)
	torch.omni_range = 9.0
	torch.light_energy = 0.0
	add_child(torch)

func _build_ground_resources() -> void:
	var imgs: Array[Image] = []
	for n in TEX_ORDER:
		var im: Image = (load("res://data/tex/%s.png" % n) as Texture2D).get_image()
		if im.is_compressed(): im.decompress()
		im.convert(Image.FORMAT_RGB8)
		if im.get_width() != 512: im.resize(512, 512)
		im.generate_mipmaps()
		imgs.append(im)
	ground_arr = Texture2DArray.new()
	ground_arr.create_from_images(imgs)
	var n1 := FastNoiseLite.new(); n1.frequency = 0.03; n1.seed = 3
	var n2 := FastNoiseLite.new(); n2.frequency = 0.03; n2.seed = 9
	var n3 := FastNoiseLite.new(); n3.frequency = 0.02; n3.seed = 21
	var a := n1.get_seamless_image(256, 256); var b := n2.get_seamless_image(256, 256); var c := n3.get_seamless_image(256, 256)
	var nimg := Image.create(256, 256, false, Image.FORMAT_RGB8)
	for y in 256:
		for x in 256:
			nimg.set_pixel(x, y, Color(a.get_pixel(x, y).r, b.get_pixel(x, y).r, c.get_pixel(x, y).r))
	noise_tex = ImageTexture.create_from_image(nimg)

# ======================================================================
# 맵 들어가기
func enter_map(id: String, pos: Vector2) -> void:
	for ch in world.get_children(): ch.queue_free()
	mobs.clear(); occ.clear(); drops.clear(); npcs.clear(); portals.clear()
	target = null; talk_to = null; dest = Vector2i(-1, -1); path = []
	map = JSON.parse_string(FileAccess.get_file_as_string("res://data/map_%s.json" % id))
	P.map = id
	W = int(map.w); H = int(map.h)
	tiles = PackedByteArray(map.tiles)
	block = PackedByteArray(map.block)
	_terrain()
	_deco()
	_ground_dec()
	_npcs()
	_portals()
	_setup_astar()
	_spawn_mobs()
	gx = int(floor(pos.x)); gy = int(floor(pos.y))
	if not walkable(gx, gy):
		var f := _nearest_free(Vector2i(gx, gy))
		if f.x >= 0: gx = f.x; gy = f.y
	stepping = false
	_place_hero(Vector2(gx + 0.5, gy + 0.5))
	var cave: bool = map.type == "cave"
	sun.light_energy = 1.5   # 어둠은 화면 빛 처리에서 (물건·캐릭터까지 같이 어두워지게)
	env.ambient_light_energy = 0.6
	env.background_color = Color(0.02, 0.015, 0.01) if cave else Color(0.09, 0.2, 0.32)
	torch.light_energy = 0.0
	light_pts.clear()
	for d in map.deco:
		if LIGHT_SRC.has(d[0]): light_pts.append([Vector3(d[1], 0, d[2]), LIGHT_SRC[d[0]][0], LIGHT_SRC[d[0]][1], LIGHT_SRC[d[0]][2] if LIGHT_SRC[d[0]].size() > 2 else Color(1.0, 0.62, 0.3)])
	pick = null
	_follow()
	if ui: ui.set_map()

func _terrain() -> void:
	terrain_mat = ShaderMaterial.new()
	terrain_mat.shader = load("res://scripts/terrain.gdshader")
	terrain_mat.set_shader_parameter("tilemap", ImageTexture.create_from_image(Image.create_from_data(W, H, false, Image.FORMAT_R8, tiles)))
	terrain_mat.set_shader_parameter("noise_tex", noise_tex)
	terrain_mat.set_shader_parameter("ground", ground_arr)
	terrain_mat.set_shader_parameter("map_size", Vector2(W, H))
	var pm := PlaneMesh.new()
	pm.size = Vector2(W + 40, H + 40)
	var mi := MeshInstance3D.new()
	mi.mesh = pm
	mi.material_override = terrain_mat
	mi.position = Vector3(W / 2.0, 0, H / 2.0)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	world.add_child(mi)

# ---------------- 모델 불러오기 ----------------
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

var _sprite_meta = null
func model(name: String, look: Array = []) -> Node3D:
	if _sprite_meta == null:
		_sprite_meta = JSON.parse_string(FileAccess.get_file_as_string("res://data/sprites.json")) if FileAccess.file_exists("res://data/sprites.json") else {}
	var px := "px_" + (name.substr(2) if name.begins_with("m_") else name)   # 픽셀랩 그림이 있으면 그걸 씀
	if _sprite_meta.has(px): name = px
	if _sprite_meta.has(name):   # 2D 그림 캐릭터
		var a: Node3D = load("res://scripts/actor.gd").new()
		var mt: Dictionary = _sprite_meta[name]
		if look.size(): mt = mt.duplicate(); mt.target = float(mt.get("target", 2.0)) * look[0]; a.tint = look[1]
		a.setup(name, mt)
		return a
	var p := "res://assets/models/%s.glb" % name
	if not _models.has(name):
		_models[name] = load(p) if ResourceLoader.exists(p) else null
	if _models[name] == null: return null
	var n: Node3D = (_models[name] as PackedScene).instantiate()
	_parts(n)   # ph_ 재질 바꿔 끼우기
	return n

func _deco() -> void:
	var KIND := {"house": "choga", "giwa": "giwa", "tree": ["tree1", "tree2"], "pine": "tree2", "rock": ["rock1", "rock2"],
		"fence": "fence", "wall_s": "stonewall", "shrub": "shrub1", "fern": "fern", "barrels": "barrels", "crate": "crate", "lantern": "lantern"}
	var groups := {}
	var walls: Array = []
	var props := _props_meta()
	var wallset := {}
	for d in map.deco:
		if d[0] == "wall_s": wallset[Vector2i(int(floor(d[1])), int(floor(d[2])))] = true
	var pgroups := {}
	_extra_deco()
	var shop_at := Vector2(-99, -99)
	for n in map.get("npcs", []):
		if n.get("id", "") == "shop": shop_at = Vector2(float(n.x), float(n.y))
	var store_h := Vector2(-999, -999)
	for d in map.deco:
		if d[0] == "house" and Vector2(d[1], d[2]).distance_to(shop_at) < Vector2(store_h).distance_to(shop_at): store_h = Vector2(d[1], d[2])
	for d in map.deco:
		var k: String = d[0]
		var x: float = d[1]; var y: float = d[2]
		var pv = PROP_OF.get(k, k if props.has(k) else "")
		if pv is Array: pv = pv[hash(str(d[1]) + "," + str(d[2])) % pv.size()]
		if k == "house":   # 초가 세 모양 섞고, 상인 옆 집은 객주
			pv = "store_house" if Vector2(d[1], d[2]) == store_h and store_h.distance_to(shop_at) < 10 else ["jeju_house", "choga_b", "choga_c"][hash(str(d[1]) + "h" + str(d[2])) % 3]
		var pid: String = pv
		if pid != "" and props.has(pid):
			var gx2 := x; var gy2 := y
			if k == "house": gx2 -= 0.5; gy2 -= 0.5
			var flips := [d.size() > 3 and int(d[3]) == 1]
			if k == "wall_s":
				var c := Vector2i(int(floor(x)), int(floor(y)))
				var hx := wallset.has(c + Vector2i(1, 0)) or wallset.has(c - Vector2i(1, 0))
				var hz := wallset.has(c + Vector2i(0, 1)) or wallset.has(c - Vector2i(0, 1))
				flips = [true] if hz and not hx else ([false, true] if hz and hx else [false])
			for f in flips:
				var half := 0
				if k == "wall_s" and flips.size() == 2:   # 모서리: 이웃이 있는 쪽 반만 그려 삐져나오지 않게
					var c2 := Vector2i(int(floor(x)), int(floor(y))); var ax := Vector2i(0, 1) if f else Vector2i(1, 0)
					half = int(wallset.has(c2 + ax)) - int(wallset.has(c2 - ax))
				var key3 := "%s|%s|%d|%d|%d" % [pid, f, int(x) / 16, int(y) / 16, half]
				if not pgroups.has(key3): pgroups[key3] = []
				pgroups[key3].append(Vector3(gx2, 0, gy2))
			continue
		if k == "wall":
			walls.append(Vector3(x, 0, y)); continue
		if not KIND.has(k):
			if PRIM_KINDS.has(k):
				var hh := hash(str(d[1]) + "," + str(d[2]))
				var key2 := "@%s|%d|%d" % [k, int(x) / 16, int(y) / 16]
				if not groups.has(key2): groups[key2] = []
				groups[key2].append(Transform3D(Basis(Vector3.UP, float(hh % 628) / 100.0 if k != "lighthouse" else 0.0), Vector3(x, 0, y)))
			continue
		var m = KIND[k]
		var h := hash(str(d[1]) + "," + str(d[2]))
		if m is Array: m = m[h % m.size()]
		if k == "house" or k == "giwa":
			x -= 0.5; y -= 0.5
		var rot := 0.0 if k in ["house", "giwa", "fence", "wall_s"] else float(h % 628) / 100.0
		var key := "%s|%d|%d" % [m, int(x) / 16, int(y) / 16]
		if not groups.has(key): groups[key] = []
		groups[key].append(Transform3D(Basis(Vector3.UP, rot), Vector3(x, 0, y)))
	for key in pgroups:
		var sp: PackedStringArray = key.split("|")
		_prop_mm(sp[0], props[sp[0]], pgroups[key], sp[1] == "true", int(sp[4]))
	var parts_of := {}
	for key in groups:
		var m: String = key.split("|")[0]
		if m.begins_with("@"):
			if not parts_of.has(m): parts_of[m] = _prim(m.substr(1))
			for part in parts_of[m]: _multimesh(part[0], groups[key], part[1])
			continue
		if not parts_of.has(m):
			var inst = model(m)
			parts_of[m] = _parts(inst) if inst else []
			if inst: inst.free()
		for part in parts_of[m]:
			_multimesh(part[0], groups[key], part[1])
	if walls.size():   # 동굴 벽
		var bm := BoxMesh.new(); bm.size = Vector3(1.0, 1.4, 1.0)
		var wsh := Shader.new()
		wsh.code = """shader_type spatial;
render_mode unshaded;
uniform sampler2D tex : source_color, filter_linear_mipmap, repeat_enable;
uniform vec3 hero_pos = vec3(-999.0);
varying vec3 wp; varying vec3 wn;
void vertex() {
	// 주인공 앞(화면 아래쪽)을 막는 벽만 낮춰서 몸이 보이게
	vec3 o = MODEL_MATRIX[3].xyz - hero_pos;
	float f = dot(o.xz, vec2(0.7071)); float s = abs(dot(o.xz, vec2(0.7071, -0.7071)));
	float k = max(smoothstep(1.4, 2.1, s), max(smoothstep(2.9, 3.6, f), 1.0 - smoothstep(0.0, 0.5, f)));
	VERTEX.y = -0.7 + (VERTEX.y + 0.7) * mix(0.16, 1.0, k);
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz); }
void fragment() {
	// 동굴 벽: 옆면은 현무암 바위 그림, 윗면은 어두운 바위 (리니지 던전 벽처럼 위는 검게)
	vec3 c;
	if (wn.y > 0.5) { c = texture(tex, wp.xz * 0.35).rgb * 0.42; }
	else {
		vec2 uv = abs(wn.x) > 0.5 ? vec2(wp.z, -wp.y) : vec2(wp.x, -wp.y);
		c = texture(tex, uv * 0.5).rgb * (abs(wn.x) > 0.5 ? 0.8 : 1.0);
		c *= mix(0.55, 1.0, clamp(wp.y / 1.4, 0.0, 1.0));   // 벽 아래쪽은 조금 어둡게
	}
	ALBEDO = c;
}"""
		var wm := ShaderMaterial.new(); wm.shader = wsh; wm.set_shader_parameter("tex", load("res://data/tex/%s.png" % ("cave2_wall" if map.get("look", "") == "cave2" else "cavewall")))
		bm.material = wm; _seethru_mats.append(wm)
		var wch := {}   # 16칸씩 나눠 묶음 (한 덩어리면 가운데서 멀어질 때 벽이 통째로 꺼진다)
		for v in walls:
			var ck := Vector2i(int(v.x) / 16, int(v.z) / 16)
			if not wch.has(ck): wch[ck] = []
			wch[ck].append(Transform3D(Basis(), v + Vector3(0, 0.7, 0)))
		for ck in wch: _multimesh(bm, wch[ck], Transform3D())

# 받아 둔 GPT 소품을 마을에 더 놓기 (지도 파일은 그대로, 빈 칸 찾아 놓고 막음)
func _free_land(cx: int, cy: int, r0: int, r1: int, salt: int) -> Vector2i:
	for r in range(r0, r1 + 1):
		var c: Array = []
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				if max(abs(dx), abs(dy)) != r: continue
				var x := cx + dx; var y := cy + dy
				if walkable(x, y) and tiles[y * W + x] != T_WATER and walkable(x + 1, y) and walkable(x, y + 1) and walkable(x - 1, y) and walkable(x, y - 1): c.append(Vector2i(x, y))
		if c.size(): return c[(salt * 7 + r) % c.size()]
	return Vector2i(-1, -1)

func _extra_deco() -> void:
	if map.get("type", "") == "cave": return
	var add: Array = []
	for d in map.deco:
		if d[0] == "firepit" and not (d[1] > 164 and d[1] < 196 and d[2] > 176 and d[2] < 202):   # 마을 우물 (옛 진터 모닥불 옆에는 없음)
			var f := _free_land(int(d[1]), int(d[2]), 3, 7, int(d[1]))
			if f.x >= 0: add.append(["well", f.x + 0.5, f.y + 0.5]); block[f.y * W + f.x] = 1
		elif d[0] == "boat":   # 배 옆 그물 걸이
			var f2 := _free_land(int(d[1]), int(d[2]), 2, 6, int(d[2]))
			if f2.x >= 0: add.append(["netrack", f2.x + 0.5, f2.y + 0.5]); block[f2.y * W + f2.x] = 1
	map.deco.append_array(add)

# 바닥 장식: 같은 무늬 반복을 깨는 납작한 조각(흙 얼룩·이끼·자갈·낙엽·꽃·물기) + 풀포기·유채꽃
const GROUND_DEC := {2: ["dec_dirt_patch", "dec_grass_patch", "dec_flowers", "dec_pebbles"], 7: ["dec_moss", "dec_leaves", "dec_grass_patch"],
	5: ["dec_leaves", "dec_moss"], 3: ["dec_pebbles", "dec_leaves"], 4: ["dec_pebbles"], 1: ["dec_pebbles"], 14: ["dec_pebbles"], 15: ["dec_pebbles"],
	16: ["dec_pebbles"], 17: ["dec_pebbles"], 20: ["dec_pebbles"]}   # 12 보리 · 13 유채 · 16 현무암 · 17 동굴 바닥
const STAND_DEC := {2: "grass_tuft", 7: "grass_tuft", 13: "flower_canola"}
func _ground_dec() -> void:
	var flat := {}; var stand := {}; var wl := {}
	for d in map.deco:
		if d[0] == "wall_s":
			for a in range(-1, 2):
				for b in range(-1, 2): wl[Vector2i(int(d[1]) + a, int(d[2]) + b)] = true
	var vill = map.get("village", null)
	for y in range(2, H - 2):
		for x in range(2, W - 2):
			var t := int(tiles[y * W + x])
			var h := (x * 73856093) ^ (y * 19349663)
			h = posmod(h, 1000)
			if GROUND_DEC.has(t) and h < 22 and not (t == 17 and block[y * W + x]):
				var arr: Array = GROUND_DEC[t]
				var id: String = arr[(x * 3 + y * 5) % arr.size()]
				if not flat.has(id): flat[id] = []
				flat[id].append(Vector3(x + 0.5, 0.012 + float(h % 7) * 0.001, y + 0.5))
			elif STAND_DEC.has(t) and h >= 900 and h < (960 if t == 13 else 925) and walkable(x, y) and not wl.has(Vector2i(x, y)):
				var sid: String = STAND_DEC[t]
				if vill and x >= int(vill.x) and y >= int(vill.y) and x < int(vill.x) + int(vill.w) and y < int(vill.y) + int(vill.h): continue
				if not stand.has(sid): stand[sid] = []
				stand[sid].append(Vector3(x + 0.5, 0, y + 0.5))
	var props := _props_meta()
	for sid in stand:
		if not props.has(sid): continue
		var sch := {}
		for p in stand[sid]:
			var ck := Vector2i(int(p.x) / 16, int(p.z) / 16)
			if not sch.has(ck): sch[ck] = []
			sch[ck].append(p)
		for ck in sch: _prop_mm(sid, props[sid], sch[ck], false)
	var dsh := Shader.new()
	dsh.code = """shader_type spatial;
render_mode unshaded, cull_disabled;
uniform sampler2D tex : source_color, filter_linear_mipmap;
void fragment() {
	vec4 c = texture(tex, UV);
	if (c.a < 0.55) discard;
	ALBEDO = c.rgb * 0.95;
}"""
	for id in flat:
		var tx: Texture2D = load("res://assets/props/%s.png" % id)
		if tx == null: continue
		var sz := 2.6 if id != "dec_pebbles" else 1.8
		var pm := PlaneMesh.new(); pm.size = Vector2(sz, sz * float(tx.get_height()) / float(tx.get_width()) * 1.4)
		var sm := ShaderMaterial.new(); sm.shader = dsh; sm.set_shader_parameter("tex", tx)
		pm.material = sm
		var xs: Array = []
		for p in flat[id]:
			var b := Basis(Vector3.UP, PI / 4)
			if int(p.x * 7 + p.z * 3) % 2 == 0: b = b * Basis.from_scale(Vector3(-1, 1, 1))
			xs.append(Transform3D(b, p))
		var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = pm
		mm.instance_count = xs.size()
		for i in xs.size(): mm.set_instance_transform(i, xs[i])
		var mi := MultiMeshInstance3D.new(); mi.multimesh = mm; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		world.add_child(mi)

# 그림 소품: 카메라를 바라보는 세로 판(그림 아래쪽 = 땅). assets/props/<id>.png + data/props.json
const PROP_OF := {"house": "jeju_house", "wall_s": "jeju_wall", "harubang": "harubang", "bangsatap": "bangsatap", "lighthouse": "lighthouse",
	"bongsu": "bongsu", "mound": "tomb_mound", "boat": "teu_boat", "bulteok": "bulteok", "sea_cave": "sea_cave",
	"cave_pillar": "cave_pillar", "cave_stalagmite": "cave_stalagmite", "cave_tidepool": "cave_tidepool", "cave_wreck": "cave_wreck",
	"cave_bones": "cave_bones", "cave_torch": "cave_torch", "cave_exit": "cave_exit", "cave_stairs_down": "cave_stairs_down",
	"cave_stairs_up": "cave_stairs_up", "imugi_altar": "imugi_altar",
	"tree": ["tree_a", "tree_b"], "pine": ["pine_a", "pine_b"], "shrub": ["shrub_a", "shrub_b"], "fern": "fern_a", "rock": ["rock_a", "rock_b", "rock_c"],
	"barrels": ["jars", "mulheobeok"], "crate": ["crate", "logs", "strawstack"], "well": "well", "netrack": "netrack", "basket": "basket", "firepit": "firepit", "lantern": "lantern"}
var _props = null
var _prop_mats := {}
func _props_meta() -> Dictionary:
	if _props == null:
		_props = {}
		if FileAccess.file_exists("res://data/props.json"):
			var all = JSON.parse_string(FileAccess.get_file_as_string("res://data/props.json"))
			for k in all:
				if ResourceLoader.exists("res://assets/props/%s.png" % k): _props[k] = all[k]
	return _props
func _prop_mm(id: String, m: Dictionary, pts: Array, flip: bool, half := 0) -> void:
	var ps: float = float(m.n) * 1.4142 / float(m.w)
	var qw: float = float(m.w) * ps; var qh: float = float(m.h) * ps / 0.866
	# 앞뒤를 가르는 '발밑 점': 집·큰 구조물은 따로 정한 값, 나머지는 놓인 칸의 한가운데(그림 밑변에서 너비의 반만큼 뒤)
	var sb: float = float(SORT_BACK.get(id, maxf(0.0, qw / 2.0 - 0.1))); var vsl: float = 1.0 if id in SORT_V else 0.0
	var tilt := 0.0
	if id == "jeju_wall": sb = qw / 2.0; tilt = 1.0   # 돌담은 점이 아니라 비스듬한 담 줄을 따라
	if m.has("tilt"): sb = float(m.sb); tilt = float(m.tilt)   # 성벽·성문
	var q := _prop_mesh(qw, qh, sb, vsl, half, tilt)
	if not _prop_mats.has(id) and id != "cave_tidepool":   # 리니지식 앞뒤 정렬 + 뒤에 있으면 통째로 비침
		var sm := ShaderMaterial.new(); sm.shader = _seethru_shader()
		sm.set_shader_parameter("tex", load("res://assets/props/%s.png" % id))
		sm.set_shader_parameter("qsize", Vector2(qw, qh))
		sm.set_shader_parameter("sort_back", sb)
		sm.set_shader_parameter("vslope", vsl)
		sm.set_shader_parameter("tilt", tilt); sm.set_shader_parameter("low", 1.0 if id == "jeju_wall" else 0.0)
		_prop_mats[id] = sm; _seethru_mats.append(sm)
	if not _prop_mats.has(id):
		var mt := StandardMaterial3D.new()
		mt.albedo_texture = load("res://assets/props/%s.png" % id)
		mt.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mt.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR; mt.alpha_scissor_threshold = 0.5
		mt.cull_mode = BaseMaterial3D.CULL_DISABLED
		mt.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		_prop_mats[id] = mt
	q.surface_set_material(0, _prop_mats[id])
	var b := Basis(Vector3.UP, PI / 4)
	if flip: b = b * Basis.from_scale(Vector3(-1, 1, 1))
	var push := Vector3(0.7071, 0, 0.7071) * (qw / 2.0)
	var xs: Array = []
	for p in pts: xs.append(Transform3D(b, p + push))
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = q; mm.instance_count = xs.size()
	for i in xs.size(): mm.set_instance_transform(i, xs[i])
	var mmi := MultiMeshInstance3D.new(); mmi.multimesh = mm
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mmi.visibility_range_end = 95.0
	world.add_child(mmi)
	if id in FLAT_PROPS or id.begins_with("c2_crystal"): return
	if id in ["cave_tidepool", "cave_bones", "jeju_house", "choga_b", "choga_c", "store_house", "lighthouse", "bongsu", "bulteok", "tomb_mound", "sea_cave", "cave_exit", "cave_stairs_down", "cave_stairs_up", "imugi_altar", "cave_wreck", "cave_stalagmite", "cave_pillar"]: return   # 그림 안에 땅·그늘이 같이 그려진 것은 따로 그림자 없음
	if id == "jeju_wall": _wall_shadow(pts, flip, half); return
	if m.has("tilt"): return   # 성벽 그림에는 그늘이 같이 그려져 있다
	if id == "netrack": return   # 성긴 그물이 넓은 천처럼 까맣게 깔리지 않게
	# 비친 그림자: 같은 그림을 땅에 눕혀 오른쪽 뒤로 늘임 (해는 왼쪽 앞, 캐릭터와 같은 방향)
	var A = load("res://scripts/actor.gd")
	var cb := Basis(Vector3(0.7071, 0, -0.7071), Vector3(-0.42, 0, -0.3), Vector3(0, 1, 0))   # 물건 그림자: 납작한 띠가 되지 않게 왼쪽 뒤로 넓게
	if flip: cb = Basis(-cb.x, cb.y, cb.z)
	var cxs: Array = []
	for p in pts: cxs.append(Transform3D(cb, p + push + Vector3(0, 0.025, 0)))
	var cm := MultiMesh.new(); cm.transform_format = MultiMesh.TRANSFORM_3D; cm.mesh = q; cm.instance_count = cxs.size()
	for i in cxs.size(): cm.set_instance_transform(i, cxs[i])
	var cmi := MultiMeshInstance3D.new(); cmi.multimesh = cm
	if not _cast_mats.has(id): _cast_mats[id] = A._cast_mat(load("res://assets/props/%s.png" % id))
	cmi.material_override = _cast_mats[id]
	cmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; cmi.visibility_range_end = 95.0
	world.add_child(cmi)

# 리니지처럼 물건마다 '발밑 한 점'으로 앞뒤를 가림. 그림 밑변에서 이만큼 안쪽(칸)이 그 점 — 집은 담장 앞이 아니라 벽 앞
const SORT_BACK := {"c2_shrine": 1.5, "jeju_house": 1.5, "lighthouse": 0.9, "bongsu": 0.7, "bulteok": 0.5, "choga_b": 1.5, "choga_c": 1.5, "store_house": 1.5, "sea_cave": 1.0, "imugi_altar": 0.6, "tomb_mound": 0.4}
# 세운 판(밑변 중심이 원점)을 '땅에 붙는 아랫부분'과 '발밑 점 깊이로 세운 윗부분'으로 나누는 꺾임선에 꼭짓점을 둠
# (꺾임이 삼각형 안에 있으면 깊이가 어긋나 앞사람이 가려짐) — 높이 y의 땅 깊이는 1.5y 줄고, 발밑 점은 0.866·(sb+|x|)
func _prop_mesh(qw: float, qh: float, sb: float, vsl: float, half := 0, tilt := 0.0) -> ArrayMesh:
	var xs := [-qw / 2.0, 0.0, qw / 2.0]
	if half > 0: xs = [0.0, qw / 4.0, qw / 2.0]
	elif half < 0: xs = [-qw / 2.0, -qw / 4.0, 0.0]
	var vs := PackedVector3Array(); var uvs := PackedVector2Array(); var idx := PackedInt32Array()
	for x in xs:
		var yk: float = clampf(0.5774 * (sb + vsl * absf(x) - tilt * x) + 0.03, 0.0, qh)
		for y in [0.0, yk, qh]:
			vs.append(Vector3(x, y, 0)); uvs.append(Vector2(x / qw + 0.5, 1.0 - y / qh))
	for c in 2:
		for r in 2:
			var a := c * 3 + r; var b := a + 1; var d := a + 3; var e := d + 1
			idx.append_array([a, d, b, b, d, e])
	var arr := []; arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = vs; arr[Mesh.ARRAY_TEX_UV] = uvs; arr[Mesh.ARRAY_INDEX] = idx
	var am := ArrayMesh.new(); am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return am

# 돌담 그림자: 담을 따라 끊기지 않고 이어지는 띠 (칸마다 이어 붙는 사변형)
var _wall_sh_mat: ShaderMaterial = null
func _wall_shadow(pts: Array, flip: bool, half: int) -> void:
	if _wall_sh_mat == null:
		var im := Image.create(2, 2, false, Image.FORMAT_RGBA8); im.fill(Color.WHITE)
		_wall_sh_mat = load("res://scripts/actor.gd")._cast_mat(ImageTexture.create_from_image(im))
	var ax := Vector3(0, 0, 1) if flip else Vector3(1, 0, 0)
	var a := -0.5 if half <= 0 else 0.0; var b := 0.5 if half >= 0 else 0.0
	var sv := Vector3(-0.6, 0, -0.43)
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for p in pts:
		var y := Vector3(0, 0.025, 0)
		var c: Array = [p + ax * a + y, p + ax * b + y, p + ax * b + sv + y, p + ax * a + sv + y]
		for i in [0, 1, 2, 0, 2, 3]: st.set_uv(Vector2(0.5, 0.5)); st.add_vertex(c[i])
	var mi := MeshInstance3D.new(); mi.mesh = st.commit(); mi.material_override = _wall_sh_mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; mi.visibility_range_end = 95.0
	world.add_child(mi)

const FLAT_PROPS := ["cave_tidepool", "cave_bones", "c2_shed", "c2_crystal_b"]   # 땅에 깔린 것
const SORT_V := ["c2_shrine", "jeju_house", "choga_b", "choga_c", "store_house", "lighthouse", "bongsu", "bulteok", "tomb_mound", "sea_cave", "imugi_altar"]   # 네모난 터: 앞 두 변(V자)으로 가림
const SEE_THRU := ["tree_a", "tree_b", "pine_a", "pine_b", "jeju_house", "lighthouse", "bongsu", "sea_cave", "bulteok", "cave_pillar", "cave_exit", "cave_stairs_up", "imugi_altar", "cave_wreck"]
var _seethru_mats: Array = []
var _cast_mats := {}
var _seethru_sh: Shader = null
# 주인공을 가린 그림은 통째로 반투명(촘촘한 체크 무늬로 비침) — 리니지처럼
func _seethru_shader() -> Shader:
	if _seethru_sh: return _seethru_sh
	_seethru_sh = Shader.new()
	_seethru_sh.code = """shader_type spatial;
render_mode unshaded, cull_disabled;
uniform sampler2D tex : source_color, filter_linear_mipmap;
uniform vec3 hero_pos = vec3(-999.0);
uniform vec2 qsize = vec2(1.0);
uniform float sort_back = 0.1;
uniform float vslope = 0.0;
uniform float tilt = 0.0;   // 돌담·성벽: 담 줄 기울기
uniform float low = 0.0;    // 낮은 돌담은 비치게 하지 않는다
varying flat float behind;
varying vec2 hs;   // 화면 속 주인공까지 거리
vec2 to_uv(mat4 m, vec3 p, mat4 v, mat4 pr) {
	vec4 c = pr * v * m * vec4(p, 1.0);
	return c.xy / c.w * vec2(0.5, -0.5) + 0.5;
}
const vec3 CV = vec3(0.61237, 0.5, 0.61237);   // 카메라 쪽 방향
void vertex() {
	// 그림은 그대로 보이게 두고, 깊이만 '발밑 한 점' 깊이로 평평하게 (세운 판이면 위쪽이 앞 사람 머리를 가림)
	// 그 점보다 앞쪽 아랫부분은 땅에 붙여 땅에 묻히지 않게
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 sp = (MODEL_MATRIX * vec4(VERTEX.x, 0.0, -sort_back - vslope * abs(VERTEX.x) + tilt * VERTEX.x, 1.0)).xyz;
	vec3 g = w - CV * (w.y / CV.y);
	float d = max(dot(sp, CV), dot(g, CV) + 0.04);
	w += CV * (d - dot(w, CV));
	mat4 im = inverse(MODEL_MATRIX);
	VERTEX = (im * vec4(w, 1.0)).xyz;
	vec3 hl = (im * vec4(hero_pos, 1.0)).xyz;
	behind = low < 0.5 && hl.z < -sort_back - vslope * abs(hl.x) + tilt * hl.x ? 1.0 : 0.0;
	hs = to_uv(mat4(1.0), w, VIEW_MATRIX, PROJECTION_MATRIX) - to_uv(mat4(1.0), hero_pos + vec3(0.0, 0.9, 0.0), VIEW_MATRIX, PROJECTION_MATRIX);
	vec2 a = to_uv(MODEL_MATRIX, vec3(-qsize.x * 0.5, qsize.y * 0.08, 0.0), VIEW_MATRIX, PROJECTION_MATRIX);
	vec2 b = to_uv(MODEL_MATRIX, vec3(qsize.x * 0.5, qsize.y, 0.0), VIEW_MATRIX, PROJECTION_MATRIX);
	if (behind > 0.5) {   // 주인공 몸(허리·가슴·머리 × 왼쪽·가운데·오른쪽) 위에 그림이 실제로 칠해져 있을 때만 비침
		float hit = 0.0;
		for (int i = 0; i < 9; i++) {
			vec3 hp = hero_pos + vec3(0.7071, 0.0, -0.7071) * (float(i % 3) - 1.0) * 0.28 + vec3(0.0, 0.6 + float(i / 3) * 0.5, 0.0);
			vec2 q = to_uv(mat4(1.0), hp, VIEW_MATRIX, PROJECTION_MATRIX);
			vec2 t = vec2((q.x - a.x) / (b.x - a.x), 0.92 * (q.y - b.y) / (a.y - b.y));
			if (t.x > 0.0 && t.x < 1.0 && t.y > 0.0 && t.y < 1.0 && textureLod(tex, t, 0.0).a > 0.5) hit += 1.0;
		}
		behind = hit > 0.5 ? 1.0 : 0.0;
	}
}
void fragment() {
	vec4 c = texture(tex, UV);
	if (c.a < 0.5) discard;
	if (behind > 0.5) {
		ivec2 fp = ivec2(FRAGCOORD.xy);
		if (length(hs * VIEWPORT_SIZE / VIEWPORT_SIZE.y) < 0.17 ? (fp.x % 2 + fp.y % 2 > 0) : ((fp.x + fp.y) % 2 == 0)) discard;
	}
	ALBEDO = c.rgb;
}"""
	return _seethru_sh

func _seethru_update() -> void:
	if _seethru_mats.is_empty() or hero == null or cam == null: return
	for m in _seethru_mats:
		m.set_shader_parameter("hero_pos", hero.global_position)

# 바닥 그림자: 물건·캐릭터 밑에 깔리는 흐린 타원 (종이 붙인 느낌 없애기)
var _shadow_mat: StandardMaterial3D = null
func shadow_mat() -> ShaderMaterial:
	return load("res://scripts/actor.gd")._shadow_mat()
const SHADOW_K := {"tree_a": [0.75, 0.42], "tree_b": [0.75, 0.42], "pine_a": [0.6, 0.35], "pine_b": [0.55, 0.32], "jeju_wall": [1.0, 0.3],
	"jeju_house": [1.1, 0.75], "fern_a": [0.9, 0.5], "shrub_a": [0.95, 0.55], "shrub_b": [0.8, 0.45], "lantern": [0.9, 0.5], "cave_torch": [1.3, 0.7],
	"lighthouse": [0.95, 0.6], "harubang": [0.95, 0.55]}
func _shadow_mm(id: String, n: float, pts: Array, off: Vector3) -> void:
	if id in FLAT_PROPS or id in ["bulteok", "firepit", "tomb_mound"]: return   # 땅에 납작한 것은 그림자 없음
	var k: Array = SHADOW_K.get(id, [0.95, 0.5])
	var pm := PlaneMesh.new(); pm.size = Vector2(n * k[0], n * k[1]); pm.material = shadow_mat()
	var b := Basis(Vector3.UP, PI / 4)   # 화면 가로 방향으로 납작한 타원
	var xs: Array = []
	for p in pts: xs.append(Transform3D(b, p + off + Vector3(0, 0.03, 0)))   # 그림 밑동(화면상 바닥)에 맞춤
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = pm; mm.instance_count = xs.size()
	for i in xs.size(): mm.set_instance_transform(i, xs[i])
	var mmi := MultiMeshInstance3D.new(); mmi.multimesh = mm
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; mmi.visibility_range_end = 95.0
	world.add_child(mmi)

# 제주 소품 (그림 오기 전 임시 모양)
const PRIM_KINDS := ["harubang", "bangsatap", "lighthouse", "bongsu", "mound", "boat", "firepit", "basket"]
func _pm(col: Color, tex := "", emit := false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new(); m.albedo_color = col; m.roughness = 0.9
	if tex != "":
		var p := "res://assets/ph/%s.jpg" % tex
		if ResourceLoader.exists(p): m.albedo_texture = load(p); m.uv1_triplanar = true; m.uv1_scale = Vector3(1.5, 1.5, 1.5)
	if emit: m.emission_enabled = true; m.emission = col; m.emission_energy_multiplier = 2.0
	return m
func _cyl(top: float, bot: float, h: float, y: float, mat: Material, seg := 10) -> Array:
	var c := CylinderMesh.new(); c.top_radius = top; c.bottom_radius = bot; c.height = h; c.radial_segments = seg; c.material = mat
	return [c, Transform3D(Basis(), Vector3(0, y, 0))]
func _prim(k: String) -> Array:
	var basalt := _pm(Color(0.42, 0.4, 0.38), "rock_ground")
	match k:
		"harubang":
			var cap := CapsuleMesh.new(); cap.radius = 0.3; cap.height = 1.1; cap.material = basalt
			var hd := SphereMesh.new(); hd.radius = 0.27; hd.height = 0.66; hd.material = basalt
			return [[cap, Transform3D(Basis(), Vector3(0, 0.55, 0))], [hd, Transform3D(Basis(), Vector3(0, 1.3, 0))], _cyl(0.13, 0.28, 0.26, 1.62, basalt)]
		"bangsatap":
			return [_cyl(0.45, 0.75, 1.1, 0.55, basalt, 8), _cyl(0.18, 0.45, 0.7, 1.45, basalt, 8)]
		"lighthouse":
			var white := _pm(Color(0.95, 0.94, 0.9))
			var red := _pm(Color(0.7, 0.16, 0.12))
			var lamp := _pm(Color(1.0, 0.86, 0.45), "", true)
			return [_cyl(1.0, 1.15, 0.4, 0.2, basalt), _cyl(0.5, 0.75, 3.4, 2.1, white), _cyl(0.4, 0.4, 0.5, 4.05, lamp), _cyl(0.04, 0.58, 0.5, 4.55, red), _cyl(0.62, 0.62, 0.1, 3.8, red)]
		"bongsu":
			return [_cyl(1.0, 1.45, 1.5, 0.75, basalt, 12), _cyl(0.4, 0.5, 0.6, 1.8, basalt, 8)]
		"mound":
			var sm := SphereMesh.new(); sm.radius = 1.05; sm.height = 1.0; sm.is_hemisphere = true; sm.material = _pm(Color(0.42, 0.52, 0.26))
			return [[sm, Transform3D(Basis().scaled(Vector3(1, 0.7, 1)), Vector3.ZERO)]]
		"boat":
			var bx := BoxMesh.new(); bx.size = Vector3(2.8, 0.45, 1.0); bx.material = _pm(Color(0.45, 0.33, 0.22), "oak_wood_planks")
			return [[bx, Transform3D(Basis(Vector3(1, 0, 0), 0.25), Vector3(0, 0.15, 0))]]
		"firepit":
			return [_cyl(0.55, 0.6, 0.22, 0.11, basalt, 10), _cyl(0.05, 0.3, 0.4, 0.3, _pm(Color(1.0, 0.55, 0.2), "", true), 6)]
		"basket":
			return [_cyl(0.35, 0.28, 0.4, 0.2, _pm(Color(0.6, 0.48, 0.3)), 10)]
	return []

func _multimesh(mesh: Mesh, xs: Array, local: Transform3D) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = xs.size()
	for i in xs.size():
		mm.set_instance_transform(i, xs[i] * local)
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.visibility_range_end = 95.0
	world.add_child(mmi)

func _label(text: String, col: Color, h: float, size := 64) -> Label3D:
	var lb := Label3D.new(); lb.layers = TEXT_LAYER
	lb.text = text
	lb.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lb.no_depth_test = true
	lb.render_priority = 20; lb.outline_render_priority = 19   # 글자가 캐릭터·빛 뒤로 숨지 않게
	lb.font_size = 48
	lb.outline_size = 12; lb.outline_modulate = Color(0.04, 0.03, 0.03, 0.8)
	lb.modulate = col
	lb.position = Vector3(0, h, 0)
	lb.pixel_size = LB_PX * (2.0 if size >= 100 else (1.5 if size >= 70 else 1.0))
	lb.font = _pix
	return lb

# 머리 위 이름 높이 (비스듬히 내려다보는 카메라라 높이를 조금 더 준다)
func _head_h(n: Node3D) -> float:
	return (float(n.tall) if "tall" in n else 1.75) / 0.866 + 0.2

func _npcs() -> void:
	for n in map.npcs:
		var node = model(str(n.get("model", "npc_" + str(n.id))))
		if node == null: node = Node3D.new()
		world.add_child(node)
		node.position = Vector3(n.x, 0, n.y)
		node.rotation.y = -PI / 4
		var ap: AnimationPlayer = node.find_child("AnimationPlayer", true, false)
		if ap and ap.has_animation("idle"): ap.play("idle")
		var hh := _head_h(node)
		# 원작처럼 흰 이름 + 하늘색 [직함] 두 줄
		var np: PackedStringArray = str(n.name).rsplit(" ", true, 1)
		if np.size() == 2: node.add_child(_label("[%s]" % np[0], Color(0.5, 0.86, 1.0), hh - 0.02))
		node.add_child(_label(np[np.size() - 1], Color(0.95, 0.94, 0.9), hh + (0.26 if np.size() == 2 else 0.0)))
		var mark := _label("!", Color(1, 0.82, 0.4), hh + 0.72, 110)
		mark.visible = false
		node.add_child(mark)
		npcs.append({"id": n.id, "name": n.name, "gx": int(floor(n.x)), "gy": int(floor(n.y)), "quest": n.quest, "sells": n.sells, "node": node, "mark": mark, "kind": n.get("kind", "")})

func _portals() -> void:
	for p in map.portals:
		var root := Node3D.new()
		root.position = Vector3(p.x, 0, p.y)
		world.add_child(root)
		var mi := MeshInstance3D.new()
		if p.get("nomesh", false) or p.kind == "blocked":   # 막힌 길(나루 등)은 검은 반구 대신 이름표만
			mi.visible = false
		if p.kind == "cave" or p.kind == "blocked":
			var sm := SphereMesh.new(); sm.radius = 1.1; sm.height = 1.6; sm.is_hemisphere = true
			mi.mesh = sm; mi.scale = Vector3(1, 1.2, 0.7)
			var m := StandardMaterial3D.new(); m.albedo_color = Color(0.08, 0.06, 0.05); mi.material_override = m
			mi.position = Vector3(-0.4, 0, -0.4)
		else:
			var tm := TorusMesh.new(); tm.inner_radius = 0.45; tm.outer_radius = 0.6
			mi.mesh = tm
			var m := StandardMaterial3D.new()
			m.albedo_color = Color(0.6, 0.4, 1.0) if p.kind == "down" else Color(1.0, 0.85, 0.5)
			m.emission_enabled = true; m.emission = m.albedo_color; m.emission_energy_multiplier = 1.5
			mi.material_override = m
			mi.position.y = 0.05
		root.add_child(mi)
		root.add_child(_label(p.name, Color(0.9, 0.85, 0.68), 1.8))
		portals.append({"gx": int(floor(p.x)), "gy": int(floor(p.y)), "data": p})

# ---------------- 칸 · 길찾기 ----------------
func _setup_astar() -> void:
	astar = AStarGrid2D.new()
	astar.region = Rect2i(0, 0, W, H)
	astar.cell_size = Vector2(1, 1)
	astar.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	astar.default_compute_heuristic = AStarGrid2D.HEURISTIC_CHEBYSHEV
	astar.default_estimate_heuristic = AStarGrid2D.HEURISTIC_CHEBYSHEV
	astar.update()
	for y in H:
		for x in W:
			if block[y * W + x]: astar.set_point_solid(Vector2i(x, y), true)
	for n in npcs:
		block[n.gy * W + n.gx] = 1
		astar.set_point_solid(Vector2i(n.gx, n.gy), true)

func walkable(x: int, y: int) -> bool:
	return x >= 0 and y >= 0 and x < W and y < H and block[y * W + x] == 0

func in_village(x: int, y: int) -> bool:
	var v = map.village
	return v != null and x >= v.x and x < v.x + v.w and y >= v.y and y < v.y + v.h

func _nearest_free(t: Vector2i) -> Vector2i:
	if walkable(t.x, t.y): return t
	for r in range(1, 5):
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				if walkable(t.x + dx, t.y + dy): return Vector2i(t.x + dx, t.y + dy)
	return Vector2i(-1, -1)

func cheb(ax: int, ay: int, bx: int, by: int) -> int:
	return maxi(absi(ax - bx), absi(ay - by))

func can_step(fx: int, fy: int, dx: int, dy: int, self_mob = null) -> bool:
	var nx := fx + dx; var ny := fy + dy
	if not walkable(nx, ny): return false
	if dx != 0 and dy != 0 and (not walkable(fx + dx, fy) or not walkable(fx, fy + dy)): return false
	if self_mob != null and nx == gx and ny == gy: return false
	var o = occ.get(Vector2i(nx, ny))
	return o == null or o == self_mob

# ======================================================================
# 몬스터
func _rand_in_zone(z: Dictionary, apart := false) -> Vector2i:
	for i in 80:
		var x := int(z.x + randf() * z.w); var y := int(z.y + randf() * z.h)
		if walkable(x, y) and not in_village(x, y) and not occ.has(Vector2i(x, y)) and not (x == gx and y == gy):
			if _avoided(z, x, y): continue
			if apart and i < 60:
				var near := false
				for a in range(-2, 3):
					for b in range(-2, 3): near = near or occ.has(Vector2i(x + a, y + b))
				if near: continue
			return Vector2i(x, y)
	return Vector2i(int(z.x + z.w / 2), int(z.y + z.h / 2))

# 구역 안에서 몬스터를 두지 않는 네모 (하나 또는 여럿)
func _avoided(z: Dictionary, x: int, y: int) -> bool:
	if W * H > 0 and map.id == "tamra":   # 물과 맞닿은 칸: 해안 그림이 들쭉날쭉해 물 위에 선 것처럼 보인다
		for dv in DIRS:
			var i: int = (y + dv.y) * W + x + dv.x
			if i >= 0 and i < tiles.size() and tiles[i] == 0: return true
	var av = z.get("avoid")
	if av == null: return false
	for a in (av if av is Array else [av]):
		if x >= a.x and x < a.x + a.w and y >= a.y and y < a.y + a.h: return true
	return false

# 자기 구역에서 몇 칸 벗어났는지 (안이면 0)
func _zone_out(m: Mob) -> int:
	var z: Dictionary = m.zone
	return maxi(maxi(int(z.x) - m.gx, m.gx - int(z.x + z.w) + 1), maxi(maxi(int(z.y) - m.gy, m.gy - int(z.y + z.h) + 1), 0))

func _spawn_mobs() -> void:
	for z in map.zones:
		for pair in z.mobs:
			for i in int(pair[1]):
				var m := Mob.new()
				m.kind = pair[0]; m.d = G.monsters[m.kind]; m.zone = z
				_respawn(m)
				mobs.append(m)

func _respawn(m: Mob, announce := false) -> void:
	var p := _rand_in_zone(m.zone, m.kind == "scarecrow")
	m.gx = p.x; m.gy = p.y; m.hp = int(m.d.hp); m.alive = true; m.aggro = false; m.stepping = false
	m.wander = randf() * 3.0; m.dir = randf() * TAU
	occ[p] = m
	if m.node: _place_mob(m, Vector2(m.gx + 0.5, m.gy + 0.5)); m.node.visible = true
	if announce and m.d.get("boss", false):
		ui.msg("%s이(가) %s에 나타났습니다!" % [m.d.name, m.zone.name], Color(1, 0.45, 0.35)); sfx("boss")

func _mob_node(m: Mob) -> void:
	var n = load("res://scripts/wisp.gd").new() if m.kind == "dokkaebibul" else model(MOB_MODEL.get(m.kind, ""), MOB_LOOK.get(m.kind, []))
	if n == null:
		var mi := MeshInstance3D.new(); var cm := CapsuleMesh.new(); cm.radius = 0.25; cm.height = 1.0; mi.mesh = cm
		var mt := StandardMaterial3D.new(); mt.albedo_color = Color(m.d.color); mi.material_override = mt; mi.position.y = 0.5
		n = Node3D.new(); n.add_child(mi)
	m.node = n
	world.add_child(n)
	m.anim = n.find_child("AnimationPlayer", true, false)
	if m.anim:
		for a in ["walk", "idle"]:
			if m.anim.has_animation(a): m.anim.get_animation(a).loop_mode = Animation.LOOP_LINEAR
		if m.anim.has_animation("idle"): m.anim.play("idle")
	var h := _head_h(n) + 0.12
	m.label = _label(m.d.name, Color(1, 0.82, 0.4) if m.d.get("boss", false) else Color(0.93, 0.92, 0.88), h, 52)
	m.label.visible = m.d.get("boss", false)
	n.add_child(m.label)
	_place_mob(m, Vector2(m.gx + 0.5, m.gy + 0.5))

func _place_mob(m: Mob, p: Vector2) -> void:
	m.node.position = Vector3(p.x, 0, p.y)
	m.node.rotation.y = -m.dir

func _mob_play(m: Mob, a: String) -> void:
	if m.node and m.node.has_method("play_anim"): m.node.play_anim(a, a in ["attack", "hit"]); return
	if m.anim and m.anim.has_animation(a) and m.anim.current_animation != a: m.anim.play(a, 0.1)

func _update_active() -> void:
	for m in mobs:
		var near: bool = cheb(m.gx, m.gy, gx, gy) <= ACTIVE_R
		if near and m.node == null: _mob_node(m)
		elif not near and m.node != null and cheb(m.gx, m.gy, gx, gy) > ACTIVE_R + 4:
			m.node.queue_free(); m.node = null; m.anim = null; m.label = null
		if m.node: m.node.visible = m.alive

func _mob_think(m: Mob) -> void:
	if m.stepping or m.d.get("passive", false) or dying > 0: return
	var d := cheb(m.gx, m.gy, gx, gy)
	var spd: float = 0.8 / max(0.3, float(m.d.speed))
	var out := _zone_out(m)
	if not m.aggro and m.d.get("aggr", false) and d <= 4 and out == 0 and not in_village(gx, gy) and (m.d.get("boss", false) or _chasers() < CROWD): m.aggro = true
	if m.aggro and (d > 12 or in_village(gx, gy)): m.aggro = false
	if m.aggro and out >= LEASH and d > int(m.d.get("range", 1)): m.aggro = false   # 자기 구역을 벗어나면 쫓기를 그만두고 돌아간다
	if m.aggro:
		var reach := int(m.d.get("range", 1))
		if reach > 1 and d <= reach and m.cd > 0.3 and randf() < 0.3:   # 활 쏘는 적: 나란히 줄 서지 않게 저마다 다른 거리로 흩어진다
			var bv := Vector2i(); var sc := _crowd(m.gx, m.gy, m)
			for dv in DIRS:
				var nd := cheb(m.gx + dv.x, m.gy + dv.y, gx, gy)
				if nd < 2 or nd > reach or not can_step(m.gx, m.gy, dv.x, dv.y, m): continue
				var c := _crowd(m.gx + dv.x, m.gy + dv.y, m)
				if c < sc: sc = c; bv = dv
			if bv != Vector2i(): _mob_step(m, bv, spd); return
		if d <= reach:
			if m.cd <= 0 and not stepping: _mob_attack(m)
			return
		var best := Vector2i(); var bs := 1e9
		for dv in DIRS:
			if not can_step(m.gx, m.gy, dv.x, dv.y, m): continue
			var s := cheb(m.gx + dv.x, m.gy + dv.y, gx, gy) + Vector2(m.gx + dv.x - gx, m.gy + dv.y - gy).length() * 0.01
			if s < bs: bs = s; best = dv
		if bs < d + 0.5: _mob_step(m, best, spd)
	elif out > 0:   # 제 구역으로 돌아가는 길
		var z: Dictionary = m.zone
		var home := Vector2(clampf(m.gx, z.x + 2, z.x + z.w - 3), clampf(m.gy, z.y + 2, z.y + z.h - 3))
		var bd := 1e9; var go := Vector2i()
		for dv in DIRS:
			if not can_step(m.gx, m.gy, dv.x, dv.y, m): continue
			var s := home.distance_to(Vector2(m.gx + dv.x, m.gy + dv.y)) + randf() * 0.8
			if s < bd: bd = s; go = dv
		if bd < 1e9: _mob_step(m, go, spd)
	else:
		m.wander -= 1.0
		if m.wander <= 0:
			m.wander = 1.0 + randf() * 3.0
			var dv: Vector2i = DIRS[randi() % 8]
			var z: Dictionary = m.zone
			var nx := m.gx + dv.x; var ny := m.gy + dv.y
			if nx >= z.x and ny >= z.y and nx < z.x + z.w and ny < z.y + z.h and not in_village(nx, ny) and not _avoided(z, nx, ny) and can_step(m.gx, m.gy, dv.x, dv.y, m):
				_mob_step(m, dv, spd * 1.6)

const CROWD := 4   # 먼저 덤비는 몬스터는 한꺼번에 넷까지 (열댓이 겹쳐 몰려와 꼼짝 못 하는 일 막기). 내가 때린 놈은 그대로 쫓아온다
func _chasers() -> int:
	var n := 0
	for o in mobs:
		if o.aggro and o.alive and o.node: n += 1
	return n

func _wanted_boss(kind: String) -> bool:
	var q = quest_now()
	return q != null and P.qid == q.id and q.goal.get("kind", "") == kind and not quest_ready(q)

func _crowd(x: int, y: int, me: Mob) -> int:   # 둘레 여덟 칸에 붙어 선 몬스터 수
	var n := 0
	for dv in DIRS:
		var o = occ.get(Vector2i(x, y) + dv)
		if o != null and o is Mob and o != me: n += 1
	return n

func _mob_step(m: Mob, dv: Vector2i, dur: float) -> void:
	occ.erase(Vector2i(m.gx, m.gy))
	m.from = Vector2i(m.gx, m.gy); m.gx += dv.x; m.gy += dv.y; m.t = 0.0; m.dur = dur; m.stepping = true
	m.dir = atan2(dv.y, dv.x)
	occ[Vector2i(m.gx, m.gy)] = m

func _mob_attack(m: Mob) -> void:
	m.cd = MOB_CD; m.atk = 0.76; m.dir = atan2(gy - m.gy, gx - m.gx)
	m.strike = float(m.node.hit_at) if m.node and "hit_at" in m.node else 0.23
	_mob_play(m, "attack"); _mob_sfx(m, "a")

func _mob_strike(m: Mob) -> void:   # 때리는 장면이 나오는 순간
	if int(m.d.get("range", 1)) > 1 and m.node and cheb(m.gx, m.gy, gx, gy) > 1: _shoot_arrow(m); return
	_mob_hit(m)

func _shoot_arrow(m: Mob) -> void:   # 활 쏘는 적: 화살이 날아가 닿을 때 맞는다
	sfx("bow", -5.0)
	var a := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = Vector3(0.045, 0.045, 0.85); a.mesh = bm
	var mt := StandardMaterial3D.new(); mt.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; mt.albedo_color = Color(0.86, 0.76, 0.55); a.material_override = mt
	a.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(a)
	var p0: Vector3 = m.node.position + Vector3(0, 1.1, 0); var p1: Vector3 = hero.position + Vector3(0, 0.9, 0)
	a.look_at_from_position(p0, p1, Vector3.UP)
	var tw := create_tween(); tw.tween_property(a, "position", p1, clampf(p0.distance_to(p1) * 0.055, 0.08, 0.35))
	var where: Dictionary = map
	tw.tween_callback(func(): a.queue_free(); if is_same(map, where) and mobs.has(m): _mob_hit(m, true))

func _mob_hit(m: Mob, arrow := false) -> void:
	if dying > 0 or in_village(gx, gy) or cheb(m.gx, m.gy, gx, gy) > int(m.d.get("range", 1)) + 1: return
	var dv := Vector3(gx - m.gx, 0, gy - m.gy).normalized()
	if m.node and "push" in m.node and int(m.d.get("range", 1)) == 1: m.node.push = dv * 0.18
	var chance: float = clamp(0.3 + m.d.lv * 0.04 + player_ac() * 0.035 - P.lv * 0.01, 0.08, 0.95)
	if randf() > chance:
		float_text(hero.position, "MISS", Color(0.6, 0.8, 1)); return
	var dmg := randi_range(int(m.d.dmg[0]), int(m.d.dmg[1]))
	if is_night and m.d.get("undead", false): dmg = int(ceil(dmg * 1.2))
	P.hp -= dmg; hurt = 0.3
	if "push" in hero and atk_anim <= 0: hero.push = dv * 0.12
	if arrow: sfx("arrow_hit", -4.0)
	sfx("hurt", -6.0); _spark(hero.position + Vector3(0, 0.9, 0), Color(0.7, 0.05, 0.04), 6)
	fx("hit", hero.position + Vector3(0, 0.9, 0), 0.9, 0.25, 1.2)
	float_text(hero.position, "-%d" % dmg, Color(1, 0.42, 0.42))
	if P.hp <= 0 and dying <= 0:
		sfx("hero_die", -2.0); dying = 1.8; target = null; dest = Vector2i(-1, -1)
		ui.msg("쓰러졌습니다...", Color(1, 0.42, 0.42))
	ui.update_hud()

# ======================================================================
# 전투 · 성장
func ebless(e) -> int:
	return 1 if e != null and int(e.get("bc", 0)) == 1 else 0

func player_ac() -> int:
	var ac := 10
	for sl in SLOTS:
		var e = P.get(sl)
		if e == null: continue
		var it: Dictionary = G.items[e.id]
		ac -= int(it.get("ac", 0))
		if it.type == "armor": ac -= int(e.en) + ebless(e)
	return ac

func pstr() -> int:
	var v := int(P.str)
	for sl in SLOTS:
		var e = P.get(sl)
		if e != null: v += int(G.items[e.id].get("str", 0))
	return v

func ring_hp(e, sign: int) -> void:
	if e == null: return
	var h := int(G.items[e.id].get("hp", 0)) * sign
	P.mhp += h; P.hp = clamp(P.hp + max(h, 0), 1, P.mhp)

func weight() -> float:
	var w := float(P.gold) / 1000.0   # 엽전 1000닢 = 무게 1 (돈이 모일수록 못 싸우게 되던 것을 줄임)
	for id in P.inv: w += float(G.items[id].get("wt", 1)) * int(P.inv[id])
	for e in P.bag: w += float(G.items[e.id].get("wt", 1))
	for sl in SLOTS:
		var e = P.get(sl)
		if e != null: w += float(G.items[e.id].get("wt", 1))
	return w

func max_weight() -> float:
	return 150.0 + (pstr() + int(P.con)) * 5.0 + (int(P.lv) - 1) * 8.0   # 레벨마다 조금씩 더 들 수 있다

func wpct() -> float:
	return weight() / max_weight()

func slot_for(id: String) -> String:
	var sl: String = G.items[id].slot
	if sl == "ring":
		if P.get("ring1") == null: return "ring1"
		if P.get("ring2") == null: return "ring2"
		return "ring1"
	return sl

func grade_col(_id: String) -> Color:
	return GRADE_COL[0]

func item_label(eq) -> String:
	if eq == null: return "-"
	var nm: String = G.items[eq.id].name
	if not eq.get("idd", true): return nm
	var bc := int(eq.get("bc", 0))
	var pre := "축복받은 " if bc == 1 else ("저주받은 " if bc == -1 else "")
	var en := int(eq.en)
	return pre + (("%+d " % en) if en != 0 else "") + nm

func identify(i: int) -> void:
	if not P.inv.has("identify") or i >= P.bag.size(): return
	var e: Dictionary = P.bag[i]
	if e.get("idd", true): return
	_consume("identify"); e.idd = true
	var bc := int(e.get("bc", 0))
	sfx("ench_ok" if bc == 1 else ("ench_fail" if bc == -1 else "paper"), -4.0)
	ui.msg("%s — %s" % [item_label(e), "축복이 깃든 물건입니다!" if bc == 1 else ("저주가 서린 물건입니다..." if bc == -1 else "평범한 물건입니다.")],
		Color(0.55, 0.85, 1) if bc == 1 else (Color(1, 0.42, 0.42) if bc == -1 else Color(0.92, 0.9, 0.85)))
	save()

func uncurse() -> void:
	if not P.inv.has("uncurse"): return
	var n := 0
	for sl in SLOTS:
		var e = P.get(sl)
		if e != null and int(e.get("bc", 0)) == -1: e.bc = 0; e.idd = true; n += 1
	if n == 0: ui.msg("저주받은 물건을 걸치고 있지 않습니다."); return
	_consume("uncurse"); sfx("ench_ok", -3.0); _flash(Color(0.9, 0.9, 1.0))
	ui.msg("몸을 옥죄던 기운이 사라집니다.", Color(0.55, 0.85, 1)); save()

func need_exp() -> int:
	var t: Array = G.expTable
	return int(t[P.lv]) if P.lv < t.size() else 999999999

func _player_attack(m: Mob) -> void:
	# 칼을 들고 → 멈칫 → 내려치는 순간(HIT_AT)에 소리·데미지·피격이 한꺼번에 터진다
	var sp := 1.0 / 0.78 if P.haste > 0 else 1.0
	cd = ATK_CD / sp; atk_anim = 0.78 / sp; face = atan2(m.gy - gy, m.gx - gx)
	if "atk_speed" in hero: hero.atk_speed = sp
	_play("attack", true)
	hit_m = m; hit_t = HIT_AT / sp; swung = false

func _player_strike(m: Mob) -> void:
	if not m.alive or not mobs.has(m) or cheb(m.gx, m.gy, gx, gy) > 2: return
	var dv := Vector3(m.gx - gx, 0, m.gy - gy).normalized()
	if "push" in hero: hero.push = dv * 0.2
	var chance: float = clamp(0.4 + P.lv * 0.02 + (P.dex - 10) * 0.02 + m.d.ac * 0.035 - m.d.lv * 0.025 + int(P.wpn.en) * 0.02, 0.15, 0.95)
	if randf() > chance:
		float_text(_over(m), "MISS", Color(0.8, 0.8, 0.8)); sfx("miss", -4.0); return
	var w: Dictionary = G.items[P.wpn.id]
	var dmg := randi_range(int(w.dmg[0]), int(w.dmg[1])) + int(P.wpn.en) + ebless(P.wpn) + int((pstr() - 12) / 2)
	var undead: bool = m.d.get("undead", false)
	if w.get("silver", false) and undead: dmg += randi_range(1, 20)
	if undead: dmg += int(w.get("undead", 0))
	var crit := randf() < 0.08 + int(P.wpn.en) * 0.01
	if crit: dmg = int(dmg * 1.6) + 2
	dmg = max(1, dmg)
	m.hp -= dmg
	if not m.d.get("passive", false): m.aggro = true
	if m.node:
		float_text(_over(m), ("%d!" % dmg) if crit else str(dmg), Color(1, 0.85, 0.3) if crit else Color.WHITE, crit)
		_spark(m.node.position + Vector3(0, 0.6, 0), Color(0.95, 0.93, 0.8) if undead or m.kind in ["scarecrow", "seokjangseung"] else Color(0.7, 0.05, 0.04), 14 if crit else 8)
		fx("fire_burst" if crit else "hit", m.node.position + Vector3(0, 0.7, 0), 1.3 if crit else 0.7, 0.35 if crit else 0.2, 1.25)
		sfx(HIT_SND.get(m.kind, "hit"), -5.0 if crit else 0.0)
		if crit: sfx("crit", -1.0)
		shake = maxf(shake, 0.3 if crit else 0.1)
		if "push" in m.node: m.node.push = dv * (0.42 if crit else 0.26)
		if m.atk <= 0: m.atk = 0.3; _mob_play(m, "hit")
	if m.hp <= 0: _kill(m)

func _kill(m: Mob) -> void:
	m.strike = -1.0; m.alive = false; m.dead = float(m.d.get("respawn", 20))
	_mob_sfx(m, "d")
	occ.erase(Vector2i(m.gx, m.gy))
	if target == m: target = null
	if m.node and (m.node.has_method("play_anim") or (m.anim and m.anim.has_animation("death"))):
		_mob_play(m, "death")
		var n := m.node
		get_tree().create_timer(2.6).timeout.connect(func(): if is_instance_valid(n) and not m.alive: n.visible = false)   # 리니지처럼 쓰러진 채 잠시 남음
	elif m.node: m.node.visible = false
	gain_exp(int(ceil(float(m.d.exp) * float(B.exp))))
	P.law = min(32767, int(P.law) + int(m.d.lv))
	for dr in m.d.drops:
		if randf() < float(dr[1]) * float(B.drop):
			var n := 1
			if dr.size() > 2: n = randi_range(int(dr[2][0]), int(dr[2][1]))
			if dr[0] == "yeopjeon": n = max(1, int(n * float(B.gold)))
			var dv: Vector2i = ([Vector2i.ZERO] + DIRS)[randi() % 9]
			var p := Vector2i(m.gx, m.gy) + dv
			if not walkable(p.x, p.y): p = Vector2i(m.gx, m.gy)
			_add_drop(dr[0], n, p, m.d.name)
	if m.d.get("boss", false): ui.msg("%s을(를) 쓰러뜨렸습니다!" % m.d.name, Color(1, 0.82, 0.4))
	P.kills = int(P.get("kills", 0)) + 1
	quest_progress(m.kind)

func gain_exp(n: int) -> void:
	P.exp += n
	var C: Dictionary = G.classes.mugwan
	while P.exp >= need_exp():
		P.exp -= need_exp(); P.lv += 1
		var hp := randi_range(int(C.hpLv[0]), int(C.hpLv[1])) + int((P.con - 12) / 2)
		var mp := randi_range(int(C.mpLv[0]), int(C.mpLv[1]))
		P.mhp += hp; P.mmp += mp; P.hp = min(P.mhp, P.hp + hp); P.mp = min(P.mmp, P.mp + mp)
		ui.msg("레벨 %d 달성! 최대 체력 +%d" % [P.lv, hp], Color(1, 0.82, 0.4))
		float_text(hero.position, "LEVEL UP", Color(1, 0.82, 0.4), true)
		fx("levelup", hero.position + Vector3(0, 1.3, 0), 2.8, 1.3, 1.1); fx("magic_circle", hero.position, 2.4, 1.3, 1.1, true)
		sfx("levelup"); _flash(Color(1, 0.85, 0.4), true)
		if P.lv % 5 == 0:
			P.str += 1; ui.msg("힘이 1 올랐습니다.", Color(1, 0.82, 0.4))
	ui.update_hud(); ui.update_quest()

func _player_die() -> void:
	dying = 0.0
	if P.lv >= 10:
		var lose := int(need_exp() * 0.05); P.exp = max(0, P.exp - lose)
		ui.msg("경험치 %d 손실" % lose, Color(1, 0.42, 0.42))
	# 성향이 낮을수록 죽을 때 소지품을 떨어뜨리기 쉽다
	var law := int(P.law)
	var ch := 0.3 if law < 300 else (0.1 if law < 2000 else 0.03)
	if P.bag.size() > 0 and randf() < ch:
		var k: int = randi() % P.bag.size()
		var it: Dictionary = P.bag[k]; P.bag.remove_at(k)
		ui.msg("%s을(를) 떨어뜨렸습니다." % G.items[it.id].name, Color(1, 0.42, 0.42))
		if P.map == "tamra": _add_drop(it.id, 1, Vector2i(gx, gy), "", it)
	P.hp = int(ceil(P.mhp * 0.5))
	P.deaths = int(P.get("deaths", 0)) + 1
	paused = true; fallen = true
	ui.show_death(); save()

func revive() -> void:
	paused = false; fallen = false
	ui.msg("마을에서 깨어납니다.", Color(1, 0.42, 0.42))
	go_home(); save()

var _home = null
func home_pos() -> Dictionary:
	if _home == null:
		var m = JSON.parse_string(FileAccess.get_file_as_string("res://data/map_tamra.json"))
		_home = m.spawn if m.spawn != null else {"x": 128.5, "y": 169.5}
	return _home

func sail_to(p: Vector2) -> void:   # 사공의 배: 같은 섬 안 바닷가로
	gx = int(p.x); gy = int(p.y); stepping = false; path = []; dest = Vector2i(-1, -1); target = null; pick = null
	for r in 6:   # 누가 서 있으면 옆 칸
		if walkable(gx, gy) and not occ.has(Vector2i(gx, gy)): break
		gx += 1
	_place_hero(Vector2(gx + 0.5, gy + 0.5)); _follow(); _update_active(); ui.update_hud(); save()

func go_home() -> void:
	if P.map == "tamra":   # 같은 섬이면 바닥 아이템은 그대로 둔다
		var hp := home_pos(); gx = int(hp.x); gy = int(hp.y); stepping = false; path = []; dest = Vector2i(-1, -1); target = null; pick = null
		_place_hero(Vector2(gx + 0.5, gy + 0.5)); _follow(); _update_active()
	else:
		var hp2 := home_pos(); enter_map("tamra", Vector2(hp2.x, hp2.y))
	ui.update_hud()

# ---------------- 드롭 ----------------
# 바닥 아이템 크기(칸): 그림의 긴 쪽 기준. 주인공 키가 2칸
const DROP_SIZE := {"gold": 0.34, "weapon": 0.52, "armor": 0.42, "acc": 0.38}
const COIN_R := 3.0          # 엽전은 이만큼(칸) 가까이 가면 저절로 주워진다
var _drop_tex := {}          # id → 여백을 잘라 낸 그림
var _drop_mats := {}
var _drop_glow := {}
func _drop_glow_mat(c: Color) -> ShaderMaterial:
	if _drop_glow.has(c): return _drop_glow[c]
	var sh := Shader.new()
	sh.code = """shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled;
uniform vec3 col : source_color;
void fragment() {
	float d = length(UV - 0.5) * 2.0;
	ALBEDO = col; ALPHA = pow(clamp(1.0 - d, 0.0, 1.0), 1.4) * (0.6 + 0.15 * sin(TIME * 3.0));
}"""
	var m := ShaderMaterial.new(); m.shader = sh; m.set_shader_parameter("col", Vector3(c.r, c.g, c.b)); _drop_glow[c] = m
	return m

func _drop_icon(id: String, c: Color, size: float) -> MeshInstance3D:
	if not _drop_tex.has(id):
		var im: Image = (ui.icon_tex(id) as Texture2D).get_image()
		if im.is_compressed(): im.decompress()
		im.convert(Image.FORMAT_RGBA8)
		var r := im.get_used_rect(); var cut := im.get_region(r); var pad := 8   # 테두리 자리
		var big := Image.create(r.size.x + pad * 2, r.size.y + pad * 2, false, Image.FORMAT_RGBA8)
		big.blit_rect(cut, Rect2i(Vector2i.ZERO, r.size), Vector2i(pad, pad)); big.generate_mipmaps()
		_drop_tex[id] = ImageTexture.create_from_image(big)
	var tx: ImageTexture = _drop_tex[id]
	var k := id + str(c)
	if not _drop_mats.has(k):
		var sh := Shader.new()
		var code := """shader_type spatial;
render_mode unshaded, cull_disabled;
uniform sampler2D tex : source_color, filter_linear_mipmap;
uniform vec3 rim : source_color;
uniform vec2 rw;
uniform vec3 tone = vec3(1.0);
void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0] * length(MODEL_MATRIX[0]), INV_VIEW_MATRIX[1] * length(MODEL_MATRIX[1]), INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	MODELVIEW_MATRIX[3].z += 0.45;   // 풀·꽃에 묻히지 않게 살짝 앞으로
}
void fragment() {
	vec4 t = texture(tex, UV);
	float o = 0.0; float o2 = 0.0;
	for (int i = 0; i < 12; i++) {
		float a = float(i) * 0.5236; vec2 v = vec2(cos(a), sin(a)) * rw;
		o = max(o, texture(tex, UV + v * 0.5).a); o2 = max(o2, texture(tex, UV + v).a);
	}
	if (max(t.a, o2) < 0.5) discard;
	// 화면 색 보정(_grade)이 채도·밝기를 낮추므로 그만큼 미리 올려 둔다. 둘레는 검은 선 + 밝은 선
	float l = dot(t.rgb, vec3(0.299, 0.587, 0.114));
	vec3 c = max(mix(vec3(l), t.rgb, 1.7), vec3(0.0)) * 2.0 * tone + 0.03;
	if (t.a < 0.5) c = o > 0.5 ? vec3(0.01) : rim * 2.4;
	ALBEDO = c;
}"""
		sh.code = code
		var sh2 := Shader.new()   # 풀·소품에 가려도 반쯤 비쳐 보이게 한 번 더
		sh2.code = code.replace("unshaded, cull_disabled", "unshaded, cull_disabled, depth_test_disabled, depth_draw_never").replace("	ALBEDO = c;", "	ALBEDO = c; ALPHA = 0.55;")
		var m := ShaderMaterial.new(); m.shader = sh; m.set_shader_parameter("tex", tx); m.set_shader_parameter("rim", Vector3(c.r, c.g, c.b).lerp(Vector3.ONE, 0.15))
		var ppu := float(maxi(tx.get_width(), tx.get_height()) - 16) / size   # 1칸에 그림 점 몇 개
		m.set_shader_parameter("rw", Vector2(minf(0.044 * ppu, 8.0) / tx.get_width(), minf(0.044 * ppu, 8.0) / tx.get_height()))
		if id == "yeopjeon": m.set_shader_parameter("tone", Vector3(1.35, 0.92, 0.22))   # 엽전은 금빛으로
		var m2 := ShaderMaterial.new(); m2.shader = sh2; m2.set_shader_parameter("tone", Vector3(1.35, 0.92, 0.22) if id == "yeopjeon" else Vector3.ONE); m2.set_shader_parameter("tex", tx); m2.set_shader_parameter("rim", m.get_shader_parameter("rim")); m2.set_shader_parameter("rw", m.get_shader_parameter("rw"))
		m.next_pass = m2
		_drop_mats[k] = m
	var q := QuadMesh.new(); q.size = Vector2(tx.get_width(), tx.get_height()) * size / float(maxi(tx.get_width(), tx.get_height()) - 16)
	q.material = _drop_mats[k]
	var mi := MeshInstance3D.new(); mi.mesh = q; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi

# 엽전 자동 줍기: 가까이 가면 짜르릉 소리와 함께 위로 튀어 오르며 +액수가 뜬다
func _auto_coins() -> void:
	if dying > 0: return
	var sum := 0
	for i in range(drops.size() - 1, -1, -1):
		var d: Dictionary = drops[i]
		if d.id != "yeopjeon" or float(B.drop_life) - d.t < 0.45: continue   # 떨어지는 모습은 보여 주고
		var off: Vector3 = d.node.position - hero.position
		if Vector2(off.x, off.z).length() > COIN_R + 0.2: continue
		P.gold += d.n; sum += d.n
		_coin_pop(d.node.position, d.n)
		d.node.queue_free(); drops.remove_at(i)
	if sum > 0: sfx("coin_up", -5.0); _drop_labels(); ui.update_hud(); ui.refresh()

func _coin_pop(at: Vector3, n: int) -> void:
	fx("sparkle", at + Vector3(0, 0.5, 0), 0.6, 0.45, 1.5, false, Color(2.2, 1.5, 0.3, 0.95))
	for k in clampi(1 + n / 40, 1, 4):
		var c := _drop_icon("yeopjeon", Color(1.0, 0.82, 0.35), DROP_SIZE.gold); world.add_child(c)
		c.position = at + Vector3(0, 0.2, 0)
		var side := cam.global_basis.x * ((k % 2) * 2 - 1) * 0.16 * ceilf(k / 2.0)
		var tw := create_tween(); tw.bind_node(c)
		if k > 0: c.visible = false; tw.tween_interval(0.05 * k); tw.tween_callback(func(): c.visible = true)
		tw.tween_property(c, "position", at + side + Vector3(0, 1.75, 0), 0.34).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_method(func(a: float): c.scale.x = maxf(0.12, absf(cos(a))), 0.0, TAU * 1.5, 0.42)   # 뱅글뱅글
		tw.tween_property(c, "scale", Vector3(0.05, 0.05, 0.05), 0.12)
		tw.tween_callback(c.queue_free)
	float_text(at + Vector3(0, 0.1, 0), "+%d" % n, Color(1.0, 0.84, 0.3))

func _add_drop(id: String, n: int, p: Vector2i, src := "", inst = null) -> void:
	var it: Dictionary = G.items[id]
	if it.has("slot") and inst == null:   # 장비는 미확인으로 떨어진다
		inst = mk(id, false)
		var r := randf()
		if r < float(B.bless): inst.bc = 1
		elif r < float(B.bless) + float(B.curse):
			inst.bc = -1
			if it.type != "acc": inst.en = -randi_range(1, 2)
	var grade := int(it.get("grade", 0))
	var root := Node3D.new()
	root.position = Vector3(p.x + 0.5 + randf_range(-0.15, 0.15), 0.0, p.y + 0.5 + randf_range(-0.15, 0.15))
	var gold: bool = it.type == "gold"
	var gc: Color = Color(1.0, 0.82, 0.35) if gold else GRADE_COL[grade]
	# 바닥에 은은한 빛 (등급 색) + 밝은 테두리를 두른 작은 그림
	var gm := PlaneMesh.new(); gm.size = Vector2(1.15, 0.8) * (0.8 if gold else 1.0); gm.material = _drop_glow_mat(gc)
	var gl := MeshInstance3D.new(); gl.mesh = gm; gl.rotation.y = PI / 4; gl.position.y = 0.035; gl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(gl)
	var ic := _drop_icon(id, gc, DROP_SIZE.get(it.type, 0.38))
	root.add_child(ic)
	var hop := create_tween(); ic.position.y = 0.25   # 톡 튀어 올랐다가 떨어짐
	hop.tween_property(ic, "position:y", 0.95, 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	hop.tween_property(ic, "position:y", 0.2, 0.2).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	hop.bind_node(ic)
	var txt: String = ("엽전 (%d)" % n) if it.type == "gold" else (it.name + (" (%d)" % n if n > 1 else ""))
	var lb := _label(txt, GRADE_COL[grade], 0.45, 50)
	lb.outline_size = 14; lb.outline_modulate = Color(0, 0, 0, 1)
	root.add_child(lb)
	if grade >= 2:   # 귀한 물건: 알림·소리만 (리니지엔 빛기둥 없음)
		ui.msg(("%s이(가) %s을(를) 떨어뜨렸습니다!" % [src, it.name]) if src != "" else ("%s이(가) 떨어졌습니다!" % it.name), GRADE_COL[grade])
		sfx("rare")
	world.add_child(root)
	fx("sparkle", root.position + Vector3(0, 0.4, 0), 0.7, 0.5, 1.4)   # 떨어질 때 한 번 반짝
	drops.append({"id": id, "n": n, "gx": p.x, "gy": p.y, "node": root, "t": float(B.drop_life), "inst": inst, "lb": lb, "w": _pix.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 48).x * LB_PX + 0.1})
	_drop_labels()

# 바닥 물건 이름이 서로 겹치면 위로 한 줄씩 쌓는다 (화면 기준 좌표로 비교)
func _drop_labels() -> void:
	var rt := cam.global_basis.x; var up := cam.global_basis.y
	var ds := drops.duplicate()
	ds.sort_custom(func(a, b): return a.node.position.dot(up) < b.node.position.dot(up))
	var placed := []
	for d in ds:
		var u: float = d.node.position.dot(rt); var v: float = d.node.position.dot(up); var h := 0.62
		for k in 12:
			var hit := false
			for q in placed:
				if absf(q[0] - u) < (q[2] + d.w) * 0.5 and absf(q[1] - (v + h * up.y)) < 0.25: hit = true; break
			if not hit: break
			h += 0.08
		placed.append([u, v + h * up.y, d.w]); d.lb.position.y = h

func pick_near() -> void:
	var d = near_drop()
	if d != null: pick = d; target = null; talk_to = null; dest = Vector2i(-1, -1)

func near_drop(r := 4):
	var best = null; var bd := r + 1
	for d in drops:
		if d.id == "yeopjeon": continue   # 엽전은 저절로 주워진다
		var c := cheb(d.gx, d.gy, gx, gy)
		if c < bd: bd = c; best = d
	return best

# 이름 색: 나보다 많이 센 상대는 주황·빨강
func danger_col(m: Mob) -> Color:
	var df := int(m.d.lv) - int(P.lv)
	return Color(1, 0.35, 0.3) if df >= 6 else (Color(1, 0.7, 0.35) if df >= 3 else Color.WHITE)

# 지금 할 일이 있는 자리: {"p": 칸, "name": 이름, "in": 이미 와 있음} — 없으면 null
func quest_spot():
	var q = quest_now()
	if q == null: return null
	if P.qid != q.id or quest_ready(q):
		for n in npcs:
			if n.quest: return {"p": Vector2(n.gx + 0.5, n.gy + 0.5), "name": n.name, "in": cheb(n.gx, n.gy, gx, gy) <= 3}
		return _portal_spot(["up"])
	if q.goal.has("map"):
		if map.id == q.goal.map: return {"p": Vector2(gx, gy), "name": map.name, "in": true}
		return _portal_spot(["up"] if map.id == "cave2" else ["cave", "down"])
	var kinds: Array = q.goal.get("src", [q.goal.get("kind", "")])
	var best = null; var bd := 1e9
	for z in map.zones:
		for pr in z.mobs:
			if not pr[0] in kinds: continue
			if z.all or _zone_name() == z.name: return {"p": Vector2(gx, gy), "name": z.name, "in": true}
			var c := Vector2(clampf(gx, z.x + z.w * 0.3, z.x + z.w * 0.7), clampf(gy, z.y + z.h * 0.3, z.y + z.h * 0.7))
			var dd := c.distance_to(Vector2(gx, gy))
			if dd < bd: bd = dd; best = {"p": c, "name": z.name, "in": false}
	return best if best != null else _portal_spot(["cave", "down"])

func _portal_spot(kinds: Array):
	for p in portals:
		if p.data.kind in kinds: return {"p": Vector2(p.gx + 0.5, p.gy + 0.5), "name": p.data.name, "in": cheb(p.gx, p.gy, gx, gy) <= 3}
	return null

func _take(d: Dictionary) -> void:
	# 바닥 아이템 줍기 (직접 눌러서 다가가야 한다)
	var it: Dictionary = G.items[d.id]
	var add: float = d.n / 1000.0 if it.type == "gold" else float(it.get("wt", 1)) * d.n
	if weight() + add > max_weight():
		ui.msg("더 이상 들 수 없습니다. (무게 초과)", Color(1, 0.6, 0.4)); return
	if it.type == "gold":
		P.gold += d.n; ui.msg("엽전 (%d)을 얻었습니다." % d.n, Color(1, 0.95, 0.6)); sfx("coin")
	elif it.has("slot"):
		P.bag.append(d.inst if d.inst != null else mk(d.id)); ui.msg("%s을(를) 얻었습니다." % it.name, Color(1, 0.95, 0.6)); sfx("pickup")
	else:
		P.inv[d.id] = int(P.inv.get(d.id, 0)) + d.n
		ui.msg("%s%s을(를) 얻었습니다." % [it.name, (" (%d)" % d.n) if d.n > 1 else ""], Color(1, 0.95, 0.6)); sfx("pickup")
		var qi = quest_now()
		if qi != null and P.qid == qi.id and qi.goal.get("item", "") == d.id:
			if quest_ready(qi) and int(P.inv[d.id]) - d.n < int(qi.goal.n): ui.msg("[%s] 완료! 길잡이 복실에게 돌아가세요." % qi.hud, Color(0.6, 1, 0.93))
			ui.update_quest()
	d.node.queue_free(); drops.erase(d); _drop_labels()
	ui.update_hud(); ui.refresh()

# 소지품에서 발밑에 내려놓기 (다시 주울 수 있음)
func drop_inv(id: String, n: int) -> void:
	n = mini(n, int(P.inv.get(id, 0)))
	if n <= 0: return
	P.inv[id] = int(P.inv[id]) - n
	if int(P.inv[id]) <= 0: P.inv.erase(id)
	_add_drop(id, n, Vector2i(gx, gy)); sfx("pickup")
	ui.msg("%s%s을(를) 내려놓았습니다." % [G.items[id].name, (" (%d)" % n) if n > 1 else ""])
	save()

func drop_bag(i: int) -> void:
	var e: Dictionary = P.bag[i]; P.bag.remove_at(i)
	_add_drop(e.id, 1, Vector2i(gx, gy), "", e); sfx("pickup")
	ui.msg("%s을(를) 내려놓았습니다." % item_label(e))
	save()

# ---------------- 효과 ----------------
func _spark(pos: Vector3, col: Color, n := 8) -> void:
	var p := CPUParticles3D.new()
	p.one_shot = true; p.amount = n; p.lifetime = 0.45; p.explosiveness = 1.0
	var q := QuadMesh.new(); q.size = Vector2(0.07, 0.07)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.albedo_color = col
	q.material = m; p.mesh = q
	p.direction = Vector3(0, 1, 0); p.spread = 75.0
	p.initial_velocity_min = 1.5; p.initial_velocity_max = 3.2
	p.gravity = Vector3(0, -9, 0)
	p.scale_amount_min = 0.6; p.scale_amount_max = 1.4
	p.position = pos
	add_child(p); p.emitting = true
	get_tree().create_timer(1.2).timeout.connect(p.queue_free)

func _flash(col: Color, pillar := false) -> void:
	var l := OmniLight3D.new(); l.light_color = col; l.light_energy = 5.0; l.omni_range = 4.5
	l.position = hero.position + Vector3(0, 1.0, 0); add_child(l)
	var tw := l.create_tween(); tw.tween_property(l, "light_energy", 0.0, 0.8); tw.tween_callback(l.queue_free)
	_spark(hero.position + Vector3(0, 1.0, 0), col, 22)
	if pillar:
		var pm := MeshInstance3D.new(); var cy := CylinderMesh.new()
		cy.top_radius = 0.35; cy.bottom_radius = 0.55; cy.height = 5.0; pm.mesh = cy
		var psh := Shader.new()   # 옆선이 종이처럼 또렷하지 않게 가장자리와 위쪽이 번지는 빛
		psh.code = "shader_type spatial;\nrender_mode unshaded, blend_add, cull_back, depth_draw_never, shadows_disabled;\nuniform vec3 c; uniform float a = 0.6;\nvarying float hy;\nvoid vertex() { hy = VERTEX.y / 5.0 + 0.5; }\nvoid fragment() { ALBEDO = c; ALPHA = a * pow(clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.2) * (1.0 - smoothstep(0.35, 1.0, hy)); }"
		var mt := ShaderMaterial.new(); mt.shader = psh; mt.set_shader_parameter("c", Vector3(col.r, col.g, col.b)); mt.set_shader_parameter("a", 0.6)
		pm.material_override = mt; pm.position = hero.position + Vector3(0, 2.5, 0); add_child(pm)
		var t2 := pm.create_tween(); t2.tween_property(mt, "shader_parameter/a", 0.0, 1.4); t2.tween_callback(pm.queue_free)

# ---------------- 아이템 ----------------
func _consume(id: String) -> void:
	P.inv[id] = int(P.inv[id]) - 1
	if P.inv[id] <= 0: P.inv.erase(id)

func use_potion() -> void:
	var order := ["potion_l", "potion_m", "potion_s"] if P.hp < P.mhp * 0.4 else ["potion_s", "potion_m", "potion_l"]
	for id in order:
		if P.inv.has(id): use_item(id); return
	ui.msg("회복탕이 없습니다.")

func use_item(id: String) -> void:
	if not P.inv.has(id) or dying > 0 or P.hp <= 0: return   # 쓰러지는 중에는 못 씀
	var it: Dictionary = G.items[id]
	match it.type:
		"potion":
			if P.hp >= P.mhp: ui.msg("체력이 가득합니다."); return
			_consume(id)
			var h := int(it.heal); P.hp = min(P.mhp, P.hp + h)
			float_text(hero.position, "+%d" % h, Color(0.48, 0.96, 0.6)); sfx("potion")
			fx("heal", hero.position + Vector3(0, 1.0, 0), 2.0, 0.9, 1.1)
		"food":
			if float(P.get("food", 100.0)) >= 100.0: ui.msg("배가 부릅니다."); return
			_consume(id); P.food = minf(100.0, float(P.get("food", 100.0)) + float(it.food))
			ui.msg("%s을(를) 먹었습니다. (포만감 %d%%)" % [it.name, int(P.food)], Color(0.85, 1, 0.75)); sfx("eat", -3.0)
		"haste":
			_consume(id); P.haste = float(it.dur)
			ui.msg("몸이 가벼워지는 것을 느낍니다. (가속)", Color(0.5, 1, 0.5)); sfx("potion")
			_spark(hero.position + Vector3(0, 0.8, 0), Color(0.3, 1, 0.3), 14)
		"teleport":
			_consume(id); teleport()
		"uncurse":
			uncurse()
		"return":
			use_return(); return
	ui.update_hud()

func teleport() -> void:
	for i in 300:
		var x := randi_range(4, W - 5); var y := randi_range(4, H - 5)
		if walkable(x, y) and not in_village(x, y) and not occ.has(Vector2i(x, y)):
			sfx("teleport"); _spark(hero.position + Vector3(0, 0.8, 0), Color(0.6, 0.7, 1), 18)
			fx("teleport", hero.position + Vector3(0, 1.0, 0), 2.2, 0.8, 1.1)
			gx = x; gy = y; stepping = false; path = []; dest = Vector2i(-1, -1); target = null; pick = null
			_place_hero(Vector2(x + 0.5, y + 0.5)); _follow(); _update_active()
			fx("teleport", hero.position + Vector3(0, 1.0, 0), 2.2, 0.8, 1.1)
			ui.msg("순간이동 부적이 타오르며 몸이 사라집니다.", Color(0.7, 0.8, 1)); return

func use_return() -> void:
	if not P.inv.has("return_tal"): ui.msg("귀환 부적이 없습니다."); return
	_consume("return_tal"); sfx("teleport")
	go_home(); ui.msg("귀환 부적을 태워 마을로 돌아왔습니다."); save()
	fx("teleport", hero.position + Vector3(0, 1.0, 0), 2.2, 0.8, 1.1)

func enchant(slot: String, bless := false) -> void:
	var eq = P.get(slot)
	if eq == null: return
	var it: Dictionary = G.items[eq.id]
	if it.type == "acc": ui.msg("장신구는 강화할 수 없습니다."); return
	var key := ("bless_" if bless else "ench_") + ("wpn" if slot == "wpn" else "arm")
	if not P.inv.has(key): ui.msg("%s이(가) 없습니다." % G.items[key].name); return
	_consume(key)
	var nm := item_label(eq)
	var safe := int(it.safe) + ebless(eq)
	var add := randi_range(1, 3) if bless else 1
	if int(eq.en) < safe or randf() < max(0.1, 0.34 - (int(eq.en) - safe) * 0.06):
		if int(eq.en) >= safe: add = 1
		eq.en = int(eq.en) + add; eq.idd = true
		ui.msg("%s이(가) 한 순간 %s 빛납니다." % [nm, "파랗게" if add == 1 else "눈부시게 파랗게"], Color(0.4, 0.8, 1))
		sfx("ench_ok"); _flash(Color(0.35, 0.6, 1.0), add > 1)
		if int(eq.en) >= 7:
			ui.msg("★ %s 탄생! ★" % item_label(eq), Color(1, 0.8, 0.35)); sfx("rare", -2.0)
	else:
		ui.msg("%s이(가) 강렬하게 빛나더니 증발했습니다." % nm, Color(1, 0.42, 0.42))
		sfx("ench_fail"); _flash(Color(1.0, 0.3, 0.2))
		P[slot] = mk("wood_sword") if slot == "wpn" else (mk("cloth_armor") if slot == "arm" else null)
	ui.update_hud(); save()

# ---------------- 퀘스트 ----------------
func quest_now():
	# 마지막으로 끝낸 일 다음 것 (업데이트로 앞쪽에 새 부탁이 끼어도 되돌아가지 않게)
	var last := -1
	for i in G.quests.size():
		if G.quests[i].id in P.qdone: last = i
	return G.quests[last + 1] if last + 1 < G.quests.size() else null

func quest_count(q) -> int:
	return mini(int(P.inv.get(q.goal.item, 0)), int(q.goal.n)) if q.goal.has("item") else int(P.qcnt)

func quest_ready(q) -> bool:
	if P.qid != q.id: return false
	if q.goal.has("level"): return P.lv >= q.goal.level
	return quest_count(q) >= int(q.goal.n)

func quest_progress(kind: String) -> void:
	var q = quest_now()
	if q == null or P.qid != q.id: return
	if q.goal.has("map"):   # 그곳의 몬스터면 무엇이든
		if map.id != q.goal.map: return
	elif not q.goal.has("kind") or q.goal.kind != kind: return
	if P.qcnt >= int(q.goal.n): return
	P.qcnt += 1
	if P.qcnt == int(q.goal.n): ui.msg("[%s] 완료! 길잡이 복실에게 돌아가세요." % q.hud, Color(0.6, 1, 0.93))
	ui.update_quest()

# ======================================================================
# 주인공
func _hero_node() -> void:
	hero = model("hero")
	if hero == null:
		hero = MeshInstance3D.new()
		var cm := CapsuleMesh.new(); cm.height = 1.6; cm.radius = 0.25
		(hero as MeshInstance3D).mesh = cm
	add_child(hero)
	hero_anim = hero.find_child("AnimationPlayer", true, false)
	if hero_anim and hero_anim.has_animation("walk"): hero_anim.get_animation("walk").loop_mode = Animation.LOOP_LINEAR
	tap_mark = MeshInstance3D.new()
	var tm := TorusMesh.new(); tm.inner_radius = 0.38; tm.outer_radius = 0.46; tm.rings = 24
	tap_mark.mesh = tm
	var tmm := StandardMaterial3D.new(); tmm.albedo_color = Color(1, 0.88, 0.45); tmm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	tmm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	tap_mark.material_override = tmm
	tap_mark.visible = false
	add_child(tap_mark)
	ring = MeshInstance3D.new()
	var rt := TorusMesh.new(); rt.inner_radius = 0.5; rt.outer_radius = 0.58; rt.rings = 32
	ring.mesh = rt
	var rm := StandardMaterial3D.new(); rm.albedo_color = Color(1, 0.82, 0.4); rm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ring.material_override = rm
	ring.visible = false
	add_child(ring)

func _play(a: String, restart := false) -> void:
	if hero.has_method("play_anim"): hero.play_anim(a, restart); return
	if hero_anim == null or not hero_anim.has_animation(a): return
	if restart or hero_anim.current_animation != a: hero_anim.play(a, 0.1)

func _place_hero(p: Vector2) -> void:
	hero.position = Vector3(p.x, 0, p.y)
	hero.rotation.y = -face

func _follow() -> void:
	var t := hero.position
	cam.position = t + Vector3(1, 0.8165, 1).normalized() * 60.0
	cam.look_at(t, Vector3.UP)
	if text_cam:
		var ws := get_window().size
		if text_vp.size != ws: text_vp.size = ws
		text_cam.projection = cam.projection; text_cam.keep_aspect = cam.keep_aspect; text_cam.size = cam.size; text_cam.v_offset = cam.v_offset; text_cam.h_offset = cam.h_offset; text_cam.far = cam.far
		text_cam.global_transform = cam.global_transform
	if shake > 0: cam.position += Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)) * shake * 0.35
	torch.position = t + Vector3(0, 2.5, 0)

# ---------------- 입력 ----------------
func _unhandled_input(e: InputEvent) -> void:
	if paused: return
	if e is InputEventJoypadButton and e.pressed:
		match e.button_index:
			JOY_BUTTON_A: attack_button()
			JOY_BUTTON_X: pick_near()
			JOY_BUTTON_Y: ui.open_bag()
			JOY_BUTTON_B: ui.go_back()
			JOY_BUTTON_START: ui.open_menu()
	if e is InputEventScreenTouch:
		if not e.pressed and e.index != _hold_idx: return
		_hold_idx = e.index
		holding = e.pressed and _ground_touch
		hold_pos = e.position
		if e.pressed: _tap(e.position)
	elif e is InputEventScreenDrag and e.index == _hold_idx:
		hold_pos = e.position

# ---------------- 이동 컨트롤러 (화면 스틱 · 게임패드 · WASD) ----------------
const STICK_DIRS := [Vector2i(1, -1), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 1), Vector2i(-1, 1), Vector2i(-1, 0), Vector2i(-1, -1), Vector2i(0, -1)]   # 화면 오른쪽부터 시계 방향
var _hold_idx := 0
var stick := Vector2.ZERO        # 화면 스틱이 가리키는 쪽 (길이 0~1)
var _stick_off := Vector2.ZERO   # 공격을 누른 순간의 스틱 방향: 그대로 밀고 있는 동안은 싸움이 먼저
func stick_vec() -> Vector2:
	if stick.length() > 0.28: return stick
	for id in Input.get_connected_joypads():
		var v := Vector2(Input.get_joy_axis(id, JOY_AXIS_LEFT_X), Input.get_joy_axis(id, JOY_AXIS_LEFT_Y))
		if v.length() > 0.35: return v
		v = Vector2(int(Input.is_joy_button_pressed(id, JOY_BUTTON_DPAD_RIGHT)) - int(Input.is_joy_button_pressed(id, JOY_BUTTON_DPAD_LEFT)),
			int(Input.is_joy_button_pressed(id, JOY_BUTTON_DPAD_DOWN)) - int(Input.is_joy_button_pressed(id, JOY_BUTTON_DPAD_UP)))
		if v != Vector2.ZERO: return v
	return Vector2(int(Input.is_physical_key_pressed(KEY_D)) - int(Input.is_physical_key_pressed(KEY_A)), int(Input.is_physical_key_pressed(KEY_S)) - int(Input.is_physical_key_pressed(KEY_W)))

func _stick_move() -> bool:
	var v := stick_vec()
	if v == Vector2.ZERO: _stick_off = Vector2.ZERO; return false
	if _stick_off != Vector2.ZERO:
		if target != null and absf(v.angle_to(_stick_off)) < 0.9: return false
		_stick_off = Vector2.ZERO
	holding = false; target = null; pick = null; talk_to = null; dest = Vector2i(-1, -1); path = []
	var a := v.angle() / (PI / 4); var i := roundi(a); var side := 1 if a >= i else -1
	for k in [0, side, -side]:   # 막혔으면 담을 따라 미끄러지듯
		var dv: Vector2i = STICK_DIRS[posmod(i + k, 8)]
		if can_step(gx, gy, dv.x, dv.y):
			step_from = Vector2i(gx, gy); face = atan2(dv.y, dv.x)
			gx += dv.x; gy += dv.y; step_t = 0.0; stepping = true; _step_sfx()
			return true
	var f: Vector2i = STICK_DIRS[posmod(i, 8)]; face = atan2(f.y, f.x)
	return true

var _ground_touch := false
func _tap(sp: Vector2) -> void:
	_ground_touch = false
	# NPC · 몬스터를 눌렀는지 (화면에서 가까운 것)
	var best = null; var bd := 70.0
	for n in npcs:   # NPC는 몸 크기만큼만 (둘레 땅을 눌러 지나갈 수 있게)
		var ft := cam.unproject_position(n.node.position); var hd := cam.unproject_position(n.node.position + Vector3(0, 1.8, 0))
		if absf(sp.x - ft.x) > 30.0 or sp.y > ft.y + 6.0 or sp.y < hd.y - 8.0: continue
		var s := (ft + hd) * 0.5
		if s.distance_to(sp) < bd: bd = s.distance_to(sp); best = n
	for m in mobs:
		if not m.alive or m.node == null: continue
		var s := cam.unproject_position(m.node.position + Vector3(0, 0.6, 0))
		if s.distance_to(sp) < bd: bd = s.distance_to(sp); best = m
	var bdrop = null; var dd := 46.0
	for d in drops:
		var s2 := cam.unproject_position(d.node.position + Vector3(0, 0.25, 0))
		if s2.distance_to(sp) < dd: dd = s2.distance_to(sp); bdrop = d
	if bdrop != null and (best == null or dd < bd):
		pick = bdrop; target = null; talk_to = null; dest = Vector2i(-1, -1); return
	pick = null
	if best is Mob:
		target = best; talk_to = null; dest = Vector2i(-1, -1); return
	if best is Dictionary:
		talk_to = best; target = null; dest = Vector2i(-1, -1); return
	_ground_touch = true; holding = true
	target = null; talk_to = null
	_set_dest(sp, true)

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
		dest = t; path = []
	if mark:
		tap_mark.position = Vector3(t.x + 0.5, 0.03, t.y + 0.5)
		tap_mark.visible = true
		tap_t = 0.6

func attack_button() -> void:
	for n in npcs:
		if cheb(n.gx, n.gy, gx, gy) <= 1:
			ui.open_npc(n); return
	if target == null or not target.alive: target = _nearest_mob(8)
	if target == null: ui.msg("주변에 대상이 없습니다.")
	else: dest = Vector2i(-1, -1); pick = null; talk_to = null; _stick_off = stick_vec()

func _nearest_mob(r: int):
	var best = null; var bd := r + 1
	for m in mobs:
		if not m.alive: continue
		var d := cheb(m.gx, m.gy, gx, gy)
		if d < bd: bd = d; best = m
	return best

# ======================================================================
func _process(dt: float) -> void:
	_follow()
	_seethru_update()
	_light_update(dt)
	if paused: return
	P.play = float(P.get("play", 0.0)) + dt
	cd = max(0.0, cd - dt); atk_anim = max(0.0, atk_anim - dt); hurt = max(0.0, hurt - dt)
	if tap_t > 0:
		tap_t -= dt
		(tap_mark.material_override as StandardMaterial3D).albedo_color.a = clamp(tap_t / 0.6, 0, 1)
		if tap_t <= 0: tap_mark.visible = false
	if dying > 0:
		hit_t = -1.0; dying -= dt
		_play("death")
		if dying <= 0: _player_die()
		return
	if hit_t >= 0.0:
		hit_t -= dt
		if not swung and hit_t <= 0.07: swung = true; sfx("swing", -3.0, 0.05)
		if hit_t < 0.0:
			var hm = hit_m; hit_m = null; hit_t = -1.0
			if hm: _player_strike(hm)
	# 주인공 이동
	if stepping:
		step_t += dt
		var k: float = clamp(step_t / (STEP_TIME * (0.72 if P.haste > 0 else 1.0)), 0.0, 1.0)
		_place_hero(Vector2(step_from).lerp(Vector2(gx, gy), k) + Vector2(0.5, 0.5))
		if k >= 1.0:
			stepping = false
			_arrived()
	if not stepping:
		if not _stick_move():
			if holding and _ground_touch: _set_dest(hold_pos, false)
			_think()
	if atk_anim <= 0:
		if stepping: _play("walk")
		elif hurt > 0: _play("hit")
		else: _play("idle")
	hero.rotation.y = -face
	# 포만감: 45초에 1%씩 줄고(싸우는 중엔 조금 더), 0이면 자연 회복이 멈춘다 (리니지 포만도)
	var f0 := float(P.get("food", 100.0))
	P.food = maxf(0.0, f0 - dt / 45.0 * (1.5 if target != null else 1.0))
	if f0 > 20.0 and P.food <= 20.0: ui.msg("배가 고픕니다. 무언가 먹어야겠습니다.", Color(1, 0.8, 0.4))
	if f0 > 0.0 and P.food <= 0.0: ui.msg("너무 배가 고파 기운이 회복되지 않습니다.", Color(1, 0.42, 0.42))
	if int(f0) != int(P.food): ui.update_hud()
	# 자연 회복
	regen += dt
	if regen > (2.0 if in_village(gx, gy) else 6.0):
		regen = 0.0
		if wpct() < 0.5 and float(P.food) > 0.0:   # 짐이 절반을 넘거나 굶으면 회복이 멈춘다
			if not stepping and P.hp < P.mhp: P.hp = min(P.mhp, P.hp + 1 + int(P.lv / 4)); ui.update_hud()
			if P.mp < P.mmp: P.mp += 1
	# 몬스터
	think_t += dt
	var think := think_t >= 0.25
	if think: think_t = 0.0
	active_t += dt
	if active_t > 0.5:
		active_t = 0.0; _update_active()
		ui.update_buff(P.haste)
		_daynight(); _ambience()
		ui.update_map_dot()
		var want := "cave" if map.type == "cave" else ("village" if in_village(gx, gy) else "field")
		for m in mobs:   # 보스가 나를 노리고 가까이 있으면 보스 음악
			if m.alive and m.aggro and m.d.get("boss", false) and cheb(m.gx, m.gy, gx, gy) <= 14: want = "boss"; break
		if music_lock == "" and want != cur_bgm: _play_bgm(want)
	if P.haste > 0:
		P.haste -= dt
		if P.haste <= 0: P.haste = 0.0; ui.msg("가속 효과가 사라졌습니다.", Color(0.7, 0.7, 0.7)); ui.update_buff(0.0)
	shake = max(0.0, shake - dt)
	P.clock = float(P.clock) + dt
	for m in mobs:
		if not m.alive:
			m.dead -= dt
			if m.dead > 4.0 and m.d.get("boss", false) and _wanted_boss(m.kind): m.dead = 4.0   # 부탁받은 두목이 이미 쓰러져 있으면 기다리지 않게
			if m.dead <= 0: _respawn(m, true)
			continue
		m.cd = max(0.0, m.cd - dt); m.atk = max(0.0, m.atk - dt)
		if m.strike >= 0.0:
			m.strike -= dt
			if m.strike < 0.0: m.strike = -1.0; _mob_strike(m)
		if m.stepping:
			m.t += dt
			var k: float = clamp(m.t / m.dur, 0.0, 1.0)
			if m.node: _place_mob(m, Vector2(m.from).lerp(Vector2(m.gx, m.gy), k) + Vector2(0.5, 0.5))
			if k >= 1.0: m.stepping = false
		elif m.node:
			_place_mob(m, Vector2(m.gx + 0.5, m.gy + 0.5))
		if m.node and m.atk <= 0: _mob_play(m, "walk" if m.stepping else "idle")
		if m.node and "veil_to" in m.node and m.node.tall >= 2.2:
			var fr: int = (m.gx + m.gy) - (gx + gy)
			m.node.veil_to = 0.66 if fr > 0 and fr <= 4 and absi((m.gx - m.gy) - (gx - gy)) <= 2 else 1.0
		if think and m.node: _mob_think(m)
		if m.label:
			m.label.visible = m.d.get("boss", false) or m == target
			if m == target: m.label.modulate = danger_col(m)
	# 대상 표시
	ring.visible = target != null and target.node != null
	if ring.visible: ring.position = target.node.position + Vector3(0, 0.04, 0)
	for dr in drops:
		dr.t -= dt
	for i in range(drops.size() - 1, -1, -1):
		if drops[i].t <= 0: drops[i].node.queue_free(); drops.remove_at(i); _drop_labels()
	_auto_coins()
	_update_npc_marks()
	ui.follow_world()
	ui.update_zone(_zone_name())
	save_t += dt
	if save_t > 10.0: save_t = 0.0; save()

func _daynight() -> void:
	# 하루 = day_len초, 끝의 night_part만큼이 밤
	var ph := fmod(float(P.clock), float(B.day_len)) / float(B.day_len)
	var ns := 1.0 - float(B.night_part)
	var k: float = clamp((ph - ns) / 0.04, 0.0, 1.0) * clamp((1.0 - ph) / 0.04, 0.0, 1.0)
	var night := ph >= ns
	if night != is_night:
		is_night = night
		ui.msg("밤이 되었습니다. 어둠 속 망자들이 사나워집니다." if night else "날이 밝았습니다.", Color(0.7, 0.75, 1.0) if night else Color(1, 0.95, 0.7))
	night_k = k
	if map.type == "cave": return
	pass   # 밤 어둠은 화면 빛 처리(_light_update)에서 한꺼번에

# 단축칸에 올린 회복약이 떨어지면 가진 다른 회복약이 그 칸을 대신한다
func hot_id(i: int) -> String:
	var id: String = P.hot[i]
	if id.begins_with("potion_") and not P.inv.has(id):
		for o in ["potion_s", "potion_m", "potion_l"]:
			if P.inv.has(o) and not o in P.hot: return o
	return id

# 처음 얻은 소모품은 빈 단축칸에 저절로 올라간다 (한 번만 — 바꿔 놓은 것은 건드리지 않음)
func auto_hot() -> void:
	var seen: Dictionary = P.get("hotseen", {})
	for id in P.inv:
		if seen.has(id) or not G.items[id].type in ["potion", "food", "haste", "teleport", "return"]: continue
		seen[id] = true
		if id in P.hot or G.items[id].type == "food" and "jumeokbap" in P.hot and int(P.inv.get("jumeokbap", 0)) > 0: continue
		var e: int = P.hot.find("")
		if e >= 0: P.hot[e] = id
	P.hotseen = seen

func use_hot(i: int) -> void:
	var id := hot_id(i)
	if id == "": return
	if not P.inv.has(id): ui.msg("%s이(가) 없습니다." % G.items[id].name); return
	use_item(id)

func _arrived() -> void:
	for p in portals:
		if p.gx == gx and p.gy == gy:
			var d: Dictionary = p.data
			if d.kind == "blocked":
				if "q12" in P.qdone: ui.msg("사공 덕배에게 말을 걸면 배를 띄워 줍니다.", Color(0.7, 0.7, 0.8))
				else: ui.msg(d.msg, Color(0.7, 0.7, 0.8))
				dest = Vector2i(-1, -1)
			else:
				_travel(d)
			return

func _travel(d: Dictionary) -> void:
	var from: String = map.id
	var to: String = d.to
	if from != to: sfx("gate", -3.0)
	var tx := float(d.get("tx", 0)); var ty := float(d.get("ty", 0))
	var pos := Vector2(tx, ty)
	if tx <= 0:
		var dm = JSON.parse_string(FileAccess.get_file_as_string("res://data/map_%s.json" % to))
		pos = Vector2(dm.w / 2.0, dm.h / 2.0)
		for q in dm.portals:
			if q.get("to", "") == from: pos = Vector2(q.x + 1.0, q.y + 1.0)
	enter_map(to, pos)
	ui.msg("%s에 들어섰습니다." % map.name, Color(1, 0.82, 0.4))
	save()

func _think() -> void:
	if pick != null:
		if not drops.has(pick): pick = null; return
		if cheb(pick.gx, pick.gy, gx, gy) <= 1:
			face = atan2(pick.gy - gy, pick.gx - gx) if (pick.gx != gx or pick.gy != gy) else face
			_take(pick); pick = null; return
		_step_toward(Vector2i(pick.gx, pick.gy), false)
		if not stepping: pick = null
		return
	if talk_to != null:
		var n = talk_to
		if cheb(n.gx, n.gy, gx, gy) <= 1:
			talk_to = null; face = atan2(n.gy - gy, n.gx - gx); ui.open_npc(n); return
		_step_toward(Vector2i(n.gx, n.gy), true)
		return
	if target != null:
		var m: Mob = target
		if not m.alive: target = null; return
		if cheb(m.gx, m.gy, gx, gy) <= 1:
			if cd <= 0 and not m.stepping:
				if wpct() >= 0.82:
					cd = 2.0; ui.msg("짐이 너무 무거워 싸울 수 없습니다.", Color(1, 0.6, 0.4))
				else: _player_attack(m)
			return
		_step_toward(Vector2i(m.gx, m.gy), true)
		return
	if dest.x < 0 or (dest.x == gx and dest.y == gy):
		if not holding: dest = Vector2i(-1, -1)
		return
	_step_toward(dest, false)

func _path_around(g: Vector2i) -> Array:
	var shut: Array = []
	for c in occ:
		if c != g and cheb(c.x, c.y, gx, gy) <= 12 and not astar.is_point_solid(c): astar.set_point_solid(c, true); shut.append(c)
	var p: Array = astar.get_id_path(Vector2i(gx, gy), g) if not astar.is_point_solid(g) else []
	for c in shut: astar.set_point_solid(c, false)
	return p

func _step_toward(goal: Vector2i, near: bool) -> void:
	var g := goal
	if near:   # 대상 옆 칸으로
		var best := Vector2i(-1, -1); var bd := 1e9
		for dv in DIRS:
			var c: Vector2i = goal + dv
			if walkable(c.x, c.y) and (not occ.has(c) or (c.x == gx and c.y == gy)):
				var dd := Vector2(c - Vector2i(gx, gy)).length()
				if dd < bd: bd = dd; best = c
		if best.x < 0: return
		g = best
	if g == Vector2i(gx, gy): return
	if path.is_empty() or Vector2i(path[0]) != Vector2i(gx, gy) or Vector2i(path[path.size() - 1]) != g:
		path = astar.get_id_path(Vector2i(gx, gy), g) if not astar.is_point_solid(g) else []
		if path.size() < 2:
			path = []
			if not near: dest = Vector2i(-1, -1)
			return
	var nx := Vector2i(path[1])
	var dv := nx - Vector2i(gx, gy)
	if not can_step(gx, gy, dv.x, dv.y):
		path = _path_around(g)   # 몬스터가 막으면 그 칸들을 피해 돌아가는 길을 찾는다 (옆으로 비켰다 되돌아오기를 되풀이하지 않게)
		if path.size() < 2: path = []; return
		dv = Vector2i(path[1]) - Vector2i(gx, gy)
		if not can_step(gx, gy, dv.x, dv.y): path = []; return
		path.remove_at(0)
	else:
		path.remove_at(0)
	step_from = Vector2i(gx, gy)
	face = atan2(dv.y, dv.x)
	gx += dv.x; gy += dv.y
	step_t = 0.0
	stepping = true; _step_sfx()

func _update_npc_marks() -> void:
	var q = quest_now()
	for n in npcs:
		if n.quest:
			n.mark.visible = q != null and (P.qid != q.id or quest_ready(q))
			n.mark.text = "?" if P.qid != "" else "!"

func _zone_name() -> String:
	if in_village(gx, gy): return "%s (안전지대)" % map.village.get("name", "마을")
	for z in map.zones:
		if not z.all and gx >= z.x and gx < z.x + z.w and gy >= z.y and gy < z.y + z.h: return z.name
	return map.name

# ---------------- 효과 그림 (GPT 한 장 + 코드로 커지기·사라지기) ----------------
var _fx_tex := {}
func fx(id: String, at: Vector3, h: float, dur := 0.5, grow := 1.3, flat := false, tint := Color(1, 1, 1, 0.95)) -> void:
	if not _fx_tex.has(id): _fx_tex[id] = load("res://assets/fx/%s.png" % id)
	var tx: Texture2D = _fx_tex[id]
	if tx == null: return
	var sp := Sprite3D.new(); sp.texture = tx
	sp.pixel_size = h / float(tx.get_height())
	sp.shaded = false; sp.double_sided = true; sp.no_depth_test = not flat
	sp.alpha_cut = SpriteBase3D.ALPHA_CUT_DISABLED
	if flat:   # 땅에 눕힌 마법진
		sp.pixel_size = h / float(tx.get_width())
		sp.rotation = Vector3(-PI / 2, PI / 4, 0)
		at.y = 0.03
	else:
		sp.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		sp.centered = true
	sp.render_priority = 5
	sp.position = at
	sp.modulate = tint
	world.add_child(sp)
	var tw := create_tween()
	sp.scale = Vector3.ONE * 0.6
	tw.tween_property(sp, "scale", Vector3.ONE * grow, dur).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(sp, "modulate:a", 0.0, dur).set_delay(dur * 0.45)
	if flat: tw.parallel().tween_property(sp, "rotation:y", PI / 4 + 1.2, dur)
	tw.tween_callback(sp.queue_free)

# ---------------- 떠오르는 숫자 ----------------
func _over(m: Mob) -> Vector3:   # 몬스터 이름 바로 위 (숫자가 이름과 겹쳐 안 읽히지 않게)
	if m.node == null: return hero.position
	return m.node.position + Vector3(0, (m.label.position.y if m.label else 1.8) + 0.34 - 1.8, 0)

func float_text(at: Vector3, text: String, col: Color, big := false) -> void:
	var lb := _label(text, col, 1.8, 104 if big else 72)
	lb.position = at + Vector3(0, 1.8, 0)
	add_child(lb)
	var tw := create_tween()
	tw.tween_property(lb, "position:y", lb.position.y + 0.8, 0.9)
	tw.parallel().tween_property(lb, "modulate:a", 0.0, 0.45).set_delay(0.45)
	tw.parallel().tween_property(lb, "outline_modulate:a", 0.0, 0.45).set_delay(0.45)   # 테두리만 검게 남지 않게 같이 흐려짐
	tw.tween_callback(lb.queue_free)

func start_game() -> void:
	paused = false
	ui.hud.visible = true
	ui.update_hud(); ui.update_quest()

# ---------------- 빌드 확인용 캡처 ----------------
func _screenshot() -> void:
	P = new_player("길동")
	var hp := home_pos()
	enter_map("tamra", Vector2(hp.x, hp.y))
	start_game()
	var args := OS.get_cmdline_user_args()
	var out: String = args[args.find("--screenshot") + 1] if args.find("--screenshot") + 1 < args.size() else "user://shot.png"
	P.clock = float(B.day_len) * 0.2
	for i in 8: await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png(out)
	print("shot: saved ", out)
	# 섬 전체 지도
	var big := Control.new(); big.set_anchors_preset(Control.PRESET_FULL_RECT); ui.add_child(big)
	var bg := ColorRect.new(); bg.color = Color(0.2, 0.17, 0.13); bg.set_anchors_preset(Control.PRESET_FULL_RECT); big.add_child(bg)
	var vs: Vector2 = get_viewport().get_visible_rect().size
	var S: float = vs.y - 20.0
	var tr := TextureRect.new(); tr.texture = ui.map_tex.texture; tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.size = Vector2(S, S); tr.position = Vector2((vs.x - S) / 2, 10); big.add_child(tr)
	for l in map.get("labels", []):
		var lb := Label.new(); lb.text = l[0]
		lb.add_theme_font_size_override("font_size", 17); lb.add_theme_color_override("font_color", Color(0.25, 0.12, 0.06))
		lb.add_theme_color_override("font_outline_color", Color(0.95, 0.9, 0.75)); lb.add_theme_constant_override("outline_size", 6)
		big.add_child(lb); lb.position = tr.position + Vector2(l[1], l[2]) * S / W - Vector2(30, 12)
	for i in 4: await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png(out.replace(".png", "_map.png"))
	big.queue_free()
	var spots := [["village2", 101, 197], ["fields", 128, 152], ["gotjawal", 120, 66], ["seobin", 47, 146], ["hill", 64, 88],
		["biyang", 203, 59], ["tombs", 186, 146], ["jinteo", 180, 196], ["udobong", 206, 216], ["cave", 193, 230]]
	if "--uionly" in args: spots = []
	if "--newart" in args: spots = [["v1", 90, 198], ["v2", 80, 204], ["v3", 100, 200], ["boat", 93, 226], ["field", 130, 150], ["canola", 143, 146], ["forest", 120, 66], ["v4", 63, 84], ["cave", 20, 21, "cave1"], ["cave2", 13, 75, "cave1"]]
	if "--overlap" in args: spots = [["h_front", 88.6, 190.6], ["h_behind", 80.5, 182.5], ["h_side_l", 81.0, 190.5], ["gotjawal", 120, 66], ["gotjawal2", 118, 70], ["village2", 101, 197], ["cave1a", 20, 21, "cave1"], ["bongsu", 225, 59]]
	if "--cave" in args: spots = [["cave1a", 20, 21, "cave1"], ["cave1b", 13, 75, "cave1"], ["cave2a", 18, 21, "cave2"], ["cave2b", 95, 41, "cave2"]]
	for sp in spots:
		enter_map(sp[3] if sp.size() > 3 else "tamra", Vector2(sp[1] + 0.5, sp[2] + 0.5))
		for i in 10: await get_tree().process_frame
		get_viewport().get_texture().get_image().save_png(out.replace(".png", "_%s.png" % sp[0]))
		print("shot: ", sp[0])
	if "--overlap" in args: get_tree().quit(); return
	if "--newart" in args:
		for i in 12: P.bag.append(mk("hwando"))
		ui.open_store({"name": "창고지기 막동", "kind": "store"}, 0); P.haste = 90.0; ui.update_buff(90.0)
		fx("levelup", hero.position + Vector3(0, 1.3, 0), 2.8, 3.0, 1.1); fx("magic_circle", hero.position, 2.4, 3.0, 1.1, true)
		for i in 8: await get_tree().process_frame
		get_viewport().get_texture().get_image().save_png(out.replace(".png", "_ui.png"))
		ui.close_panel(); ui.open_shop({"name": "상인 순덕", "sells": ["potion_s", "return_tal", "hwando", "tugu", "leather"]}, 1)
		fx("heal", hero.position + Vector3(0, 1.0, 0), 2.0, 3.0, 1.1)
		for i in 8: await get_tree().process_frame
		get_viewport().get_texture().get_image().save_png(out.replace(".png", "_shop.png"))
		get_tree().quit(); return
	if spots.size() > 2 and spots[0][0] == "village2":   # 밤 마을
		P.clock = float(B.day_len) * 0.97; enter_map("tamra", Vector2(90.5, 198.5))
		for i in 10: await get_tree().process_frame
		get_viewport().get_texture().get_image().save_png(out.replace(".png", "_night.png"))
		P.clock = float(B.day_len) * 0.2; _daynight()
	var hp2 := home_pos(); enter_map("tamra", Vector2(hp2.x, hp2.y))
	P.bag.append(mk("hwando")); P.bag.append(mk("dok_ring")); P.store = [mk("iron_armor")]
	ui.open_store({"name": "창고지기 막동", "kind": "store"})
	for i in 4: await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png(out.replace(".png", "_store.png"))
	ui.close_panel()
	P.wpn = mk("hwando"); P.helm = mk("tugu"); P.arm = mk("leather"); P.ring1 = mk("str_ring")
	P.inv["potion_s"] = 12; P.inv["return_tal"] = 3; P.inv["identify"] = 2
	ui.open_bag()
	for i in 4: await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png(out.replace(".png", "_bag.png"))
	ui.close_panel()
	ui.open_menu()
	for i in 4: await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png(out.replace(".png", "_menu.png"))
	ui.close_menu()
	ui.show_death()
	for i in 4: await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png(out.replace(".png", "_death.png"))
	ui.last_modal.queue_free()
	ui.show_intro()
	for i in 300: await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png(out.replace(".png", "_intro.png"))
	ui.last_modal.queue_free()
	P.kills = 1342; P.play = 9000.0; P.lv = 21
	ui.show_ending()
	for i in 300: await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png(out.replace(".png", "_ending.png"))
	ui.last_modal.queue_free()
	ui.show_title()
	for i in 4: await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png(out.replace(".png", "_title.png"))
	ui.show_create()
	for i in 4: await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png(out.replace(".png", "_create.png"))
	get_tree().quit()
