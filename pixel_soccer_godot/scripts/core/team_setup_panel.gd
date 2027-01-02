extends PanelContainer
class_name TeamSetupPanel
## v0.8.182: 대전 설정 화면 안에 펼쳐지는 팀 세팅 패널 (화면 이동 없음 — 팀 박스 아래 남는 공간에 표시).
##  왼쪽: 자기 진영 절반 보드(자기 진영 7줄 + 중앙선 줄 = 9×8) · 오른쪽: 선수 카드 3열 + [선수 생성].
##  선수 카드는 메인 화면에서 쓰는 선수 카드(board_ui.make_player_card)를 축소해 그대로 쓴다 — 생성 전에는 능력 카드 뒷면.
##  A팀 → B팀 각각 마치면 ModeScreen 이 app.gd 에 알려 경기를 시작한다(양 팀 완료 시).
## v0.8.183: 보드에 흰색 구역선(페널티 에리어 · 골키퍼 박스 · 페널티 아크 · 중앙선/센터서클 = 메인 보드와 같은 표시)과
##  골대(그물)를 그리고, 카드에 호버하면 메인 카드 크기로 확대 미리보기를 띄운다.
## v0.8.184: 칸을 세로로 긴 직사각형(1 : 1.25)으로 · 호버 확대는 카드 3열 너비만큼 크게(애니메이션) · 끌 때는 카드 자체가 따라오고
##  확대 카드를 잡고 끌어도 그 카드를 놓는다.
## v0.8.185: 포메이션 보드 영역 7 : 카드 영역 3 (카드 열 수는 영역 폭에 맞춰 자동 — 좁으면 2열 + 스크롤) · 보드는 포메이션 영역을 최대한 꽉 채운다 ·
##  골대 그물 띠는 없앤다 · 보드에 놓는 말은 픽셀 스프라이트 대신 미니 선수 카드 · 카드를 내려놓으면 위에서 꽂히는 임팩트 모션
##  (낙하 · 찌그러짐 · 반동 · 칸 플래시 · 먼지 · 보드 흔들림).
## v0.8.186: 배치한 선수의 카드 자리는 비워 둔다(카드가 슬롯을 떠난다) · 카드는 슬롯에서 꺼내 드래그하고 놓으면
##  그 카드가 보드 칸으로 날아가 미니 카드로 꽂힌다 · 호버하면 미리보기 사본이 아니라 슬롯의 그 카드 자체가
##  제자리에서 커진다(원래 크기의 카드가 뒤에 남지 않는다).
## v0.8.191: 선수 생성 덱은 보드 판 정중앙에 놓인다 · 선수 카드 그리드 = 3열 (카드 영역 4.5 : 보드 5.5, 카드 크기는 3열 폭에서 계산) ·
##  호버한 카드는 자기 칸을 포함한 2×2 블록에 크게 그려지고 나머지 카드는 블록을 비워 둔 남은 칸을 차례대로 채운다(재배치).
## v0.8.190: 포메이션 보드에 중앙선이 걸친 줄을 한 줄 더 그린다 — 홈(team 0)은 맨 위, 어웨이는 맨 아래(반대).
##  중앙선·센터서클은 그 줄의 한가운데에 그리고, 그 줄에는 카드를 둘 수 없다 (상대 진영 쪽 반이 보이는 자리).
## v0.8.189: 선수 생성 = 덱에서 카드를 한 장씩 뒤집어 슬롯에 넣는 연출 · 포지션(DF/MF/FW) 표기 제거(등번호+이름만) ·
##  호버 확대 = 카드 2×2(4장) 크기(2.0배) · 보드의 미니 카드도 호버하면 커진다 · 보드 말을 끌면 원래 말을 그대로 옮긴다(남는 사본 없음).
## v0.8.187: 호버로 카드가 커지면 그만큼 옆·아래 카드들이 밀려나며 자리를 비켜 준다(격자 정렬 유지 — 아코디언: 호버한 카드의
##  행 높이·열 폭이 커지고 나머지 카드가 그만큼 바깥으로 슬라이드, 카드 판은 폭에 맞게 살짝 축소되어 다 보인다) ·
##  보드 판이 포메이션 영역을 가로·세로 모두 꽉 채운다.
## v0.8.193: 선수 생성 전 카드 자리에 깔려 있던 뒷면(10장)을 없앤다(생성 전에는 빈 자리) · 카드 위 작은 이름 라벨 삭제(카드가
##  자리 맨 위에서 시작) · 카드를 포메이션에 놓으면 그 자리를 남기지 않고 남은 카드를 당겨 빈칸 없이 정렬(슬라이드) ·
##  포메이션 보드 = 자기 진영 7줄 + 중앙선이 걸친 줄 1줄(총 8줄) — 실제 경기에서 중앙선 줄(절대 y 7)에는 아무도 서지 않는다.

signal done_pressed(team: int)

const COLS := 9
const ROWS := 8                  # v0.8.193: 자기 진영 7줄 + 중앙선이 걸친 줄 1줄 (홈 = 맨 위 · 어웨이 = 맨 아래)
const OWN_ROWS := 7              # v0.8.193: 실제 경기 보드 15줄 = 자기 진영 7줄 + 중앙선 줄(7) + 상대 진영 7줄
const BLOCKED_Y := -99           # v0.8.190: 중앙선이 걸친 줄 — 어느 팀 땅도 아니라 배치 불가
const CELL_MAX := 220.0          # v0.8.187: 보드가 영역을 꽉 채우게 되어 칸이 커질 수 있다
const CELL_RATIO := 1.25         # v0.8.184 비율 — v0.8.187부터는 쓰지 않는다 (칸 가로·세로를 따로 계산해 영역을 꽉 채움)
const CARD_COLS := 3             # v0.8.191: 카드 그리드 = 3열 고정 (10장 → 4줄, 호버 중에는 5줄)
const CARD_W_BASE := 240.0       # make_player_card 기본 카드 크기
const CARD_H_BASE := 336.0
const GAP := 8
const PIECE_HOVER_GROW := 1.9    # v0.8.189: 보드 위 미니 카드에 호버하면 이만큼 커진다
const DRAG_SCALE := 0.8          # v0.8.184: 드래그 중 따라오는 카드 (보드를 너무 가리지 않는 크기)
const CARD_TOP := 0.0            # v0.8.193: 슬롯 안에서 카드가 시작하는 높이 (이름 라벨 줄 삭제 → 맨 위)
const LABEL_H := 0.0             # v0.8.193: 이름 라벨 줄 없음

const GOLD := Color("f4c43c")
const GOLD_L := Color("ffe996")
const TEXT := Color("eef0f6")
const DIM := Color("9aa0b8")
const MUTED := Color("7f87a0")
const CREAM := Color("f4f0de")
const BTN := Color("1c2238")
const BTN_HOVER := Color("2b3558")
const INK := Color("141016")
const PANEL_BD := Color("2b3046")
const TEAM_COLORS: Array = [Color("d22c2b"), Color("2f72d8")]

## 팀별 확정 결과 — 팀 박스 완료 표시·재진입 복원용.
##  team(int) -> { "atk": [10], "def": [10], "pos": [10 Vector2i(절대 좌표)], "sprite": [10 String] }
static var RESULTS: Dictionary = {}
static var DEAL_ANIM := true          # v0.8.189: 선수 생성 덱 연출 (headless 에서는 자동으로 끈다)
static var FORCE_DEAL_ANIM := false   # 테스트에서 연출을 강제로 켤 때

var ui: Node = null
var team := 0
var generated := false
var atk_vals: Array = []
var def_vals: Array = []
var sprites: Array = []
var placed: Dictionary = {}       # 야수 idx -> Vector2i (보드 절대 좌표)
var sel_idx := -1

var title_lbl: Label = null
var status_lbl: Label = null
var hint_lbl: Label = null
var btn_generate: Button = null
var board_frame: PanelContainer = null
var board_area: Control = null
var cell_views: Array = []
var piece_views: Dictionary = {}   # idx -> Control(미니 선수 카드) · -1 = GK
var cards: Array = []              # 슬롯 Control 10개
var grid: Control = null           # v0.8.187: 카드 판(수동 배치 Control — 호버 때 밀려나는 아코디언 레이아웃)
var _grid_wrap: Control = null     # 카드 판을 감싸는 칸 (축소된 카드 판 크기로 CenterContainer 가 가운데 정렬)
var _cols := CARD_COLS             # 지금 카드 열 수 (v0.8.191: 3열 고정)
var _card_scale := 0.62            # v0.8.191: 3열 폭에서 계산한 카드 배율
var _card_w := 148.8
var _card_h := 208.3
var _slot_h := 234.3
var _rebuilding_cards := false
var _zoom := 1.0                   # 카드 판 축소 배율 (호버로 판이 넓어지면 영역 폭에 맞게 1 아래로)
var _layout_tween: Tween = null
var _scroll_tween: Tween = null
var _slot_target: Array = []       # 슬롯별 목표 위치 (카드 판 로컬) — 스크롤 계산에도 쓴다
var ghost: TextureRect = null
var board_wrap: Control = null     # v0.8.183: 보드 + 골대 그물을 감싸는 판
var zones_view: Control = null     # v0.8.183: 흰색 구역선(구역 그리드) 레이어
var lbl_cards: Label = null        # v0.8.185: 카드 영역 안내(열 수 표시)
var card_scroll: ScrollContainer = null
var _hover_node: Control = null    # v0.8.186: 호버로 커진 카드 = 슬롯에서 꺼낸 그 카드
var _hover_showing := false
var _hover_idx := -1
var _hover_pos := Vector2(-99999.0, -99999.0)   # v0.8.184: 마지막으로 호버를 계산한 커서 위치 (누를 때 '진짜 호버 카드 위인지' 판정)
var _slot_cards: Array = []        # idx -> Control(슬롯에 꽂힌 카드/뒷면) · 배치돼 비었으면 null
var _drag_real := false            # drag_card 가 슬롯/보드에서 꺼낸 진짜 카드인지 (true = free 하지 않는다)
var _drag_piece := false           # v0.8.189: 끌고 있는 것이 보드의 말(원본 노드)인지
var _dealing := false              # v0.8.189: 선수 생성 덱 연출 중
var _hover_piece := -2             # v0.8.189: 호버한 보드 말 (idx · -1 GK · -2 없음)
var _piece_tween: Tween = null
var _fly_tweens: Array = []
var _fx_idx := -1                 # v0.8.185: 방금 놓은 선수 — 다음 _rebuild_pieces 에서 임팩트 모션을 재생
var _fx_tweens: Array = []
var _fx_nodes: Array = []
var _shake_tween: Tween = null
var _cell_h := 55.0               # v0.8.184: 칸 높이 (가로 _cell × CELL_RATIO)
var drag_card: Control = null     # v0.8.184: 카드를 끌 때 커서를 따라오는 카드
var _hover_tween: Tween = null
var hover_rect: ColorRect = null   # 드래그 중 커서가 가리키는 칸 표시 (초록 = 놓을 수 있음 · 빨강 = 못 놓음)
var _cell := 44.0
var _tex_cache: Dictionary = {}
var _drag_kind := ""
var _drag_idx := -1
var _drag_press := Vector2.ZERO
var _drag_on := false

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	_build()
	if not get_viewport().size_changed.is_connected(_on_vp_resized):
		get_viewport().size_changed.connect(_on_vp_resized)

