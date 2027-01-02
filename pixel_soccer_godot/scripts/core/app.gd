extends Node
## v0.8.172: 게임 흐름 셸 — 타이틀 → 대전 설정 → (능력치 추첨 · 킥오프 · 경기) → 일시정지/환경 설정/조작법.
## v0.8.181: 대전 설정에서 팀 박스 클릭 → 같은 화면에 펼쳐지는 팀 세팅 패널(TeamSetupPanel — 선수 생성 + 포메이션 배치) → A·B 모두 끝나면 경기 시작.
##  팀 세팅 중에는 board_ui 를 숨겨 두고(SetupScreen.HOLD) 선수 데이터만 채운 뒤, complete_from_team_setup() 으로 경기를 연다.
## v0.8.182: 팀 세팅은 화면 이동 없이 대전 설정 화면 안(팀 박스 아래)에 펼쳐진다 — TeamSetupPanel.
## v0.8.183: 창 크기 확대(화면 높이 90% · 1.3:1) · 세팅 보드에 구역선·골대 · 카드 호버 확대 · 설정 중 팀 박스 강조.
## v0.8.184: 팀 세팅 중에도 창 크기 유지(board_ui 가 Settings 창 규칙 공유) · 세로 긴 칸 · 호버 확대=3열 너비 · 끌면 카드가 따라옴.
## v0.8.185: 카드 7 : 포메이션 3 · 보드가 포메이션 칸을 꽉 채움 · 골대 그물 삭제 · 놓는 말 = 미니 카드 + 낙하 임팩트 모션.
## v0.8.186: 비율 반전(포메이션 7 : 카드 3) · 배치한 선수의 카드 자리는 비움 · 카드는 슬롯에서 꺼내 놓고 보드로 날아감 · 호버는 카드 자체가 확대.
## v0.8.187: 호버하면 카드가 1.6배로 커지며 옆·아래 카드가 밀려남(아코디언) · 보드 판이 포메이션 영역을 가로·세로 꽉 채움.
## v0.8.188: 공 포물선 궤적 + 그림자 · 슛 거리 비례 기 모으기 · 히트 스톱 · 골 진동.
## v0.8.189: 선수 생성 덱 연출(한 장씩 뒤집어 슬롯으로) · 포지션 글자 제거 · 카드 호버 = 4장(2×2) 크기 2.0배 · 보드 말 호버 확대 · 말 드래그는 원본 노드를 옮김.
## v0.8.190: 포메이션 보드에 중앙선이 걸친 줄 1줄 추가(홈 맨 위 · 어웨이 맨 아래, 중앙선은 그 줄 한가운데) · 그 줄은 카드 배치 불가.
## v0.8.191: 선수 카드 그리드 3열 고정 · 카드가 3열 폭에 맞춰 확대 · 호버한 카드는 2×2 블록(나머지는 블록을 비운 채 남은 칸을 차례대로) · 생성 덱은 포메이션 보드 정중앙.
## v0.8.192: 태클·드리블 성공 순간 경기장이 진행 방향(시작→도착 각도)으로 쓸렸다 돌아오는 방향 진동 · 일반 이동은 더 작게.
## v0.8.193: 선수 생성 전 카드 뒷면·카드 위 이름 라벨 삭제 · 배치하면 그 자리를 없애고 남은 카드를 당겨 빈칸 없이 정렬 · 포메이션 보드 = 자기 진영 7줄 + 중앙선 줄(8줄) — 실제 경기의 중앙선 줄(y 7)에는 선수를 두지 않는다.
## v0.8.178: 대전 설정 '다음' → 능력치 추첨 화면(SetupScreen ROLL_ONLY) → 경기. 재대전은 자동 추첨 후 바로 경기.
## v0.8.173: 경기 종료 → 승부차기(동점) → 결과 화면 → 재대전/타이틀/종료.
##  경기 화면(board_ui)은 그대로 두고 그 바깥의 화면들만 이 셸이 돌린다.
##  FC_SHOT(자동 캡처)·FC_SKIP_TITLE 이 있으면 예전처럼 바로 경기로 들어간다.

const BOARD_SCENE := "res://scenes/main.tscn"

var title: TitleScreen = null
var mode_screen: ModeScreen = null
var howto: HowtoScreen = null
var settings_screen: SettingsScreen = null
var pause_screen: PauseScreen = null
var shootout_screen: ShootoutScreen = null
var result_screen: ResultScreen = null
var ui: Node = null                 # board_ui 인스턴스
var _howto_from := "title"
var _settings_from := "title"

