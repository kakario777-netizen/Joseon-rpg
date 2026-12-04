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
	root = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	_build_hud()

# ---------------- 꾸밈 ----------------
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
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	l.add_theme_constant_override("outline_size", 6)
	if use_serif: l.add_theme_font_override("font", serif)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

func btn(t: String, cb: Callable, size := 26, w := 0, h := 64) -> Button:
	var b := Button.new()
	b.text = t
	b.add_theme_font_size_override("font_size", size)
	b.add_theme_font_override("font", serif)
	b.add_theme_color_override("font_color", Color(1, 0.93, 0.78))
	b.add_theme_color_override("font_disabled_color", Color(0.5, 0.47, 0.42))
	b.add_theme_stylebox_override("normal", box(Color(0.22, 0.13, 0.08, 0.95), Color(0.75, 0.58, 0.3), 8))
	b.add_theme_stylebox_override("hover", box(Color(0.3, 0.18, 0.1, 0.95), GOLD, 8))
	b.add_theme_stylebox_override("pressed", box(Color(0.42, 0.25, 0.1, 0.98), GOLD, 8))
	b.add_theme_stylebox_override("disabled", box(Color(0.15, 0.12, 0.1, 0.9), Color(0.35, 0.3, 0.25), 8))
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	b.custom_minimum_size = Vector2(w, h)
	b.pressed.connect(cb)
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

# ---------------- 상태창 · 버튼 ----------------
func _build_hud() -> void:
	hud = Control.new()
	hud.set_anchors_preset(Control.PRESET_FULL_RECT)
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(hud)
	# 왼쪽 위 상태
	var st := PanelContainer.new()
	st.add_theme_stylebox_override("panel", box(Color(0.06, 0.045, 0.035, 0.78)))
	st.position = Vector2(14, 40)
	st.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(st)
	var v := VBoxContainer.new(); v.add_theme_constant_override("separation", 3); st.add_child(v)
	var top := HBoxContainer.new(); v.add_child(top)
	name_lb = lab("", 26, GOLD, true); top.add_child(name_lb)
	var sp := Control.new(); sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL; top.add_child(sp)
	gold_lb = lab("", 22, Color(1, 0.85, 0.45)); top.add_child(gold_lb)
	for row in [["체력", Color(0.78, 0.13, 0.12)], ["기력", Color(0.18, 0.38, 0.85)], ["경험", Color(0.85, 0.7, 0.2)]]:
		var h := HBoxContainer.new(); h.add_theme_constant_override("separation", 8); v.add_child(h)
		h.add_child(lab(row[0], 18, Color(0.85, 0.8, 0.7)))
		var ov := Control.new(); ov.custom_minimum_size = Vector2(250, 20); h.add_child(ov)
		var b := bar(row[1]); ov.add_child(b)
		var l := lab("", 15); l.position = Vector2(0, -2); l.size = Vector2(250, 20); l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		ov.add_child(l)
		match row[0]:
			"체력": hp_bar = b; hp_lb = l
			"기력": mp_bar = b; mp_lb = l
			_: exp_bar = b; exp_lb = l
	# 지역 이름
	zone_lb = lab("", 26, Color(1, 0.92, 0.75), true)
	zone_lb.set_anchors_preset(Control.PRESET_CENTER_TOP)
	zone_lb.position = Vector2(-200, 6); zone_lb.size = Vector2(400, 34)
	zone_lb.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hud.add_child(zone_lb)
	# 퀘스트
	quest_lb = lab("", 21, Color(0.7, 1, 0.92))
	quest_lb.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	quest_lb.position = Vector2(-330, 52); quest_lb.size = Vector2(316, 80)
	quest_lb.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	quest_lb.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hud.add_child(quest_lb)
	# 기록
	log_box = VBoxContainer.new()
	log_box.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	log_box.position = Vector2(14, -350); log_box.size = Vector2(470, 220)
	log_box.alignment = BoxContainer.ALIGNMENT_END
	log_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(log_box)
	# 아래 버튼
	var bb := HBoxContainer.new()
	bb.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	bb.position = Vector2(14, -110); bb.add_theme_constant_override("separation", 10)
	hud.add_child(bb)
	bb.add_child(btn("가방", open_bag, 24, 104, 84))
	pot_btn = btn("회복", func(): main.use_potion(), 22, 112, 84); bb.add_child(pot_btn)
	ret_btn = btn("귀환", func(): main.use_return(), 22, 112, 84); bb.add_child(ret_btn)
	bb.add_child(btn("저장", func(): main.save(); msg("저장했습니다."), 22, 96, 84))
	var atk := btn("공격", func(): main.attack_button(), 34, 170, 170)
	var rs := box(Color(0.45, 0.1, 0.07, 0.95), GOLD, 85, 3)
	atk.add_theme_stylebox_override("normal", rs)
	var rp := box(Color(0.65, 0.16, 0.08, 0.98), Color(1, 0.9, 0.6), 85, 3)
	atk.add_theme_stylebox_override("pressed", rp); atk.add_theme_stylebox_override("hover", rs)
	atk.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	atk.position = Vector2(-196, -210)
	hud.add_child(atk)
	hud.visible = false