func _on_vp_resized() -> void:
	if visible:
		_layout_board()

# ── 정적 상태 ──
static func reset_results() -> void:
	RESULTS.clear()

static func is_done(t: int) -> bool:
	return RESULTS.has(t)

static func both_done() -> bool:
	return RESULTS.has(0) and RESULTS.has(1)

# ── 열기 ──
func open(t: int, ui_node: Node = null) -> void:
	team = t
	if ui_node != null:
		ui = ui_node
	generated = false
	atk_vals = []
	def_vals = []
	sprites = []
	placed.clear()
	sel_idx = -1
	_fx_idx = -1
	_tex_cache.clear()
	_hide_hover_all()
	_kill_fx()
	if RESULTS.has(t):
		_restore(t)
	_apply_style()
	_paint_cells()
	_place_cells()
	hint_lbl.text = "선수 카드를 생성하고 보드에 배치하세요." if not generated else "이전 세팅을 불러왔습니다 — 다시 생성하거나 이어서 배치하세요."
	_refresh_all()
	if card_scroll != null:
		card_scroll.scroll_vertical = 0      # v0.8.187: 팀을 바꾸면 카드 목록 맨 위부터
	visible = true
	_layout_board.call_deferred()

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

func _apply_style() -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("0d1324")
	sb.border_color = TEAM_COLORS[team] as Color
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(8)
	sb.content_margin_left = 12.0
	sb.content_margin_right = 12.0
	sb.content_margin_top = 8.0
	sb.content_margin_bottom = 8.0
	add_theme_stylebox_override("panel", sb)
	var nm: String = "A팀 (빨강)" if team == 0 else "B팀 (파랑)"
	if title_lbl != null:
		title_lbl.text = "%s — 선수 세팅" % nm

# ── 화면 구성 ──
func _build() -> void:
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 6)
	add_child(col)
	# 머리줄 — 제목 · 상태 · [선수 생성]
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 10)
	col.add_child(head)
	title_lbl = _label("", 18, GOLD_L)
	head.add_child(title_lbl)
	status_lbl = _label("", 13, DIM, HORIZONTAL_ALIGNMENT_LEFT, true)
	status_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	status_lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(status_lbl)
	btn_generate = _button("선수 생성", Vector2(150, 38), true, 16)
	btn_generate.pressed.connect(_generate)
	head.add_child(btn_generate)
	# 본문 — 왼쪽 보드 · 오른쪽 카드
	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 14)
	col.add_child(body)
	_build_left(body)
	_build_right(body)
	# 아래 힌트
	hint_lbl = _label("", 13, GOLD_L, HORIZONTAL_ALIGNMENT_LEFT, true)
	hint_lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	col.add_child(hint_lbl)
	# 드래그 고스트 (맨 위)
	ghost = TextureRect.new()
	ghost.visible = false
	ghost.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ghost.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ghost.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ghost.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	ghost.modulate = Color(1, 1, 1, 0.85)
	ghost.z_as_relative = false
	ghost.z_index = 100
	ghost.top_level = true      # PanelContainer 의 자동 배치에서 제외 (안 하면 패널 크기로 늘어나 거대 스프라이트가 된다)
	add_child(ghost)

func _build_left(body: HBoxContainer) -> void:
	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.size_flags_stretch_ratio = 5.5     # v0.8.191: 카드 3열이 커지도록 포메이션 5.5 : 카드 4.5
	left.add_theme_constant_override("separation", 4)
	body.add_child(left)
	left.add_child(_label("포메이션 보드 — 자기 진영 9×7 + 중앙선이 걸친 줄 (그 줄에는 선수를 둘 수 없음 · 실제 경기에서도 중앙선 줄은 비어 있음)", 12, DIM))
	board_frame = _panel_style(PANEL_BD, 2, 8)
	board_frame.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left.add_child(board_frame)
	var center := CenterContainer.new()
	board_frame.add_child(center)
	# v0.8.185: 골대 그물 띠 없음 — 보드 판이 곧 보드이고 가운데에 놓인다 (v0.8.193: 9×8칸 = 자기 진영 7줄 + 중앙선 줄)
	board_wrap = Control.new()
	board_wrap.name = "BoardWrap"
	board_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	board_wrap.custom_minimum_size = Vector2(COLS * _cell, ROWS * _cell_h)
	center.add_child(board_wrap)
	board_area = Control.new()
	board_area.name = "BoardArea"
	board_area.clip_contents = true
	board_area.mouse_filter = Control.MOUSE_FILTER_IGNORE
	board_area.custom_minimum_size = Vector2(COLS * _cell, ROWS * _cell_h)
	board_wrap.add_child(board_area)
	board_frame.resized.connect(_layout_board)
	for row: int in ROWS:
		for x: int in COLS:
			var rect := ColorRect.new()
			rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
			rect.color = Color(0.16, 0.45, 0.20) if (x + row) % 2 == 0 else Color(0.14, 0.42, 0.18)
			board_area.add_child(rect)
			cell_views.append(rect)
	# v0.8.183: 흰색 구역 그리드(페널티 에리어 · 골키퍼 박스 · 페널티 아크 · 중앙선 · 센터서클) — 칸 위·말 아래
	zones_view = Control.new()
	zones_view.name = "ZonesView"
	zones_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	zones_view.draw.connect(_draw_zones)
	board_area.add_child(zones_view)
	hover_rect = ColorRect.new()
	hover_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hover_rect.visible = false
	hover_rect.color = Color(1.0, 0.9, 0.35, 0.35)
	hover_rect.z_index = 5
	board_area.add_child(hover_rect)

func _build_right(body: HBoxContainer) -> void:
	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.size_flags_stretch_ratio = 4.5    # v0.8.191: 카드 영역 4.5 (3열 카드가 지금보다 커진다)
	right.add_theme_constant_override("separation", 4)
	body.add_child(right)
	# v0.8.185: 카드 영역이 좁아졌으니 안내 줄은 줄바꿈 — 라벨 최소 폭이 컬럼 폭(7:3)을 밀지 않게
	lbl_cards = _label("선수 카드 — 호버하면 크게 · 끌어서(또는 눌러 고른 뒤 칸을 눌러) 보드에 배치", 12, DIM, HORIZONTAL_ALIGNMENT_LEFT, true)
	right.add_child(lbl_cards)
	var sc := ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	right.add_child(sc)
	card_scroll = sc
	sc.resized.connect(_on_card_area_resized)
	var wrap := CenterContainer.new()
	wrap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(wrap)
	# v0.8.187: 카드 판은 수동 배치 — 호버로 카드가 커지면 그 행·열이 넓어지며 나머지 카드가 밀려난다 (아코디언)
	_grid_wrap = Control.new()
	_grid_wrap.name = "CardBoard"
	_grid_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wrap.add_child(_grid_wrap)
	grid = Control.new()
	grid.name = "CardSlots"
	grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_grid_wrap.add_child(grid)

func _label(text: String, fs: int, col: Color = TEXT, align: int = HORIZONTAL_ALIGNMENT_LEFT, wrap: bool = false) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", fs)
	l.add_theme_color_override("font_color", col)
	l.horizontal_alignment = align
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if wrap else TextServer.AUTOWRAP_OFF
	return l

func _button(text: String, sz: Vector2, gold: bool = false, fs: int = 16) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = sz
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", fs)
	var normal := StyleBoxFlat.new()
	normal.bg_color = GOLD if gold else BTN
	normal.border_color = Color("f8ee4e") if gold else GOLD
	normal.set_border_width_all(2)
	normal.set_corner_radius_all(6)
	normal.content_margin_left = 10.0
	normal.content_margin_right = 10.0
	normal.content_margin_top = 5.0
	normal.content_margin_bottom = 5.0
	var hover: StyleBoxFlat = normal.duplicate()
	hover.bg_color = Color("ffe066") if gold else BTN_HOVER
	var pressed: StyleBoxFlat = normal.duplicate()
	pressed.bg_color = Color("e0b02c") if gold else Color("151a2c")
	b.add_theme_stylebox_override("normal", normal)
	b.add_theme_stylebox_override("hover", hover)
	b.add_theme_stylebox_override("pressed", pressed)
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	b.add_theme_color_override("font_color", INK if gold else TEXT)
	b.add_theme_color_override("font_hover_color", INK if gold else TEXT)
	b.add_theme_color_override("font_pressed_color", INK if gold else TEXT)
	return b

