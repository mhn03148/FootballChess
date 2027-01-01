extends Node
## v0.8.172: 게임 흐름 셸 — 타이틀 → 대전 설정 → (셋업 · 킥오프 · 경기) → 일시정지/환경 설정/조작법.
##  경기 화면(board_ui)은 그대로 두고 그 바깥의 화면들만 이 셸이 돌린다.
##  FC_SHOT(자동 캡처)·FC_SKIP_TITLE 이 있으면 예전처럼 바로 경기로 들어간다.

const BOARD_SCENE := "res://scenes/main.tscn"

var title: TitleScreen = null
var mode_screen: ModeScreen = null
var howto: HowtoScreen = null
var settings_screen: SettingsScreen = null
var pause_screen: PauseScreen = null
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
	for s: Node in [title, mode_screen, howto, settings_screen, pause_screen]:
		(s as CanvasLayer).process_mode = Node.PROCESS_MODE_ALWAYS

	title.start_pressed.connect(_on_title_start)
	title.howto_pressed.connect(_on_title_howto)
	title.settings_pressed.connect(_on_title_settings)
	title.quit_pressed.connect(_on_quit)
	mode_screen.back_pressed.connect(_on_mode_back)
	mode_screen.next_pressed.connect(_start_match)
	howto.back_pressed.connect(_on_howto_back)
	howto.start_pressed.connect(_on_howto_start)
	settings_screen.closed.connect(_on_settings_closed)
	pause_screen.resume_pressed.connect(_resume)
	pause_screen.settings_pressed.connect(_on_pause_settings)
	pause_screen.howto_pressed.connect(_on_pause_howto)
	pause_screen.title_pressed.connect(_on_pause_title)

	if OS.get_environment("FC_SHOT") != "" or OS.get_environment("FC_SKIP_TITLE") != "":
		_start_match()
	else:
		_show_title()

func _hide_all() -> void:
	for s: CanvasLayer in [title, mode_screen, howto, settings_screen, pause_screen]:
		s.visible = false

func _show_title() -> void:
	_hide_all()
	title.open()

func _on_title_start() -> void:
	title.visible = false
	mode_screen.open()

func _on_mode_back() -> void:
	mode_screen.visible = false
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

## ── 경기 시작 ──
func _start_match() -> void:
	_hide_all()
	get_tree().paused = false
	if ui != null and is_instance_valid(ui):
		ui.queue_free()
		ui = null
	var ps := load(BOARD_SCENE) as PackedScene
	if ps == null:
		push_error("main.tscn 을 불러오지 못했습니다")
		return
	ui = ps.instantiate()
	add_child(ui)
	if ui.has_signal("pause_requested"):
		ui.pause_requested.connect(_on_pause_requested)

## ── 일시정지 ──
func _on_pause_requested() -> void:
	if ui == null or not is_instance_valid(ui):
		return
	if pause_screen.visible:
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
