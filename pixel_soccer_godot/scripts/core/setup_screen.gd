extends CanvasLayer
class_name SetupScreen
## 셋업 화면 — 규칙집 v1.12 §4: 능력치 주사위 추첨 → 사용자 배정 → 자유 포메이션 (v0.8.70)
## 양 팀(A→B) 번갈아 설정하며, 완료 시 setup_finished 발신 — board_ui가 경기를 시작한다.
## GK는 추첨 제외·ATK/DEF 5 고정, 배치도 고정(기본 자리 유지).
## v0.8.178: ROLL_ONLY — 대전 설정 화면 다음에 ① 능력치 추첨만 보여주고(배치·배정 건너뜀) 바로 경기 시작.
## v0.8.179: ROLL_ONLY 흐름에 ③ 포메이션 배치 추가 — A팀 추첨 → B팀 추첨 → A팀 배치 → B팀 배치 → 경기 시작.
##  배치 화면은 어두운 배경·상단 배너를 숨기고 보드 오른쪽 컬럼에 선수 선택 패널을 띄운다.
## v0.8.180: 포메이션 배치에서 선수를 끌어서(드래그 앤 드롭) 옮길 수 있다 — 클릭 선택·이동도 그대로.
## v0.8.181: HOLD — 팀 세팅(TeamSetupPanel)이 대신 설정하는 동안 추첨·배치 UI를 내보내지 않고 기다린다.

signal setup_finished

const STEP_ROLL := 0
const STEP_ASSIGN := 1
## ② 능력치 배정 건너뛰기 — 추첨값을 그대로 사용. 다시 쓰려면 false로 (v0.8.107)
const SKIP_ASSIGN := true
## 셋업 전체 건너뛰기 — ①추첨·③배치 모두 생략하고 바로 경기 시작.
## 양 팀 능력치는 자동 추첨해 그대로 적용(GK는 ATK/DEF 5 고정). 다시 쓰려면 false로 (v0.8.107)
const SKIP_SETUP := true
const STEP_PLACE := 2
## v0.8.178: 대전 설정 → 능력치 추첨 화면만 거친다 (A팀 → B팀 → 경기 시작).
##  셸(app.gd)이 경기를 띄울 때 켠다. false면 예전처럼 SKIP_SETUP 을 따른다(테스트·FC_SHOT).
static var ROLL_ONLY := false
## v0.8.181: 팀 세팅(TeamSetupPanel)이 설정하는 동안에는 이 화면이 아무것도 하지 않고 기다린다.
##  경기는 app.gd 가 팀 세팅을 마친 뒤 complete_from_team_setup() 으로 시작시킨다.
static var HOLD := false

var ui: Node = null                 # board_ui 참조 (tm·board·piece_nodes·상수 접근)
var team := 0                       # 현재 설정 중 팀 (0=A/빨강, 1=B/파랑)
var step := STEP_ROLL
var atk_rolls: Array = []           # [{ "raw": int, "final": int, "adjusted": bool }] ×10
var def_rolls: Array = []
var assigned: Dictionary = {}       # player.id -> { "a": bool, "d": bool }
var root: Control = null
var top_title: Label = null
var top_sub: Label = null
var body_panel: PanelContainer = null
var body: VBoxContainer = null
var place_panel: PanelContainer = null
var place_title: Label = null
var place_sub: Label = null
var place_grid: GridContainer = null
var place_hint: Label = null
var btn_place_next: Button = null
var _bg: ColorRect = null
var _top: PanelContainer = null
var _drag_player: Player = null     # v0.8.180: 누른 선수 (드래그 후보)
var _drag_press_px := Vector2.ZERO
var _drag_active := false
var _drag_orig_z := 0
var btn_next: Button = null
var btn_auto: Button = null
var btn_roll: Button = null
var btn_reroll: Button = null
var roll_done := false          # ① 추첨: 주사위 굴림 완료 (v0.8.107)
var roll_rerolls := 3           # 재굴림 3회 — 경기 전체 (설계안 setup_roll, v0.8.107)
var roll_pick: Player = null    # 재굴림 대상으로 고른 선수 (v0.8.107)
var roll_spinning := false      # 주사위 회전 연출 중 (v0.8.107)
var spin_root: Control = null
var spin_die_lbl: Label = null
var sel_player: Player = null
var _hl_node: Node2D = null

func open() -> void:
	if HOLD:
		visible = false
		return
	visible = true
	team = 0
	step = STEP_ROLL
	roll_team(team)
	if SKIP_SETUP and not ROLL_ONLY:
		# 전체 건너뜀 — 양 팀 자동 추첨 → 능력치 적용 → 즉시 경기 시작 (v0.8.107)
		_apply_rolls_to_players(0)
		roll_team(1)
		_apply_rolls_to_players(1)
		_finish()
		return
	_show_step()

func _team_name() -> String:
	if team == 0:
		return "A팀 (빨강)"
	return "B팀 (파랑)"

