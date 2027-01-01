extends MenuScreen
class_name ShootoutScreen
## v0.8.173: 승부차기 — 정규 시간 동점일 때. 5회씩 번갈아 차고, 동점이면 서든데스.
##  키커가 찰 방향(좌·중·우)을 고르면 → 상대 골키퍼가 막을 방향을 고른다(키커 선택은 숨김)
##  → Rules.try_penalty_kick(kicker.atk, kick_dir, gk_dir, Rules.GK_DEF) 로 판정.

signal finished(winner_team: int, pens_a: int, pens_b: int)

const DIRS := ["왼쪽", "가운데", "오른쪽"]

var tm: Node = null
var _pens: Dictionary = { 0: 0, 1: 0 }
var _kicks: Dictionary = { 0: 0, 1: 0 }
var _history: Dictionary = { 0: [], 1: [] }
var _kick_team := 0
var _phase := "kick"            # kick → save → reveal → done
var _kick_dir := -1
var _save_dir := -1
var _last_goal := false
var _last_same := false

var _status: Label = null
var _detail: Label = null
var _score_row: Label = null
var _mark_a: Label = null
var _mark_b: Label = null
var _kicker_lbl: Label = null
var _dir_row: HBoxContainer = null
var _next_row: HBoxContainer = null

func _ready() -> void:
	layer = 68
	visible = false
	_build()