func _panel_style(border: Color, bw: int = 2, pad: int = 8) -> PanelContainer:
	var p := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("101728")
	sb.border_color = border
	sb.set_border_width_all(bw)
	sb.set_corner_radius_all(6)
	sb.content_margin_left = float(pad)
	sb.content_margin_right = float(pad)
	sb.content_margin_top = float(pad)
	sb.content_margin_bottom = float(pad)
	p.add_theme_stylebox_override("panel", sb)
	return p

# ── 보드 배치·그리기 ──
func _layout_board() -> void:
	if board_frame == null or board_area == null:
		return
	var avail: Vector2 = board_frame.size - Vector2(20, 20)
	if avail.x < 60.0 or avail.y < 60.0:
		return
	# v0.8.183: 창 높이 예산 — 패널이 창 아래로 삐져나가면(보드 최소 높이가 원인) 화면 밖으로 잘려 보인다.
	#  창 아래 끝 - 패널 위 - (힌트줄 · 여백 · 아래 버튼줄) 만큼만 보드에 쓴다.
	var vp: Vector2 = get_viewport_rect().size
	var budget_h: float = vp.y - get_global_position().y - 124.0
	avail.y = minf(avail.y, maxf(budget_h - 20.0, 180.0))
	# v0.8.187: 보드 판이 포메이션 영역을 가로·세로 모두 꽉 채운다 — 칸 가로·세로를 각각 영역에 맞춘다
	#  (v0.8.184의 1:1.25 세로 긴 칸 비율은 여기서 버린다 — 영역이 7:3 로 가로로 넓어 칸이 가로로 길어진다)
	var cw: float = clampf(floor(avail.x / float(COLS)), 20.0, CELL_MAX)
	var ch: float = clampf(floor(avail.y / float(ROWS)), 20.0, CELL_MAX)
	var pitch: Vector2 = Vector2(COLS * cw, ROWS * ch)
	board_wrap.custom_minimum_size = pitch
	board_wrap.size = pitch
	board_area.custom_minimum_size = pitch
	board_area.size = pitch
	if _shake_tween == null or not _shake_tween.is_valid():
		board_area.position = Vector2.ZERO
	zones_view.size = pitch
	if cw != _cell or ch != _cell_h:
		_cell = cw
		_cell_h = ch
		_place_cells()
		_rebuild_pieces()
	zones_view.queue_redraw()

## 칸(가로 c, 세로 ch) 좌표 → 픽셀
func _cpx(col: float, row: float) -> Vector2:
	return Vector2(col * _cell, row * _cell_h)

## 페널티 박스/아크·중앙선/센터서클 — 메인 보드(_build_penalty_box)와 같은 모양을 절반 보드 좌표로 (v0.8.183 · v0.8.184 세로 긴 칸)
func _draw_zones() -> void:
	if zones_view == null:
		return
	var cw: float = _cell
	var ch: float = _cell_h
	var w: float = COLS * cw
	var h: float = ROWS * ch
	var lw: float = maxf(2.0, cw * 0.05)
	# 칸 구분 구역 그리드 (흰색 옅게)
	var gcol := Color(1, 1, 1, 0.14)
	for i: int in range(1, COLS):
		zones_view.draw_line(Vector2(i * cw, 0.0), Vector2(i * cw, h), gcol, 1.0)
	for j: int in range(1, ROWS):
		zones_view.draw_line(Vector2(0.0, j * ch), Vector2(w, j * ch), gcol, 1.0)
	var col := Color(1, 1, 1, 0.88)
	var own_top: bool = team == 1        # B팀 = 자기 골대가 위쪽
	# 페널티 에리어 — 2줄 깊이 × 5칸 폭 (x 2~6열), 자기 골라인에 붙는다
	var py: float = 0.0 if own_top else h - 2.0 * ch
	zones_view.draw_rect(Rect2(2.0 * cw, py, 5.0 * cw, 2.0 * ch), col, false, lw)
	# 골키퍼 박스 — 1줄 깊이 × 3칸 폭 (x 3~5열)
	var ky: float = 0.0 if own_top else h - ch
	zones_view.draw_rect(Rect2(3.0 * cw, ky, 3.0 * cw, ch), col, false, lw)
	# 페널티 아크 — 박스의 경기장 쪽 라인에서 경기장 안쪽으로 볼록 (가로 반지름 1.1칸)
	var ay: float = 2.0 * ch if own_top else h - 2.0 * ch
	var acx: float = 4.5 * cw
	if own_top:
		zones_view.draw_arc(Vector2(acx, ay), 1.1 * cw, 0.0, PI, 40, col, lw)
	else:
		zones_view.draw_arc(Vector2(acx, ay), 1.1 * cw, PI, TAU, 40, col, lw)
	# v0.8.190: 중앙선 + 센터서클(가로 반지름 1.5칸) + 중앙 점 — 중앙선이 걸친 줄의 한가운데
	var cy: float = _centerline_y()
	zones_view.draw_line(Vector2(0.0, cy), Vector2(w, cy), col, lw)
	var cc := Vector2(acx, cy)
	zones_view.draw_arc(cc, 1.5 * cw, 0.0, TAU, 64, col, lw)   # 보드 밖으로 넘는 부분은 board_area 가 잘라 준다
	zones_view.draw_circle(cc, maxf(3.0, cw * 0.08), Color(1, 1, 1, 0.95))
	# 막힌 줄 빗금 — 카드를 둘 수 없는 자리임을 알린다
	var hr: float = float(_center_row()) * ch
	var stripe := Color(1, 1, 1, 0.055)
	var step: float = maxf(16.0, ch * 0.5)
	var sx: float = -ch
	while sx < w:
		var x0: float = maxf(sx, 0.0)
		var x1: float = minf(sx + ch, w)
		var y0: float = hr + (x0 - sx)
		var y1: float = hr + (x1 - sx)
		if x1 > x0:
			zones_view.draw_line(Vector2(x0, y0), Vector2(x1, y1), stripe, 2.0)
		sx += step

## v0.8.190: 중앙선의 y — 중앙선이 걸친 줄의 한가운데 (홈 = 맨 위 줄 · 어웨이 = 맨 아래 줄)
func _centerline_y() -> float:
	return (float(_center_row()) + 0.5) * _cell_h

## 골대(그물) — 골라인 바깥 띠에 흰색 기둥 + 그물 눈 (v0.8.183)
func _place_cells() -> void:
	for i: int in cell_views.size():
		var rect: ColorRect = cell_views[i]
		var col: int = i % COLS
		var row: int = i / COLS
		rect.position = Vector2(col * _cell, row * _cell_h)
		rect.size = Vector2(_cell, _cell_h)

## 칸 색 — 골대(GK 자리) 칸만 금색으로 (팀 A = 아래쪽 · 팀 B = 위쪽)
func _paint_cells() -> void:
	var gk: Vector2i = _gk_cell()
	for i: int in cell_views.size():
		var rect: ColorRect = cell_views[i]
		var x: int = i % COLS
		var row: int = i / COLS
		if row == _center_row():        # v0.8.190: 중앙선이 걸친 줄 = 배치 불가 (어둡게)
			rect.color = Color(0.075, 0.18, 0.12) if (x + row) % 2 == 0 else Color(0.065, 0.16, 0.10)
		elif x == gk.x and _abs_y(row) == gk.y:
			rect.color = Color(0.95, 0.72, 0.24, 0.55)
		else:
			rect.color = Color(0.16, 0.45, 0.20) if (x + row) % 2 == 0 else Color(0.14, 0.42, 0.18)

func _rebuild_pieces() -> void:
	_kill_fx()
	_hover_piece = -2                 # v0.8.189: 말이 다시 만들어지면 호버 상태도 초기화
	if _piece_tween != null and _piece_tween.is_valid():
		_piece_tween.kill()
	_piece_tween = null
	for v: Variant in piece_views.values():
		(v as Node).queue_free()
	piece_views.clear()
	_add_piece_view(-1, _gk_cell(), "gk")
	for key: Variant in placed.keys():
		var idx: int = int(key)
		var variant: String = str(sprites[idx]) if idx < sprites.size() else ""
		_add_piece_view(idx, placed[idx], variant)
	var fx: int = _fx_idx
	_fx_idx = -1
	if fx >= 0 and piece_views.has(fx):
		_play_drop_fx(fx)

## v0.8.185: 보드에 놓는 말 = 픽셀 스프라이트 대신 미니 선수 카드(메인 카드 축소 — 칸 높이에 꼭 맞춘다)
func _add_piece_view(idx: int, c: Vector2i, variant: String) -> void:
	var r := _cell_rect(c)
	var node: Control = null
	var sc: float = (_cell_h - 2.0) / 336.0
	var p: Player = _gk_player() if idx < 0 else _outfield_player(idx)
	if p != null and ui != null and ui.has_method("make_player_card") and sc > 0.05:
		var card: Control = ui.make_player_card(p, sc)
		card.name = "MiniCard"
		card.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.pivot_offset = Vector2(120.0, 168.0)      # 카드 한가운데 — 낙하·찌그러짐·반동이 제자리에서 일어난다
		# 피벗 기준 scale 이라 화면 사각형의 한가운데 = position + pivot_offset 이 된다
		card.position = ((r.position - board_area.global_position) + r.size * 0.5 - Vector2(120.0, 168.0)).round()
		card.set_meta("mini_card", true)
		card.set_meta("rest_scale", card.scale)   # v0.8.189: 호버 확대 후 되돌릴 배율
		node = card
	else:
		var tr := TextureRect.new()
		tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		tr.texture = _sprite_tex(variant)
		tr.position = r.position - board_area.global_position
		tr.size = r.size
		node = tr
	if idx >= 0 and idx == sel_idx:
		node.modulate = Color(1.0, 1.0, 0.55)
	board_area.add_child(node)
	piece_views[idx] = node

