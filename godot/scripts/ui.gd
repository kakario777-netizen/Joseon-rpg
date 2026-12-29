extends CanvasLayer
# 탐라도 화면 UI — 상태창 · 버튼 · 기록 · 가방 · 상점 · 대화 · 시작/캐릭터 생성

var main
var P: Dictionary:
	get: return main.P
var G: Dictionary:
	get: return main.G

const GOLD := Color(0.95, 0.8, 0.45)
const INK := Color(0.07, 0.055, 0.045, 0.92)
var serif: Font
var pix9: Font
var pix11: Font
var root: Control
var hud: Control
var name_lb: Label
var hp_bar: ProgressBar
var mp_bar: ProgressBar
var exp_bar: ProgressBar
var hp_lb: Label
var mp_lb: Label
var exp_lb: Label
var gold_lb: Label
var zone_lb: Label
var quest_lb: Label
var log_box: VBoxContainer
var pot_btn: Button
var ret_btn: Button
var panel: Control = null
var _zone := ""

func _ready() -> void:
	serif = load("res://assets/fonts/serif.otf")
	pix9 = load("res://assets/fonts/Galmuri9.ttf"); pix11 = load("res://assets/fonts/Galmuri11.ttf")
	root = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	_build_hud()

# ---------------- 꾸밈 (리니지풍 그림 UI: assets/ui) ----------------
var _tx := {}
func T(n: String) -> Texture2D:
	if not _tx.has(n):
		var p := "res://assets/ui/%s.png" % n
		if not ResourceLoader.exists(p): p = "res://assets/ui/%s.jpg" % n
		_tx[n] = load(p) if ResourceLoader.exists(p) else null
	return _tx[n]

func sbt(n: String, ml: int, mt: int, cl: int, ct: int, mod := Color.WHITE) -> StyleBox:
	if T(n) == null: return box()
	var s := StyleBoxTexture.new(); s.texture = T(n)
	s.texture_margin_left = ml; s.texture_margin_right = ml; s.texture_margin_top = mt; s.texture_margin_bottom = mt
	s.content_margin_left = cl; s.content_margin_right = cl; s.content_margin_top = ct; s.content_margin_bottom = ct
	s.modulate_color = mod
	return s

func win_style() -> StyleBox:
	var s := sbt("frame_window", 28, 28, 42, 30)
	s.content_margin_bottom = 46   # 맨 아래 단추가 테두리에 붙지 않게
	return s

func pic(n: String, pos: Vector2, sz: Vector2, parent: Control, keep := false) -> TextureRect:
	var t := TextureRect.new(); t.texture = T(n)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED if keep else TextureRect.STRETCH_SCALE
	t.position = pos; t.size = sz; t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(t)
	return t

# 창 제목 띠 (늘리지 않고 원래 비율 그대로)
func header(title: String) -> Control:
	var c := Control.new(); c.custom_minimum_size = Vector2(0, 64); c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var t := TextureRect.new(); t.texture = T("frame_header"); t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED; t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	t.set_anchors_preset(Control.PRESET_CENTER_TOP); t.position = Vector2(-160, -6); t.size = Vector2(320, 86)
	c.add_child(t)
	var l := lab(title, 22, GOLD, true); l.set_anchors_preset(Control.PRESET_CENTER_TOP)
	l.position = Vector2(-150, 19); l.size = Vector2(300, 34); l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	c.add_child(l)
	return c

# 그림 창: 가운데(또는 지정 위치)에 테두리 창 + 제목 띠
func window(parent: Control, title: String, pos: Vector2, w: float, anchor := Control.PRESET_CENTER) -> VBoxContainer:
	var pc := PanelContainer.new(); pc.add_theme_stylebox_override("panel", win_style())
	pc.set_anchors_preset(anchor); pc.position = pos; pc.custom_minimum_size = Vector2(w, 0)
	parent.add_child(pc)
	var v := VBoxContainer.new(); v.add_theme_constant_override("separation", 10); pc.add_child(v)
	if title != "": v.add_child(header(title))
	return v
func box(bg := INK, border := Color(0.62, 0.48, 0.25), r := 10, bw := 2) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg; s.border_color = border
	s.set_border_width_all(bw); s.set_corner_radius_all(r)
	s.content_margin_left = 14; s.content_margin_right = 14; s.content_margin_top = 10; s.content_margin_bottom = 10
	s.shadow_color = Color(0, 0, 0, 0.45); s.shadow_size = 6
	return s

func lab(t: String, size := 26, col := Color(0.95, 0.92, 0.85), use_serif := false) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	if use_serif:   # 제목·장식만 바탕체
		l.add_theme_font_size_override("font_size", size)
		l.add_theme_font_override("font", serif); l.add_theme_constant_override("outline_size", 4)
	else:   # 나머지는 원작처럼 비트맵풍 글씨 + 1점 그림자 (점이 뭉개지지 않게 크기 고정)
		l.add_theme_font_override("font", pix9 if size <= 15 else pix11)
		l.add_theme_font_size_override("font_size", 13 if size <= 15 else (16 if size < 24 else 24))
		l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.9))
		l.add_theme_constant_override("shadow_offset_x", 1); l.add_theme_constant_override("shadow_offset_y", 1)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

# 한글은 낱말 가운데서도 줄이 꺾인다("된다/오"). 띄어쓴 곳에서만 꺾이게 직접 나눈다
func wrap_ko(l: Label, t: String, w := 452.0) -> void:
	var f := l.get_theme_font("font"); var fs := l.get_theme_font_size("font_size"); var out := PackedStringArray()
	for para in t.split("\n"):
		var line := ""
		for word in para.split(" "):
			var nx := word if line == "" else line + " " + word
			if line != "" and f.get_string_size(nx, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > w: out.append(line); line = word
			else: line = nx
		out.append(line)
	l.autowrap_mode = TextServer.AUTOWRAP_OFF; l.text = "\n".join(out)

# 땅 위에 바로 뜨는 글씨: 옅은 테두리로 읽히게
func over(l: Label) -> Label:
	l.add_theme_constant_override("outline_size", 3); l.add_theme_color_override("font_outline_color", Color(0.04, 0.03, 0.03, 0.75))
	return l

func btn(t: String, cb: Callable, size := 26, w := 0, h := 64) -> Button:
	var b := Button.new()
	b.text = t
	b.add_theme_font_size_override("font_size", size)
	b.add_theme_font_override("font", serif)
	b.add_theme_color_override("font_color", Color(1, 0.93, 0.78))
	b.add_theme_color_override("font_disabled_color", Color(0.5, 0.47, 0.42))
	var big := (w == 0 or w >= 160) and h >= 56
	var nm := "btn_large" if big else "btn_small"
	var ml := 18; var mt := 12; var cl := 20 if big else 10; var ct := 4
	b.add_theme_stylebox_override("normal", sbt(nm, ml, mt, cl, ct))
	b.add_theme_stylebox_override("hover", sbt(nm, ml, mt, cl, ct, Color(1.12, 1.08, 1.0)))
	b.add_theme_stylebox_override("pressed", sbt(nm, ml, mt, cl, ct, Color(0.7, 0.62, 0.55)))
	b.add_theme_stylebox_override("disabled", sbt(nm, ml, mt, cl, ct, Color(0.45, 0.42, 0.4)))
	b.add_theme_color_override("font_color", Color(0.98, 0.86, 0.6))
	b.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9)); b.add_theme_constant_override("outline_size", 5)
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	b.custom_minimum_size = Vector2(w, h)
	b.pressed.connect(cb)
	return b

func tbar(col: Color, sz: Vector2) -> TextureProgressBar:
	var b := TextureProgressBar.new()
	b.texture_progress = T("bar_fill"); b.tint_progress = col
	b.nine_patch_stretch = true; b.stretch_margin_left = 14; b.stretch_margin_right = 14
	b.size = sz; b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return b

func bar(col: Color) -> ProgressBar:
	var b := ProgressBar.new()
	b.show_percentage = false
	b.custom_minimum_size = Vector2(250, 20)
	var bg := StyleBoxFlat.new(); bg.bg_color = Color(0.05, 0.03, 0.02, 0.9); bg.set_corner_radius_all(4)
	bg.border_color = Color(0.4, 0.3, 0.18); bg.set_border_width_all(1)
	var fg := StyleBoxFlat.new(); fg.bg_color = col; fg.set_corner_radius_all(4)
	b.add_theme_stylebox_override("background", bg)
	b.add_theme_stylebox_override("fill", fg)
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return b

# ---------------- 상태창 · 버튼 (리니지식 아래 고정판) ----------------
const BAR_H := 158
var hot_grid: Control
var hot_sig := ""
var wt_lb: Label
var map_box: Control
var map_tex: TextureRect
var map_dot: ColorRect
var panel_kind := ""
var _shop_npc = null

var hp_bar2: TextureProgressBar
var mp_bar2: TextureProgressBar
var exp_bar2: TextureProgressBar
const MAP_IN := Vector2(20, 20)
const MAP_SZ := 141.0
# 하단 HUD: 왼쪽 수치 판·체력 기력 막대, 오른쪽 단축칸 판 (가운데는 비움)
const HUD_Y := 518.0
const LOG_LINES := 6   # 왼쪽 위에 한꺼번에 보이는 알림 줄 수
var day_pic: TextureRect
var safe_lb: Label
func _build_hud() -> void:
	hud = Control.new()
	hud.set_anchors_preset(Control.PRESET_FULL_RECT)
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(hud)
	# 가운데 아래는 비운다: 왼쪽 수치 판 + 그 위에 포갠 체력·기력 막대, 오른쪽 단축칸 판
	var st := _corner(Control.PRESET_BOTTOM_LEFT, Vector2(4, -169), Vector2(245, 165), "hud_left")
	hp_bar2 = _float_bar(Vector2(-272, -200), Color(0.78, 0.1, 0.08)); hp_lb = hp_bar2.get_meta("lb")
	mp_bar2 = _float_bar(Vector2(-272, -167), Color(0.16, 0.3, 0.85)); mp_lb = mp_bar2.get_meta("lb")
	exp_bar2 = tbar(Color(0.95, 0.78, 0.25), Vector2(10, 4)); exp_bar2.visible = false; st.add_child(exp_bar2)
	# 왼쪽 수치 칸 4줄 + 낮밤 창
	var ys := [16, 44, 71, 99]; var icons := ["hud_icon_level", "hud_icon_weight", "hud_icon_food", "hud_icon_lawful"]
	var labs := []
	for i in 4:
		pic(icons[i], Vector2(32, ys[i] + 1), Vector2(18, 18), st, true)
		var l := lab("", 14, Color(0.95, 0.88, 0.7)); l.position = Vector2(56, ys[i] + 2); l.size = Vector2(156, 22); st.add_child(l); labs.append(l)
	exp_lb = labs[0]; wt_lb = labs[1]; gold_lb = labs[2]; name_lb = labs[3]   # 레벨·경험치 / 무게·방어 / 포만감 / 성향
	day_pic = pic("hud_daynight_day", Vector2(30, 126), Vector2(184, 28), st); st.move_child(day_pic, 0)   # 판 그림의 뚫린 창 뒤에
	hp_bar = bar(Color.RED); mp_bar = bar(Color.BLUE); exp_bar = bar(Color.YELLOW)   # 예전 코드 호환용(안 보임)
	# 알림: 왼쪽 위 할 일 글씨 아래에 떴다가 몇 초 뒤 흐려진다
	log_box = VBoxContainer.new(); log_box.add_theme_constant_override("separation", 1)
	log_box.position = Vector2(12, 34); log_box.size = Vector2(560, 10)
	log_box.mouse_filter = Control.MOUSE_FILTER_IGNORE; hud.add_child(log_box)
	# 오른쪽 단축 칸 2줄×4
	hot_grid = _corner(Control.PRESET_BOTTOM_RIGHT, Vector2(-294, -131), Vector2(290, 127), "hud_right")
	# 화면 위: 퀘스트(왼쪽 위), 지역 이름(왼쪽 아래), 안전지대 표시(오른쪽 아래)
	quest_lb = over(lab("", 16, Color(0.93, 0.9, 0.8))); quest_lb.position = Vector2(12, 8); quest_lb.size = Vector2(520, 22); hud.add_child(quest_lb)
	zone_lb = over(lab("", 16, Color(0.93, 0.92, 0.88))); zone_lb.set_anchors_preset(Control.PRESET_BOTTOM_LEFT); zone_lb.position = Vector2(12, -194); zone_lb.size = Vector2(400, 22); hud.add_child(zone_lb)
	safe_lb = lab("", 14, Color(0.9, 0.9, 0.9), true); safe_lb.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT); safe_lb.position = Vector2(-290, -226); safe_lb.size = Vector2(120, 22)
	hud.add_child(safe_lb)
	# 큰 지도 창에 쓰는 그림 (화면에는 안 보임)
	map_box = Control.new(); map_box.visible = false; hud.add_child(map_box)
	map_tex = TextureRect.new(); map_tex.size = Vector2(MAP_SZ, MAP_SZ); map_box.add_child(map_tex)
	map_dot = ColorRect.new(); map_dot.size = Vector2(6, 6); map_box.add_child(map_dot)
	_build_mini()
	# 미니맵 아래: 가방·메뉴 둥근 단추 (지도는 미니맵을 누르면 열린다)
	var mb := HBoxContainer.new(); mb.add_theme_constant_override("separation", 14)
	mb.set_anchors_preset(Control.PRESET_TOP_RIGHT); mb.position = Vector2(-161, 180)
	hud.add_child(mb)
	mb.add_child(round_btn("icon_bag", "가방", func(): _toggle("bag")))
	mb.add_child(round_btn("icon_menu", "메뉴", open_menu))
	# 공격: HUD 바로 위 오른쪽
	var atk := TextureButton.new(); atk.texture_normal = T("btn_attack")
	atk.ignore_texture_size = true; atk.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
	atk.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT); atk.position = Vector2(-166, -358); atk.size = Vector2(150, 150)
	atk.button_down.connect(func(): atk.modulate = Color(0.7, 0.66, 0.62))
	atk.button_up.connect(func(): atk.modulate = Color.WHITE)
	atk.pressed.connect(func(): main.attack_button())
	hud.add_child(atk)
	# 줍기: 가까운 바닥 물건이 있을 때만 공격 단추 왼쪽에
	pick_btn = round_btn("", "줍기", func(): main.pick_near()); pick_btn.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT); pick_btn.position = Vector2(-250, -332); pick_btn.visible = false
	hud.add_child(pick_btn)
	_build_stick()
	_touch_btns = [[atk, func(): main.attack_button()], [pick_btn, func(): main.pick_near()]]
	pick_ic = pic("", Vector2(12, 12), Vector2(40, 40), pick_btn.get_child(0), true)
	# 공격 중인 상대 체력 막대
	mob_bar = Panel.new(); mob_bar.size = Vector2(68, 9); mob_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mbg := StyleBoxFlat.new(); mbg.bg_color = Color(0.05, 0.04, 0.03, 0.9); mbg.border_color = Color(0.55, 0.43, 0.22); mbg.set_border_width_all(1)
	mob_bar.add_theme_stylebox_override("panel", mbg); hud.add_child(mob_bar); hud.move_child(mob_bar, 0)
	mob_fill = pic("bar_fill", Vector2(2, 2), Vector2(64, 5), mob_bar); mob_fill.modulate = Color(0.85, 0.14, 0.1)
	# 할 일 방향 화살표 (화면 가장자리)
	guide_ar = Control.new(); guide_ar.mouse_filter = Control.MOUSE_FILTER_IGNORE; hud.add_child(guide_ar); hud.move_child(guide_ar, 0)
	guide_tip = Node2D.new(); guide_ar.add_child(guide_tip)
	for e in [[Color(0.07, 0.05, 0.03), 1.0], [Color(0.55, 0.4, 0.17), 0.8], [Color(0.95, 0.78, 0.42), 0.55]]:
		var pg := Polygon2D.new(); pg.color = e[0]; pg.antialiased = true
		var pts := PackedVector2Array()
		for pt in [Vector2(20, 0), Vector2(-12, 15), Vector2(-5, 0), Vector2(-12, -15)]: pts.append(pt * e[1])
		pg.polygon = pts; guide_tip.add_child(pg)
	guide_lb = over(lab("", 16, Color(0.93, 0.86, 0.66))); guide_lb.size = Vector2(200, 22); guide_lb.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; guide_ar.add_child(guide_lb)
	hud.visible = false