func update_hud() -> void:
	name_lb.text = "%s  Lv.%d" % [P.name, P.lv]
	gold_lb.text = "엽전 %d" % P.gold
	hp_bar.max_value = P.mhp; hp_bar.value = max(0, P.hp); hp_lb.text = "%d / %d" % [max(0, P.hp), P.mhp]
	mp_bar.max_value = P.mmp; mp_bar.value = P.mp; mp_lb.text = "%d / %d" % [P.mp, P.mmp]
	var need: int = main.need_exp()
	exp_bar.max_value = need; exp_bar.value = P.exp; exp_lb.text = "%.2f%%" % (100.0 * P.exp / need)
	var pots := int(P.inv.get("potion_s", 0)) + int(P.inv.get("potion_m", 0)) + int(P.inv.get("potion_l", 0))
	pot_btn.text = "회복\n%d" % pots
	ret_btn.text = "귀환\n%d" % int(P.inv.get("return_tal", 0))

func update_quest() -> void:
	var q = main.quest_now()
	if q == null: quest_lb.text = ""; return
	if P.qid != q.id: quest_lb.text = "! 길잡이 복실과 대화하세요"; return
	if main.quest_ready(q): quest_lb.text = "[%s] 완료\n→ 길잡이 복실에게" % q.hud; return
	if q.goal.has("level"): quest_lb.text = "[%s]\n레벨 %d / %d" % [q.hud, P.lv, q.goal.level]
	else: quest_lb.text = "[%s]\n%d / %d" % [q.hud, P.qcnt, q.goal.n]

var buff_lb: Label
func update_buff(t: float) -> void:
	if buff_lb == null:
		buff_lb = lab("", 21, Color(0.5, 1, 0.5)); buff_lb.position = Vector2(20, 168); hud.add_child(buff_lb)
	buff_lb.text = ("가속  %d:%02d" % [int(t) / 60, int(t) % 60]) if t > 0 else ""

func update_zone(z: String) -> void:
	if z == _zone: return
	_zone = z; zone_lb.text = z

# 조사 고르기: "막쇠이(가)" → "막쇠가", "쌍수도을(를)" → "쌍수도를"
const JOSA := {"이(가)": ["이", "가"], "을(를)": ["을", "를"], "은(는)": ["은", "는"], "과(와)": ["과", "와"], "으로(로)": ["으로", "로"]}
func josa(t: String) -> String:
	for k in JOSA:
		var i := t.find(k)
		while i > 0:
			var c := t.unicode_at(i - 1)
			var last := (c - 0xAC00) % 28 if c >= 0xAC00 and c <= 0xD7A3 else (0 if not (c >= 48 and c <= 57) else 1)
			t = t.substr(0, i) + (JOSA[k][0] if last != 0 else JOSA[k][1]) + t.substr(i + k.length())
			i = t.find(k)
	return t

func msg(t: String, col := Color(0.92, 0.9, 0.85)) -> void:
	t = josa(t)
	var l := lab(t, 20, col)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(470, 0)
	log_box.add_child(l)
	while log_box.get_child_count() > 6: log_box.get_child(0).free()
	var tw := l.create_tween()
	tw.tween_interval(6.0); tw.tween_property(l, "modulate:a", 0.0, 1.5); tw.tween_callback(l.queue_free)

# ---------------- 창 ----------------
func close_panel() -> void:
	if panel: panel.queue_free(); panel = null

