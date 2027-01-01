extends MenuScreen
class_name ResultScreen
## v0.8.173: 경기 결과 — 최종 스코어 · 승부차기(있으면) · 팀별 기록(파울·카드) · 재대전/타이틀/종료.

signal rematch_pressed
signal title_pressed
signal quit_pressed

var _title_lbl: Label = null
var _score_lbl: Label = null
var _sub_lbl: Label = null
var _stats: GridContainer = null

func _ready() -> void:
	layer = 69
	visible = false
	_build()

func _build() -> void:
	build_root()
	var cc := CenterContainer.new()
	cc.set_anchors_preset(Control.PRESET_FULL_RECT)
	cc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(cc)
	var panel := make_panel(GOLD, 3, 26)
	panel.custom_minimum_size = Vector2(680, 0)
	cc.add_child(panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	panel.add_child(v)
	v.add_child(make_label("경기 결과", 15, MUTED, HORIZONTAL_ALIGNMENT_CENTER))
	_title_lbl = make_label("", 40, GOLD_L, HORIZONTAL_ALIGNMENT_CENTER)
	v.add_child(_title_lbl)
	_score_lbl = make_label("", 34, TEXT, HORIZONTAL_ALIGNMENT_CENTER)
	v.add_child(_score_lbl)
	_sub_lbl = make_label("", 16, DIM, HORIZONTAL_ALIGNMENT_CENTER)
	v.add_child(_sub_lbl)
	_stats = GridContainer.new()
	_stats.columns = 3
	_stats.add_theme_constant_override("h_separation", 26)
	_stats.add_theme_constant_override("v_separation", 4)
	_stats.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(_stats)
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 8)
	v.add_child(gap)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 12)
	v.add_child(row)
	var b1 := make_button("같은 설정으로 재대전", Vector2(210, 48), true, 16)
	b1.pressed.connect(func() -> void: rematch_pressed.emit())
	row.add_child(b1)
	var b2 := make_button("타이틀로", Vector2(150, 48), false, 16)
	b2.pressed.connect(func() -> void: title_pressed.emit())
	row.add_child(b2)
	var b3 := make_button("종료", Vector2(110, 48), false, 16)
	b3.pressed.connect(func() -> void: quit_pressed.emit())
	row.add_child(b3)

## app 이 넘기는 결과: { "score_a", "score_b", "shootout": bool, "pens_a", "pens_b", "winner": 0|1 }
func show_result(info: Dictionary) -> void:
	var sa: int = int(info.get("score_a", 0))
	var sb: int = int(info.get("score_b", 0))
	var so: bool = bool(info.get("shootout", false))
	var pa: int = int(info.get("pens_a", 0))
	var pb: int = int(info.get("pens_b", 0))
	var w: int = int(info.get("winner", 0 if sa >= sb else 1))
	_title_lbl.text = "%s 승리!" % ("A팀 (빨강)" if w == 0 else "B팀 (파랑)")
	_score_lbl.text = "A %d : %d B" % [sa, sb]
	_sub_lbl.text = ("승부차기 %d : %d" % [pa, pb]) if so else "전·후반 20턴 종료"
	_fill_stats(int(info.get("fouls_a", 0)), int(info.get("fouls_b", 0)), int(info.get("yellow_a", 0)), int(info.get("yellow_b", 0)), int(info.get("red_a", 0)), int(info.get("red_b", 0)))
	visible = true

func _fill_stats(fa: int, fb: int, ya: int, yb: int, ra: int, rb: int) -> void:
	for c: Node in _stats.get_children():
		c.queue_free()
	_stats.add_child(make_label("기록", 15, GOLD_L))
	_stats.add_child(make_label("A팀", 15, Color("ff9a8f"), HORIZONTAL_ALIGNMENT_CENTER))
	_stats.add_child(make_label("B팀", 15, Color("9fc4ff"), HORIZONTAL_ALIGNMENT_CENTER))
	for r: Array in [["파울", fa, fb], ["옐로 카드", ya, yb], ["퇴장(레드)", ra, rb]]:
		_stats.add_child(make_label(str(r[0]), 15, Color("c9cfe2")))
		_stats.add_child(make_label(str(r[1]), 15, TEXT, HORIZONTAL_ALIGNMENT_CENTER))
		_stats.add_child(make_label(str(r[2]), 15, TEXT, HORIZONTAL_ALIGNMENT_CENTER))

func open() -> void:
	visible = true