## 컨트롤의 실제 차지 사각형(피벗·scale 반영) — 보드 영역 기준. 테스트에서 말/카드 위치를 잴 때 쓴다
static func ctrl_rect(c: Control) -> Rect2:
	if c == null or not is_instance_valid(c):
		return Rect2()
	var s: Vector2 = c.scale
	var pv: Vector2 = c.pivot_offset
	return Rect2(c.position + Vector2(pv.x * (1.0 - s.x), pv.y * (1.0 - s.y)), c.size * s)

func _outfield_player(idx: int) -> Player:
	var outs: Array = _outfield()
	if idx < 0 or idx >= outs.size():
		return null
	return outs[idx]

func _gk_player() -> Player:
	if ui == null:
		return null
	for p: Player in ui.tm.players:
		if int(p.team) == team and p.is_goalkeeper():
			return p
	return null

## v0.8.185: 카드를 내려놓을 때의 임팩트 — 위에서 꽂히며 찌그러졌다가 반동으로 돌아온다 (+ 칸 플래시 · 먼지 · 보드 흔들림)
func _play_drop_fx(idx: int) -> void:
	var v: Control = piece_views.get(idx)
	if v == null or not is_instance_valid(v) or v.get_parent() != board_area:
		return
	if not is_visible_in_tree():
		return
	var base_pos: Vector2 = v.position
	var base_scale: Vector2 = v.scale
	var tw := create_tween()
	_fx_tweens.append(tw)
	v.position = base_pos + Vector2(0.0, -_cell_h * 0.95)
	v.scale = base_scale * 1.30
	v.rotation = deg_to_rad(-9.0)
	v.modulate = Color(v.modulate.r, v.modulate.g, v.modulate.b, 0.0)
	# 1) 위에서 내려 꽂힘 (0.09s) — 떨어지며 찌그러진다
	tw.tween_property(v, "position", base_pos, 0.09).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(v, "rotation", 0.0, 0.09).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(v, "scale", base_scale * 0.80, 0.09).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(v, "modulate:a", 1.0, 0.05)
	# 2) 반동 (0.08s) — 살짝 튀어오르며 되살아난다
	tw.tween_property(v, "scale", base_scale * 1.12, 0.08).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	# 3) 자리 잡기 (0.07s)
	tw.tween_property(v, "scale", base_scale, 0.07).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_flash_cell(idx)
	_puff_dust(idx)
	_shake_board()

func _cell_of_piece(idx: int) -> Vector2i:
	if idx < 0:
		return _gk_cell()
	if placed.has(idx):
		return placed[idx]
	return Vector2i(-1, -1)

## 놓인 칸에 흰 플래시 — 말 아래(구역선 바로 위)에 그려서 카드를 가리지 않는다
func _flash_cell(idx: int) -> void:
	var c: Vector2i = _cell_of_piece(idx)
	if c.x < 0:
		return
	var r := _cell_rect(c)
	var box := Rect2(r.position - board_area.global_position, r.size).grow(3.0)
	var flash := ColorRect.new()
	flash.name = "DropFlash"
	flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	flash.color = Color(1, 1, 1, 0.85)
	flash.position = box.position
	flash.size = box.size
	flash.pivot_offset = box.size * 0.5
	board_area.add_child(flash)
	board_area.move_child(flash, mini(zones_view.get_index() + 1, board_area.get_child_count() - 1))
	_fx_nodes.append(flash)
	var tw := create_tween()
	_fx_tweens.append(tw)
	tw.tween_property(flash, "modulate:a", 0.0, 0.24).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(flash, "scale", Vector2(1.25, 1.25), 0.24).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_callback(flash.queue_free)

## 착지 먼지 — fx_dust 포핏
func _puff_dust(idx: int) -> void:
	var c: Vector2i = _cell_of_piece(idx)
	if c.x < 0:
		return
	var tex: Texture2D = _tex_cache.get("fx_dust") as Texture2D
	if tex == null:
		tex = load("res://assets/soccer_sprites/fx_dust.png") as Texture2D
		if tex != null:
			_tex_cache["fx_dust"] = tex
	if tex == null:
		return
	var r := _cell_rect(c)
	var box := Rect2(r.position - board_area.global_position, r.size)
	var tr := TextureRect.new()
	tr.name = "DropDust"
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	tr.texture = tex
	tr.size = Vector2(_cell * 1.5, _cell * 1.05)
	tr.pivot_offset = tr.size * 0.5
	tr.position = Vector2(box.get_center().x - tr.size.x * 0.5, box.end.y - tr.size.y * 0.75)
	tr.modulate = Color(1, 1, 1, 0.9)
	tr.scale = Vector2(0.45, 0.45)
	board_area.add_child(tr)
	board_area.move_child(tr, mini(zones_view.get_index() + 1, board_area.get_child_count() - 1))
	_fx_nodes.append(tr)
	var tw := create_tween()
	_fx_tweens.append(tw)
	tw.tween_property(tr, "scale", Vector2(1.15, 1.15), 0.28).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(tr, "modulate:a", 0.0, 0.28).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(tr.queue_free)

## 보드가 툭 내려앉는 흔들림
func _shake_board() -> void:
	if board_area == null:
		return
	if _shake_tween != null and _shake_tween.is_valid():
		_shake_tween.kill()
	board_area.position = Vector2.ZERO
	var tw := create_tween()
	_shake_tween = tw
	tw.tween_property(board_area, "position", Vector2(3.0, -3.0), 0.04)
	tw.tween_property(board_area, "position", Vector2(-2.5, 2.0), 0.04)
	tw.tween_property(board_area, "position", Vector2(1.5, -1.0), 0.04)
	tw.tween_property(board_area, "position", Vector2.ZERO, 0.05)

func _kill_fx() -> void:
	for t: Variant in _fx_tweens:
		if t != null and is_instance_valid(t) and (t as Tween).is_valid():
			(t as Tween).kill()
	_fx_tweens.clear()
	for n: Variant in _fx_nodes:
		if n != null and is_instance_valid(n):
			(n as Node).queue_free()
	_fx_nodes.clear()
	if _shake_tween != null and _shake_tween.is_valid():
		_shake_tween.kill()
	_shake_tween = null
	if board_area != null:
		board_area.position = Vector2.ZERO

func _cell_rect(c: Vector2i) -> Rect2:
	var row: int = _disp_row(c.y)
	return Rect2(board_area.global_position + Vector2(c.x * _cell, row * _cell_h), Vector2(_cell, _cell_h))

func _cell_at(pos: Vector2) -> Vector2i:
	if board_area == null:
		return Vector2i(-1, -1)
	var lp: Vector2 = pos - board_area.global_position
	if lp.x < 0.0 or lp.y < 0.0 or lp.x >= COLS * _cell or lp.y >= ROWS * _cell_h:
		return Vector2i(-1, -1)
	var row: int = int(lp.y / _cell_h)
	var col: int = int(lp.x / _cell)
	if row < 0 or row >= ROWS or col < 0 or col >= COLS:
		return Vector2i(-1, -1)
	return Vector2i(col, _abs_y(row))

## v0.8.190: 중앙선이 걸친 줄 — 홈(team 0)은 맨 위 줄, 어웨이(team 1)는 맨 아래 줄 (서로 반대)
func _center_row() -> int:
	return 0 if team == 0 else ROWS - 1

## v0.8.193: 자기 진영 7줄 + 중앙선 줄.
##  A(홈) — 0행 = 중앙선 줄(막힘) · 1~7행 = 절대 y 8~14 (y7 은 중앙선 줄이라 뺀다)
##  B(어웨이) — 0~6행 = 절대 y 0~6 · 7행 = 중앙선 줄(막힘)
func _disp_row(abs_y: int) -> int:
	if abs_y == BLOCKED_Y:
		return _center_row()
	return abs_y - 7 if team == 0 else abs_y

func _abs_y(row: int) -> int:
	if row == _center_row():
		return BLOCKED_Y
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

## v0.8.189: 포지션(DF/MF/FW) 표기 제거 — 선수는 등번호+이름으로만 부른다
func _role_name_by_idx(idx: int) -> String:
	var outs: Array = _outfield()
	if idx < 0 or idx >= outs.size():
		return "?"
	var p: Player = outs[idx]
	if p.pname != "":
		return "%d번 %s" % [p.number, p.pname]
	return "선수 %d" % (idx + 1)

# ── 카드·상태 표시 ──
func _refresh_all(anim_cards: bool = false) -> void:
	_rebuild_cards(anim_cards)
	_rebuild_pieces()
	_update_status()