func open_panel(title: String, wide := 620) -> VBoxContainer:
	close_panel()
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.35)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.gui_input.connect(func(e): if e is InputEventScreenTouch and e.pressed: close_panel())
	root.add_child(dim)
	panel = dim
	var pc := PanelContainer.new()
	pc.add_theme_stylebox_override("panel", box(Color(0.09, 0.065, 0.045, 0.97), Color(0.75, 0.58, 0.3), 12, 3))
	pc.set_anchors_preset(Control.PRESET_CENTER)
	pc.custom_minimum_size = Vector2(wide, 0)
	pc.position = Vector2(-wide / 2.0, -330)
	dim.add_child(pc)
	var v := VBoxContainer.new(); v.add_theme_constant_override("separation", 10); pc.add_child(v)
	var h := HBoxContainer.new(); v.add_child(h)
	var t := lab(title, 32, GOLD, true); t.size_flags_horizontal = Control.SIZE_EXPAND_FILL; h.add_child(t)
	h.add_child(btn("닫기", close_panel, 22, 90, 50))
	var line := ColorRect.new(); line.color = Color(0.6, 0.45, 0.22, 0.7); line.custom_minimum_size = Vector2(0, 2); v.add_child(line)
	return v

func scroll(v: VBoxContainer, h := 470) -> VBoxContainer:
	var sc := ScrollContainer.new()
	sc.custom_minimum_size = Vector2(0, h)
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(sc)
	var inner := VBoxContainer.new(); inner.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	inner.add_theme_constant_override("separation", 8)
	sc.add_child(inner)
	return inner

func row(parent: Control, text: String, sub: String, buttons: Array, col := Color(0.95, 0.92, 0.85)) -> void:
	var h := HBoxContainer.new(); h.add_theme_constant_override("separation", 8); parent.add_child(h)
	var tv := VBoxContainer.new(); tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL; h.add_child(tv)
	tv.add_child(lab(text, 25, col))
	if sub != "": tv.add_child(lab(sub, 18, Color(0.75, 0.7, 0.62)))
	for b in buttons: h.add_child(b)

func item_name(eq) -> String:
	return main.item_label(eq)

func item_sub(id: String) -> String:
	var it: Dictionary = G.items[id]
	var g := int(it.get("grade", 0))
	var t := ""
	match it.type:
		"weapon": t = "공격 %d~%d%s%s · 안전 +%d" % [it.dmg[0], it.dmg[1], " · 은" if it.get("silver", false) else "", (" · 언데드 +%d" % it.undead) if it.has("undead") else "", it.safe]
		"armor": t = "%s 방어 %d · 안전 +%d" % ["투구" if it.slot == "helm" else "갑옷", it.ac, it.safe]
		"acc":
			var a := []
			if it.has("str"): a.append("힘 +%d" % it.str)
			if it.has("hp"): a.append("체력 +%d" % it.hp)
			if it.has("ac"): a.append("방어 +%d" % it.ac)
			t = "가락지 · " + ", ".join(a)
		"potion": t = "체력 %d 회복" % it.heal
		"haste": t = "5분 동안 걸음·공격이 빨라짐"
		"teleport": t = "이 땅 어딘가로 순간이동"
		"return": t = "마을로 돌아감"
		"enchant_w": t = "무기 %s 강화" % ("+1~3" if it.get("bless", false) else "+1")
		"enchant_a": t = "갑옷·투구 %s 강화" % ("+1~3" if it.get("bless", false) else "+1")
	return t

# ---------------- 가방 ----------------
const SN := {"wpn": "무기", "arm": "갑옷", "helm": "투구", "ring": "가락지"}
const CELL := 74
var sel := {}            # 고른 칸: {"k": "gold"/"inv"/"bag"/"eq", "v": id·번호·자리}
var _icons := {}

func icon_tex(id: String):
	if not _icons.has(id):
		var p := "res://assets/icons/%s.png" % id
		_icons[id] = load(p) if ResourceLoader.exists(p) else null
	return _icons[id]

