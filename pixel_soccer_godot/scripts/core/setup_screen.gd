extends CanvasLayer
class_name SetupScreen
## 셋업 화면 — 규칙집 v1.12 §4: 능력치 주사위 추첨 → 사용자 배정 → 자유 포메이션 (v0.8.70)
## 양 팀(A→B) 번갈아 설정하며, 완료 시 setup_finished 발신 — board_ui가 경기를 시작한다.
## GK는 추첨 제외·ATK/DEF 5 고정, 배치도 고정(기본 자리 유지).

signal setup_finished

const STEP_ROLL := 0
const STEP_ASSIGN := 1
const STEP_PLACE := 2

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
var place_bar: HBoxContainer = null
var btn_next: Button = null
var btn_auto: Button = null
var sel_player: Player = null
var _hl_node: Node2D = null

func open() -> void:
	visible = true
	team = 0
	step = STEP_ROLL
	roll_team(team)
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

	var top := PanelContainer.new()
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

	place_bar = HBoxContainer.new()
	place_bar.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	place_bar.offset_top = -150.0
	place_bar.offset_bottom = -104.0
	place_bar.alignment = BoxContainer.ALIGNMENT_CENTER
	place_bar.add_theme_constant_override("separation", 6)
	place_bar.visible = false
	root.add_child(place_bar)

	# 진행 버튼 바 — 상단 배너 우측 정렬 (창 모서리에 붙으면 macOS 라운드 코너에 물려 클릭 불가, v0.8.77)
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

func _step_name() -> String:
	if step == STEP_ROLL:
		return "① 능력치 추첨"
	if step == STEP_ASSIGN:
		return "② 능력치 배정"
	return "③ 포메이션 배치"

func _step_sub() -> String:
	if step == STEP_ROLL:
		return "선수마다 d10을 2회 굴렸습니다 — 첫 눈이 ATK, 둘째 눈이 DEF. 중복 눈은 ATK는 큰 값 위로, DEF는 낮은 값 아래로 보정됩니다 (v1.12). 다음 → 배정"
	if step == STEP_ASSIGN:
		return "선수를 클릭해 선택한 뒤, 남은 ATK/DEF 값을 클릭해 배정하세요. 1~10 각 값은 팀에서 한 번만 쓰입니다."
	return "선수를 클릭해 선택한 뒤, 자기 진영 반(중앙선 포함)의 칸을 클릭해 배치하세요. GK는 고정입니다."

func _show_step() -> void:
	top_title.text = "%s 셋업 — %s" % [_team_name(), _step_name()]
	top_sub.text = _step_sub()
	body_panel.visible = step != STEP_PLACE
	place_bar.visible = step == STEP_PLACE
	btn_auto.visible = step == STEP_ASSIGN
	if team == 1 and step == STEP_PLACE:
		btn_next.text = "경기 시작 ▶"
	else:
		btn_next.text = "다음 ▶"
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

func _clear_highlight() -> void:
	if _hl_node != null:
		_hl_node.modulate = Color(1, 1, 1)
		_hl_node = null

## ── ① 추첨 표시 ──
func _build_roll_body() -> void:
	var outs: Array = _outfield(team)
	for i: int in outs.size():
		var p: Player = outs[i]
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 14)
		var nm := Label.new()
		nm.text = _role_name(p, i)
		nm.custom_minimum_size = Vector2(64, 0)
		row.add_child(nm)
		var la := Label.new()
		var atk_note: String = " (중복 보정)" if bool(atk_rolls[i]["adjusted"]) else ""
		la.text = "ATK 굴림 %d → %d%s" % [int(atk_rolls[i]["raw"]), int(atk_rolls[i]["final"]), atk_note]
		la.custom_minimum_size = Vector2(210, 0)
		row.add_child(la)
		var ld := Label.new()
		var def_note: String = " (중복 보정)" if bool(def_rolls[i]["adjusted"]) else ""
		ld.text = "DEF 굴림 %d → %d%s" % [int(def_rolls[i]["raw"]), int(def_rolls[i]["final"]), def_note]
		row.add_child(ld)
		body.add_child(row)

