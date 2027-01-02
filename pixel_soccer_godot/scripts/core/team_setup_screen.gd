extends MenuScreen
class_name TeamSetupScreen
## v0.8.181: 팀 세팅 화면 — 한 팀의 '선수 능력치 생성'과 '포메이션 배치'를 한 화면에서 한다.
##  왼쪽: 자기 진영 절반 보드(9×8) · 오른쪽: 선수 카드 3열 + [선수 생성] 버튼.
##  [선수 생성] 을 누르면 선수 카드가 만들어지고(이미지 + 랜덤 ATK·DEF), 카드/말을 끌어다(또는 눌러 고른 뒤 칸을 눌러) 배치한다.
##  A팀 → B팀 각각 마치면 app.gd 가 board_ui(경기)를 시작시킨다.

signal back_pressed
signal done_pressed(team: int)

const ROWS := 8
const COLS := 9
const CELL_MAX := 112.0
const CARD_W := 158
const CARD_H := 124

## 팀별 확정 결과 — app.gd 가 다시 열거나, 대전 설정 화면이 완료 표시를 읽는다.
##  team(int) -> { "atk": [10], "def": [10], "pos": [10 Vector2i(절대 좌표)], "sprite": [10 String] }
static var RESULTS: Dictionary = {}

var ui: Node = null                  # board_ui (선수 데이터·이름·등번호)
var team := 0                        # 0=A(빨강) / 1=B(파랑)
var generated := false               # 선수 생성 완료 여부
var atk_vals: Array = []             # 야수 10명 ATK (idx 순)
var def_vals: Array = []             # 야수 10명 DEF
var sprites: Array = []              # 야수 10명 스프라이트 변형 (p1~p10 무작위)
var placed: Dictionary = {}          # 야수 idx -> Vector2i (보드 절대 좌표)
var sel_idx := -1                    # 선택된 야수 idx

var crumb_lbl: Label = null
var title_lbl: Label = null
var board_frame: PanelContainer = null
var board_area: Control = null
var cell_views: Array = []           # ColorRect 72개 (9×8)
var piece_views: Dictionary = {}     # idx -> TextureRect · -1 = GK
var cards: Array = []                # PanelContainer 10장
var grid: GridContainer = null
var btn_generate: Button = null
var btn_next: Button = null
var btn_back: Button = null
var status_lbl: Label = null
var hint_lbl: Label = null
var ghost: TextureRect = null
var _cell := 56.0
var _tex_cache: Dictionary = {}
var _drag_kind := ""                 # "" | "card" | "piece"
var _drag_idx := -1
var _drag_press := Vector2.ZERO
var _drag_on := false

func _ready() -> void:
	layer = 60
	visible = false
	_build()

# ── 정적 상태 (app.gd · ModeScreen 이 읽는다) ──
static func reset_results() -> void:
	RESULTS.clear()

static func is_done(t: int) -> bool:
	return RESULTS.has(t)

static func both_done() -> bool:
	return RESULTS.has(0) and RESULTS.has(1)

# ── 열기 ──
func open(t: int, ui_node: Node = null) -> void:
	visible = true
	team = t
	if ui_node != null:
		ui = ui_node
	generated = false
	atk_vals = []
	def_vals = []
	sprites = []
	placed.clear()
	sel_idx = -1
	_tex_cache.clear()
	if RESULTS.has(t):
		_restore(int(t))
	_paint_cells()          # 팀마다 골대 칸(색)이 위/아래로 달라진다
	_place_cells()
	_update_header()
	_refresh_all()
	_layout_board.call_deferred()

## 칸 색 — 골대(GK 자리) 칸만 금색으로 표시 (팀 A = 아래쪽, 팀 B = 위쪽)
func _paint_cells() -> void:
	var gk: Vector2i = _gk_cell()
	for i: int in cell_views.size():
		var rect: ColorRect = cell_views[i]
		var x: int = i % COLS
		var row: int = i / COLS
		if x == gk.x and _abs_y(row) == gk.y:
			rect.color = Color(0.95, 0.72, 0.24, 0.55)
		else:
			rect.color = Color(0.16, 0.45, 0.20) if (x + row) % 2 == 0 else Color(0.14, 0.42, 0.18)