func _slot(id: String, count: int, en: int, picked: bool, cb: Callable, size := CELL) -> Control:
	# 리니지식 아이템 칸: 그림 + 개수 + 강화 수치
	var b := Button.new()
	b.custom_minimum_size = Vector2(size, size)
	b.add_theme_stylebox_override("normal", box(Color(0.05, 0.04, 0.03, 0.95), GOLD if picked else Color(0.35, 0.28, 0.18), 4, 3 if picked else 1))
	b.add_theme_stylebox_override("hover", box(Color(0.08, 0.06, 0.04, 0.95), GOLD, 4, 2))
	b.add_theme_stylebox_override("pressed", box(Color(0.12, 0.09, 0.05, 0.95), GOLD, 4, 3))
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	b.pressed.connect(cb)
	if id != "":
		var t = icon_tex(id)
		if t:
			var tr := TextureRect.new(); tr.texture = t
			tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			tr.set_anchors_preset(Control.PRESET_FULL_RECT); tr.offset_left = 5; tr.offset_top = 5; tr.offset_right = -5; tr.offset_bottom = -5
			tr.mouse_filter = Control.MOUSE_FILTER_IGNORE; b.add_child(tr)
		else:   # 그림이 오기 전 임시: 이름 두 글자
			var nm: String = G.items[id].name
			var l := lab(nm.substr(0, 2) if nm.length() <= 3 else nm.substr(nm.length() - 2, 2), 22, Color(0.85, 0.8, 0.7), true)
			l.set_anchors_preset(Control.PRESET_FULL_RECT); l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			b.add_child(l)
		if count > 1:
			var c := lab(str(count), 17); c.position = Vector2(size - 40, size - 24); c.size = Vector2(36, 22)
			c.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT; b.add_child(c)
		if en > 0:
			var e := lab("+%d" % en, 17, Color(0.55, 0.85, 1)); e.position = Vector2(4, 1); b.add_child(e)
	return b

func open_bag() -> void:
	var v := open_panel("소지품", 760)
	# 착용 칸
	var top := HBoxContainer.new(); top.add_theme_constant_override("separation", 14); v.add_child(top)
	for slot in main.SLOTS:
		var col := VBoxContainer.new(); col.add_theme_constant_override("separation", 2); top.add_child(col)
		var eq = P.get(slot)
		col.add_child(_slot(eq.id if eq != null else "", 1, int(eq.en) if eq != null else 0, sel.get("k") == "eq" and sel.get("v") == slot, func(): _pick("eq", slot), 82))
		var l := lab(SN[slot], 17, Color(0.7, 0.65, 0.55)); l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; col.add_child(l)
	var st := lab("힘 %d  민첩 %d  체력 %d\n방어 %d" % [main.pstr(), P.dex, P.con, main.player_ac()], 19, Color(0.85, 0.8, 0.7))
	top.add_child(st)
	# 가방 칸 (8줄 칸)
	var sc := ScrollContainer.new(); sc.custom_minimum_size = Vector2(0, 250); sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(sc)
	var grid := GridContainer.new(); grid.columns = 9
	grid.add_theme_constant_override("h_separation", 6); grid.add_theme_constant_override("v_separation", 6); sc.add_child(grid)
	grid.add_child(_slot("yeopjeon", int(P.gold), 0, sel.get("k") == "gold", func(): _pick("gold", ""), CELL))
	for id in P.inv:
		grid.add_child(_slot(id, int(P.inv[id]), 0, sel.get("k") == "inv" and sel.get("v") == id, func(): _pick("inv", id)))
	for i in P.bag.size():
		var eq: Dictionary = P.bag[i]
		grid.add_child(_slot(eq.id, 1, int(eq.en), sel.get("k") == "bag" and sel.get("v") == i, func(): _pick("bag", i)))
	for i in max(0, 27 - grid.get_child_count()):
		grid.add_child(_slot("", 0, 0, false, func(): pass))
	# 설명 + 버튼
	var info := HBoxContainer.new(); info.custom_minimum_size = Vector2(0, 96); v.add_child(info)
	var tv := VBoxContainer.new(); tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL; info.add_child(tv)
	var bs := HBoxContainer.new(); bs.add_theme_constant_override("separation", 6); info.add_child(bs)
	match sel.get("k", ""):
		"gold":
			tv.add_child(lab("엽전 (%d)" % P.gold, 24))
		"inv":
			var id: String = sel.v
			if not P.inv.has(id): sel = {}; open_bag(); return
			var it: Dictionary = G.items[id]
			tv.add_child(lab("%s (%d)" % [it.name, P.inv[id]], 24)); tv.add_child(lab(item_sub(id), 18, Color(0.75, 0.7, 0.62)))
			if it.type in ["potion", "haste", "teleport", "return"]: bs.add_child(btn("사용", func(): _use(id), 22, 96, 60))
			if it.type in ["enchant_w", "enchant_a"]:
				var slot := "wpn" if it.type == "enchant_w" else "arm"
				if P.get(slot) != null: bs.add_child(btn(SN[slot] + "에", func(): main.enchant(slot, it.get("bless", false)); open_bag(), 20, 96, 60))
				if it.type == "enchant_a" and P.get("helm") != null: bs.add_child(btn("투구에", func(): main.enchant("helm", it.get("bless", false)); open_bag(), 20, 96, 60))
		"bag":
			var i: int = sel.v
			if i >= P.bag.size(): sel = {}; open_bag(); return
			var eq: Dictionary = P.bag[i]
			tv.add_child(lab(item_name(eq), 24)); tv.add_child(lab(item_sub(eq.id), 18, Color(0.75, 0.7, 0.62)))
			bs.add_child(btn("착용", func(): equip(i), 22, 96, 60))
		"eq":
			var slot: String = sel.v
			var eq = P.get(slot)
			if eq == null: tv.add_child(lab("%s 칸이 비어 있습니다." % SN[slot], 20, Color(0.6, 0.6, 0.6)))
			else:
				tv.add_child(lab(item_name(eq) + " (착용)", 24)); tv.add_child(lab(item_sub(eq.id), 18, Color(0.75, 0.7, 0.62)))
				if slot != "wpn": bs.add_child(btn("벗기", func(): unequip(slot), 22, 96, 60))
		_:
			tv.add_child(lab("아이템을 누르면 설명이 나옵니다.", 19, Color(0.6, 0.58, 0.52)))