# ---------------- 이동 스틱 (왼쪽 아래, 반투명) ----------------
const STICK_R := 84.0
var stick_ui: Control
var _stick_idx := -1
var _knob_at := Vector2.ZERO
var _mouse_idx := -1       # 손가락 하나만 단추를 누를 수 있어서(엔진 한계) 나머지 손가락은 직접 처리
var _touch_btns: Array = []
func _build_stick() -> void:
	stick_ui = Control.new(); stick_ui.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	stick_ui.size = Vector2(STICK_R, STICK_R) * 2.0; stick_ui.position = Vector2(58, -196 - STICK_R * 2.0)
	stick_ui.mouse_filter = Control.MOUSE_FILTER_STOP; hud.add_child(stick_ui)
	stick_ui.draw.connect(func():
		var c := Vector2(STICK_R, STICK_R); var on := _stick_idx >= 0; var gold := Color(0.95, 0.82, 0.52)
		stick_ui.draw_circle(c, STICK_R - 2, Color(0.05, 0.05, 0.06, 0.32 if on else 0.2))
		stick_ui.draw_arc(c, STICK_R - 3, 0, TAU, 72, Color(gold, 0.6 if on else 0.36), 2.5, true)
		for i in 4:
			var d := Vector2.RIGHT.rotated(i * PI / 2); var n := d.orthogonal()
			stick_ui.draw_colored_polygon(PackedVector2Array([c + d * 72, c + d * 61 + n * 8, c + d * 61 - n * 8]), Color(gold, 0.5 if on else 0.32))
		stick_ui.draw_circle(c + _knob_at, 32, Color(0.16, 0.15, 0.15, 0.62 if on else 0.4))
		stick_ui.draw_arc(c + _knob_at, 32, 0, TAU, 48, Color(gold, 0.85 if on else 0.5), 2.5, true))

func _stick_set(p: Vector2) -> void:
	var v := (p - stick_ui.global_position - Vector2(STICK_R, STICK_R)) / 52.0
	_knob_at = v.limit_length(1.0) * 52.0; main.stick = v.limit_length(1.0); stick_ui.queue_redraw()

func _stick_end() -> void:
	_stick_idx = -1; _knob_at = Vector2.ZERO; main.stick = Vector2.ZERO
	if stick_ui: stick_ui.queue_redraw()

func touch_reset() -> void:
	_mouse_idx = -1; _stick_end(); main.holding = false

func _input(e: InputEvent) -> void:
	if e is InputEventScreenDrag:
		if e.index == _stick_idx: _stick_set(e.position); get_viewport().set_input_as_handled()
		return
	if not e is InputEventScreenTouch: return
	if not e.pressed:
		if e.index == _mouse_idx: _mouse_idx = -1
		if e.index == _stick_idx: _stick_end(); get_viewport().set_input_as_handled()
		return
	var first := _mouse_idx < 0
	if first: _mouse_idx = e.index
	if stick_ui == null or not hud.visible or main.paused or map_win != null: return
	var c := stick_ui.global_position + Vector2(STICK_R, STICK_R)
	if _stick_idx < 0 and e.position.distance_to(c) < STICK_R + 10.0:
		_stick_idx = e.index; _stick_set(e.position); get_viewport().set_input_as_handled(); return
	if first: return
	for b in _touch_btns:   # 스틱을 민 채 다른 손가락으로 공격·줍기·단축칸
		if b[0].is_visible_in_tree() and b[0].get_global_rect().has_point(e.position): b[1].call(); get_viewport().set_input_as_handled(); return
	var h: Vector2 = e.position - hot_grid.global_position - Vector2(26, 16)
	if h.x >= 0 and h.y >= 0 and h.x < 256 and h.y < 100:
		_hot_tap(int(h.y / 50) * 4 + int(h.x / 64)); get_viewport().set_input_as_handled()

# 화면 모서리에 붙는 판 (판 위를 눌러도 땅으로 새지 않는다)
func _corner(anchor: int, pos: Vector2, sz: Vector2, img: String) -> Control:
	var c := Control.new(); c.set_anchors_preset(anchor); c.position = pos; c.size = sz; c.mouse_filter = Control.MOUSE_FILTER_STOP
	hud.add_child(c); pic(img, Vector2.ZERO, sz, c); return c

# 따로 떠 있는 체력·기력 막대
func _float_bar(pos: Vector2, col: Color) -> TextureProgressBar:
	var c := _corner(Control.PRESET_BOTTOM_RIGHT, pos, Vector2(245, 32), "hud_bar")
	var b := tbar(col, Vector2(183, 21)); b.position = Vector2(31, 5); c.add_child(b)
	var l := lab("", 15); l.position = Vector2(31, 7); l.size = Vector2(183, 22); l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; c.add_child(l)
	b.set_meta("lb", l); return b

var pick_btn: Control
var pick_ic: TextureRect
var mob_bar: Panel
var mob_fill: TextureRect
var guide_ar: Control
var guide_tip: Node2D
var guide_lb: Label
var _panel_npc = null
# 땅 위 위치를 따라다니는 화면 요소 (매 프레임)
func follow_world() -> void:
	_update_mini()
	safe_lb.visible = panel == null   # 창 아래로 글자가 반쯤 걸려 보이지 않게
	var t = main.target
	mob_bar.visible = t != null and t.node != null and t.alive
	if mob_bar.visible:
		var hp3: Vector3 = t.node.position + Vector3(0, (t.label.position.y if t.label else 2.0) - 0.24, 0)
		mob_bar.position = (main.cam.unproject_position(hp3) - Vector2(34, 4)).round()
		mob_fill.size.x = 64.0 * clampf(float(t.hp) / float(t.d.hp), 0.0, 1.0)
	var d = main.near_drop() if panel == null else null
	pick_btn.visible = d != null
	if d != null: pick_ic.texture = icon_tex(d.id)
	var q = main.quest_spot()
	guide_ar.visible = q != null and not q["in"] and panel == null and t == null   # 싸우는 중엔 숨김
	if guide_ar.visible:
		var vs := get_viewport().get_visible_rect().size
		var c: Vector2 = main.cam.unproject_position(main.hero.position + Vector3(0, 0.8, 0))
		var w: Vector2 = main.cam.unproject_position(Vector3(q.p.x, 0.8, q.p.y))
		var lo := Vector2(110, 76); var hi := Vector2(vs.x - 290, vs.y - 60)
		if w.x > lo.x and w.y > lo.y and w.x < hi.x and w.y < hi.y: guide_ar.visible = false
		else:
			var dv := (w - c).normalized(); var k := 1e9
			if absf(dv.x) > 0.001: k = minf(k, ((hi.x if dv.x > 0 else lo.x) - c.x) / dv.x)
			if absf(dv.y) > 0.001: k = minf(k, ((hi.y if dv.y > 0 else lo.y) - c.y) / dv.y)
			var gp := c + dv * k   # 모서리 판·알림과 겹치지 않게
			if gp.x < 330: gp.y = clampf(gp.y, 190, maxf(190, vs.y - 430))
			elif gp.x > vs.x - 400: gp.y = minf(gp.y, vs.y - 400)
			guide_ar.position = gp; guide_tip.rotation = dv.angle()
			var steps: int = main.cheb(int(q.p.x), int(q.p.y), main.gx, main.gy)
			guide_lb.text = "%s  %d칸" % [q.name, steps]
			guide_lb.position = Vector2(-100, 18 if dv.y < 0.3 else -42)
	# 상인에게서 멀어지면 창을 닫는다
	if panel != null and _panel_npc != null and panel_kind in ["shop", "store", "talk"] and _panel_npc.has("gx"):
		if main.cheb(_panel_npc.gx, _panel_npc.gy, main.gx, main.gy) > 4: close_count(); close_panel()

# ---------------- 미니맵 (오른쪽 위) ----------------
# 게임 화면처럼 45도 돌려서, 화면에서 보이는 방향과 미니맵 방향이 같다
const MINI := 166.0          # 테까지 지름
const MINI_IN := 65.0        # 지도가 보이는 반지름
const MINI_TILES := 26.0     # 주인공에서 몇 칸까지 보이나
const C45 := 0.70710678
var mini: Control
var mini_map: ColorRect
var mini_ov: Control
var mini_show := {"mob": true, "npc": true}   # 설정에서 켜고 끈다
func _build_mini() -> void:
	var cf := ConfigFile.new(); cf.load("user://settings.cfg")
	for k in mini_show: mini_show[k] = bool(cf.get_value("minimap", k, true))
	mini = Control.new(); mini.set_anchors_preset(Control.PRESET_TOP_RIGHT); mini.size = Vector2(MINI, MINI); mini.position = Vector2(-MINI - 5, 6)
	mini.mouse_filter = Control.MOUSE_FILTER_STOP; hud.add_child(mini)
	mini_map = ColorRect.new(); mini_map.size = Vector2(MINI_IN, MINI_IN) * 2.0 + Vector2(4, 4); mini_map.position = (mini.size - mini_map.size) / 2
	mini_map.mouse_filter = Control.MOUSE_FILTER_IGNORE; mini.add_child(mini_map)
	mini_map.material = _rot_mat(true)
	mini_ov = Control.new(); mini_ov.size = mini.size; mini_ov.mouse_filter = Control.MOUSE_FILTER_IGNORE; mini.add_child(mini_ov)
	mini_ov.draw.connect(_draw_mini)
	pic("minimap_ring", Vector2.ZERO, mini.size, mini)
	mini.gui_input.connect(func(e): if e is InputEventMouseButton and not e.pressed and e.button_index == MOUSE_BUTTON_LEFT and map_win == null: open_map())   # 손을 뗄 때

# 지도 그림을 45도 돌려 보여 주는 셰이더: ctr = 가운데에 올 칸, span = 가운데에서 가장자리까지 칸 수
func _rot_mat(round_: bool) -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = """shader_type canvas_item;
uniform sampler2D map : filter_linear, repeat_disable;
uniform vec2 ctr = vec2(0.0); uniform vec2 dim = vec2(256.0); uniform float span = 26.0; uniform vec4 outside : source_color = vec4(0.0); uniform bool circle = false;
void fragment() {
	vec2 q = (UV - 0.5) * 2.0;
	vec2 s = q * span * 0.70710678;
	vec2 uv = (ctr + vec2(s.x + s.y, s.y - s.x)) / dim;
	vec4 c = COLOR;
	vec2 e = min(uv, 1.0 - uv) * dim;
	if (circle) { c.rgb *= mix(outside.rgb, texture(map, uv).rgb, step(0.0, min(e.x, e.y))) * (1.0 - 0.35 * smoothstep(0.6, 1.0, length(q))); c.a *= smoothstep(1.0, 0.97, length(q)); }
	else { vec2 f = min(UV, 1.0 - UV); c *= mix(outside, texture(map, uv), smoothstep(0.0, 6.0, min(e.x, e.y))); c.a *= smoothstep(0.0, 0.06, f.x) * smoothstep(0.0, 0.06, f.y); }
	COLOR = c;
}"""
	var m := ShaderMaterial.new(); m.shader = sh; m.set_shader_parameter("circle", round_); return m