## 선수 카드 자리 — v0.8.193: 생성 전에는 빈 자리(뒷면 카드 없음) · 생성 후 = 메인 화면 선수 카드를 축소한 카드.
##  보드에 놓인 선수의 자리는 남기지 않는다(자리를 숨기고 남은 카드가 당겨져 빈칸 없이 정렬).
func _rebuild_cards(anim: bool = false) -> void:
	_rebuilding_cards = true
	_clear_hover()
	var old_pos: Dictionary = {}
	for i: int in cards.size():
		if is_instance_valid(cards[i]):
			old_pos[i] = (cards[i] as Control).position
	for c: Node in grid.get_children():
		grid.remove_child(c)
		c.queue_free()
	cards.clear()
	_slot_cards.clear()
	var outs: Array = _outfield()
	_slot_target.clear()
	for i: int in outs.size():
		var slot := Control.new()
		slot.size = Vector2(_card_w, _slot_h)     # v0.8.187: 수동 배치 — 크기를 직접 준다
		slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var card_node: Control = null
		if _dealing:
			pass        # v0.8.189: 생성 연출 중 — 카드는 덱에서 한 장씩 날아온다
		elif placed.has(i):
			slot.visible = false        # v0.8.193: 배치한 선수의 자리는 없앤다 (빈칸을 남기지 않고 당겨 정렬)
		elif generated and i < sprites.size() and ui != null and ui.has_method("make_player_card"):
			var card: Control = ui.make_player_card(outs[i], _card_scale)
			card.position = Vector2(0, CARD_TOP)
			card.set_meta("slot_idx", i)
			card.set_meta("rest_scale", Vector2(_card_scale, _card_scale))
			card.set_meta("rest_pos", Vector2(0, CARD_TOP))
			slot.add_child(card)
			card_node = card
		# (v0.8.193: 생성 전 뒷면 카드·'?' 삭제 · 카드 위 이름 라벨 삭제)
		# 상태 테두리 (선택 = 금색)
		if i == sel_idx:
			var fr := Panel.new()
			fr.mouse_filter = Control.MOUSE_FILTER_IGNORE
			var sb := StyleBoxFlat.new()
			sb.bg_color = Color(0, 0, 0, 0)
			sb.border_color = GOLD
			sb.set_border_width_all(3)
			sb.set_corner_radius_all(12)
			fr.add_theme_stylebox_override("panel", sb)
			fr.position = Vector2(-4, CARD_TOP - 4.0)
			fr.size = Vector2(_card_w + 8.0, _card_h + 8.0)
			slot.add_child(fr)
		grid.add_child(slot)
		cards.append(slot)
		_slot_cards.append(card_node)
	_rebuilding_cards = false
	if anim:
		for i: int in cards.size():
			if old_pos.has(i) and is_instance_valid(cards[i]) and (cards[i] as Control).visible:
				(cards[i] as Control).position = old_pos[i] as Vector2
	_apply_card_columns(anim)

## v0.8.186: 카드를 슬롯으로 되돌린다 (호버 해제 · 드래그 실패 · 놓기 취소)
func _dock_card(idx: int, node: Control) -> void:
	if node == null or not is_instance_valid(node):
		return
	if idx < 0 or idx >= cards.size() or not is_instance_valid(cards[idx]):
		node.queue_free()
		return
	node.top_level = false
	node.z_as_relative = true
	node.z_index = 0
	node.rotation = 0.0
	node.modulate = Color(1, 1, 1, 1)
	node.scale = node.get_meta("rest_scale", Vector2(1, 1)) as Vector2
	if node.get_parent() != null:
		node.get_parent().remove_child(node)
	var slot: Control = cards[idx]
	slot.add_child(node)
	slot.move_child(node, 0)
	node.position = node.get_meta("rest_pos", Vector2(0, 24)) as Vector2
	if idx < _slot_cards.size():
		_slot_cards[idx] = node

## v0.8.186: 슬롯에서 카드를 꺼내 패널 위로 (드래그·비행의 출발점)
func _take_card(idx: int) -> Control:
	if idx < 0 or idx >= _slot_cards.size():
		return null
	var node: Control = _slot_cards[idx]
	if node == null or not is_instance_valid(node):
		return null
	if _hover_node == node:
		_clear_hover()
	var keep_center: Vector2 = node.global_position + node.size * node.scale * 0.5
	if node.get_parent() != null:
		node.get_parent().remove_child(node)
	add_child(node)
	_slot_cards[idx] = null
	node.top_level = true
	node.z_as_relative = false
	node.z_index = 320
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	node.pivot_offset = node.size * 0.5    # v0.8.187: 이제 여기서부터는 피벗(중심) 기준 — 중심을 유지한 채 옮긴다
	node.rotation = 0.0
	node.global_position = keep_center - node.pivot_offset
	return node

## v0.8.186: 놓은 카드가 보드 칸으로 날아가 미니 카드 자리에 꽂힌다
func _fly_card_to_cell(node: Control, c: Vector2i) -> void:
	if node == null or not is_instance_valid(node) or c.x < 0:
		return
	var r: Rect2 = _cell_rect(c)
	var target_center: Vector2 = r.get_center()
	var mini: float = (_cell_h - 2.0) / 336.0
	node.top_level = true
	node.z_as_relative = false
	node.z_index = 340
	if node.pivot_offset == Vector2.ZERO:
		var kc: Vector2 = node.global_position + node.size * node.scale * 0.5
		node.pivot_offset = node.size * 0.5
		node.global_position = kc - node.pivot_offset
	var tw := create_tween()
	_fly_tweens.append(tw)
	tw.tween_property(node, "global_position", target_center - node.pivot_offset, 0.12).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(node, "scale", Vector2(mini, mini), 0.12).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(node, "modulate:a", 0.0, 0.12).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(node.queue_free)

func _on_card_area_resized() -> void:
	_apply_card_columns()

func _apply_card_columns(anim: bool = false) -> void:
	if grid == null or card_scroll == null:
		return
	var vw: float = card_scroll.size.x - 8.0     # 세로 스크롤바 자리
	if vw <= 0.0:
		return
	# v0.8.191: 그리드는 3열 고정 — 카드 폭 = (영역 폭 − 간격 2개) ÷ 3, 높이는 카드 비율(240:336) 그대로
	_cols = CARD_COLS
	var cs: float = clampf((vw - float(GAP) * float(CARD_COLS - 1)) / float(CARD_COLS) / CARD_W_BASE, 0.35, 1.0)
	_card_scale = cs
	_card_w = CARD_W_BASE * cs
	_card_h = CARD_H_BASE * cs
	_slot_h = _card_h + LABEL_H
	if lbl_cards != null:
		lbl_cards.text = "선수 카드 (3열) — 호버하면 2×2 크기 · 끌어서(또는 눌러 고른 뒤 칸을 눌러) 보드에 배치"
	if not _rebuilding_cards and not cards.is_empty() and is_instance_valid(cards[0]) and absf((cards[0] as Control).size.x - _card_w) > 0.05:
		_rebuild_cards()       # 카드 크기가 바뀌면(창 크기 변경) 슬롯·카드를 새 크기로 다시 그린다
		return
	_layout_cards(anim)

## v0.8.191: 호버한 카드가 차지하는 2×2 블록 — 자기 칸을 포함해 오른쪽·아래로 뻗는다.
##  끝 열(2열)에 걸치면 왼쪽으로, 맨 아래 줄에 걸치면 위로 밀어 블록이 판 밖으로 나가지 않게 한다.
func _hover_block(h: int, rows: int) -> Rect2i:
	var c: int = h % CARD_COLS
	var r: int = h / CARD_COLS
	var bc: int = clampi(c, 0, CARD_COLS - 2)
	var br: int = clampi(r, 0, maxi(rows - 2, 0))
	return Rect2i(bc, br, 2, 2)

func _hover_block_size() -> Vector2:
	return Vector2(2.0 * _card_w + float(GAP), 2.0 * _slot_h + float(GAP))

## 호버한 카드를 2×2 블록에 꽉 채우는 배율 (카드 비율 유지)
func _hover_scale() -> float:
	var bs: Vector2 = _hover_block_size()
	return minf(bs.x / CARD_W_BASE, (bs.y - CARD_TOP) / CARD_H_BASE)

## v0.8.193: 카드 판 레이아웃 — 3열 격자. 보드에 놓인 선수의 자리는 빼고, 남은 카드만 차례대로 채운다(빈칸 없음 — 당겨 정렬).
##  호버 중이면 호버한 카드가 2×2 블록을 차지하고, 나머지 카드는 블록 자리를 비워 둔 채 남은 칸을 차례대로 채운다.
func _layout_cards(anim: bool) -> void:
	if grid == null or _grid_wrap == null or cards.is_empty():
		return
	var n: int = cards.size()
	var cols: int = CARD_COLS
	var order: Array = []
	for i: int in n:
		if not placed.has(i):
			order.append(i)
	var count: int = order.size()
	var h: int = -1
	if _hover_showing and _hover_idx >= 0 and _hover_idx < n and _hover_idx < _slot_cards.size() and _slot_cards[_hover_idx] != null and not placed.has(_hover_idx):
		h = _hover_idx
	var hpos: int = order.find(h) if h >= 0 else -1
	if hpos < 0:
		h = -1
	if count == 0:
		# 모두 배치됨 — 카드 판을 비운다
		_slot_target.clear()
		_zoom = 1.0
		grid.size = Vector2.ZERO
		grid.scale = Vector2.ONE
		_grid_wrap.custom_minimum_size = Vector2.ZERO
		return
	var rows: int = int(ceil(float(count) / float(cols)))
	var block := Rect2i(-9, -9, 0, 0)
	if h >= 0:
		rows = int(ceil(float(count + 4) / float(cols)))     # 블록이 차지하는 4칸만큼 판이 길어진다 (블록 + 카드 count장이 다 들어가게)
		block = _hover_block(hpos, rows)
	var cells: Array = []
	for r: int in rows:
		for c: int in cols:
			if h < 0 or not block.has_point(Vector2i(c, r)):
				cells.append(Vector2i(c, r))
	var pitch := Vector2(_card_w + float(GAP), _slot_h + float(GAP))
	_slot_target.clear()
	for i: int in n:
		_slot_target.append(Vector2.ZERO)
	var k := 0
	for idx: int in order:
		if idx == h:
			_slot_target[idx] = Vector2(float(block.position.x) * pitch.x, float(block.position.y) * pitch.y)
		else:
			var cell: Vector2i = cells[k]
			k += 1
			_slot_target[idx] = Vector2(float(cell.x) * pitch.x, float(cell.y) * pitch.y)
	var total_w: float = float(cols) * _card_w + float(cols - 1) * float(GAP)
	var total_h: float = float(rows) * _slot_h + float(rows - 1) * float(GAP)
	var vw: float = card_scroll.size.x - 8.0 if card_scroll != null else total_w
	var f: float = 1.0
	if vw > 40.0 and total_w > vw:
		f = clampf(vw / total_w, 0.5, 1.0)
	_zoom = f
	if _layout_tween != null and _layout_tween.is_valid():
		_layout_tween.kill()
	_layout_tween = null
	grid.pivot_offset = Vector2.ZERO
	grid.size = Vector2(total_w, total_h)      # v0.8.191: 애니메이션 중에도 판 크기를 바로 맞춘다 (호버로 한 줄 길어질 때)
	if not anim:
		grid.scale = Vector2(f, f)
		_grid_wrap.custom_minimum_size = Vector2(ceil(total_w * f), ceil(total_h * f))
		for i: int in order:
			(cards[i] as Control).position = _slot_target[i]
		return
	_layout_tween = create_tween().set_parallel(true)
	_layout_tween.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	_layout_tween.tween_property(grid, "scale", Vector2(f, f), 0.18)
	_layout_tween.tween_property(_grid_wrap, "custom_minimum_size", Vector2(ceil(total_w * f), ceil(total_h * f)), 0.18)
	for i: int in order:
		var slot: Control = cards[i]
		if slot.position.distance_to(_slot_target[i]) > 0.01:
			_layout_tween.tween_property(slot, "position", _slot_target[i], 0.18)