func _outfield(t: int) -> Array:
	var outs: Array = []
	for p: Player in ui.tm.players:
		if p.team == t and not p.is_goalkeeper():
			outs.append(p)
	return outs

func _role_name(p: Player, idx: int) -> String:
	var n: String = ["DF", "MF", "FW"][p.role - 1]
	return "%s%d" % [n, idx + 1]

## ── 추첨: 선수마다 d10 2회 — 중복 시 ATK는 위 보정, DEF는 아래 보정 (v1.12) ──
func roll_team(t: int) -> void:
	atk_rolls = []
	def_rolls = []
	var used_a: Array[int] = []
	var used_d: Array[int] = []
	for i: int in 10:
		atk_rolls.append(_roll_one(used_a, true))
		def_rolls.append(_roll_one(used_d, false))

func _roll_one(used: Array[int], upward: bool) -> Dictionary:
	var raw: int = randi_range(1, 10)
	var final: int = raw
	if used.has(raw):
		final = _pick_adjusted(used, raw, upward)
	used.append(final)
	return { "raw": raw, "final": final, "adjusted": final != raw }

func _pick_adjusted(used: Array[int], raw: int, upward: bool) -> int:
	if upward:
		for v: int in range(raw + 1, 11):
			if not used.has(v):
				return v
		for v: int in range(1, 11):
			if not used.has(v):
				return v
	else:
		for v: int in range(raw - 1, 0, -1):
			if not used.has(v):
				return v
		for v: int in range(10, 0, -1):
			if not used.has(v):
				return v
	return raw

## ── UI 골격 ──
func _ready() -> void:
	layer = 50
	root = Control.new()
	root.name = "SetupRoot"
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(root)
	root.gui_input.connect(_on_root_input)

	var bg := ColorRect.new()
	bg.color = Color(0.02, 0.03, 0.06, 0.86)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(bg)
	_bg = bg

	var top := PanelContainer.new()
	_top = top
	top.mouse_filter = Control.MOUSE_FILTER_STOP
	top.set_anchors_preset(Control.PRESET_TOP_WIDE)
	root.add_child(top)
	var tv := VBoxContainer.new()
	tv.mouse_filter = Control.MOUSE_FILTER_STOP
	top.add_child(tv)
	top_title = Label.new()
	top_title.add_theme_font_size_override("font_size", 22)
	top_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tv.add_child(top_title)
	top_sub = Label.new()
	top_sub.add_theme_font_size_override("font_size", 14)
	top_sub.add_theme_color_override("font_color", Color(0.78, 0.85, 1.0))
	top_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tv.add_child(top_sub)

	var cc := CenterContainer.new()
	cc.set_anchors_preset(Control.PRESET_FULL_RECT)
	cc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(cc)
	body_panel = PanelContainer.new()
	body_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	cc.add_child(body_panel)
	body = VBoxContainer.new()
	body.add_theme_constant_override("separation", 6)
	body_panel.add_child(body)

	# v0.8.179: 포메이션 배치 패널 — 보드 오른쪽 컬럼에 뜬다 (보드를 가리지 않게). 위치는 _place_panel_layout()
	place_panel = PanelContainer.new()
	place_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	place_panel.visible = false
	var psb := StyleBoxFlat.new()
	psb.bg_color = Color("131a30")
	psb.border_color = Color("f4c43c")
	psb.set_border_width_all(3)
	psb.set_corner_radius_all(10)
	psb.content_margin_left = 12.0
	psb.content_margin_right = 12.0
	psb.content_margin_top = 10.0
	psb.content_margin_bottom = 12.0
	place_panel.add_theme_stylebox_override("panel", psb)
	root.add_child(place_panel)
	var pv := VBoxContainer.new()
	pv.add_theme_constant_override("separation", 8)
	place_panel.add_child(pv)
	place_title = Label.new()
	place_title.add_theme_font_size_override("font_size", 17)
	place_title.add_theme_color_override("font_color", Color("ffe996"))
	place_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	pv.add_child(place_title)
	place_sub = Label.new()
	place_sub.add_theme_font_size_override("font_size", 12)
	place_sub.add_theme_color_override("font_color", Color(0.78, 0.85, 1.0))
	place_sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	pv.add_child(place_sub)
	place_grid = GridContainer.new()
	place_grid.columns = 2
	place_grid.add_theme_constant_override("h_separation", 6)
	place_grid.add_theme_constant_override("v_separation", 6)
	pv.add_child(place_grid)
	place_hint = Label.new()
	place_hint.add_theme_font_size_override("font_size", 11)
	place_hint.add_theme_color_override("font_color", Color("c9cfe2"))
	place_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	pv.add_child(place_hint)
	var psp := Control.new()
	psp.size_flags_vertical = Control.SIZE_EXPAND_FILL
	pv.add_child(psp)
	btn_place_next = Button.new()
	btn_place_next.text = "다음 ▶"
	btn_place_next.custom_minimum_size = Vector2(0, 44)
	btn_place_next.pressed.connect(_on_next)
	pv.add_child(btn_place_next)

	# 진행 버튼 바 — 상단 배너 우측 정렬 (창 모서리에 붙으면 macOS 라운드 코너에 물려 클릭 불가, v0.8.107)
	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation", 10)
	bar.alignment = BoxContainer.ALIGNMENT_END
	tv.add_child(bar)
	btn_auto = Button.new()
	btn_auto.text = "자동 배정"
	btn_auto.visible = false
	btn_auto.custom_minimum_size = Vector2(150, 44)
	btn_auto.pressed.connect(_on_auto_assign)
	bar.add_child(btn_auto)
	btn_next = Button.new()
	btn_next.text = "다음 ▶"
	btn_next.custom_minimum_size = Vector2(150, 44)
	btn_next.pressed.connect(_on_next)
	bar.add_child(btn_next)
	# 설계안(setup_roll): 주사위 굴리기(골드) + 재굴림 (v0.8.107)
	btn_roll = Button.new()
	btn_roll.text = "주사위 굴리기"
	btn_roll.custom_minimum_size = Vector2(190, 44)
	var gsb := StyleBoxFlat.new()
	gsb.bg_color = Color("f4c43c")
	gsb.border_color = Color("141016")
	gsb.set_border_width_all(2)
	gsb.set_corner_radius_all(6)
	btn_roll.add_theme_stylebox_override("normal", gsb)
	btn_roll.add_theme_color_override("font_color", Color("141016"))
	btn_roll.pressed.connect(_on_roll_pressed)
	bar.add_child(btn_roll)
	btn_reroll = Button.new()
	btn_reroll.text = "재굴림"
	btn_reroll.custom_minimum_size = Vector2(150, 44)
	btn_reroll.pressed.connect(_on_reroll_pressed)
	bar.add_child(btn_reroll)
	# 중앙 d10 회전 연출 — 굴리는 동안 큰 눈이 빠르게 바뀜 (설계 13틱 × 70ms)
	spin_root = CenterContainer.new()
	spin_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	spin_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	spin_root.visible = false
	root.add_child(spin_root)
	var spin_panel := PanelContainer.new()
	spin_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	spin_root.add_child(spin_panel)
	var ssb := StyleBoxFlat.new()
	ssb.bg_color = Color("131a30")
	ssb.border_color = Color("f4c43c")
	ssb.set_border_width_all(3)
	ssb.set_corner_radius_all(12)
	spin_panel.add_theme_stylebox_override("panel", ssb)
	spin_die_lbl = Label.new()
	spin_die_lbl.custom_minimum_size = Vector2(120, 120)
	spin_die_lbl.add_theme_font_size_override("font_size", 56)
	spin_die_lbl.add_theme_color_override("font_color", Color("141016"))
	spin_die_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	spin_die_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	spin_panel.add_child(spin_die_lbl)