func _mini_tex() -> void:
	var w: int = main.W; var h: int = main.H; var T: PackedByteArray = main.tiles; var Bk: PackedByteArray = main.block
	var cave: bool = main.map.type == "cave"; var im := Image.create(w, h, false, Image.FORMAT_RGB8)
	var col := {0: Color(0.13, 0.25, 0.33), 1: Color(0.68, 0.61, 0.43), 3: Color(0.66, 0.54, 0.34), 4: Color(0.55, 0.52, 0.45), 5: Color(0.17, 0.27, 0.14), 6: Color(0.36, 0.34, 0.31), 9: Color(0.36, 0.34, 0.31),
		8: Color(0.6, 0.6, 0.57), 10: Color(0.27, 0.26, 0.25), 12: Color(0.53, 0.5, 0.22), 13: Color(0.66, 0.57, 0.18), 14: Color(0.78, 0.74, 0.62), 15: Color(0.27, 0.26, 0.25), 16: Color(0.4, 0.38, 0.32)}
	var grass := Color(0.32, 0.4, 0.2)
	for y in h:
		for x in w:
			var i := y * w + x; var t: int = T[i]; var c: Color = col.get(t, grass)
			if cave: c = Color(0.09, 0.08, 0.07) if Bk[i] else (Color(0.2, 0.37, 0.42) if t == 18 else (Color(0.5, 0.25, 0.2) if t == 21 else Color(0.46, 0.41, 0.33)))
			elif Bk[i] and t != 0: c = c.darkened(0.3)
			im.set_pixel(x, y, c)
	if not cave:
		for d in main.map.deco:
			var x := int(d[1]); var y := int(d[2])
			if d[0] == "wall_s": im.set_pixel(x, y, Color(0.13, 0.12, 0.12))
			elif d[0] == "house":
				for b in range(-4, 4):
					for a in range(-4, 4): im.set_pixel(clampi(x + a, 0, w - 1), clampi(y + b, 0, h - 1), Color(0.42, 0.28, 0.13) if a in [-4, 3] or b in [-4, 3] else Color(0.71, 0.53, 0.28))
	im.resize(w * 3, h * 3, Image.INTERPOLATE_NEAREST)   # 칸 경계가 또렷하게
	var m: ShaderMaterial = mini_map.material
	m.set_shader_parameter("map", ImageTexture.create_from_image(im)); m.set_shader_parameter("dim", Vector2(w, h)); m.set_shader_parameter("span", MINI_TILES * (MINI_IN + 2.0) / MINI_IN)
	m.set_shader_parameter("outside", Color(0.09, 0.08, 0.07) if cave else col[0])

# 칸 좌표 → 미니맵에서 가운데로부터 떨어진 거리(픽셀)
func _mini_off(p: Vector2) -> Vector2:
	var d := p - Vector2(main.hero.position.x, main.hero.position.z)
	return Vector2(d.x - d.y, d.x + d.y) * C45 * (MINI_IN / MINI_TILES)

func _update_mini() -> void:
	if not hud.visible or main.hero == null: return
	mini_map.material.set_shader_parameter("ctr", Vector2(main.hero.position.x, main.hero.position.z)); mini_ov.queue_redraw()

func _draw_mini() -> void:
	if main.hero == null: return
	var c := mini.size / 2; var ov := mini_ov; var R := MINI_IN - 4.0; var ink := Color(0.05, 0.04, 0.03, 0.9)
	var dot := func(o: Vector2, r: float, col: Color):
		ov.draw_circle(c + o, r + 1.1, ink); ov.draw_circle(c + o, r, col)
	for p in main.portals:
		var o := _mini_off(Vector2(p.gx + 0.5, p.gy + 0.5))
		if o.length() < R: ov.draw_circle(c + o, 5.0, Color(0.85, 0.75, 0.5)); ov.draw_circle(c + o, 3.6, Color(0.03, 0.03, 0.03))
	for d in main.drops:
		var o := _mini_off(Vector2(d.gx + 0.5, d.gy + 0.5))
		if o.length() < R: dot.call(o, 1.3, Color(1, 1, 1))
	for m in main.mobs:
		if not mini_show.mob: break
		if not m.alive: continue
		var o := _mini_off(Vector2(m.gx + 0.5, m.gy + 0.5))
		if o.length() > R: continue
		if m == main.target: ov.draw_arc(c + o, 5.5, 0, TAU, 20, Color(1, 0.9, 0.5), 1.4, true)
		if m.d.get("boss", false): dot.call(o, 4.0, Color(0.95, 0.12, 0.35))
		elif m.d.get("passive", false): dot.call(o, 1.8, Color(0.75, 0.68, 0.55))
		else: dot.call(o, 2.3, Color(0.93, 0.2, 0.13))
	for n in main.npcs:
		if not mini_show.npc: break
		var o := _mini_off(Vector2(n.gx + 0.5, n.gy + 0.5))
		if o.length() < R: dot.call(o, 2.8, Color(0.45, 0.9, 0.4))
	var q = main.quest_spot()
	if q != null and not q["in"]:   # 할 일: 금빛 마름모, 멀면 그쪽 가장자리에
		var o := _mini_off(q.p).limit_length(R - 4.0)
		for e in [[7.5, ink], [5.8, Color(1, 0.82, 0.25)]]:
			var k: float = e[0]; ov.draw_colored_polygon(PackedVector2Array([c + o + Vector2(0, -k), c + o + Vector2(k, 0), c + o + Vector2(0, k), c + o + Vector2(-k, 0)]), e[1])
	var a: float = main.face + PI / 4   # 주인공: 보는 쪽을 가리키는 화살촉
	for e in [[1.35, ink], [1.0, Color(0.55, 0.85, 1.0)]]:
		var pts := PackedVector2Array()
		for pt in [Vector2(7.5, 0), Vector2(-5.5, 5.5), Vector2(-2.5, 0), Vector2(-5.5, -5.5)]: pts.append(c + (pt * e[0]).rotated(a))
		ov.draw_colored_polygon(pts, e[1])

# 큰 지도 창 (양피지)
var map_win: Control
func open_map() -> void:
	main.sfx("click", -6.0)
	if map_win: map_win.queue_free(); map_win = null; return
	var m := _modal(0.4); map_win = m
	var w := Control.new(); w.set_anchors_preset(Control.PRESET_CENTER); w.position = Vector2(-560, -300); w.size = Vector2(1120, 600); m.add_child(w)
	pic("ui_map_parchment", Vector2.ZERO, Vector2(1120, 600), w)
	m.gui_input.connect(func(e): if e is InputEventMouseButton and e.pressed and map_win == m: open_map())   # 창 밖을 누르면 닫힘
	w.mouse_filter = Control.MOUSE_FILTER_STOP
	var sz := 540.0; var o := Vector2(540, 30)   # 미니맵처럼 45도 돌려 화면 방향과 맞춘다
	var fit := _map_fit(); var mid: Vector2 = fit[0]; var span: float = fit[1]
	var at := func(p: Vector2) -> Vector2:
		var d := p - mid; return o + Vector2(sz, sz) / 2 + Vector2(d.x - d.y, d.x + d.y) * C45 * (sz / 2 / span)
	var t := ColorRect.new(); t.position = o; t.size = Vector2(sz, sz); t.color = Color(0.9, 0.82, 0.68); t.mouse_filter = Control.MOUSE_FILTER_IGNORE; w.add_child(t)
	var tm := _rot_mat(false); t.material = tm; tm.set_shader_parameter("map", map_tex.texture); tm.set_shader_parameter("dim", Vector2(main.W, main.H)); tm.set_shader_parameter("ctr", mid); tm.set_shader_parameter("span", span)
	tm.set_shader_parameter("outside", Color(0, 0, 0, 0) if main.map.type == "cave" else Color(0.59, 0.69, 0.715))   # 지도 밖도 바다로
	var ink := Color(0.2, 0.12, 0.05)
	var names := []
	for e in main.map.get("labels", []) if main.map.get("labels") != null else []: names.append([e[0], float(e[1]), float(e[2])])
	for e in main.map.portals: names.append([e.name, float(e.x), float(e.y)])
	var q = main.quest_spot()
	if q != null:   # 할 일 자리: 붉은 과녁
		var tx: Vector2 = at.call(Vector2(main.gx, main.gy) if q["in"] else q.p)
		for e in [[15.0, Color(0.72, 0.1, 0.06)], [10.0, Color(0.93, 0.86, 0.68)], [6.0, Color(0.72, 0.1, 0.06)]]:
			if not q["in"]: _disc(w, tx, e[0], e[1])
	var me: Vector2 = at.call(Vector2(main.gx + 0.5, main.gy + 0.5))
	_disc(w, me, 9.0, Color(1, 0.96, 0.85)); _disc(w, me, 6.5, Color(0.1, 0.25, 0.6))
	var put: Array[Rect2] = []   # 이름끼리 겹치면 위아래로 비켜 놓는다
	for e in names:
		var p0: Vector2 = at.call(Vector2(e[1], e[2])); var tw: float = 17.0 * str(e[0]).length() + 6.0
		p0.x = clampf(p0.x, o.x + tw / 2 + 4, o.x + sz - tw / 2 - 4)
		var best := p0
		for dy in [0, 22, -22, 44, -44]:
			var rc := Rect2(p0 + Vector2(-tw / 2, dy - 11), Vector2(tw, 22)); var ok := true
			for x in put: ok = ok and not x.intersects(rc)
			if ok: best = p0 + Vector2(0, dy); break
		put.append(Rect2(best + Vector2(-tw / 2, -11), Vector2(tw, 22)))
		_ink(w, e[0], 17, ink, best - Vector2(80, 12), 160, true)
	# 왼쪽: 섬 이름 · 지금 있는 곳 · 할 일
	_ink(w, str(main.map.name), 34, ink, Vector2(84, 60), 420, false)
	_ink(w, "지금 있는 곳", 17, Color(0.42, 0.28, 0.14), Vector2(84, 130), 300, false)
	_disc(w, Vector2(94, 172), 9.0, Color(1, 0.96, 0.85)); _disc(w, Vector2(94, 172), 6.5, Color(0.1, 0.25, 0.6))
	_ink(w, _zone.replace(" (안전지대)", ""), 24, ink, Vector2(114, 154), 400, false)
	if q != null:
		_ink(w, "갈 곳", 17, Color(0.42, 0.28, 0.14), Vector2(84, 216), 300, false)
		_disc(w, Vector2(94, 258), 9.0, Color(0.72, 0.1, 0.06)); _disc(w, Vector2(94, 258), 4.0, Color(0.93, 0.86, 0.68))
		_ink(w, q.name, 24, ink, Vector2(114, 240), 400, false)
	if quest_lb.text != "":
		_ink(w, "할 일", 17, Color(0.42, 0.28, 0.14), Vector2(84, 302), 300, false)
		var ql := _ink(w, quest_lb.text.replace("[", "").replace("]", ""), 20, ink, Vector2(84, 328), 430, false)
		ql.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var c := _close_btn(func(): open_map()); c.position = Vector2(1120 - 110, 6); w.add_child(c)

func _ink(p: Control, t: String, size: int, col: Color, pos: Vector2, w: float, mid: bool) -> Label:
	var l := lab(t, size, col, true); l.position = pos; l.size = Vector2(w, size + 8)
	l.add_theme_color_override("font_outline_color", Color(0.95, 0.88, 0.7, 0.85)); l.add_theme_constant_override("outline_size", 5 if mid else 0)
	if mid: l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	p.add_child(l); return l

func _disc(p: Control, c: Vector2, r: float, col: Color) -> void:
	var g := Polygon2D.new(); g.color = col; g.antialiased = true; g.position = c
	var pts := PackedVector2Array()
	for i in 24: pts.append(Vector2.from_angle(TAU * i / 24.0) * r)
	g.polygon = pts; p.add_child(g)

func _map_fit() -> Array:   # 45도 돌렸을 때 땅이 꽉 차게: [가운데 칸, 반지름 칸 수]
	var cave: bool = main.map.type == "cave"; var lo := Vector2(1e9, 1e9); var hi := -lo
	for y in range(0, main.H, 2):
		for x in range(0, main.W, 2):
			var i: int = y * main.W + x
			if (main.block[i] != 0) if cave else (main.tiles[i] == 0): continue
			var u := Vector2(x - y, x + y); lo = lo.min(u); hi = hi.max(u)
	var m := (lo + hi) / 2; var r := (hi - lo) / 2
	return [Vector2(m.x + m.y, m.y - m.x) / 2, maxf(r.x, r.y) * C45 + 12.0]

func _close_btn(cb: Callable) -> TextureButton:
	var c := TextureButton.new(); c.texture_normal = T("ui_close"); c.ignore_texture_size = true
	c.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED; c.size = Vector2(96, 30); c.custom_minimum_size = Vector2(96, 30)
	c.pressed.connect(cb); c.button_down.connect(func(): c.modulate = Color(0.7, 0.7, 0.7)); c.button_up.connect(func(): c.modulate = Color.WHITE)
	return c

func round_btn(icon: String, label: String, cb: Callable) -> Control:
	var v := VBoxContainer.new(); v.add_theme_constant_override("separation", -4)
	var b := TextureButton.new(); b.texture_normal = T("btn_round"); b.ignore_texture_size = true
	b.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED; b.custom_minimum_size = Vector2(64, 64)
	b.button_down.connect(func(): b.modulate = Color(0.75, 0.7, 0.65))
	b.button_up.connect(func(): b.modulate = Color.WHITE)
	b.pressed.connect(cb)
	v.add_child(b)
	if icon != "": pic(icon, Vector2(12, 12), Vector2(40, 40), b, true)
	var l := over(lab(label, 14, Color(0.9, 0.82, 0.6))); l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; v.add_child(l)
	return v

# 상태창 초상: 무관 전신 그림의 얼굴 부분을 동그랗게
func _face_tex() -> Texture2D:
	var at := AtlasTexture.new(); at.atlas = T("class_mugwan")
	at.region = Rect2(112, 50, 150, 150)
	return at

func _circle_mat() -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = "shader_type canvas_item;\nvoid fragment(){ vec2 d = UV - vec2(0.5); COLOR = texture(TEXTURE, UV); COLOR.a *= smoothstep(0.5, 0.47, length(d)); }"
	var m := ShaderMaterial.new(); m.shader = sh
	return m