## v0.8.187: 호버로 판이 커지면 그 카드가 스크롤 영역 안에 오도록 세로 스크롤을 맞춘다
##  이미 다 보이면 스크롤하지 않고, 잘릴 때만 필요한 만큼만 움직인다 (카드가 커서 밑에서 도망가지 않게)
func _scroll_to_slot(idx: int) -> void:
	if card_scroll == null or idx < 0 or idx >= _slot_target.size():
		return
	var top: float = (_slot_target[idx] as Vector2).y * _zoom
	var bottom: float = top + (2.0 * _slot_h + float(GAP)) * _zoom
	var vh: float = card_scroll.size.y
	var cur: float = float(card_scroll.scroll_vertical)
	var maxs: float = maxf(_grid_wrap.custom_minimum_size.y - vh, 0.0)
	if top >= cur - 0.5 and bottom <= cur + vh + 0.5:
		return
	var target: float = cur
	if bottom - top <= vh:
		target = top - 6.0 if top < cur else bottom - vh + 6.0
	else:
		target = (top + bottom) * 0.5 - vh * 0.5
	target = clampf(target, 0.0, maxs)
	if absf(target - cur) < 1.0:
		return
	if _scroll_tween != null and _scroll_tween.is_valid():
		_scroll_tween.kill()
	_scroll_tween = create_tween()
	_scroll_tween.tween_property(card_scroll, "scroll_vertical", int(round(target)), 0.18).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

func _update_status() -> void:
	if status_lbl == null:
		return
	if not generated:
		status_lbl.text = "[선수 생성]을 누르면 각 선수의 이미지와 랜덤 능력치(ATK · DEF)가 정해집니다."
	else:
		status_lbl.text = "선수 생성 완료 — 보드에 %d / 10명 배치" % placed.size()
	btn_generate.text = "다시 생성" if generated else "선수 생성"

## ── 선수 생성 ──
func _generate() -> void:
	generated = true
	RESULTS.erase(team)      # 다시 생성하면 이 팀은 '완료'가 풀린다 — 다시 10명을 배치하고 다음을 눌러야 확정
	placed.clear()
	sel_idx = -1
	if card_scroll != null:
		card_scroll.scroll_vertical = 0      # v0.8.187: 다시 생성하면 카드 목록 맨 위부터
	atk_vals = _roll_perm(true)
	def_vals = _roll_perm(false)
	# 선수 이미지 — p1~p10 을 무작위로 섞어 배정 (등번호 순서와 무관하게 매 경기 달라진다)
	var pool: Array = []
	for n: int in range(1, 11):
		pool.append("p%d" % n)
	pool.shuffle()
	sprites = pool
	_apply_stats_live()      # 생성 즉시 선수 데이터에 반영 — 미니 카드가 생성된 ATK/DEF·이미지를 그대로 보여준다
	if _deal_anim_on():
		_start_deal()        # v0.8.189: 덱에서 한 장씩 뒤집어 생성하는 연출
		return
	hint_lbl.text = "선수 카드가 생성되었습니다 — 카드를 끌어다 자기 진영 빈 칸에 놓으세요 (눌러서 고른 뒤 칸 클릭도 가능)."
	_refresh_all()

## v0.8.189: 생성 덱 연출을 켤지 — 실제 창에서는 켬, headless(테스트)에서는 끔 (FORCE_DEAL_ANIM 으로 강제)
static func _deal_anim_on() -> bool:
	return FORCE_DEAL_ANIM or (DEAL_ANIM and DisplayServer.get_name() != "headless")

func _start_deal() -> void:
	_dealing = true
	_refresh_all()
	hint_lbl.text = "덱에서 선수 카드를 한 장씩 뒤집어 생성합니다…"
	_run_deal.call_deferred()

func _run_deal() -> void:
	# v0.8.191: 덱은 포메이션 보드 판 정중앙에 놓이고 거기서 카드를 한 장씩 뽑는다
	var deck_pos: Vector2 = Vector2(get_global_position().x + size.x * 0.5, get_global_position().y + size.y * 0.5)
	if board_area != null and is_instance_valid(board_area):
		deck_pos = board_area.get_global_rect().get_center()
	elif btn_generate != null and is_instance_valid(btn_generate):
		deck_pos = btn_generate.get_global_rect().get_center() + Vector2(0, -70.0)
	# 덱 더미 — 뒤집을 카드가 나오는 곳
	var stack: Array = []
	if ui != null and ui.has_method("make_card_back"):
		for k: int in 3:
			var sb: Control = ui.make_card_back(team, Vector2(_card_w, _card_h))
			sb.top_level = true
			sb.z_as_relative = false
			sb.z_index = 330
			sb.mouse_filter = Control.MOUSE_FILTER_IGNORE
			add_child(sb)
			sb.scale = Vector2(0.7, 0.7)
			sb.pivot_offset = sb.size * 0.5
			sb.global_position = deck_pos + Vector2(k * 3.0, -k * 3.0) - sb.pivot_offset * 0.7
			stack.append(sb)
	await get_tree().create_timer(0.14).timeout
	for i: int in 10:
		if not is_inside_tree() or not visible or not _dealing or i >= cards.size():
			break
		await _deal_one(i, deck_pos)
		await get_tree().create_timer(0.05).timeout
	for sb2: Variant in stack:
		if is_instance_valid(sb2):
			(sb2 as Node).queue_free()
	if not is_inside_tree():
		return
	_dealing = false
	_refresh_all()
	hint_lbl.text = "선수 카드가 생성되었습니다 — 카드를 끌어다 자기 진영 빈 칸에 놓으세요 (눌러서 고른 뒤 칸 클릭도 가능)."

## 카드 한 장 — 덱에서 슬롯으로(뒷면) → 뒤집기 → 앞면 선수 카드가 펼쳐져 슬롯에 들어간다
func _deal_one(i: int, deck_pos: Vector2) -> void:
	var outs: Array = _outfield()
	if i >= outs.size() or i >= cards.size() or ui == null:
		return
	var slot_c: Vector2 = (cards[i] as Control).get_global_rect().get_center() + Vector2(0, 4.0)
	var back: Control = ui.make_card_back(team, Vector2(_card_w, _card_h))
	back.top_level = true
	back.z_as_relative = false
	back.z_index = 340
	back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	back.pivot_offset = back.size * 0.5
	add_child(back)
	back.global_position = deck_pos - back.pivot_offset
	back.rotation = -0.12
	var mv := create_tween().set_parallel(true)
	mv.tween_property(back, "global_position", slot_c - back.pivot_offset, 0.2).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	mv.tween_property(back, "rotation", 0.0, 0.2).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	await mv.finished
	if not is_instance_valid(back):
		return
	var flip := create_tween()
	flip.tween_property(back, "scale:x", 0.04, 0.08).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	await flip.finished
	back.queue_free()
	var front: Control = ui.make_player_card(outs[i], _card_scale)
	front.top_level = true
	front.z_as_relative = false
	front.z_index = 340
	front.mouse_filter = Control.MOUSE_FILTER_IGNORE
	front.pivot_offset = front.size * 0.5
	front.scale = Vector2(0.04 * _card_scale, _card_scale)
	add_child(front)
	front.global_position = slot_c - front.pivot_offset
	var open_tw := create_tween()
	open_tw.tween_property(front, "scale:x", _card_scale, 0.1).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	await open_tw.finished
	front.top_level = false
	front.z_as_relative = true
	front.z_index = 0
	front.pivot_offset = Vector2.ZERO
	front.scale = Vector2(_card_scale, _card_scale)
	front.set_meta("slot_idx", i)
	front.set_meta("rest_scale", Vector2(_card_scale, _card_scale))
	front.set_meta("rest_pos", Vector2(0, CARD_TOP))
	_dock_card(i, front)