func _restore(t: int) -> void:
	var r: Dictionary = RESULTS[t]
	generated = true
	atk_vals = (r["atk"] as Array).duplicate()
	def_vals = (r["def"] as Array).duplicate()
	sprites = (r["sprite"] as Array).duplicate()
	var pos_arr: Array = r["pos"]
	for i: int in pos_arr.size():
		var v: Vector2i = pos_arr[i]
		if v.x >= 0 and v.y >= 0:
			placed[i] = v

# ── 화면 구성 ──
func _build() -> void:
	build_root()
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side: String in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 24)
	root.add_child(margin)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 8)
	margin.add_child(col)
	# 머리글
	var header := VBoxContainer.new()
	header.add_theme_constant_override("separation", 0)
	col.add_child(header)
	crumb_lbl = make_label("대전 설정 › 팀 세팅", 13, MUTED)
	header.add_child(crumb_lbl)
	title_lbl = make_label("팀 세팅", 28, GOLD_L)
	header.add_child(title_lbl)
	# 본문 (왼쪽 보드 · 오른쪽 카드)
	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 18)
	col.add_child(body)
	_build_left(body)
	_build_right(body)
	_build_footer(col)
	# 드래그 고스트 (맨 위)
	ghost = TextureRect.new()
	ghost.visible = false
	ghost.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ghost.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ghost.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ghost.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	ghost.modulate = Color(1, 1, 1, 0.85)
	ghost.z_index = 100
	root.add_child(ghost)

func _build_left(body: HBoxContainer) -> void:
	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.add_theme_constant_override("separation", 6)
	body.add_child(left)
	left.add_child(make_label("포메이션 보드 — 자기 진영 9×8 (골대 쪽이 자기 진영 끝)", 14, DIM))
	board_frame = make_panel(PANEL_BD, 2, 10, 8)
	board_frame.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left.add_child(board_frame)
	var center := CenterContainer.new()
	board_frame.add_child(center)
	board_area = Control.new()
	board_area.name = "BoardArea"
	board_area.clip_contents = true
	board_area.custom_minimum_size = Vector2(COLS, ROWS) * _cell
	center.add_child(board_area)
	board_frame.resized.connect(_layout_board)
	# 칸 72개 (9×8)
	for row: int in ROWS:
		for x: int in COLS:
			var rect := ColorRect.new()
			rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
			rect.color = Color(0.16, 0.45, 0.20) if (x + row) % 2 == 0 else Color(0.14, 0.42, 0.18)
			board_area.add_child(rect)
			cell_views.append(rect)
	# 골대 표시 (GK 자리)
	var goal_lbl := make_label("골대", 12, Color(0.85, 0.62, 0.2))
	goal_lbl.name = "GoalMark"
	goal_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	board_area.add_child(goal_lbl)

func _build_right(body: HBoxContainer) -> void:
	var right := VBoxContainer.new()
	right.custom_minimum_size = Vector2(516, 0)
	right.add_theme_constant_override("separation", 8)
	body.add_child(right)
	var gen_row := HBoxContainer.new()
	gen_row.add_theme_constant_override("separation", 12)
	right.add_child(gen_row)
	btn_generate = make_button("선수 생성", Vector2(190, 44), true, 18)
	btn_generate.pressed.connect(_generate)
	gen_row.add_child(btn_generate)
	status_lbl = make_label("", 14, DIM, HORIZONTAL_ALIGNMENT_LEFT, true)
	status_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	status_lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	gen_row.add_child(status_lbl)
	right.add_child(make_label("선수 카드 (3열) — 카드를 끌어다(또는 눌러 고른 뒤 칸을 눌러) 보드에 배치", 14, DIM))
	var sc := ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	right.add_child(sc)
	var wrap := CenterContainer.new()
	wrap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(wrap)
	grid = GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	wrap.add_child(grid)

func _build_footer(col: VBoxContainer) -> void:
	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 12)
	col.add_child(foot)
	btn_back = make_button("← 대전 설정으로", Vector2(200, 46), false, 17)
	btn_back.pressed.connect(func() -> void: back_pressed.emit())
	foot.add_child(btn_back)
	hint_lbl = make_label("", 14, GOLD_L, HORIZONTAL_ALIGNMENT_LEFT, true)
	hint_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hint_lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	foot.add_child(hint_lbl)
	btn_next = make_button("다음 ▶", Vector2(220, 46), true, 17)
	btn_next.pressed.connect(_on_next)
	foot.add_child(btn_next)