# 메뉴: 누르면 게임이 멈추고 가운데에 창이 뜬다
var menu_node: Control
func open_menu() -> void:
	if menu_node: return
	main.sfx("click", -6.0); close_panel()
	main.paused = true
	var dim := ColorRect.new(); dim.color = Color(0, 0, 0, 0.55)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(dim); menu_node = dim
	var v := window(dim, "설정", Vector2(-260, -330), 520)
	for bn in [["배경음", "BGM"], ["효과음", "SFX"]]:
		var h := HBoxContainer.new(); h.add_theme_constant_override("separation", 14); v.add_child(h)
		var l := lab(bn[0], 21, Color(0.9, 0.85, 0.72), true); l.custom_minimum_size = Vector2(90, 0); h.add_child(l)
		var sl := HSlider.new(); sl.min_value = 0; sl.max_value = 1; sl.step = 0.05; sl.value = main.get_volume(bn[1])
		sl.custom_minimum_size = Vector2(320, 40); sl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		sl.add_theme_icon_override("grabber", _knob()); sl.add_theme_icon_override("grabber_highlight", _knob())
		var tr := sbt("slider_track", 30, 10, 0, 6); sl.add_theme_stylebox_override("slider", tr)
		sl.add_theme_stylebox_override("grabber_area", StyleBoxEmpty.new()); sl.add_theme_stylebox_override("grabber_area_highlight", StyleBoxEmpty.new())
		var key: String = bn[1]
		sl.value_changed.connect(func(x): main.set_volume(key, x))
		h.add_child(sl)
	# 미니맵에 무엇을 표시할지
	var mh := HBoxContainer.new(); mh.add_theme_constant_override("separation", 14); v.add_child(mh)
	var ml := lab("미니맵", 21, Color(0.9, 0.85, 0.72), true); ml.custom_minimum_size = Vector2(90, 0); mh.add_child(ml)
	for e in [["몬스터", "mob"], ["마을 사람", "npc"]]:
		var nm: String = e[0]; var ky: String = e[1]
		var tb := btn("", func(): pass, 18, 155, 46); mh.add_child(tb); tb.set_meta("mini", ky)
		var show := func():
			tb.text = "%s  %s" % [nm, "켬" if mini_show[ky] else "끔"]
			tb.add_theme_color_override("font_color", Color(0.98, 0.86, 0.6) if mini_show[ky] else Color(0.55, 0.52, 0.47))
			tb.add_theme_color_override("font_hover_color", Color(0.98, 0.86, 0.6) if mini_show[ky] else Color(0.55, 0.52, 0.47))
		show.call()
		tb.pressed.connect(func():
			main.sfx("click", -6.0); mini_show[ky] = not mini_show[ky]; show.call(); mini_ov.queue_redraw()
			var cf := ConfigFile.new(); cf.load("user://settings.cfg"); cf.set_value("minimap", ky, mini_show[ky]); cf.save("user://settings.cfg"))
	v.add_child(btn("계속하기", close_menu, 22, 0, 64))
	v.add_child(btn("캐릭터 정보", func(): close_menu(); open_char(), 22, 0, 64))
	v.add_child(btn("저장하기", func(): main.save(); msg("저장했습니다."); close_menu(), 22, 0, 64))
	v.add_child(btn("시작 화면으로", func(): main.save(); close_menu(); main.paused = true; hud.visible = false; show_title(), 22, 0, 64))

var _knob_tex: Texture2D
func _knob() -> Texture2D:
	if _knob_tex == null:
		var im: Image = T("slider_knob").get_image(); im.resize(36, 36, Image.INTERPOLATE_LANCZOS)
		_knob_tex = ImageTexture.create_from_image(im)
	return _knob_tex

func close_menu() -> void:
	if menu_node: menu_node.queue_free(); menu_node = null
	main.paused = false

const MAP_COL := [Color(0.12, 0.25, 0.42), Color(0.72, 0.65, 0.45), Color(0.25, 0.42, 0.18), Color(0.55, 0.43, 0.28), Color(0.5, 0.5, 0.48),
	Color(0.14, 0.24, 0.12), Color(0.38, 0.36, 0.33), Color(0.3, 0.46, 0.2), Color(0.6, 0.6, 0.62), Color(0.3, 0.28, 0.25), Color(0.32, 0.27, 0.22)]
func set_map() -> void:
	# 옛 지도풍: 한지 바탕, 먹선 해안, 점묘 숲, 빗금 바위, 붉은 점선 길
	var w: int = main.W; var h: int = main.H
	var T: PackedByteArray = main.tiles; var Bk: PackedByteArray = main.block
	var cave: bool = main.map.type == "cave"
	var im := Image.create(w, h, false, Image.FORMAT_RGB8)
	var paper := Color(0.87, 0.8, 0.63)
	for y in h:
		for x in w:
			var i := y * w + x
			var t: int = T[i]
			var c := paper
			if cave:
				c = Color(0.13, 0.11, 0.09) if Bk[i] else (Color(0.45, 0.58, 0.6) if t == 18 else (Color(0.66, 0.4, 0.32) if t == 21 else Color(0.62, 0.55, 0.42)))
				im.set_pixel(x, y, c); continue
			if t == 0:
				c = Color(0.6, 0.7, 0.72)
				if (x + y * 3) % 11 == 0 and (x / 4 + y / 6) % 2 == 0: c = Color(0.5, 0.61, 0.66)
			else:
				var coast := false
				for dv in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
					var nx: int = clamp(x + dv.x, 0, w - 1); var ny: int = clamp(y + dv.y, 0, h - 1)
					if T[ny * w + nx] == 0: coast = true
				match t:
					1: c = Color(0.92, 0.86, 0.68)
					10: c = Color(0.42, 0.39, 0.36)
					5: c = Color(0.38, 0.5, 0.3) if (x * 7 + y * 3) % 4 == 0 else Color(0.72, 0.74, 0.54)
					6, 9: c = Color(0.46, 0.42, 0.37) if (x + y) % 3 == 0 else Color(0.74, 0.69, 0.57)
					3:
						var np := 0
						for yy in range(-1, 2):
							for xx in range(-1, 2):
								if T[clamp(y + yy, 0, h - 1) * w + clamp(x + xx, 0, w - 1)] == 3: np += 1
						c = Color(0.8, 0.7, 0.52) if np >= 9 else (Color(0.7, 0.24, 0.16) if (x + y) % 3 != 0 else paper)
					4: c = Color(0.72, 0.67, 0.57)
					8: c = Color(0.78, 0.77, 0.74)
					7: c = Color(0.82, 0.8, 0.6)
					12: c = Color(0.76, 0.79, 0.52)
					13: c = Color(0.92, 0.82, 0.42)
					14: c = Color(0.95, 0.92, 0.82)
					15: c = Color(0.42, 0.39, 0.36)
					16: c = Color(0.38, 0.36, 0.33) if (x + y) % 3 == 0 else Color(0.66, 0.62, 0.54)
				if Bk[i] and t in [2, 7, 1, 4, 12, 13, 14]: c = Color(0.48, 0.42, 0.33)
				if coast: c = Color(0.28, 0.18, 0.1)
			im.set_pixel(x, y, c)
	# 기호: 마을(붉은 네모), 동굴(검은 점), 막힌 나루(갈색 점)
	var v = main.map.get("village")
	if v != null:
		for yy in range(int(v.y), int(v.y + v.h)):
			for xx in range(int(v.x), int(v.x + v.w)):
				if xx == int(v.x) or yy == int(v.y) or xx == int(v.x + v.w) - 1 or yy == int(v.y + v.h) - 1:
					im.set_pixel(xx, yy, Color(0.7, 0.12, 0.08))
	for p in main.map.portals:
		var col := Color(0.05, 0.04, 0.03) if p.kind == "cave" or p.kind == "up" or p.kind == "down" else Color(0.45, 0.25, 0.1)
		for dy in range(-2, 3):
			for dx in range(-2, 3):
				if dx * dx + dy * dy <= 5: im.set_pixel(clamp(int(p.x) + dx, 0, w - 1), clamp(int(p.y) + dy, 0, h - 1), col)
	for d in main.map.deco:
		if d[0] == "lighthouse" or d[0] == "bongsu":
			for dy in range(-2, 3):
				for dx in range(-2, 3):
					im.set_pixel(int(d[1]) + dx, int(d[2]) + dy, Color(0.95, 0.75, 0.2) if abs(dx) + abs(dy) < 3 else Color(0.3, 0.15, 0.05))
	map_tex.texture = ImageTexture.create_from_image(im)
	map_tex.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_mini_tex()

func update_map_dot() -> void:
	map_dot.position = MAP_IN + Vector2(MAP_SZ * main.gx / main.W - 3, MAP_SZ * main.gy / main.H - 3)

func _hot_cell(i: int) -> Control:
	var id: String = main.hot_id(i)
	var n := int(P.inv.get(id, 0)) if id != "" else 0
	var c := _slot(id, n, 0, false, func(): _hot_tap(i), 39, "", false, true)
	if id != "" and n == 0: c.modulate = Color(1, 1, 1, 0.4)
	return c

func _hot_tap(i: int) -> void:
	# 소지품에서 물건을 고른 채 단축칸을 누르면 등록, 아니면 사용
	if panel_kind == "bag" and sel.get("k") == "inv":
		var id: String = sel.v
		for j in 8:
			if P.hot[j] == id: P.hot[j] = ""
		P.hot[i] = id; main.sfx("click"); hot_sig = ""; update_hud()
		msg("%s을(를) 단축칸에 올렸습니다." % G.items[id].name)
	else:
		main.use_hot(i); refresh()

func update_hud() -> void:
	var law := int(P.law)
	name_lb.text = "성향 %d" % law
	name_lb.add_theme_color_override("font_color", Color(0.55, 0.75, 1) if law >= 2000 else (Color(0.95, 0.88, 0.7) if law >= 300 else Color(0.8, 0.76, 0.68)))
	var fd := int(P.get("food", 100.0))
	gold_lb.text = "포만 %d%%" % fd
	gold_lb.add_theme_color_override("font_color", Color(1, 0.45, 0.4) if fd <= 0 else (Color(1, 0.8, 0.4) if fd <= 20 else Color(0.95, 0.88, 0.7)))
	if day_pic: day_pic.texture = T("hud_daynight_night" if main.night_k > 0.5 else "hud_daynight_day")
	hp_bar2.max_value = P.mhp; hp_bar2.value = max(0, P.hp)
	mp_bar2.max_value = P.mmp; mp_bar2.value = P.mp
	exp_bar2.max_value = main.need_exp(); exp_bar2.value = P.exp
	hp_bar.max_value = P.mhp; hp_bar.value = max(0, P.hp); hp_lb.text = "HP: %d / %d" % [max(0, P.hp), P.mhp]
	mp_bar.max_value = P.mmp; mp_bar.value = P.mp; mp_lb.text = "MP: %d / %d" % [P.mp, P.mmp]
	var need: int = main.need_exp()
	exp_bar.max_value = need; exp_bar.value = P.exp; exp_lb.text = "%d.  %.2f%%" % [P.lv, 100.0 * P.exp / need]
	var wp: float = main.wpct()
	wt_lb.text = "무게 %d%%   AC %d" % [int(wp * 100), main.player_ac()]
	wt_lb.add_theme_color_override("font_color", Color(1, 0.45, 0.4) if wp >= 0.82 else (Color(1, 0.8, 0.4) if wp >= 0.5 else Color(0.7, 0.66, 0.58)))
	# 짐이 회복·전투 한계를 넘나들 때 한 번씩 알림
	var wl := 2 if wp >= 0.82 else (1 if wp >= 0.5 else 0)
	if _wt_lv >= 0 and hud.visible and wl != _wt_lv:
		if wl == 2: msg("짐이 너무 무거워 싸울 수 없습니다.", Color(1, 0.45, 0.4))
		elif wl == 1 and _wt_lv == 0: msg("짐이 무거워 체력이 저절로 회복되지 않습니다.", Color(1, 0.8, 0.4))
		elif wl == 0: msg("짐이 가벼워져 체력이 다시 회복됩니다.", Color(0.8, 1, 0.93))
	if hud.visible: _wt_lv = wl
	main.auto_hot()
	var sig := ""
	for i in 8:
		var hid: String = main.hot_id(i); sig += "%s:%d," % [hid, int(P.inv.get(hid, 0))]
	if sig != hot_sig:
		hot_sig = sig
		for ch in hot_grid.get_children():
			if ch is Button: ch.queue_free()
		for i in 8:
			var c := _hot_cell(i); c.position = Vector2(26 + 64.0 * (i % 4), 16 + 50.0 * int(i / 4)); c.size = Vector2(50, 39); c.custom_minimum_size = Vector2(50, 39); hot_grid.add_child(c)

var _wt_lv := -1
# 체력이 30% 아래면 체력 막대가 깜빡인다
func _process(_dt: float) -> void:
	if not hud.visible: return
	var low: bool = P.hp > 0 and float(P.hp) / float(P.mhp) < 0.3
	hp_bar2.modulate = Color(1.0, 1.0, 1.0).lerp(Color(1.9, 1.5, 1.4), 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.009)) if low else Color.WHITE

func update_quest() -> void:
	var q = main.quest_now()
	if q == null: quest_lb.text = ""; return
	if P.qid != q.id: quest_lb.text = "! 길잡이 복실과 대화하세요"; return
	if main.quest_ready(q): quest_lb.text = "[%s] 완료 → 길잡이 복실에게" % q.hud; return
	if q.goal.has("level"): quest_lb.text = "[%s]  레벨 %d / %d" % [q.hud, P.lv, q.goal.level]
	else: quest_lb.text = "[%s]  %d / %d" % [q.hud, main.quest_count(q), q.goal.n]

var buff_lb: Label
var buff_box: Control
func update_buff(t: float) -> void:   # 리니지처럼 왼쪽 위에 버프 아이콘(회청 틀) + 남은 시간
	if buff_lb == null:
		buff_box = Control.new(); buff_box.set_anchors_preset(Control.PRESET_BOTTOM_LEFT); buff_box.position = Vector2(258, -78); buff_box.size = Vector2(48, 48)
		buff_box.mouse_filter = Control.MOUSE_FILTER_IGNORE; hud.add_child(buff_box)
		pic("haste", Vector2(6, 6), Vector2(36, 36), buff_box, true)
		if icon_tex("haste"): buff_box.get_child(0).texture = icon_tex("haste")
		pic("ui_buff_frame", Vector2.ZERO, Vector2(48, 48), buff_box)
		buff_lb = lab("", 14, Color(0.85, 1, 0.85)); buff_lb.position = Vector2(-4, 48); buff_lb.size = Vector2(56, 18)
		buff_lb.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; buff_box.add_child(buff_lb)
	buff_box.visible = t > 0
	buff_lb.text = ("%d:%02d" % [int(t) / 60, int(t) % 60]) if t > 0 else ""