func _ready() -> void:
	Settings.apply()
	title = TitleScreen.new()
	title.name = "TitleScreen"
	add_child(title)
	mode_screen = ModeScreen.new()
	mode_screen.name = "ModeScreen"
	add_child(mode_screen)
	howto = HowtoScreen.new()
	howto.name = "HowtoScreen"
	add_child(howto)
	settings_screen = SettingsScreen.new()
	settings_screen.name = "SettingsScreen"
	add_child(settings_screen)
	pause_screen = PauseScreen.new()
	pause_screen.name = "PauseScreen"
	add_child(pause_screen)
	shootout_screen = ShootoutScreen.new()
	shootout_screen.name = "ShootoutScreen"
	add_child(shootout_screen)
	result_screen = ResultScreen.new()
	result_screen.name = "ResultScreen"
	add_child(result_screen)
	for s: Node in [title, mode_screen, howto, settings_screen, pause_screen, shootout_screen, result_screen]:
		(s as CanvasLayer).process_mode = Node.PROCESS_MODE_ALWAYS

	title.start_pressed.connect(_on_title_start)
	title.howto_pressed.connect(_on_title_howto)
	title.settings_pressed.connect(_on_title_settings)
	title.quit_pressed.connect(_on_quit)
	mode_screen.back_pressed.connect(_on_mode_back)
	mode_screen.next_pressed.connect(_on_mode_next)
	mode_screen.team_pressed.connect(_on_mode_team)        # v0.8.181: 팀 박스 클릭 → 팀 세팅
	mode_screen.team_done.connect(_on_team_done)           # v0.8.182: 양 팀 세팅 완료 → 경기 시작
	howto.back_pressed.connect(_on_howto_back)
	howto.start_pressed.connect(_on_howto_start)
	settings_screen.closed.connect(_on_settings_closed)
	pause_screen.resume_pressed.connect(_resume)
	pause_screen.settings_pressed.connect(_on_pause_settings)
	pause_screen.howto_pressed.connect(_on_pause_howto)
	pause_screen.title_pressed.connect(_on_pause_title)
	shootout_screen.finished.connect(_on_shootout_finished)   # v0.8.173
	result_screen.rematch_pressed.connect(_start_match)       # v0.8.173
	result_screen.title_pressed.connect(_on_result_title)
	result_screen.quit_pressed.connect(_on_quit)

	if OS.get_environment("FC_SHOT") != "" or OS.get_environment("FC_SKIP_TITLE") != "":
		_start_match()
	else:
		_show_title()

func _hide_all() -> void:
	for s: CanvasLayer in [title, mode_screen, howto, settings_screen, pause_screen, shootout_screen, result_screen]:
		s.visible = false
	if mode_screen != null and mode_screen.panel != null:
		mode_screen.panel.visible = false   # v0.8.182: 팀 세팅 패널도 접는다

func _show_title() -> void:
	_hide_all()
	title.open()

func _on_title_start() -> void:
	title.visible = false
	TeamSetupPanel.reset_results()   # v0.8.181: 새 대전 — 팀 세팅 결과 초기화
	mode_screen.open()

func _on_mode_back() -> void:
	mode_screen.visible = false
	if ui != null and is_instance_valid(ui):   # v0.8.181: 팀 세팅 중이던 경기 인스턴스 정리
		ui.queue_free()
		ui = null
	title.open()

func _on_title_howto() -> void:
	title.visible = false
	_howto_from = "title"
	howto.open()

func _on_title_settings() -> void:
	title.visible = false
	_settings_from = "title"
	settings_screen.open()

func _on_howto_back() -> void:
	howto.visible = false
	if _howto_from == "pause":
		pause_screen.open()
	else:
		title.open()

func _on_howto_start() -> void:
	howto.visible = false
	mode_screen.open()

func _on_pause_settings() -> void:
	pause_screen.visible = false
	_settings_from = "pause"
	settings_screen.open()

func _on_pause_howto() -> void:
	pause_screen.visible = false
	_howto_from = "pause"
	howto.open()

func _on_settings_closed() -> void:
	settings_screen.visible = false
	if _settings_from == "pause":
		_open_pause()
	else:
		title.open()

func _on_quit() -> void:
	get_tree().quit()

## ── 팀 세팅 (v0.8.181) ──
## 대전 설정의 팀 박스 클릭 또는 '다음' → 아직 설정하지 않은 팀의 세팅 화면을 연다.
func _on_mode_team(t: int) -> void:
	_open_team_setup(t)

func _on_mode_next() -> void:
	if TeamSetupPanel.both_done():
		if not _start_pending_match():
			_start_match()
		return
	if not TeamSetupPanel.is_done(0):
		_open_team_setup(0)
	elif not TeamSetupPanel.is_done(1):
		_open_team_setup(1)

## 팀 세팅은 대전 설정 화면 안에 펼친다 (화면 이동 없음 · v0.8.182)
func _open_team_setup(t: int) -> void:
	if not _ensure_pending_match():
		return
	_set_ui_pending(true)
	mode_screen.show_team(t, ui)

## 양 팀 세팅이 모두 끝났을 때 (ModeScreen 이 마지막 팀 완료 시 신호)
func _on_team_done(_t: int) -> void:
	if not _start_pending_match():
		_start_match()

## 팀 세팅용 경기 인스턴스 — 아직 경기를 시작하지 않고(SetupScreen.HOLD) 선수 데이터만 준비해 둔다.
func _ensure_pending_match() -> bool:
	if ui != null and is_instance_valid(ui):
		return true
	SetupScreen.HOLD = true
	SetupScreen.ROLL_ONLY = false
	return _instantiate_match()