func _step_name() -> String:
	if step == STEP_ROLL:
		return "능력치 추첨" if ROLL_ONLY else "① 능력치 추첨"
	if step == STEP_ASSIGN:
		return "② 능력치 배정"
	return "포메이션 배치" if ROLL_ONLY else "③ 포메이션 배치"

func _step_sub() -> String:
	if step == STEP_ROLL:
		if not roll_done:
			return "주사위를 굴려 선수들의 공격력·수비력을 정합니다 (d10 × 2, 중복 눈은 ATK 위·DEF 아래로 보정)."
		if ROLL_ONLY:
			return "선수 카드를 눌러 고르고 재굴림할 수 있습니다 — 남은 재굴림 %d/3 (팀당). 다음 → %s" % [roll_rerolls, ("B팀 추첨" if team == 0 else "포메이션 배치")]
		return "선수 카드를 눌러 고르고 재굴림할 수 있습니다 — 남은 재굴림 %d/3 (경기 전체). 다음 → 배정" % roll_rerolls
	if step == STEP_ASSIGN:
		return "선수를 클릭해 선택한 뒤, 남은 ATK/DEF 값을 클릭해 배정하세요. 1~10 각 값은 팀에서 한 번만 쓰입니다."
	return "선수를 끌어서(드래그) 자기 진영 반(중앙선 포함)의 빈 칸에 놓으세요. 클릭 선택 뒤 빈 칸 클릭도 됩니다 — GK는 고정."