func update_zone(z: String) -> void:
	if z == _zone: return
	_zone = z
	var safe := z.find("안전") >= 0
	zone_lb.text = z.replace(" (안전지대)", "")
	if safe_lb: safe_lb.text = "Safety zone" if safe else "Normal zone"   # 원작처럼 오른쪽 아래 영문

# 조사 고르기: "막쇠이(가)" → "막쇠가", "쌍수도을(를)" → "쌍수도를"
const JOSA := {"이(가)": ["이", "가"], "을(를)": ["을", "를"], "은(는)": ["은", "는"], "과(와)": ["과", "와"], "으로(로)": ["으로", "로"]}
func josa(t: String) -> String:
	for k in JOSA:
		var i := t.find(k)
		while i > 0:
			var j := i - 1
			if t[j] == ")" and t.rfind(" (", j) > 0: j = t.rfind(" (", j) - 1   # "회복탕 (10)" → 괄호 앞 글자로 조사를 고름
			var c := t.unicode_at(j)
			var last := (c - 0xAC00) % 28 if c >= 0xAC00 and c <= 0xD7A3 else (0 if not (c >= 48 and c <= 57) else 1)
			t = t.substr(0, i) + (JOSA[k][0] if last != 0 else JOSA[k][1]) + t.substr(i + k.length())
			i = t.find(k)
	return t

func msg(t: String, col := Color(0.92, 0.9, 0.85)) -> void:
	# 투명 알림: 왼쪽 위 할 일 아래에 쌓였다가 몇 초 뒤 사라진다
	t = josa(t)
	var l := over(lab(t, 16, col)); l.custom_minimum_size = Vector2(560, 20)
	log_box.add_child(l)
	var tw := l.create_tween(); tw.tween_interval(7.0); tw.tween_property(l, "modulate:a", 0.0, 1.2); tw.tween_callback(l.queue_free)
	while log_box.get_child_count() > LOG_LINES: log_box.get_child(0).free()

# ---------------- 창 (화면 오른쪽에 붙어 열린다) ----------------
func close_panel() -> void:
	if panel: panel.queue_free(); panel = null
	panel_kind = ""

func _toggle(kind: String) -> void:
	main.sfx("click", -6.0)
	if panel_kind == kind: close_panel(); return
	if kind == "bag": open_bag()
	else: open_char()

func refresh() -> void:
	if panel_kind == "bag": open_bag()
	elif panel_kind == "char": open_char()
	elif panel_kind == "shop" and _shop_npc != null: open_shop(_shop_npc)

func open_panel(title: String, _wide := 420) -> VBoxContainer:
	if map_win: map_win.queue_free(); map_win = null
	if panel: panel.queue_free(); panel = null
	var w := 528.0   # 모든 창 같은 너비, 오른쪽 둥근 단추·공격 단추를 가리지 않는 자리
	var pc := PanelContainer.new()
	pc.add_theme_stylebox_override("panel", win_style())
	pc.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	pc.position = Vector2(-(w + 176), 6); pc.custom_minimum_size = Vector2(w, 500); pc.size = Vector2(w, 500)
	root.add_child(pc)
	panel = pc
	var v := VBoxContainer.new(); v.add_theme_constant_override("separation", 8); pc.add_child(v)
	var hd := header(title); v.add_child(hd)
	var x := _close_btn(close_panel); x.set_anchors_preset(Control.PRESET_TOP_RIGHT); x.position = Vector2(-56, -28); hd.add_child(x)
	return v

# 리니지 창 스크롤바: 가는 놋쇠 레일 + 손잡이 + 위아래 화살표
func style_scroll(sc: ScrollContainer) -> void:
	var vb := sc.get_v_scroll_bar()
	if T("ui_scroll_rail") == null: return
	var rail := sbt("ui_scroll_rail", 9, 12, 0, 0); var th := sbt("ui_scroll_thumb", 11, 14, 0, 0)
	vb.add_theme_stylebox_override("scroll", rail); vb.add_theme_stylebox_override("scroll_focus", rail)
	for k in ["grabber", "grabber_highlight", "grabber_pressed"]: vb.add_theme_stylebox_override(k, th)
	for k in ["increment", "increment_highlight", "increment_pressed"]: vb.add_theme_icon_override(k, T("ui_arrow_down"))
	for k in ["decrement", "decrement_highlight", "decrement_pressed"]: vb.add_theme_icon_override(k, T("ui_arrow_up"))
	vb.custom_minimum_size.x = 22

# 창 탭 두 개 (사기/팔기, 맡기기/찾기) — 선택 탭은 밝은 그림
func tabs(v: VBoxContainer, names: Array, sel: int, cb: Callable) -> void:
	var w := Control.new(); w.custom_minimum_size = Vector2(0, 32); v.add_child(w)
	var h := HBoxContainer.new(); h.add_theme_constant_override("separation", 4); w.add_child(h)
	# 탭 밑 금줄: 고른 탭 아래만 끊겨 목록과 이어져 보인다
	var x0 := sel * 114.0
	for e in [[0.0, x0 + 1.0], [x0 + 109.0, 442.0]]:
		if e[1] - e[0] < 2.0: continue
		var ln := ColorRect.new(); ln.color = Color(0.56, 0.45, 0.25); ln.position = Vector2(e[0], 30); ln.size = Vector2(e[1] - e[0], 2); ln.mouse_filter = Control.MOUSE_FILTER_IGNORE; w.add_child(ln)
	for i in names.size():
		var b := TextureButton.new(); b.texture_normal = T("ui_tab_sel" if i == sel else "ui_tab_normal")
		if i != sel: b.modulate = Color(0.82, 0.82, 0.82)
		b.ignore_texture_size = true; b.stretch_mode = TextureButton.STRETCH_SCALE; b.custom_minimum_size = Vector2(110, 30)
		var l := lab(names[i], 17, GOLD if i == sel else Color(0.7, 0.68, 0.62)); l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER; l.set_anchors_preset(Control.PRESET_FULL_RECT); l.offset_top = 6; l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(l)
		var j: int = i
		b.pressed.connect(func(): main.sfx("click"); cb.call(j))
		h.add_child(b)

func scroll(v: VBoxContainer, h := 400) -> VBoxContainer:
	var sc := ScrollContainer.new()
	sc.custom_minimum_size = Vector2(0, h)
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	style_scroll(sc)
	v.add_child(sc)
	var inner := VBoxContainer.new(); inner.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	inner.add_theme_constant_override("separation", 8)
	sc.add_child(inner)
	return inner

func row(parent: Control, text: String, sub: String, buttons: Array, col := Color(0.95, 0.92, 0.85)) -> void:
	var h := HBoxContainer.new(); h.add_theme_constant_override("separation", 8); parent.add_child(h)
	var tv := VBoxContainer.new(); tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL; h.add_child(tv)
	var a := lab(text, 21, col); a.clip_text = true; tv.add_child(a)
	if sub != "":
		var b := lab(sub, 15, Color(0.75, 0.7, 0.62)); b.clip_text = true; tv.add_child(b)
	for b in buttons: h.add_child(b)

# 지금 착용한 것과 비교: ["공격 +2", 색] (비교할 수 없으면 빈 배열)
func compare(id: String, eq = null) -> Array:
	var it: Dictionary = G.items[id]
	if not (it.type in ["weapon", "armor"]) or (eq != null and not eq.get("idd", true)): return []
	var val := func(x) -> float:
		if x == null: return 0.0
		var d: Dictionary = G.items[x.id]
		return ((d.dmg[0] + d.dmg[1]) / 2.0 if it.type == "weapon" else float(d.ac)) + int(x.en) + main.ebless(x)
	var df: float = val.call(eq if eq != null else {"id": id, "en": 0, "bc": 0}) - val.call(P.get(main.slot_for(id)))
	var nm := "공격" if it.type == "weapon" else "방어"
	if absf(df) < 0.01: return [nm + " 같음", Color(0.7, 0.68, 0.62)]
	return ["%s %s%s" % [nm, "+" if df > 0 else "-", str(snappedf(absf(df), 0.5)).trim_suffix(".0")], Color(0.5, 0.95, 0.5) if df > 0 else Color(1, 0.5, 0.42)]

func item_name(eq) -> String:
	return main.item_label(eq)

func item_sub(id: String, eq = null) -> String:
	var it: Dictionary = G.items[id]
	if eq != null and not eq.get("idd", true): return "미확인 · 확인 부적으로 밝힐 수 있음"
	var t := ""
	match it.type:
		"weapon": t = "공격 %d~%d%s%s%s · 안전 +%d" % [it.dmg[0], it.dmg[1], " · 두 손" if it.get("two", false) else "", " · 은" if it.get("silver", false) else "", (" · 망자 +%d" % it.undead) if it.has("undead") else "", it.safe]
		"armor": t = "%s · 방어 %d · 안전 +%d" % [SN[it.slot], it.ac, it.safe]
		"food": t = "포만감 +%d%%" % it.food
		"acc":
			var a := []
			if it.has("str"): a.append("힘 +%d" % it.str)
			if it.has("hp"): a.append("체력 +%d" % it.hp)
			if it.has("ac"): a.append("방어 +%d" % it.ac)
			t = "%s · %s" % [SN[it.slot], ", ".join(a)]
		"potion": t = "체력 %d 회복" % it.heal
		"haste": t = "5분 동안 걸음·공격이 빨라짐"
		"teleport": t = "이 땅 어딘가로 순간이동"
		"return": t = "마을로 돌아감"
		"identify": t = "미확인 물건의 정체를 밝힘"
		"uncurse": t = "걸치고 있는 저주받은 물건의 저주를 풂"
		"enchant_w": t = "무기 %s 강화" % ("+1~3" if it.get("bless", false) else "+1")
		"enchant_a": t = "방어구 %s 강화" % ("+1~3" if it.get("bless", false) else "+1")
	return t + " · 무게 %d" % int(it.get("wt", 1))

# ---------------- 소지품 ----------------
const SN := {"wpn": "무기", "shield": "방패", "helm": "투구", "arm": "갑옷", "cloak": "망토", "glove": "장갑", "boots": "신발", "ring": "가락지", "ring1": "가락지", "ring2": "가락지", "amulet": "노리개"}
const CELL := 64
const BAG_C := 62
var sel := {}            # 고른 칸: {"k": "gold"/"inv"/"bag"/"eq", "v": id·번호·자리}
var _icons := {}

# 원작 상점식 한 줄: 왼쪽 칸에 그림, 이름·설명, 오른쪽에 엽전 값. 줄을 누르면 바로 거래
func shop_row(parent: Control, id: String, text: String, sub: String, price: String, cb: Callable, col := Color(0.95, 0.92, 0.85), off := false, cmp := []) -> void:
	var b := Button.new(); b.custom_minimum_size = Vector2(420, 66); b.flat = true
	for st in ["normal", "hover", "pressed", "focus", "disabled"]: b.add_theme_stylebox_override(st, StyleBoxEmpty.new())
	b.pressed.connect(cb); parent.add_child(b)   # 못 사는 물건도 누르면 이유를 알려 준다
	var bg := pic("ui_row", Vector2.ZERO, Vector2(420, 66), b)
	b.button_down.connect(func(): bg.texture = T("ui_row_sel"))
	b.button_up.connect(func(): bg.texture = T("ui_row"))
	var t = icon_tex(id)
	if t: pic("", Vector2(8, 8), Vector2(50, 50), b, true).texture = t
	var a := lab(text, 18, col if not off else Color(0.5, 0.48, 0.44)); a.position = Vector2(72, 11); a.size = Vector2(250, 24); a.clip_text = true; b.add_child(a)
	if sub != "":
		var s2 := lab(sub, 13, Color(0.7, 0.66, 0.58)); s2.position = Vector2(72, 34); s2.size = Vector2(250, 20); s2.clip_text = true; b.add_child(s2)
	if price != "":
		var py := 20 if cmp.is_empty() else 9
		pic("ui_coin", Vector2(332, py + 2), Vector2(20, 20), b, true)
		if not cmp.is_empty():
			var cl := lab(cmp[0], 14, cmp[1]); cl.position = Vector2(314, 34); cl.size = Vector2(100, 20); cl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT; b.add_child(cl)
		var pl := lab(price, 17, Color(1, 0.86, 0.5) if not off else Color(1, 0.5, 0.42)); pl.position = Vector2(350, py + 3); pl.size = Vector2(58, 24); pl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT; b.add_child(pl)

func icon_tex(id: String):
	if not _icons.has(id):
		var p := "res://assets/icons/%s.png" % id
		_icons[id] = load(p) if ResourceLoader.exists(p) else null
	return _icons[id]

func _slot(id: String, count: int, en: int, picked: bool, cb: Callable, size := CELL, hint := "", unk := false, bare := false) -> Control:
	# 리니지식 아이템 칸: 그림 + 개수 + 강화 수치
	var b := Button.new()
	b.custom_minimum_size = Vector2(size, size)
	var cn := "slot_equip" if picked else "slot_cell"
	var mg := int(size * 0.2)
	if bare:   # 단축칸 판의 홈 위에 그대로
		b.add_theme_stylebox_override("normal", StyleBoxEmpty.new()); b.add_theme_stylebox_override("hover", StyleBoxEmpty.new())
		b.add_theme_stylebox_override("pressed", StyleBoxEmpty.new())
	else:
		b.add_theme_stylebox_override("normal", sbt(cn, 8, 8, 0, 0))
		b.add_theme_stylebox_override("hover", sbt(cn, 8, 8, 0, 0, Color(1.15, 1.1, 1.0)))
		b.add_theme_stylebox_override("pressed", sbt("slot_equip", 8, 8, 0, 0))
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	b.pressed.connect(cb)
	if id == "":
		if hint != "":
			var hl := lab(hint, 14, Color(0.4, 0.37, 0.32))
			hl.set_anchors_preset(Control.PRESET_FULL_RECT); hl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; hl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			b.add_child(hl)
		return b
	var t = icon_tex(id)
	if t:
		var tr := TextureRect.new(); tr.texture = t
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tr.set_anchors_preset(Control.PRESET_FULL_RECT); tr.offset_left = 5; tr.offset_top = 5; tr.offset_right = -5; tr.offset_bottom = -5
		tr.mouse_filter = Control.MOUSE_FILTER_IGNORE; b.add_child(tr)
	else:   # 그림이 오기 전 임시: 이름 두 글자
		var nm: String = G.items[id].name
		var l := lab(nm.substr(0, 2) if nm.length() <= 3 else nm.substr(nm.length() - 2, 2), 20, Color(0.85, 0.8, 0.7), true)
		l.set_anchors_preset(Control.PRESET_FULL_RECT); l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		b.add_child(l)
	if count > 1:
		var c := lab(str(count), 15); c.position = Vector2(size - 42, size - 22); c.size = Vector2(38, 20)
		c.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT; b.add_child(c)
		if bare: c.position = Vector2(8, 23)   # 단축칸: 그림을 가리지 않게 오른쪽 아래 끝으로
	if unk:
		var q := lab("?", 17, Color(1, 0.85, 0.4)); q.position = Vector2(size - 16, 0); b.add_child(q)
	elif en != 0:
		var e := lab("%+d" % en, 15, Color(0.55, 0.85, 1) if en > 0 else Color(1, 0.45, 0.4)); e.position = Vector2(4, 0); b.add_child(e)
	return b

