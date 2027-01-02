extends MenuScreen
class_name ModeScreen
## v0.8.172: 대전 설정 — 2인 대전(한 화면), 팀 배정(A 빨강 · B 파랑).
## v0.8.181: A팀/B팀 박스를 누르면 그 팀의 '팀 세팅 화면'(TeamSetupScreen — 선수 생성 + 포메이션 배치)이 열린다.
##  안내 문구 패널은 없앴다 — 박스 안의 상태 줄과 아래 한 줄 안내만 남긴다.
##  두 팀이 모두 설정을 마치면 '다음' 버튼으로 경기를 시작한다.
##  vs COM · 팀 색 4종 선택은 아직 없다(준비 중으로 표시).

signal back_pressed
signal next_pressed
signal team_pressed(team: int)

const TEAM_COLORS: Array = [Color("d22c2b"), Color("2f72d8")]
const TEAM_TITLES: Array = ["A팀 (아래 진영 · 선공)", "B팀 (위 진영 · 후공)"]
const TEAM_COLOR_NAMES: Array = ["빨강", "파랑"]

var _boxes: Array = []          # PanelContainer ×2
var _status_lbls: Array = []    # Label ×2
var _next_btn: Button = null

func _ready() -> void:
	layer = 60
	visible = false
	_build()

func _build() -> void:
	build_root()
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side: String in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 36)
	root.add_child(margin)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 14)
	margin.add_child(col)
	col.add_child(make_header("대전 설정", "타이틀 › 대전 설정"))

	# 대전 방식
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	col.add_child(row)
	var lbl := make_label("대전 방식", 15, DIM)
	lbl.custom_minimum_size = Vector2(92, 0)
	row.add_child(lbl)
	var b2p := make_chip("2인 대전 (한 화면)", true, 200, 15)
	b2p.disabled = true
	row.add_child(b2p)
	var bcom := make_chip("vs COM (준비 중)", false, 170, 15)
	bcom.disabled = true
	row.add_child(bcom)
	row.add_child(make_label("COM 대전은 다음 업데이트에 추가됩니다", 13, MUTED))

	# 팀 세팅 — 박스를 클릭하면 그 팀의 선수 세팅 화면으로 (v0.8.181)
	col.add_child(make_label("팀 세팅 — 팀 박스를 클릭해 선수 능력치 생성과 포메이션 배치를 하세요", 15, DIM))
	var teams := HBoxContainer.new()
	teams.add_theme_constant_override("separation", 18)
	col.add_child(teams)
	teams.add_child(_team_box(0))
	var vs := make_label("VS", 22, GOLD_L, HORIZONTAL_ALIGNMENT_CENTER)
	vs.custom_minimum_size = Vector2(56, 0)
	vs.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	teams.add_child(vs)
	teams.add_child(_team_box(1))

	var sp_top := Control.new()
	sp_top.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(sp_top)

	var foot := HBoxContainer.new()
	foot.alignment = BoxContainer.ALIGNMENT_BEGIN
	col.add_child(foot)
	var back := make_button("← 타이틀로", Vector2(180, 46), false, 17)
	back.pressed.connect(func() -> void: back_pressed.emit())
	foot.add_child(back)
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	foot.add_child(sp)
	var info := make_label("2인 대전 · A 빨강 / B 파랑", 14, DIM)
	info.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	foot.add_child(info)
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(14, 0)
	foot.add_child(gap)
	_next_btn = make_button("다음 · 팀 설정 →", Vector2(260, 46), true, 17)
	_next_btn.pressed.connect(func() -> void: next_pressed.emit())
	foot.add_child(_next_btn)

func _team_box(t: int) -> PanelContainer:
	var color: Color = TEAM_COLORS[t]
	var p := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = PANEL
	sb.border_color = color
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(8)
	sb.content_margin_left = 16.0
	sb.content_margin_right = 16.0
	sb.content_margin_top = 10.0
	sb.content_margin_bottom = 12.0
	p.add_theme_stylebox_override("panel", sb)
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p.mouse_filter = Control.MOUSE_FILTER_STOP
	p.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	p.set_meta("team", t)
	p.set_meta("sb", sb)
	p.set_meta("base_color", color)
	p.mouse_entered.connect(_hover_box.bind(t, true))
	p.mouse_exited.connect(_hover_box.bind(t, false))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(v)
	v.add_child(make_label(TEAM_TITLES[t], 18, CREAM))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(row)
	var sw := ColorRect.new()
	sw.color = color
	sw.custom_minimum_size = Vector2(26, 26)
	sw.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(sw)
	row.add_child(make_label(TEAM_COLOR_NAMES[t] + " 유니폼", 15, color.lightened(0.35)))
	var st := make_label("", 14, GOLD_L)
	v.add_child(st)
	_boxes.append(p)
	_status_lbls.append(st)
	return p

func _hover_box(t: int, on: bool) -> void:
	if t < 0 or t >= _boxes.size():
		return
	var sb: StyleBoxFlat = (_boxes[t] as Control).get_meta("sb")
	if sb != null:
		sb.border_color = GOLD if on else (TEAM_COLORS[t] as Color)

## 박스 상태 표시 — 각 팀 설정이 끝났는지 (v0.8.181)
func _refresh_boxes() -> void:
	for t: int in 2:
		if t >= _status_lbls.size():
			continue
		var lbl: Label = _status_lbls[t]
		if TeamSetupScreen.is_done(t):
			lbl.text = "✓ 설정 완료 — 클릭해서 다시 설정"
			lbl.add_theme_color_override("font_color", Color("7fd6a0"))
		else:
			lbl.text = "클릭해서 선수 세팅 →"
			lbl.add_theme_color_override("font_color", GOLD_L)
	if _next_btn != null:
		_next_btn.text = "경기 시작 ▶" if TeamSetupScreen.both_done() else "다음 · 팀 설정 →"

func open() -> void:
	visible = true
	_refresh_boxes()

func _input(event: InputEvent) -> void:
	if not _showing():
		return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		back_pressed.emit()
		get_viewport().set_input_as_handled()
		return
	var mb := event as InputEventMouseButton
	if mb != null and mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
		for t: int in _boxes.size():
			var box: Control = _boxes[t]
			if box.is_visible_in_tree() and box.get_global_rect().has_point(mb.position):
				team_pressed.emit(t)
				get_viewport().set_input_as_handled()
				return
