extends CanvasLayer
class_name MenuScreen
## v0.8.172: 메뉴 화면 공용 뼈대 — 타이틀 · 대전 설정 · 조작법 · 환경 설정 · 일시정지 · 승부차기 · 결과.
##  검은 남색 바탕 + 금색 테두리 판 + 금색 버튼(선택 강조)의 픽셀 UI 언어를 한 곳에 모은다.

const BG := Color("070b16")
const PANEL := Color("131a30")
const PANEL_BD := Color("2b3046")
const GOLD := Color("f4c43c")
const GOLD_L := Color("ffe996")
const SEL := Color("f8ee4e")
const TEXT := Color("eef0f6")
const DIM := Color("9aa0b8")
const MUTED := Color("7f87a0")
const CREAM := Color("f4f0de")
const BTN := Color("1c2238")
const BTN_HOVER := Color("2b3558")
const INK := Color("141016")

var root: Control = null

## 전체 화면 루트 (마우스 STOP — 뒤 경기 화면으로 클릭이 새지 않게). opacity 1 = 불투명, 0.55 = 경기 위 반투명
func build_root(opacity: float = 1.0) -> Control:
	root = Control.new()
	root.name = "MenuRoot"
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(root)
	var bg := ColorRect.new()
	bg.color = Color(BG.r, BG.g, BG.b, opacity)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(bg)
	return root

func make_panel(border: Color = GOLD, bw: int = 3, pad: int = 18, radius: int = 10) -> PanelContainer:
	var p := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = PANEL
	sb.border_color = border
	sb.set_border_width_all(bw)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = float(pad)
	sb.content_margin_right = float(pad)
	sb.content_margin_top = float(pad)
	sb.content_margin_bottom = float(pad)
	p.add_theme_stylebox_override("panel", sb)
	return p

func make_label(text: String, fs: int, col: Color = TEXT, align: int = HORIZONTAL_ALIGNMENT_LEFT, wrap: bool = false) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", fs)
	l.add_theme_color_override("font_color", col)
	l.horizontal_alignment = align
	# 기본은 줄바꿈 없음 — HBox 안에서 글자가 세로로 쪼그라드는 것 방지 (v0.8.172)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if wrap else TextServer.AUTOWRAP_OFF
	return l

func make_button(text: String, min_size: Vector2 = Vector2(300, 46), gold: bool = false, fs: int = 18) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = min_size
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", fs)
	style_button(b, gold)
	return b

func style_button(b: Button, gold: bool = false) -> void:
	var normal := StyleBoxFlat.new()
	normal.bg_color = GOLD if gold else BTN
	normal.border_color = SEL if gold else GOLD
	normal.set_border_width_all(2)
	normal.set_corner_radius_all(6)
	normal.content_margin_left = 12.0
	normal.content_margin_right = 12.0
	normal.content_margin_top = 6.0
	normal.content_margin_bottom = 6.0
	var hover: StyleBoxFlat = normal.duplicate()
	hover.bg_color = Color("ffe066") if gold else BTN_HOVER
	var pressed: StyleBoxFlat = normal.duplicate()
	pressed.bg_color = Color("e0b02c") if gold else Color("151a2c")
	var disabled: StyleBoxFlat = normal.duplicate()
	disabled.bg_color = Color("141a2a")
	disabled.border_color = Color("3a4058")
	b.add_theme_stylebox_override("normal", normal)
	b.add_theme_stylebox_override("hover", hover)
	b.add_theme_stylebox_override("pressed", pressed)
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	b.add_theme_stylebox_override("disabled", disabled)
	b.add_theme_color_override("font_color", INK if gold else TEXT)
	b.add_theme_color_override("font_hover_color", INK if gold else TEXT)
	b.add_theme_color_override("font_pressed_color", INK if gold else TEXT)
	b.add_theme_color_override("font_disabled_color", Color("5c6788"))

## 화면 상단 머리글 — 작은 길잡이(crumb) + 제목
func make_header(title: String, crumb: String = "") -> VBoxContainer:
	var v := VBoxContainer.new()
	v.name = "Header"
	v.alignment = BoxContainer.ALIGNMENT_BEGIN
	v.add_theme_constant_override("separation", 2)
	if crumb != "":
		v.add_child(make_label(crumb, 13, MUTED))
	v.add_child(make_label(title, 30, GOLD_L))
	return v

## 칩(작은 선택 버튼) — 켜짐 = 금색 바탕
func make_chip(text: String, on: bool, min_w: int = 90, fs: int = 14) -> Button:
	var b := make_button(text, Vector2(min_w, 36), on, fs)
	b.custom_minimum_size = Vector2(min_w, 36)
	return b

func set_chip(b: Button, on: bool) -> void:
	style_button(b, on)

## 이 화면이 지금 떠 있는지 (CanvasLayer 는 is_visible_in_tree 가 없다 — 루트 Control 로 판단)
func _showing() -> bool:
	return visible and root != null and root.is_visible_in_tree()