func _pick(k: String, v) -> void:
	sel = {"k": k, "v": v}; main.sfx("click", -6.0); open_bag()

func _use(id: String) -> void:
	var tp: String = G.items[id].type
	if tp in ["teleport", "return"]: close_panel()
	main.use_item(id)
	if not (tp in ["teleport", "return"]): open_bag()

func equip(i: int) -> void:
	var eq: Dictionary = P.bag[i]
	var slot: String = G.items[eq.id].slot
	var old = P.get(slot)
	main.ring_hp(old, -1); main.ring_hp(eq, 1)
	P[slot] = eq
	if old == null: P.bag.remove_at(i)
	else: P.bag[i] = old
	msg("%s 착용" % item_name(eq)); main.sfx("click")
	sel = {"k": "eq", "v": slot}
	update_hud(); open_bag()

func unequip(slot: String) -> void:
	var e = P.get(slot)
	if e == null: return
	main.ring_hp(e, -1); P.bag.append(e); P[slot] = null
	main.sfx("click"); sel = {}
	update_hud(); open_bag()

# ---------------- NPC ----------------
func open_npc(n: Dictionary) -> void:
	if n.quest: _talk(n)
	else: open_shop(n)

func open_shop(n: Dictionary) -> void:
	var v := open_panel(n.name)
	v.add_child(lab("어서 오시오. 무엇을 찾으시오?   (가진 엽전 %d)" % P.gold, 21, Color(0.85, 0.8, 0.7)))
	var s := scroll(v)
	s.add_child(lab("사기", 22, GOLD, true))
	for id in n.sells:
		var it: Dictionary = G.items[id]
		var b := btn("%d" % it.price, func(): buy(n, id), 22, 110, 56)
		b.disabled = P.gold < it.price
		row(s, it.name, item_sub(id), [b], main.grade_col(id))
	if P.bag.size():
		s.add_child(lab("팔기", 22, GOLD, true))
		for i in P.bag.size():
			var eq: Dictionary = P.bag[i]
			var price := int(G.items[eq.id].price / 2) + 30
			row(s, item_name(eq), item_sub(eq.id), [btn("%d" % price, func(): sell(n, i, price), 22, 110, 56)])