func _eq_cell(e, picked: bool, cb: Callable, hint := "", sz := CELL) -> Control:
	if e == null: return _slot("", 0, 0, picked, cb, sz, hint)
	return _slot(e.id, 1, int(e.en), picked, cb, sz, "", not e.get("idd", true))

const DOLL := [["helm", 478, 127], ["cloak", 138, 371], ["amulet", 478, 371], ["glove", 822, 371], ["wpn", 138, 589], ["arm", 478, 589], ["shield", 822, 589], ["ring1", 138, 849], ["ring2", 822, 849], ["boots", 478, 1238]]
func open_bag() -> void:
	# 리니지 원작식: 인형 없이 칸만 (4줄), 착용 중인 물건은 칸 안에 보라색 E
	var keep := _scroll_pos() if panel_kind == "bag" else 0
	var v := open_panel("소지품")
	v.add_theme_constant_override("separation", 4)
	panel_kind = "bag"
	var sc := ScrollContainer.new(); sc.custom_minimum_size = Vector2(0, BAG_C * 4 + 6); sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(sc)
	var grid := GridContainer.new(); grid.columns = 6; grid.size_flags_horizontal = Control.SIZE_EXPAND | Control.SIZE_SHRINK_CENTER
	style_scroll(sc)
	grid.add_theme_constant_override("h_separation", 2); grid.add_theme_constant_override("v_separation", 2); sc.add_child(grid)
	grid.add_child(_slot("yeopjeon", int(P.gold), 0, sel.get("k") == "gold", func(): _pick("gold", ""), BAG_C))
	for e in DOLL:
		var slot: String = e[0]
		if P.get(slot) == null: continue
		var c := _eq_cell(P.get(slot), sel.get("k") == "eq" and sel.get("v") == slot, func(): _pick("eq", slot), "", BAG_C)
		var em := lab("E", 15, Color(0.75, 0.45, 1.0), true); em.position = Vector2(4, BAG_C - 23); em.add_theme_constant_override("outline_size", 4); c.add_child(em)
		grid.add_child(c)
	for id in P.inv:
		grid.add_child(_slot(id, int(P.inv[id]), 0, sel.get("k") == "inv" and sel.get("v") == id, func(): _pick("inv", id), BAG_C))
	for i in P.bag.size():
		grid.add_child(_eq_cell(P.bag[i], sel.get("k") == "bag" and sel.get("v") == i, func(): _pick("bag", i), "", BAG_C))
	for i in max(0, 24 - grid.get_child_count()):
		grid.add_child(_slot("", 0, 0, false, func(): pass, BAG_C))
	var w: float = main.weight(); var mw: float = main.max_weight()
	var wl := lab("무게 %d%%" % int(w / mw * 100), 14, Color(1, 0.45, 0.4) if w / mw >= 0.82 else (Color(1, 0.8, 0.4) if w / mw >= 0.5 else Color(0.7, 0.66, 0.58)))
	wl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT; wl.set_anchors_preset(Control.PRESET_TOP_RIGHT); wl.position = Vector2(-90, 2); wl.size = Vector2(90, 20)
	# 설명 + 버튼
	var tv := VBoxContainer.new(); tv.add_theme_constant_override("separation", 0); v.add_child(tv); var wh := Control.new(); wh.mouse_filter = Control.MOUSE_FILTER_IGNORE; tv.add_child(wh); wh.add_child(wl)
	var bs := HBoxContainer.new(); bs.add_theme_constant_override("separation", 6); v.add_child(bs)
	var grey := Color(0.75, 0.7, 0.62)
	match sel.get("k", ""):
		"gold":
			tv.add_child(lab("엽전 (%d)" % P.gold, 21)); tv.add_child(lab("100닢에 무게 1", 15, grey))
		"inv":
			var id: String = sel.v
			if not P.inv.has(id): sel = {}; open_bag(); return
			var it: Dictionary = G.items[id]
			tv.add_child(lab("%s (%d)" % [it.name, P.inv[id]], 21))
			var s := lab(item_sub(id) + ("  ·  단축칸을 누르면 등록" if it.type in ["potion", "haste", "teleport", "return", "uncurse", "food"] else ""), 15, grey); s.clip_text = true; tv.add_child(s)
			if it.type in ["potion", "haste", "teleport", "return", "uncurse", "food"]:
				bs.add_child(btn("사용", func(): _use(id), 19, 90, 48))
			elif it.type in ["enchant_w", "enchant_a"]: tv.add_child(lab("강화할 착용 물건(E)을 누르세요.", 15, Color(0.55, 0.85, 1)))
			elif it.type == "identify": tv.add_child(lab("확인할 물건(?)을 누르세요.", 15, Color(0.55, 0.85, 1)))
			bs.add_child(btn("버리기", func(): ask_count("%s 버리기" % it.name, int(P.inv.get(id, 0)), 0, func(n): main.drop_inv(id, n); update_hud(); open_bag()), 19, 90, 48))
		"bag":
			var i: int = sel.v
			if i >= P.bag.size(): sel = {}; open_bag(); return
			var eq: Dictionary = P.bag[i]
			tv.add_child(lab(item_name(eq), 21))
			var s := lab(item_sub(eq.id, eq), 15, grey); s.clip_text = true; tv.add_child(s)
			var cp := compare(eq.id, eq)
			if cp.size() > 0: tv.add_child(lab("지금 착용한 것보다 " + cp[0], 14, cp[1]))
			bs.add_child(btn("착용", func(): equip(i), 19, 90, 48))
			bs.add_child(btn("버리기", func(): sel = {}; main.drop_bag(i); update_hud(); open_bag(), 19, 90, 48))
			if not eq.get("idd", true) and P.inv.has("identify"): bs.add_child(btn("확인", func(): main.identify(i); open_bag(), 19, 90, 48))
		"eq":
			var slot: String = sel.v
			var eq = P.get(slot)
			if eq == null: tv.add_child(lab("%s 칸이 비어 있습니다." % SN[slot], 17, Color(0.6, 0.6, 0.6)))
			else:
				tv.add_child(lab(item_name(eq) + " (착용)", 21))
				var s := lab(item_sub(eq.id, eq), 15, grey); s.clip_text = true; tv.add_child(s)
				if slot != "wpn": bs.add_child(btn("벗기", func(): unequip(slot), 19, 90, 48))
		_:
			tv.add_child(lab("물건을 누르면 설명이 나옵니다.", 16, Color(0.6, 0.58, 0.52)))
	_scroll_to(panel, keep)

func _pick(k: String, v) -> void:
	# 부적을 고른 채 대상을 누르면 그 대상에 쓴다 (리니지식)
	if sel.get("k") == "inv" and P.inv.has(sel.v):
		var it: Dictionary = G.items[sel.v]
		if k == "eq" and it.type in ["enchant_w", "enchant_a"] and P.get(v) != null:
			var tp: String = G.items[P[v].id].type
			if (it.type == "enchant_w" and tp == "weapon") or (it.type == "enchant_a" and tp == "armor"):
				main.enchant(v, it.get("bless", false)); open_bag(); return
			msg("그 물건에는 쓸 수 없습니다."); return
		if k == "bag" and it.type == "identify":
			main.identify(v); open_bag(); return
	sel = {"k": k, "v": v}; main.sfx("click", -6.0); open_bag()

func _use(id: String) -> void:
	var tp: String = G.items[id].type
	if tp == "uncurse": main.uncurse(); update_hud(); open_bag(); return
	if tp in ["teleport", "return"]: close_panel()
	main.use_item(id)
	if not (tp in ["teleport", "return"]): open_bag()

func _cursed(e) -> bool:
	return e != null and int(e.get("bc", 0)) == -1

func equip(i: int) -> void:
	var eq: Dictionary = P.bag[i]
	var it: Dictionary = G.items[eq.id]
	var slot: String = main.slot_for(eq.id)
	var old = P.get(slot)
	if _cursed(old): msg("%s은(는) 저주받아 벗을 수 없습니다." % item_name(old), Color(1, 0.42, 0.42)); return
	if slot == "shield" and P.wpn != null and G.items[P.wpn.id].get("two", false):
		msg("두 손 무기를 든 채로는 방패를 들 수 없습니다."); return
	if it.get("two", false) and P.get("shield") != null:
		if _cursed(P.shield): msg("저주받은 방패 때문에 두 손 무기를 들 수 없습니다.", Color(1, 0.42, 0.42)); return
		P.bag.append(P.shield); P.shield = null
	main.ring_hp(old, -1); main.ring_hp(eq, 1)
	P[slot] = eq
	if old == null: P.bag.remove_at(i)
	else: P.bag[i] = old
	if _cursed(eq):
		eq.idd = true
		msg("%s이(가) 몸에 달라붙었습니다! 벗을 수 없습니다." % item_name(eq), Color(1, 0.42, 0.42)); main.sfx("ench_fail", -3.0)
	else:
		msg("%s 착용" % item_name(eq)); main.sfx("equip", -3.0)
	sel = {"k": "eq", "v": slot}
	update_hud(); open_bag()

func unequip(slot: String) -> void:
	var e = P.get(slot)
	if e == null: return
	if _cursed(e): msg("%s은(는) 저주받아 벗을 수 없습니다." % item_name(e), Color(1, 0.42, 0.42)); return
	main.ring_hp(e, -1); P.bag.append(e); P[slot] = null
	main.sfx("click"); sel = {}
	update_hud(); open_bag()

func open_char() -> void:
	var v := open_panel("정보")
	panel_kind = "char"
	var law := int(P.law)
	var rows := [["이름", "%s (무관)" % P.name], ["레벨", str(P.lv)], ["체력", "%d / %d" % [P.hp, P.mhp]], ["기력", "%d / %d" % [P.mp, P.mmp]],
		["경험치", "%d / %d" % [P.exp, main.need_exp()]], ["엽전", str(P.gold)],
		["힘", str(main.pstr())], ["민첩", str(P.dex)], ["체질", str(P.con)], ["방어(AC)", str(main.player_ac())],
		["무게", "%d / %d" % [int(main.weight()), int(main.max_weight())]], ["포만감", "%d%%" % int(P.get("food", 100.0))],
		["성향", "%d (%s)" % [law, "선함" if law >= 2000 else ("보통" if law >= 300 else "미약")]], ["때", "밤" if main.is_night else "낮"]]
	var g := GridContainer.new(); g.columns = 2; g.add_theme_constant_override("h_separation", 12); g.add_theme_constant_override("v_separation", 4); v.add_child(g)
	for r in rows:
		var h := HBoxContainer.new(); h.custom_minimum_size = Vector2(216, 0); g.add_child(h)
		var a := lab(r[0], 18, Color(0.75, 0.7, 0.62)); a.custom_minimum_size = Vector2(68, 0); h.add_child(a)
		h.add_child(lab(r[1], 18))
	var note := lab("AC는 숫자가 낮을수록 잘 막습니다.\n짐이 50%를 넘으면 회복이 멈추고, 82%를 넘으면 싸울 수 없습니다.\n성향이 낮으면 쓰러질 때 물건을 잃기 쉽습니다. 몬스터를 잡으면 오릅니다.\n포만감이 0이면 회복이 멈춥니다. 주막에서 주먹밥·쑥떡을 사 드십시오.", 14, Color(0.68, 0.65, 0.58))
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; note.custom_minimum_size = Vector2(430, 0); v.add_child(note)

# ---------------- NPC ----------------
func open_npc(n: Dictionary) -> void:
	_panel_npc = n
	if n.quest: _talk(n)
	elif n.get("kind", "") == "store": open_store(n, 0)
	elif n.get("kind", "") == "ferry": _ferry(n)
	elif n.get("kind", "") == "guard": _guard(n)
	elif n.get("kind", "") == "chest": _chest(n)
	else: open_shop(n, 0)

# ---------------- 창고 (맡기기 · 찾기, 한 번에 엽전 5) ----------------
const STORE_FEE := 5
var _store_tab := 0
func open_store(n: Dictionary, tab := -1) -> void:
	if tab >= 0: _store_tab = tab
	var v := open_panel(n.name)
	panel_kind = "store"
	if not P.has("store"): P.store = []
	v.add_child(lab("한 번 맡기거나 찾을 때마다 엽전 %d닢이오.  (엽전 %d)" % [STORE_FEE, P.gold], 17, Color(0.8, 1, 0.75)))
	tabs(v, ["맡기기", "찾기"], _store_tab, func(j): open_store(n, j))
	var a := scroll(v, 300)
	a.add_theme_constant_override("separation", 2)
	if _store_tab == 0:
		if P.bag.is_empty(): a.add_child(lab("맡길 물건이 없습니다.", 18, Color(0.6, 0.6, 0.6)))
		for i in P.bag.size():
			var it: Dictionary = P.bag[i]
			shop_row(a, it.id, item_name(it), "무게 %s · 누르면 맡기기" % G.items[it.id].get("wt", 0), str(STORE_FEE), func(): _store_put(n, i))
	else:
		if P.store.is_empty(): a.add_child(lab("창고가 비어 있습니다.", 18, Color(0.6, 0.6, 0.6)))
		for i in P.store.size():
			var it2: Dictionary = P.store[i]
			shop_row(a, it2.id, item_name(it2), "누르면 찾기", str(STORE_FEE), func(): _store_take(n, i))