func _update_header() -> void:
	if title_lbl == null:
		return
	var nm: String = "A팀 (빨강)" if team == 0 else "B팀 (파랑)"
	crumb_lbl.text = "대전 설정 › %s 세팅" % ("A팀" if team == 0 else "B팀")
	title_lbl.text = "%s — 선수 세팅" % nm

# ── 보드 배치·그리기 ──
func _layout_board() -> void:
	if board_frame == null or board_area == null:
		return
	var avail: Vector2 = board_frame.size - Vector2(24, 24)
	if avail.x < 60.0 or avail.y < 60.0:
		return
	var c: float = floor(min(avail.x / float(COLS), avail.y / float(ROWS)))
	c = clampf(c, 24.0, CELL_MAX)
	board_area.custom_minimum_size = Vector2(COLS, ROWS) * c
	if c != _cell:
		_cell = c
		_place_cells()
		_rebuild_pieces()

func _place_cells() -> void:
	for i: int in cell_views.size():
		var rect: ColorRect = cell_views[i]
		var col: int = i % COLS
		var row: int = i / COLS
		rect.position = Vector2(col, row) * _cell
		rect.size = Vector2(_cell, _cell)
	var gm: Label = board_area.get_node_or_null("GoalMark") as Label
	if gm != null:
		gm.position = Vector2(_gk_cell().x, _disp_row(_gk_cell().y)) * _cell + Vector2(4, 2)

func _rebuild_pieces() -> void:
	for v: Variant in piece_views.values():
		(v as Node).queue_free()
	piece_views.clear()
	_add_piece_view(-1, _gk_cell(), "gk")
	for key: Variant in placed.keys():
		var idx: int = int(key)
		var variant: String = str(sprites[idx]) if idx < sprites.size() else ""
		_add_piece_view(idx, placed[idx], variant)

func _add_piece_view(idx: int, c: Vector2i, variant: String) -> void:
	var r := _cell_rect(c)
	var tr := TextureRect.new()
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	tr.texture = _sprite_tex(variant)
	tr.position = r.position - board_area.global_position
	tr.size = r.size
	if idx >= 0 and idx == sel_idx:
		tr.modulate = Color(1.0, 1.0, 0.55)
	board_area.add_child(tr)
	piece_views[idx] = tr

func _cell_rect(c: Vector2i) -> Rect2:
	var row: int = _disp_row(c.y)
	return Rect2(board_area.global_position + Vector2(c.x, row) * _cell, Vector2(_cell, _cell))

func _cell_at(pos: Vector2) -> Vector2i:
	if board_area == null:
		return Vector2i(-1, -1)
	var lp: Vector2 = pos - board_area.global_position
	if lp.x < 0.0 or lp.y < 0.0 or lp.x >= COLS * _cell or lp.y >= ROWS * _cell:
		return Vector2i(-1, -1)
	var row: int = int(lp.y / _cell)
	var col: int = int(lp.x / _cell)
	if row < 0 or row >= ROWS or col < 0 or col >= COLS:
		return Vector2i(-1, -1)
	return Vector2i(col, _abs_y(row))

func _disp_row(abs_y: int) -> int:
	return abs_y - 7 if team == 0 else abs_y

func _abs_y(row: int) -> int:
	return row + 7 if team == 0 else row

func _gk_cell() -> Vector2i:
	return Vector2i(4, 14 if team == 0 else 0)

func _idx_at_cell(c: Vector2i) -> int:
	for key: Variant in placed.keys():
		if placed[key] == c:
			return int(key)
	return -1

func _outfield() -> Array:
	var outs: Array = []
	if ui == null:
		return outs
	for p: Player in ui.tm.players:
		if int(p.team) == team and not p.is_goalkeeper():
			outs.append(p)
	return outs