func _show_step() -> void:
	top_title.text = ("%s — %s" if ROLL_ONLY else "%s 셋업 — %s") % [_team_name(), _step_name()]
	top_sub.text = _step_sub()
	body_panel.visible = step != STEP_PLACE
	place_panel.visible = step == STEP_PLACE
	# v0.8.179: 배치 단계에서는 어두운 배경·상단 배너를 숨겨 보드를 그대로 보여 준다
	_bg.visible = step != STEP_PLACE
	_top.visible = step != STEP_PLACE
	if step == STEP_PLACE:
		_place_panel_layout()
		if ui != null and ui.has_method("_clear_hints"):
			ui._clear_hints()   # 뒤에 남은 킥오프 힌트 정리 — 경기 시작 때 다시 그려진다
	if ui != null and ui.has_method("_set_setup_ui_hidden"):
		ui._set_setup_ui_hidden(step == STEP_PLACE)   # 배치 동안 손패·덱 숨김 (v0.8.179)
	btn_auto.visible = step == STEP_ASSIGN
	btn_roll.visible = step == STEP_ROLL and not roll_done
	btn_roll.disabled = roll_spinning
	btn_reroll.visible = step == STEP_ROLL and roll_done and roll_rerolls > 0
	btn_reroll.disabled = roll_pick == null or roll_spinning
	btn_next.visible = not (step == STEP_ROLL and not roll_done)
	if team == 1 and step == STEP_PLACE:
		btn_next.text = "경기 시작 ▶"
	else:
		btn_next.text = "다음 ▶"
	_drag_player = null
	_drag_active = false
	for c: Node in body.get_children():
		c.queue_free()
	if sel_player != null:
		_clear_highlight()
		sel_player = null
	if step == STEP_ROLL:
		_build_roll_body()
	elif step == STEP_ASSIGN:
		_build_assign_body()
	else:
		_build_place_bar()

## v0.8.179: 배치 패널을 보드 오른쪽 컬럼(설계 좌표 x 612~912, 보드 y 50~950)에 맞춘다.
## 창 크기에 따라 board_ui 스케일이 달라지므로 띄울 때마다 계산한다.
func _place_panel_layout() -> void:
	if ui == null:
		return
	var s: float = ui.scale.x
	var x0: float = ui.position.x + 612.0 * s
	var x1: float = ui.position.x + 912.0 * s
	var y0: float = ui.position.y + 50.0 * s
	var y1: float = ui.position.y + 950.0 * s
	place_panel.position = Vector2(round(x0), round(y0))
	place_panel.size = Vector2(maxf(round(x1 - x0), 200.0), maxf(round(y1 - y0), 300.0))

func _clear_highlight() -> void:
	if _hl_node != null:
		_hl_node.modulate = Color(1, 1, 1)
		_hl_node = null

## ── ① 추첨 표시 ──
func _build_roll_body() -> void:
	# 설계 화면(flow-screens-setup 능력치 굴림) 이관: 3열 선수 카드, 굴리기 전 "?", 후 d10 눈 2개 (v0.8.107)
	var outs: Array = _outfield(team)
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	for i: int in outs.size():
		var p: Player = outs[i]
		var card := Button.new()
		card.custom_minimum_size = Vector2(98, 76)
		var cs := StyleBoxFlat.new()
		cs.bg_color = Color("26305a") if p == roll_pick else Color("0e1426")
		cs.border_color = Color("f8ee4e") if p == roll_pick else Color("343b55")
		cs.set_border_width_all(2)
		cs.set_corner_radius_all(6)
		card.add_theme_stylebox_override("normal", cs)
		var hs := cs.duplicate() as StyleBoxFlat
		hs.bg_color = Color("26305a")
		card.add_theme_stylebox_override("hover", hs)
		card.add_theme_stylebox_override("pressed", hs)
		card.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
		card.pressed.connect(_toggle_roll_pick.bind(p))
		var vb := VBoxContainer.new()
		vb.set_anchors_preset(Control.PRESET_FULL_RECT)
		vb.alignment = BoxContainer.ALIGNMENT_CENTER
		vb.add_theme_constant_override("separation", 3)
		vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.add_child(vb)
		var rl := Label.new()
		rl.text = _role_name(p, i)
		rl.add_theme_font_size_override("font_size", 11)
		rl.add_theme_color_override("font_color", Color("8f97b0"))
		rl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		rl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vb.add_child(rl)
		var hb := HBoxContainer.new()
		hb.alignment = BoxContainer.ALIGNMENT_CENTER
		hb.add_theme_constant_override("separation", 5)
		hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vb.add_child(hb)
		if roll_done:
			hb.add_child(_make_die(int(atk_rolls[i]["final"])))
			hb.add_child(_make_die(int(def_rolls[i]["final"])))
		else:
			var q := Label.new()
			q.text = "? / ?"
			q.add_theme_font_size_override("font_size", 15)
			q.add_theme_color_override("font_color", Color("6f7790"))
			q.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			q.mouse_filter = Control.MOUSE_FILTER_IGNORE
			hb.add_child(q)
		grid.add_child(card)
	body.add_child(grid)