## 두 팀이 모두 끝났을 때 — 준비해 둔 경기 인스턴스에서 셋업을 마치고 경기를 시작한다.
func _start_pending_match() -> bool:
	if ui == null or not is_instance_valid(ui):
		return false
	var su: Node = ui.get("setup_screen")
	if su == null:
		return false
	_hide_all()
	_set_ui_pending(false)
	su.complete_from_team_setup()
	return true

## 팀 세팅 중에는 경기 화면을 숨기고 입력도 받지 않게 한다.
func _set_ui_pending(pending: bool) -> void:
	if ui == null or not is_instance_valid(ui):
		return
	ui.visible = not pending
	ui.set_process_input(not pending)

## ── 경기 시작 ──
## 재대전·FC_SHOT 등은 능력치를 자동 추첨해 바로 경기한다 (SetupScreen SKIP_SETUP 경로).
func _start_match(_stats_roll := false) -> void:
	SetupScreen.HOLD = false
	SetupScreen.ROLL_ONLY = false
	TeamSetupPanel.reset_results()
	_instantiate_match()

func _instantiate_match() -> bool:
	_hide_all()
	get_tree().paused = false
	if ui != null and is_instance_valid(ui):
		ui.queue_free()
		ui = null
	var ps := load(BOARD_SCENE) as PackedScene
	if ps == null:
		push_error("main.tscn 을 불러오지 못했습니다")
		return false
	ui = ps.instantiate()
	add_child(ui)
	if ui.has_signal("pause_requested"):
		ui.pause_requested.connect(_on_pause_requested)
	if ui.has_signal("match_finished"):
		ui.match_finished.connect(_on_match_finished)        # v0.8.173
	if ui.has_signal("shootout_started_ui"):
		ui.shootout_started_ui.connect(_on_shootout_started)  # v0.8.173
	return true

## ── 일시정지 ──
func _on_pause_requested() -> void:
	if ui == null or not is_instance_valid(ui):
		return
	if pause_screen.visible or shootout_screen.visible or result_screen.visible:
		return
	_open_pause()

func _open_pause() -> void:
	if ui != null and is_instance_valid(ui):
		var tm: Node = ui.get("tm")
		if tm != null:
			var half_txt := "전반" if int(tm.get("half")) == 1 else "후반"
			var sc: Dictionary = tm.get("score")
			pause_screen.set_status("%s %d턴 · A %d : %d B" % [half_txt, int(tm.get("turn_in_half")), int(sc.get(Board.Team.A, 0)), int(sc.get(Board.Team.B, 0))])
	get_tree().paused = true
	pause_screen.open()

func _resume() -> void:
	pause_screen.visible = false
	get_tree().paused = false

func _on_pause_title() -> void:
	pause_screen.visible = false
	get_tree().paused = false
	if ui != null and is_instance_valid(ui):
		ui.queue_free()
		ui = null
	_show_title()

## ── 경기 종료 · 승부차기 · 결과 (v0.8.173) ──
func _team_stat(key: String, team: int) -> int:
	if ui == null or not is_instance_valid(ui) or ui.get("tm") == null:
		return 0
	var tm: Node = ui.tm
	var d: Dictionary = tm.get(key)
	if d == null:
		return 0
	return int(d.get(team, 0))

func _match_info(winner: int, shootout: bool = false, pens_a: int = 0, pens_b: int = 0) -> Dictionary:
	var sa: int = _team_stat("score", Board.Team.A)
	var sb: int = _team_stat("score", Board.Team.B)
	var yellow := { 0: 0, 1: 0 }
	var red := { 0: 0, 1: 0 }
	if ui != null and is_instance_valid(ui) and ui.get("tm") != null:
		for p: Player in ui.tm.players:
			yellow[int(p.team)] += p.yellow_cards
			if p.sent_off:
				red[int(p.team)] += 1
	return {
		"score_a": sa, "score_b": sb, "winner": winner,
		"shootout": shootout, "pens_a": pens_a, "pens_b": pens_b,
		"fouls_a": _team_stat("fouls", Board.Team.A), "fouls_b": _team_stat("fouls", Board.Team.B),
		"yellow_a": yellow[0], "yellow_b": yellow[1], "red_a": red[0], "red_b": red[1],
	}

func _on_match_finished(score_a: int, score_b: int) -> void:
	var w: int = Board.Team.A if score_a > score_b else Board.Team.B
	result_screen.show_result(_match_info(w))

func _on_shootout_started() -> void:
	if ui == null or not is_instance_valid(ui):
		return
	shootout_screen.setup(ui.tm)
	shootout_screen.open()

func _on_shootout_finished(winner: int, pens_a: int, pens_b: int) -> void:
	shootout_screen.visible = false
	result_screen.show_result(_match_info(winner, true, pens_a, pens_b))

func _on_result_title() -> void:
	result_screen.visible = false
	get_tree().paused = false
	if ui != null and is_instance_valid(ui):
		ui.queue_free()
		ui = null
	_show_title()