func _role_name_by_idx(idx: int) -> String:
	var outs: Array = _outfield()
	if idx < 0 or idx >= outs.size():
		return "?"
	var p: Player = outs[idx]
	return "%s%d" % [["DF", "MF", "FW"][p.role - 1], idx + 1]

# ── 카드·상태 표시 ──
func _refresh_all() -> void:
	_update_header()
	_rebuild_cards()
	_rebuild_pieces()
	_update_status()
	_update_next()

func _rebuild_cards() -> void:
	for c: Node in grid.get_children():
		grid.remove_child(c)
		c.queue_free()
	cards.clear()
	var outs: Array = _outfield()
	for i: int in outs.size():
		var p: Player = outs[i]
		var card := PanelContainer.new()
		card.custom_minimum_size = Vector2(CARD_W, CARD_H)
		var sb := StyleBoxFlat.new()
		var is_sel: bool = i == sel_idx
		sb.bg_color = BTN_HOVER if is_sel else BTN
		sb.border_color = GOLD if is_sel else (Color("3f9a62") if placed.has(i) else PANEL_BD)
		sb.set_border_width_all(3 if is_sel else 2)
		sb.set_corner_radius_all(8)
		sb.content_margin_left = 8.0
		sb.content_margin_right = 8.0
		sb.content_margin_top = 6.0
		sb.content_margin_bottom = 6.0
		card.add_theme_stylebox_override("panel", sb)
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 2)
		v.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.add_child(v)
		var top := HBoxContainer.new()
		top.add_theme_constant_override("separation", 8)
		top.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_child(top)
		var pic := TextureRect.new()
		pic.custom_minimum_size = Vector2(52, 52)
		pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		pic.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if generated and i < sprites.size():
			pic.texture = _sprite_tex(str(sprites[i]))
		top.add_child(pic)
		var tv := VBoxContainer.new()
		tv.add_theme_constant_override("separation", 0)
		tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tv.mouse_filter = Control.MOUSE_FILTER_IGNORE
		top.add_child(tv)
		tv.add_child(make_label(_role_name_by_idx(i), 17, CREAM))
		tv.add_child(make_label("%d번 %s" % [p.number, p.pname], 12, DIM))
		if generated and i < atk_vals.size():
			v.add_child(make_label("ATK %d   DEF %d" % [int(atk_vals[i]), int(def_vals[i])], 16, GOLD_L))
		else:
			v.add_child(make_label("이미지 · 능력치 미생성", 12, MUTED))
		var st_txt: String = "배치됨" if placed.has(i) else ("생성 완료" if generated else "생성 전")
		var st_col: Color = Color("7fd6a0") if placed.has(i) else MUTED
		v.add_child(make_label(st_txt, 12, st_col))
		grid.add_child(card)
		cards.append(card)

func _update_status() -> void:
	if status_lbl == null:
		return
	if not generated:
		status_lbl.text = "선수 생성 버튼을 누르면 각 선수의 이미지와 랜덤 능력치(ATK · DEF)가 정해집니다."
	else:
		status_lbl.text = "선수 생성 완료 — 보드에 %d / 10명 배치" % placed.size()
	btn_generate.text = "다시 생성" if generated else "선수 생성"

func _update_next() -> void:
	if btn_next == null:
		return
	btn_next.text = "경기 시작 ▶" if is_done(1 - team) else "다음 ▶"

# ── 선수 생성 ──
func _generate() -> void:
	generated = true
	placed.clear()
	sel_idx = -1
	atk_vals = _roll_perm(true)
	def_vals = _roll_perm(false)
	# 선수 이미지 — p1~p10 을 무작위로 섞어 배정 (등번호 순서와 무관하게 매 경기 달라진다)
	var pool: Array = []
	for n: int in range(1, 11):
		pool.append("p%d" % n)
	pool.shuffle()
	sprites = pool
	hint_lbl.text = "선수 카드가 생성되었습니다 — 카드를 끌어다 자기 진영 빈 칸에 놓으세요 (눌러서 고른 뒤 칸 클릭도 가능)."
	_refresh_all()