func _make_die(v: int) -> Panel:
	# d10 눈 칩 — 남색 외곽 + 크림 면 + 검은 숫자 (설계 d10 토큰, v0.8.107)
	var d := Panel.new()
	d.custom_minimum_size = Vector2(32, 32)
	var ds := StyleBoxFlat.new()
	ds.bg_color = Color("f7f3e5")
	ds.border_color = Color("141016")
	ds.set_border_width_all(2)
	ds.set_corner_radius_all(7)
	d.add_theme_stylebox_override("panel", ds)
	var l := Label.new()
	l.text = str(v)
	l.add_theme_font_size_override("font_size", 16)
	l.add_theme_color_override("font_color", Color("141016"))
	l.set_anchors_preset(Control.PRESET_FULL_RECT)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	d.add_child(l)
	return d

func _toggle_roll_pick(p: Player) -> void:
	if roll_spinning or not roll_done:
		return
	roll_pick = null if roll_pick == p else p
	_show_step()

func _on_roll_pressed() -> void:
	if roll_spinning or roll_done:
		return
	_do_spin(null)

func _on_reroll_pressed() -> void:
	if roll_spinning or not roll_done or roll_pick == null or roll_rerolls <= 0:
		return
	roll_rerolls -= 1
	_do_spin(roll_pick)

func _do_spin(pick: Player) -> void:
	roll_spinning = true
	_show_step()
	spin_root.visible = true
	for tick: int in 13:
		spin_die_lbl.text = str(1 + (randi() % 10))
		await get_tree().create_timer(0.07).timeout
	spin_root.visible = false
	roll_spinning = false
	if pick != null:
		_apply_reroll(pick)
	else:
		roll_done = true
	roll_pick = null
	_show_step()

func _apply_reroll(p: Player) -> void:
	# 고른 선수의 두 눈을 다시 굴림 — 다른 선수가 쓰는 눈 제외, 중복은 ATK 위·DEF 아래로 보정 (v1.12, v0.8.107)
	var outs: Array = _outfield(team)
	var i: int = outs.find(p)
	if i < 0:
		return
	var used_a: Array[int] = []
	var used_d: Array[int] = []
	for j: int in outs.size():
		if j != i:
			used_a.append(int(atk_rolls[j]["final"]))
			used_d.append(int(def_rolls[j]["final"]))
	var ra: int = 1 + (randi() % 10)
	while used_a.has(ra):
		ra = ra % 10 + 1   # ATK 중복 — 큰 값 위로
	var rd: int = 1 + (randi() % 10)
	while used_d.has(rd):
		rd = 10 if rd == 1 else rd - 1   # DEF 중복 — 낮은 값 아래로
	atk_rolls[i] = { "raw": ra, "final": ra, "adjusted": false }
	def_rolls[i] = { "raw": rd, "final": rd, "adjusted": false }

func _pool_free(stat_is_atk: bool) -> Array[int]:
	var used: Array[int] = []
	for p: Player in _outfield(team):
		if not _is_assigned(p, stat_is_atk):
			continue  # 미배정 선수의 추첨 임시값은 배정된 값이 아니므로 풀에서 제외 (v0.8.107)
		if stat_is_atk:
			used.append(int(p.atk))
		else:
			used.append(int(p.def_))
	var free: Array[int] = []
	for v: int in range(1, 11):
		if not used.has(v):
			free.append(v)
	return free

func _is_assigned(p: Player, stat_is_atk: bool) -> bool:
	if not assigned.has(p.id):
		return false
	var a: Dictionary = assigned[p.id]
	if stat_is_atk:
		return bool(a["a"])
	return bool(a["d"])

func _build_assign_body() -> void:
	var outs: Array = _outfield(team)
	# 선수 목록
	var grid := GridContainer.new()
	grid.columns = 2
	for i: int in outs.size():
		var p: Player = outs[i]
		var b := Button.new()
		var atk_txt: String = str(int(p.atk)) if _is_assigned(p, true) else "?"
		var def_txt: String = str(int(p.def_)) if _is_assigned(p, false) else "?"
		var mark: String = "  ◀" if sel_player == p else ""
		b.text = "%s   ATK %s / DEF %s%s" % [_role_name(p, i), atk_txt, def_txt, mark]
		b.pressed.connect(_select_assign.bind(p))
		grid.add_child(b)
	body.add_child(grid)
	# 남은 값 칩
	var ha := HBoxContainer.new()
	ha.add_theme_constant_override("separation", 4)
	var la := Label.new()
	la.text = "ATK 남은 값:"
	ha.add_child(la)
	for v: int in _pool_free(true):
		var cb := Button.new()
		cb.text = str(v)
		cb.pressed.connect(_assign_stat.bind(true, int(v)))
		ha.add_child(cb)
	body.add_child(ha)
	var hd := HBoxContainer.new()
	hd.add_theme_constant_override("separation", 4)
	var ld := Label.new()
	ld.text = "DEF 남은 값:"
	hd.add_child(ld)
	for v: int in _pool_free(false):
		var cb2 := Button.new()
		cb2.text = str(v)
		cb2.pressed.connect(_assign_stat.bind(false, int(v)))
		hd.add_child(cb2)
	body.add_child(hd)

func _select_assign(p: Player) -> void:
	sel_player = p
	_show_step()