## ── ② 배정 ──
func _pool_free(stat_is_atk: bool) -> Array[int]:
	var used: Array[int] = []
	for p: Player in _outfield(team):
		if not _is_assigned(p, stat_is_atk):
			continue  # 미배정 선수의 추첨 임시값은 배정된 값이 아니므로 풀에서 제외 (v0.8.77)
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
	for c: Node in place_bar.get_children():
		c.queue_free()
	var hint := Label.new()
	hint.text = "배치 선수:"
	place_bar.add_child(hint)
	var outs: Array = _outfield(team)
	for i: int in outs.size():
		var p: Player = outs[i]
		var b := Button.new()
		var mark: String = " ◀" if sel_player == p else ""
		b.text = _role_name(p, i) + mark
		b.pressed.connect(_select_place.bind(p))
		place_bar.add_child(b)
	var note := Label.new()
	note.text = "  (GK 고정 — 클릭한 칸으로 이동)"
	place_bar.add_child(note)

func _select_place(p: Player) -> void:
	_clear_highlight()
	sel_player = p
	var nd: Node2D = ui.piece_nodes.get(p.id)
	if nd != null:
		nd.modulate = Color(1.0, 1.0, 0.45)
		_hl_node = nd
	_build_place_bar()

func _on_root_input(event: InputEvent) -> void:
	var mb := event as InputEventMouseButton
	if mb == null or not mb.pressed or mb.button_index != MOUSE_BUTTON_LEFT:
		return
	_handle_press(mb)

## 클릭 공용 처리 — GUI(root.gui_input)와 저수준(_input) 양쪽 경로에서 호출 (v0.8.77)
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
	if step != STEP_PLACE or sel_player == null:
		return
	var px: Vector2 = mb.position
	var c := Vector2i(int(floor((px.x - float(ui.ORIGIN.x)) / float(ui.CELL))), int(floor((px.y - float(ui.ORIGIN.y)) / float(ui.CELL))))
	if not ui.board.in_play(c) or ui.board.is_goal_cell(c):
		return
	if team == 0 and c.y < 7:
		return
	if team == 1 and c.y > 7:
		return
	for p: Player in ui.tm.players:
		if p != sel_player and p.is_on_field() and p.pos == c:
			return
	sel_player.pos = c
	var nd: Node2D = ui.piece_nodes.get(sel_player.id)
	if nd != null:
		nd.position = ui._cell_to_px(c)
	top_sub.text = "%s → (%d, %d) 배치 — 다른 선수를 선택하거나 경기 시작을 누르세요." % [_step_name(), c.x, c.y]

func _find_button_at(pos: Vector2) -> Button:
	var found: Button = null
	var btns: Array = root.find_children("*", "Button", true, false)
	for n: Node in btns:
		var b := n as Button
		if b != null and b.is_visible_in_tree() and b.get_global_rect().has_point(pos):
			found = b
	return found

## ── 저수준 입력 경로 (v0.8.77) — 에디터(4.8)에서 GUI 클릭 전달이 소실되어도 동작 ──
## Enter/Space = 다음, A = 자동 배정, 클릭 = 좌표 직접 판정 (GUI 완전 우회)
func _input(event: InputEvent) -> void:
	if not visible or btn_next == null:
		return
	var mb := event as InputEventMouseButton
	if mb != null and mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
		_handle_press(mb)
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
	if step == STEP_ROLL:
		step = STEP_ASSIGN
	elif step == STEP_ASSIGN:
		step = STEP_PLACE
		sel_player = null
	else:
		if team == 0:
			team = 1
			step = STEP_ROLL
			assigned = {}
			sel_player = null
			roll_team(team)
		else:
			_finish()
			return
	_show_step()

func _finish() -> void:
	_clear_highlight()
	assigned = {}
	sel_player = null
	visible = false
	setup_finished.emit()