func buy(n: Dictionary, id: String) -> void:
	var it: Dictionary = G.items[id]
	if P.gold < it.price: return
	P.gold -= it.price
	if it.has("slot"): P.bag.append({"id": id, "en": 0})
	else: P.inv[id] = int(P.inv.get(id, 0)) + 1
	msg("%s 구입" % it.name, Color(0.8, 1, 0.93)); main.sfx("coin")
	update_hud(); open_shop(n)

func sell(n: Dictionary, i: int, price: int) -> void:
	msg("%s 판매 (+%d)" % [item_name(P.bag[i]), price], Color(1, 0.82, 0.4))
	P.bag.remove_at(i); P.gold += price
	update_hud(); open_shop(n)

func _talk(n: Dictionary) -> void:
	var q = main.quest_now()
	var v := open_panel(n.name)
	var t := lab("", 25)
	t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	t.custom_minimum_size = Vector2(580, 0)
	v.add_child(t)
	if q == null:
		t.text = "이제 나도 더 가르칠 것이 없소. 탐라 동굴 깊은 곳엔 이무기가 산다 하니 조심하시오."
		return
	if P.qid != q.id:
		t.text = q.talk
		v.add_child(btn("맡겠소", func(): P.qid = q.id; P.qcnt = 0; msg("[%s] 시작" % q.hud, Color(0.6, 1, 0.93)); update_quest(); close_panel(), 26, 0, 70))
	elif main.quest_ready(q):
		t.text = q.done
		v.add_child(lab("보상: " + _reward_text(q.reward), 21, GOLD))
		v.add_child(btn("보상 받기", func(): _reward(q); close_panel(), 26, 0, 70))
	else:
		t.text = q.talk + "\n\n(아직 끝나지 않았소.)"

func _reward_text(r: Dictionary) -> String:
	var a := []
	if r.has("gold"): a.append("엽전 %d" % r.gold)
	if r.has("item"): a.append(G.items[r.item].name)
	for id in r.get("inv", {}): a.append("%s × %d" % [G.items[id].name, r.inv[id]])
	return ", ".join(a)

func _reward(q: Dictionary) -> void:
	var r: Dictionary = q.reward
	if r.has("gold"): P.gold += r.gold
	if r.has("item"): P.bag.append({"id": r.item, "en": 0})
	for id in r.get("inv", {}): P.inv[id] = int(P.inv.get(id, 0)) + int(r.inv[id])
	P.qdone.append(q.id); P.qid = ""; P.qcnt = 0
	msg("보상: " + _reward_text(r), Color(1, 0.82, 0.4))
	if r.has("item"): msg("가방에서 %s을(를) 착용해 보시오." % G.items[r.item].name, Color(0.4, 0.8, 1))
	update_hud(); update_quest(); main.save()

# ---------------- 시작 화면 ----------------
var title_node: Control
func show_title() -> void:
	hud.visible = false
	title_node = ColorRect.new()
	(title_node as ColorRect).color = Color(0.02, 0.015, 0.01, 0.55)
	title_node.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(title_node)
	var v := VBoxContainer.new()
	v.set_anchors_preset(Control.PRESET_CENTER)
	v.position = Vector2(-240, -300); v.custom_minimum_size = Vector2(480, 0)
	v.add_theme_constant_override("separation", 18)
	title_node.add_child(v)
	var t := lab("탐라도", 120, GOLD, true); t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; v.add_child(t)
	var st := lab("조선 판타지 RPG", 30, Color(0.9, 0.85, 0.75), true); st.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; v.add_child(st)
	var gap := Control.new(); gap.custom_minimum_size = Vector2(0, 90); v.add_child(gap)
	if P.name != "":
		v.add_child(btn("이어하기  (%s Lv.%d)" % [P.name, P.lv], func(): _begin(), 30, 0, 86))
	v.add_child(btn("새로 시작", show_create, 30, 0, 86))

func _begin() -> void:
	if title_node: title_node.queue_free(); title_node = null
	hud.visible = true
	main.start_game()
	msg("탐라도에 오신 것을 환영합니다.", GOLD)

var c_cls := "mugwan"
var c_stats := {}
var c_left := 0
var c_name: LineEdit
func show_create() -> void:
	if title_node: title_node.queue_free()
	title_node = ColorRect.new()
	(title_node as ColorRect).color = Color(0.02, 0.015, 0.01, 0.7)
	title_node.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(title_node)
	_pick_class(c_cls)

