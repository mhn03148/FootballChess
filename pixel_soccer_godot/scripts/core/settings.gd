extends Node
## v0.8.172: 환경 설정 — 타이틀 › 환경 설정 화면에서 바꾸고 user://settings.cfg 에 저장한다.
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
		_:
			DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, false)
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