## 야수 10명 능력치 — d10 열 번, 중복이면 ATK는 위로 · DEF는 아래로 보정 (규칙집 §4, SetupScreen 과 같은 규칙)
func _roll_perm(upward: bool) -> Array:
	var used: Array[int] = []
	var out: Array = []
	for i: int in 10:
		var raw: int = randi_range(1, 10)
		var fin: int = raw
		if used.has(raw):
			fin = _adjust(used, raw, upward)
		used.append(fin)
		out.append(fin)
	return out

func _adjust(used: Array[int], raw: int, upward: bool) -> int:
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

## ── 배치 ──
func _place_error(idx: int, c: Vector2i) -> String:
	if idx < 0 or idx >= 10:
		return "선수 카드를 먼저 고르세요."
	if c.x < 0 or c.y < 0:
		return "보드 밖입니다 — 자기 진영의 빈 칸에 놓으세요."
	if team == 0 and c.y < 7:
		return "A팀은 아래쪽 자기 진영(중앙선 포함)에만 배치할 수 있습니다."
	if team == 1 and c.y > 7:
		return "B팀은 위쪽 자기 진영(중앙선 포함)에만 배치할 수 있습니다."
	if c == _gk_cell():
		return "골키퍼 자리입니다 — 다른 빈 칸을 고르세요."
	var occ: int = _idx_at_cell(c)
	if occ >= 0 and occ != idx:
		return "다른 선수가 있는 칸입니다 — 빈 칸을 고르세요."
	return ""

func _try_place(idx: int, c: Vector2i) -> bool:
	var err: String = _place_error(idx, c)
	if err != "":
		hint_lbl.text = err
		return false
	placed[idx] = c
	sel_idx = idx
	hint_lbl.text = "%s → (%d, %d) 배치 — 남은 선수 %d명." % [_role_name_by_idx(idx), c.x, c.y, 10 - placed.size()]
	return true

## 확정 — 선수 데이터에 반영하고 팀 결과를 저장한다.
func _commit() -> void:
	if ui == null:
		return
	var outs: Array = _outfield()
	for i: int in outs.size():
		var p: Player = outs[i]
		p.atk = int(atk_vals[i])
		p.def_ = int(def_vals[i])
		p.sprite_variant = str(sprites[i])
		if placed.has(i):
			p.pos = placed[i]
	for p2: Player in ui.tm.players:
		if int(p2.team) == team and p2.is_goalkeeper():
			p2.atk = 5
			p2.def_ = 5
	var pos_arr: Array = []
	for i: int in 10:
		pos_arr.append(placed.get(i, Vector2i(-1, -1)))
	RESULTS[team] = {
		"atk": atk_vals.duplicate(),
		"def": def_vals.duplicate(),
		"pos": pos_arr,
		"sprite": sprites.duplicate(),
	}

func _on_next() -> void:
	if not generated:
		hint_lbl.text = "먼저 [선수 생성]을 눌러 선수 카드를 만드세요."
		return
	if placed.size() < 10:
		hint_lbl.text = "10명을 모두 보드에 배치해야 다음으로 넘어갑니다 (남은 %d명)." % (10 - placed.size())
		return
	_commit()
	done_pressed.emit(team)

# ── 입력 ──
func _input(event: InputEvent) -> void:
	if not _showing():
		return
	var mb := event as InputEventMouseButton
	if mb != null and mb.button_index == MOUSE_BUTTON_LEFT:
		if mb.pressed:
			_press(mb.position)
		else:
			_release(mb.position)
		get_viewport().set_input_as_handled()
		return
	var mm := event as InputEventMouseMotion
	if mm != null:
		_motion(mm.position)
		return
	var key := event as InputEventKey
	if key != null and key.pressed and not key.echo:
		if key.keycode == KEY_ESCAPE:
			back_pressed.emit()
			get_viewport().set_input_as_handled()
		elif key.keycode == KEY_ENTER or key.keycode == KEY_KP_ENTER:
			_on_next()
			get_viewport().set_input_as_handled()