func _store_put(n: Dictionary, i: int) -> void:
	if P.gold < STORE_FEE: msg("엽전이 모자랍니다."); return
	P.gold -= STORE_FEE; P.store.append(P.bag[i]); P.bag.remove_at(i)
	main.sfx("coin"); update_hud(); main.save(); open_store(n)

func _store_take(n: Dictionary, i: int) -> void:
	if P.gold < STORE_FEE: msg("엽전이 모자랍니다."); return
	var it: Dictionary = P.store[i]
	if main.weight() + float(G.items[it.id].get("wt", 0)) > main.max_weight(): msg("너무 무거워 더 들 수 없습니다."); return
	P.gold -= STORE_FEE; P.bag.append(it); P.store.remove_at(i)
	main.sfx("coin"); update_hud(); main.save(); open_store(n)

# 경비병: 지금 레벨에 갈 만한 사냥터를 알려 준다
const HUNT := [[1, 2, "수련 마당과 밭담 들판의 들쥐·꼬마 도깨비"], [3, 4, "밭담 들판의 멧돼지와 서빈백사의 들개|서빈백사 북쪽 갯가의 사냥개는 떼로 덤비니 조심하시오."], [5, 6, "하우목동 포구의 늑대·사냥개|사냥개는 먼저 덤비니 조심하시오."], [7, 8, "서북 언덕의 산적|궁수부터 잡는 게 좋소."],
	[9, 10, "비양도의 도깨비나 산담 무덤의 강시|밤에는 무덤에 가지 마시오."], [11, 12, "우도봉의 석장승|느리지만 아주 단단하다오."], [13, 14, "돌칸이 벼랑의 왕거미와 옛 진터"], [15, 99, "동안경굴 깊은 곳|2층에는 소머리를 한 우두귀까지 있다 하오."]]
func _guard(n: Dictionary) -> void:
	var v := open_panel(n.name); panel_kind = "talk"
	v.add_child(lab(n.name + ":", 19, Color(0.55, 0.85, 1)))
	var t := lab("", 18, Color(0.95, 0.95, 0.92)); t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; t.custom_minimum_size = Vector2(380, 0); v.add_child(t)
	for h in HUNT:
		if P.lv >= h[0] and P.lv <= h[1]: var w: PackedStringArray = h[2].split("|"); t.text = "마을 안은 우리가 지키니 안심하시오.\n\n지금 실력이면 %s 쪽이 알맞겠소. %s" % [w[0], w[1] if w.size() > 1 else ""]
	wrap_ko(t, t.text)

# 등대 보물상자: 하루에 한 번 (폰 날짜 기준)
func _chest(n: Dictionary) -> void:
	var today := Time.get_date_string_from_system()
	if P.get("chest", "") == today:
		msg("상자가 비어 있습니다. 내일 다시 채워집니다.", Color(0.8, 0.78, 0.7)); return
	P.chest = today
	var gold := randi_range(300, 500) + int(P.lv) * 30; P.gold += gold
	var pool := [["potion_m", 5], ["potion_l", 2], ["identify", 4], ["teleport", 3], ["ench_arm", 1], ["ench_wpn", 1], ["haste", 3], ["uncurse", 2]]
	var got: Array = pool.pick_random(); P.inv[got[0]] = int(P.inv.get(got[0], 0)) + int(got[1])
	main.sfx("chest", -1.0); msg("낡은 상자에서 엽전 %d, %s × %d을(를) 찾았습니다!" % [gold, G.items[got[0]].name, got[1]], Color(1, 0.86, 0.45))
	update_hud(); main.save()

const INN_FEE := 50
func _inn(n: Dictionary) -> void:
	if P.gold < INN_FEE: msg("엽전이 모자랍니다.", Color(1, 0.6, 0.4)); return
	if P.hp >= P.mhp and P.mp >= P.mmp: msg("아직 쌩쌩하구려. 쉬지 않아도 되겠소.", Color(0.8, 1, 0.75)); return
	P.gold -= INN_FEE; P.hp = P.mhp; P.mp = P.mmp; main.sfx("inn", -2.0); msg("따뜻한 방에서 푹 쉬었습니다. (엽전 -%d)" % INN_FEE, Color(0.6, 1, 0.93))
	update_hud(); main.save(); open_shop(n)

# 사공: 섬 둘레 뱃길 (먼 사냥터까지 걸어 다니는 지루함 덜기). [이름, 칸, 삯, 열리는 레벨]
const SAIL := [["하고수동 해변", Vector2(196, 70), 40, 8], ["검멀레 해변 (동안경굴)", Vector2(182, 234), 80, 12]]
func _sail(d: Array) -> void:
	if P.gold < d[2]: msg("엽전이 모자랍니다. (%d 필요)" % d[2], Color(1, 0.6, 0.4)); return
	P.gold -= d[2]; close_panel(); main.sfx("coin"); main.sail_to(d[1])
	msg("사공 덕배의 배를 타고 %s에 내렸습니다." % d[0], Color(0.6, 1, 0.93))

func _ferry(n: Dictionary) -> void:
	var v := open_panel(n.name)
	panel_kind = "talk"
	var t := lab("", 20, Color(0.8, 1, 0.75)); t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; t.custom_minimum_size = Vector2(380, 0); v.add_child(t)
	if "q12" in P.qdone:
		t.text = "이무기를 잡은 장사가 바로 그대구려! 물때가 좋아지면 성산포까지 모셔다 드리리다.\n\n(탐라 본섬 이야기는 다음 장에서 이어집니다.)"
		v.add_child(btn("우도 이야기 다시 보기", func(): close_panel(); show_ending(), 24, 0, 64))
	else:
		t.text = "요즘 먼바다가 심상치 않아 성산포로는 배를 띄울 수가 없소. 길잡이 복실에게 가 보시오." + ("\n\n섬 둘레라면 태워 드리리다. 돌아올 때는 귀환 부적을 쓰시오." if P.lv >= 8 else "")
	for d in SAIL:
		if P.lv >= d[3]: v.add_child(btn("%s   %d냥" % [d[0], d[2]], func(): _sail(d), 22, 0, 60))
	wrap_ko(t, t.text)

var _shop_tab := 0
func open_shop(n: Dictionary, tab := -1) -> void:
	if tab >= 0: _shop_tab = tab
	var keep := _scroll_pos() if panel_kind == "shop" and tab < 0 else 0
	var v := open_panel(n.name)
	panel_kind = "shop"; _shop_npc = n
	if n.get("id", "") == "shop":   # 주막: 하룻밤 묵으면 체력·기력이 가득
		var ih := HBoxContainer.new(); v.add_child(ih)
		var il := lab("어서 오시오.  (엽전 %d)" % P.gold, 17, Color(0.85, 0.8, 0.7)); il.size_flags_horizontal = Control.SIZE_EXPAND_FILL; ih.add_child(il)
		ih.add_child(btn("묵어가기 %d냥" % INN_FEE, func(): _inn(n), 17, 158, 40))
	else: v.add_child(lab("어서 오시오.  (가진 엽전 %d)" % P.gold, 17, Color(0.85, 0.8, 0.7)))
	tabs(v, ["사기", "팔기"], _shop_tab, func(j): open_shop(n, j))
	var s := scroll(v, 268 if n.get("id", "") == "shop" else 282)
	s.add_theme_constant_override("separation", 2)
	if _shop_tab == 0:
		for id in n.sells:
			var it: Dictionary = G.items[id]
			shop_row(s, id, it.name, item_sub(id), str(it.price), func(): buy(n, id), main.grade_col(id), P.gold < it.price, compare(id))
	else:
		if P.bag.is_empty() and P.inv.is_empty(): s.add_child(lab("팔 물건이 없습니다.", 18, Color(0.6, 0.6, 0.6)))
		for i in P.bag.size():
			var eq: Dictionary = P.bag[i]
			var price := int(G.items[eq.id].price / 4) + 10
			shop_row(s, eq.id, item_name(eq), item_sub(eq.id, eq), str(price), func(): sell(n, i, price), Color(0.95, 0.92, 0.85), false, compare(eq.id, eq))
		for id in P.inv:
			var p1 := maxi(1, int(G.items[id].price / 4))
			var have := int(P.inv[id])
			shop_row(s, id, "%s (%d)" % [G.items[id].name, have], item_sub(id), str(p1), func(): ask_count("%s 팔기" % G.items[id].name, have, p1, func(c): sell_inv(n, id, c, p1)))
	_scroll_to(panel, keep)

func buy(n: Dictionary, id: String) -> void:
	var it: Dictionary = G.items[id]
	if P.gold < it.price: msg("엽전이 모자랍니다. (%d 필요)" % it.price, Color(1, 0.6, 0.4)); main.sfx("click", -6.0); return
	var room := int((main.max_weight() - main.weight()) / maxf(0.1, float(it.get("wt", 1))))
	if room < 1: msg("더 이상 들 수 없습니다. (무게 초과)", Color(1, 0.6, 0.4)); return
	if it.has("slot"): buy_n(n, id, 1)
	else: ask_count("%s 사기" % it.name, mini(99, mini(room, int(P.gold / it.price))), int(it.price), func(c): buy_n(n, id, c))

func buy_n(n: Dictionary, id: String, c: int) -> void:
	var it: Dictionary = G.items[id]
	if c < 1 or P.gold < it.price * c: return
	P.gold -= it.price * c
	if it.has("slot"): P.bag.append(main.mk(id))
	else: P.inv[id] = int(P.inv.get(id, 0)) + c
	msg("%s%s 구입 (엽전 -%d)" % [it.name, " (%d)" % c if c > 1 else "", it.price * c], Color(0.8, 1, 0.93)); main.sfx("coin")
	update_hud(); open_shop(n)

func sell(n: Dictionary, i: int, price: int, sure := false) -> void:
	var e: Dictionary = P.bag[i]
	if not sure and (int(e.get("en", 0)) > 0 or int(G.items[e.id].get("grade", 0)) >= 1 or (e.get("idd", true) and int(e.get("bc", 0)) == 1)):   # 귀한 물건은 한 번 더 묻는다
		var m := _modal(0.45); var v := window(m, "정말 파시겠소?", Vector2(-230, -130), 460)
		v.add_child(lab("%s  (엽전 %d)" % [item_name(e), price], 20, main.grade_col(e.id)))
		var h := HBoxContainer.new(); h.add_theme_constant_override("separation", 12); v.add_child(h)
		h.add_child(btn("판다", func(): m.queue_free(); sell(n, i, price, true), 24, 200, 60)); h.add_child(btn("그만둔다", func(): m.queue_free(), 24, 200, 60)); return
	main.sfx("coin")
	msg("%s 판매 (+%d)" % [item_name(P.bag[i]), price], Color(1, 0.82, 0.4))
	P.bag.remove_at(i); P.gold += price
	update_hud(); open_shop(n)

# 사고팔 때 목록이 맨 위로 튀지 않게: 열려 있던 목록 위치 기억·되돌리기
func _scroll_pos() -> int:
	var a := panel.find_children("*", "ScrollContainer", true, false) if panel else []
	return a[0].scroll_vertical if a.size() > 0 else 0

func _scroll_to(p: Control, y: int) -> void:
	if y <= 0: return
	await get_tree().process_frame
	if not is_instance_valid(p) or p.is_queued_for_deletion(): return
	var a := p.find_children("*", "ScrollContainer", true, false)
	if a.size() > 0: a[0].scroll_vertical = y

func sell_inv(n: Dictionary, id: String, c: int, price: int) -> void:
	c = mini(c, int(P.inv.get(id, 0)))
	if c <= 0: return
	P.inv[id] = int(P.inv[id]) - c
	if int(P.inv[id]) <= 0: P.inv.erase(id)
	P.gold += c * price; main.sfx("coin")
	msg("%s (%d) 판매 (+%d)" % [G.items[id].name, c, c * price], Color(1, 0.82, 0.4))
	update_hud(); open_shop(n); main.save()

# 몇 개인지 고르는 작은 창 (1개뿐이면 바로 처리)
var count_win: Control
func ask_count(title: String, mx: int, price: int, cb: Callable) -> void:
	if mx <= 1: cb.call(mx); return
	if count_win: count_win.queue_free()
	var m := _modal(0.45); count_win = m
	var v := window(m, title, Vector2(-230, -170), 460)
	var st := {"n": 1}
	var l := lab("", 28, GOLD); l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; v.add_child(l)
	var show := func(): l.text = "%d / %d개%s" % [st.n, mx, ("   엽전 %d" % (st.n * price)) if price > 0 else ""]
	show.call()
	var h := HBoxContainer.new(); h.add_theme_constant_override("separation", 6); h.alignment = BoxContainer.ALIGNMENT_CENTER; v.add_child(h)
	for e in [["-10", -10], ["-1", -1], ["+1", 1], ["+10", 10], ["전부", mx]]:
		h.add_child(btn(e[0], func(): st.n = clampi(st.n + e[1], 1, mx); main.sfx("click", -6.0); show.call(), 19, 72, 52))
	var h2 := HBoxContainer.new(); h2.add_theme_constant_override("separation", 10); h2.alignment = BoxContainer.ALIGNMENT_CENTER; v.add_child(h2)
	h2.add_child(btn("확인", func(): close_count(); cb.call(st.n), 22, 180, 60))
	h2.add_child(btn("취소", close_count, 22, 180, 60))

func close_count() -> void:
	if count_win: count_win.queue_free(); count_win = null

# 폰 뒤로 가기: 맨 위 창부터 하나씩 닫고, 닫을 창이 없으면 끝낼지 묻는다
var quit_win: Control
var _quit_paused := false
func go_back() -> void:
	if quit_win: _close_quit(); return
	if count_win: close_count(); return
	if menu_node: close_menu(); return
	if map_win: open_map(); return
	if panel: close_panel(); return
	if title_node and c_name: title_node.queue_free(); title_node = null; c_name = null; show_title(); return
	_quit_paused = main.paused; main.paused = true
	var m := _modal(0.55); quit_win = m
	var v := window(m, "알림", Vector2(-240, -140), 480)
	var l := lab("게임을 끝내시겠습니까?", 24); l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; v.add_child(l)
	var h := HBoxContainer.new(); h.add_theme_constant_override("separation", 10); h.alignment = BoxContainer.ALIGNMENT_CENTER; v.add_child(h)
	h.add_child(btn("끝내기", func(): main.save(); get_tree().quit(), 22, 190, 62))
	h.add_child(btn("계속하기", _close_quit, 22, 190, 62))