## 생성된 능력치·이미지를 선수에게 반영 (GK 5/5 고정)
func _apply_stats_live() -> void:
	if ui == null:
		return
	var outs: Array = _outfield()
	for i: int in outs.size():
		if i < atk_vals.size():
			var p: Player = outs[i]
			p.atk = int(atk_vals[i])
			p.def_ = int(def_vals[i])
			p.sprite_variant = str(sprites[i])
	for p2: Player in ui.tm.players:
		if int(p2.team) == team and p2.is_goalkeeper():
			p2.atk = 5
			p2.def_ = 5

## 야수 10명 능력치 — d10 열 번, 중복이면 ATK는 위로 · DEF는 아래로 보정 (규칙집 §4)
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
	if c.y == BLOCKED_Y:
		return "중앙선이 걸친 줄에는 카드를 둘 수 없습니다 — 자기 진영 쪽 빈 칸에 놓으세요."
	if c.x < 0 or c.y < 0:
		return "보드 밖입니다 — 자기 진영의 빈 칸에 놓으세요."
	# v0.8.193: 실제 경기 보드에서 중앙선은 절대 y 7 줄 한가운데 — y 7 에는 아무도 서지 않는다
	if c.y == 7:
		return "중앙선이 걸친 줄(y 7)에는 선수를 둘 수 없습니다 — 자기 진영 빈 칸에 놓으세요."
	if team == 0 and c.y < 8:
		return "A팀은 아래쪽 자기 진영(중앙선 줄 위)에만 배치할 수 있습니다."
	if team == 1 and c.y > 6:
		return "B팀은 위쪽 자기 진영(중앙선 줄 아래)에만 배치할 수 있습니다."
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
	_fx_idx = idx        # v0.8.185: _refresh_all → _rebuild_pieces 에서 임팩트 모션 재생
	hint_lbl.text = "%s → (%d, %d) 배치 — 남은 선수 %d명." % [_role_name_by_idx(idx), c.x, c.y, 10 - placed.size()]
	return true

## 확정 — 선수 데이터에 반영하고 팀 결과를 저장한다.
func _commit() -> void:
	if ui == null:
		return
	_apply_stats_live()
	var outs: Array = _outfield()
	for i: int in outs.size():
		var p: Player = outs[i]
		if placed.has(i):
			p.pos = placed[i]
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
## v0.8.187: 호버 상태만 되돌린다 (레이아웃은 부르는 쪽이 한다) — 커진 카드는 제 크기로, 라벨은 제자리로
func _clear_hover() -> void:
	if _hover_tween != null and _hover_tween.is_valid():
		_hover_tween.kill()
	_hover_tween = null
	var idx: int = _hover_idx
	var node: Control = _hover_node
	if node != null and is_instance_valid(node):
		node.scale = node.get_meta("rest_scale", Vector2(1, 1)) as Vector2
		node.position = node.get_meta("rest_pos", Vector2(0, CARD_TOP)) as Vector2
	if idx >= 0 and idx < cards.size() and is_instance_valid(cards[idx]):
		var slot: Control = cards[idx]
		slot.z_index = 0
	_hover_node = null
	_hover_showing = false
	_hover_idx = -1
	_hover_pos = Vector2(-99999.0, -99999.0)
	_set_piece_hover(-2)      # v0.8.189: 카드 호버로 넘어가면 보드 말 호버는 푼다

## v0.8.187: 호버를 모두 풀고 카드 판을 원래 격자로 되돌린다 (밀려났던 카드가 제자리로 슬라이드)
func _hide_hover_all() -> void:
	var was: bool = _hover_showing
	_clear_hover()
	if was and is_inside_tree():
		_layout_cards(true)