func _build() -> void:
	build_root()
	var cc := CenterContainer.new()
	cc.set_anchors_preset(Control.PRESET_FULL_RECT)
	cc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(cc)
	var panel := make_panel(GOLD, 3, 24)
	panel.custom_minimum_size = Vector2(760, 0)
	cc.add_child(panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	panel.add_child(v)

	v.add_child(make_header("승부차기", "후반 종료 · 동점 → 승부차기"))
	_score_row = make_label("", 22, CREAM, HORIZONTAL_ALIGNMENT_CENTER)
	v.add_child(_score_row)

	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", 2)
	v.add_child(rows)
	var ra := HBoxContainer.new()
	ra.add_theme_constant_override("separation", 12)
	rows.add_child(ra)
	var la := make_label("A팀 (빨강)", 17, Color("ff9a8f"))
	la.custom_minimum_size = Vector2(130, 0)
	ra.add_child(la)
	_mark_a = make_label("", 20, TEXT)
	ra.add_child(_mark_a)
	var rb := HBoxContainer.new()
	rb.add_theme_constant_override("separation", 12)
	rows.add_child(rb)
	var lb := make_label("B팀 (파랑)", 17, Color("9fc4ff"))
	lb.custom_minimum_size = Vector2(130, 0)
	rb.add_child(lb)
	_mark_b = make_label("", 20, TEXT)
	rb.add_child(_mark_b)

	_kicker_lbl = make_label("", 15, DIM, HORIZONTAL_ALIGNMENT_CENTER)
	v.add_child(_kicker_lbl)
	_status = make_label("", 26, GOLD_L, HORIZONTAL_ALIGNMENT_CENTER)
	v.add_child(_status)
	_detail = make_label("", 15, Color("c9cfe2"), HORIZONTAL_ALIGNMENT_CENTER)
	v.add_child(_detail)

	_dir_row = HBoxContainer.new()
	_dir_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_dir_row.add_theme_constant_override("separation", 14)
	v.add_child(_dir_row)
	for i: int in DIRS.size():
		var b := make_button(DIRS[i], Vector2(170, 52), false, 19)
		var d: int = i
		b.pressed.connect(func() -> void: _choose_dir(d))
		_dir_row.add_child(b)

	_next_row = HBoxContainer.new()
	_next_row.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(_next_row)
	var nb := make_button("다음 승부차기 →", Vector2(260, 50), true, 19)
	nb.pressed.connect(_next_kick)
	_next_row.add_child(nb)

	v.add_child(make_label("방향이 다르면 골 · 같으면 d10 ≤ 키커 ATK 이면 골 (GK 수비 4 고정은 판정에 쓰지 않음)", 12, MUTED, HORIZONTAL_ALIGNMENT_CENTER))

## app 이 경기 상태를 넘겨주고 화면을 연다
func setup(p_tm: Node) -> void:
	tm = p_tm
	_pens = { 0: 0, 1: 0 }
	_kicks = { 0: 0, 1: 0 }
	_history = { 0: [], 1: [] }
	_kick_team = 0
	_phase = "kick"
	_kick_dir = -1
	_save_dir = -1
	_refresh()

func open() -> void:
	visible = true
	_refresh()

func _team_kr(t: int) -> String:
	return "A팀 (빨강)" if t == 0 else "B팀 (파랑)"

func _kickers(t: int) -> Array:
	var out: Array = []
	if tm != null:
		for p: Player in tm.players:
			if p.team == t and not p.is_goalkeeper() and p.is_on_field():
				out.append(p)
	out.sort_custom(func(a: Player, b: Player) -> bool: return a.number < b.number)
	return out

func _kicker_of(t: int) -> Player:
	var ks: Array = _kickers(t)
	if ks.is_empty():
		return null
	return ks[int(_kicks[t]) % ks.size()]

func _regular_score(t: int) -> int:
	if tm != null and tm.score != null:
		return int(tm.score.get(t, 0))
	return 0

func _marks(t: int) -> String:
	var h: Array = _history[t]
	var n: int = maxi(5, h.size())
	var s := ""
	for i: int in n:
		if i < h.size():
			s += "○ " if bool(h[i]) else "✕ "
		else:
			s += "– "
	return s.strip_edges()

func _choose_dir(d: int) -> void:
	if _phase == "kick":
		_kick_dir = d
		_phase = "save"
		_save_dir = -1
		_refresh()
	elif _phase == "save":
		_save_dir = d
		_resolve()

func _resolve() -> void:
	var kicker: Player = _kicker_of(_kick_team)
	if kicker == null:
		return
	var res: Dictionary = Rules.try_penalty_kick(kicker.atk, _kick_dir, _save_dir, Rules.GK_DEF)
	_last_goal = bool(res.get("goal", false))
	_last_same = bool(res.get("same_direction", false))
	_kicks[_kick_team] = int(_kicks[_kick_team]) + 1
	(_history[_kick_team] as Array).append(_last_goal)
	if _last_goal:
		_pens[_kick_team] = int(_pens[_kick_team]) + 1
	_phase = "reveal"
	_refresh()

func _check_end() -> int:
	var ka: int = int(_kicks[0])
	var kb: int = int(_kicks[1])
	if ka < 5 or kb < 5:
		if int(_pens[0]) > int(_pens[1]) + maxi(0, 5 - kb):
			return 0
		if int(_pens[1]) > int(_pens[0]) + maxi(0, 5 - ka):
			return 1
		return -1
	if ka == kb:
		if int(_pens[0]) > int(_pens[1]):
			return 0
		if int(_pens[1]) > int(_pens[0]):
			return 1
	return -1

func _next_kick() -> void:
	if _phase != "reveal":
		return
	var w: int = _check_end()
	if w >= 0:
		_phase = "done"
		_refresh()
		finished.emit(w, int(_pens[0]), int(_pens[1]))
		return
	_kick_team = 0 if int(_kicks[0]) <= int(_kicks[1]) else 1
	_kick_dir = -1
	_save_dir = -1
	_phase = "kick"
	_refresh()

func _refresh() -> void:
	if _status == null:
		return
	_score_row.text = "정규  A %d : %d B" % [_regular_score(0), _regular_score(1)]
	_mark_a.text = _marks(0)
	_mark_b.text = _marks(1)
	_score_row.text += "   ·   승부차기  %d : %d" % [int(_pens[0]), int(_pens[1])]
	_dir_row.visible = _phase == "kick" or _phase == "save"
	_next_row.visible = _phase == "reveal" or _phase == "done"
	if _phase == "kick":
		var k: Player = _kicker_of(_kick_team)
		_kicker_lbl.text = "키커  %s  ·  %s 차례" % [k.display_name() + " (ATK %d)" % k.atk if k != null else "-", _team_kr(_kick_team)]
		_status.text = "%s  —  찰 방향을 고르세요" % _team_kr(_kick_team)
		_detail.text = "방향을 고르면 상대 골키퍼에게 넘어갑니다 (고른 방향은 숨겨집니다)"
		_set_dir_buttons("찰 방향")
	elif _phase == "save":
		var kk: Player = _kicker_of(_kick_team)
		_kicker_lbl.text = "키커  %s  ·  %s 차례 (방향 선택 완료 — 숨김)" % [kk.display_name() + " (ATK %d)" % kk.atk if kk != null else "-", _team_kr(_kick_team)]
		_status.text = "%s 골키퍼  —  막을 방향을 고르세요" % _team_kr(1 - _kick_team)
		_detail.text = "키커의 방향은 보이지 않습니다 · 골키퍼 수비는 4 고정"
		_set_dir_buttons("골키퍼 방향")
	elif _phase == "reveal":
		var kk2: Player = _kicker_of(_kick_team)
		_kicker_lbl.text = "키커  %s  ·  %s 차례" % [kk2.display_name() + " (ATK %d)" % kk2.atk if kk2 != null else "-", _team_kr(_kick_team)]
		if _last_goal:
			_status.text = "골!" if not _last_same else "골! — 같은 방향, d10 ≤ ATK"
		else:
			_status.text = "선방!" if _last_same else "미득점"
		_detail.text = "%s 키커 %s · %s 골키퍼 %s%s" % [
			_team_kr(_kick_team), DIRS[_kick_dir],
			_team_kr(1 - _kick_team), DIRS[_save_dir],
			"" if not _last_same else ("  →  키커 ATK %d 이하 눈이 나오면 골" % (kk2.atk if kk2 != null else 0)),
		]
		var w: int = _check_end()
		if w >= 0:
			_detail.text += "  —  승부차기 종료"
	else:
		_status.text = "승부차기 종료"
		_detail.text = "%s 승리" % _team_kr(1 if int(_pens[1]) > int(_pens[0]) else 0)

func _set_dir_buttons(prefix: String) -> void:
	for i: int in _dir_row.get_child_count():
		var b: Button = _dir_row.get_child(i) as Button
		b.text = "%s %s" % [DIRS[i], ""]
		b.tooltip_text = prefix