## 누르기 — 버튼 → 카드(드래그 후보) → 보드의 말(선택·드래그 후보) → 빈 칸(선택된 카드 배치) 순서
func _press(pos: Vector2) -> void:
	_drag_kind = ""
	_drag_idx = -1
	_drag_on = false
	if btn_back.get_global_rect().has_point(pos):
		back_pressed.emit()
		return
	if btn_generate.get_global_rect().has_point(pos):
		_generate()
		return
	if btn_next.get_global_rect().has_point(pos):
		_on_next()
		return
	for i: int in cards.size():
		var card: Control = cards[i]
		if card.get_global_rect().has_point(pos):
			if not generated:
				hint_lbl.text = "먼저 [선수 생성]을 눌러 선수 카드를 만드세요."
				return
			_drag_kind = "card"
			_drag_idx = i
			_drag_press = pos
			return
	var c: Vector2i = _cell_at(pos)
	if c.x < 0:
		return
	var hit: int = _idx_at_cell(c)
	if hit >= 0:
		sel_idx = hit
		_drag_kind = "piece"
		_drag_idx = hit
		_drag_press = pos
		hint_lbl.text = "%s 선택됨 — 다른 빈 칸으로 끌거나 빈 칸을 클릭하세요." % _role_name_by_idx(hit)
		_refresh_all()
		return
	if c == _gk_cell():
		hint_lbl.text = "골키퍼(GK) 자리는 고정입니다 — 다른 빈 칸에 배치하세요."
		return
	if sel_idx >= 0:
		if _try_place(sel_idx, c):
			_refresh_all()
		return
	hint_lbl.text = "선수 카드를 끌어다 놓거나, 카드를 눌러 고른 뒤 빈 칸을 클릭하세요."

func _motion(pos: Vector2) -> void:
	if _drag_kind == "" or _drag_idx < 0:
		return
	if not _drag_on:
		if pos.distance_to(_drag_press) <= 6.0:
			return
		_drag_on = true
		_show_ghost(_drag_idx)
		Input.set_default_cursor_shape(Input.CURSOR_DRAG)
	_move_ghost(pos)
	var c: Vector2i = _cell_at(pos)
	if c.x < 0:
		hint_lbl.text = "보드 위 자기 진영 칸에 놓으세요."
		return
	var err: String = _place_error(_drag_idx, c)
	hint_lbl.text = ("(%d, %d)에 놓으면 배치됩니다." % [c.x, c.y]) if err == "" else err

func _release(pos: Vector2) -> void:
	if _drag_kind == "":
		return
	var idx: int = _drag_idx
	var on: bool = _drag_on
	_drag_kind = ""
	_drag_idx = -1
	_drag_on = false
	_hide_ghost()
	if on:
		Input.set_default_cursor_shape(Input.CURSOR_ARROW)
	if not on:
		# 움직이지 않은 클릭 = 선택
		sel_idx = idx
		hint_lbl.text = "%s 선택됨 — 보드의 자기 진영 빈 칸을 클릭하거나 끌어다 놓으세요." % _role_name_by_idx(idx)
		_refresh_all()
		return
	var c: Vector2i = _cell_at(pos)
	if c.x < 0:
		hint_lbl.text = "보드 밖에 놓쳤습니다 — 자기 진영의 빈 칸에 놓으세요."
		_refresh_all()
		return
	_try_place(idx, c)
	_refresh_all()

func _show_ghost(idx: int) -> void:
	if ghost == null:
		return
	var variant: String = str(sprites[idx]) if idx < sprites.size() else ""
	ghost.texture = _sprite_tex(variant)
	var sz: float = _cell * 1.15
	ghost.size = Vector2(sz, sz)
	ghost.visible = true

func _move_ghost(pos: Vector2) -> void:
	if ghost != null and ghost.visible:
		ghost.position = pos - ghost.size * 0.5

func _hide_ghost() -> void:
	if ghost != null:
		ghost.visible = false

## 스프라이트 시트(32×32 프레임)의 첫 프레임 — 정면(idle down) 모습
func _sprite_tex(variant: String) -> Texture2D:
	if variant == "":
		return null
	if _tex_cache.has(variant):
		return _tex_cache[variant]
	var team_txt: String = "red" if team == 0 else "blue"
	var sheet: Texture2D = load("res://assets/soccer_sprites/%s_%s.png" % [team_txt, variant])
	if sheet == null:
		return null
	var at := AtlasTexture.new()
	at.atlas = sheet
	at.region = Rect2(0, 0, 32, 32)
	_tex_cache[variant] = at
	return at