func _close_quit() -> void:
	if quit_win: quit_win.queue_free(); quit_win = null
	main.paused = _quit_paused

func _talk(n: Dictionary) -> void:
	var q = main.quest_now()
	var v := open_panel(n.name)
	panel_kind = "talk"
	v.add_child(lab(n.name + ":", 19, Color(0.55, 0.85, 1)))
	var t := lab("", 18, Color(0.95, 0.95, 0.92))
	t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	t.custom_minimum_size = Vector2(380, 0)
	v.add_child(t)
	if q == null:
		t.text = "우도를 구한 장사여, 고맙소. 천진 나루의 사공 덕배를 찾아가 보시오. 탐라 본섬이 그대를 기다리고 있소."
		wrap_ko(t, t.text); return
	if P.qid != q.id:
		t.text = q.talk
		v.add_child(btn("맡겠소", func(): P.qid = q.id; P.qcnt = 0; main.sfx("quest_new", -3.0); msg("[%s] 시작" % q.hud, Color(0.6, 1, 0.93)); update_quest(); close_panel(), 26, 0, 70))
	elif main.quest_ready(q):
		t.text = q.done
		v.add_child(lab("보상: " + _reward_text(q.reward), 21, GOLD))
		v.add_child(btn("보상 받기", func(): close_panel(); _reward(q); if q.id != "q12": _talk(n), 26, 0, 70))
	else:
		t.text = q.talk + "\n\n(아직 끝나지 않았소.)"
	wrap_ko(t, t.text)

func _reward_text(r: Dictionary) -> String:
	var a := []
	if r.has("gold"): a.append("엽전 %d" % r.gold)
	if r.has("exp"): a.append("경험치 %d" % r.exp)
	if r.has("item"): a.append(G.items[r.item].name)
	for id in r.get("inv", {}): a.append("%s × %d" % [G.items[id].name, r.inv[id]])
	return ", ".join(a)

func _reward(q: Dictionary) -> void:
	var r: Dictionary = q.reward
	if q.goal.has("item"):   # 구해 온 물건을 건넨다
		P.inv[q.goal.item] = int(P.inv.get(q.goal.item, 0)) - int(q.goal.n)
		if int(P.inv[q.goal.item]) <= 0: P.inv.erase(q.goal.item)
	if r.has("gold"): P.gold += r.gold
	if r.has("item"): P.bag.append(main.mk(r.item))
	for id in r.get("inv", {}): P.inv[id] = int(P.inv.get(id, 0)) + int(r.inv[id])
	main.sfx("quest_done", -2.0); P.qdone.append(q.id); P.qid = ""; P.qcnt = 0
	msg("보상: " + _reward_text(r), Color(1, 0.82, 0.4))
	if r.has("exp"): main.gain_exp(int(r.exp))
	if r.has("item"): msg("소지품에서 %s을(를) 착용해 보시오." % G.items[r.item].name, Color(0.4, 0.8, 1))
	update_hud(); update_quest(); main.save()
	if q.id == "q12": show_ending()

# ---------------- 죽음 · 이야기 창 ----------------
var last_modal: Control
func _modal(dark := 0.72) -> Control:
	var c := ColorRect.new(); last_modal = c; c.color = Color(0, 0, 0, dark); c.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(c)
	return c

func show_death() -> void:
	close_panel()
	var c := _modal(0.6)
	var v := window(c, "알림", Vector2(-260, -150), 520)
	var t := lab("죽었습니다.", 40, Color(1, 0.4, 0.35), true); t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; v.add_child(t)
	var s2 := lab("다시 시작하시겠습니까?", 24); s2.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; v.add_child(s2)
	v.add_child(btn("마을에서 다시 시작", func(): c.queue_free(); main.revive(), 28, 0, 76))

func _story(lines: Array, title: String, button: String, done: Callable, extra := "") -> void:
	var c := _modal(0.93)
	var v := VBoxContainer.new(); v.set_anchors_preset(Control.PRESET_CENTER); v.position = Vector2(-420, -250); v.custom_minimum_size = Vector2(840, 0)
	v.add_theme_constant_override("separation", 14); c.add_child(v)
	var hd := header(title); hd.custom_minimum_size = Vector2(0, 80); v.add_child(hd)
	var gap := Control.new(); gap.custom_minimum_size = Vector2(0, 10); v.add_child(gap)
	var k := 0
	for ln in lines:
		var l := lab(ln, 25, Color(0.9, 0.86, 0.76), true); l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.modulate.a = 0.0; v.add_child(l)
		create_tween().tween_property(l, "modulate:a", 1.0, 0.9).set_delay(0.5 + k * 0.7); k += 1
	if extra != "":
		var e := lab(extra, 21, Color(0.7, 1, 0.92)); e.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; v.add_child(e)
	var g2 := Control.new(); g2.custom_minimum_size = Vector2(0, 16); v.add_child(g2)
	var b := btn(button, func(): c.queue_free(); done.call(), 28, 0, 72); v.add_child(b)
	b.modulate.a = 0.0; create_tween().tween_property(b, "modulate:a", 1.0, 0.6).set_delay(0.6 + k * 0.7)

func show_intro() -> void:
	main.paused = true
	_story(["숙종 임금 시절, 탐라 동쪽 끝 작은 섬 우도.", "언제부턴가 들판엔 들짐승이, 언덕엔 산적이,", "밤의 무덤엔 해골이 일어나기 시작했다.", "바다마저 사나워져 본섬으로 가는 배도 끊긴 지 오래.",
		"이름 없는 무관 %s, 천진 마을에 첫발을 딛다." % P.name], "제1장  우도", "섬으로 들어가기", func(): main.paused = false; msg("길잡이 복실에게 말을 걸어 보세요. (머리 위 !)", Color(0.7, 1, 0.92)))

func show_ending() -> void:
	main.paused = true
	main.music_lock = "ending"; main._play_bgm("ending")
	var sec := int(P.get("play", 0.0))
	var stat := "%s  Lv.%d   ·   잡은 몬스터 %d   ·   쓰러진 횟수 %d   ·   걸린 시간 %d시간 %d분" % [P.name, P.lv, int(P.get("kills", 0)), int(P.get("deaths", 0)), sec / 3600, (sec / 60) % 60]
	_story(["새끼 이무기가 쓰러지자 동안경굴의 바닷물이 잠잠해졌다.", "들판엔 다시 보리가 익고, 해녀들은 불턱에 불을 지폈다.", "천진 나루에 오랜만에 돛이 오른다.", "물 건너 탐라 본섬, 성산포가 그대를 부른다."],
		"제1장  우도 — 완(完)", "계속 사냥하기", func(): main.paused = false; main.music_lock = "", "\n" + stat + "\n\n다음 장: 탐라 본섬 (준비 중)")

# ---------------- 시작 화면 ----------------
var title_node: Control
func show_title() -> void:
	hud.visible = false
	main._play_bgm("title")
	if title_node: title_node.queue_free()
	title_node = Control.new(); title_node.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(title_node); title_node.size = get_viewport().get_visible_rect().size
	var bg := TextureRect.new(); bg.texture = T("title_bg"); bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED; bg.set_anchors_preset(Control.PRESET_FULL_RECT); title_node.add_child(bg)
	var lg := TextureRect.new(); lg.texture = T("title_logo"); lg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	lg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED; lg.set_anchors_preset(Control.PRESET_CENTER_TOP)
	lg.position = Vector2(-300, 24); lg.size = Vector2(600, 225); title_node.add_child(lg)
	var ver := lab(("빌드 %d  제1장 우도" % main.BUILD) if main.BUILD > 0 else "제1장 우도", 16, Color(0.8, 0.74, 0.62))
	ver.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT); ver.position = Vector2(-180, -34); title_node.add_child(ver)
	var v := VBoxContainer.new(); v.add_theme_constant_override("separation", 14)
	v.set_anchors_preset(Control.PRESET_CENTER_BOTTOM); v.position = Vector2(-190, -250); v.custom_minimum_size = Vector2(380, 0)
	title_node.add_child(v)
	var start := btn("게임 시작", func(): pass, 30, 380, 84)
	v.add_child(start)
	start.pressed.connect(func():
		main.sfx("click")
		start.queue_free()
		if P.name != "": v.add_child(btn("이어 하기", func(): _begin(), 28, 380, 84))
		v.add_child(btn("새로 하기", show_create, 28, 380, 84)))

func _begin() -> void:
	if title_node: title_node.queue_free(); title_node = null
	main.sfx("click")
	hud.visible = true
	main.start_game()
	msg("탐라도에 오신 것을 환영합니다.", GOLD)

var c_cls := "mugwan"
var c_stats := {}
var c_left := 0
var c_left_lb: Label
const USED_STATS := ["str", "dex", "con"]
var c_name: LineEdit
func show_create() -> void:
	if title_node: title_node.queue_free()
	title_node = Control.new(); title_node.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(title_node); title_node.size = get_viewport().get_visible_rect().size
	_pick_class(c_cls)

func _pick_class(cls: String) -> void:
	c_cls = cls
	var ci: Dictionary = G.class_info[cls]
	c_stats = ci.base.duplicate(); c_left = int(ci.bonus)
	_draw_create()

const CLASS_PIC := {"mugwan": "class_mugwan", "imgeum": "class_imgeum", "seonnyeo": "class_seonnyeo", "dosa": "class_dosa"}
func _draw_create() -> void:
	var old_name := c_name.text if c_name else ""
	for ch in title_node.get_children(): ch.queue_free()
	var bg := TextureRect.new(); bg.texture = T("create_bg"); bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED; bg.set_anchors_preset(Control.PRESET_FULL_RECT); title_node.add_child(bg)
	# 왼쪽: 돌 단 위에 선 직업 그림
	var cp := TextureRect.new(); cp.texture = T(CLASS_PIC.get(c_cls, "class_mugwan")); cp.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	cp.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED; cp.set_anchors_preset(Control.PRESET_CENTER_LEFT)
	cp.position = Vector2(262, -330); cp.size = Vector2(300, 600); title_node.add_child(cp)
	var cn := lab(G.class_info[c_cls].name, 30, GOLD, true); cn.set_anchors_preset(Control.PRESET_CENTER_LEFT)
	cn.position = Vector2(262, 278); cn.size = Vector2(300, 40); cn.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; title_node.add_child(cn)
	# 오른쪽: 생성 창
	var v := window(title_node, "캐릭터 생성", Vector2(-690, -330), 640, Control.PRESET_CENTER_RIGHT)
	var grid := GridContainer.new(); grid.columns = 4; grid.add_theme_constant_override("h_separation", 8)
	v.add_child(grid)
	for cls in G.class_info:
		var ci: Dictionary = G.class_info[cls]
		var b := btn(ci.name, func(): _pick_class(cls), 21, 136, 54)
		if cls == c_cls: b.add_theme_stylebox_override("normal", sbt("btn_small", 18, 12, 12, 4, Color(1.3, 1.1, 0.8)))
		grid.add_child(b)
	var d := lab(G.class_info[c_cls].desc + ("" if G.class_info[c_cls].ready else "   (준비 중)"), 18, Color(0.85, 0.8, 0.7))
	v.add_child(d)
	var sg := GridContainer.new(); sg.columns = 2; sg.add_theme_constant_override("h_separation", 30); sg.add_theme_constant_override("v_separation", 4); v.add_child(sg)
	for k in G.stat_names:
		var h := HBoxContainer.new(); h.add_theme_constant_override("separation", 6); sg.add_child(h)
		var l := lab("%s  %d" % [G.stat_names[k], c_stats[k]], 22, Color(0.95, 0.9, 0.8), true); l.custom_minimum_size = Vector2(130, 0); h.add_child(l)
		if not (k in USED_STATS): l.modulate = Color(0.62, 0.6, 0.56); continue   # 아직 쓰임새가 없는 능력치는 고정
		var base: int = G.class_info[c_cls].base[k]
		var m := btn("－", func(): c_stats[k] -= 1; c_left += 1; _draw_create(), 22, 50, 48); m.disabled = c_stats[k] <= base; h.add_child(m)
		var pl := btn("＋", func(): c_stats[k] += 1; c_left -= 1; _draw_create(), 22, 50, 48); pl.disabled = c_left <= 0 or c_stats[k] >= 18; h.add_child(pl)
	c_left_lb = lab("남은 능력치  %d" % c_left, 20, Color(0.7, 1, 0.92), true); v.add_child(c_left_lb)
	c_name = LineEdit.new()
	c_name.placeholder_text = "이름 (2~8자)"
	c_name.text = old_name
	c_name.max_length = 8
	c_name.add_theme_font_size_override("font_size", 24)
	c_name.add_theme_font_override("font", serif)
	c_name.add_theme_stylebox_override("normal", sbt("slot_cell", 8, 8, 18, 8))
	c_name.add_theme_stylebox_override("focus", sbt("slot_equip", 8, 8, 18, 8))
	c_name.custom_minimum_size = Vector2(0, 58)
	v.add_child(c_name)
	var hb := HBoxContainer.new(); hb.add_theme_constant_override("separation", 10); v.add_child(hb)
	var go := btn("생성", _create_done, 26, 380, 72); go.disabled = not G.class_info[c_cls].ready
	hb.add_child(go)
	hb.add_child(btn("뒤로", func(): title_node.queue_free(); title_node = null; c_name = null; show_title(), 21, 120, 60))

func _create_done() -> void:
	var nm := c_name.text.strip_edges()
	if nm.length() < 2: c_name.placeholder_text = "이름을 2자 이상 적어 주세요"; return
	if c_left > 0:
		c_left_lb.text = "남은 능력치  %d  — 모두 나눠 주세요" % c_left; c_left_lb.add_theme_color_override("font_color", Color(1, 0.55, 0.42)); main.sfx("click"); return
	main.P = main.new_player(nm, c_cls, c_stats)
	var hp: Dictionary = main.home_pos(); main.enter_map("tamra", Vector2(hp.x, hp.y))
	main.save()
	c_name = null
	_begin()
	show_intro()
