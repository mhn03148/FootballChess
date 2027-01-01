extends MenuScreen
class_name HowtoScreen
## v0.8.172: 조작법 · 규칙 요약 — 왼쪽(조작·턴 흐름), 오른쪽(판정 규칙·카드 5종).
##  문구는 현재 규칙(규정집 v1.12 · v0.8.171) 기준.

signal back_pressed
signal start_pressed

func _ready() -> void:
	layer = 60
	visible = false
	_build()

func _section(title: String, rows: Array) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 2)
	v.add_child(make_label(title, 17, GOLD_L))
	for r: Array in rows:
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 10)
		var k := make_label(str(r[0]), 14, TEXT)
		k.custom_minimum_size = Vector2(112, 0)
		k.autowrap_mode = TextServer.AUTOWRAP_OFF
		h.add_child(k)
		var d := make_label(str(r[1]), 14, Color("c9cfe2"), HORIZONTAL_ALIGNMENT_LEFT, true)
		d.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(d)
		v.add_child(h)
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 10)
	v.add_child(gap)
	return v

func _build() -> void:
	build_root()
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side: String in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 32)
	root.add_child(margin)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 12)
	margin.add_child(col)
	col.add_child(make_header("조작법 · 규칙 요약", "타이틀 › 조작법"))

	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 16)
	cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(cols)

	var left := make_panel(GOLD, 3, 18)
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cols.add_child(left)
	var lv := VBoxContainer.new()
	left.add_child(lv)
	lv.add_child(_section("조작", [
		["클릭", "선수 선택 · 이동할 칸 클릭 (드리블·태클은 상대 칸 클릭)"],
		["재클릭", "공 소유 선수를 한 번 더 클릭 → 패스 대상(초록) 표시"],
		["S", "슛 — 공 소유 선수 선택 후. 골대 도넛을 눌러 경로를 보고 같은 도넛을 다시 누르면 발사"],
		["C", "특별 카드 사용 (손패 최대 3장 · 턴당 1장)"],
		["E", "턴 종료 (남은 이동 버림)"],
		["Esc", "일시정지 메뉴"],
	]))
	lv.add_child(_section("턴 흐름", [
		["1 이동", "선수 4명까지 이동 — 공 소유 선수 1칸, 공 없는 선수 2칸 (턴마다 선수당 1회)"],
		["2 행동", "패스 1회 또는 슛 1회 · 카드 1장"],
		["3 판정", "d10 주사위로 성공/실패 확정"],
		["4 종료", "다음 팀으로 턴 넘김 — 전·후반 각 20턴"],
	]))

	var right := make_panel(GOLD, 3, 18)
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cols.add_child(right)
	var rv := VBoxContainer.new()
	right.add_child(rv)
	rv.add_child(_section("판정 규칙 (d10)", [
		["드리블", "ATK > DEF 이면 가능 · 성공 눈 DEF~ATK (동률은 그 눈 하나 · 1 vs 10 특례)"],
		["패스", "사거리 안 · 경로 수비수 중 최고 DEF 상대로 d10 ≥ DEF 이면 차단"],
		["GK 패스", "골키퍼 패스력은 5 고정 — 패스 페이즈에 들어갈 때 d10 이 1~5 면 그 수만큼 사거리 추가 (v0.8.176)"],
		["슛", "거리(슈터 칸 제외 → 골대 칸) ≤ ATK · 경로 수비수(가까운 순) 통과 → GK 저지"],
		["GK 저지", "GK 수비 4 고정 · 유효 ATK 4 이상: 눈 4~유효ATK / 1~3: 그 눈 두 번 연속 · 보정 = 거리 − 1"],
		["태클", "낮은 DEF+1 ~ 높은 DEF · 뒤에서 태클은 즉시 레드"],
		["프리킥", "벽 배치 뒤 d10 ≤ ATK · 벽 너머 +1"],
		["승부차기", "방향이 다르면 골 · 같으면 d10 ≤ ATK"],
	]))
	rv.add_child(_section("카드 5종 (24장)", [
		["체력 ×10", "아무 선수 1명이 1칸 추가 이동한다"],
		["중거리 슛 ×4", "이번 턴 슛 유효사거리 +2칸 · 거리 보정 −2"],
		["티키 타카 ×4", "이번 턴 패스를 2회까지 할 수 있다"],
		["고통의 벽 ×4", "2턴간 자기 팀 전원 수비력 +2"],
		["멀티 풋볼 ×2", "이번 턴 모든 선수 이동 (경기당 1회)"],
	]))

	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 12)
	col.add_child(foot)
	var back := make_button("← 타이틀로", Vector2(180, 46), false, 17)
	back.pressed.connect(func() -> void: back_pressed.emit())
	foot.add_child(back)
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	foot.add_child(sp)
	var start := make_button("바로 게임 시작 →", Vector2(230, 46), true, 17)
	start.pressed.connect(func() -> void: start_pressed.emit())
	foot.add_child(start)

func open() -> void:
	visible = true

func _input(event: InputEvent) -> void:
	if not _showing():
		return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		back_pressed.emit()
		get_viewport().set_input_as_handled()
