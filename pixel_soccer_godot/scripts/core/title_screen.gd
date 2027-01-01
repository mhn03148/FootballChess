extends MenuScreen
class_name TitleScreen
## v0.8.172: 타이틀 화면 — 게임 시작 · vs COM(준비 중) · 조작법 · 환경 설정 · 종료.
##  ↑↓ 로 고르고 Enter(또는 클릭)로 결정한다. 바탕은 경기장 배경을 어둡게 깐다.

signal start_pressed
signal howto_pressed
signal settings_pressed
signal quit_pressed

var _items: Array = []      # [{ "btn": Button, "desc": String, "fn": Callable, "disabled": bool }]
var _sel := 0
var _desc: Label = null

func _ready() -> void:
	layer = 60
	visible = false
	_build()

func _build() -> void:
	build_root()
	var bgtex := load("res://assets/stadium_bg.png") as Texture2D
	if bgtex != null:
		var tr := TextureRect.new()
		tr.texture = bgtex
		tr.set_anchors_preset(Control.PRESET_FULL_RECT)
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		tr.modulate = Color(0.45, 0.46, 0.55, 1.0)
		tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		root.add_child(tr)

	var cc := CenterContainer.new()
	cc.set_anchors_preset(Control.PRESET_FULL_RECT)
	cc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(cc)
	var col := VBoxContainer.new()
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override("separation", 6)
	cc.add_child(col)

	var logo := make_label("PIXEL SOCCER", 78, GOLD_L, HORIZONTAL_ALIGNMENT_CENTER)
	logo.add_theme_color_override("font_outline_color", Color("3a2408"))
	logo.add_theme_constant_override("outline_size", 14)
	col.add_child(logo)
	col.add_child(make_label("TURN-BASED FOOTBALL · 턴제 픽셀 축구 보드게임", 20, CREAM, HORIZONTAL_ALIGNMENT_CENTER))
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 26)
	col.add_child(gap)

	var panel := make_panel(GOLD, 3, 22, 12)
	panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	col.add_child(panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	panel.add_child(v)
	_add_item(v, "게임 시작", "둘이 한 화면에서 번갈아 대전 — 2인 대전", func() -> void: start_pressed.emit())
	_add_item(v, "vs COM (준비 중)", "컴퓨터 대전은 다음 업데이트에 — 지금은 2인 대전만", Callable(), true)
	_add_item(v, "조작법", "클릭 이동 · S 슛 · C 카드 · E 턴 종료 · Esc 일시정지", func() -> void: howto_pressed.emit())
	_add_item(v, "환경 설정", "소리 · 화면 · 애니메이션 속도 · 주사위 연출", func() -> void: settings_pressed.emit())
	_add_item(v, "종료", "게임을 끈다", func() -> void: quit_pressed.emit())

	_desc = make_label("", 15, DIM, HORIZONTAL_ALIGNMENT_CENTER)
	col.add_child(_desc)
	col.add_child(make_label("↑ ↓ 선택    Enter 결정", 13, MUTED, HORIZONTAL_ALIGNMENT_CENTER))
	_select(0)

func _add_item(parent: VBoxContainer, label: String, desc: String, cb: Callable, disabled: bool = false) -> void:
	var b := make_button(label, Vector2(380, 48), false, 19)
	b.disabled = disabled
	parent.add_child(b)
	var idx: int = _items.size()
	_items.append({ "btn": b, "desc": desc, "fn": cb, "disabled": disabled })
	b.pressed.connect(func() -> void: _activate(idx))
	b.mouse_entered.connect(func() -> void: _hover(idx))

func _hover(idx: int) -> void:
	if bool(_items[idx]["disabled"]):
		return
	_select(idx)

func _select(idx: int) -> void:
	_sel = idx
	for i: int in _items.size():
		var it: Dictionary = _items[i]
		var b: Button = it["btn"]
		if bool(it["disabled"]):
			continue
		style_button(b, i == _sel)
	if _desc != null:
		_desc.text = str(_items[_sel]["desc"])

func _move(step: int) -> void:
	var n: int = _items.size()
	if n == 0:
		return
	var i: int = _sel
	for _k: int in n:
		i = (i + step + n) % n
		if not bool(_items[i]["disabled"]):
			_select(i)
			return

func _activate(idx: int) -> void:
	if idx < 0 or idx >= _items.size():
		return
	var it: Dictionary = _items[idx]
	if bool(it["disabled"]):
		return
	var fn: Callable = it["fn"]
	if fn.is_valid():
		fn.call()

func _input(event: InputEvent) -> void:
	if not _showing():
		return
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_UP:
				_move(-1)
			KEY_DOWN:
				_move(1)
			KEY_ENTER, KEY_KP_ENTER:
				_activate(_sel)
			_:
				return
		get_viewport().set_input_as_handled()

func open() -> void:
	visible = true
	_select(_sel)