## v0.8.189: 보드 위 말(미니 카드)에 마우스를 올리면 그 말이 커진다 (가운데 고정 · 다른 말 위로)
func _set_piece_hover(idx: int) -> void:
	if idx == _hover_piece:
		return
	var prev: int = _hover_piece
	_hover_piece = idx
	if _piece_tween != null and _piece_tween.is_valid():
		_piece_tween.kill()
	_piece_tween = null
	if prev != -2 and piece_views.has(prev) and is_instance_valid(piece_views[prev]):
		var pn: Control = piece_views[prev]
		pn.z_index = 0
		var rest: Vector2 = pn.get_meta("rest_scale", pn.scale) as Vector2
		if pn.get_parent() == board_area and is_inside_tree():
			_piece_tween = create_tween()
			_piece_tween.tween_property(pn, "scale", rest, 0.12).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		else:
			pn.scale = rest
	if idx != -2 and piece_views.has(idx) and is_instance_valid(piece_views[idx]):
		var pn2: Control = piece_views[idx]
		pn2.z_index = 30
		var rest2: Vector2 = pn2.get_meta("rest_scale", pn2.scale) as Vector2
		if pn2.get_parent() == board_area and is_inside_tree():
			_piece_tween = create_tween()
			_piece_tween.tween_property(pn2, "scale", rest2 * PIECE_HOVER_GROW, 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		else:
			pn2.scale = rest2 * PIECE_HOVER_GROW

func _update_piece_hover(pos: Vector2, card_idx: int) -> void:
	var want: int = -2
	if card_idx < 0 and not _hover_showing and generated and _drag_kind == "" and visible and is_visible_in_tree():
		if Rect2(get_global_position(), size).has_point(pos):
			var c: Vector2i = _cell_at(pos)
			if c.x >= 0:
				if c == _gk_cell():
					if piece_views.has(-1):
						want = -1
				else:
					var hit: int = _idx_at_cell(c)
					if hit >= 0 and piece_views.has(hit):
						want = hit
	_set_piece_hover(want)

func _update_hover(pos: Vector2) -> void:
	if _dealing:               # v0.8.189: 덱 연출 중에는 호버·카드 조작 없음
		return
	if cards.is_empty():
		return
	var idx: int = -1
	if visible and is_visible_in_tree() and generated and _drag_kind == "" and _drag_idx < 0 and Rect2(get_global_position(), size).has_point(pos):
		if card_scroll == null or card_scroll.get_global_rect().has_point(pos):
			for i: int in cards.size():
				if i >= _slot_cards.size() or _slot_cards[i] == null:
					continue        # 배치돼 비워진 자리는 호버 대상이 아니다
				var slot: Control = cards[i]
				if slot.get_global_rect().has_point(pos):
					idx = i
					break
	# v0.8.184: 커진 카드 위로 마우스가 올라가면 그대로 유지한다 (잡고 끌 수 있게)
	if idx < 0 and _hover_showing and _hover_node != null and is_instance_valid(_hover_node):
		var hn: Control = _hover_node
		if Rect2(hn.global_position, hn.size * hn.scale).has_point(pos):
			_hover_pos = pos
			_update_piece_hover(pos, _hover_idx)
			return
	if idx == _hover_idx and _hover_showing == (idx >= 0):
		_hover_pos = pos
		_update_piece_hover(pos, _hover_idx)
		return
	_show_hover(idx)
	_hover_idx = idx          # _show_hover 안의 정리(_clear_hover)가 -1 로 되돌리므로 마지막에 확정
	_hover_pos = pos
	_update_piece_hover(pos, idx)

func _show_hover(idx: int) -> void:
	if idx < 0 or idx >= _slot_cards.size() or not generated:
		_hide_hover_all()
		return
	if idx == _hover_idx and _hover_showing:
		return
	_clear_hover()
	var node: Control = _slot_cards[idx]
	if node == null or not is_instance_valid(node) or idx >= cards.size():
		_layout_cards(true)
		return
	# v0.8.191: 카드는 슬롯 안에 그대로 둔 채 2×2 블록 크기로 커진다 — 블록 한가운데(위 24px 는 이름 라벨 줄)
	var rest: Vector2 = node.get_meta("rest_scale", Vector2(1, 1)) as Vector2
	node.pivot_offset = Vector2.ZERO
	node.scale = rest
	node.position = node.get_meta("rest_pos", Vector2(0, CARD_TOP)) as Vector2
	_hover_node = node
	_hover_showing = true
	_hover_idx = idx
	cards[idx].z_index = 5
	_layout_cards(true)
	var hs: float = _hover_scale()
	var bs: Vector2 = _hover_block_size()
	var big_pos: Vector2 = Vector2((bs.x - node.size.x * hs) * 0.5, CARD_TOP + (bs.y - CARD_TOP - node.size.y * hs) * 0.5)
	_hover_tween = create_tween().set_parallel(true)
	_hover_tween.tween_property(node, "scale", Vector2(hs, hs), 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_hover_tween.tween_property(node, "position", big_pos, 0.18).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_scroll_to_slot(idx)

func _input(event: InputEvent) -> void:
	if not visible or not is_visible_in_tree():
		return
	if event is InputEventKey:
		var key := event as InputEventKey
		if key.pressed and not key.echo and (key.keycode == KEY_ENTER or key.keycode == KEY_KP_ENTER):
			_on_next()
			get_viewport().set_input_as_handled()
		return
	var mb := event as InputEventMouseButton
	if mb != null and mb.button_index == MOUSE_BUTTON_LEFT:
		var inside: bool = Rect2(get_global_position(), size).has_point(mb.position)
		if mb.pressed:
			if inside:
				_press(mb.position)
				get_viewport().set_input_as_handled()
		elif _drag_kind != "":
			_release(mb.position)
			get_viewport().set_input_as_handled()
		return
	var mm := event as InputEventMouseMotion
	if mm != null:
		if _drag_kind != "":
			_motion(mm.position)
			get_viewport().set_input_as_handled()
		else:
			_update_hover(mm.position)

## 누르기 — 버튼 → 카드(드래그 후보) → 보드의 말(선택·드래그 후보) → 빈 칸(선택된 카드 배치) 순서
func _press(pos: Vector2) -> void:
	if _dealing:               # v0.8.189: 카드가 다 펼쳐질 때까지는 입력을 받지 않는다
		return
	_drag_kind = ""
	_drag_idx = -1
	_drag_on = false
	# v0.8.184: 커진 호버 카드를 잡고 끌면 '선수 생성'이 아니라 그 카드를 끈다 (호버 카드는 마우스 통과라 아래 버튼이 눌리던 문제)
	var hv_idx: int = _hover_idx
	var hv: Control = _hover_node if _hover_showing else null
	var on_hover_card: bool = hv != null and is_instance_valid(hv) and pos.distance_to(_hover_pos) <= 2.0 \
		and Rect2(hv.global_position, hv.size * hv.scale).has_point(pos)
	_hide_hover_all()
	if on_hover_card and generated and hv_idx >= 0 and hv_idx < _slot_cards.size() and _slot_cards[hv_idx] != null and not placed.has(hv_idx):
		_drag_kind = "card"
		_drag_idx = hv_idx
		_drag_press = pos
		hint_lbl.text = "%s 카드를 자기 진영 빈 칸으로 끌어다 놓으세요." % _role_name_by_idx(hv_idx)
		return
	if btn_generate.get_global_rect().has_point(pos):
		_generate()
		return
	for i: int in cards.size():
		var card: Control = cards[i]
		# v0.8.193: 배치한 선수의 자리(숨김)는 건너뛴다 — 남은 카드가 당겨져 그 자리를 채운다
		if not is_instance_valid(card) or not card.visible or placed.has(i):
			continue
		if not card.get_global_rect().has_point(pos):
			continue
		if not generated:
			hint_lbl.text = "먼저 [선수 생성]을 눌러 선수 카드를 만드세요."
			return
		if i >= _slot_cards.size() or _slot_cards[i] == null:
			continue        # 아직 카드가 없는 자리 (생성 연출 중 등)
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
		var fly_idx: int = sel_idx
		if _try_place(fly_idx, c):
			# v0.8.186: 슬롯에서 카드를 꺼내 보드 칸으로 날려 꽂는다 (슬롯은 비워진다)
			var fly_node: Control = _take_card(fly_idx)
			_refresh_all(true)      # v0.8.193: 남은 카드가 빈칸 없이 당겨져 정렬된다
			if fly_node != null:
				_fly_card_to_cell(fly_node, c)
		return
	if c.y == BLOCKED_Y:
		hint_lbl.text = "중앙선이 걸친 줄에는 카드를 둘 수 없습니다 — 자기 진영 쪽 빈 칸에 놓으세요."
		return
	hint_lbl.text = "선수 카드를 끌어다 놓거나, 카드를 눌러 고른 뒤 빈 칸을 클릭하세요."

func _motion(pos: Vector2) -> void:
	if _drag_kind == "" or _drag_idx < 0:
		return
	if not _drag_on:
		if pos.distance_to(_drag_press) <= 6.0:
			return
		_drag_on = true
		# v0.8.185: 놓인 말도 카드라서, 말을 끌 때도 같은 카드가 따라온다
		_show_drag_card(_drag_idx)
		Input.set_default_cursor_shape(Input.CURSOR_DRAG)
	_move_drag_card(pos)
	var c: Vector2i = _cell_at(pos)
	if c.x < 0:
		hint_lbl.text = "보드 위 자기 진영 칸에 놓으세요."
		_set_hover(Vector2i(-1, -1), false)
		return
	var err: String = _place_error(_drag_idx, c)
	_set_hover(c, err == "")
	hint_lbl.text = ("(%d, %d)에 놓으면 배치됩니다." % [c.x, c.y]) if err == "" else err

## 드래그 중 대상 칸 강조 — ok=true 초록/금색, false 빨강
func _set_hover(c: Vector2i, ok: bool) -> void:
	if hover_rect == null:
		return
	if c.x < 0:
		hover_rect.visible = false
		return
	var r: Rect2 = _cell_rect(c)
	hover_rect.position = r.position - board_area.global_position
	hover_rect.size = r.size
	hover_rect.color = Color(1.0, 0.9, 0.35, 0.35) if ok else Color(1.0, 0.25, 0.2, 0.35)
	hover_rect.visible = true

func _release(pos: Vector2) -> void:
	if _drag_kind == "":
		return
	var idx: int = _drag_idx
	var on: bool = _drag_on
	var kind: String = _drag_kind
	var node: Control = drag_card if _drag_real else null
	_drag_kind = ""
	_drag_idx = -1
	_drag_on = false
	_hide_ghost()
	_hide_drag_card()
	_hover_idx = -2      # 다음 마우스 이동에서 다시 계산
	_update_hover.call_deferred(pos)
	if hover_rect != null:
		hover_rect.visible = false
	if on:
		Input.set_default_cursor_shape(Input.CURSOR_ARROW)
	if kind == "piece" and on:
		# v0.8.189: 끌고 있던 '그 말'을 그대로 옮긴다 — 원래 자리에 카드가 남지 않는다
		var c_p: Vector2i = _cell_at(pos)
		var moved: bool = false
		if c_p.x >= 0 and _try_place(idx, c_p):
			moved = true
		if node != null and is_instance_valid(node):
			node.queue_free()            # 보드는 placed 데이터로 다시 그려진다 (이동 성공·실패 모두)
		_refresh_all()
		if not moved and c_p.x < 0:
			hint_lbl.text = "보드 밖에 놓쳤습니다 — 자기 진영의 빈 칸에 놓으세요."
		return
	if not on:
		# 움직이지 않은 클릭 = 선택 (카드는 슬롯에 그대로)
		sel_idx = idx
		hint_lbl.text = "%s 선택됨 — 보드의 자기 진영 빈 칸을 클릭하거나 끌어다 놓으세요." % _role_name_by_idx(idx)
		_refresh_all()
		return
	var c: Vector2i = _cell_at(pos)
	if c.x < 0:
		hint_lbl.text = "보드 밖에 놓쳤습니다 — 자기 진영의 빈 칸에 놓으세요."
		if node != null:
			_dock_card(idx, node)
		_refresh_all()
		return
	if _try_place(idx, c):
		_refresh_all(true)             # v0.8.193: 남은 카드가 빈칸 없이 당겨져 정렬된다
		if node != null:
			_fly_card_to_cell(node, c)     # v0.8.186: 꺼낸 카드가 보드 칸으로 날아가 꽂힌다
	else:
		if node != null:
			_dock_card(idx, node)          # 거부 — 카드는 제자리로 돌아간다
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
		ghost.global_position = (pos - ghost.size * 0.5).floor()

func _hide_ghost() -> void:
	if ghost != null:
		ghost.visible = false

## v0.8.184: 카드를 끌 때는 말 고스트 대신 카드 자체가 커서를 따라온다 (커서는 카드 아래 가운데 근처)
func _show_drag_card(idx: int) -> void:
	_hide_drag_card()
	_drag_real = false
	if ui == null or idx < 0:
		return
	# v0.8.186: 카드 영역에서 끄는 카드는 슬롯의 그 카드를 꺼내 온다 — 슬롯은 빈 자리로 남는다
	if _drag_kind == "card":
		var node: Control = _take_card(idx)
		if node != null:
			drag_card = node
			_drag_real = true
			drag_card.z_index = 320
			drag_card.scale = Vector2(DRAG_SCALE, DRAG_SCALE)
			drag_card.modulate = Color(1, 1, 1, 0.96)
			return
	# v0.8.189: 보드의 말은 화면에 있던 그 말 자체를 들고 옮긴다 — 원래 자리에 사본이 남지 않는다
	if _drag_kind == "piece" and piece_views.has(idx):
		var taken: Control = _take_piece(idx)
		if taken != null:
			drag_card = taken
			_drag_real = true
			_drag_piece = true
			return
	var outs: Array = _outfield()
	if idx >= outs.size():
		return
	drag_card = ui.make_player_card(outs[idx], DRAG_SCALE)
	drag_card.top_level = true
	drag_card.z_as_relative = false
	drag_card.z_index = 320
	drag_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	drag_card.modulate = Color(1, 1, 1, 0.9)
	add_child(drag_card)

func _move_drag_card(pos: Vector2) -> void:
	if drag_card == null or not is_instance_valid(drag_card):
		return
	var vsz: Vector2 = drag_card.size * drag_card.scale
	# 카드를 커서 위에 들고, 커서 아래 칸(놓일 칸)은 가리지 않는다
	drag_card.global_position = Vector2(floor(pos.x - vsz.x * 0.5), floor(pos.y - vsz.y - 26.0))

## v0.8.189: 보드 위의 말 노드를 원래 자리에서 꺼내 커서로 들고 온다 (piece_views 에서 빠진다)
func _take_piece(idx: int) -> Control:
	if not piece_views.has(idx):
		return null
	var node: Control = piece_views[idx]
	if node == null or not is_instance_valid(node):
		return null
	if _piece_tween != null and _piece_tween.is_valid():
		_piece_tween.kill()
	_piece_tween = null
	_hover_piece = -2
	var keep_center: Vector2 = node.global_position + node.pivot_offset    # 피벗이 카드 한가운데라 position+피벗 = 중심
	piece_views.erase(idx)
	if node.get_parent() != null:
		node.get_parent().remove_child(node)
	add_child(node)
	node.top_level = true
	node.z_as_relative = false
	node.z_index = 320
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	node.rotation = 0.0
	node.modulate = Color(node.modulate.r, node.modulate.g, node.modulate.b, 0.96)
	node.scale = Vector2(DRAG_SCALE, DRAG_SCALE)
	node.global_position = keep_center - node.pivot_offset
	return node

func _hide_drag_card() -> void:
	if drag_card != null and is_instance_valid(drag_card) and not _drag_real:
		drag_card.queue_free()
	drag_card = null
	_drag_real = false
	_drag_piece = false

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