func _assign_stat(stat_is_atk: bool, v: int) -> void:
	if sel_player == null:
		top_sub.text = "먼저 선수를 클릭해 선택하세요."
		return
	if stat_is_atk:
		sel_player.atk = v
	else:
		sel_player.def_ = v
	if not assigned.has(sel_player.id):
		assigned[sel_player.id] = { "a": false, "d": false }
	var a: Dictionary = assigned[sel_player.id]
	if stat_is_atk:
		a["a"] = true
	else:
		a["d"] = true
	_show_step()

func _on_auto_assign() -> void:
	var outs: Array = _outfield(team)
	var fa: Array[int] = _pool_free(true)
	var fd: Array[int] = _pool_free(false)
	var ia := 0
	var id := 0
	for i: int in outs.size():
		var p: Player = outs[i]
		if not _is_assigned(p, true) and ia < fa.size():
			p.atk = fa[ia]
			ia += 1
			if not assigned.has(p.id):
				assigned[p.id] = { "a": false, "d": false }
			(assigned[p.id] as Dictionary)["a"] = true
		if not _is_assigned(p, false) and id < fd.size():
			p.def_ = fd[id]
			id += 1
			if not assigned.has(p.id):
				assigned[p.id] = { "a": false, "d": false }
			(assigned[p.id] as Dictionary)["d"] = true
	_show_step()

func _assign_all_done() -> bool:
	for p: Player in _outfield(team):
		if not _is_assigned(p, true) or not _is_assigned(p, false):
			return false
	return true

## ── ③ 배치 ──
func _build_place_bar() -> void:
	for c: Node in place_grid.get_children():
		c.queue_free()
	place_title.text = ("%s — %s" if ROLL_ONLY else "%s 셋업 — %s") % [_team_name(), _step_name()]
	place_sub.text = _step_sub()
	var outs: Array = _outfield(team)
	for i: int in outs.size():
		var p: Player = outs[i]
		var b := Button.new()
		var mark: String = " ◀" if sel_player == p else ""
		b.text = _role_name(p, i) + mark
		b.custom_minimum_size = Vector2(0, 36)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.add_theme_font_size_override("font_size", 14)
		if sel_player == p:
			var sb := StyleBoxFlat.new()
			sb.bg_color = Color("f8ee4e")
			sb.border_color = Color("141016")
			sb.set_border_width_all(2)
			sb.set_corner_radius_all(6)
			b.add_theme_stylebox_override("normal", sb)
			b.add_theme_color_override("font_color", Color("141016"))
		b.pressed.connect(_select_place.bind(p))
		place_grid.add_child(b)
	place_hint.text = "선수를 끌어서(드래그) 자기 진영 빈 칸에 놓으세요 · 클릭 선택도 가능 · GK는 고정."
	btn_place_next.text = "경기 시작 ▶" if team == 1 else "다음 ▶"

func _select_place(p: Player) -> void:
	_clear_highlight()
	sel_player = p
	var nd: Node2D = ui.piece_nodes.get(p.id)
	if nd != null:
		nd.modulate = Color(1.0, 1.0, 0.45)
		_hl_node = nd
	_build_place_bar()
	place_hint.text = "%s 선택됨 — 끌어서(드래그) 자기 진영 빈 칸에 놓거나, 빈 칸을 클릭하세요." % _role_name(p, _outfield(team).find(p))

func _on_root_input(event: InputEvent) -> void:
	var mb := event as InputEventMouseButton
	if mb == null or not mb.pressed or mb.button_index != MOUSE_BUTTON_LEFT:
		return
	_handle_press(mb)

## 클릭 공용 처리 — GUI(root.gui_input)와 저수준(_input) 양쪽 경로에서 호출 (v0.8.107)
func _handle_press(mb: InputEventMouseButton) -> void:
	# 진행 버튼 우선 라우팅
	if btn_next != null and btn_next.is_visible_in_tree() and btn_next.get_global_rect().has_point(mb.position):
		print("[DBG] press routed: btn_next")
		_on_next()
		return
	if btn_auto != null and btn_auto.is_visible_in_tree() and btn_auto.get_global_rect().has_point(mb.position):
		print("[DBG] press routed: btn_auto")
		_on_auto_assign()
		return
	# GUI pressed 시그널이 소실되는 환경(에디터 4.8) 대비 — 클릭 좌표로 버튼을 직접 찾아 실행
	var hit: Button = _find_button_at(mb.position)
	if hit != null:
		print("[DBG] press routed: coord button ", hit.text)
		hit.pressed.emit()
		return
	if step != STEP_PLACE:
		return
	_drag_player = null
	_drag_active = false
	var c := _cell_at(mb.position)
	if not ui.board.in_play(c) or ui.board.is_goal_cell(c):
		return
	# 보드에서 우리 팀 선수를 누르면 선택 + 드래그 후보 (v0.8.179 클릭 선택 · v0.8.180 드래그)
	var occ: Player = null
	for p: Player in ui.tm.players:
		if p.is_on_field() and p.team == team and p.pos == c:
			occ = p
			break
	if occ != null:
		if occ.is_goalkeeper():
			place_hint.text = "GK는 고정입니다 — 다른 선수를 선택하세요."
			return
		_select_place(occ)
		_drag_player = occ
		_drag_press_px = mb.position
		return
	# 빈 칸 클릭 → 고른 선수를 그 칸으로 (클릭 이동 경로는 그대로 유지)
	if sel_player == null:
		place_hint.text = "선수를 끌어서 옮기거나, 선수를 고른 뒤 빈 칸을 클릭하세요."
		return
	var err := _drop_move(sel_player, c)
	place_hint.text = err if err != "" else _placed_msg(sel_player, c)

