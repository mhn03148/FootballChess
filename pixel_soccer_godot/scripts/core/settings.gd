extends Node
## v0.8.172: 환경 설정 — 타이틀 › 환경 설정 화면에서 바꾸고 user://settings.cfg 에 저장한다.
## v0.8.175: 시작 화면 창 크기 = 경기 화면(board_ui)과 같은 크기 (fit_window_to_board)
##  · 볼륨 3종(마스터·효과음·음악) · 애니메이션 속도(1×·2×·즉시) · 화면 모드(창·전체 화면·테두리 없음) · 판정 주사위 연출
##  · 값이 바뀌면 changed 발신 → 화면·앱이 즉시 적용한다.

signal changed

const PATH := "user://settings.cfg"

const SPEEDS := ["1×", "2×", "즉시"]
const DISPLAYS := ["창", "전체 화면", "테두리 없음"]
const DICE_ANIMS := ["굴림 보여주기", "결과만"]

var vol := 80           # 마스터 볼륨 0~100
var sfx := 80           # 효과음 0~100
var bgm := 60           # 음악 0~100
var speed := "1×"       # 애니메이션 속도
var display := "창"     # 화면 모드
var dice_anim := "굴림 보여주기"

func _ready() -> void:
	load_settings()

func reset_defaults() -> void:
	vol = 80
	sfx = 80
	bgm = 60
	speed = "1×"
	display = "창"
	dice_anim = "굴림 보여주기"
	apply()

func load_settings() -> void:
	var cf := ConfigFile.new()
	if cf.load(PATH) != OK:
		return
	vol = clampi(int(cf.get_value("audio", "vol", vol)), 0, 100)
	sfx = clampi(int(cf.get_value("audio", "sfx", sfx)), 0, 100)
	bgm = clampi(int(cf.get_value("audio", "bgm", bgm)), 0, 100)
	var sp := str(cf.get_value("view", "speed", speed))
	if SPEEDS.has(sp):
		speed = sp
	var dp := str(cf.get_value("view", "display", display))
	if DISPLAYS.has(dp):
		display = dp
	var da := str(cf.get_value("view", "dice_anim", dice_anim))
	if DICE_ANIMS.has(da):
		dice_anim = da

func save_settings() -> void:
	var cf := ConfigFile.new()
	cf.set_value("audio", "vol", vol)
	cf.set_value("audio", "sfx", sfx)
	cf.set_value("audio", "bgm", bgm)
	cf.set_value("view", "speed", speed)
	cf.set_value("view", "display", display)
	cf.set_value("view", "dice_anim", dice_anim)
	cf.save(PATH)

## 애니메이션 속도 → 배율 (보통 1× / 빠르게 2× / 즉시 4×)
func speed_scale() -> float:
	if speed == "즉시":
		return 4.0
	if speed == "2×":
		return 2.0
	return 1.0

## 주사위 굴림 연출을 건너뛰고 결과만 보여줄지
func dice_result_only() -> bool:
	return dice_anim == "결과만"

## 설정을 실제로 적용한다 (시간 배율 · 볼륨 · 화면 모드)
func apply() -> void:
	Engine.time_scale = speed_scale()
	_apply_audio()
	_apply_display()
	changed.emit()

func _apply_audio() -> void:
	var names := ["Master", "SFX", "BGM"]
	var vals := [vol, sfx, bgm]
	for i: int in names.size():
		var idx: int = AudioServer.get_bus_index(names[i])
		if idx < 0:
			continue
		var v: float = float(vals[i]) / 100.0
		AudioServer.set_bus_mute(idx, v <= 0.001)
		AudioServer.set_bus_volume_db(idx, linear_to_db(maxf(v, 0.001)))

## v0.8.175: 경기 화면(board_ui)과 같은 창 크기 — board_ui._ready 와 같은 규칙
##  (화면 높이의 80%, 가로:세로 = 6:5, 폭은 화면 폭의 85% 이하)
## v0.8.183: 창을 더 크게 — 화면 높이의 90% · 가로세로 1.3 : 1 (폭은 화면 폭의 92% 까지)
func board_window_size(scr: Vector2i) -> Vector2i:
	var wh: int = int(scr.y * 0.9)
	var ww: int = int(wh * 1.3)
	if ww > int(scr.x * 0.92):
		ww = int(scr.x * 0.92)
		wh = int(ww / 1.3)
	return Vector2i(maxi(ww, 1), maxi(wh, 1))

## v0.8.175: 시작 화면도 경기 화면과 같은 크기로 — 창을 그 크기로 맞추고 화면 가용 영역 안에 가둬 가운데 놓는다
func fit_window_to_board() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var w := get_window()
	if w == null:
		return
	var scr: Vector2i = DisplayServer.screen_get_size(DisplayServer.window_get_current_screen())
	w.size = board_window_size(scr)
	var ur: Rect2i = DisplayServer.screen_get_usable_rect(w.current_screen)
	w.size = w.size.min(Vector2i(ur.size))
	w.position = ur.position + Vector2i(maxi((ur.size.x - w.size.x) / 2, 0), maxi((ur.size.y - w.size.y) / 2, 0))

func _apply_display() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var w := get_window()
	if w == null:
		return
	match display:
		"전체 화면":
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
		"테두리 없음":
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
			DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, true)
			fit_window_to_board()   # v0.8.175: 창 모드와 같은 크기
		_:
			DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, false)
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
			fit_window_to_board()   # v0.8.175: 시작 화면도 경기 화면과 같은 창 크기
