extends MenuScreen
class_name SettingsScreen
## v0.8.172: 환경 설정 — 마스터·효과음·음악 볼륨, 애니메이션 속도, 화면 모드, 판정 주사위 연출.
##  바꾸는 즉시 Settings 에 반영되고(apply), '저장하고 닫기' 로 user://settings.cfg 에 저장한다.

signal closed

var _sliders: Dictionary = {}
var _chip_sets: Dictionary = {}

func _ready() -> void:
	layer = 65
	visible = false
	_build()

func _row(parent: VBoxContainer, label: String, hint: String, control: Control) -> void:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 12)
	parent.add_child(h)
	var v := VBoxContainer.new()
	v.custom_minimum_size = Vector2(240, 0)
	v.add_theme_constant_override("separation", 0)
	v.add_child(make_label(label, 16, TEXT))
	if hint != "":
		v.add_child(make_label(hint, 12, MUTED))
	h.add_child(v)
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(sp)
	control.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(control)

func _slider(key: String, cb: Callable) -> Control:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	var s := HSlider.new()
	s.min_value = 0
	s.max_value = 100
	s.step = 5
	s.value = int(Settings.get(key))
	s.custom_minimum_size = Vector2(260, 28)
	s.focus_mode = Control.FOCUS_NONE
	var val := make_label("%d" % int(s.value), 15, GOLD_L)
	val.custom_minimum_size = Vector2(38, 0)
	val.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	h.add_child(s)
	h.add_child(val)
	s.value_changed.connect(func(v: float) -> void:
		val.text = "%d" % int(v)
		cb.call(int(v)))
	_sliders[key] = s
	return h

func _chips(key: String, options: Array, cb: Callable, w: int) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	var btns: Dictionary = {}
	for o: String in options:
		var b := make_chip(o, str(Settings.get(key)) == o, w, 14)
		h.add_child(b)
		btns[o] = b
		b.pressed.connect(func() -> void:
			for k: String in btns:
				set_chip(btns[k], k == o)
			cb.call(o))
	_chip_sets[key] = btns
	return h

func _on_vol(v: int) -> void:
	Settings.vol = v
	Settings.apply()

func _on_sfx(v: int) -> void:
	Settings.sfx = v
	Settings.apply()

func _on_bgm(v: int) -> void:
	Settings.bgm = v
	Settings.apply()

func _on_speed(s: String) -> void:
	Settings.speed = s
	Settings.apply()

func _on_display(s: String) -> void:
	Settings.display = s
	Settings.apply()

func _on_dice(s: String) -> void:
	Settings.dice_anim = s
	Settings.apply()

func _build() -> void:
	build_root()
	var cc := CenterContainer.new()
	cc.set_anchors_preset(Control.PRESET_FULL_RECT)
	cc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(cc)
	var panel := make_panel(GOLD, 3, 22)
	cc.add_child(panel)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 2)
	panel.add_child(col)
	col.add_child(make_header("환경 설정", "타이틀 › 환경 설정"))
	panel.custom_minimum_size = Vector2(760, 0)
	var gap0 := Control.new()
	gap0.custom_minimum_size = Vector2(0, 10)
	col.add_child(gap0)
	_row(col, "마스터 볼륨", "전체 소리 크기", _slider("vol", _on_vol))
	_row(col, "효과음", "주사위 · 판정 · 카드 소리", _slider("sfx", _on_sfx))
	_row(col, "음악", "타이틀 · 경기 배경음", _slider("bgm", _on_bgm))
	col.add_child(make_label("이 빌드에는 아직 소리가 없습니다 — 볼륨은 저장만 됩니다", 12, MUTED))
	_row(col, "애니메이션 속도", "이동 · 판정 연출 재생 속도", _chips("speed", Settings.SPEEDS, _on_speed, 84))
	_row(col, "화면 모드", "창 크기와 전체 화면", _chips("display", Settings.DISPLAYS, _on_display, 110))
	_row(col, "판정 주사위 연출", "d10 굴림을 보여주는 방식", _chips("dice_anim", Settings.DICE_ANIMS, _on_dice, 130))
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 14)
	col.add_child(gap)
	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 12)
	col.add_child(foot)
	var reset := make_button("기본값 되돌리기", Vector2(200, 46), false, 16)
	reset.pressed.connect(_on_reset)
	foot.add_child(reset)
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	foot.add_child(sp)
	var save := make_button("저장하고 닫기", Vector2(200, 46), true, 16)
	save.pressed.connect(_on_close)
	foot.add_child(save)
	col.add_child(make_label("설정은 이 창에서 즉시 적용됩니다 · Esc 로도 닫기", 12, MUTED))

func _on_reset() -> void:
	Settings.reset_defaults()
	_refresh()

func _on_close() -> void:
	Settings.save_settings()
	closed.emit()

func _refresh() -> void:
	for key: String in _sliders:
		(_sliders[key] as HSlider).set_value_no_signal(float(Settings.get(key)))
		# 값 라벨은 슬라이더 옆 형제 — 값이 바뀌었으니 다시 표시
		var row: Node = (_sliders[key] as HSlider).get_parent()
		if row != null and row.get_child_count() > 1:
			(row.get_child(row.get_child_count() - 1) as Label).text = "%d" % int(Settings.get(key))
	for key: String in _chip_sets:
		var btns: Dictionary = _chip_sets[key]
		for k: String in btns:
			set_chip(btns[k], k == str(Settings.get(key)))

func open() -> void:
	_refresh()
	visible = true

func _input(event: InputEvent) -> void:
	if not _showing():
		return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		_on_close()
		get_viewport().set_input_as_handled()
