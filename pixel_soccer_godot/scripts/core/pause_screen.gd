extends MenuScreen
class_name PauseScreen
## v0.8.172: 일시정지 — 경기 중 Esc. 계속하기 · 환경 설정 · 조작법 · 타이틀로(경기 포기).
##  열려 있는 동안 트리는 멈춘다(get_tree().paused) — 이 화면은 PROCESS_MODE_ALWAYS 로 계속 동작.

signal resume_pressed
signal settings_pressed
signal howto_pressed
signal title_pressed

var _sub: Label = null

func _ready() -> void:
	layer = 70
	visible = false
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build()

func _build() -> void:
	build_root(0.58)
	var cc := CenterContainer.new()
	cc.set_anchors_preset(Control.PRESET_FULL_RECT)
	cc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(cc)
	var panel := make_panel(GOLD, 3, 24)
	cc.add_child(panel)
	panel.custom_minimum_size = Vector2(420, 0)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	panel.add_child(v)
	v.add_child(make_label("일시정지", 30, GOLD_L, HORIZONTAL_ALIGNMENT_CENTER))
	_sub = make_label("", 14, DIM, HORIZONTAL_ALIGNMENT_CENTER)
	v.add_child(_sub)
	var items: Array = [
		["계속하기", func() -> void: resume_pressed.emit(), true],
		["환경 설정", func() -> void: settings_pressed.emit(), false],
		["조작법", func() -> void: howto_pressed.emit(), false],
		["타이틀로 (경기 포기)", func() -> void: title_pressed.emit(), false],
	]
	for it: Array in items:
		var b := make_button(str(it[0]), Vector2(320, 46), bool(it[2]), 17)
		b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		var fn: Callable = it[1]
		b.pressed.connect(fn)
		v.add_child(b)
	v.add_child(make_label("Esc — 계속하기", 12, MUTED, HORIZONTAL_ALIGNMENT_CENTER))

## 진행 상황 한 줄 — app 이 경기 상태로 채운다
func set_status(text: String) -> void:
	if _sub != null:
		_sub.text = text

func open() -> void:
	visible = true

func _input(event: InputEvent) -> void:
	if not _showing():
		return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		resume_pressed.emit()
		get_viewport().set_input_as_handled()