## 창 좌표 → 보드 설계 좌표 칸 (board_ui 는 창 크기에 맞춰 스케일·이동된다, v0.8.179)
func _cell_at(win_px: Vector2) -> Vector2i:
	var lp: Vector2 = (win_px - ui.position) / ui.scale.x
	return Vector2i(int(floor((lp.x - float(ui.ORIGIN.x)) / float(ui.CELL))), int(floor((lp.y - float(ui.ORIGIN.y)) / float(ui.CELL))))

func _placed_msg(p: Player, c: Vector2i) -> String:
	return "%s → (%d, %d) 배치 — 다른 선수를 고르거나 '%s'를 누르세요." % [_role_name(p, _outfield(team).find(p)), c.x, c.y, btn_place_next.text]

## 배치 가능 여부 — 가능하면 "", 아니면 안내 문구 (v0.8.180)
func _drop_error(p: Player, c: Vector2i) -> String:
	if p == null or not ui.board.in_play(c) or ui.board.is_goal_cell(c):
		return "보드 밖입니다 — 자기 진영의 빈 칸에 놓으세요."
	# v0.8.193: 중앙선 줄(절대 y 7)에는 선수를 두지 않는다 — 자기 진영 7줄(y 8~14 · y 0~6)만
	if c.y == 7:
		return "중앙선이 걸친 줄(y 7)에는 선수를 둘 수 없습니다 — 자기 진영 빈 칸에 놓으세요."
	if team == 0 and c.y < 8:
		return "A팀은 아래쪽 자기 진영(중앙선 줄 위)에만 배치할 수 있습니다."
	if team == 1 and c.y > 6:
		return "B팀은 위쪽 자기 진영(중앙선 줄 아래)에만 배치할 수 있습니다."
	for p2: Player in ui.tm.players:
		if p2 != p and p2.is_on_field() and p2.pos == c:
			return "다른 선수가 있는 칸입니다 — 빈 칸을 고르세요."
	return ""

## (p 를 c 로 옮긴다 — 규칙 위반이면 아무것도 바꾸지 않고 문구를 돌려준다)
func _drop_move(p: Player, c: Vector2i) -> String:
	var err := _drop_error(p, c)
	if err != "":
		return err
	if p.pos != c:
		p.pos = c
	var nd: Node2D = ui.piece_nodes.get(p.id)
	if nd != null:
		nd.position = ui._cell_to_px(c)
	return ""

## ── 드래그 앤 드롭 (v0.8.180) ──
func _handle_motion(mm: InputEventMouseMotion) -> void:
	if _drag_player == null:
		return
	if not _drag_active and mm.position.distance_to(_drag_press_px) > 6.0:
		_drag_active = true
		var nd0: Node2D = ui.piece_nodes.get(_drag_player.id)
		if nd0 != null:
			_drag_orig_z = nd0.z_index
			nd0.z_index = 90          # 끌고 다니는 선수를 맨 위로
			nd0.scale = Vector2(1.12, 1.12)
			nd0.modulate = Color(1.0, 1.0, 1.0)
			if _hl_node == nd0:
				_hl_node = null
		Input.set_default_cursor_shape(Input.CURSOR_DRAG)
	if not _drag_active:
		return
	var nd: Node2D = ui.piece_nodes.get(_drag_player.id)
	if nd != null:
		nd.position = (mm.position - ui.position) / ui.scale.x   # 말이 커서를 따라온다 (설계 좌표)
	var c := _cell_at(mm.position)
	var err := _drop_error(_drag_player, c)
	place_hint.text = ("(%d, %d)에 놓으면 배치됩니다." % [c.x, c.y]) if err == "" else err

func _handle_release(mb: InputEventMouseButton) -> void:
	if _drag_player == null:
		return
	var p: Player = _drag_player
	_drag_player = null
	if not _drag_active:
		return                       # 움직이지 않은 클릭 — press 에서 이미 선택됨
	_drag_active = false
	Input.set_default_cursor_shape(Input.CURSOR_ARROW)
	var nd: Node2D = ui.piece_nodes.get(p.id)
	if nd != null:
		nd.scale = Vector2.ONE
		nd.z_index = _drag_orig_z
	var c := _cell_at(mb.position)
	var err := _drop_move(p, c)
	if err != "" and nd != null:
		nd.position = ui._cell_to_px(p.pos)   # 거부 — 원래 칸으로 되돌림
	_select_place(p)
	place_hint.text = err if err != "" else _placed_msg(p, p.pos)