func _pick_class(cls: String) -> void:
	c_cls = cls
	var ci: Dictionary = G.class_info[cls]
	c_stats = ci.base.duplicate(); c_left = int(ci.bonus)
	_draw_create()

func _draw_create() -> void:
	var old_name := c_name.text if c_name else ""
	for ch in title_node.get_children(): ch.queue_free()
	var pc := PanelContainer.new()
	pc.add_theme_stylebox_override("panel", box(Color(0.09, 0.065, 0.045, 0.96), Color(0.75, 0.58, 0.3), 12, 3))
	pc.set_anchors_preset(Control.PRESET_CENTER)
	pc.position = Vector2(-540, -320); pc.custom_minimum_size = Vector2(1080, 0)
	title_node.add_child(pc)
	var cols := HBoxContainer.new(); cols.add_theme_constant_override("separation", 30); pc.add_child(cols)
	var v := VBoxContainer.new(); v.add_theme_constant_override("separation", 12); v.custom_minimum_size = Vector2(620, 0); cols.add_child(v)
	var v2 := VBoxContainer.new(); v2.add_theme_constant_override("separation", 8); v2.size_flags_horizontal = Control.SIZE_EXPAND_FILL; cols.add_child(v2)
	v.add_child(lab("캐릭터 만들기", 36, GOLD, true))
	var grid := GridContainer.new(); grid.columns = 2; grid.add_theme_constant_override("h_separation", 10); grid.add_theme_constant_override("v_separation", 10)
	v.add_child(grid)
	for cls in G.class_info:
		var ci: Dictionary = G.class_info[cls]
		var b := btn(ci.name + ("" if ci.ready else "  (준비중)"), func(): _pick_class(cls), 26, 300, 62)
		b.disabled = not ci.ready
		if cls == c_cls: b.add_theme_stylebox_override("normal", box(Color(0.45, 0.28, 0.1, 0.98), GOLD, 8, 3))
		grid.add_child(b)
	v.add_child(lab(G.class_info[c_cls].desc, 22, Color(0.85, 0.8, 0.7)))
	v2.add_child(lab("남은 능력치: %d" % c_left, 24, Color(0.7, 1, 0.92)))
	for k in G.stat_names:
		var h := HBoxContainer.new(); v2.add_child(h)
		var l := lab("%s  %d" % [G.stat_names[k], c_stats[k]], 26); l.size_flags_horizontal = Control.SIZE_EXPAND_FILL; h.add_child(l)
		var base: int = G.class_info[c_cls].base[k]
		var m := btn("－", func(): c_stats[k] -= 1; c_left += 1; _draw_create(), 26, 70, 52); m.disabled = c_stats[k] <= base; h.add_child(m)
		var p := btn("＋", func(): c_stats[k] += 1; c_left -= 1; _draw_create(), 26, 70, 52); p.disabled = c_left <= 0 or c_stats[k] >= 18; h.add_child(p)
	c_name = LineEdit.new()
	c_name.placeholder_text = "이름 (2~8자)"
	c_name.text = old_name
	c_name.max_length = 8
	c_name.add_theme_font_size_override("font_size", 28)
	c_name.add_theme_stylebox_override("normal", box(Color(0.03, 0.02, 0.015, 0.95), Color(0.6, 0.45, 0.22), 6))
	c_name.custom_minimum_size = Vector2(0, 66)
	v.add_child(c_name)
	var hb := HBoxContainer.new(); hb.add_theme_constant_override("separation", 10); v.add_child(hb)
	var go := btn("시작하기", _create_done, 30, 400, 72)
	hb.add_child(go)
	hb.add_child(btn("뒤로", func(): title_node.queue_free(); c_name = null; show_title(), 22, 180, 72))

func _create_done() -> void:
	var nm := c_name.text.strip_edges()
	if nm.length() < 2: c_name.placeholder_text = "이름을 2자 이상 적어 주세요"; return
	main.P = main.new_player(nm, c_cls, c_stats)
	if c_left > 0: main.P.str += 0
	main.enter_map("tamra", Vector2(128.5, 169.5))
	main.save()
	c_name = null
	_begin()
	msg("길잡이 복실에게 말을 걸어 보세요. (머리 위 !)", Color(0.7, 1, 0.92))
