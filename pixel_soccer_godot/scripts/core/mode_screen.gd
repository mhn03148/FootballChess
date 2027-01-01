extends MenuScreen
class_name ModeScreen
## v0.8.172: 대전 설정 — 2인 대전(한 화면), 팀 배정(A 빨강 · B 파랑), 경기 규칙 요약.
##  vs COM · 팀 색 4종 선택은 아직 없다(준비 중으로 표시). 다음 → 능력치 굴림(셋업) 으로 넘어간다.

signal back_pressed
signal next_pressed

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

	# 팀 배정
	var teams := HBoxContainer.new()
	teams.add_theme_constant_override("separation", 18)
	col.add_child(teams)
	teams.add_child(_team_box("A팀 (아래 진영 · 선공)", Color("d22c2b"), "빨강"))
	var vs := make_label("VS", 22, GOLD_L, HORIZONTAL_ALIGNMENT_CENTER)
	vs.custom_minimum_size = Vector2(56, 0)
	vs.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	teams.add_child(vs)
	teams.add_child(_team_box("B팀 (위 진영 · 후공)", Color("2f72d8"), "파랑"))

	# 규칙 요약
	var rule_panel := make_panel(GOLD, 3, 16)
	rule_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(rule_panel)
	var rv := VBoxContainer.new()
	rv.add_theme_constant_override("separation", 6)
	rule_panel.add_child(rv)
	rv.add_child(make_label("경기 규칙 요약", 16, GOLD_L))
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 28)
	grid.add_theme_constant_override("v_separation", 4)
	rv.add_child(grid)
	for line: String in [
		"· 전·후반 각 20턴, 턴마다 선수 4명 이동",
		"· 턴마다 패스 1회 · 카드 1장 · 슛 1회",
		"· 골 넣으면 중앙 킥오프, 후반에 진영 교체",
		"· 동점이면 승부차기 (5회 뒤 서든데스)",
		"· GK 수비 4 고정 · GK 존 안 GK는 경로 수비 제외",
		"· 슛 거리 = 슈터 칸을 뺀 골대까지 칸 수 ≤ 슈터 ATK",
	]:
		grid.add_child(make_label(line, 14, Color("c9cfe2")))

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
	var nxt := make_button("다음 · 능력치 굴림 →", Vector2(260, 46), true, 17)
	nxt.pressed.connect(func() -> void: next_pressed.emit())
	foot.add_child(nxt)

func _team_box(title: String, color: Color, color_name: String) -> PanelContainer:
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
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	p.add_child(v)
	v.add_child(make_label(title, 18, CREAM))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	v.add_child(row)
	var sw := ColorRect.new()
	sw.color = color
	sw.custom_minimum_size = Vector2(26, 26)
	row.add_child(sw)
	row.add_child(make_label(color_name + " 유니폼", 15, color.lightened(0.35)))
	return p

func open() -> void:
	visible = true

func _input(event: InputEvent) -> void:
	if not _showing():
		return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		back_pressed.emit()
		get_viewport().set_input_as_handled()