func _find_button_at(pos: Vector2) -> Button:
	var found: Button = null
	var btns: Array = root.find_children("*", "Button", true, false)
	for n: Node in btns:
		var b := n as Button
		if b != null and b.is_visible_in_tree() and b.get_global_rect().has_point(pos):
			found = b
	return found

## ── 저수준 입력 경로 (v0.8.107) — 에디터(4.8)에서 GUI 클릭 전달이 소실되어도 동작 ──
## Enter/Space = 다음, A = 자동 배정, 클릭 = 좌표 직접 판정 (GUI 완전 우회)
func _input(event: InputEvent) -> void:
	if not visible or btn_next == null:
		return
	var mb := event as InputEventMouseButton
	if mb != null and mb.button_index == MOUSE_BUTTON_LEFT:
		if mb.pressed:
			_handle_press(mb)
			get_viewport().set_input_as_handled()
			return
		if _drag_player != null:
			_handle_release(mb)
			get_viewport().set_input_as_handled()
		return
	var mm := event as InputEventMouseMotion
	if mm != null:
		if _drag_player != null:
			_handle_motion(mm)
			get_viewport().set_input_as_handled()
		return
	var key := event as InputEventKey
	if key != null and key.pressed and not key.echo:
		if key.keycode == KEY_ENTER or key.keycode == KEY_KP_ENTER or key.keycode == KEY_SPACE:
			print("[DBG] key advance (Enter/Space)")
			_on_next()
			get_viewport().set_input_as_handled()
		elif key.keycode == KEY_A and btn_auto != null and btn_auto.visible and step == STEP_ASSIGN:
			print("[DBG] key auto-assign (A)")
			_on_auto_assign()
			get_viewport().set_input_as_handled()

## ── 진행 ──
func _on_next() -> void:
	if step == STEP_ASSIGN and not _assign_all_done():
		top_sub.text = "모든 선수에게 ATK·DEF를 배정해야 다음 단계로 넘어갑니다 (자동 배정 사용 가능)."
		return
	if step == STEP_ROLL and (not roll_done or roll_spinning):
		top_sub.text = "먼저 주사위를 굴리세요."
		return
	if step == STEP_ROLL:
		_apply_rolls_to_players(team)   # 확정된 눈을 이 팀 선수 능력치에 반영 (v0.8.178)
		sel_player = null
		if ROLL_ONLY:
			if team == 0:
				team = 1
				assigned = {}
				roll_team(team)
				roll_done = false
				roll_rerolls = 3
				roll_pick = null
				_show_step()
				return
			# v0.8.179: 두 팀 추첨이 끝나면 A팀 → B팀 포메이션 배치
			team = 0
			step = STEP_PLACE
			assigned = {}
			_show_step()
			return
		if SKIP_ASSIGN:
			step = STEP_PLACE   # ② 배정 건너뜀 — 추첨 눈을 능력치로 그대로 사용 (v0.8.107)
		else:
			step = STEP_ASSIGN
	elif step == STEP_ASSIGN:
		step = STEP_PLACE
		sel_player = null
	else:
		if team == 0:
			team = 1
			sel_player = null
			if not ROLL_ONLY:   # v0.8.179: ROLL_ONLY 는 A 배치 → B 배치 (다시 추첨하지 않음)
				step = STEP_ROLL
				assigned = {}
				roll_team(team)
				roll_done = false
				roll_rerolls = 3
				roll_pick = null
		else:
			_finish()
			return
	_show_step()

## 추첨 눈을 선수에게 적용 — 야수=GK 제외 10명, GK는 ATK/DEF 5 고정 (v1.12, v0.8.107)
func _apply_rolls_to_players(t: int) -> void:
	var outs: Array = _outfield(t)
	for i: int in outs.size():
		var p: Player = outs[i]
		p.atk = int(atk_rolls[i]["final"])
		p.def_ = int(def_rolls[i]["final"])
	for p2: Player in ui.tm.players:
		if p2.team == t and p2.is_goalkeeper():
			p2.atk = 5
			p2.def_ = 5

## v0.8.181: 팀 세팅 화면에서 능력치·포메이션을 모두 정한 뒤 경기를 시작시킨다.
func complete_from_team_setup() -> void:
	HOLD = false
	visible = true
	_finish()

func _finish() -> void:
	_clear_highlight()
	assigned = {}
	sel_player = null
	visible = false
	if ui != null and ui.has_method("_set_setup_ui_hidden"):
		ui._set_setup_ui_hidden(false)   # 손패·덱 다시 표시 (v0.8.179)
	setup_finished.emit()
