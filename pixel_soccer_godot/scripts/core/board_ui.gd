extends Node2D
## 그리드 UI 씬 — 보드 렌더링 + 클릭 이동 + 판정 연출 (v0.2)
## 코어 로직(TurnMachine/Rules)을 화면에 붙이는 레이어. 로직 자체는 건드리지 않는다.

signal pause_requested   # v0.8.172: Esc — 바깥 셸(app.gd)이 일시정지 화면을 연다
signal match_finished(score_a: int, score_b: int)   # v0.8.173: 정규 시간 종료 → 셸이 결과 화면을 연다
signal shootout_started_ui()                        # v0.8.173: 정규 시간 동점 → 셸이 승부차기 화면을 연다

const CELL := 60            # 칸 픽셀 크기 (픽셀 도트 스타일) — v0.3.7: 1280x720 창에 여유 있게 맞춤
const ORIGIN := Vector2(60, 50)


class DonutRing extends Node2D:
	## 골대 도넛 — 주황 과녁(바깥 링 + 안쪽 도넛 + 중심점), 슛 가능 표시 (v0.8.107 → v0.8.124 주황·이중 도넛)
	func _draw() -> void:
		var col := Color(1.0, 0.58, 0.16, 0.96)
		draw_arc(Vector2(0.0, 1.5), 20.0, 0.0, TAU, 48, Color(0.0, 0.0, 0.0, 0.35), 7.5, true)  # 어두운 받침
		draw_arc(Vector2.ZERO, 20.0, 0.0, TAU, 48, col, 6.0, true)        # 바깥 링
		draw_arc(Vector2.ZERO, 11.5, 0.0, TAU, 36, Color(col, 0.70), 3.0, true)  # 안쪽 도넛 (과녁)
		draw_circle(Vector2.ZERO, 3.0, col)                               # 중심점

class EyeChipGrid extends Control:
	## 머리 위 성공 조건 주사위 배지 — 게임 HUD 태그처럼: 어두운 판 + 상태 색 테두리 + 말을 가리키는 꼬리 (v0.8.120)
	## v0.8.117 칸 그리드 추가 · v0.8.118 대비 개선(검정 숫자·그림자) · v0.8.120 판/테두리/꼬리 디자인
	var eyes: Array = []
	var col: Color = Color(0.45, 0.96, 0.55, 1.0)   # 상태 색 — 초록(내 굴림) / 빨강(상대 굴림)
	var chip: float = 18.0
	var gap: float = 2.0
	var compact: bool = false        # v0.8.121: 요약 캡슐(범위 표기) 모드 — 대상이 여럿일 때 겹침 방지
	var range_text: String = ""      # 예: "1~7" / "6"
	var auto_text: String = ""       # v0.8.138: 1 vs 10 특례 — 주사위 없이 확정(예: "무조건 성공")
	var rolls: int = 1               # v0.8.163: 성공에 필요한 연속 굴림 횟수 — 2면 "×2" 표식 (두 번 연속 성공)
	const PER_ROW := 5
	const TAG_FONT := 13             # v0.8.163: "×2" 표식 글자 크기
	const TAG_GAP := 5.0
	const PAD := 3.0          # 판 안쪽 여백
	const TAIL_H := 5.0       # 말 머리를 가리키는 꼬리 높이
	const TAIL_W := 12.0
	const FONT_SIZE := 14
	const DIGIT_COL := Color(0.05, 0.06, 0.08, 1.0)
	const PLATE_BG := Color(0.055, 0.065, 0.085, 0.93)
	const CAP_H := 22.0               # 요약 캡슐 높이 (v0.8.121)
	const CAP_TAIL_H := 4.0
	const CAP_FONT := 13
	const CAP_PAD_X := 8.0
	func row_count() -> int:
		return int(ceil(float(eyes.size()) / float(PER_ROW)))
	func col_count() -> int:
		return mini(eyes.size(), PER_ROW)
	func label_text() -> String:
		var base: String = auto_text if auto_text != "" else range_text   # v0.8.138
		if rolls > 1:
			base += " ×%d" % rolls   # v0.8.163: 두 번 연속 성공 표식
		return base
	func tag_text() -> String:
		return ("×%d" % rolls) if rolls > 1 else ""
	func tag_width() -> float:
		if rolls <= 1:
			return 0.0
		var f: Font = ThemeDB.fallback_font
		return f.get_string_size(tag_text(), HORIZONTAL_ALIGNMENT_LEFT, -1, TAG_FONT).x + TAG_GAP
	func total_size() -> Vector2:
		if compact or auto_text != "":
			var f: Font = ThemeDB.fallback_font
			var tw: float = f.get_string_size(label_text(), HORIZONTAL_ALIGNMENT_LEFT, -1, CAP_FONT).x
			return Vector2(maxf(36.0, ceilf(tw) + CAP_PAD_X * 2.0), CAP_H + CAP_TAIL_H)
		var cols: int = col_count()
		var rows: int = row_count()
		return Vector2(cols * chip + (cols - 1) * gap + PAD * 2.0 + tag_width(),
			rows * chip + (rows - 1) * gap + PAD * 2.0 + TAIL_H)
	func _draw() -> void:
		if compact or auto_text != "":
			_draw_compact()
			return
		_draw_full()
	func _draw_compact() -> void:
		## v0.8.121: 요약 캡슐 — 범위 표기("1~7")만 있어 폭 36~52px, 60px 칸 안에 들어간다
		var font: Font = ThemeDB.fallback_font
		var gs: Vector2 = total_size()
		var ph: float = CAP_H
		var plate := Rect2(Vector2.ZERO, Vector2(gs.x, ph))
		var sh := StyleBoxFlat.new()
		sh.bg_color = Color(0.0, 0.0, 0.0, 0.45)
		sh.set_corner_radius_all(6)
		sh.anti_aliasing = true
		draw_style_box(sh, Rect2(plate.position + Vector2(2, 3), plate.size))
		var cx: float = gs.x * 0.5
		draw_colored_polygon(PackedVector2Array([Vector2(cx - 6.0, ph - 2.0), Vector2(cx + 6.0, ph - 2.0), Vector2(cx, gs.y)]), PLATE_BG)
		var sb := StyleBoxFlat.new()
		sb.bg_color = PLATE_BG
		sb.border_color = col
		sb.set_border_width_all(2)
		sb.set_corner_radius_all(6)
		sb.anti_aliasing = true
		draw_style_box(sb, plate)
		draw_polyline(PackedVector2Array([Vector2(cx - 7.0, ph), Vector2(cx, gs.y - 1.0), Vector2(cx + 7.0, ph)]), col, 2.0)
		var ltxt: String = label_text()
		var ts: Vector2 = font.get_string_size(ltxt, HORIZONTAL_ALIGNMENT_LEFT, -1, CAP_FONT)
		draw_string(font, Vector2((gs.x - ts.x) * 0.5, ph * 0.5 + 4.5), ltxt,
			HORIZONTAL_ALIGNMENT_LEFT, -1, CAP_FONT, col.lightened(0.30))
	func _draw_full() -> void:
		var font: Font = ThemeDB.fallback_font
		var gs: Vector2 = total_size()
		var plate := Rect2(Vector2.ZERO, Vector2(gs.x, gs.y - TAIL_H))
		# 픽셀 스타일 단단한 그림자 — 잔디·말 위에서 판을 띄운다
		draw_rect(Rect2(plate.position + Vector2(2, 3), plate.size), Color(0.0, 0.0, 0.0, 0.45))
		# 판 + 상태 색 테두리
		draw_rect(plate, PLATE_BG)
		draw_rect(plate, col, false, 2.0)
		# 꼬리 — 판 아래 중앙에서 말 머리 쪽으로 내려오는 삼각형
		var cx: float = gs.x * 0.5
		var tl := Vector2(cx - TAIL_W * 0.5, plate.end.y - 1.0)
		var tr := Vector2(cx + TAIL_W * 0.5, plate.end.y - 1.0)
		var tip := Vector2(cx, gs.y)
		draw_colored_polygon(PackedVector2Array([tl, tr, tip]), PLATE_BG)
		draw_polyline(PackedVector2Array([tl + Vector2(-1.0, 1.0), tip + Vector2(0.0, -1.0), tr + Vector2(1.0, 1.0)]), col, 2.0)
		# 눈 칸 — 밝은 상태 색 칸 + 검정 숫자
		for i: int in eyes.size():
			var px: float = PAD + float(i % PER_ROW) * (chip + gap)
			var py: float = PAD + float(i / PER_ROW) * (chip + gap)
			var r := Rect2(Vector2(px, py), Vector2(chip, chip))
			draw_rect(r, col)
			draw_rect(r.grow(-0.5), Color(0.0, 0.0, 0.0, 0.30), false, 1.0)
			var txt: String = str(eyes[i])
			var ts: Vector2 = font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE)
			draw_string(font, Vector2(px + (chip - ts.x) * 0.5, py + chip * 0.5 + 5.0), txt,
				HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, DIGIT_COL)
		# v0.8.163: 연속 굴림 표식 — 같은 범위의 눈을 rolls 번 연속 내야 성공 (예: 두 번 연속 → ×2)
		if rolls > 1:
			var ttxt: String = tag_text()
			var tsz: Vector2 = font.get_string_size(ttxt, HORIZONTAL_ALIGNMENT_LEFT, -1, TAG_FONT)
			var tx2: float = plate.position.x + plate.size.x - PAD - tsz.x
			var ty2: float = plate.position.y + plate.size.y * 0.5 + TAG_FONT * 0.36
			draw_string(font, Vector2(tx2, ty2), ttxt, HORIZONTAL_ALIGNMENT_LEFT, -1, TAG_FONT, col.lightened(0.28))

class ShotPreview extends Node2D:
	## 슛 경로 프리뷰 — 반투명 타일 + 점선 그리드 + 하스스톤식 점선 화살표 (v0.8.107)
	var cells: Array = []      # 중간 칸 + 도착 칸 (Vector2i)
	var from_pt := Vector2.ZERO
	var cell_size := 60.0
	var col := Color(1.0, 0.58, 0.16)   # v0.8.124: 도넛과 같은 주황 · 패스 경로는 초록으로 지정 (v0.8.125)
	func _draw() -> void:
		for c: Vector2i in cells:
			var tl := Vector2(c.x * cell_size + 3.0, c.y * cell_size + 3.0)
			var sz := cell_size - 6.0
			draw_rect(Rect2(tl, Vector2(sz, sz)), Color(col, 0.16), true)
			var q1 := tl
			var q2 := tl + Vector2(sz, 0)
			var q3 := tl + Vector2(sz, sz)
			var q4 := tl + Vector2(0, sz)
			draw_dashed_line(q1, q2, Color(col, 0.85), 2.0, 6.0)
			draw_dashed_line(q2, q3, Color(col, 0.85), 2.0, 6.0)
			draw_dashed_line(q3, q4, Color(col, 0.85), 2.0, 6.0)
			draw_dashed_line(q4, q1, Color(col, 0.85), 2.0, 6.0)
		var pts: Array = [from_pt]
		for c: Vector2i in cells:
			pts.append(Vector2(c.x * cell_size + cell_size / 2.0, c.y * cell_size + cell_size / 2.0))
		for i: int in range(1, pts.size()):
			draw_dashed_line(pts[i - 1], pts[i], col, 3.5, 7.0)
		if pts.size() >= 2:
			var tail: Vector2 = pts[pts.size() - 2]
			var tip: Vector2 = pts[pts.size() - 1]
			var dir := (tip - tail).normalized()
			if dir.length() > 0.01:
				var perp := Vector2(-dir.y, dir.x)
				var tri := PackedVector2Array([tip, tip - dir * 16.0 + perp * 9.0, tip - dir * 16.0 - perp * 9.0])
				draw_colored_polygon(tri, col)

class EmoteBubble extends Node2D:
	## 선수 머리 위 감정 이모트 말풍선 (v0.8.130) — 어두운 판 + 감정색 테두리 + 꼬리 + 도형 기호(폰트 의존 없음)
	var kind: String = "star"     # star / anger / sweat / heart / dots / x
	var col: Color = Color(1.0, 0.86, 0.3)
	const PLATE := Color(0.065, 0.075, 0.10, 0.95)
	func _draw() -> void:
		var sb := StyleBoxFlat.new()
		sb.bg_color = PLATE
		sb.border_color = col
		sb.set_border_width_all(2)
		sb.set_corner_radius_all(7)
		draw_style_box(sb, Rect2(-13, -14, 26, 24))
		draw_colored_polygon(PackedVector2Array([Vector2(-5, 8), Vector2(0, 15), Vector2(5, 8)]), PLATE)
		draw_polyline(PackedVector2Array([Vector2(-5, 8), Vector2(0, 15), Vector2(5, 8)]), col, 2.0, true)
		match kind:
			"star":
				var pts := PackedVector2Array()
				for i: int in 10:
					var r: float = 8.2 if i % 2 == 0 else 3.5
					var ang: float = -PI / 2.0 + float(i) * PI / 5.0
					pts.append(Vector2(cos(ang), sin(ang) - 0.10) * r)
				draw_colored_polygon(pts, col)
			"anger":
				for sx: float in [-5.0, 4.0]:
					draw_rect(Rect2(sx - 1.6, -9.0, 3.2, 9.0), col)
					draw_circle(Vector2(sx, 5.4), 2.1, col)
			"sweat":
				draw_circle(Vector2(0, 2.6), 5.2, col)
				draw_colored_polygon(PackedVector2Array([Vector2(0, -9.0), Vector2(-4.6, 1.5), Vector2(4.6, 1.5)]), col)
			"heart":
				draw_circle(Vector2(-3.6, -2.0), 4.4, col)
				draw_circle(Vector2(3.6, -2.0), 4.4, col)
				draw_colored_polygon(PackedVector2Array([Vector2(-7.3, 0.6), Vector2(7.3, 0.6), Vector2(0, 8.2)]), col)
			"dots":
				for sx2: float in [-6.5, 0.0, 6.5]:
					draw_circle(Vector2(sx2, -1.5), 2.2, col)
			"x":
				draw_line(Vector2(-6, -7.5), Vector2(6, 4.5), col, 3.0, true)
				draw_line(Vector2(6, -7.5), Vector2(-6, 4.5), col, 3.0, true)

## v0.8.188: 슛 기 모으기 고리 — 바깥에서 안으로 조여들며 금빛이 짙어진다
class ChargeRing extends Node2D:
	var dur := 0.5
	var t := 0.0
	func _ready() -> void:
		z_index = 39
	func _process(delta: float) -> void:
		t += delta
		queue_redraw()
		if t >= dur:
			queue_free()
	func _draw() -> void:
		var k: float = clampf(t / maxf(dur, 0.01), 0.0, 1.0)
		var r: float = lerpf(76.0, 18.0, k)
		for i: int in 3:
			draw_arc(Vector2.ZERO, r + float(i) * 3.0, 0.0, TAU, 32, Color(1.0, 0.86, 0.35, (0.3 + 0.6 * k) * (1.0 - 0.28 * float(i))), 3.2 - float(i) * 0.7)
		draw_circle(Vector2.ZERO, 4.0 + 6.0 * k, Color(1.0, 0.95, 0.62, 0.3 + 0.45 * k))

class CardBurst extends Node2D:
	## v0.8.144: 능력 카드 발동 버스트 — 확장하는 고리 두 겹 + 중심 섬광 (카드 색)
	var col: Color = Color(1.0, 0.86, 0.35)
	func _draw() -> void:
		draw_circle(Vector2.ZERO, 26.0, Color(col.r, col.g, col.b, 0.28))
		draw_arc(Vector2.ZERO, 58.0, 0.0, TAU, 48, Color(col.r, col.g, col.b, 0.95), 7.0, true)
		draw_arc(Vector2.ZERO, 34.0, 0.0, TAU, 36, Color(col.r, col.g, col.b, 0.55), 4.0, true)

class CardGlow extends Control:
	## v0.8.145: 사용 가능 카드의 '테두리 위를 빛이 흐르는' 표시 — 카드 전체를 밝히지 않고 테두리만.
	## 아래쪽 둘레를 일정 간격으로 샘플해 두고, 그 위를 밝은 꼬리(빛)가 한 바퀴씩 돈다.
	var radius: float = 14.0
	var line_w: float = 4.0
	var col: Color = Color(1.0, 0.92, 0.60)
	var hot: Color = Color(1.0, 0.99, 0.92)   # 빛의 머리 — 거의 흰색이라 금 테두리 위에서도 또렷하다
	var trail_px: float = 200.0   # 빛 꼬리 길이 (테두리 둘레 px)
	var speed_px: float = 560.0   # 빛이 도는 속도 (px/초) — 한 바퀴 약 2초
	var anim_t: float = 0.0
	var _pts: PackedVector2Array = PackedVector2Array()
	var _step_px: float = 2.0
	var _base: StyleBoxFlat = null

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		_base = StyleBoxFlat.new()
		_base.bg_color = Color(0, 0, 0, 0)
		_base.border_color = Color(col.r, col.g, col.b, 0.18)
		_base.set_border_width_all(int(line_w))
		_base.set_corner_radius_all(int(radius))
		_build_points()

	func _process(delta: float) -> void:
		anim_t += delta
		queue_redraw()

	func _build_points() -> void:
		var w: float = size.x
		var h: float = size.y
		var rr: float = radius
		var dense: Array = []
		_add_line(dense, Vector2(rr, 0.0), Vector2(w - rr, 0.0))
		_add_arc(dense, Vector2(w - rr, rr), rr, -PI * 0.5, 0.0)
		_add_line(dense, Vector2(w, rr), Vector2(w, h - rr))
		_add_arc(dense, Vector2(w - rr, h - rr), rr, 0.0, PI * 0.5)
		_add_line(dense, Vector2(w - rr, h), Vector2(rr, h))
		_add_arc(dense, Vector2(rr, h - rr), rr, PI * 0.5, PI)
		_add_line(dense, Vector2(0.0, h - rr), Vector2(0.0, rr))
		_add_arc(dense, Vector2(rr, rr), rr, PI, PI * 1.5)
		_pts = PackedVector2Array(dense)

	func _add_line(dense: Array, a: Vector2, b: Vector2) -> void:
		var n: int = maxi(1, int(ceil(a.distance_to(b) / _step_px)))
		for i: int in n:
			dense.append(a.lerp(b, float(i) / float(n)))

	func _add_arc(dense: Array, c: Vector2, rad: float, a0: float, a1: float) -> void:
		var n: int = maxi(2, int(ceil(rad * absf(a1 - a0) / _step_px)))
		for i: int in n:
			var ang: float = a0 + (a1 - a0) * float(i) / float(n)
			dense.append(c + Vector2(cos(ang), sin(ang)) * rad)

	func _draw() -> void:
		if _base != null:
			draw_style_box(_base, Rect2(Vector2.ZERO, size))   # 은은한 기본 테두리
		var n: int = _pts.size()
		if n < 8:
			return
		var per_px: float = float(n) * _step_px
		var hi: int = int(fposmod(anim_t * speed_px, per_px) / _step_px) % n
		var trail_n: int = mini(n - 1, int(trail_px / _step_px))
		var prev: Vector2 = _pts[hi]
		for k: int in range(1, trail_n + 1):
			var idx: int = (hi - k + n) % n
			var cur: Vector2 = _pts[idx]
			var f: float = 1.0 - float(k) / float(trail_n)
			var a: float = pow(f, 1.7)
			# 바깥 번짐 → 가운데 밝은 줄, 머리로 갈수록 흰빛
			draw_line(prev, cur, Color(col.r, col.g, col.b, a * 0.30), line_w * 2.4, true)
			var c2: Color = col.lerp(hot, clampf(f * 1.4 - 0.2, 0.0, 1.0))
			draw_line(prev, cur, Color(c2.r, c2.g, c2.b, a), line_w * (0.7 + 0.5 * f), true)
			if k <= 7:
				draw_circle(cur, line_w * 0.95 * f, Color(hot.r, hot.g, hot.b, a))
			prev = cur

class CardBack extends Control:
	## v0.8.167/168: 능력 카드 뒷면 — 홈(A·빨강)/원정(B·파랑) 팀 컬러별 디자인 (덱 더미·뽑기 연출 공용)
	var tone: float = 1.0   # 1.0 = 맨 위 카드 / 0.6~0.8 = 아래 더미
	var team: int = 0       # 0 = 홈(A팀·빨강) / 1 = 원정(B팀·파랑)
	func _draw() -> void:
		var w: float = size.x
		var h: float = size.y
		var r: int = maxi(3, int(round(w * 0.11)))
		var home: bool = team == Board.Team.A
		var gold := Color(1.0, 0.84, 0.35) if home else Color(0.82, 0.90, 1.0)
		var bg_c := Color(0.30, 0.07, 0.09) if home else Color(0.06, 0.12, 0.32)
		var emb_c := Color(0.48, 0.12, 0.15) if home else Color(0.12, 0.22, 0.50)
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(bg_c.r * tone, bg_c.g * tone, bg_c.b * tone)
		sb.border_color = Color(gold.r * tone, gold.g * tone, gold.b * tone, 1.0)
		sb.set_border_width_all(maxi(2, int(round(w * 0.034))))
		sb.set_corner_radius_all(r)
		draw_style_box(sb, Rect2(Vector2.ZERO, size))
		# 안쪽 얇은 금선
		var sb2 := StyleBoxFlat.new()
		sb2.bg_color = Color(0, 0, 0, 0)
		sb2.border_color = Color(gold.r, gold.g, gold.b, 0.5 * tone)
		sb2.set_border_width_all(1)
		sb2.set_corner_radius_all(int(round(r * 0.6)))
		var ins: float = w * 0.13
		draw_style_box(sb2, Rect2(Vector2(ins, ins), size - Vector2(ins, ins) * 2.0))
		# 가운데 다이아 엠블럼 + 홈(H)/원정(A) 글자
		var c := size * 0.5
		var dr: float = minf(w, h) * 0.30
		var pts := PackedVector2Array([c + Vector2(0, -dr), c + Vector2(dr * 0.76, 0), c + Vector2(0, dr), c + Vector2(-dr * 0.76, 0)])
		draw_colored_polygon(pts, Color(emb_c.r * tone, emb_c.g * tone, emb_c.b * tone))
		var outline := pts.duplicate()
		outline.append(pts[0])
		draw_polyline(outline, Color(gold.r, gold.g, gold.b, 0.95 * tone), maxf(1.0, w * 0.03), true)
		var f: Font = ThemeDB.fallback_font
		var fs: int = maxi(8, int(round(w * 0.27)))
		var txt: String = "H" if home else "A"
		var ts: Vector2 = f.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs)
		draw_string(f, c + Vector2(-ts.x * 0.5, ts.y * 0.34), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(gold.r, gold.g, gold.b, 0.98 * tone))
		# 모서리 장식 점
		var dot: float = maxf(1.2, w * 0.026)
		for sx: float in [-1.0, 1.0]:
			for sy: float in [-1.0, 1.0]:
				draw_circle(c + Vector2(sx * w * 0.31, sy * h * 0.35), dot, Color(gold.r, gold.g, gold.b, 0.6 * tone))
		# 위아래 띠
		draw_rect(Rect2(Vector2(w * 0.28, h * 0.07), Vector2(w * 0.44, maxf(2.0, h * 0.018))), Color(gold.r, gold.g, gold.b, 0.5 * tone))
		draw_rect(Rect2(Vector2(w * 0.28, h * 0.92), Vector2(w * 0.44, maxf(2.0, h * 0.018))), Color(gold.r, gold.g, gold.b, 0.5 * tone))

class TurnBar extends Control:
	## v0.8.147: 방송 그래픽풍 하프 진행 바 — 지난 턴만큼 채워지고 20칸 눈금이 그어져 있다
	var ratio: float = 0.0
	var segments: int = 20
	var col: Color = Color(1.0, 0.84, 0.35)
	func _draw() -> void:
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.15, 0.17, 0.22)
		sb.set_corner_radius_all(4)
		draw_style_box(sb, Rect2(Vector2.ZERO, size))
		if ratio > 0.0:
			var fb := StyleBoxFlat.new()
			fb.bg_color = col
			fb.set_corner_radius_all(4)
			draw_style_box(fb, Rect2(0, 0, maxf(8.0, size.x * clampf(ratio, 0.0, 1.0)), size.y))
		for i in range(1, segments):
			var x: float = size.x * float(i) / float(segments)
			draw_line(Vector2(x, 0), Vector2(x, size.y), Color(0.05, 0.06, 0.08, 0.85), 1.0)

var tm: TurnMachine
var board: Board
var piece_nodes := {}       # Player.id -> Node2D (말)
var ball_marker: Node2D
var ball_node: Node2D
var _ball_spr: Sprite2D
var _ball_shadow: Polygon2D = null     # v0.8.188: 공 그림자 — 포물선 높이를 보여 준다
var _pending_shot_charge := 0.0        # v0.8.188: 이번 슛의 기 모으기 시간(초) — 첫 비행이 가져간다
var _pending_shot_arc := 0.0           # v0.8.188: 이번 슛의 포물선 높이(px)
var _hitstopping := false              # v0.8.188: 히트 스톱 중복 방지
var _tremor_tween: Tween = null        # v0.8.188: 화면 진동(골 순간)
var _tremor_home := Vector2.ZERO
var _ball_texs: Array = []
var _ball_frame: int = 0
var _marker_spr: Sprite2D
var selection_ring: Node2D
var opp_ring: Node2D   # 상대 핀 테두리 — 내 선택 링(노랑)과 다른 청록 (v0.8.107)
var hint_root: Node2D
var _board_root: Node2D          # v0.8.139: 보드 판 루트 — 하프타임 180° 회전 연출용
var _pieces_root: Node2D         # v0.8.139: 말 루트 — 하프타임 180° 회전 연출용
var view_flip: bool = false      # v0.8.139: 후반 화면 180° 회전 — 내 팀(A)이 늘 화면 아래에서 공격
var half_cine: bool = false      # v0.8.139: 하프타임 연출 재생 중 — 입력 잠금
var hint_nodes: Dictionary = {}
var contact_eye_nodes: Dictionary = {}   # Player.id -> EyeChipGrid — 접촉 대상 머리 위 성공 조건 주사위 눈 배지 (v0.8.116/117)
var contact_targets: Array = []          # 이번 선택에서 태클·드리블 대상이 되는 상대들 (v0.8.121)
var eye_list: Array = []                 # 현재 표시 중인 눈 배지 대상 [{p, a, d}] — 접촉 또는 슛 경로 수비수 (v0.8.124)
var _shot_hint_cells: Array[Vector2i] = []   # 슛 경로 프리뷰가 추가한 코너 브래킷 셀 (v0.8.124)
var _pass_path_nodes: Array = []         # 패스 모드 경로 점선 표시 노드들 (v0.8.125)
var _shot_eyes_on := false               # 슛 경로 눈 배지 표시 중 여부 (v0.8.124)
var _contact_hint_cells: Array[Vector2i] = []   # v0.8.170: 접촉(드리블·태클) 대상 코너 브래킷 셀 — 슛 경로 표시 중 숨김용
var _contact_marks_hidden := false              # v0.8.170: 슛 경로 표시 때문에 접촉 안내를 숨겨 둔 상태
var _hidden_contact_cells: Array[Vector2i] = [] # v0.8.170: 숨길 때의 접촉 브래킷 셀 스냅샷 — 닫으면 그대로 복원
var _contact_hover_id: int = -1          # 마우스가 올라가 있는 대상 id — 이 대상만 주사위 배지로 확대
var pass_mode := false
var _gk_pass_eye: int = 0   # v0.8.176: 이번 턴 골키퍼 패스 주사위 눈 (0 = 아직 안 굴림 — 턴마다 한 번만)
var swapping := false
var resolving := false
var ball_flying := false
var card_overlay: Node2D
var scoreboard_root: Node2D
var score_a_lbl: Label
var score_b_lbl: Label
var turn_ind_a: ColorRect
var turn_ind_b: ColorRect
var clock_lbl: Label
var dice_overlay: Node2D
var dice_num: Label
var dice_overlay2: Node2D    # v0.8.164: 두 번째 주사위 — 두 번 연속 굴림을 하나씩 차례로 연출
var dice_num2: Label
var _dice_team: int = Board.Team.A   # v0.8.151: 지금 굴리는 주사위의 팀 — 그 팀 유니폼 색으로 칠한다 (A 빨강 / B 파랑)
var dice_animating := false
var _dice_gen: int = 0        # v0.8.165: 주사위 모션 세대 — 새 굴림이 시작되면 이전 트윈·콜백은 무시
var _dice_tween: Tween = null
const DICE_SIDE_DX := 42.0    # v0.8.165: 주사위를 대결하는 선수 오른쪽에 띄우는 거리(px)
var kickoff_mode := false
var pass_cells: Dictionary = {}
var selected_player: Player = null
var info_label: Label
var _status_panel: Panel          # v0.8.137: 점수판 아래 얇은 상태줄 판
var minimap: Control              # v0.8.137: 미니맵 (칸마다 선수 칩 ATK|DEF)
var _rec_panel: PanelContainer    # v0.8.137: 경기 기록 창 (상태줄 아래로 이동)
var _turn_strip: Panel            # v0.8.147: 점수판 아래 방송 스코어버그풍 턴 표시 ([1H] 12' · 턴 3/20 · 진행 바)
var _turn_badge: Panel
var _turn_badge_lbl: Label
var _turn_min_lbl: Label
var _turn_bar: TurnBar = null
var _turn_lbl: Label
var _deck_root: Control            # v0.8.167: 능력 카드 덱 위젯 (미니맵 아래)
var _deck_card: Control            # v0.8.167: 덱 맨 위 카드 뒷면
var _deck_count_lbl: Label         # v0.8.167: 덱 남은 장수
var _deck_seen: CardDeck = null    # v0.8.167: 신규 덱 감지용
var _deck_backs: Array = []        # v0.8.168: 덱 뒷면 노드들 (팀 컬러 일괄 갱신용)
var _draw_pending: int = 0         # v0.8.168: 뽑기 모션 중 손패에 아직 안 넣은 카드 수 (미리 보이지 않게)
var _hand_seen: Dictionary = { Board.Team.A: 0, Board.Team.B: 0 }   # v0.8.167: 팀별 마지막 손패 장수
var _card_sq_a: Array = []        # v0.8.153: 점수판 팀 박스 안 카드 네모 스택 — A팀 (옐로=노랑 · 레드=빨강)
var _card_sq_b: Array = []        # v0.8.153: 같은 것 B팀
const CARD_SQ_W := 7.0            # 카드 네모 크기(가로) — 작은 카드 모양
const CARD_SQ_H := 10.0
const CARD_SQ_GAP := 3.0
var _gk_cover_dist: int = 0       # v0.8.153: 눈 배지 재생성용 — 현재 프리뷰의 슛 거리
var _mini_panel: Panel            # v0.8.137: 미니맵 블록 배경 판
var _mini_cap: Label
var _mini_sub: Label
var _mini_legend: Label
var dice_label: Label
var _rec_title: Label   # 경기 기록 창 (v0.8.107)
var _rec_scroll: ScrollContainer
var _rec_box: VBoxContainer
var click_debug: Label
var click_count := 0
var game_over := false
var info_panel: PanelContainer
var info_title_lbl: Label
var info_stats_lbl: Label
var info_detail_lbl: Label
var chips := {}
var ui_layer: CanvasLayer
var _panel_sel_id: int = -2
var _panel_shown_id: int = -1     # v0.8.138: 정보 패널에 실제로 그려 둔 선수 id — 선택 해제 시 기본 안내로 되돌리는 판단용
var dice_rows: VBoxContainer
var path_dots: Node2D
var path_dots_on := false
var _path_dot_cells: Array[Vector2i] = []
var player_card: Control
var _card_tex: TextureRect
var _card_spr: TextureRect       # v0.8.133: 선수 외형 초상 (128x128)
var _card_spr_bg: Panel          # v0.8.133: 초상 배경 판 (아트의 범용 일러스트를 덮음)
var _card_name_lbl: Label
var _card_atk_lbl: Label
var _card_def_lbl: Label
var _card_stats_lbl: Label
var _card_note_lbl: Label        # v0.8.136: 적용 능력 카드의 효과 문구
var _card_slot: Panel            # v0.8.136: 작은 능력 카드 칸 (능력 정보 칸)
var _card_slot_cap: Label        # v0.8.136: 칸 머리글 '능력 카드'
var _card_atk_cap: Label         # v0.8.159: ATK 배지 캡션
var _card_def_cap: Label         # v0.8.159: DEF 배지 캡션
var _card_empty_lbl: Label       # v0.8.160: 적용 카드가 없을 때 칸 안 안내 문구
var _card_bg_root: Control
var _card_frame_panel: Panel
var card_hand_root: Control
var card_hand_box: HBoxContainer
var _hand_zone: Control
var _hand_raised := false
var _hover_card: Control = null   # 현재 확대 중인 카드 — 항상 1장만 유지 (v0.8.67)
var _pin_card: Dictionary = {}    # 내 팀 클릭 핀 카드 refs (v0.8.107)
var _hover_cd: Dictionary = {}    # 상대 팀 호버 카드 refs
var _opp_pin_cd: Dictionary = {}  # 상대 핀 카드 refs — 상대 선수 클릭 시 고정 (v0.8.107)
var _opp_pin_id: int = -1
var _hover_lock_id: int = -1   # 클릭 고정 직후 같은 말의 재호버 차단 — 말을 떠날 때 해제 (v0.8.107)    # 상대 팀 호버 카드 refs (v0.8.107)
var _last_click_id: int = -1   # 클릭 이중 발화 제거용 (v0.8.107)
var _last_click_ms: int = 0
var _hover_pid: int = -1
var _hover_ticks: int = 0
var _motion_seen: int = 0
var _hand_team: int = -1
var _hand_bx: float = 0.0
var _hand_bw: float = 0.0   # v0.8.140: 손패 상자 폭 — 펼침 감지 영역 크기용
var _hand_sep := -46.0  # 기본: 겹침 / 펼칠 때: 부채꼴 벌어짐 (v0.8.49)
var setup_screen: SetupScreen = null   # 셋업 오버레이 (v0.8.70)
var _donut_cells: Array[Vector2i] = []   # 활성 골대 도넛 칸 (v0.8.107)
var _donut_nodes: Array = []
var _preview_on := false
var _preview_goal := Vector2i(999, 999)
var _shot_preview: Node2D = null
var _gk_cover_id: int = -1              # v0.8.150: 슛 경로 미리보기의 수비 GK id
var _gk_cover_cell: Vector2i = Vector2i(-1, -1)   # v0.8.152: GK 가 막을 때 점프해 들어갈 경로 칸 (골문에 가장 가까운 GK 존 칸)
var _gk_eye_node: Control = null        # v0.8.150: GK 저지 주사위 눈 배지
var _gk_jumping: bool = false           # v0.8.152: GK 선방 점프 애니메이션 재생 중
const GK_SAVE_JUMP_TIME := 0.74         # v0.8.171: GK 선방 다이빙(발사→날아가 눕기→착지·먼지→누워 머묾→일어서기) 길이(초)
const GK_SAVE_CATCH_TIME := 0.32        # v0.8.174: 다이빙 시작 → 착지(=공을 잡는 순간)까지(초) — _gk_save_jump 앞 3구간 0.12+0.15+0.05
const GK_SAVE_JUMP_RETURN := 0.24       # v0.8.153: 막은 칸으로 못 옮길 때 제자리 복귀에 드는 추가 시간(초)
var _gk_arms: Array = []                 # v0.8.153: 선방 점프 동안 GK 말에 붙는 팔 오버레이 [왼팔, 오른팔]
var hand_open := false

func _ready() -> void:
	# 시작 창 크기 — v0.8.184: Settings 와 같은 규칙 한 곳(Settings.board_window_size)만 쓴다.
	#  (예전엔 여기 80%/6:5 규칙이 남아 있어, 팀 세팅 중 경기 인스턴스가 만들어질 때 창이 작아졌다)
	var scr: Vector2i = DisplayServer.screen_get_size(DisplayServer.window_get_current_screen())
	DisplayServer.window_set_size(window_size_for(scr))
	# v0.2.9 진단: 게임 창을 에디터와 완전히 구분 — 제목에 버전 표기 + 항상 위
	var _win := get_window()
	_win.title = "▶▶ v0.8.193 게임 창 — 이 창 안에서만 클릭하세요 (에디터 아님) ◀◀"

	print("[부팅] board_ui v0.8.193 — 이 줄이 안 보이면 옛날 코드로 실행 중")
	randomize()
	tm = TurnMachine.new()
	tm.name = "TurnMachine"
	add_child(tm)
	tm.setup_match(_make_teams(), Vector2i(4, 7))
	board = tm.board
	_build_board_visual()
	_build_stadium_bg()
	_build_penalty_box()
	_ensure_hints()
	_build_pieces()
	_build_ball()
	_build_ui()
	_build_player_card()
	_pin_card = _capture_card_refs()   # 내 팀 클릭 핀 카드
	_build_player_card()               # 두 번째 인스턴스 — 상대 호버 카드 (v0.8.107)
	_hover_cd = _capture_card_refs()
	_build_player_card()               # 세 번째 인스턴스 — 상대 핀 카드 (v0.8.107)
	_opp_pin_cd = _capture_card_refs()
	for cd0: Dictionary in [_pin_card, _hover_cd, _opp_pin_cd]:
		_card_no_mouse(cd0)   # 카드가 드리블·태클 클릭을 가로채지 않게 (v0.8.107)
	_build_card_hand()
	tm.action_resolved.connect(_on_action_resolved)
	tm.pickup_resolved.connect(_on_ball_pickup)
	Dice.rolled.connect(_on_dice_rolled)
	tm.turn_started.connect(_on_turn_started)
	tm.half_ended.connect(_on_half_ended)
	tm.match_ended.connect(_on_match_ended)          # v0.8.173
	tm.shootout_started.connect(_on_shootout_started)  # v0.8.173
	tm.start_turn()
	_begin_kickoff()
	_update_info()
	_show_hand_for_team()  # 게임 시작부터 손패 상시 표시 (v0.8.47)
	# 셋업 화면 (규칙 v1.12 §4): 추첨 → 배정 → 배치 후 경기 재시작 (v0.8.70)
	setup_screen = SetupScreen.new()
	setup_screen.ui = self
	setup_screen.setup_finished.connect(_on_setup_finished)
	add_child(setup_screen)
	setup_screen.open()
	# 화면 가용 영역보다 크게 열리지 않게 창 크기 클램프 + 화면 중앙 배치 (v0.8.63)
	var _wn := get_window()
	var _ur := DisplayServer.screen_get_usable_rect(_wn.current_screen)
	_wn.size = _wn.size.min(Vector2i(_ur.size))
	_wn.position = _ur.position + Vector2i(maxi((_ur.size.x - _wn.size.x) / 2, 0), maxi((_ur.size.y - _wn.size.y) / 2, 0))
	get_window().size_changed.connect(_apply_fit)
	_apply_fit()
	if OS.get_environment("FC_SHOT") != "":
		_auto_screenshot()

func _auto_screenshot() -> void:
	await get_tree().create_timer(1.2).timeout
	# 도넛·경로 프리뷰 검증 — 최고 ATK 선수에게 공 부여 후 선택 (v0.8.107)
	# FC_SHOT_SETUP=1 이면 셋업 화면을 그대로 둔다 (버튼 레이아웃 검증용)
	if OS.get_environment("FC_SHOT_SETUP") == "":
		setup_screen.visible = false
	if OS.get_environment("FC_SHOT_CARD") == "1":
		await get_tree().create_timer(0.5).timeout
		var mine: Player = null
		var theirs: Player = null
		for pp: Player in tm.players:
			if mine == null and pp.team == tm.current_team and not pp.is_goalkeeper():
				mine = pp
			if theirs == null and pp.team != tm.current_team and not pp.is_goalkeeper():
				theirs = pp
		_card_show(_pin_card, mine)
		await get_tree().create_timer(0.4).timeout
		get_viewport().get_texture().get_image().save_png(OS.get_environment("FC_SHOT"))
		var pr := _pin_card["root"] as Control
		print("[SHOT] pin saved shown=", bool(_pin_card["shown"]), " pos=", pr.position, " scale=", pr.scale.x, " br=", _board_screen_rect())
		_card_show(_hover_cd, theirs)
		await get_tree().create_timer(0.4).timeout
		get_viewport().get_texture().get_image().save_png(OS.get_environment("FC_SHOT") + ".hover.png")
		print("[SHOT] hover saved shown=", bool(_hover_cd["shown"]))
		_card_out(_hover_cd)
		await get_tree().create_timer(0.45).timeout
		get_viewport().get_texture().get_image().save_png(OS.get_environment("FC_SHOT") + ".out.png")
		print("[DBG] after-out hover=", bool(_hover_cd["shown"]), " pin=", bool(_pin_card["shown"]))
		get_tree().quit()
		return
	if OS.get_environment("FC_SHOT_CARD") == "3":
		await get_tree().create_timer(0.5).timeout
		var myp: Player = null
		var oppp: Player = null
		for pp: Player in tm.players:
			if myp == null and pp.team == tm.current_team and pp.is_on_field() and not pp.is_goalkeeper():
				myp = pp
			if oppp == null and pp.team != tm.current_team and pp.is_on_field() and not pp.is_goalkeeper():
				oppp = pp
		for phase: int in range(2):
			var tgt: Player = myp if phase == 0 else oppp
			var nd3 := piece_nodes.get(tgt.id) as Node2D
			var cp3: Vector2 = nd3.global_position + Vector2(float(CELL), float(CELL)) * 0.25
			print("[CLICK3] phase=", phase, " tgt=", tgt.id, " ", tgt.label(), " pos=", tgt.pos, " screen=", cp3, " cur_team=", tm.current_team)
			Input.warp_mouse(cp3)
			await get_tree().create_timer(0.6).timeout
			print("[CLICK3] hover hshown=", bool(_hover_cd["shown"]), " hpid=", int(_hover_cd["pid"]), " hpy=", _hover_pid, " lock=", _hover_lock_id)
			var pr3 := InputEventMouseButton.new()
			pr3.button_index = MOUSE_BUTTON_LEFT
			pr3.pressed = true
			pr3.position = cp3
			pr3.global_position = cp3
			Input.parse_input_event(pr3)
			await get_tree().process_frame
			var rl3 := InputEventMouseButton.new()
			rl3.button_index = MOUSE_BUTTON_LEFT
			rl3.pressed = false
			rl3.position = cp3
			rl3.global_position = cp3
			Input.parse_input_event(rl3)
			await get_tree().create_timer(0.6).timeout
			print("[CLICK3] click hshown=", bool(_hover_cd["shown"]), " hpid=", int(_hover_cd["pid"]), " hpy=", _hover_pid, " lock=", _hover_lock_id, " sel=", selected_player.id if selected_player != null else -1, " pinp=", int(_pin_card["pid"]), " pinshown=", bool(_pin_card["shown"]), " oppp_", int(_opp_pin_cd.get("pid", -1)), "/", bool(_opp_pin_cd.get("shown", false)))
			Input.warp_mouse(cp3 + Vector2(2, 2))
			await get_tree().create_timer(0.6).timeout
			print("[CLICK3] motion hshown=", bool(_hover_cd["shown"]), " hpid=", int(_hover_cd["pid"]), " hpy=", _hover_pid, " lock=", _hover_lock_id)
			# 같은 말에서 떠나기 — 잠금 해제 확인
			Input.warp_mouse(cp3 + Vector2(float(CELL), float(CELL)))
			await get_tree().create_timer(0.6).timeout
			print("[CLICK3] leave hshown=", bool(_hover_cd["shown"]), " hpid=", int(_hover_cd["pid"]), " hpy=", _hover_pid, " lock=", _hover_lock_id)
		get_viewport().get_texture().get_image().save_png(OS.get_environment("FC_SHOT"))
		print("[SHOT] card3 saved")
		get_tree().quit()
		return
	if OS.get_environment("FC_SHOT_CARD") == "2":
		hand_open = false   # 손패 하네스 오염 제거 — 실제 경기 상태와 동일하게 (v0.8.107 검증)
		if card_hand_root != null:
			card_hand_root.visible = false
		await get_tree().create_timer(0.5).timeout
		var opp: Player = null
		for pp: Player in tm.players:
			if opp == null and pp.team != tm.current_team and pp.is_on_field() and not pp.is_goalkeeper():
				opp = pp
		if opp == null:
			print("[DBG] hover2 no on-field opponent")
		else:
			var nd2 := piece_nodes.get(opp.id) as Node2D
			var cp: Vector2 = nd2.global_position + Vector2(float(CELL), float(CELL)) * 0.25   # fit 스케일 반영된 실제 화면 좌표
			Input.warp_mouse(cp)
			await get_tree().create_timer(0.6).timeout
			var mp2: Vector2 = get_viewport().get_mouse_position()
			var hc2 := Vector2i(int(floor((mp2.x - float(ORIGIN.x)) / float(CELL))), int(floor((mp2.y - float(ORIGIN.y)) / float(CELL))))
			var fnd: Player = null
			for p2: Player in tm.players:
				if p2.team != tm.current_team and p2.is_on_field() and p2.pos == hc2:
					fnd = p2
			print("[DBG] hover2 mp=", mp2, " hc=", hc2, " opp=", opp.label(), " pos=", opp.pos, " dmatch=", opp.pos == hc2, " cur=", tm.current_team, " oc=", int(opp.team), " onf=", opp.is_on_field(), " hopen=", hand_open, " swap=", swapping, " res=", resolving, " svis=", setup_screen.visible, " cd=", _hover_cd.size(), " ticks=", _hover_ticks, " pid=", _hover_pid, " shown=", bool(_hover_cd["shown"]), " dloop=", fnd != null, " mot=", _motion_seen)
			if fnd != null:
				_card_show(_hover_cd, fnd)
				print("[DBG] hover2 manual_show shown=", bool(_hover_cd["shown"]))
		get_viewport().get_texture().get_image().save_png(OS.get_environment("FC_SHOT"))
		print("[SHOT] hover2 saved")
		get_tree().quit()
		return
	else:
		await get_tree().process_frame
		await get_tree().process_frame
		print("[DBG] btn rect=", setup_screen.btn_next.get_global_rect(), " in_tree=", setup_screen.btn_next.is_visible_in_tree(), " disabled=", setup_screen.btn_next.disabled)
		# ① 직접 호출 — 판정 로직 자체 검증
		setup_screen._on_next()
		print("[DBG] direct step=", setup_screen.step, " title=", setup_screen.top_title.text)
		await get_tree().create_timer(0.4).timeout
		get_viewport().get_texture().get_image().save_png(OS.get_environment("FC_SHOT"))
		print("[SHOT] saved direct: ", OS.get_environment("FC_SHOT"))
		# ② 실제 클릭 이벤트 주입 — 전달 경로 검증 (추첨 단계로 되돌린 뒤)
		setup_screen.step = 0
		setup_screen._show_step()
		await get_tree().create_timer(0.3).timeout
		var cr: Rect2 = setup_screen.btn_next.get_global_rect()
		var mv := InputEventMouseMotion.new()
		mv.position = cr.get_center()
		get_viewport().push_input(mv)
		await get_tree().process_frame
		var hc := get_viewport().gui_get_hovered_control()
		print("[DBG] hovered at btn center=", cr.get_center(), " -> ", hc, " cls=", hc.get_class() if hc != null else "null", " parent=", hc.get_parent().get_class() if hc != null else "null", " gp=", hc.get_parent().get_parent().get_class() if hc != null else "null")
		var press := InputEventMouseButton.new()
		press.button_index = MOUSE_BUTTON_LEFT
		press.button_mask = MOUSE_BUTTON_MASK_LEFT
		press.pressed = true
		press.position = cr.get_center()
		get_viewport().push_input(press)
		await get_tree().process_frame
		var rel := InputEventMouseButton.new()
		rel.button_index = MOUSE_BUTTON_LEFT
		rel.pressed = false
		rel.position = cr.get_center()
		get_viewport().push_input(rel)
		await get_tree().create_timer(0.4).timeout
		print("[DBG] click-sim(push_input) step=", setup_screen.step, " title=", setup_screen.top_title.text)
		setup_screen._on_auto_assign()
		print("[DBG] auto-assign all_done=", setup_screen._assign_all_done())
		await get_tree().create_timer(0.3).timeout
		get_viewport().get_texture().get_image().save_png(OS.get_environment("FC_SHOT") + ".click.png")
		print("[SHOT] saved click: ", OS.get_environment("FC_SHOT") + ".click.png")
		# ── ①능력치 굴림 화면(설계 이관) 종단 검증 (v0.8.107) ──
		setup_screen.step = 0
		setup_screen.roll_done = false
		setup_screen.roll_pick = null
		setup_screen._show_step()
		await get_tree().create_timer(0.5).timeout
		get_viewport().get_texture().get_image().save_png(OS.get_environment("FC_SHOT") + ".roll0.png")
		var r0: Player = setup_screen._outfield(0)[0]
		var before_a: int = int(setup_screen.atk_rolls[0]["final"])
		setup_screen._on_roll_pressed()
		await get_tree().create_timer(1.8).timeout
		print("[DBG] roll done=", setup_screen.roll_done, " rerolls=", setup_screen.roll_rerolls)
		get_viewport().get_texture().get_image().save_png(OS.get_environment("FC_SHOT") + ".roll1.png")
		setup_screen.roll_pick = r0
		setup_screen._show_step()
		setup_screen._on_reroll_pressed()
		await get_tree().create_timer(1.8).timeout
		print("[DBG] reroll rerolls=", setup_screen.roll_rerolls, " atk ", before_a, "->", int(setup_screen.atk_rolls[0]["final"]))
		get_viewport().get_texture().get_image().save_png(OS.get_environment("FC_SHOT") + ".roll2.png")
		print("[SHOT] saved roll series")
		get_tree().quit()
		return
	var dbg: Player = null
	for pp: Player in tm.players:
		if pp.team == Board.Team.A and not pp.is_goalkeeper() and (dbg == null or pp.atk > dbg.atk):
			dbg = pp
	dbg.pos = Vector2i(4, 3)
	(piece_nodes.get(dbg.id) as Node2D).position = _cell_to_px(dbg.pos)
	tm.ball.with_owner(dbg)
	selected_player = dbg
	selection_ring.position = _cell_to_px(selected_player.pos)
	selection_ring.visible = true
	_update_info()
	await get_tree().process_frame  # _update_info 내부 await 완료 대기
	await get_tree().process_frame
	_update_shot_donuts(true)
	_show_shot_preview(board.attack_goal_y_keys() if false else Vector2i(4, board.attack_goal_y[Board.Team.A]))
	print("[DBG] donuts=", _donut_nodes.size(), " cells=", _donut_cells, " preview_on=", _preview_on, " goal=", _preview_goal)
	_toggle_card_hand(true)  # 손패 단독 검증
	await get_tree().create_timer(0.6).timeout
	get_viewport().get_texture().get_image().save_png(OS.get_environment("FC_SHOT"))
	print("[SHOT] saved: ", OS.get_environment("FC_SHOT"))
	get_tree().quit()

## 페널티 박스 — 골대 앞 1x3 구역을 실제 경기장처럼 흰색 라인으로 (v0.8.18)
func _build_penalty_box() -> void:
	var box := Node2D.new()
	box.z_index = 1
	box.draw.connect(func() -> void:
		var line_col := Color(1, 1, 1, 0.85)
		var gw: int = Board.GOAL_WIDTH_MAX - Board.GOAL_WIDTH_MIN + 1
		var w: int = gw * CELL
		# 골문 앞 골키퍼 박스(3x1)
		var top: Rect2 = Rect2(ORIGIN + Vector2(Board.GOAL_WIDTH_MIN * CELL, 0), Vector2(w, Board.BOX_DEPTH * CELL))
		var bot: Rect2 = Rect2(ORIGIN + Vector2(Board.GOAL_WIDTH_MIN * CELL, (Board.HEIGHT - Board.BOX_DEPTH) * CELL), Vector2(w, Board.BOX_DEPTH * CELL))
		box.draw_rect(top, line_col, false, 3)
		box.draw_rect(bot, line_col, false, 3)
		# v0.8.156: 실제 페널티 박스처럼 — 골문 밖으로 한 칸씩 넓히고(5칸 폭) 두 줄 깊이(2x5)의 사각 그리드
		var ow: int = (gw + 2) * CELL
		var oleft: float = ORIGIN.x + (Board.GOAL_WIDTH_MIN - 1) * CELL
		var oh: float = float(2 * CELL)                      # 2줄 깊이
		var top_y: float = ORIGIN.y                          # 위: 0~1줄
		var bot_y: float = ORIGIN.y + float(Board.HEIGHT - 2) * CELL   # 아래: 13~14줄
		box.draw_rect(Rect2(Vector2(oleft, top_y), Vector2(ow, oh)), line_col, false, 3)
		box.draw_rect(Rect2(Vector2(oleft, bot_y), Vector2(ow, oh)), line_col, false, 3)
		var grid_col := Color(1, 1, 1, 0.22)
		for i: int in range(1, gw + 2):   # 세로 칸 구분선 4개 (5칸)
			var gx: float = oleft + i * CELL
			if gx > oleft + 1.0 and gx < oleft + ow - 1.0:
				box.draw_line(Vector2(gx, top_y), Vector2(gx, top_y + oh), grid_col, 1.5)
				box.draw_line(Vector2(gx, bot_y), Vector2(gx, bot_y + oh), grid_col, 1.5)
		# 가로 칸 구분선 1개 (2줄)
		box.draw_line(Vector2(oleft, top_y + CELL), Vector2(oleft + ow, top_y + CELL), grid_col, 1.5)
		box.draw_line(Vector2(oleft, bot_y + CELL), Vector2(oleft + ow, bot_y + CELL), grid_col, 1.5)
		# 중앙 원 — 반경 1.5칸(3x3) + 중앙 점 (v0.8.31)
		var cc := Vector2(ORIGIN.x + 4.5 * CELL, ORIGIN.y + (Board.HEIGHT / 2.0) * CELL)
		box.draw_arc(cc, 1.5 * CELL, 0.0, TAU, 72, line_col, 3)
		box.draw_circle(cc, 5, Color(1, 1, 1, 0.9))
		# v0.8.156: 페널티 아크(반원) — 박스의 경기장 쪽 앞라인에 평평한 면, 골문 '반대쪽'(경기장 안쪽)으로 볼록
		var gcx: float = ORIGIN.x + 4.5 * CELL
		var arc_r: float = 1.1 * CELL
		box.draw_arc(Vector2(gcx, top_y + oh), arc_r, 0.0, PI, 48, line_col, 3)
		box.draw_arc(Vector2(gcx, bot_y), arc_r, PI, TAU, 48, line_col, 3))
	add_child(box)

## 선수 애칭 풀 (v0.8.130) — 배치 순서: GK, DF×4, MF×4, FW×2 → 등번호 1~11
const TEAM_A_NAMES := ["골리", "배키", "타이", "로키", "벽스", "미도", "하루", "윙크", "번개", "불꽃", "대장"]
const TEAM_B_NAMES := ["글러브", "파수", "렌", "카이", "시온", "토리", "미르", "소니", "번쩍", "파도", "네오"]

## ── 팀 생성 (세팅 §4 데모: d10 굴림, 재굴림은 추후 UI) ──
func _make_teams() -> Array:
	var players: Array = []
	var id := 0
	var formation_a := [
		[Player.Role.GK, Vector2i(4, 14)],
		[Player.Role.DF, Vector2i(1, 12)], [Player.Role.DF, Vector2i(3, 12)],
		[Player.Role.DF, Vector2i(5, 12)], [Player.Role.DF, Vector2i(7, 12)],
		[Player.Role.MF, Vector2i(1, 10)], [Player.Role.MF, Vector2i(3, 10)],
		[Player.Role.MF, Vector2i(5, 10)], [Player.Role.MF, Vector2i(7, 10)],
		[Player.Role.FW, Vector2i(3, 8)], [Player.Role.FW, Vector2i(5, 8)],
	]
	var formation_b := [
		[Player.Role.GK, Vector2i(4, 0)],
		[Player.Role.DF, Vector2i(1, 2)], [Player.Role.DF, Vector2i(3, 2)],
		[Player.Role.DF, Vector2i(5, 2)], [Player.Role.DF, Vector2i(7, 2)],
		[Player.Role.MF, Vector2i(1, 4)], [Player.Role.MF, Vector2i(3, 4)],
		[Player.Role.MF, Vector2i(5, 4)], [Player.Role.MF, Vector2i(7, 4)],
		[Player.Role.FW, Vector2i(3, 6)], [Player.Role.FW, Vector2i(5, 6)],
	]
	for e: Array in formation_a:
		players.append(Player.new(id, Board.Team.A, e[0], Dice.roll_d10(), Dice.roll_d10(), e[1]))
		id += 1
	for e: Array in formation_b:
		players.append(Player.new(id, Board.Team.B, e[0], Dice.roll_d10(), Dice.roll_d10(), e[1]))
		id += 1
	# v0.8.130: 선수마다 등번호(1~11)와 애칭 — 카드·기록·방송 로그에 개인 이름이 보인다
	for i: int in range(mini(TEAM_A_NAMES.size(), 11)):
		players[i].number = i + 1
		players[i].pname = TEAM_A_NAMES[i]
	for i: int in range(mini(TEAM_B_NAMES.size(), 11)):
		players[11 + i].number = i + 1
		players[11 + i].pname = TEAM_B_NAMES[i]
	return players

## ── 보드 그리기 ──
func _build_board_visual() -> void:
	var board_root := Node2D.new()
	board_root.name = "Board"
	add_child(board_root)
	_board_root = board_root   # v0.8.139: 하프타임 회전 연출용 참조
	for y: int in Board.HEIGHT:
		for x: int in Board.WIDTH:
			var rect := ColorRect.new()
			_no_mouse(rect)
			rect.position = ORIGIN + Vector2(x * CELL, y * CELL)
			rect.size = Vector2(CELL, CELL)
			# 축구장 줄무늬 잔디 (짝수/홀수 줄)
			rect.color = Color(0.16, 0.45, 0.20) if (x + y) % 2 == 0 else Color(0.14, 0.42, 0.18)
			board_root.add_child(rect)
	# 하프웨이 라인
	var mid := ColorRect.new()
	_no_mouse(mid)
	mid.position = ORIGIN + Vector2(0, (Board.HEIGHT / 2.0) * CELL)
	mid.size = Vector2(Board.WIDTH * CELL, 3)
	mid.color = Color(1, 1, 1, 0.85)
	board_root.add_child(mid)
	# 중앙 점(센터 마크) — 고정, 공과 별개
	var center_mark := ColorRect.new()
	_no_mouse(center_mark)
	center_mark.position = _cell_to_px(Vector2i(4, 7)) - Vector2(6, 6)
	center_mark.size = Vector2(12, 12)
	center_mark.color = Color(1, 1, 1, 0.9)
	center_mark.z_index = 0
	board_root.add_child(center_mark)
	# 골대 3칸 (위/아래) — 잔디 패턴으로 채우고 흰색 골대 프레임(선)만 표시
	for gy: int in [-1, Board.HEIGHT]:
		for x: int in range(Board.GOAL_WIDTH_MIN, Board.GOAL_WIDTH_MAX + 1):
			var goal_rect := ColorRect.new()
			_no_mouse(goal_rect)
			goal_rect.position = ORIGIN + Vector2(x * CELL, gy * CELL)
			goal_rect.size = Vector2(CELL, CELL)
			goal_rect.color = Color(0.95, 0.72, 0.24)
			board_root.add_child(goal_rect)
		# 골대 그물 — 세로·가로줄이 모두 이어진 완전 연결 그리드 (v0.8.26)
		var gfx := ORIGIN.x + Board.GOAL_WIDTH_MIN * CELL
		var gfy := ORIGIN.y + gy * CELL
		var gfw := (Board.GOAL_WIDTH_MAX - Board.GOAL_WIDTH_MIN + 1) * CELL
		var net_step := 12
		var net_col := Color(1, 1, 1, 0.55)
		var ny := gfy
		while ny <= gfy + CELL:
			var hline := ColorRect.new()
			_no_mouse(hline)
			hline.position = Vector2(gfx, ny)
			hline.size = Vector2(gfw, 1)
			hline.color = net_col
			board_root.add_child(hline)
			ny += net_step
		var nx := gfx
		while nx <= gfx + gfw:
			var vline := ColorRect.new()
			_no_mouse(vline)
			vline.position = Vector2(nx, gfy)
			vline.size = Vector2(1, CELL)
			vline.color = net_col
			board_root.add_child(vline)
			nx += net_step
		# 흰 골대 프레임: 경기장 쪽 면은 열려 있음(골문이 안쪽을 향함)
		var fx := ORIGIN.x + Board.GOAL_WIDTH_MIN * CELL
		var fy := ORIGIN.y + gy * CELL
		var fw := (Board.GOAL_WIDTH_MAX - Board.GOAL_WIDTH_MIN + 1) * CELL
		var t := 4
		var bars: Array = []
		if gy == -1:
			bars = [[Vector2(fx, fy), Vector2(fw, t)], [Vector2(fx, fy), Vector2(t, CELL)], [Vector2(fx + fw - t, fy), Vector2(t, CELL)]]
		else:
			bars = [[Vector2(fx, fy + CELL - t), Vector2(fw, t)], [Vector2(fx, fy), Vector2(t, CELL)], [Vector2(fx + fw - t, fy), Vector2(t, CELL)]]
		for fr: Array in bars:
			var bar := ColorRect.new()
			_no_mouse(bar)
			bar.position = fr[0]
			bar.size = fr[1]
			bar.color = Color(1, 1, 1, 0.95)
			board_root.add_child(bar)


func _no_mouse(c: Control) -> Control:
	## Control( ColorRect/Label )이 마우스 이벤트를 소비하지 않게 해제 — 클릭이 _unhandled_input에 도달하도록
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c

## v0.8.139: 뷰 플립(후반 180° 회전) — 논리 셀 ↔ 화면 셀 (대합: 두 번 뒤집으면 제자리, 골대 밖 y=-1/HEIGHT 도 성립)
func _view_cell(cell: Vector2i) -> Vector2i:
	if not view_flip:
		return cell
	return Vector2i(Board.WIDTH - 1 - cell.x, Board.HEIGHT - 1 - cell.y)

## 화면 셀 중심 픽셀 (미러만 적용, ORIGIN 은 더하지 않음 — ShotPreview 로컬 좌표용)
func _view_cell_px(cell: Vector2i) -> Vector2:
	var vc: Vector2i = _view_cell(cell)
	return Vector2(vc.x * float(CELL) + CELL / 2.0, vc.y * float(CELL) + CELL / 2.0)

func _view_cells(cells: Array) -> Array:
	var out: Array = []
	for c: Vector2i in cells:
		out.append(_view_cell(c))
	return out

func _cell_to_px(cell: Vector2i) -> Vector2:
	var vc: Vector2i = _view_cell(cell)
	return ORIGIN + Vector2(vc.x * CELL + CELL / 2.0, vc.y * CELL + CELL / 2.0)

## ── 말(선수) 생성 — 픽셀 도트 느낌의 사각 말 + 능력치 표기 ──
func _build_pieces() -> void:
	var pieces_root := Node2D.new()
	pieces_root.name = "Pieces"
	add_child(pieces_root)
	_pieces_root = pieces_root   # v0.8.139: 하프타임 회전 연출용 참조
	for p: Player in tm.players:
		if not p.is_on_field():
			continue
		var node := _make_piece(p)
		node.position = _cell_to_px(p.pos)
		_row_z(node)   # v0.8.127: 생성 때부터 그라운드 UI 위
		piece_nodes[p.id] = node
		pieces_root.add_child(node)

func _make_piece(p: Player) -> Node2D:
	var root := Node2D.new()
	var key := "player_a"
	if p.is_goalkeeper():
		key = "gk_a" if p.team == Board.Team.A else "gk_b"
	elif p.team == Board.Team.B:
		key = "player_b"
	var variant: String = ["p1", "p2", "p3"][p.id % 3]
	if p.is_goalkeeper():
		variant = "gk"
	elif p.sprite_variant != "":   # v0.8.181: 팀 세팅 화면에서 배정한 외형이 있으면 그것을 쓴다
		variant = p.sprite_variant
	elif p.number >= 2:   # v0.8.132 B단계: 등번호로 외형 10종 배정 (2번→p1 … 11번→p10)
		variant = "p%d" % mini(p.number - 1, 10)
	var team_txt := "red" if p.team == Board.Team.A else "blue"
	var sheet: Texture2D = _load_tex("assets/soccer_sprites/%s_%s.png" % [team_txt, variant])
	var tex: Texture2D = _load_tex("assets/%s.png" % key)
	var vis
	var anim: AnimatedSprite2D = null
	if sheet != null:
		anim = AnimatedSprite2D.new()
		anim.sprite_frames = _build_player_frames(sheet)
		anim.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		anim.scale = Vector2(1.6, 1.6)
		anim.position = Vector2(0, 2)
		anim.set_meta("dir", "down")
		anim.play("idle_down")
		root.add_child(anim)
		vis = anim
		root.set_meta("anim", anim)
	elif tex != null:
		var spr := Sprite2D.new()
		spr.texture = tex
		spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		root.add_child(spr)
		vis = spr
	else:
		var body := ColorRect.new()
		_no_mouse(body)
		body.position = Vector2(-20, -20)
		body.size = Vector2(40, 40)
		body.color = Color(0.84, 0.23, 0.23) if p.team == Board.Team.A else Color(0.23, 0.44, 0.84)
		root.add_child(body)
		vis = body
	root.set_meta("spr", vis)
	# 숨쉬듯한 idle — 시트 프레임 애니(idle_down/up/side) 담당, 폴백만 스케일 펄스 (v0.8.44)
	if anim == null:
		var idle := create_tween()
		idle.set_loops()
		idle.tween_interval(randf_range(0.0, 0.9))
		idle.tween_property(vis, "scale:y", 1.045, 0.65).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		idle.tween_property(vis, "scale:y", 1.0, 0.65).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	# 클릭 영역
	var area := Area2D.new()
	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = 20
	shape.shape = circle
	area.add_child(shape)
	root.add_child(area)
	area.set_meta("player_id", p.id)
	# Area2D 클릭 채널 제거 — 보드 경로(_input)와 이중 발화 경합이 '해제 후 재 클릭 시 고정 실패'의 원인,
	# 클릭은 보드 경로 하나로 통일, 호버(mouse_entered/exited)만 Area2D 유지 (v0.8.107)
	# 호버도 같은 Area2D 채널 — 좌표 직접 계산 없이 엔진이 말 위 진입/이탈을 알려줌 (v0.8.107)
	area.mouse_entered.connect(func() -> void: _piece_hover_enter(p))
	area.mouse_exited.connect(func() -> void: _piece_hover_exit(p))
	return root

## ── 공 ──
func _build_ball() -> void:
	ball_node = Node2D.new()
	ball_node.z_index = BALL_Z
	# 공 — 모션 프로젝트 시트(64x16, 16px 4프레임) 우선, 없으면 기존 ball_0~2 (v0.8.46)
	var fxball: Texture2D = _load_tex("assets/soccer_sprites/ball.png")
	if fxball != null:
		for i: int in range(4):
			var bfr := AtlasTexture.new()
			bfr.atlas = fxball
			bfr.region = Rect2(i * 16, 0, 16, 16)
			_ball_texs.append(bfr)
	else:
		for i: int in range(3):
			var bt: Texture2D = _load_tex("assets/ball_%d.png" % i)
			if bt != null:
				_ball_texs.append(bt)
	if _ball_texs.is_empty():
		ball_node.draw.connect(func() -> void:
			ball_node.draw_circle(Vector2.ZERO, 9, Color(0.1, 0.1, 0.1, 0.95))
			ball_node.draw_circle(Vector2.ZERO, 7, Color(1, 1, 1, 1))
			ball_node.draw_circle(Vector2(-2, -2), 1.8, Color(0.15, 0.15, 0.15, 0.9)))
	else:
		_ball_spr = Sprite2D.new()
		_ball_spr.texture = _ball_texs[0]
		_ball_spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		if fxball != null:
			_ball_spr.scale = Vector2(1.5, 1.5)
		ball_node.add_child(_ball_spr)
	add_child(ball_node)
	# v0.8.188: 공 그림자 — 공이 뜨면 땅에 작게 드리워 높이를 보여 준다 (공 아래 z)
	_ball_shadow = Polygon2D.new()
	var shp := PackedVector2Array()
	for i: int in 20:
		var ang: float = TAU * float(i) / 20.0
		shp.append(Vector2(cos(ang) * 15.0, sin(ang) * 6.0))
	_ball_shadow.polygon = shp
	_ball_shadow.color = Color(0, 0, 0, 0.34)
	_ball_shadow.z_index = BALL_Z - 1
	_ball_shadow.visible = false
	add_child(_ball_shadow)
	# 공 소유 표시 마커 (소유 선수 칸 모서리에 흰 공)
	ball_marker = Node2D.new()
	ball_marker.z_index = BALL_Z
	if not _ball_texs.is_empty():
		_marker_spr = Sprite2D.new()
		_marker_spr.texture = _ball_texs[0]
		_marker_spr.scale = Vector2(1.3, 1.3) if fxball != null else Vector2(0.85, 0.85)
		_marker_spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		ball_marker.add_child(_marker_spr)
	ball_marker.visible = false
	add_child(ball_marker)
	ball_node.position = _cell_to_px(tm.ball.pos)
	# 공 비행 중 회전 프레임 순환 (v0.8.28)
	var spin := Timer.new()
	spin.wait_time = 0.09
	spin.autostart = true
	spin.timeout.connect(func() -> void:
		if ball_flying and not _ball_texs.is_empty():
			_ball_frame = (_ball_frame + 1) % _ball_texs.size()
			_ball_spr.texture = _ball_texs[_ball_frame])
	add_child(spin)
	var hov := Timer.new()
	hov.wait_time = 0.08
	hov.autostart = true
	hov.timeout.connect(_update_hover_card)
	add_child(hov)   # 상대 호버 카드 폴링 (v0.8.107)

## ── 선택 표시(링) ──
func _build_ui() -> void:
	# v0.8.122: 꽉 찬 네모 프레임 → 코너 브래킷 (노랑 = 내가 선택한 선수)
	selection_ring = _make_brackets(Color(1, 1, 0.3, 0.95))
	selection_ring.z_index = 18
	selection_ring.visible = false
	add_child(selection_ring)
	_start_pulse(selection_ring)

	# 상대 핀 테두리 — 내 선택 링과 같은 형태, 다른 색 (v0.8.107 → v0.8.122 브래킷 통일)
	opp_ring = _make_brackets(Color(0.3, 0.85, 1.0, 0.95))
	opp_ring.z_index = 18
	opp_ring.visible = false
	add_child(opp_ring)
	_start_pulse(opp_ring)

	# ── v0.8.137: 오른쪽 컬럼 재구성 (UI 후보 A) ──────────────────────────────
	#   점수판(위) → 얇은 상태줄 → 경기 기록 → 미니맵(칸마다 ATK|DEF)
	#   예전 260×420 정보 판(ColorRect)과 판정 JSON 텍스트(dice_label)는 제거 —
	#   턴·이동·패스/드리블/카드·공 소유는 상태줄로, 판정 수치는 경기 기록 줄로 흡수됐다.
	var col_x: float = ORIGIN.x + Board.WIDTH * CELL + 20.0
	_status_panel = Panel.new()
	_no_mouse(_status_panel)
	var sps := StyleBoxFlat.new()
	sps.bg_color = Color(0.075, 0.085, 0.115, 0.95)
	sps.border_color = Color(0.28, 0.31, 0.39, 1.0)
	sps.set_border_width_all(2)
	sps.set_corner_radius_all(5)
	_status_panel.add_theme_stylebox_override("panel", sps)
	_status_panel.position = Vector2(col_x, 58)
	_status_panel.size = Vector2(264, 78)   # 4줄(줄높이 14) + 위아래 여백
	add_child(_status_panel)
	_status_panel.visible = false   # v0.8.140: 상태줄 제거 (점수판 아래 빈 자리 없이 기록이 올라간다)

	info_label = Label.new()
	_no_mouse(info_label)
	info_label.position = Vector2(col_x + 9, 63)
	info_label.size = Vector2(246, 60)
	info_label.add_theme_font_size_override("font_size", 10)
	info_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(info_label)
	info_label.visible = false   # v0.8.140: 상태줄 텍스트도 숨김

	# ── 선수 정보 패널 (우하단) — 능력치 + 행동 칩 + 판정 눈 (v0.8.5) ──
	info_panel = PanelContainer.new()
	var ips := StyleBoxFlat.new()
	ips.bg_color = Color(0.07, 0.08, 0.11, 0.94)
	ips.border_color = Color(0.85, 0.86, 0.92, 1.0)
	ips.set_border_width_all(2)
	ips.set_corner_radius_all(6)
	ips.content_margin_left = 18
	ips.content_margin_right = 18
	ips.content_margin_top = 14
	ips.content_margin_bottom = 14
	info_panel.add_theme_stylebox_override("panel", ips)
	info_panel.custom_minimum_size = Vector2(520, 0)
	# CanvasLayer(화면 좌표)에 담아 _apply_fit 스케일 영향 없이 항상 우하단 표시 (v0.8.6)
	ui_layer = CanvasLayer.new()
	ui_layer.layer = 10
	add_child(ui_layer)
	ui_layer.add_child(info_panel)
	info_panel.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT, Control.PRESET_MODE_MINSIZE, 16)
	info_panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	info_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	info_panel.visible = false   # v0.8.140: 우하단 선수 정보 패널 제거 — 그 자리에 능력 카드가 온다
	var pv := VBoxContainer.new()
	pv.add_theme_constant_override("separation", 4)
	info_panel.add_child(pv)
	info_title_lbl = Label.new()
	info_title_lbl.add_theme_font_size_override("font_size", 23)
	info_title_lbl.add_theme_color_override("font_color", Color(1, 0.9, 0.3))
	pv.add_child(info_title_lbl)
	info_stats_lbl = Label.new()
	info_stats_lbl.add_theme_font_size_override("font_size", 20)
	pv.add_child(info_stats_lbl)
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	pv.add_child(grid)
	chips["S"] = _make_key_chip("S 슛", _on_chip_pressed.bind("S"))
	chips["P"] = _make_key_chip("P 패스", _on_chip_pressed.bind("P"))
	chips["C"] = _make_key_chip("C 카드", _on_chip_pressed.bind("C"))
	chips["E"] = _make_key_chip("E 턴종료", _on_chip_pressed.bind("E"))
	chips["T"] = _make_key_chip("태클", _on_chip_pressed.bind("T"))
	chips["D"] = _make_key_chip("드리블", _on_chip_pressed.bind("D"))
	for k: String in ["S", "P", "C", "E", "T", "D"]:
		grid.add_child(chips[k])
	for k: String in ["S", "P", "C", "E"]:
		chips[k].visible = false   # 조작 칩 제거 — 단축키 S/P/C/E 유지 (v0.8.107)
	info_detail_lbl = Label.new()
	info_detail_lbl.add_theme_font_size_override("font_size", 17)
	info_detail_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info_detail_lbl.custom_minimum_size = Vector2(480, 30)
	info_detail_lbl.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	pv.add_child(info_detail_lbl)
	dice_rows = VBoxContainer.new()
	dice_rows.add_theme_constant_override("separation", 6)
	pv.add_child(dice_rows)

	dice_label = Label.new()
	dice_label.position = Vector2(col_x, 0)   # v0.8.137: 판정 JSON 텍스트는 표시하지 않는다 (노드는 유지, 숨김)

	# ── 경기 기록 창 — dice_label 아래, 어두운 배경 패널 + 클릭 투과 (v0.8.107) ──
	var rec_panel := PanelContainer.new()
	var rps := StyleBoxFlat.new()
	rps.bg_color = Color(0.07, 0.08, 0.11, 0.94)
	rps.border_color = Color(0.85, 0.86, 0.92, 1.0)
	rps.set_border_width_all(2)
	rps.set_corner_radius_all(6)
	rps.content_margin_left = 12
	rps.content_margin_right = 12
	rps.content_margin_top = 10
	rps.content_margin_bottom = 10
	rec_panel.add_theme_stylebox_override("panel", rps)
	rec_panel.mouse_filter = Control.MOUSE_FILTER_STOP   # 휠 스크롤 받게 (v0.8.107)
	# ── v0.8.148: 방송 그래픽 바 — 점수판과 턴 위젯을 하나의 판으로 통합 (v0.8.149: 팀 파울·카드 줄 추가 → 300×124) ──
	#    판(배경)은 여기서 만들고, 안의 내용물은 아래 점수판 블록(scoreboard_root, z 20)에서 얹는다
	_turn_strip = Panel.new()
	_no_mouse(_turn_strip)
	var tss := StyleBoxFlat.new()
	tss.bg_color = Color(0.06, 0.07, 0.10, 0.95)
	tss.border_color = Color(0.85, 0.86, 0.92, 1.0)
	tss.set_border_width_all(2)
	tss.set_corner_radius_all(8)
	_turn_strip.add_theme_stylebox_override("panel", tss)
	_turn_strip.position = Vector2(col_x, 10)
	_turn_strip.size = Vector2(300, 96)   # v0.8.153: 파울 스탯 줄 삭제 — 원래 높이로 (카드는 팀 박스 안 네모로)
	add_child(_turn_strip)

	rec_panel.position = Vector2(col_x, 120)   # v0.8.153: 바(96)+14 아래 · 폭은 점수판과 같은 300
	rec_panel.custom_minimum_size = Vector2(300, 0)
	add_child(rec_panel)
	_rec_panel = rec_panel
	var rv := VBoxContainer.new()
	rv.add_theme_constant_override("separation", 4)
	rv.mouse_filter = Control.MOUSE_FILTER_PASS
	rec_panel.add_child(rv)
	_rec_title = Label.new()
	_rec_title.text = "경기 기록"
	_rec_title.add_theme_font_size_override("font_size", 14)
	_rec_title.add_theme_color_override("font_color", Color(0.95, 0.8, 0.25))
	_rec_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rv.add_child(_rec_title)
	_rec_scroll = ScrollContainer.new()
	_rec_scroll.custom_minimum_size = Vector2(276, 170)   # v0.8.147: 판 폭 300 에 맞춤
	_rec_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_rec_scroll.mouse_filter = Control.MOUSE_FILTER_STOP   # 스크롤 휠 활성 (v0.8.107)
	rv.add_child(_rec_scroll)
	_rec_box = VBoxContainer.new()
	_rec_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_rec_box.add_theme_constant_override("separation", 3)
	_rec_scroll.add_child(_rec_box)
	dice_label.size = Vector2(232, 180)
	dice_label.add_theme_font_size_override("font_size", 13)
	dice_label.add_theme_color_override("font_color", Color(1, 0.9, 0.4))
	add_child(dice_label)
	dice_label.visible = false   # v0.8.137: 판정 JSON 텍스트 제거

	# ── 미니맵 (v0.8.137) — 보드 9×15 축소판, 칸마다 선수 칩(ATK|DEF) ──
	#   경기장 배경 위에 떠 있으면 글씨가 묻혀서, 기록 창과 같은 스타일의 판을 깔아 준다
	_mini_panel = Panel.new()
	_no_mouse(_mini_panel)
	var mps := StyleBoxFlat.new()
	mps.bg_color = Color(0.07, 0.08, 0.11, 0.94)
	mps.border_color = Color(0.85, 0.86, 0.92, 1.0)
	mps.set_border_width_all(2)
	mps.set_corner_radius_all(6)
	_mini_panel.add_theme_stylebox_override("panel", mps)
	_mini_panel.position = Vector2(col_x, 342)   # v0.8.153: 기록 아래 · 폭은 점수판과 같은 300
	_mini_panel.size = Vector2(300, 476)
	add_child(_mini_panel)
	_mini_cap = Label.new()
	_no_mouse(_mini_cap)
	_mini_cap.text = "미니맵"
	_mini_cap.add_theme_font_size_override("font_size", 13)
	_mini_cap.add_theme_color_override("font_color", Color(0.95, 0.8, 0.25))
	_mini_cap.position = Vector2(col_x + 12, 348)
	add_child(_mini_cap)
	_mini_sub = Label.new()
	_no_mouse(_mini_sub)
	_mini_sub.text = "칸 안 두 숫자 = ATK / DEF"
	_mini_sub.add_theme_font_size_override("font_size", 10)
	_mini_sub.add_theme_color_override("font_color", Color(0.58, 0.61, 0.69))
	_mini_sub.position = Vector2(col_x + 64, 352)
	add_child(_mini_sub)
	minimap = Control.new()
	_no_mouse(minimap)
	minimap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	minimap.position = Vector2(col_x + 24, 370)
	minimap.size = Vector2(252, 420)   # v0.8.147: 미니맵 격자 폭은 그대로 252 — 넓어진 판 안에 가운데 정렬
	minimap.draw.connect(_draw_minimap)
	add_child(minimap)
	_mini_legend = Label.new()
	_no_mouse(_mini_legend)
	_mini_legend.text = "금색=ATK · 하늘색=DEF · 흰 점=공 소유 · 노랑 테두리=선택"
	_mini_legend.add_theme_font_size_override("font_size", 9)
	_mini_legend.add_theme_color_override("font_color", Color(0.58, 0.61, 0.69))
	_mini_legend.position = Vector2(col_x + 12, 798)
	add_child(_mini_legend)
	_build_deck_widget()   # v0.8.167: 미니맵 패널 아래 능력 카드 덱

	click_debug = Label.new()
	click_debug.position = Vector2(60, 6)
	click_debug.size = Vector2(420, 26)
	click_debug.add_theme_font_size_override("font_size", 13)
	click_debug.add_theme_color_override("font_color", Color(1, 0.3, 0.3))
	_no_mouse(click_debug)
	add_child(click_debug)
	click_debug.text = "클릭 카운터: 0 — 이 숫자가 안 바뀌면 에디터를 클릭 중"

	# ── 카드 오버레이 (옐로/레드) — 판정 시 중앙에 크게 표시 후 사라짐 (v0.8.0) ──
	card_overlay = Node2D.new()
	card_overlay.z_index = CARD_Z
	card_overlay.visible = false
	card_overlay.position = _cell_to_px(Vector2i(4, 7))
	card_overlay.draw.connect(func() -> void:
		card_overlay.draw_rect(Rect2(Vector2(-30, -45), Vector2(60, 90)), Color(1, 1, 0.25, 0.97))
		card_overlay.draw_rect(Rect2(Vector2(-30, -45), Vector2(60, 90)), Color(0.1, 0.1, 0.1), false, 4)
	)
	add_child(card_overlay)

	# ── v0.8.148: 방송 그래픽 바 내용물 — [A RED] 0 : 0 [B BLUE] / 1H 12' · 턴 3 / 20 · 하프 진행 바 ──
	#    바탕 판은 _turn_strip(300×124, (col_x,10)), 이 블록은 그 안 좌표계(0,0)~(300,124)에 얹는다
	scoreboard_root = Node2D.new()
	scoreboard_root.z_index = 20
	scoreboard_root.position = Vector2(ORIGIN.x + Board.WIDTH * CELL + 20, 10)   # v0.8.147: 컬럼(col_x=620)과 왼쪽 정렬
	add_child(scoreboard_root)
	var a_side := ColorRect.new()
	_no_mouse(a_side)
	a_side.position = Vector2(6, 6)
	a_side.size = Vector2(108, 34)
	a_side.color = Color(0.84, 0.23, 0.23, 0.95)
	scoreboard_root.add_child(a_side)
	var b_side := ColorRect.new()
	_no_mouse(b_side)
	b_side.position = Vector2(186, 6)
	b_side.size = Vector2(108, 34)
	b_side.color = Color(0.23, 0.44, 0.84, 0.95)
	scoreboard_root.add_child(b_side)
	var a_name := Label.new()
	_no_mouse(a_name)
	a_name.position = Vector2(6, 6)
	a_name.size = Vector2(108, 18)
	a_name.text = "A RED"
	a_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	a_name.add_theme_font_size_override("font_size", 13)
	a_name.add_theme_color_override("font_color", Color.WHITE)
	scoreboard_root.add_child(a_name)
	var b_name := Label.new()
	_no_mouse(b_name)
	b_name.position = Vector2(186, 6)
	b_name.size = Vector2(108, 18)
	b_name.text = "B BLUE"
	b_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b_name.add_theme_font_size_override("font_size", 13)
	b_name.add_theme_color_override("font_color", Color.WHITE)
	scoreboard_root.add_child(b_name)
	var score_lbl := Label.new()
	_no_mouse(score_lbl)
	score_lbl.name = "ScoreNum"
	score_lbl.position = Vector2(114, 6)
	score_lbl.size = Vector2(72, 34)
	score_lbl.text = "0 : 0"
	score_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	score_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	score_lbl.add_theme_font_size_override("font_size", 20)
	score_lbl.add_theme_color_override("font_color", Color(1, 1, 0.85))
	scoreboard_root.add_child(score_lbl)
	# 턴 인디케이터 — 현재 턴 팀 아래 흰 막대(점수 박스 안쪽)
	turn_ind_a = ColorRect.new()
	_no_mouse(turn_ind_a)
	turn_ind_a.position = Vector2(50, 36)
	turn_ind_a.size = Vector2(20, 4)
	turn_ind_a.color = Color(1, 1, 1, 0.95)
	scoreboard_root.add_child(turn_ind_a)
	turn_ind_b = ColorRect.new()
	_no_mouse(turn_ind_b)
	turn_ind_b.position = Vector2(230, 36)
	turn_ind_b.size = Vector2(20, 4)
	turn_ind_b.color = Color(1, 1, 1, 0.0)
	scoreboard_root.add_child(turn_ind_b)
	# 점수 줄과 턴 줄을 가르는 가는 구분선
	var sc_sep := ColorRect.new()
	_no_mouse(sc_sep)
	sc_sep.position = Vector2(10, 45)
	sc_sep.size = Vector2(280, 1)
	sc_sep.color = Color(1, 1, 1, 0.16)
	scoreboard_root.add_child(sc_sep)
	# 하프 배지 — 1H / 2H
	_turn_badge = Panel.new()
	_no_mouse(_turn_badge)
	var tbs := StyleBoxFlat.new()
	tbs.bg_color = Color(1.0, 0.84, 0.35)
	tbs.set_corner_radius_all(4)
	_turn_badge.add_theme_stylebox_override("panel", tbs)
	_turn_badge.position = Vector2(10, 50)
	_turn_badge.size = Vector2(46, 26)
	scoreboard_root.add_child(_turn_badge)
	_turn_badge_lbl = Label.new()
	_no_mouse(_turn_badge_lbl)
	_turn_badge_lbl.text = "1H"
	_turn_badge_lbl.position = Vector2.ZERO
	_turn_badge_lbl.size = Vector2(46, 26)
	_turn_badge_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_turn_badge_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_turn_badge_lbl.add_theme_font_size_override("font_size", 15)
	_turn_badge_lbl.add_theme_color_override("font_color", Color(0.08, 0.07, 0.05))
	_turn_badge.add_child(_turn_badge_lbl)
	# 분 표시 — 경기 기록의 분과 같은 값
	_turn_min_lbl = Label.new()
	_no_mouse(_turn_min_lbl)
	_turn_min_lbl.text = "1'"
	_turn_min_lbl.position = Vector2(64, 45)
	_turn_min_lbl.size = Vector2(96, 36)
	_turn_min_lbl.add_theme_font_size_override("font_size", 24)
	_turn_min_lbl.add_theme_color_override("font_color", Color(1.0, 0.97, 0.88))
	scoreboard_root.add_child(_turn_min_lbl)
	# 턴 카운터 — 턴 3 / 20
	_turn_lbl = Label.new()
	_no_mouse(_turn_lbl)
	_turn_lbl.text = "턴 1 / %d" % TurnMachine.TURNS_PER_HALF
	_turn_lbl.position = Vector2(170, 53)
	_turn_lbl.size = Vector2(120, 22)
	_turn_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_turn_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_turn_lbl.add_theme_font_size_override("font_size", 14)
	_turn_lbl.add_theme_color_override("font_color", Color(0.80, 0.83, 0.90))
	scoreboard_root.add_child(_turn_lbl)
	# 하프 진행 바 — 20칸 눈금, 지난 턴만큼 채워진다
	_turn_bar = TurnBar.new()
	_no_mouse(_turn_bar)
	_turn_bar.position = Vector2(10, 82)
	_turn_bar.size = Vector2(280, 8)
	_turn_bar.segments = TurnMachine.TURNS_PER_HALF
	scoreboard_root.add_child(_turn_bar)
	# v0.8.149: 팀 파울·카드 스탯 줄 — 구분선 + 좌(A)·우(B) 그룹

	# 주사위 오버레이 — 판정 시 중앙에 굴러가는 주사위 표시
	dice_overlay = Node2D.new()
	dice_overlay.z_index = DICE_Z
	dice_overlay.visible = false
	dice_overlay.position = _cell_to_px(Vector2i(4, 7))
	dice_overlay.draw.connect(func() -> void:
		# v0.8.151: 굴리는 팀의 유니폼 색 — A 빨강 / B 파랑
		var sz := 44.0
		var dc: Color = Color(0.84, 0.23, 0.23) if _dice_team == Board.Team.A else Color(0.23, 0.44, 0.84)
		dice_overlay.draw_rect(Rect2(Vector2(-sz / 2, -sz / 2), Vector2(sz, sz)), dc)
		dice_overlay.draw_rect(Rect2(Vector2(-sz / 2, -sz / 2), Vector2(sz, sz)), Color(1, 1, 1, 0.9), false, 3)
	)
	add_child(dice_overlay)
	dice_num = Label.new()
	dice_num.position = Vector2(-22, -16)
	dice_num.size = Vector2(44, 32)
	dice_num.add_theme_font_size_override("font_size", 24)
	dice_num.add_theme_color_override("font_color", Color(1, 1, 1))   # v0.8.151: 팀 색 바탕 위 흰 숫자
	dice_num.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	dice_overlay.add_child(dice_num)
	# v0.8.164: 두 번째 주사위 — 두 번 연속 굴림일 때 첫 주사위 옆에 나란히 서서 두 번째로 굴러간다
	dice_overlay2 = Node2D.new()
	dice_overlay2.z_index = DICE_Z
	dice_overlay2.visible = false
	dice_overlay2.position = _cell_to_px(Vector2i(4, 7))
	dice_overlay2.draw.connect(func() -> void:
		var sz2 := 44.0
		var dc2: Color = Color(0.84, 0.23, 0.23) if _dice_team == Board.Team.A else Color(0.23, 0.44, 0.84)
		dice_overlay2.draw_rect(Rect2(Vector2(-sz2 / 2, -sz2 / 2), Vector2(sz2, sz2)), dc2)
		dice_overlay2.draw_rect(Rect2(Vector2(-sz2 / 2, -sz2 / 2), Vector2(sz2, sz2)), Color(1, 1, 1, 0.9), false, 3))
	add_child(dice_overlay2)
	dice_num2 = Label.new()
	dice_num2.position = Vector2(-22, -16)
	dice_num2.size = Vector2(44, 32)
	dice_num2.add_theme_font_size_override("font_size", 24)
	dice_num2.add_theme_color_override("font_color", Color(1, 1, 1))
	dice_num2.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	dice_overlay2.add_child(dice_num2)

## 스타디움 배경 — 이미지의 잔디 영역을 보드 격자에 정확히 매핑해 배치 (v0.8.64)
## 보드와 같은 부모(스크립트 노드)에 두므로 _apply_fit의 확대·축소·이동을 항상 함께 따라간다 — 절대 틀어지지 않음
const STADIUM_TEX_SIZE := Vector2(1024, 640)
const STADIUM_GRASS := Rect2(0.29, 0.06, 0.34, 0.88)   # 이미지 안 잔디(경기장) 영역 비율

func _build_stadium_bg() -> void:
	var tex: Texture2D = _load_tex("assets/stadium_bg.png")
	if tex == null:
		print("[배경] stadium_bg.png 없음 — 기본 배경 유지")
		return
	var bg := Sprite2D.new()
	bg.texture = tex
	bg.centered = false
	bg.z_index = -10   # 보드·말·UI 전부 뒤
	bg.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	var grass_px := Rect2(STADIUM_GRASS.position.x * STADIUM_TEX_SIZE.x, STADIUM_GRASS.position.y * STADIUM_TEX_SIZE.y,
		STADIUM_GRASS.size.x * STADIUM_TEX_SIZE.x, STADIUM_GRASS.size.y * STADIUM_TEX_SIZE.y)
	var board_rect := Rect2(ORIGIN, Vector2(Board.WIDTH, Board.HEIGHT) * CELL)
	bg.scale = board_rect.size / grass_px.size            # 잔디 → 보드 정확히 덮기
	bg.position = board_rect.position - grass_px.position * bg.scale
	add_child(bg)
	RenderingServer.set_default_clear_color(Color(0.043, 0.05, 0.09))   # 이미지 외곽 도시 그리드의 남색과 동일 — 빈틈 무감각

## ── 클릭 처리 ──
func _on_piece_clicked(id: int) -> void:
	if game_over or half_cine:   # v0.8.139: 하프타임 연출 중 클릭 잠금
		return
	var p := _player_by_id(id)
	if p == null or not p.is_on_field():
		return
	# Area2D(input_event)와 보드 클릭 경로가 같은 말에 두 번 호출 — 첫 호출만 받는다 (v0.8.107)
	var now: int = Time.get_ticks_msec()
	if id == _last_click_id and now - _last_click_ms < 120:
		return
	_last_click_id = id
	_last_click_ms = now
	var hover_same: bool = bool(_hover_cd.get("shown", false)) and int(_hover_cd.get("pid", -1)) == p.id
	_kill_hover_now()   # 핀 전 호버 즉시 정리 (v0.8.107)
	_hover_lock_id = p.id   # 클릭 직후 같은 말의 재호버 차단 — 커서가 말을 떠날 때 해제 (v0.8.107)
	# 내 팀(현재 턴 팀) 말 클릭 → 선택
	if p.team == tm.current_team:
		if hover_same:
			_pin_snap(_pin_card, p)   # 호버 카드를 그 자리에서 핀 확정 — _update_info의 재 슬라이드 차단 (v0.8.107)
		selected_player = p
		selection_ring.position = _cell_to_px(p.pos)
		selection_ring.visible = true
		_update_info()
	else:
		# 상대 선수 클릭 → 상대 카드 고정(핀), 같은 선수 재클릭 시 해제 — 모든 턴에서 동작 (v0.8.90)
		if _opp_pin_id == p.id:
			_opp_pin_id = -1
			_hover_lock_id = -1   # 핀 해제 클릭 — 잠금 즉시 풀어 호버 복원 (v0.8.107)
			_card_out(_opp_pin_cd)
			_opp_ring_hide()
		else:
			_opp_pin_id = p.id
			_opp_ring_show(p)   # 상대 핀 테두리 — 청록 (v0.8.107)
			if hover_same:
				_pin_snap(_opp_pin_cd, p)   # 호버 카드를 그 자리에서 핀으로 — 재 슬라이드 인 모션 제거 (v0.8.107)
			else:
				_card_show(_opp_pin_cd, p)
		# 상대 말 클릭 + 내 말이 공 소지 + 인접 → 드리블 판정 (§6)

func _px_to_cell(px: Vector2) -> Vector2i:
	var rel := (to_local(px) - ORIGIN) / CELL
	return _view_cell(Vector2i(floori(rel.x), floori(rel.y)))   # v0.8.139: 화면 셀 → 논리 셀

func _occupant_at(cell: Vector2i) -> Player:
	for p: Player in tm.players:
		if p.is_on_field() and p.pos == cell:
			return p
	return null

func _player_by_id(id: int) -> Player:
	for p: Player in tm.players:
		if p.id == id:
			return p
	return null

## ── 키보드 단축키: P = 패스, S = 슛, E = 턴 종료, C = 카드 ──
var _hb_accum := 0.0

func _process(delta: float) -> void:
	_update_hover_card()   # 매 프레임 호버 감지 — 타이머·모션과 무관하게 항상 동작 (v0.8.107)
	_update_contact_hover()   # 대상이 여럿일 때 마우스 올라간 대상만 주사위 배지로 확대 (v0.8.121)
	_hb_accum += delta
	if _hb_accum >= 1.0:
		_hb_accum = 0.0
		var _mpoll := Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)
		print("[루프] 살아있음 ", int(Time.get_ticks_msec() / 1000.0), "초 경과, 클릭수=", click_count, ", 좌클릭눌림(폴링)=", _mpoll)

func _input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		_motion_seen += 1
		_update_hover_card()   # 모션 즉시 호버 갱신 — 폴링 타이머와 무관하게 반응 (v0.8.107)
	if event is InputEventKey and event.pressed:
		if click_debug != null:
			click_debug.text = "[키 입력 감지!] %s (코드 %d)" % [event.as_text(), event.keycode]
		print("[키] ", event.as_text())
	if event is InputEventMouseButton and event.pressed:
		click_count += 1
		if click_debug != null:
			click_debug.text = "클릭 %d @ %s" % [click_count, _px_to_cell(get_global_mouse_position())]
		print("[마우스] 클릭 감지 pos=", get_global_mouse_position())
		if _over_card_ui():   # 카드 위 클릭 — 보드 처리만 건너뛰고 이벤트는 GUI(칩·카드)로 정상 전달 (v0.8.53)
			return
	# v0.8.172: Esc — 일시정지 요청 (하프타임 연출·셋업 중에는 무시)
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		if not half_cine and (setup_screen == null or not setup_screen.visible):
			pause_requested.emit()
			get_viewport().set_input_as_handled()
		return
	if game_over or half_cine:   # v0.8.139: 하프타임 연출 중 입력 잠금
		return
	# ── 마우스 클릭: 빈 칸 이동 / 태클 / 드리블 (§6, §9) ──
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		# 정보 패널(우하단 버튼들) 위 클릭은 보드 조작으로 처리하지 않음 (v0.8.8)
		if info_panel != null and info_panel.visible and info_panel.get_global_rect().has_point(get_viewport().get_mouse_position()):
			return
		var cell: Vector2i = _px_to_cell(get_global_mouse_position())
		print("[클릭] cell=", cell, " selected=", selected_player.id if selected_player != null else -1, " moves_left=", tm.moves_left)
		# ── 킥오프 모드: 중앙 3x3 선수 선택 전까지 다른 조작 불가 ──
		if _handle_kickoff_click(cell):
			get_viewport().set_input_as_handled()
			return
		# ── 패스 모드: 초록 타깃 클릭 → 패스 실행 / 선택 선수 재클릭=선택 해제 / 그 외 → 모드 해제 ──
		if pass_mode:
			var pt = pass_cells.get(cell)
			if pt != null:
				_execute_pass(pt)
				_clear_hints()
			elif selected_player != null and cell == selected_player.pos:
				# v0.8.133: 패스 페이즈에서 선택 선수를 한 번 더 클릭 = 선택 해제 로직
				_clear_hints()
				_clear_selection()
				_clear_shot_donuts()
				if click_debug != null:
					click_debug.text = "선택 취소됨"
			else:
				_clear_hints()
			get_viewport().set_input_as_handled()
			return
		# ── 골대 도넛: 클릭=경로 프리뷰, 같은 도넛 재클릭=슛 발사 (v0.8.107) ──
		if _donut_cells.has(cell):
			if _preview_on and cell == _preview_goal:
				_clear_shot_donuts()
				_do_shot()
			else:
				_show_shot_preview(cell)
			get_viewport().set_input_as_handled()
			return
		elif _preview_on:
			_clear_shot_preview()  # 프리뷰 중 다른 곳 클릭 — 숨김 후 일반 처리 계속
		# ── 말 선택: 클릭 칸에 말이 있으면 직접 선택 (Area2D 우회 — v0.3.2 수정) ──
		if board.in_play(cell):
			var hit: Player = _occupant_at(cell)
			if hit != null:   # v0.8.107: 상대 말도 핀 경로로 — 선택 중 가드 제거
				if hit == selected_player:
					# v0.8.133: 선택한 선수를 다시 클릭 — 패스 가능하면 패스 페이즈로, 아니면 선택 취소
					if _can_enter_pass_phase(hit):
						_enter_pass_phase()
						get_viewport().set_input_as_handled()
						return
					if hit.team == tm.current_team and tm.ball.owner == hit and not tm.pass_used:
						_show_result("안내", { "message": "사거리 %d 안에 직선상 아군이 없어 패스 불가 — 선택 해제" % Rules.pass_range(hit, Rules.GK_PASS_BONUS_MAX) }, false)
					_clear_selection()
					_clear_shot_donuts()
					if click_debug != null:
						click_debug.text = "선택 취소됨"
					get_viewport().set_input_as_handled()
					return
				_on_piece_clicked(hit.id)
				if hit.team == tm.current_team:
					_show_move_hints()
					if click_debug != null:
						click_debug.text = "말 선택! id=%d (%s) @ %s" % [hit.id, hit.label(), cell]
					get_viewport().set_input_as_handled()
					return
				# 상대 클릭 — 핀 표시 후, 내 선수 선택 중이고 인접이면 아래 태클·드리블 블록으로 통과 (v0.8.107)
				if selected_player != null and selected_player != hit 						and board.manhattan_like_distance(selected_player.pos, cell) == 1:
					if click_debug != null:
						click_debug.text = "상대 핀 + 태클/드리블! id=%d @ %s" % [hit.id, cell]
					# return 하지 않음 — 아래 판정 블록이 이어서 처리
				else:
					if click_debug != null:
						click_debug.text = "상대 핀! id=%d (%s) @ %s" % [hit.id, hit.label(), cell]
					get_viewport().set_input_as_handled()
					return
		if board.in_play(cell) and selected_player != null and cell != selected_player.pos:
			var occupant: Player = _occupant_at(cell)
			if occupant == null:
				if selected_player.moved_this_turn:
					# 체스 기물처럼 — 이동 기회는 선수당 1회 (v0.8.17)
					_show_result("이동", { "ok": false, "message": "이번 턴에 이미 이동한 선수입니다" }, false)
				elif board.manhattan_like_distance(selected_player.pos, cell) == 1:
					var res: Dictionary = tm.move_player(selected_player, cell)
					if res.get("ok") == true:
						_move_piece_visual(selected_player)
						# v0.8.129: 실제 실행된 이동만 경기 기록에 (방송 타임라인)
						_show_result("이동", { "success": true, "message": "%s — 1칸 이동" % selected_player.label() }, true)
					else:
						_show_result("이동", res, res.get("ok") == true)
				elif board.manhattan_like_distance(selected_player.pos, cell) == 2 and tm.ball.owner != selected_player:
					var mid: Vector2i = _two_step_mid(selected_player.pos, cell)
					if mid == Vector2i(999, 999):
						_show_result("이동", { "ok": false, "message": "중간 칸이 막혀 2칸 이동 불가" }, false)
					else:
						var res2: Dictionary = tm.move_player(selected_player, cell, mid)
						if res2.get("ok") == true:
							_move_piece_visual(selected_player)
							_show_result("이동", { "success": true, "message": "%s — 2칸 이동" % selected_player.label() }, true)
						else:
							_show_result("이동", res2, res2.get("ok") == true)
				elif tm.ball.owner == selected_player:
					_show_result("이동", { "ok": false, "message": "공 소유 선수는 1칸만 이동 가능" }, false)
				else:
					_show_result("이동", { "ok": false, "message": "2칸 이동 경로가 아닙니다 — 2칸 내 빈 칸을 클릭하세요" }, false)
			elif occupant.team != selected_player.team and board.manhattan_like_distance(selected_player.pos, cell) == 1:
				if tm.moves_left <= 0:
					# 이동 소진 — 태클·드리블 시도 불가 (§5)
					_show_result("이동 소진", { "message": "이동 횟수가 남아있지 않습니다 — 태클·드리블 불가" }, false)
					_update_info()
					get_viewport().set_input_as_handled()
					return
				if tm.state == tm.State.GOAL_KICK and tm.ball.owner == selected_player:
					# 골킥 GK — 태클·드리블 불가, 패스만 (v0.8.2)
					_show_result("골킥", { "message": "GK는 골킥 시 패스만 가능합니다" }, false)
					_update_info()
					get_viewport().set_input_as_handled()
					return
				if tm.ball.owner == occupant:
					if selected_player.moved_this_turn:
						# v0.8.119: 이동한 선수는 태클 불가 (힌트·눈 배지도 안 뜨는 상태와 일치)
						_show_result("이동", { "message": "이번 턴에 이미 이동한 선수입니다 — 태클·드리블 불가 (패스는 가능)" }, false)
						_update_info()
						get_viewport().set_input_as_handled()
						return
					resolving = true
					ball_marker.visible = false  # 주사위·태클 모션 동안 공 표시 고정 (v0.8.48)
					var res2: Dictionary = tm.move_into_opponent(selected_player, occupant)
					var _rc: Dictionary = res2.get("result", res2)
					if str(_rc.get("outcome", "")) == "red":
						_apply_red_card(selected_player)
						_show_result("레드 카드", { "type": "레드 카드 — 퇴장" })
					var r2: Dictionary = res2.get("result", res2)
					var oc: String = str(r2.get("outcome", ""))
					# ① 주사위 확정 → ② 결과 표시·동기화 (v0.6.4)
					# v0.8.138: 1 vs 10 특례(auto=true)는 주사위를 굴리지 않았으므로 모션 없이 바로 처리
					var tackle_cont := func() -> void:
						resolving = false
						_show_result("태클", r2)
						# v0.8.130: 감정 이모트 — 성공은 별(태클러)·화남(소지자), 실패는 X
						if oc == "success":
							_emote(selected_player, "star")
							_emote(occupant, "anger")
						else:
							_emote(selected_player, "x")
						if oc == "success":
							swapping = true  # 모션 중 즉시 동기화 방지 (v0.8.48)
							_hit_stop(0.04, 0.1)      # v0.8.188: 태클 성공 순간
							# v0.8.192: 화면 진동은 _animate_swap 안에서 진행 방향(태클러→소지자)으로 준다
							_animate_swap(selected_player, occupant)  # 태클 성공 모션 — 실제 위치 교환이 일어난 판정에서만 (v0.8.108)
							get_tree().create_timer(0.55).timeout.connect(func() -> void:
								# 태클 모션 종료 후 공이 태클 선수에게 날아감 (성공 시에만)
								_update_ball_marker()
								if tm.ball.owner == selected_player:
									_fly_ball(_cell_to_px(occupant.pos), _cell_to_px(selected_player.pos), func() -> void:
										_end_turn_if_ball_stolen()
										_update_ball_marker())  # 공 비행 후 소유 마커 복원 (v0.8.108)
								else:
									_end_turn_if_ball_stolen())
						else:
							# v0.8.108: 태클 실패(옐로·프리킥·레드)는 데이터 위치가 바뀌지 않는다 —
							# 시각 말만 맞바꾸던 _animate_swap을 성공 판정으로 한정하고, 실패는 데이터 위치로
							# 재동기화한 뒤 찌르고 튕겨 돌아오는 모션만 재생 (말·선택 링 어긋남 방지)
							_on_action_resolved(r2)
							if oc != "red":
								_animate_dribble_fail(selected_player, occupant)
							if oc == "fail":
								# v0.8.149: 카드·프리킥 없는 1회째 실패 — 턴이 넘어가지 않고 같은 턴에 다시 태클할 수 있다
								_show_move_hints()
							else:
								_end_turn_if_ball_stolen("태클 실패 — 상대 턴")  # 공은 소지자 유지, 턴만 넘어감 (v0.8.110)
						if oc == "yellow" or oc == "red":
							var att2: Player = selected_player
							_show_card_animation(oc == "red", func() -> void:
								if oc == "red" and att2 != null:
									att2.sent_off = true
									var nd: Node2D = piece_nodes.get(att2.id)
									if nd != null:
										nd.visible = false
								_show_result("카드", { "type": "레드 카드 — 퇴장" if oc == "red" else "옐로 카드" })
								_update_info())
						_update_info()
					if bool(r2.get("auto", false)):
						tackle_cont.call()   # v0.8.138: 1 vs 10 — 주사위 없음
					else:
						# v0.8.151: 주사위 색 = 굴리는 팀 (수비수가 굴리는 경우면 상대 팀 색)
						var t_roller: int = occupant.team if str(r2.get("roller", "")) == "carrier" else selected_player.team
						# v0.8.165: 주사위는 굴리는 선수(대결하는 선수) 오른쪽에
						var t_anchor: Player = occupant if str(r2.get("roller", "")) == "carrier" else selected_player
						_dice_then(Dice.last_eye, Dice.last_is_sum, tackle_cont, 1.8, t_roller, 0, _cell_to_px(t_anchor.pos))
				elif tm.ball.owner == selected_player:
					var att: Player = selected_player
					var dfn: Player = occupant
					# v0.8.113: 드리블은 턴당 1회
					if tm.dribble_used:
						_show_result("드리블", { "message": "드리블은 한 턴에 한 번만 사용할 수 있습니다" }, false)
						_update_info()
						get_viewport().set_input_as_handled()
						return
					if selected_player.moved_this_turn:
						# v0.8.119: 이동한 선수는 드리블 불가 (힌트·눈 배지도 안 뜨는 상태와 일치)
						_show_result("이동", { "message": "이번 턴에 이미 이동한 선수입니다 — 태클·드리블 불가 (패스는 가능)" }, false)
						_update_info()
						get_viewport().set_input_as_handled()
						return
					# 수비 판정 통합 체계 (v1.12) — ATK>DEF: 성공 눈 DEF~ATK (양끝 포함) / ATK<DEF: 수비자 굴림 1~DEF 실패
					# v0.8.112: ATK == DEF (동률) — 굴려서 그 값(눈)이 나와야 성공
					# v0.8.138 특례(§3): 1 vs 10 이면 주사위 없이 1 쪽이 무조건 이긴다 (슛 제외)
					var auto_x: bool = Rules.is_1_vs_10(att.atk, dfn.def_)
					var eye: int = 0
					var success: bool = att.atk == 1
					if not auto_x:
						# ① 주사위 굴림 → 모션으로 눈 확정 → ② 성공/실패 동작 실행 (v0.6.3)
						eye = Dice.roll_d10()
						if att.atk > dfn.def_:
							success = eye >= dfn.def_ and eye <= att.atk
						elif att.atk == dfn.def_:
							success = eye == att.atk
						else:
							success = eye > dfn.def_
					tm.dribble_used = true   # v0.8.113: 시도한 턴부터 드리블 소진
					att.moved_this_turn = true   # v0.8.119: 드리블도 이동 1회로 소모 (성공 후 같은 선수 재이동 불가)
					_apply_dribble_result(att, dfn, eye, success, auto_x)
			_update_info()
		get_viewport().set_input_as_handled()
		return
	# ── 키보드 단축키: S=슛 C=카드 E=턴종료 (킥오프 중엔 차단) — 패스는 선택 선수 재클릭 (v0.8.133) ──
	if event is InputEventKey and event.pressed and not event.echo and not kickoff_mode and (setup_screen == null or not setup_screen.visible):
		match event.keycode:
			KEY_S:
				_do_shot()
			KEY_E:
				tm.end_turn_manually()
				_clear_selection()
				_update_info()
			KEY_C:
				_toggle_card_hand()


func _do_pass_menu() -> void:
	## 사거리 내 아군 중 첫 번째에게 패스 (실제 UI에서는 목록 선택)
	if tm.ball.owner == null or tm.ball.owner.team != tm.current_team:
		return
	if tm.pass_used:
		# 패스는 한 턴에 한 번 (v0.8.17)
		_show_result("패스", { "message": "패스는 한 턴에 한 번만 사용할 수 있습니다" }, false)
		_update_info()
		return
	if selected_player == null or selected_player != tm.ball.owner:
		# 패스는 공 소유 선수 선택 시에만 (v0.8.5)
		_show_result("패스", { "message": "공을 가진 선수를 선택한 후 P로 패스하세요" }, false)
		_update_info()
		return
	var targets: Array = Rules.pass_targets(board, tm.ball, tm.ball.owner, tm.players)
	if targets.is_empty():
		_show_result("패스", { "success": false, "reason": "no_target" }, false)
		return
	var res: Dictionary = tm.do_pass(targets[0])
	if res.get("ok") == true:
		_show_result("패스", res.get("result", res))
		# 수령 후 1칸 이동 자동 생략(추후 UI) — 바로 턴 유지
	_update_info()

func _do_shot() -> void:
	if tm.ball.owner == null or tm.ball.owner.team != tm.current_team:
		return
	if selected_player == null or selected_player != tm.ball.owner:
		# 슛은 공 소유 선수 선택 시에만 (v0.8.5)
		_show_result("슛", { "message": "공을 가진 선수를 선택한 후 S로 슛하세요" }, false)
		_update_info()
		return
	if tm.shot_occurred_this_turn:
		# 슛은 한 턴에 한 번 (v0.8.2) — 주사위 없이 안내만
		_show_result("슛", { "message": "슛은 한 턴에 한 번만 사용할 수 있습니다" }, false)
		_update_info()
		return
	var shooter: Player = tm.ball.owner
	var from_px: Vector2 = _cell_to_px(shooter.pos)
	var attacking_y: int = board.attack_goal_y[shooter.team]  # do_shot이 턴을 넘기기 전에 확정 (v0.8.6 버그 수정)
	resolving = true
	_clear_path_dots()
	var res: Dictionary = tm.do_shot()
	if str(res.get("reason", "")) == "out_of_range":
		# 유효 사거리 밖 — 슛 불가 (v0.8.157: 알림 없이 조용히 되돌린다)
		resolving = false
		_update_ball_marker()
		_update_info()
		return

	# v0.8.188: 슛 거리 — 멀수록 기를 오래 모으고 궤적도 더 크게 뜬다
	var shot_goal_px: Vector2 = _cell_to_px(Vector2i(4, attacking_y))
	var shot_dist: float = from_px.distance_to(shot_goal_px)
	_pending_shot_charge = _charge_time(shot_dist / float(CELL))
	_pending_shot_arc = clampf(shot_dist * 0.14, 30.0, 170.0)
	# ① 거리 주사위 모션 확정 → ② 결과 목적지로 공 비행 → ③ 결과 연출 (v0.8.6)
	# v0.8.151: 주사위 색 = 굴리는 팀
	# v0.8.153 수정: 슛의 GK 저지 눈금(5 ~ 슈터 ATK 보정 상한 = '골 눈')은 슈터 성공 범위 판정이다
	#   → 굴리는 쪽은 공격(슈터) 팀. 세이브(gk_save)도 그 성공 눈을 못 뽑은 것이라 같은 색.
	#   경로 수비수가 굴리는 차단(basis def)만 수비 팀 색.
	var s_roller: int = shooter.team
	# v0.8.158: basis def = 수비 쪽(경로 수비수 또는 GK)이 굴린 판정 → 그 팀 색
	# v0.8.162: GK 저지도 슈터가 굴리는 판정이 됐다 — basis def 는 경로 수비 차단에만 남는다
	if str(res.get("basis", "")) == "def":
		var s_blk = res.get("ball_owner")
		if s_blk != null:
			s_roller = s_blk.team
	var shot_done := func() -> void:
		resolving = false
		if res.get("goal") == true:
			# 골 — 공이 공격 골대로 날아간 뒤 배너·포메이션 리셋
			_fly_ball(from_px, _cell_to_px(Vector2i(4, attacking_y)), func() -> void:
				_hit_stop(0.09, 0.04)      # v0.8.188: 골 순간 히트 스톱
				_tremor(11.0, 0.42)        # v0.8.188: 골이 터진 슛 — 화면 진동
				_show_result("슛", res)
				_show_goal_banner()
				_goal_celebration(shooter)   # v0.8.130: 득점자 세리머니
				_on_action_resolved(res)
				_reset_positions_after_goal(res)
				_update_info())
		else:
			var fly_to: Player = res.get("ball_owner")
			if str(res.get("reason", "")) == "goal_line_out":
				_show_result("골라인 아웃", { "message": "거리 부족 — 공은 상대 GK 소유(골킥)" })
			else:
				_show_result("슛", res)
			# v0.8.152: GK 선방이면 골키퍼가 경로 칸으로 점프해 막는 연출 + 공도 그 칸에서 멈춘다
			# v0.8.153: 착지한 그 칸에 그대로 자리 잡는다(제자리 복귀 없음) · 칸이 막혀 있으면 그때만 복귀
			# v0.8.174: 다이빙은 공이 목표 칸 '한 칸 앞'에 왔을 때 시작한다 — 공이 먼저 날아오고,
			#  한 칸 앞에서 GK 가 뛰어들어 공이 도착하는 순간(= 착지) 잡는다 (_gk_save_fly)
			var save_cell := Vector2i(-1, -1)
			var save_stay := false
			var is_gk_save: bool = str(res.get("reason", "")) == "gk_save" and fly_to != null and fly_to.is_goalkeeper()
			if is_gk_save:
				save_cell = _gk_save_jump_target(shooter)
				save_stay = _gk_cell_free_for(fly_to, save_cell)
			if fly_to != null and fly_to != shooter:
				if is_gk_save and save_cell != Vector2i(-1, -1) and _gk_node_ready(fly_to):
					_gk_save_fly(from_px, fly_to, save_cell, save_stay, res)
				else:
					# 차단 — 결과 수령자(수비수·GK) 칸으로 공 비행 뒤 결과 반영
					_fly_ball(from_px, _cell_to_px(fly_to.pos), func() -> void:
						_hit_stop(0.045, 0.1)      # v0.8.188: 슛이 막히는 순간
						_tremor(4.0, 0.18)
						_on_action_resolved(res)
						_update_ball_marker()
						_update_info())
			else:
				_pending_shot_charge = 0.0
				_pending_shot_arc = 0.0
				_on_action_resolved(res)
				_update_info()
	var s_seq: Array = res.get("roll_seq", [])
	if not s_seq.is_empty():
		# v0.8.165: 슛 주사위 순차 연출 — 공격자에서 가까운 수비수부터 한 명씩, 통과하면 다음 주사위로
		_play_shot_rolls(s_seq, shot_done)
	elif res.has("eye") and int(res.get("rolls", 0)) > 0:
		var s_eye2: int = int(res.get("eye2", 0))
		_dice_then(int(res.get("eye", Dice.last_eye)), Dice.last_is_sum, shot_done, 2.6 if s_eye2 > 0 else 1.8, s_roller, s_eye2, _cell_to_px(shooter.pos))
	else:
		shot_done.call()   # 굴릴 주사위가 없으면 바로 결과

## ── 체스 스타일 힌트: 파랑=이동 가능 칸, 빨강=태클/드리블 상대, 초록=패스 타깃 ──
func _ensure_hints() -> void:
	if hint_root != null:
		return
	hint_root = Node2D.new()
	hint_root.name = "Hints"
	hint_root.z_index = 10
	add_child(hint_root)

func _clear_hints() -> void:
	pass_mode = false
	pass_cells.clear()
	_clear_pass_paths()
	for k: Vector2i in hint_nodes:
		hint_nodes[k].queue_free()
	hint_nodes.clear()
	for k2: int in contact_eye_nodes:
		contact_eye_nodes[k2].queue_free()
	contact_eye_nodes.clear()
	contact_targets.clear()
	_contact_hover_id = -1
	eye_list.clear()
	_shot_hint_cells.clear()
	_shot_eyes_on = false
	_contact_hint_cells.clear()   # v0.8.170
	_hidden_contact_cells.clear()  # v0.8.170
	_contact_marks_hidden = false  # v0.8.170
	_clear_gk_cover()   # v0.8.150: 경로 미리보기 GK 연출 정리

## v0.8.122: 코너 브래킷 공용 빌더 — 선택한 선수(노랑) / 고정한 상대(청록) / 패스 대상(초록) / 접촉 대상(초록·빨강) 공통
##  · 옅은 셀 틴트 + 네 모서리 ㄱ자(팔 15px, 두께 4px, 어두운 받침) — 말을 가리지 않는다
func _make_brackets(color: Color, w: float = CELL, tint_alpha: float = 0.13) -> Node2D:
	var box := Node2D.new()
	var tint := ColorRect.new()
	_no_mouse(tint)
	tint.position = Vector2(-w / 2.0, -w / 2.0)
	tint.size = Vector2(w, w)
	tint.color = Color(color.r, color.g, color.b, tint_alpha)
	box.add_child(tint)
	var arm := 15.0
	var bt := 4.0
	for sx: float in [-1.0, 1.0]:
		for sy: float in [-1.0, 1.0]:
			var hx0: float = (w / 2.0 - arm) if sx > 0.0 else -w / 2.0
			var hy0: float = (w / 2.0 - bt) if sy > 0.0 else -w / 2.0
			_br_bracket(box, Vector2(hx0, hy0), Vector2(arm, bt), color)
			var vx0: float = (w / 2.0 - bt) if sx > 0.0 else -w / 2.0
			var vy0: float = (w / 2.0 - arm) if sy > 0.0 else -w / 2.0
			_br_bracket(box, Vector2(vx0, vy0), Vector2(bt, arm), color)
	return box

## 은은한 펄스 — 트리에 붙인 뒤 호출
func _start_pulse(box: Node2D, lo: float = 0.72, dur: float = 0.75) -> void:
	if box == null or not box.is_inside_tree():
		return
	var pulse := box.create_tween().set_loops()
	pulse.tween_property(box, "modulate:a", lo, dur).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	pulse.tween_property(box, "modulate:a", 1.0, dur).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

func _br_bracket(box: Node2D, pos: Vector2, sz: Vector2, color: Color) -> void:
	## 코너 브래킷 막대 하나 — 잔디 위에서도 또렷하게 어두운 받침 1px + 본체
	var back := ColorRect.new()
	_no_mouse(back)
	back.position = pos + Vector2(0.0, 1.5)
	back.size = Vector2(sz.x + 1.0, sz.y + 1.0)
	back.color = Color(0.0, 0.0, 0.0, 0.55)
	box.add_child(back)
	var bar := ColorRect.new()
	_no_mouse(bar)
	bar.position = pos
	bar.size = sz
	bar.color = color
	box.add_child(bar)

func _set_hint(cell: Vector2i, color: Color, bordered: bool = false) -> void:
	if hint_root == null or hint_nodes.has(cell):
		return
	var box: Node2D
	if bordered:
		# v0.8.121/122: 코너 브래킷 + 옅은 셀 틴트 + 은은한 펄스 (공용 빌더)
		box = _make_brackets(color, CELL)
		box.position = _cell_to_px(cell)
		box.z_index = 10
		hint_root.add_child(box)
		_start_pulse(box)
	else:
		box = Node2D.new()
		box.position = _cell_to_px(cell)
		var inset := CELL * 0.2
		var w: float = CELL - inset * 2
		var r := ColorRect.new()
		_no_mouse(r)
		r.position = Vector2(-w / 2.0, -w / 2.0)
		r.size = Vector2(w, w)
		r.color = color
		box.add_child(r)
		box.z_index = 10
		hint_root.add_child(box)
	hint_nodes[cell] = box

## 접촉 대상의 굴림 판정 정보 — 성공 눈 목록 / 상태 색 / 요약 문구 (v0.8.121 분리)
##  · 초록 = 내가 굴려서 이 눈이면 성공 (성공 눈 범위, 양끝 포함 / 동률이면 그 눈 하나)
##  · 빨강 = 내 능력이 낮아 상대가 굴리는 경우 — 상대가 이 눈이면 상대 성공(= 내 시도 실패)
func _contact_roll_info(sel: Player, opp: Player) -> Dictionary:
	var mine: int = 0
	var theirs: int = 0
	if sel == tm.ball.owner and opp != tm.ball.owner:
		mine = sel.atk       # 드리블: 내 ATK vs 수비수 DEF
		theirs = opp.def_
	elif opp == tm.ball.owner and sel != tm.ball.owner:
		mine = sel.def_      # 태클: 내(태클러) DEF vs 소지자 ATK
		theirs = opp.atk
	else:
		return {}            # 드리블·태클 대상이 되는 상대가 아님
	return _roll_info_vals(mine, theirs, true)   # v0.8.138: 접촉(태클·드리블)은 1 vs 10 특례 적용

## 성공 눈 정보 — 내 값(a) vs 상대 값(d) (v0.8.124 분리: 접촉·슛 경로 공용)
##  · a > d : 초록 = 내가 굴려 d ~ a (양끝 포함) / a == d : 초록 = 그 눈 하나 / a < d : 빨강 = 상대가 굴려 1 ~ d
func _roll_info_vals(a: int, d: int, allow_extreme: bool = false) -> Dictionary:
	var eyes: Array = []
	var col := Color(0.45, 0.96, 0.55, 1.0)
	# v0.8.138 특례(§3): 1 과 10 이 맞붙으면 주사위 없이 1 쪽이 무조건 이긴다 — 슛·패스(allow_extreme=false)는 제외
	if allow_extreme and Rules.is_1_vs_10(a, d):
		var win: bool = a == 1
		return { "eyes": [], "col": Color(0.45, 0.96, 0.55, 1.0) if win else Color(1.0, 0.36, 0.36, 1.0),
			"text": "무조건 성공" if win else "무조건 실패", "a": a, "d": d, "auto": true }
	if a > d:
		for e: int in range(d, a + 1):
			eyes.append(e)
	elif a == d:
		eyes.append(a)       # 동률 — 그 값(눈) 하나만 성공
	else:
		col = Color(1.0, 0.36, 0.36, 1.0)   # 상대가 굴림 — 상대 성공 눈 = 1 ~ d
		for e: int in range(1, d + 1):
			eyes.append(e)
	var txt: String = str(eyes[0]) if eyes.size() == 1 else "%d~%d" % [eyes[0], eyes[eyes.size() - 1]]
	return { "eyes": eyes, "col": col, "text": txt, "a": a, "d": d }

## 대상 머리 위 성공 조건 주사위 눈 표시 (v0.8.116 · v0.8.121 요약 캡슐 · v0.8.124 a/d 직접 받음)
##  · compact_mode=true → "1~7" 요약 캡슐(폭 36~52px, 칸 안에 들어가 겹치지 않음)
##  · compact_mode=false → 주사위 눈 전부(한 줄 5개, 그 이상은 두 줄)
func _set_contact_eyes(opp: Player, a: int, d: int, compact_mode: bool = false, extreme: bool = false) -> void:
	if hint_root == null or contact_eye_nodes.has(opp.id):
		return
	var info: Dictionary = _roll_info_vals(a, d, extreme)
	var grid := EyeChipGrid.new()
	_no_mouse(grid)
	grid.eyes = info["eyes"]
	grid.col = info["col"]
	grid.compact = compact_mode
	grid.range_text = info["text"]
	if bool(info.get("auto", false)):
		grid.auto_text = str(info["text"])   # v0.8.138: 1 vs 10 — 눈 대신 "무조건 성공/실패" 캡슐
		compact_mode = false
	var gs: Vector2 = grid.total_size()
	grid.custom_minimum_size = gs
	grid.size = gs
	# 꼬리 끝을 말 머리 위(칸 중앙 -10px)에 붙이고 가로 가운데 정렬 — 픽셀 크리스프하게 반올림
	grid.position = (_cell_to_px(opp.pos) + Vector2(-gs.x / 2.0, -10.0 - gs.y)).round()
	grid.z_as_relative = false
	grid.z_index = EYE_Z   # v0.8.163: 말·공 위 (예전 hint_root(10)+25=35 → 말 40~57 아래였음)
	grid.pivot_offset = Vector2(gs.x / 2.0, gs.y)   # 꼬리 끝을 축으로 팝
	grid.scale = Vector2(0.86, 0.86) if compact_mode else Vector2(0.72, 0.72)
	grid.modulate = Color(1, 1, 1, 0)
	hint_root.add_child(grid)
	var tw := grid.create_tween().set_parallel(true)
	tw.tween_property(grid, "scale", Vector2.ONE, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(grid, "modulate:a", 1.0, 0.10)
	if compact_mode:
		# 요약 캡슐은 은은하게 — 호버로 확대된 대상이 도드라지도록
		var dim := grid.create_tween()
		dim.tween_interval(0.18)
		dim.tween_property(grid, "modulate:a", 0.66, 0.12)
	contact_eye_nodes[opp.id] = grid

## eye_list 기준으로 배지 노드 재생성 — 대상이 여럿이면 호버된 대상만 주사위 배지 (v0.8.121/124)
func _rebuild_eye_markers() -> void:
	for k2: int in contact_eye_nodes:
		contact_eye_nodes[k2].queue_free()
	contact_eye_nodes.clear()
	if hint_root == null or eye_list.is_empty():
		return
	var multi: bool = eye_list.size() > 1
	for e: Dictionary in eye_list:
		var p: Player = e["p"]
		_set_contact_eyes(p, int(e["a"]), int(e["d"]), multi and p.id != _contact_hover_id, bool(e.get("extreme", false)))

## 접촉 대상(태클·드리블) 배지 다시 그리기 (v0.8.121 → v0.8.124 eye_list 사용)
func _rebuild_contact_eyes() -> void:
	eye_list.clear()
	if hint_root != null and selected_player != null:
		for opp: Player in contact_targets:
			if opp.is_goalkeeper():
				continue   # v0.8.166: 골키퍼 머리 위 성공 눈 배지 없음
			var info: Dictionary = _contact_roll_info(selected_player, opp)
			if not info.is_empty():
				eye_list.append({ "p": opp, "a": int(info["a"]), "d": int(info["d"]), "extreme": bool(info.get("auto", false)) })
	_rebuild_eye_markers()

## 마우스가 올라간 대상 추적 — 바뀔 때만 배지 재구성 (v0.8.121)
func _update_contact_hover() -> void:
	if eye_list.size() <= 1:
		return
	var hid: int = -1
	if not _over_card_ui():
		var c: Vector2i = _px_to_cell(get_global_mouse_position())
		for e: Dictionary in eye_list:
			var t: Player = e["p"]
			if t.pos == c:
				hid = t.id
				break
	if hid != _contact_hover_id:
		_contact_hover_id = hid
		_rebuild_eye_markers()

func _show_move_hints() -> void:
	_clear_hints()
	if selected_player == null or game_over:
		return
	if selected_player.moved_this_turn:
		# 체스 기물처럼 — 이미 이동한 선수는 이동·태클·드리블 불가 (v0.8.17 · v0.8.119: 태클·드리블도 이동 1회로 소모)
		_show_result("이동", { "message": "이번 턴에 이미 이동한 선수입니다 — 태클·드리블 불가 (패스는 가능)" }, false)
		return
	_update_player_panel()
	if tm.moves_left <= 0:
		# 이동 횟수 소진 — 이동 경로 표시 없음 (v0.8.0)
		_show_result("이동", { "message": "이동 횟수를 모두 사용했습니다" }, false)
		return
	if tm.state == tm.State.GOAL_KICK and selected_player == tm.ball.owner:
		# 골킥 GK — 이동 불가, 패스 전용 (v0.8.2)
		_show_result("골킥", { "message": "GK는 골킥 시 패스만 가능합니다 (P)" }, false)
		return
	for dx: int in range(-1, 2):
		for dy: int in range(-1, 2):
			if dx == 0 and dy == 0:
				continue
			var c: Vector2i = selected_player.pos + Vector2i(dx, dy)
			if not board.in_play(c):
				continue
			if _occupant_at(c) == null:
				_set_hint(c, Color(0.25, 0.55, 1.0, 0.4))

	# v0.8.121/170: 접촉 대상(드리블·태클 가능 상대) 코너 브래킷 + 성공 눈 배지 — 빈 칸 힌트와 분리
	_show_contact_marks()

	# 공 미소유 선수 — 2칸 이동 힌트(옅은 파랑): 직선·대각 혼합 2스텝, 중간 칸 비어 있어야 함 (v0.8.17)
	if tm.ball.owner != selected_player and tm.moves_left > 0:
		for dx2 in range(-2, 3):
			for dy2 in range(-2, 3):
				if maxi(absi(dx2), absi(dy2)) != 2:
					continue
				var c2: Vector2i = selected_player.pos + Vector2i(dx2, dy2)
				if board.in_play(c2) and _occupant_at(c2) == null and _two_step_mid(selected_player.pos, c2) != Vector2i(999, 999):
					_set_hint(c2, Color(0.25, 0.55, 1.0, 0.22))

## v0.8.170: 접촉(드리블·태클) 대상 한 칸 — 상대 칸 코너 브래킷 + 대상 목록 기록 (빈 칸 이동 힌트와 분리)
func _add_contact_bracket(occ: Player, c: Vector2i) -> void:
	# v0.8.114: 공 소유 선수의 드리블이 이번 턴에 소진됐으면 드리블 대상(상대 칸) 힌트 미표시
	if selected_player == tm.ball.owner and tm.dribble_used:
		return
	# v0.8.166: 골키퍼 머리 위 성공 눈 배지(1~5) 삭제 — GK 는 슛 저지 전용 배지만 쓴다
	if occ.is_goalkeeper():
		_set_hint(c, Color(0.95, 0.95, 0.95, 0.95), true)
		_contact_hint_cells.append(c)
		return
	# v0.8.121: 꽉 찬 검정 테두리 → 상태 색 코너 브래킷 (초록=내 굴림 / 빨강=상대 굴림, 머리 위 배지 색과 동일)
	var cinfo: Dictionary = _contact_roll_info(selected_player, occ)
	var bcol: Color = cinfo["col"] if not cinfo.is_empty() else Color(0.95, 0.95, 0.95, 1.0)
	_set_hint(c, Color(bcol.r, bcol.g, bcol.b, 0.95), true)
	_contact_hint_cells.append(c)
	if not cinfo.is_empty():
		contact_targets.append(occ)

## v0.8.170: 선택 선수의 인접 상대(드리블·태클 대상) 브래킷 + 성공 눈 배지 표시 (호버 확대 포함)
##  슛 경로를 켜는 동안에는 _hide_contact_marks() 로 숨기고, 끄면 이 함수로 복원한다.
func _show_contact_marks() -> void:
	if selected_player == null or game_over or hint_root == null:
		return
	if selected_player.moved_this_turn or tm.moves_left <= 0:
		return
	if tm.state == tm.State.GOAL_KICK and selected_player == tm.ball.owner:
		return
	contact_targets.clear()
	_contact_hint_cells.clear()
	_hidden_contact_cells.clear()
	for dx: int in range(-1, 2):
		for dy: int in range(-1, 2):
			if dx == 0 and dy == 0:
				continue
			var c: Vector2i = selected_player.pos + Vector2i(dx, dy)
			if not board.in_play(c):
				continue
			var occ: Player = _occupant_at(c)
			if occ == null or occ.team == selected_player.team:
				continue
			_add_contact_bracket(occ, c)
	_contact_marks_hidden = false
	# v0.8.121: 대상이 하나면 주사위 배지, 여럿이면 요약 캡슐 + 호버 대상만 확대
	_rebuild_contact_eyes()

## v0.8.170: 슛 경로 표시 중 — 드리블·태클 가능 주사위 안내(코너 브래킷 + 머리 위 눈 배지)를 숨긴다.
##  contact_targets 는 남겨 두어, 경로를 닫으면 _show_contact_marks() 가 그대로 복원한다.
func _hide_contact_marks() -> void:
	if _contact_marks_hidden:
		return
	# 숨기기 직전 상태를 스냅샷 — 경로를 닫으면 '숨겼던 그대로' 되돌린다 (지금 선택된 선수 기준으로 새로 만들지 않음)
	_hidden_contact_cells.clear()
	for c0: Vector2i in _contact_hint_cells:
		_hidden_contact_cells.append(c0)
		if hint_nodes.has(c0):
			hint_nodes[c0].queue_free()
			hint_nodes.erase(c0)
	_contact_hint_cells.clear()
	for k2: int in contact_eye_nodes:
		contact_eye_nodes[k2].queue_free()
	contact_eye_nodes.clear()
	eye_list.clear()
	_contact_hover_id = -1
	_contact_marks_hidden = true

## v0.8.170: 숨겨 둔 접촉 안내를 스냅샷 그대로 복원 (슛 경로 미리보기가 아닐 때만)
func _restore_contact_marks() -> void:
	if not _contact_marks_hidden:
		return
	_contact_marks_hidden = false
	var cells: Array[Vector2i] = _hidden_contact_cells.duplicate()
	_hidden_contact_cells.clear()
	contact_targets.clear()
	_contact_hint_cells.clear()
	if selected_player == null or game_over or hint_root == null:
		return
	for c0: Vector2i in cells:
		var occ: Player = _occupant_at(c0)
		if occ == null or occ.team == selected_player.team:
			continue
		_add_contact_bracket(occ, c0)
	_rebuild_contact_eyes()

## 패스 경로 점선 표시 정리 (v0.8.125)
func _clear_pass_paths() -> void:
	for n: Node2D in _pass_path_nodes:
		n.queue_free()
	_pass_path_nodes.clear()

## 패스 가능한 아군마다 경로를 슛 경로처럼 점선 사각형 + 화살표로 표시 (v0.8.125)
func _show_pass_paths(passer: Player, targets: Array) -> void:
	_clear_pass_paths()
	if passer == null:
		return
	for t: Player in targets:
		var pp: Dictionary = board.pass_path(passer.pos, t.pos)
		var cells: Array = []
		for c: Vector2i in pp["cells"]:
			cells.append(c)
		cells.append(t.pos)
		var pv := ShotPreview.new()
		pv.col = Color(0.35, 0.95, 0.55, 0.95)   # 패스 = 초록 (대상 브래킷과 같은 색)
		pv.cells = _view_cells(cells)   # v0.8.139: 뷰 플립 반영
		pv.from_pt = _view_cell_px(passer.pos)
		pv.position = ORIGIN
		pv.cell_size = float(CELL)
		pv.z_index = 15
		add_child(pv)
		_pass_path_nodes.append(pv)

## 패스 경로 위 '최강 수비수'에게 성공 눈 배지 + 코너 브래킷 (v0.8.126) — 슛 경로와 같은 방식
##  · 규칙(§7): 패스 차단은 경로 위 가장 높은 DEF 한 명 기준 — 그 수비수에게만 표시(패서 ATK vs 그 DEF)
func _show_pass_eyes(passer: Player, targets: Array) -> void:
	if passer == null or hint_root == null:
		return
	var seen := {}
	for t: Player in targets:
		var pp: Dictionary = board.pass_path(passer.pos, t.pos)
		var best_def: int = 0
		var blocker: Player = null
		for cell: Vector2i in pp["cells"]:
			var d: Player = _occupant_at(cell)
			if d == null or d.team == passer.team:
				continue
			if d.is_goalkeeper():
				continue   # v0.8.166: 골키퍼 머리 위 성공 눈 배지(1~5) 없음
			if d.def_ > best_def:
				best_def = d.def_
				blocker = d
		if blocker == null or seen.has(blocker.id):
			continue
		seen[blocker.id] = true
		var info: Dictionary = _roll_info_vals(passer.atk, best_def)
		eye_list.append({ "p": blocker, "a": int(info["a"]), "d": int(info["d"]) })
		if not hint_nodes.has(blocker.pos):
			var bc: Color = info["col"]
			_set_hint(blocker.pos, Color(bc.r, bc.g, bc.b, 0.95), true)
	_rebuild_eye_markers()

## v0.8.133: 패스 페이즈 진입 조건 — 선택 선수가 공 소유자이고 이번 턴 패스 미사용 + 사거리 내 타깃 존재
func _can_enter_pass_phase(p: Player) -> bool:
	if p == null or pass_mode:
		return false
	if p.team != tm.current_team or tm.ball.owner != p:
		return false
	if tm.pass_used:
		return false
	# v0.8.176: 골키퍼는 패스 주사위(+1~5)로 사거리가 늘 수 있어 최대 보정까지 보고 진입을 허용한다
	return not Rules.pass_targets(board, tm.ball, p, tm.players, Rules.GK_PASS_BONUS_MAX).is_empty()

## v0.8.133: 패스 페이즈 — 선택한 선수를 다시 클릭했을 때만 진입 (P 키 즉시 표시 제거)
## v0.8.176: 골키퍼가 공을 가지고 있으면 패스 주사위(d10)를 먼저 굴린다 — 1~5 면 그 수만큼 사거리 +
func _enter_pass_phase() -> void:
	var passer: Player = tm.ball.owner
	if passer == null:
		return
	if passer.is_goalkeeper():
		_gk_pass_phase(passer)
		return
	_open_pass_phase(0)

## v0.8.176: 골키퍼 패스 — 패스 주사위를 굴려(턴에 한 번, 패스 페이즈를 껐다 켜도 같은 눈) 보정 사거리로 패스 페이즈를 연다
func _gk_pass_phase(passer: Player) -> void:
	var fresh := _gk_pass_eye <= 0
	if fresh:
		_gk_pass_eye = Dice.roll_d10()
	var eye: int = _gk_pass_eye
	var bonus: int = Rules.gk_pass_bonus(eye)
	print("[패스] GK 패스 주사위=", eye, " 추가 사거리=", bonus)
	if fresh:
		# 주사위 오버레이가 끝난 뒤 패스 페이즈 (그동안 입력 잠금)
		resolving = true
		var open_after := func() -> void:
			resolving = false
			_open_pass_phase(bonus)
		_dice_then(eye, false, open_after, 1.8, passer.team, 0, _cell_to_px(passer.pos))
		return
	_open_pass_phase(bonus)

## v0.8.176: 패스 페이즈 표시 — gk_bonus 는 골키퍼 패스 주사위 보정(일반 선수는 0)
func _open_pass_phase(gk_bonus: int = 0) -> void:
	var passer: Player = tm.ball.owner
	if passer == null:
		return
	var rng: int = Rules.pass_range(passer, gk_bonus)
	var targets: Array = Rules.pass_targets(board, tm.ball, passer, tm.players, gk_bonus)
	_clear_hints()
	var rng_txt: String = "사거리 %d" % rng
	if passer.is_goalkeeper():
		if gk_bonus > 0:
			rng_txt = "골키퍼 패스력 %d + 주사위 %d = 사거리 %d" % [Rules.GK_PASS_BASE, gk_bonus, rng]
		else:
			rng_txt = "골키퍼 패스력 %d (주사위 %d — 추가 없음) = 사거리 %d" % [Rules.GK_PASS_BASE, _gk_pass_eye, rng]
	if targets.is_empty():
		_show_result("안내", { "message": "%s 안에 직선상 아군이 없습니다 — 패스 불가. 행동이 남지 않으면 E(턴종료)를 누르세요" % rng_txt }, false)
		return
	print("[패스] passer=", passer.label(), " 사거리=", rng, " 타깃=", targets.map(func(p): return p.label()))
	for t: Player in targets:
		pass_cells[t.pos] = t
		_set_hint(t.pos, Color(0.3, 0.95, 0.5, 0.95), true)   # v0.8.122: 초록 코너 브래킷 (말을 가리지 않음)
	# v0.8.125: 슛 경로처럼 패스 경로도 점선 사각형 + 화살표로 표시
	_show_pass_paths(passer, targets)
	# v0.8.126: 경로 위 최강 수비수에게 성공 눈 배지 + 코너 브래킷 (슛 경로와 동일)
	_show_pass_eyes(passer, targets)
	pass_mode = true
	_show_result("패스", { "message": "%s — 초록 표시 선수를 클릭해 패스 (선수 한 번 더 클릭=선택 해제)" % rng_txt }, false)

func _execute_pass(pt: Player) -> void:
	var passer: Player = tm.ball.owner
	if passer == null:
		return
	var from_px := _cell_to_px(passer.pos)
	_kick_motion(passer)
	_clear_selection()
	_update_info()
	# 경로상 상대 수비수가 있는지 미리 계산 (§7: 있을 때만 차단 주사위)
	var has_blocker := false
	var pp: Dictionary = board.pass_path(passer.pos, pt.pos)
	var path: Array[Vector2i] = pp["cells"]
	for cell: Vector2i in path:
		for p: Player in tm.players:
			if p.is_on_field() and p.team != passer.team and p.pos == cell:
				has_blocker = true
				break
		if has_blocker:
			break
	resolving = true
	var res: Dictionary = tm.do_pass(pt)
	var r: Dictionary = res.get("result", res)
	var to_p: Player = pt if r.get("success") == true else r.get("interceptor")
	if to_p == null:
		# 직선 경로 자체가 무효한 예외 — 모션 없이 결과만
		resolving = false
		_show_result("패스", r)
		_on_action_resolved(r)
		_update_ball_marker()
		_update_info()
		return
	var finish := func() -> void:
		resolving = false
		_show_result("패스", r)
		# v0.8.130: 성공은 받는 선수 별 / 차단은 인터셉터 별 + 패서 화남
		if r.get("success") == true:
			_emote(to_p, "star")
		else:
			_emote(to_p, "star")
			_emote(passer, "anger")
		_fly_ball(from_px, _cell_to_px(to_p.pos), func() -> void:
			_on_action_resolved(r)
			_update_ball_marker()
			_end_turn_if_ball_stolen()  # 차단 성공 = 공 뺏김 → 즉시 상대 턴 (v0.8.3)
			_update_info())
	if has_blocker:
		# ① 차단 주사위 확정 → ② 공 비행 (단일 모션 체인)
		# v0.8.151: 주사위 색 = 굴리는 팀 (패서 ATK < 수비 DEF 면 차단 수비수가 굴린다)
		var p_roller: int = passer.team
		var p_anchor: Player = passer
		if str(r.get("basis", "")) == "def":
			var p_blk = r.get("interceptor")
			if p_blk != null:
				p_roller = p_blk.team
				p_anchor = p_blk
		# v0.8.165: 주사위는 굴리는 선수(대결하는 선수) 오른쪽에
		_dice_then(Dice.last_eye, Dice.last_is_sum, finish, 1.8, p_roller, 0, _cell_to_px(p_anchor.pos))
	else:
		# 차단 수비수 없음 — 주사위 없이 바로 공 비행 (§7 규정)
		finish.call()


## ── 말 그리기 순서 (v0.8.127): 선수 말은 그라운드의 모든 UI(힌트·링·경로·배지)보다 항상 위 ──
##    그라운드 UI: 힌트 10 · 도넛 12 · 경로 15 · 링 18 · 이펙트 20 · 눈 배지 25(힌트 10 기준 상대 → 35) / 모달: 주사위 70 · 카드 72
const PIECE_Z := 40          # 말 기본 z — 줄(y)마다 +0..17 → 40~57
const PIECE_TOP_Z := 58      # 모션 중 말(이동·스왑·드리블 실패) 임시 z — 다른 말 위
const SHAKE_DIR_ACTION := 5.0   # v0.8.192: 태클·드리블 성공 — 진행 방향으로 5px 쓸렸다 잦아들며 복귀 (골 진동 11px 보다 작게)
const SHAKE_DIR_MOVE := 1.8     # v0.8.192: 일반 이동 — 같은 방향이되 태클·드리블보다 더 작게
const BALL_Z := 60           # 공 — 말 위
const DICE_Z := 70           # 주사위 오버레이 — 말 위
const CARD_Z := 72           # 카드 오버레이 — 말 위
const EMOTE_Z := 64          # 머리 위 감정 이모트 — 말·공 위, 모달 아래 (v0.8.130)
const EYE_Z := 66            # v0.8.163: 주사위 눈 배지(접촉·GK) — 말·공·이모트 위, 주사위(70)·카드(72) 아래. z_as_relative=false 절대값
const EMOTE_COL := {
	"star": Color(1.0, 0.86, 0.3), "anger": Color(1.0, 0.42, 0.36), "sweat": Color(0.55, 0.82, 1.0),
	"heart": Color(1.0, 0.45, 0.55), "dots": Color(0.85, 0.88, 0.95), "x": Color(1.0, 0.45, 0.4),
}

## 아래쪽(큰 y) 말이 위 — 겹침 시 자연스러운 앞뒤 관계
func _row_z(node: Node2D) -> void:
	node.z_index = PIECE_Z + clampi(int(node.position.y / 60.0), 0, 17)

func _row_z_val(y: float) -> int:
	return PIECE_Z + clampi(int(y / 60.0), 0, 17)

## ── 창 크기 자동 맞춤: 콘텐츠(1240x600 설계)를 창에 맞게 등비 축소/확대 + 중앙 정렬 ──
const CONTENT_MIN := Vector2(60, -10)
const CONTENT_SIZE := Vector2(860.0, 1020.0)   # v0.8.147: 컬럼 폭 300(점수판 폭)에 맞춰 오른쪽 여백 확보

func _apply_fit() -> void:
	var ws := Vector2(get_window().size)
	var s: float = minf((ws.x - 8.0) / CONTENT_SIZE.x, (ws.y - 8.0) / CONTENT_SIZE.y)   # 여백 최소화 — 화면을 최대한 채움 (v0.8.63)
	s = clampf(s, 0.3, 3.0)
	scale = Vector2(s, s)
	position = ((ws - CONTENT_SIZE * s) / 2.0 - CONTENT_MIN * s).floor()
	position.x += 140.0  # 선수 카드 외 전체 항목을 오른쪽 끝까지 이동 — 카드 공간 최대 확보 (v0.8.55, CanvasLayer 카드는 미영향)

func _on_ball_pickup(p: Player) -> void:
	_show_result("공 획득", { "message": "%s이(가) 자유 공을 획득했습니다" % p.label() })
	_update_info()

## ── 킥오프: 중앙 점 기준 3x3 안의 자기 팀 선수 선택 → 공 이동·점유 후 시작 ──
const CENTER := Vector2i(4, 7)

var kickoff_fallback: Player = null  # 3x3 내 아군 없을 때 최근접 아군 대체 (v0.8.23)

func _begin_kickoff() -> void:
	kickoff_mode = true
	ball_node.visible = true
	_clear_selection()
	_clear_hints()
	kickoff_fallback = null
	var has_inner := false
	for dx: int in range(-1, 2):
		for dy: int in range(-1, 2):
			var c: Vector2i = CENTER + Vector2i(dx, dy)
			if not board.in_play(c):
				continue
			var occ: Player = _occupant_at(c)
			if occ != null and occ.team == tm.current_team:
				has_inner = true
				# v0.8.123: 초록 채운 칸 → 초록 코너 브래킷 (파랑 빈 칸 힌트는 제거)
				_set_hint(c, Color(0.3, 0.95, 0.5, 0.95), true)
	if not has_inner:
		# 중앙 3x3 안에 아군이 없으면 가장 가까운 아군으로 대체 (§10) — 진행 멈춤 방지 (v0.8.23)
		var best: Player = null
		var bd: int = 999
		for p: Player in tm.players:
			if p.is_on_field() and p.team == tm.current_team:
				var d: int = board.manhattan_like_distance(p.pos, CENTER)
				if d < bd:
					bd = d
					best = p
		if best != null:
			kickoff_fallback = best
			_set_hint(best.pos, Color(0.3, 0.95, 0.5, 0.95), true)   # v0.8.123: 초록 코너 브래킷
			_show_result("킥오프", { "message": "중앙 3x3에 아군이 없어 최근접 %s(이)가 킥오프합니다 — 초록 브래킷 클릭" % best.label() }, false)
			_update_info()
			return
	_show_result("킥오프", { "message": "중앙 3x3 안의 우리 팀 선수를 클릭해 킥오프하세요 (초록 브래킷)" }, false)

func _handle_kickoff_click(cell: Vector2i) -> bool:
	if not kickoff_mode:
		return false
	var hit: Player = _occupant_at(cell)
	var ok_kick: bool = hit != null and hit.team == tm.current_team \
			and ((absi(cell.x - CENTER.x) <= 1 and absi(cell.y - CENTER.y) <= 1) or hit == kickoff_fallback)
	if ok_kick:
		tm.ball.with_owner(hit)
		kickoff_mode = false
		_clear_hints()
		# 공 비행 모션: 중앙 → 선택 선수 칸 (v0.5.2)
		ball_flying = true
		ball_node.visible = true
		ball_node.z_index = BALL_Z
		ball_marker.visible = false
		var from_px := _cell_to_px(CENTER)
		ball_node.position = from_px
		var fly := create_tween()
		fly.tween_property(ball_node, "position", _cell_to_px(hit.pos), maxf(0.15, from_px.distance_to(_cell_to_px(hit.pos)) * 0.0025)) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		fly.tween_callback(func() -> void:
			ball_flying = false
			ball_node.z_index = BALL_Z
			ball_node.visible = false
			_update_ball_marker()
			_update_info())
		_on_piece_clicked(hit.id)
		_show_move_hints()
		_show_result("킥오프", { "message": "%s이(가) 공을 점유하고 경기 시작" % hit.label() })
		_update_info()
	else:
		_show_result("킥오프", { "message": "초록 브래킷(중앙 3x3 내 우리 팀 선수)을 클릭하세요" }, false)
	return true

## v0.8.149: 통합 바 아랫줄 팀 스탯 한 줄 — [A] 파울 n · 옐로 n · 레드 n (side 0=A 왼쪽 정렬 / 1=B 오른쪽 정렬)
## v0.8.153: 팀 박스 안 카드 네모 스택 — 한 카드당 작은 네모 한 개(옐로=노랑, 레드=빨강)
##  A팀은 박스 왼쪽부터, B팀은 박스 오른쪽부터 쌓는다 (점수 쪽과 대칭).
func _rebuild_card_squares(team: int) -> void:
	var arr: Array = _card_sq_a if team == Board.Team.A else _card_sq_b
	for n: Variant in arr:
		if n != null and is_instance_valid(n):
			n.queue_free()
	arr.clear()
	if scoreboard_root == null or tm == null:
		return
	var cols: Array = []
	for i: int in tm.team_yellows(team):
		cols.append(Color(1.0, 0.84, 0.28))    # 옐로 카드 — 노란 네모
	for i: int in tm.team_reds(team):
		cols.append(Color(0.92, 0.22, 0.22))   # 레드 카드 — 빨간 네모
	if cols.is_empty():
		return
	var box_x: float = 6.0 if team == Board.Team.A else 186.0
	var box_w: float = 108.0
	var max_n: int = int((box_w - 8.0) / (CARD_SQ_W + CARD_SQ_GAP))
	var n_show: int = mini(cols.size(), max_n)
	for i: int in n_show:
		var sq := Panel.new()
		_no_mouse(sq)
		var sb := StyleBoxFlat.new()
		sb.bg_color = cols[i]
		sb.set_corner_radius_all(1)
		sq.add_theme_stylebox_override("panel", sb)
		# 두 팀 모두 왼쪽→오른쪽으로 읽히게(옐로 먼저, 레드 나중) — A 는 왼쪽 정렬, B 는 오른쪽 정렬
		var step: float = CARD_SQ_W + CARD_SQ_GAP
		var x: float = box_x + 4.0 + float(i) * step
		if team == Board.Team.B:
			x = box_x + box_w - 4.0 - float(n_show) * step + float(i) * step + CARD_SQ_GAP
		sq.position = Vector2(x, 26.0)
		sq.size = Vector2(CARD_SQ_W, CARD_SQ_H)
		sq.tooltip_text = "옐로 카드" if i < tm.team_yellows(team) else "레드 카드"
		scoreboard_root.add_child(sq)
		arr.append(sq)

## v0.8.153: 프리뷰 유지 중 눈 배지가 사라졌으면 다시 붙인다 (다른 갱신이 힌트를 지운 경우 대비)
func _rearm_gk_badge() -> void:
	if not _preview_on or _gk_cover_id == -1 or _gk_eye_node != null:
		return
	if hint_root == null or selected_player == null or board == null:
		return
	var gk: Player = _player_by_id(_gk_cover_id)
	if gk == null or not gk.is_on_field() or not board.in_gk_zone(gk.pos, gk.team):
		return
	_show_gk_eye_badge(gk, gk.pos, _gk_cover_dist)

## 점수판 갱신 — 점수와 현재 턴 표시 (v0.7.0)
func _update_scoreboard() -> void:
	if scoreboard_root == null or tm == null:
		return
	var num: Label = scoreboard_root.get_node("ScoreNum")
	num.text = "%d : %d" % [tm.score[Board.Team.A], tm.score[Board.Team.B]]
	turn_ind_a.color.a = 0.95 if tm.current_team == Board.Team.A else 0.0
	turn_ind_b.color.a = 0.95 if tm.current_team == Board.Team.B else 0.0
	# v0.8.153: 팀 박스 안 카드 네모 스택 (파울 수 스탯 줄은 삭제)
	_rebuild_card_squares(Board.Team.A)
	_rebuild_card_squares(Board.Team.B)

func _update_ball_marker() -> void:
	if ball_marker == null:
		return
	if ball_flying:
		return  # 비행 모션 중 — 공 표시 덮어쓰기 금지
	if tm != null:
		ball_node.visible = tm.ball.is_free()
		if tm.ball.is_free():
			ball_node.position = _cell_to_px(tm.ball.pos)
	if tm != null and tm.ball.owner != null:
		ball_marker.visible = true
		ball_marker.position = _cell_to_px(tm.ball.pos) + Vector2(CELL * 0.28, CELL * 0.28)
		print("[공마커] 표시 owner=", tm.ball.owner.label(), " pos=", tm.ball.pos, " 화면=", ball_marker.position, " z=", ball_marker.z_index)
	else:
		ball_marker.visible = false
	ball_marker.queue_redraw()
	ball_node.queue_redraw()

## 말 흔들기(진동) — 수비 성공 표현
func _animate_shake(p: Player, times := 6, amp := 10.0) -> void:
	var node: Node2D = piece_nodes.get(p.id)
	if node == null:
		return
	var base := node.position
	var sh := create_tween()
	for i: int in times:
		var off := amp if i % 2 == 0 else -amp
		sh.tween_property(node, "position:x", base.x + off, 0.05)
	sh.tween_property(node, "position:x", base.x, 0.05)

## 드리블 실패: 시도한 말이 상대 칸까지 갔다가 튕겨나오듯 원위치 (§6)
func _animate_dribble_fail(dribbler: Player, defender: Player, dur := 0.22) -> void:
	var node: Node2D = piece_nodes.get(dribbler.id)
	if node == null:
		return
	var home := _cell_to_px(dribbler.pos)   # 원래 위치 (판정 후 데이터는 원위치 상태)
	var target := _cell_to_px(defender.pos)
	node.z_index = PIECE_TOP_Z
	var fw := create_tween()
	fw.tween_property(node, "position", target + (target - home).normalized() * (CELL * 0.25), dur) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	fw.tween_property(node, "position", home, dur * 1.4) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	fw.tween_callback(func() -> void: _row_z(node))
	_animate_shake(defender)

## 주사위 굴리기 모션: 등장→회전하며 눈 교체→실제 눈 확정→페이드아웃 (v0.6.0 / v0.8.165 위치·세대 가드)
##  v0.8.165: 주사위는 판 중앙이 아니라 대결하는 선수 오른쪽에 뜬다(anchor_px).
func _on_dice_rolled(eye: int, is_sum: bool, team: int = -1, eye2: int = 0, anchor_px: Vector2 = Vector2.INF) -> void:
	_animate_dice(eye, eye2, eye2 > 0 and not is_sum, team, anchor_px, is_sum)

func _animate_dice(eye: int, eye2: int, two: bool, team: int, anchor_px: Vector2 = Vector2.INF, is_sum: bool = false) -> void:
	if dice_overlay == null:
		return
	_dice_gen += 1
	var gen: int = _dice_gen
	if _dice_tween != null and _dice_tween.is_valid():
		_dice_tween.kill()   # 이전 굴림 트윈이 새 모션을 덮어쓰지 않도록 정리
	# v0.8.151: 굴리는 팀 색 — 지정이 없으면 지금 턴 팀
	_dice_team = team if team >= 0 else tm.current_team
	dice_overlay.queue_redraw()
	if dice_overlay2 != null:
		dice_overlay2.queue_redraw()
	dice_animating = true
	var base: Vector2 = _cell_to_px(Vector2i(4, 7))
	if anchor_px != Vector2.INF:
		base = anchor_px + Vector2(DICE_SIDE_DX, 0)   # v0.8.165: 대결하는 선수 오른쪽
	elif two:
		base = base - Vector2(24, 0)
	dice_overlay.visible = true
	dice_overlay.modulate.a = 1.0
	dice_overlay.position = base
	dice_num.text = "?"
	if two and dice_overlay2 != null:
		# v0.8.164: 두 번 연속 굴림이면 주사위 두 개가 나란히 등장해 하나씩 차례로 굴러간다
		dice_overlay2.visible = true
		dice_overlay2.modulate.a = 1.0
		dice_overlay2.position = base + Vector2(48, 0)
		dice_overlay2.rotation = 0.0
		dice_overlay2.scale = Vector2.ONE
		dice_num2.text = "?"
	# 안전 리셋 — 어떤 상황에서도 반드시 초기화 (세대 가드: 새 굴림이 시작됐으면 건드리지 않는다)
	get_tree().create_timer(4.2 if two else 3.0).timeout.connect(func() -> void:
		if gen != _dice_gen:
			return
		dice_animating = false
		dice_overlay.visible = false
		dice_overlay.modulate.a = 1.0
		if dice_overlay2 != null:
			dice_overlay2.visible = false
			dice_overlay2.modulate.a = 1.0)
	var tw := create_tween()
	_dice_tween = tw
	_roll_die_tween(tw, dice_overlay, dice_num, eye, is_sum, gen)
	if two and dice_overlay2 != null:
		_roll_die_tween(tw, dice_overlay2, dice_num2, eye2, false, gen)
	tw.tween_interval(0.8)
	tw.tween_property(dice_overlay, "modulate:a", 0.0, 0.3)
	if two and dice_overlay2 != null:
		tw.parallel().tween_property(dice_overlay2, "modulate:a", 0.0, 0.3)
	tw.tween_callback(func() -> void:
		if gen != _dice_gen:
			return
		dice_overlay.visible = false
		dice_overlay.modulate.a = 1.0
		if dice_overlay2 != null:
			dice_overlay2.visible = false
			dice_overlay2.modulate.a = 1.0
		dice_animating = false)

## 주사위 한 개 굴리기 트윈 — 팝 등장 → 회전 → 눈 깜빡임 → 확정 (v0.8.164 분리 / v0.8.165 세대 가드)
func _roll_die_tween(tw: Tween, die: Node2D, lbl: Label, eye: int, is_sum: bool, gen: int = -1) -> void:
	die.rotation = 0.0
	die.scale = Vector2(0.4, 0.4)
	tw.tween_property(die, "scale", Vector2(1.0, 1.0), 0.2) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(die, "rotation", TAU, 0.4) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	for i: int in 4:
		tw.tween_callback(func() -> void:
			if gen >= 0 and gen != _dice_gen:
				return
			lbl.text = str(randi_range(1, 10)) if not is_sum else "+%d" % randi_range(2, 12))
		tw.tween_interval(0.08)
	tw.tween_callback(func() -> void:
		if gen >= 0 and gen != _dice_gen:
			return
		die.rotation = 0.0
		lbl.text = str(eye) if not is_sum else "합 %d" % eye)

## 옐로/레드 카드 애니메이션 — 중앙에 크게 표시 후 사라짐 (v0.8.0)
func _show_card_animation(is_red: bool, on_done: Callable = Callable()) -> void:
	card_overlay.visible = true
	card_overlay.modulate.a = 1.0
	card_overlay.scale = Vector2(0.3, 0.3)
	var col := Color(0.92, 0.15, 0.15, 0.97) if is_red else Color(1, 1, 0.25, 0.97)
	var redraw := func() -> void:
		card_overlay.draw_rect(Rect2(Vector2(-30, -45), Vector2(60, 90)), col)
		card_overlay.draw_rect(Rect2(Vector2(-30, -45), Vector2(60, 90)), Color(0.1, 0.1, 0.1), false, 4)
	card_overlay.queue_redraw()
	var tw := create_tween()
	tw.tween_property(card_overlay, "scale", Vector2(1.0, 1.0), 0.25) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_interval(1.2)
	tw.tween_property(card_overlay, "modulate:a", 0.0, 0.35)
	tw.tween_callback(func() -> void:
		card_overlay.visible = false
		card_overlay.modulate.a = 1.0
		if on_done.is_valid():
			on_done.call())

## 주사위 모션 재생 → 완료 후 콜백 실행 (모든 판정의 공통 순서: ①눈 확정 ②동작)
func _dice_then(eye: int, is_sum: bool, on_done: Callable, wait := 1.8, team: int = -1, eye2: int = 0, anchor_px: Vector2 = Vector2.INF) -> void:
	_on_dice_rolled(eye, is_sum, team, eye2, anchor_px)
	get_tree().create_timer(wait).timeout.connect(on_done)

## v0.8.165: 슛 주사위 순차 연출 — 슈터(공격자)에서 가까운 선수부터 한 명씩 굴리고,
## 그 판정을 통과했을 때만 다음 주사위(다음 수비수 → GK 저지)로 넘어간다.
## roll_seq 는 규칙(rules.try_shot)이 이미 "통과한 순서대로, 막힌 곳에서 끝"으로 잘라 둔 목록이다.
func _play_shot_rolls(seq: Array, on_done: Callable) -> void:
	var team_default: int = tm.current_team
	for i: int in seq.size():
		if not resolving:
			break
		var step: Dictionary = seq[i]
		var anchor: Vector2 = Vector2.INF
		var ap = step.get("anchor")
		if ap is Player and (ap as Player).is_on_field():
			anchor = _cell_to_px((ap as Player).pos)
		var eye: int = int(step.get("eye", 0))
		var eye2: int = int(step.get("eye2", 0))
		var rolls: int = int(step.get("rolls", 1))
		var team: int = int(step.get("team", team_default))
		if rolls >= 2 and eye2 > 0:
			if bool(step.get("first_ok", true)):
				# 두 번 굴림 — 첫 주사위가 성공했으므로 두 번째 주사위도 굴러간다
				_animate_dice(eye, eye2, true, team, anchor)
				await get_tree().create_timer(2.6).timeout
			else:
				# 첫 주사위가 이미 실패 — 두 번째 주사위는 굴리지 않는다
				_animate_dice(eye, 0, false, team, anchor)
				await get_tree().create_timer(1.7).timeout
		else:
			_animate_dice(eye, 0, false, team, anchor)
			await get_tree().create_timer(1.7).timeout
	on_done.call()

## 공 비행 모션 공용 — from→to 날아간 뒤 콜백
## v0.8.174: dur_override(초) > 0 이면 그 시간에 맞춰 날고, ease_out = 감속하며 도착(잡히는 공),
##  kick = false 면 출발 칸 발차기 모션 생략 (이어지는 구간 비행)
## v0.8.188: 궤적을 포물선으로(-y 로 뜬다) · 그림자·공 크기로 높이를 표현 · 슛이면 거리에 비례해 기를 모은 뒤 찬다
func _fly_ball(from_px: Vector2, to_px: Vector2, on_done: Callable, dur_override := 0.0, ease_out := false, kick := true, arc_h := -1.0) -> void:
	var shot_arc: float = 0.0
	if kick and _pending_shot_charge > 0.0:
		var cd: float = _pending_shot_charge
		_pending_shot_charge = 0.0
		shot_arc = _pending_shot_arc
		_pending_shot_arc = 0.0
		await _charge_windup(from_px, cd)      # 기를 모은다 (거리가 멀수록 길다)
		if not is_inside_tree():
			return
	if kick:
		var _kcell: Vector2i = _px_to_cell(from_px)   # v0.8.139: 뷰 플립 반영
		var _kp: Player = _occupant_at(_kcell)
		if _kp != null:
			var _tcell: Vector2i = _px_to_cell(to_px)
			var _is_goal := _tcell.y < 0 or _tcell.y >= Board.HEIGHT
			_kick_motion(_kp, "shoot" if _is_goal else "pass")
	ball_flying = true
	ball_node.visible = true
	ball_node.z_index = BALL_Z
	ball_marker.visible = false
	ball_node.position = from_px
	var dist: float = from_px.distance_to(to_px)
	var fly_dur: float = dur_override if dur_override > 0.0 else maxf(0.15, dist * 0.0025)
	# 포물선 높이 — 슛은 지정값(_pending_shot_arc), 그 밖에는 거리에 비례한 낮은 탄
	var arc: float = arc_h
	if arc < 0.0:
		arc = shot_arc if shot_arc > 0.0 else clampf(dist * 0.05, 8.0, 60.0)
	if _ball_shadow != null:
		_ball_shadow.visible = arc >= 6.0
		_ball_shadow.position = from_px + Vector2(0, 14)
		_ball_shadow.scale = Vector2.ONE
		_ball_shadow.modulate = Color(1, 1, 1, 0.34)
	var fly := create_tween()
	fly.tween_method(func(t: float) -> void:
		var p: Vector2 = from_px.lerp(to_px, t)
		var hh: float = 4.0 * arc * t * (1.0 - t)
		ball_node.position = p - Vector2(0, hh)
		if _ball_shadow != null and _ball_shadow.visible:
			_ball_shadow.position = p + Vector2(0, 14)
			var k: float = 1.0 - (hh / maxf(arc, 1.0)) * 0.5
			_ball_shadow.scale = Vector2(k, k)
			_ball_shadow.modulate.a = 0.34 * k
	, 0.0, 1.0, fly_dur).set_trans(Tween.TRANS_QUAD if ease_out else Tween.TRANS_SINE).set_ease(Tween.EASE_OUT if ease_out else Tween.EASE_IN_OUT)
	# 공이 굴러가는 모션 — 이동 거리에 비례해 회전 (v0.8.32)
	if _ball_spr != null:
		var roll := create_tween()
		roll.tween_property(_ball_spr, "rotation", _ball_spr.rotation + dist / 9.0, fly_dur) \
			.set_trans(Tween.TRANS_LINEAR)
	fly.tween_callback(func() -> void:
		ball_flying = false
		ball_node.z_index = BALL_Z
		ball_node.visible = false
		if _ball_shadow != null:
			_ball_shadow.visible = false
		if _ball_spr != null:
			_ball_spr.rotation = 0.0
		on_done.call())

## v0.8.188: 슛 기 모으기 시간 — 거리(칸)가 멀수록 길다 (짧으면 바로 찬다)
func _charge_time(dist_cells: float) -> float:
	return clampf(0.2 + dist_cells * 0.07, 0.24, 1.0)

## v0.8.188: 슛 기 모으기 — 발밑에 기가 모이는 금빛 고리 + 슈터 떨림, 끝나면 번쩍
func _charge_windup(from_px: Vector2, dur: float) -> void:
	var p: Player = _occupant_at(_px_to_cell(from_px))
	if p != null:
		var nd: Node2D = piece_nodes.get(p.id)
		if nd != null and not nd.has_meta("anim"):
			var base_x: float = nd.position.x
			var n: int = int(max(3.0, round(dur / 0.06)))
			var sh := create_tween()
			for i: int in n:
				var amp: float = 1.5 + 3.0 * float(i) / float(n)
				sh.tween_property(nd, "position:x", base_x + (amp if i % 2 == 0 else -amp), dur / float(n) * 0.5)
				sh.tween_property(nd, "position:x", base_x, dur / float(n) * 0.5)
	var ring := ChargeRing.new()
	ring.name = "ChargeRing"
	ring.position = from_px
	ring.dur = dur
	add_child(ring)
	await get_tree().create_timer(dur).timeout
	if is_instance_valid(ring):
		ring.queue_free()
	_spawn_hit_fx(from_px)

## v0.8.188: 히트 스톱 — 짧은 순간 시간을 거의 멈춰 타격을 강조한다 (실제 시간 기준)
func _hit_stop(dur := 0.05, slow := 0.05) -> void:
	if _hitstopping:
		return
	_hitstopping = true
	var base: float = Settings.speed_scale()
	Engine.time_scale = base * slow
	await get_tree().create_timer(dur, true, false, true).timeout
	Engine.time_scale = base
	_hitstopping = false

## v0.8.188: 화면 진동 — 골이 터진 순간 판 전체를 흔든다 (점점 잦아들며 제자리로)
func _tremor(amp := 8.0, dur := 0.35) -> void:
	if _tremor_tween != null and _tremor_tween.is_valid():
		_tremor_tween.kill()
	else:
		_tremor_home = position
	_tremor_tween = create_tween()
	var n: int = int(max(3.0, round(dur / 0.03)))
	for i: int in n:
		var k: float = 1.0 - float(i) / float(n)
		var off := Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)) * amp * k
		_tremor_tween.tween_property(self, "position", _tremor_home + off, dur / float(n)).set_trans(Tween.TRANS_SINE)
	_tremor_tween.tween_property(self, "position", _tremor_home, 0.05)

## v0.8.192: 방향 진동 — 경기장이 이동 방향(시작점→도착점)으로 쓸려 갔다가 원 자리로 돌아온다.
##  왼→오 이동이면 오른쪽으로, 세로 이동이면 그 축으로, 대각선은 시작점→도착점의 각도 그대로 흔들린다.
##  너무 크지 않게: 한 번 크게 갔다가 반대쪽으로 작게 튕기고 점점 잦아들며 제자리로 (같은 _tremor 자리 재사용)
func _shake_dir(from_px: Vector2, to_px: Vector2, amp: float, dur := 0.24) -> void:
	var d: Vector2 = to_px - from_px
	if d.length() < 0.5 or amp <= 0.0:
		return
	var dir: Vector2 = d.normalized()
	if _tremor_tween != null and _tremor_tween.is_valid():
		_tremor_tween.kill()
	else:
		_tremor_home = position
	_tremor_tween = create_tween()
	_tremor_tween.tween_property(self, "position", _tremor_home + dir * amp, dur * 0.30).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_tremor_tween.tween_property(self, "position", _tremor_home - dir * amp * 0.32, dur * 0.28).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_tremor_tween.tween_property(self, "position", _tremor_home + dir * amp * 0.10, dur * 0.22).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_tremor_tween.tween_property(self, "position", _tremor_home, dur * 0.20).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)

## 공 소실 체크 — 공이 상대 팀에게 넘어갔으면 즉시 턴 전환 (v0.8.3: §9 태클·§7 차단)
func _end_turn_if_ball_stolen(msg: String = "공을 뺏겼습니다 — 상대 턴") -> void:
	if tm.ball.owner != null and tm.ball.owner.team != tm.current_team \
			and tm.state != tm.State.KICKOFF and tm.state != tm.State.GOAL_KICK \
			and tm.state != tm.State.MATCH_END and tm.state != tm.State.SHOOTOUT:
		tm._end_turn_if_done()
		_show_result("턴 전환", { "message": msg })
		_update_info()

## 드리블 판정 적용 — 주사위 모션이 끝난 뒤 성공/실패 동작 실행 (v0.6.3)
## v0.8.138: 1 vs 10 특례(auto=true)는 주사위 모션 없이 결과 동작만 실행
func _apply_dribble_result(att: Player, dfn: Player, eye: int, success: bool, auto: bool = false) -> void:
	# ① 주사위 모션 → ② 결과 동작 (v0.6.3)
	var body := func() -> void:
		if success:
			# 성공: 데이터 위치 교환 후 슬라이드 모션 (§6 확정)
			var tmp: Vector2i = att.pos
			att.pos = dfn.pos
			dfn.pos = tmp
			tm.ball.with_owner(att)
			tm.moves_left -= 1
			tm._check_phase_transition()
			if auto:
				_show_result("드리블 성공", { "message": "1 vs 10 — 무조건 드리블 성공 (주사위 없음)" })
			else:
				_show_result("드리블 성공", { "eye": eye, "message": "눈 %d — 위치 교환 성공" % eye })
			_emote(att, "star")
			_hit_stop(0.035, 0.12)     # v0.8.188: 드리블 성공 순간
			_spin(att)
			_animate_swap(att, dfn)
		else:
			# 실패: 공이 수비수 소유 → 튕겨나오기·진동 → 상대 턴 전환 (§6 확정)
			tm.ball.with_owner(dfn)
			tm.moves_left -= 1
			tm._check_phase_transition()
			_clear_selection()
			_animate_dribble_fail(att, dfn)
			if auto:
				_show_result("드리블", { "success": false, "message": "1 vs 10 — 무조건 드리블 실패 (주사위 없음), %s에게 공을 뺏겼습니다" % dfn.label() })
			else:
				_show_result("드리블", { "success": false, "eye": eye, "message": "눈 %d — 실패, %s에게 공을 뺏겼습니다" % [eye, dfn.label()] })
			_emote(att, "sweat")
			_droop(att)
			_emote(dfn, "star")
			_dribble_fail_turn_switch(dfn)
			var oc3: String = str(tm.last_action_outcome if "last_action_outcome" in tm else "")
			if oc3 == "yellow" or oc3 == "red":
				_show_card_animation(oc3 == "red")
		_update_info()
	if auto:
		body.call()
	else:
		# v0.8.151: 주사위 색 = 굴리는 팀 (드리블러 ATK < 수비 DEF 면 수비수가 굴린다)
		var d_roller: int = dfn.team if att.atk < dfn.def_ else att.team
		# v0.8.165: 주사위는 굴리는 선수(대결하는 선수) 오른쪽에
		var d_anchor: Player = dfn if att.atk < dfn.def_ else att
		_dice_then(eye, false, body, 1.8, d_roller, 0, _cell_to_px(d_anchor.pos))

## 드리블 실패 후: 공이 수비수에게 넘어간 것을 표시하고 상대 턴으로 전환 (§6)
func _dribble_fail_turn_switch(defender: Player) -> void:
	_clear_selection()
	_update_info()
	var my_team: int = tm.current_team
	get_tree().create_timer(0.8).timeout.connect(func() -> void:
		# 한 번만 전환 (이미 넘어갔으면 스킵)
		if tm.ball.owner == defender and tm.current_team == my_team:
			tm._end_turn_if_done()
			_show_result("턴 전환", { "message": "공을 뺏겼습니다 — 상대 턴" })
			_update_info())

## 두 말의 위치를 교환하며 슬라이드 모션 (드리블 성공 §6)
func _animate_swap(a: Player, b: Player, dur := 0.3) -> void:
	swapping = true
	# 슬라이딩 태클 모션 — 시트 프레임 애니 우선, 폴백 회전·전진 (v0.8.44)
	var _sa: Node2D = piece_nodes.get(a.id)
	if _sa != null and _sa.has_meta("anim"):
		var _an: AnimatedSprite2D = _sa.get_meta("anim")
		var _delta: Vector2 = _cell_to_px(b.pos) - _cell_to_px(a.pos)
		var _dir := "side"
		var _flip := false
		if absf(_delta.y) >= absf(_delta.x):
			_dir = "down" if _delta.y > 0.0 else "up"
		else:
			_dir = "side"
			_flip = _delta.x < 0.0
		_an.flip_h = _flip
		_an.set_meta("dir", _dir)
		_an.play("tackle_" + _dir)
		var _back := create_tween()
		_back.tween_interval(dur + 0.1)
		_back.tween_callback(func() -> void: _an.play("idle_" + _dir))
	elif _sa != null and _sa.has_meta("spr"):
		var _ss = _sa.get_meta("spr")
		var _tw := create_tween()
		_tw.tween_property(_ss, "rotation", -1.15, 0.12).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		_tw.tween_property(_ss, "position:y", 7.0, 0.12)
		_tw.tween_interval(maxf(dur - 0.24, 0.05))
		_tw.tween_property(_ss, "position:y", 0.0, 0.1)
		_tw.tween_property(_ss, "rotation", 0.0, 0.1)
	get_tree().create_timer(dur * 1.4 + 0.05).timeout.connect(func() -> void: swapping = false)
	var na: Node2D = piece_nodes.get(a.id)
	var nb: Node2D = piece_nodes.get(b.id)
	if na == null or nb == null:
		return
	var pa := na.position
	var pb := nb.position
	_shake_dir(pa, pb, SHAKE_DIR_ACTION, 0.26)      # v0.8.192: 태클·드리블 성공 — 공격수가 움직이는 방향으로 경기장이 쓸렸다 돌아온다
	na.z_index = PIECE_TOP_Z
	nb.z_index = PIECE_TOP_Z - 1
	# 겹침 방지 — 수비수가 먼저 비켜서고, 그 뒤 공격자가 제자리로 슬라이드 (v0.8.47)
	var t1 := create_tween()
	var t2 := create_tween()
	t2.tween_interval(dur * 0.45)
	t2.tween_property(nb, "position", pa, dur * 0.8).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	t1.tween_interval(dur * 0.3)
	t1.tween_property(na, "position", pb, dur * 0.85).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	t1.tween_callback(func() -> void: _row_z(na))
	t2.tween_callback(func() -> void: _row_z(nb))
	# 상대 핀 테두리(파란 박스)도 교환된 말을 따라 이동 (v0.8.109)
	if opp_ring != null and _opp_pin_id != -1:
		var pinp: Player = null
		if a.id == _opp_pin_id:
			pinp = a
		elif b.id == _opp_pin_id:
			pinp = b
		if pinp != null:
			opp_ring.visible = true
			var tr := create_tween()
			tr.tween_interval(dur * (0.3 if pinp == a else 0.45))
			tr.tween_property(opp_ring, "position", _cell_to_px(pinp.pos), dur * (0.85 if pinp == a else 0.8)) \
				.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	if tm.ball.owner == a:
		# 공은 드리블러와 함께 이동
		ball_marker.visible = false
		ball_node.visible = true
		ball_node.position = pa
		var tb := create_tween()
		tb.tween_property(ball_node, "position", pb, dur).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		tb.tween_callback(func() -> void:
			ball_node.visible = false
			selection_ring.position = _cell_to_px(a.pos)
			selection_ring.visible = true
			_show_move_hints()
			_update_ball_marker()
			_update_info())

func _clear_selection() -> void:
	selected_player = null
	_panel_sel_id = -1   # 해제 후 같은 선수 재클릭 시 prev_id 가드가 _card_show를 막던 원인 (v0.8.107)
	_hover_lock_id = -1   # 해제 클릭은 _on_piece_clicked을 통과하지 않아 잠금이 남아 재호버가 죽던 원인 (v0.8.107)
	selection_ring.visible = false
	_pin_out()   # 내 핀 카드 해제 시 슬라이드 아웃 (v0.8.107)
	_clear_hints()
	_clear_path_dots()
	_refresh_minimap()   # v0.8.137: 선택 해제 → 미니맵 노란 테두리 제거

## 호버 카드를 모션 없이 그 자리에서 핀으로 확정 — 클릭 때마다 사라졌다 다시 들어오는 '재 호버링' 모션 제거 (v0.8.107)
func _pin_snap(cd: Dictionary, p: Player) -> void:
	var root := cd["root"] as Control
	if root == null or p == null:
		return
	var g := _card_geo(p)
	var old := cd.get("twn") as Tween
	if old != null and old.is_valid():
		old.kill()
	cd["shown"] = true
	cd["band_team"] = int(p.team)
	cd["pid"] = p.id
	_card_content(cd, p)
	_card_no_mouse(cd)
	root.scale = Vector2(g["s"], g["s"])
	root.visible = true
	root.position = Vector2(g["fx"], g["cy"])

## 상대 핀 테두리 표시/숨김 — 내 선택 링(노랑)과 구분되는 청록 (v0.8.107)
func _opp_ring_show(p: Player) -> void:
	if opp_ring == null:
		return
	opp_ring.position = _cell_to_px(p.pos)
	opp_ring.visible = true

func _opp_ring_hide() -> void:
	if opp_ring != null:
		opp_ring.visible = false

## 선수 카드 전체를 클릭 투과로 — 카드 위 클릭이 보드(드리블·태클)로 전달되게 (v0.8.107)
func _card_no_mouse(cd: Dictionary) -> void:
	var root := cd.get("root") as Control
	if root == null:
		return
	var stack: Array[Node] = [root]
	while stack.size() > 0:
		var n: Node = stack.pop_back()
		if n is Control:
			(n as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
		for c: Node in n.get_children():
			stack.append(c)

## 내 핀 카드 정리 — 중복 호출에도 안전 (v0.8.107)
func _pin_out() -> void:
	if bool(_pin_card.get("shown", false)):
		_card_out(_pin_card)

## 호버 카드 즉시 정리 — 핀 표시 전에 같은 밴드의 잔여 호버가 겹치는 것 방지 (v0.8.107)
func _kill_hover_now() -> void:
	if _hover_pid == -1:
		return
	_hover_pid = -1
	var root := _hover_cd.get("root") as Control
	if root != null:
		var tw := _hover_cd.get("twn") as Tween
		if tw != null and tw.is_valid():
			tw.kill()
		root.visible = false
	_hover_cd["shown"] = false
	_hover_cd["pid"] = -1

## ── 시각 동기화 (v0.3.3: tween 부드러운 이동 — 클릭 위치로 슬라이드) ──
func _move_piece_visual(p: Player, shake: bool = true) -> void:
	if p == null:
		_update_ball_marker()
		return
	if p == selected_player and selection_ring != null:
		selection_ring.position = _cell_to_px(p.pos)
		selection_ring.visible = true
		_show_move_hints()
	if p.id == _opp_pin_id and opp_ring != null:
		opp_ring.position = _cell_to_px(p.pos)   # 핀된 상대 이동 시 테두리 추적 (v0.8.107)
		opp_ring.visible = true
	var node: Node2D = piece_nodes.get(p.id)
	if node != null:
		var from_px: Vector2 = node.position
		var to_px: Vector2 = _cell_to_px(p.pos)
		if shake and from_px.distance_to(to_px) > 0.5:
			_shake_dir(from_px, to_px, SHAKE_DIR_MOVE, 0.18)    # v0.8.192: 일반 이동 — 진행 방향으로 작게 진동
		node.z_index = PIECE_TOP_Z
		var tw := create_tween()
		tw.tween_property(node, "position", to_px, 0.15) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		tw.tween_callback(func() -> void: _row_z(node))
		if node.has_meta("anim"):
			var an: AnimatedSprite2D = node.get_meta("anim")
			var delta: Vector2 = _cell_to_px(p.pos) - node.position
			if delta.length() > 2.0:
				var dir := "side"
				var flip := false
				if absf(delta.y) >= absf(delta.x):
					dir = "down" if delta.y > 0.0 else "up"
				else:
					dir = "side"
					flip = delta.x < 0.0
				an.flip_h = flip
				an.set_meta("dir", dir)
				_spawn_dust(node.position)
				var _dt := get_tree().create_timer(0.12)
				_dt.timeout.connect(func() -> void: _spawn_dust(node.position))
				an.play("run_" + dir)
				tw.tween_callback(func() -> void:
					an.flip_h = false
					an.play("idle_" + dir))
		elif node.has_meta("spr"):
			var rs = node.get_meta("spr")
			# 팔·다리를 흔들며 뛰어가는 모션 — 좌우 기울임 + 2바운스 (v0.8.32, 폴백)
			var run := create_tween()
			run.tween_property(rs, "rotation", 0.16, 0.045).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
			run.parallel().tween_property(rs, "position:y", -5.0, 0.045).set_trans(Tween.TRANS_SINE)
			run.tween_property(rs, "rotation", -0.16, 0.045).set_trans(Tween.TRANS_SINE)
			run.parallel().tween_property(rs, "position:y", 0.0, 0.045).set_trans(Tween.TRANS_SINE)
			run.tween_property(rs, "rotation", 0.0, 0.05).set_trans(Tween.TRANS_SINE)
			run.parallel().tween_property(rs, "position:y", -4.0, 0.03).set_trans(Tween.TRANS_SINE)
			run.tween_property(rs, "position:y", 0.0, 0.035).set_trans(Tween.TRANS_SINE)
	if tm.ball.owner != null:
		ball_node.visible = false  # 소유 시 필드 공 숨김 — 마커로만 표시
	elif tm.ball.is_free():
		ball_node.visible = true
		ball_node.position = _cell_to_px(tm.ball.pos)
	_update_ball_marker()

func _reset_positions_after_goal(res: Dictionary) -> void:
	# 골 후 중앙 킥오프(§10) — 전원 포메이션 자리 복귀 + 공 중앙 + 킥오프 선택 재시작
	if res.get("goal") == true:
		_apply_formation_reset()
		tm.ball.set_free(Vector2i(4, 7))
		ball_node.position = _cell_to_px(tm.ball.pos)
		_clear_selection()
		# 골 먹힌 쪽(실점 팀)부터 킥오프 (§10) — 득점 팀 턴을 정상 종료해 상대(실점 팀)로 전환
		tm._end_turn_if_done()
		_begin_kickoff()
		# 진행 중 이동 트윈이 리셋 직후 말 위치를 되돌려놓는 문제 차단 (v0.8.4)
		# → 2프레임 + 0.5초 뒤 포메이션 자리를 한 번 더 강제 적용
		get_tree().create_timer(0.5).timeout.connect(func() -> void:
			if tm.state == tm.State.KICKOFF or kickoff_mode:
				_apply_formation_reset())

## 전원 포메이션 자리 복귀 — 데이터 + 말 노드 동시 적용 (v0.8.4)
func _apply_formation_reset() -> void:
	for p: Player in tm.players:
		if p.is_on_field() and p.home_pos != Vector2i(-1, -1):
			p.pos = p.home_pos
			var nd: Node2D = piece_nodes.get(p.id)
			if nd != null:
				nd.position = _cell_to_px(p.pos)
				nd.visible = true
	ball_marker.visible = tm.ball.owner != null
	ball_node.visible = tm.ball.is_free()
	ball_node.position = _cell_to_px(tm.ball.pos)

func _on_setup_finished() -> void:
	## 셋업 완료 — 능력치·배치 확정 후 경기 (재)시작 (v0.8.70)
	tm.setup_match(tm.players, Vector2i(4, 7))
	_sync_board()   # v0.8.138: setup_match 가 새 Board 를 만들었다 — UI 보드 참조 갱신
	tm.start_turn()
	# v0.8.139: 새 경기는 첫 전반 화면(내 팀이 화면 아래)으로 되돌린다
	view_flip = false
	half_cine = false
	_apply_formation_reset()
	_begin_kickoff()
	_update_info()
	_show_hand_for_team()

func _on_action_resolved(res: Dictionary) -> void:
	if swapping or resolving:
		return  # 모션 중 — 즉시 동기화가 모션을 덮어쓰지 않게 방지
	_move_piece_visual(_player_by_id(0) if false else tm.ball.owner, false)   # v0.8.192: 동기화용 — 방향 진동 없음
	for p: Player in tm.players:
		var node: Node2D = piece_nodes.get(p.id)
		if node != null:
			node.position = _cell_to_px(p.pos)
	# 퇴장 말 숨기기
	for p: Player in tm.players:
		if not p.is_on_field():
			var node: Node2D = piece_nodes.get(p.id)
			if node != null:
				node.visible = false
	# 상대 핀 테두리(파란 박스)도 데이터 위치로 동기화 (v0.8.109)
	if _opp_pin_id != -1 and opp_ring != null:
		var pinp: Player = _player_by_id(_opp_pin_id)
		if pinp != null and pinp.is_on_field():
			opp_ring.position = _cell_to_px(pinp.pos)
			opp_ring.visible = true
	if tm.ball != null:
		ball_node.position = _cell_to_px(tm.ball.pos)

## 후반 시작 — 미러 전환된 선수 위치를 화면에 동기화하고 중앙 킥오프 (v0.8.22)
## ── v0.8.139: 하프타임 연출 — 라커룸 퇴장 → 경기장 180° 회전(뷰 플립) → 반대편에서 등장·정렬 ──
const CINE_OUT_DUR := 0.75
const CINE_SPIN_DUR := 1.05
const CINE_IN_DUR := 0.9
const CINE_GAP := 0.25

## 화면 아래(아래쪽 골대)를 지키는 팀 — 뷰 플립이면 논리 y=-1 쪽이 화면 아래다
func _screen_bottom_team() -> int:
	var gy: int = -1 if view_flip else Board.HEIGHT
	return Board.Team.A if board.defend_goal_y[Board.Team.A] == gy else Board.Team.B

## 경기장 한가운데(픽셀) — 회전 중심
func _field_center() -> Vector2:
	return ORIGIN + Vector2(Board.WIDTH * CELL, Board.HEIGHT * CELL) * 0.5

## 라커룸 터널 y — 보드 위/아래 가장자리 바깥(화면 기준)
func _cine_tunnel_y(go_down: bool) -> float:
	return ORIGIN.y + (Board.HEIGHT + 0.9) * CELL if go_down else ORIGIN.y - 0.9 * CELL

## 이동 방향으로 달리기 애니 재생
func _cine_run(nd: Node2D, delta: Vector2) -> void:
	if not nd.has_meta("anim"):
		return
	var an: AnimatedSprite2D = nd.get_meta("anim")
	var dir := "side"
	var flip := false
	if absf(delta.y) >= absf(delta.x):
		dir = "down" if delta.y > 0.0 else "up"
	else:
		flip = delta.x < 0.0
	an.flip_h = flip
	an.set_meta("dir", dir)
	an.play("run_" + dir)

## 서 있는 자세로 — 하프타임 뒤에는 항상 정면(down) 대기
func _cine_idle(nd: Node2D) -> void:
	if not nd.has_meta("anim"):
		return
	var an: AnimatedSprite2D = nd.get_meta("anim")
	an.flip_h = false
	an.set_meta("dir", "down")
	an.play("idle_down")

## 중심 c 를 축으로 180° 회전 + 살짝 멀어지는 줌 (t: 0→1)
func _rot_about(nd: Node2D, c: Vector2, t: float) -> void:
	var th: float = PI * t
	var sc: float = 1.0 - 0.13 * sin(PI * t)
	nd.rotation = th
	nd.scale = Vector2(sc, sc)
	nd.position = c - (c * sc).rotated(th)

func _reset_spin(nd: Node2D) -> void:
	nd.rotation = 0.0
	nd.scale = Vector2.ONE
	nd.position = Vector2.ZERO

func _on_match_ended(score_a: int, score_b: int) -> void:
	## v0.8.173: 경기 종료(정규 시간 또는 승부차기 후) — 입력을 잠그고 셸에 알린다
	game_over = true
	_clear_selection()
	_clear_hints()
	_clear_path_dots()
	match_finished.emit(score_a, score_b)

func _on_shootout_started() -> void:
	## v0.8.173: 정규 시간 동점 — 승부차기 화면은 셸(app.gd)이 띄운다
	game_over = true
	_clear_selection()
	_clear_hints()
	_clear_path_dots()
	shootout_started_ui.emit()

func _on_half_ended(half: int) -> void:
	_sync_board()   # v0.8.138: swap_sides 는 tm.board 에만 적용 — 참조부터 맞춘다
	_clear_selection()
	_clear_path_dots()
	_clear_hints()
	_run_half_time_show()   # v0.8.139: 라커룸 퇴장 → 회전 → 등장 연출 뒤에 킥오프

func _run_half_time_show() -> void:
	half_cine = true
	ball_marker.visible = false
	ball_node.visible = false
	var c: Vector2 = _field_center()

	# ① 퇴장 — 각자 가까운 쪽 터널로 걸어 들어가 사라진다
	var nodes: Array = []
	for p: Player in tm.players:
		var nd: Node2D = piece_nodes.get(p.id)
		if nd != null:
			nodes.append(nd)
	var out_tw := create_tween().set_parallel(true)
	for nd: Node2D in nodes:
		var p0: Vector2 = nd.position
		var down: bool = p0.y > c.y
		var tgt := Vector2(c.x + clampf((p0.x - c.x) * 0.3, -80.0, 80.0), _cine_tunnel_y(down))
		var dur: float = CINE_OUT_DUR * (0.7 + 0.6 * clampf(absf(p0.y - tgt.y) / (Board.HEIGHT * CELL * 0.5), 0.0, 1.0))
		_cine_run(nd, tgt - p0)
		nd.z_index = PIECE_TOP_Z
		out_tw.tween_property(nd, "position", tgt, dur).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
		out_tw.tween_property(nd, "modulate:a", 0.0, dur * 0.8).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	await out_tw.finished
	for nd: Node2D in nodes:
		nd.visible = false
		nd.modulate.a = 1.0
	await get_tree().create_timer(CINE_GAP).timeout

	# ② 등장 — 자기 진영 터널에서 걸어 나와 **전반과 반대** 대형으로 정렬 (아직 화면은 안 뒤집힘)
	var in_tw := create_tween().set_parallel(true)
	var i := 0
	for p: Player in tm.players:
		var nd: Node2D = piece_nodes.get(p.id)
		if nd == null:
			continue
		var tgt: Vector2 = _cell_to_px(p.pos)
		var down: bool = tgt.y > c.y
		var start := Vector2(c.x + clampf((tgt.x - c.x) * 0.3, -80.0, 80.0), _cine_tunnel_y(down))
		var dur: float = CINE_IN_DUR * (0.7 + 0.5 * clampf(absf(tgt.y - start.y) / (Board.HEIGHT * CELL * 0.5), 0.0, 1.0))
		nd.position = start
		nd.modulate.a = 0.0
		nd.visible = true
		nd.z_index = PIECE_TOP_Z
		_cine_run(nd, tgt - start)
		var delay: float = 0.1 * float(i % 4)
		in_tw.tween_property(nd, "position", tgt, dur).set_delay(delay).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		in_tw.tween_property(nd, "modulate:a", 1.0, dur * 0.45).set_delay(delay).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		i += 1
	await in_tw.finished
	for p: Player in tm.players:
		var nd: Node2D = piece_nodes.get(p.id)
		if nd == null:
			continue
		nd.position = _cell_to_px(p.pos)
		nd.modulate.a = 1.0
		nd.visible = true
		_row_z(nd)
		_cine_idle(nd)
	await get_tree().create_timer(CINE_GAP).timeout

	# ③ 경기장 180° 회전 — **선수들과 함께** 판이 돌아간다 (v0.8.140: 등장 뒤에 회전)
	var spin: Array = []
	if _board_root != null:
		spin.append(_board_root)
	if _pieces_root != null:
		spin.append(_pieces_root)
	var sp_tw := create_tween().set_parallel(true)
	for nd: Node2D in spin:
		sp_tw.tween_method(func(t: float) -> void: _rot_about(nd, c, t), 0.0, 1.0, CINE_SPIN_DUR) \
			.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	sp_tw.tween_method(func(t: float) -> void: _counter_rotate_pieces(PI * t), 0.0, 1.0, CINE_SPIN_DUR) \
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	await sp_tw.finished
	for nd: Node2D in spin:
		_reset_spin(nd)

	# ④ 뷰 플립 — 회전이 끝난 순간 화면 좌표를 180° 뒤집는다 (회전 결과와 화면이 그대로 이어짐)
	view_flip = true
	_counter_rotate_pieces(0.0)
	for p: Player in tm.players:
		var nd: Node2D = piece_nodes.get(p.id)
		if nd == null:
			continue
		nd.position = _cell_to_px(p.pos)
		_row_z(nd)
		_cine_idle(nd)
	await get_tree().create_timer(0.12).timeout

	# ⑤ 킥오프 재개
	ball_node.position = _cell_to_px(tm.ball.pos)
	ball_marker.visible = false
	ball_node.visible = true
	half_cine = false
	_begin_kickoff()
	_update_info()

## v0.8.140: 회전 중 말 그림은 거꾸로 서지 않게 — 위치만 중심을 돌고 스프라이트는 바로 선다
func _counter_rotate_pieces(th: float) -> void:
	for p: Player in tm.players:
		var nd: Node2D = piece_nodes.get(p.id)
		if nd == null:
			continue
		if nd.has_meta("anim"):
			var an: AnimatedSprite2D = nd.get_meta("anim")
			an.rotation = -th
		elif nd.has_meta("spr"):
			var sp: Sprite2D = nd.get_meta("spr")
			sp.rotation = -th

func _on_turn_started(team: int, half: int, turn_in_half: int) -> void:
	_rec_turn(team, turn_in_half)   # 경기 기록 — 턴 시작 줄 (v0.8.107)
	var drawn_t: int = _detect_card_draw(team)   # v0.8.167: 턴 시작 드로우 감지
	selected_player = null
	# 턴 넘김 시 상대 핀(카드·청록 테두리)·클릭 잠금 원 상태로 해제 (v0.8.107)
	_opp_pin_id = -1
	_card_out(_opp_pin_cd)
	_opp_ring_hide()
	_hover_lock_id = -1
	_last_click_id = -1
	_gk_pass_eye = 0   # v0.8.176: 골키퍼 패스 주사위는 턴마다 새로
	_clear_path_dots()
	selection_ring.visible = false
	selected_player = null
	_clear_hints()
	_draw_pending = 1 if drawn_t >= 0 else 0   # v0.8.168: 뽑은 카드는 모션으로 들어올 때까지 손패에 미리 넣지 않는다
	_swap_hand_if_team_changed()  # 턴 종료 시 현재 카드 숙이고 상대 카드 올리기 (v0.8.47)
	_update_info()
	_refresh_deck_count()
	_refresh_deck_team()
	if drawn_t >= 0:
		# v0.8.167: 덱에서 카드가 날아와 뒤집히며 손패로 들어가는 뽑기 연출 (손패 교체 모션이 끝난 뒤)
		get_tree().create_timer(0.32).timeout.connect(func() -> void:
			if is_inside_tree():
				_animate_card_draw(drawn_t))

## v0.8.138: tm.setup_match() 가 Board 를 새로 만들기 때문에 UI 가 들고 있는 board 참조가 옛 보드를 가리킨다.
## 후반 진영 교체·재시작 뒤에도 슛 도넛·경로·카드 밴드가 tm.board 와 같은 골대를 보도록 항상 동기화한다.
func _sync_board() -> void:
	if tm != null and board != tm.board:
		board = tm.board

## ── UI 텍스트 ──
func _update_info() -> void:
	_sync_board()   # v0.8.138
	_clear_path_dots()  # 어떤 행동이든 실행되면 슛 경로 표시 off (v0.8.17)
	_update_ball_marker()
	_update_player_panel()
	_update_scoreboard()

	var team_name := "A팀(빨강)" if tm.current_team == Board.Team.A else "B팀(파랑)"
	var exhausted: bool = tm.moves_left <= 0 and tm.pass_used and tm.card_used
	if exhausted:
		_clear_selection()  # 행동 소진 시 선택 자동 해제 (v1.4)
	var remain_turns: int = tm.TURNS_PER_HALF - tm.turn_in_half + 1
	# v0.8.137: 260×420 정보 판 → 점수판 아래 4줄 상태줄로 압축 (같은 정보, 절반 이하 높이)
	var hand: Array = tm.deck.hands[tm.current_team]
	var hand_txt: String = "사용" if tm.card_used else ("없음" if hand.is_empty() else "보유: " + ", ".join(hand.map(func(c: int): return tm.deck.card_name(c))))
	info_label.text = "%s %d턴 · %s · 남은 턴 %d%s\n이동 %d · 패스 %s · 드리블 %s\n카드 %s · 공: %s\n[조작] 클릭=선택 · 재클릭=패스 · S슛 C카드 E종료" % [
		half_text(tm.half), tm.turn_in_half, team_name, tm.TURNS_PER_HALF - tm.turn_in_half + 1,
		" · 행동 소진" if exhausted else "",
		tm.moves_left,
		"사용" if tm.pass_used else "가능",
		"사용" if tm.dribble_used else "가능",
		hand_txt,
		"자유 공" if tm.ball.is_free() else str(tm.ball.owner.label()),
	]
	_refresh_minimap()
	_refresh_hand_marks()
	if _turn_lbl != null and tm != null:   # v0.8.147: 방송 스코어버그풍 턴 표시
		_turn_lbl.text = "턴 %d / %d" % [tm.turn_in_half, tm.TURNS_PER_HALF]
		_turn_min_lbl.text = "%d'" % _match_minute()
		_turn_badge_lbl.text = "1H" if tm.half <= 1 else "2H"
		_turn_bar.ratio = clampf(float(tm.turn_in_half) / float(maxi(1, tm.TURNS_PER_HALF)), 0.0, 1.0)
		_turn_bar.queue_redraw()

func half_text(h: int) -> String:
	return "전반" if h == 1 else "후반"

## 경기 시간 — 실제 축구 중계처럼 전반·후반을 이어 붙인 턴 수(분) (v0.8.129)
func _match_minute() -> int:
	if tm == null:
		return 1
	return (maxi(tm.half, 1) - 1) * tm.TURNS_PER_HALF + maxi(tm.turn_in_half, 1)

func _team_short(team: int) -> String:
	return "A팀" if team == Board.Team.A else "B팀"

## ── 미니맵 (v0.8.137) ────────────────────────────────────────────────
## 보드 9×15를 28×20 픽셀 칸으로 축소. 선수 칸은 팀 색 칩 + ATK|DEF 숫자(금색/하늘색),
## 공 소유 선수는 칩 아래 흰 점, 내가 선택한 선수는 노란 테두리.
func _draw_minimap() -> void:
	if minimap == null or tm == null:
		return
	var w: float = minimap.size.x
	var h: float = minimap.size.y
	var cw: float = w / float(Board.WIDTH)
	var ch: float = h / float(Board.HEIGHT)
	minimap.draw_rect(Rect2(0, 0, w, h), Color(0.118, 0.227, 0.165))          # 잔디
	var grid := Color(0.157, 0.282, 0.204)
	for c in range(Board.WIDTH + 1):
		minimap.draw_line(Vector2(c * cw, 0), Vector2(c * cw, h), grid, 1.0)
	for r in range(Board.HEIGHT + 1):
		minimap.draw_line(Vector2(0, r * ch), Vector2(w, r * ch), grid, 1.0)
	var ln := Color(0.337, 0.541, 0.392)                                      # 하프라인·센터서클·페널티 박스
	minimap.draw_line(Vector2(0, h * 0.5), Vector2(w, h * 0.5), ln, 1.0)
	minimap.draw_arc(Vector2(w * 0.5, h * 0.5), ch * 1.9, 0.0, TAU, 28, ln, 1.0)
	var bw: float = cw * 3.4
	minimap.draw_rect(Rect2((w - bw) * 0.5, 0, bw, ch * 2.6), ln, false, 1.0)
	minimap.draw_rect(Rect2((w - bw) * 0.5, h - ch * 2.6, bw, ch * 2.6), ln, false, 1.0)

	var f: Font = ThemeDB.fallback_font
	var fs: int = 10
	for p: Player in tm.players:
		if not p.is_on_field():
			continue
		var mcell: Vector2i = _view_cell(p.pos)   # v0.8.139: 미니맵도 화면 방향(플립)을 따른다
		var x: float = float(mcell.x) * cw
		var y: float = float(mcell.y) * ch
		var is_a: bool = p.team == Board.Team.A
		var bg := Color(0.28, 0.10, 0.11) if is_a else Color(0.086, 0.157, 0.32)
		var edge := Color(0.84, 0.23, 0.23) if is_a else Color(0.23, 0.44, 0.84)
		var sel: bool = selected_player != null and selected_player.id == p.id
		var bw_px: float = 1.0
		if sel:
			bg = Color(0.37, 0.32, 0.086)
			edge = Color(1.0, 0.885, 0.35)
			bw_px = 2.0
		var cr := Rect2(x + 1, y + 1, cw - 3, ch - 3)
		minimap.draw_rect(cr, bg)
		minimap.draw_rect(cr, edge, false, bw_px)
		minimap.draw_line(Vector2(x + cw * 0.5, y + 4), Vector2(x + cw * 0.5, y + ch - 5), bg.lightened(0.25), 1.0)
		var atk_txt: String = str(p.atk)
		var def_txt: String = str(p.def_)
		var asc: float = f.get_ascent(fs)
		var desc: float = f.get_descent(fs)
		var base_y: float = y + ch * 0.5 + (asc - desc) * 0.5 - 1.0
		var a_w: float = f.get_string_size(atk_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var d_w: float = f.get_string_size(def_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		minimap.draw_string(f, Vector2(x + 8.0 - a_w * 0.5, base_y), atk_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(1.0, 0.851, 0.349))
		minimap.draw_string(f, Vector2(x + 20.0 - d_w * 0.5, base_y), def_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(0.549, 0.8, 1.0))
		if tm.ball != null and tm.ball.owner == p:
			var bc := Vector2(x + cw * 0.5, y + ch - 1.5)
			minimap.draw_circle(bc, 3.6, Color(0.06, 0.07, 0.09))
			minimap.draw_circle(bc, 2.6, Color(0.98, 0.98, 0.965))

## 미니맵 다시 그리기 — 선택·이동·능력치·공 소유가 바뀔 때마다 호출 (v0.8.137)
func _refresh_minimap() -> void:
	if minimap != null:
		minimap.queue_redraw()

## log_it=false → 실제로 실행되지 않은 시도/안내(거부) — 경기 기록에 남기지 않는다 (v0.8.129)
func _show_result(action: String, res: Dictionary, log_it: bool = true) -> void:
	_refresh_minimap()   # v0.8.137: 판정·이동 후 미니맵 숫자/위치 갱신
	if not log_it:
		return
	# 경기 기록 — 방송 타임라인: "12'  [A팀] 행동 — 결과" + 판정 결과 색 + 주사위 값 (v0.8.129)
	var col := Color(0.75, 0.78, 0.85)
	var mark := ""
	if res.has("success"):
		mark = "성공" if bool(res["success"]) else "실패"
		col = Color(0.42, 0.85, 0.5) if bool(res["success"]) else Color(0.75, 0.78, 0.85)
	elif res.has("outcome"):
		match str(res["outcome"]):
			"success":
				mark = "성공"
				col = Color(0.42, 0.85, 0.5)
			"red":
				mark = "레드!"
				col = Color(0.95, 0.4, 0.35)
			"yellow":
				mark = "옐로카드"
				col = Color(0.95, 0.8, 0.3)
			"free_kick":
				mark = "프리킥"
				col = Color(0.95, 0.6, 0.3)
			"fail":
				mark = "실패"
				col = Color(0.78, 0.8, 0.86)
			_:
				mark = str(res["outcome"])
	elif res.has("goal"):
		mark = "GOAL!" if bool(res["goal"]) else "미득점"
		col = Color(0.42, 0.95, 0.5) if bool(res["goal"]) else Color(0.75, 0.78, 0.85)
	_rec_line("%d'  [%s] %s%s" % [_match_minute(), _team_short(tm.current_team), action, (" — " + mark) if mark != "" else ""], Color(0.98, 0.98, 1.0))
	var msg: String = str(res.get("message", res.get("reason", "")))
	if msg != "":
		_rec_line("　" + msg, col)
	# 주사위 줄은 이번 판정이 실제로 주사위를 굴렸을 때만 — 이동 등 굴림 없는 행동에 이전 눈이 남지 않게 (v0.8.129)
	if Dice.last_eye > 0 and (res.has("eye") or res.has("lo") or res.has("goal_low")):
		if int(res.get("rolls", 1)) >= 2 and int(res.get("eye2", 0)) > 0:
			_rec_line("　주사위 | %d, %d%s" % [int(res.get("eye", 0)), int(res["eye2"]), " (두 번 연속)" if not Dice.last_is_sum else ""], col)
		else:
			_rec_line("　주사위 | %d%s" % [Dice.last_eye, " (합계)" if Dice.last_is_sum else ""], col)
	# 판정 눈금 블록 — 성공 범위 초록, 나머지 회색, 굴린 눈 금테 강조 (v0.8.107) · v0.8.163 두 번째 눈도 강조
	if res.has("lo") and res.has("hi"):
		_rec_ticks(int(res["lo"]), int(res["hi"]), int(res.get("eye", Dice.last_eye)), str(res.get("basis", "atk")), int(res.get("eye2", 0)), int(res.get("rolls", 1)))
	elif res.has("goal_low"):
		_rec_ticks(int(res["goal_low"]), int(res["goal_high"]), int(res.get("gk_eye", Dice.last_eye)), str(res.get("basis", "def")), int(res.get("gk_eye2", 0)), int(res.get("gk_rolls", 1)))

## 기록 한 줄 추가 — 맨 아래로 자동 스크롤 (v0.8.107)
func _rec_line(txt: String, col: Color = Color(0.92, 0.93, 0.97)) -> void:
	if _rec_box == null:
		return
	var l := Label.new()
	l.text = txt
	l.add_theme_font_size_override("font_size", 11)
	l.add_theme_color_override("font_color", col)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(200, 0)
	_rec_box.add_child(l)
	if _rec_scroll != null:
		_rec_scroll.set_deferred("scroll_vertical", 1000000)

## 판정 눈금 블록 — 1~10 주사위, 성공 눈 초록·나머지 회색·굴린 눈 금테, 기준 색 테두리(ATK 금/DEF 하늘) (v0.8.107)
func _rec_ticks(lo: int, hi: int, eye: int, basis: String = "atk", eye2: int = 0, rolls: int = 1) -> void:
	if _rec_box == null:
		return
	var frame := PanelContainer.new()
	var fs := StyleBoxFlat.new()
	fs.bg_color = Color(0.09, 0.10, 0.14, 0.55)
	fs.border_color = Color(0.95, 0.77, 0.24) if basis == "atk" else Color(0.42, 0.66, 0.95)
	fs.set_border_width_all(2)
	fs.set_corner_radius_all(5)
	fs.content_margin_left = 5
	fs.content_margin_right = 5
	fs.content_margin_top = 4
	fs.content_margin_bottom = 4
	frame.add_theme_stylebox_override("panel", fs)
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 2)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_child(row)
	for i: int in range(1, 11):
		var in_rng: bool = i >= lo and i <= hi
		var lit: bool = i == eye or (eye2 > 0 and i == eye2)   # v0.8.163: 두 번째 굴림 눈도 금테
		var d := PanelContainer.new()
		var ds := StyleBoxFlat.new()
		ds.bg_color = Color(0.18, 0.62, 0.35) if in_rng else Color(0.10, 0.11, 0.14)
		ds.border_color = Color(0.98, 0.9, 0.4) if lit else Color(0.22, 0.24, 0.29)
		ds.set_border_width_all(2 if lit else 1)
		ds.set_corner_radius_all(3)
		d.add_theme_stylebox_override("panel", ds)
		d.custom_minimum_size = Vector2(17, 17)
		d.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var l := Label.new()
		l.text = str(i)
		l.add_theme_font_size_override("font_size", 9)
		l.add_theme_color_override("font_color", Color(0.96, 0.97, 1.0) if in_rng or lit else Color(0.5, 0.53, 0.6))
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		d.add_child(l)
		row.add_child(d)
	if rolls >= 2:
		var tl := Label.new()   # v0.8.163: 두 번 연속 필요 표식
		tl.text = "×%d" % rolls
		tl.add_theme_font_size_override("font_size", 10)
		tl.add_theme_color_override("font_color", Color(1.0, 0.8, 0.45))
		tl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(tl)
	_rec_box.add_child(frame)
	if _rec_scroll != null:
		_rec_scroll.set_deferred("scroll_vertical", 1000000)

## 턴 시작 기록 줄 — 방송 시계: 12'  A팀 차례 (v0.8.129 — 턴 수를 경기 시간처럼)
func _rec_turn(team: int, turn_no: int) -> void:
	var minute: int = (maxi(tm.half, 1) - 1) * tm.TURNS_PER_HALF + maxi(turn_no, 1)
	_rec_line("%d'  %s 차례" % [minute, _team_short(team)], Color(0.95, 0.8, 0.25))

## 슛존 밖 슛 — 공이 공격 골대를 향해 날아가다 골포스트 옆으로 빗겨 나가는 모션 (v0.8.6)
func _animate_shot_wide(from_px: Vector2, attacking_y: int, on_done: Callable) -> void:
	if _pending_shot_charge > 0.0:
		var cd: float = _pending_shot_charge
		_pending_shot_charge = 0.0
		_pending_shot_arc = 0.0
		await _charge_windup(from_px, cd)
	ball_flying = true
	ball_node.visible = true
	ball_node.z_index = BALL_Z
	ball_marker.visible = false
	var goal_px: Vector2 = _cell_to_px(Vector2i(4, attacking_y))  # 공격 골대 중앙 (y=-1 또는 15)
	var veer_dir: float = 1.0 if from_px.x <= goal_px.x else -1.0
	var near_post: Vector2 = goal_px + Vector2(veer_dir * CELL * 0.8, 0)
	var past_post: Vector2 = goal_px + Vector2(veer_dir * CELL * 2.4, 0)
	ball_node.position = from_px
	var tw := create_tween()
	tw.tween_property(ball_node, "position", near_post, 0.35) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.tween_property(ball_node, "position", past_post, 0.3) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	tw.tween_callback(func() -> void:
		ball_flying = false
		ball_node.visible = false
		ball_node.z_index = BALL_Z
		on_done.call())

## 키보드 키 느낌의 네모 행동 칩 (v0.8.5)
func _make_key_chip(txt: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = txt
	b.custom_minimum_size = Vector2(112, 46)
	b.focus_mode = Control.FOCUS_NONE
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.12, 0.13, 0.16, 1.0)
	sb.border_color = Color(0.8, 0.82, 0.88, 1.0)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(5)
	b.add_theme_stylebox_override("normal", sb)
	var sbp: StyleBoxFlat = sb.duplicate()
	sbp.bg_color = Color(0.24, 0.27, 0.34, 1.0)
	b.add_theme_stylebox_override("hover", sbp)
	b.add_theme_stylebox_override("pressed", sbp)
	b.add_theme_color_override("font_color", Color(0.95, 0.95, 1.0))
	b.add_theme_color_override("font_disabled_color", Color(0.45, 0.46, 0.52))
	b.add_theme_font_size_override("font_size", 18)
	b.pressed.connect(cb)
	return b

## 우하단 선수 정보 패널 갱신 — 선택 선수 능력치 + 가능한 행동 칩 (v0.8.5)
func _update_player_panel() -> void:
	if info_panel == null or tm == null:
		return
	# x = 메시지 박스와 동일 위치, y = 화면 하단에 붙임 (v0.8.7)
	info_panel.reset_size()
	await get_tree().process_frame
	var vs: Vector2 = get_viewport_rect().size
	# 좌측값 고정 — 너비가 늘어나면 우측으로 확장 (v0.8.16)
	var left_x: float = clampf(info_label.get_global_rect().position.x, 16.0, maxf(16.0, vs.x - 560.0))
	info_panel.position = Vector2(left_x, vs.y - info_panel.size.y - 120.0)
	var sel: Player = selected_player
	var my_turn: bool = sel != null and sel.team == tm.current_team
	var has_ball: bool = sel != null and tm.ball.owner == sel
	var can_shoot: bool = my_turn and has_ball and not tm.shot_occurred_this_turn
	if can_shoot:
		# 유효 사거리 안에 골대 경로가 없으면 슛 버튼 비활성화 (v0.8.16)
		can_shoot = Rules.can_shoot(board, sel, tm.players, tm._extra_shot_dice)   # v0.8.164: 거리 1칸(중간 칸 없음) 슛도 가능
	_update_shot_donuts(can_shoot)
	chips["S"].disabled = not can_shoot
	chips["P"].disabled = not (my_turn and has_ball and not tm.pass_used)
	chips["C"].disabled = not (my_turn and not tm.card_used)
	var prev_id: int = _panel_sel_id
	_panel_sel_id = sel.id if sel != null else -1
	if sel == null:
		_card_out(_pin_card)
		_clear_shot_donuts()
		# v0.8.138: _clear_selection 이 _panel_sel_id 를 먼저 -1 로 만들기 때문에 prev_id 가드가 풀려
		# 선택 해제(후반 시작 포함) 뒤에도 이전 선수 정보가 패널에 남던 문제 — 실제로 그려 둔 id 로 판단
		if prev_id != -1 or _panel_shown_id != -1:
			info_title_lbl.text = "선수 정보"
			info_stats_lbl.text = "내 말을 클릭하면 능력치와\n행동 판정이 표시됩니다"
			info_detail_lbl.text = ""
			_clear_dice_rows()
		_panel_shown_id = -1
		return
	if sel.id != prev_id:
		info_detail_lbl.text = ""
		_clear_dice_rows()  # 다른 선수 선택 시에만 초기화
		_clear_path_dots()
	var tname: String = "A팀(빨강)" if sel.team == Board.Team.A else "B팀(파랑)"
	info_title_lbl.text = "%s — %s" % [sel.label(), tname]   # v0.8.130: 이름(역할) — 팀 · '공 소유' 문구 제거
	info_stats_lbl.text = "공격력(ATK): %s    수비력(DEF): %s" % [_stat_with_bonus(sel.atk, sel.atk_bonus), _stat_with_bonus(sel.def_, sel.def_bonus)]
	_panel_shown_id = sel.id   # v0.8.138
	if sel.id != prev_id:
		_card_show(_pin_card, sel)

## ── 골대 도넛 + 슛 경로 프리뷰 (v0.8.107): 공 소유 선수 선택 시 활성, 도넛 클릭=프리뷰/재클릭=슛 ──
## v0.8.157: 선택 선수가 실제로 슛할 수 있는 골대 칸만 — 사거리 안 경로가 있는 골대만 과녁을 그린다
func _shot_goals() -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	if selected_player == null or tm == null or board == null:
		return out
	var ay: int = board.attack_goal_y[selected_player.team]
	var eff: int = selected_player.atk + tm._extra_shot_dice
	for p_info: Dictionary in board.shot_paths(selected_player.pos, ay):
		if int(p_info["distance"]) > eff:
			continue
		var g: Vector2i = p_info["goal"]
		if not out.has(g):
			out.append(g)
	return out

func _update_shot_donuts(can_shoot: bool) -> void:
	if not can_shoot or selected_player == null or tm == null or tm.ball.owner != selected_player:
		_clear_shot_donuts()
		return
	if _donut_nodes.size() > 0:
		return
	var goals: Array[Vector2i] = _shot_goals()
	_donut_cells.clear()
	for g: Vector2i in goals:
		_donut_cells.append(g)
		var d := DonutRing.new()
		d.position = _cell_to_px(g)
		d.z_index = 12
		add_child(d)
		_donut_nodes.append(d)

func _clear_shot_donuts() -> void:
	for n: Node2D in _donut_nodes:
		n.queue_free()
	_donut_nodes.clear()
	_donut_cells.clear()
	if _preview_on:
		_clear_shot_preview()

func _show_shot_preview(goal_cell: Vector2i) -> void:
	if selected_player == null or tm == null:
		return
	var ay: int = board.attack_goal_y[selected_player.team]
	var best: Dictionary = {}
	for p_info: Dictionary in board.shot_paths(selected_player.pos, ay):
		if p_info["goal"] == goal_cell and int(p_info["distance"]) <= selected_player.atk + tm._extra_shot_dice:
			best = p_info
			break
	if best.is_empty():
		return   # v0.8.157: 슛 불가 골대 — 알림 없이 무시 (과녁도 그리지 않는다)
	_clear_shot_preview()
	var cells: Array = []
	for c: Vector2i in best["cells"]:
		cells.append(c)
	cells.append(goal_cell)
	var pv := ShotPreview.new()
	pv.cells = _view_cells(cells)   # v0.8.139: 뷰 플립 반영
	pv.from_pt = _view_cell_px(selected_player.pos)
	pv.position = ORIGIN
	pv.cell_size = float(CELL)
	pv.z_index = 15
	add_child(pv)
	_shot_preview = pv
	_preview_on = true
	_preview_goal = goal_cell
	# v0.8.124: 경로상 상대 선수에게 태클·드리블과 같은 성공 눈 배지 + 코너 브래킷
	_show_shot_eyes(best["cells"])
	# v0.8.150: GK 가 골키퍼 존 안에 있으면 경로 위로 자동 이동(연출) + GK 저지 주사위 눈 배지
	_show_gk_cover(best["cells"], int(best["distance"]), goal_cell)

## 슛 경로 수비수 눈 배지 — 태클·드리블과 같은 방식: 코너 브래킷(굴리는 쪽 색) + 머리 위 눈 배지 (v0.8.124)
##  · 슛터 ATK vs 수비수 DEF — 초록 = 내가 굴려 DEF~ATK / 동률 그 눈 하나 / 빨강 = 상대가 굴려 1~DEF
func _show_shot_eyes(path_cells: Array) -> void:
	if selected_player == null or hint_root == null:
		return
	# v0.8.170: 슛 경로 주사위 값만 보여준다 — 드리블·태클 가능 주사위(접촉 대상 브래킷·눈 배지)는 숨김
	_hide_contact_marks()
	for c0: Vector2i in _shot_hint_cells:
		if hint_nodes.has(c0):
			hint_nodes[c0].queue_free()
			hint_nodes.erase(c0)
	_shot_hint_cells.clear()
	for cell: Vector2i in path_cells:
		var d: Player = _occupant_at(cell)
		if d == null or d.team == selected_player.team:
			continue
		if d.is_goalkeeper():
			continue   # v0.8.150/166: 골키퍼는 GK 저지 전용 눈 배지(_show_gk_cover)로만 표시 — 경로 수비 눈 배지(1~5) 없음
		var info: Dictionary = _roll_info_vals(selected_player.atk, d.def_)
		eye_list.append({ "p": d, "a": int(info["a"]), "d": int(info["d"]) })
		if not hint_nodes.has(cell):
			var bc: Color = info["col"]
			_set_hint(cell, Color(bc.r, bc.g, bc.b, 0.95), true)
			_shot_hint_cells.append(cell)
	_shot_eyes_on = true
	_rebuild_eye_markers()

## 슛 경로 배지·브래킷 정리 → 접촉(태클·드리블) 배지 복원 (v0.8.124)
func _clear_shot_eyes() -> void:
	for c0: Vector2i in _shot_hint_cells:
		if hint_nodes.has(c0):
			hint_nodes[c0].queue_free()
			hint_nodes.erase(c0)
	_shot_hint_cells.clear()
	_shot_eyes_on = false
	eye_list.clear()
	_clear_gk_cover()   # v0.8.150
	_restore_contact_marks()   # v0.8.170: 숨겼던 접촉(드리블·태클) 브래킷·눈 배지를 그대로 복원

## v0.8.150: 수비 GK 가 골키퍼 존(골키퍼 라인) 안에 있으면 슛 경로 위로 자동으로 이동하는 연출 +
## GK 저지 주사위 눈 배지. GK 는 경로와 무관하게 저지 판정을 하므로(v0.8.20) 경로상 가장 골문에 가까운
## GK 존 칸으로 미끄러져 들어간다. 실제 데이터 위치(gk.pos)는 바꾸지 않는다 — 미리보기 연출 전용.
func _show_gk_cover(path_cells: Array, distance: int, goal_cell: Vector2i = Vector2i(-1, -1)) -> void:
	_clear_gk_cover()
	if selected_player == null or tm == null or board == null:
		return
	var gk: Player = tm._find_goalkeeper_of(1 - selected_player.team)
	if gk == null or not gk.is_on_field():
		return
	if not board.in_gk_zone(gk.pos, gk.team):
		return   # 골키퍼 존 밖이면 저지 주사위 자체가 없다 (v0.8.20)
	# 경로 중 GK 존에 드는 칸 — 골문에 가장 가까운 칸
	var target := Vector2i(-1, -1)
	var best_d: int = 999
	var def_y: int = int(board.defend_goal_y[gk.team])
	for c: Vector2i in path_cells:
		if not board.in_gk_zone(c, gk.team):
			continue
		var dd: int = absi(c.y - def_y)
		if dd < best_d:
			best_d = dd
			target = c
	if target == Vector2i(-1, -1):
		# v0.8.155: 경로가 GK 존을 지나지 않아도(예: 2열에서 대각선으로 골대 진입) GK 저지 판정은 있다.
		#  → 공격받는 골대 칸 바로 앞 GK 존 칸을 점프 타깃으로 삼고 눈 배지는 반드시 띄운다.
		var gx: int = goal_cell.x
		if gx < 0 and path_cells.size() > 0:
			gx = (path_cells[path_cells.size() - 1] as Vector2i).x
		var zone_y: int = 0 if def_y == -1 else Board.HEIGHT - 1
		target = Vector2i(clampi(gx, Board.GOAL_WIDTH_MIN, Board.GOAL_WIDTH_MAX), zone_y)
	_ensure_hints()
	_gk_cover_id = gk.id
	_gk_cover_cell = target
	_gk_cover_dist = distance
	# v0.8.152: 미리보기에서는 골키퍼를 옮기지 않는다 — 말은 제자리, 눈 배지도 GK 자리 위에 그대로
	_show_gk_eye_badge(gk, gk.pos, distance)

## v0.8.163: GK 저지 눈 배지용 성공 조건 — GK 능력치 4, GK 는 굴리지 않는다(Rules._gk_shot_roll 과 같은 표)
##  · eff >= 4(초록, ×1): 슛터가 d10 한 번 — GK_DEF ~ eff 면 골 (동률이면 그 눈 하나)
##  · eff 1~3(주황, ×2): d10 두 번 — 두 번 모두 1 ~ eff 여야 골 ((eff/10)²)
##  · eff <= 0(빨강): 성공 눈 없음 — "골 불가" 요약 캡슐(0%)
func _gk_roll_vals(eff_atk: int) -> Dictionary:
	if eff_atk < 1:
		return { "eyes": [], "col": Color(1.0, 0.36, 0.36, 1.0), "text": "골 불가", "a": eff_atk, "d": Rules.GK_DEF, "auto": true, "rolls": 0 }
	if eff_atk < Rules.GK_DEF:
		var d_eyes: Array = []
		for e: int in range(1, eff_atk + 1):
			d_eyes.append(e)
		var d_txt: String = str(d_eyes[0]) if d_eyes.size() == 1 else "%d~%d" % [d_eyes[0], d_eyes[d_eyes.size() - 1]]
		return { "eyes": d_eyes, "col": Color(1.0, 0.72, 0.30, 1.0), "text": d_txt, "a": eff_atk, "d": Rules.GK_DEF, "rolls": 2 }
	var eyes: Array = []
	for e2: int in range(Rules.GK_DEF, eff_atk + 1):
		eyes.append(e2)
	var txt: String = str(eyes[0]) if eyes.size() == 1 else "%d~%d" % [eyes[0], eyes[eyes.size() - 1]]
	return { "eyes": eyes, "col": Color(0.45, 0.96, 0.55, 1.0), "text": txt, "a": eff_atk, "d": Rules.GK_DEF, "rolls": 1 }

## v0.8.150: GK 저지 주사위 눈 배지 — v0.8.163: GK 능력치 4 · 선형 거리보정 · eff 1~3 은 두 번 연속(×2)
##  · 거리 보정(제거 눈 = 거리 − 1)은 슛터 ATK 에서 먼저 뺀다 → eff = ATK − 거리 보정
##  · v0.8.169: 중거리 슛 보너스(+2)는 거리 보정에서 깎는다 → 보정 = max(0, 거리 − 1 − 2)
##  · eff >= 4(초록) = 슛터가 굴려 4~eff 면 골 / eff 1~3(주황 ×2) = 1~eff 두 번 연속 / eff <= 0(빨강) = 골 불가
func _show_gk_eye_badge(gk: Player, cell: Vector2i, distance: int) -> void:
	if hint_root == null or selected_player == null:
		return
	var rem: int = Rules._gk_range_removal(distance, tm._extra_shot_dice)   # v0.8.169: 중거리 슛 보너스 반영
	var eff_atk: int = selected_player.atk - rem
	var info: Dictionary = _gk_roll_vals(eff_atk)
	var grid := EyeChipGrid.new()
	_no_mouse(grid)
	grid.eyes = info["eyes"]
	grid.col = info["col"]
	grid.range_text = str(info["text"])
	grid.rolls = int(info.get("rolls", 1))   # v0.8.163: 두 번 굴려야 하면 "×2" 표식
	if bool(info.get("auto", false)):
		grid.auto_text = str(info["text"])   # eff<=0 — "골 불가" 요약 캡슐
	var gs: Vector2 = grid.total_size()
	grid.custom_minimum_size = gs
	grid.size = gs
	grid.position = (_cell_to_px(cell) + Vector2(-gs.x / 2.0, -14.0 - gs.y)).round()
	grid.z_as_relative = false
	grid.z_index = EYE_Z       # v0.8.163: 말·공·이모트 위 — GK 머리와 겹쳐도 가려지지 않는다
	grid.pivot_offset = Vector2(gs.x / 2.0, gs.y)
	grid.scale = Vector2(0.72, 0.72)
	grid.modulate = Color(1, 1, 1, 1)   # v0.8.153: 페이드인 의존 제거 — 트윈이 끊겨도 반드시 보인다
	hint_root.add_child(grid)
	var tw := grid.create_tween()
	tw.tween_property(grid, "scale", Vector2.ONE, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_gk_eye_node = grid

## v0.8.150: GK 경로 커버 연출 정리 — 눈 배지 제거 (v0.8.152: 말은 미리보기에서 움직이지 않는다)
##  (v0.8.153: 선방 점프 중에는 _gk_jumping 이라 제자리 리셋을 건너뛴다)
func _clear_gk_cover() -> void:
	if _gk_eye_node != null and is_instance_valid(_gk_eye_node):
		_gk_eye_node.queue_free()
	_gk_eye_node = null
	if _gk_cover_id != -1 and not _gk_jumping:
		var gk: Player = _player_by_id(_gk_cover_id)
		var node: Node2D = piece_nodes.get(_gk_cover_id)
		if gk != null and node != null and node.visible:
			node.position = _cell_to_px(gk.pos)
	_gk_cover_id = -1
	_gk_cover_cell = Vector2i(-1, -1)

## v0.8.152: 선방 점프 목표 칸 — 슛 경로(GK 저지 판정에 쓰인 최약 수비 경로) 중 골문에 가장 가까운 GK 존 칸
func _gk_save_jump_target(shooter: Player) -> Vector2i:
	if board == null or tm == null or shooter == null:
		return Vector2i(-1, -1)
	var gk: Player = tm._find_goalkeeper_of(1 - shooter.team)
	if gk == null:
		return Vector2i(-1, -1)
	var best: Dictionary = Rules.shot_preview_path(board, shooter, tm.players, tm._extra_shot_dice)
	var cells: Array = best.get("cells", [])
	var target := Vector2i(-1, -1)
	var best_d: int = 999
	var def_y: int = int(board.defend_goal_y[gk.team])
	for c: Vector2i in cells:
		if not board.in_gk_zone(c, gk.team):
			continue
		var dd: int = absi(c.y - def_y)
		if dd < best_d:
			best_d = dd
			target = c
	if target == Vector2i(-1, -1) and not best.is_empty():
		# v0.8.155: 경로가 GK 존을 지나지 않으면 골대 칸 바로 앞 GK 존 칸으로 (대각선 진입 슛)
		var gc: Vector2i = best["goal"]
		var zone_y: int = 0 if def_y == -1 else Board.HEIGHT - 1
		target = Vector2i(clampi(gc.x, Board.GOAL_WIDTH_MIN, Board.GOAL_WIDTH_MAX), zone_y)
	return target

## v0.8.174: GK 말이 다이빙 연출을 할 수 있는 상태인지 (노드가 있고 보이는지)
func _gk_node_ready(gk: Player) -> bool:
	if gk == null:
		return false
	var node: Node2D = piece_nodes.get(gk.id)
	return node != null and node.visible

## v0.8.174: GK 선방 공중 연출 — 공을 먼저 날려보내고, 목표 칸 '한 칸 앞'에 닿으면 다이빙을 시작한다.
##  마지막 한 칸은 GK 가 착지하는 시간(GK_SAVE_CATCH_TIME)에 맞춰 감속해 들어와,
##  공이 도착하는 순간이 곧 GK 가 그 칸에 눕는(=잡는) 순간이 된다.
func _gk_save_fly(from_px: Vector2, gk: Player, save_cell: Vector2i, stay: bool, res: Dictionary) -> void:
	var dest_px: Vector2 = _cell_to_px(save_cell if stay else gk.pos)
	var one_cell: float = float(CELL)
	if from_px.distance_to(dest_px) <= one_cell + 1.0:
		# 이미 한 칸 안 — 공이 출발하자마자 뛰어든다
		_gk_save_catch(from_px, dest_px, gk, save_cell, stay, res)
		return
	var lead_px: Vector2 = dest_px + (from_px - dest_px).normalized() * one_cell
	_fly_ball(from_px, lead_px, func() -> void:
		_gk_save_catch(lead_px, dest_px, gk, save_cell, stay, res))

## v0.8.174: 공이 목표 칸 한 칸 앞에 왔을 때 — 다이빙 시작 + 마지막 한 칸을 착지 시각에 맞춰 감속 비행
func _gk_save_catch(from_px: Vector2, dest_px: Vector2, gk: Player, save_cell: Vector2i, stay: bool, res: Dictionary) -> void:
	var dur: float = _gk_save_jump(gk, save_cell, stay)
	if dur <= 0.0:
		# 다이빙 연출을 못 하는 경우(이미 그 칸에 있음 등) — 공만 목적지로 보낸다
		var done_nj := func() -> void:
			_on_action_resolved(res)
			_update_ball_marker()
			_update_info()
		_pending_shot_charge = 0.0
		_pending_shot_arc = 0.0
		_fly_ball(from_px, dest_px, done_nj, 0.0, false, false)
		return
	# v0.8.171: 세이브 직후 공 데이터 위치도 GK 가 다이빙해 들어갈 칸으로 — 공 마커가
	#  점프 전 칸에 남아 '공은 옛 자리, GK 는 새 자리'가 되던 버그 수정
	if stay and tm != null and tm.ball != null and tm.ball.owner == gk:
		tm.ball.pos = save_cell
	var caught := func() -> void:
		# v0.8.188: 선방 — 잡는 순간 짧은 히트 스톱 + 작은 진동
		_hit_stop(0.05, 0.08)
		_tremor(5.0, 0.2)
		# 잡았다 — 남은 눕기·일어서기가 끝날 때까지 기다린다 (v0.8.153: 타이머 경합 방지)
		var t_wait: float = 0.0
		while _gk_jumping and t_wait < dur + 1.0:
			await get_tree().create_timer(0.02).timeout
			t_wait += 0.02
		_on_action_resolved(res)
		_update_ball_marker()
		_update_info()
	_fly_ball(from_px, dest_px, caught, GK_SAVE_CATCH_TIME, true, false)

## v0.8.152: GK 선방 점프 — 막은 순간 골키퍼 말이 그 경로 칸으로 다이빙해 막는다
## v0.8.171: '점프' → '다이빙(넘어지듯이)' — 몸을 목표 칸 쪽으로 눕히며 날아가 바닥에 누워 머물다 일어선다
##  · 좌우 다이빙은 몸을 크게 눕히고(~77°), 위아래 다이빙은 앞으로 넘어지듯 살짝 기울인다
##  · 팔 오버레이(양팔을 목표 쪽으로 뻗음) + 착지 먼지 + 누운 자세 → 일어서기
##  · stay = true 면 착지한 그 칸에 그대로 자리 잡는다(제자리 복귀 없음, 데이터 gk.pos·공 위치도 그 칸으로).
##  · 반환값 = 전체 연출 길이(초). 연출을 못 했으면 0.0.
func _gk_save_jump(gk: Player, cell: Vector2i, stay: bool = true) -> float:
	if gk == null or cell == Vector2i(-1, -1):
		return 0.0
	var node: Node2D = piece_nodes.get(gk.id)
	if node == null or not node.visible:
		return 0.0
	var home: Vector2 = _cell_to_px(gk.pos)
	var tgt: Vector2 = _cell_to_px(cell)
	if home.distance_to(tgt) < 1.0:
		return 0.0
	_gk_jumping = true
	var vis: Node2D = _piece_vis(gk)
	var base_scale: Vector2 = vis.scale if vis != null else Vector2.ONE
	var base_pos: Vector2 = vis.position if vis != null else Vector2.ZERO
	# v0.8.171: 다이빙 방향 — 목표 칸 쪽으로 몸을 눕힌다 (라디안, +는 시계 방향 = 오른쪽으로 눕기)
	var delta: Vector2 = tgt - home
	var lay: float = 0.0
	if absf(delta.x) >= absf(delta.y):
		lay = signf(delta.x) * 1.35     # 좌우 다이빙 — 거의 눕는다 (~77°)
	elif delta.y != 0.0:
		lay = signf(delta.y) * 0.45     # 위아래 다이빙 — 앞으로 넘어지듯 기울인다 (~26°)
	# ① 팔 오버레이 — 다이빙 동안 목표 쪽으로 뻗는 양팔 (접힘 → 뻗음 → 머무는 동안 유지 → 내리며 페이드)
	_gk_make_arms(gk, node)
	for arm: ColorRect in _gk_arms:
		if not is_instance_valid(arm):
			continue
		var side: float = -1.0 if int(arm.get_meta("side", -1)) < 0 else 1.0
		var atw := arm.create_tween()
		atw.tween_property(arm, "rotation", -side * 0.95, 0.12).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		atw.parallel().tween_property(arm, "scale", Vector2(1.0, 1.0), 0.12) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		atw.tween_property(arm, "rotation", -side * 1.25, 0.14).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		atw.parallel().tween_property(arm, "scale", Vector2(1.0, 1.14), 0.14) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		# v0.8.171: 누워 머무는 동안(≈0.32s)까지만 뻗어 있고, 일어서기 시작(0.52s) 전에 접히며 사라진다
		atw.tween_interval(0.06)
		atw.tween_property(arm, "rotation", -side * 0.40, 0.10).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
		atw.parallel().tween_property(arm, "scale", Vector2(1.0, 0.60), 0.10) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
		atw.parallel().tween_property(arm, "modulate:a", 0.0, 0.10)
		atw.tween_callback(func() -> void: arm.queue_free())
	# ② 몸 — 발사(살짝 뜨며 기울기) → 목표 칸으로 날아가 눕기 → 착지(먼지·반동) → 누워 머묾 → 일어서기 → (복귀 시에만) 홈으로
	var tw := create_tween()
	tw.tween_property(node, "position", home + delta * 0.30 + Vector2(0, -16), 0.12) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(node, "rotation", lay * 0.50, 0.12) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(node, "scale", Vector2(1.06, 0.96), 0.12) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.tween_property(node, "position", tgt + Vector2(0, 2), 0.15) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(node, "rotation", lay, 0.15) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(node, "scale", Vector2(1.12, 0.86), 0.15) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	# 착지 — 발밑 흙먼지 + 눕는 반동 (살짝 더 눌렸다가 바닥에 눕는다)
	tw.tween_callback(func() -> void: _spawn_dust(tgt))
	tw.tween_property(node, "position", tgt + Vector2(0, 4), 0.05).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(node, "scale", Vector2(1.16, 0.82), 0.05).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.tween_interval(0.20)   # 바닥에 누워 잠깐 머묾
	# 일어서기 — 몸을 세우며 원래 자세·크기로 (살짝 반동)
	tw.tween_property(node, "rotation", 0.0, 0.17).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(node, "scale", Vector2.ONE, 0.17).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(node, "position", tgt, 0.17).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.tween_interval(0.04)
	var dur: float = GK_SAVE_JUMP_TIME
	if not stay:
		# 막은 칸으로 옮길 수 없을 때(다른 선수가 서 있음)만 제자리로 돌아온다
		dur += GK_SAVE_JUMP_RETURN
		tw.tween_property(node, "position", (tgt + home) * 0.5 + Vector2(0, -14), 0.12) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		tw.tween_property(node, "position", home, 0.12).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	tw.tween_callback(func() -> void:
		if vis != null:
			vis.scale = base_scale
			vis.position = base_pos
		node.scale = Vector2.ONE
		node.rotation = 0.0
		_gk_jumping = false
		if stay:
			gk.pos = cell   # v0.8.153: 막은 칸에 그대로 자리 잡는다 (제자리 복귀 없음)
			if tm != null and tm.ball != null and tm.ball.owner == gk:
				tm.ball.pos = cell   # v0.8.171: 공 데이터 위치도 GK 와 함께 이동
		node.position = _cell_to_px(gk.pos))
	return dur

## v0.8.153: 선방 점프용 양팔 오버레이 — 어깨를 축으로 접힌 상태로 붙였다가 트윈으로 펼친다
func _gk_make_arms(gk: Player, node: Node2D) -> void:
	for a: Variant in _gk_arms:
		if a != null and is_instance_valid(a):
			a.queue_free()
	_gk_arms.clear()
	var col: Color = Color(0.84, 0.23, 0.23) if gk.team == Board.Team.A else Color(0.23, 0.44, 0.84)
	for side: int in [-1, 1]:
		var arm := ColorRect.new()
		_no_mouse(arm)
		arm.color = col
		arm.size = Vector2(4, 15)
		arm.pivot_offset = Vector2(2, 2)          # 어깨(위쪽 끝)가 회전축
		arm.position = Vector2(side * 9 - 2, -13)
		arm.rotation = -side * 0.22               # 시작 — 몸에 붙어 살짝 벌어진 자세
		arm.scale = Vector2(1.0, 0.55)            # 접힌 팔
		arm.z_index = 3
		arm.set_meta("side", side)
		var glove := ColorRect.new()
		_no_mouse(glove)
		glove.color = Color(0.98, 0.90, 0.72)     # 장갑
		glove.size = Vector2(6, 6)
		glove.position = Vector2(-1, 11)
		arm.add_child(glove)
		node.add_child(arm)
		_gk_arms.append(arm)

## v0.8.153: 선방 점프 후 GK 가 그 칸에 실제로 자리 잡을 수 있는지 — 다른 선수가 서 있으면 불가
func _gk_cell_free_for(gk: Player, cell: Vector2i) -> bool:
	if gk == null or cell == Vector2i(-1, -1):
		return false
	if not board.in_play(cell):
		return false
	for p: Player in tm.players:
		if p.id != gk.id and p.is_on_field() and p.pos == cell:
			return false
	return true

func _clear_shot_preview() -> void:
	if _shot_preview != null:
		_shot_preview.queue_free()
		_shot_preview = null
	_preview_on = false
	_preview_goal = Vector2i(999, 999)
	if _shot_eyes_on:
		_clear_shot_eyes()

## 슛 경로 미리보기 — 검은 점으로 공이 날아가는 경로 표시, 다시 누르면 숨김 (v0.8.15)
func _toggle_shot_path(sel: Player) -> void:
	if path_dots_on:
		_clear_path_dots()
		return
	var best: Dictionary = Rules.shot_preview_path(board, sel, tm.players, tm._extra_shot_dice)
	var cells: Array[Vector2i] = []
	for c: Vector2i in best.get("cells", []):
		if board.in_play(c):
			cells.append(c)
	if best.is_empty():
		return   # v0.8.157: 슛 불가 — 알림 없이 조용히 무시 (v0.8.164: 거리 1칸은 칸 목록이 비어도 슛 가능)
	_path_dot_cells.clear()
	for c: Vector2i in cells:
		_path_dot_cells.append(c)
	path_dots_on = true
	_ensure_path_dots()
	path_dots.visible = true
	path_dots.queue_redraw()
	# v0.8.150: GK 가 골키퍼 존 안에 있으면 이 경로로 자동 이동(연출) + GK 저지 주사위 눈 배지
	_show_gk_cover(cells, int(best.get("distance", cells.size() + 1)), best["goal"])
	_hide_contact_marks()   # v0.8.170: 슛 경로 주사위(슈터·수비·GK)만 — 드리블·태클 가능 주사위 안내는 숨김

func _ensure_path_dots() -> void:
	if path_dots != null:
		return
	path_dots = Node2D.new()
	path_dots.z_index = 15
	path_dots.visible = false
	path_dots.draw.connect(func() -> void:
		for c: Vector2i in _path_dot_cells:
			path_dots.draw_circle(_cell_to_px(c), 6.0, Color(0.05, 0.05, 0.05, 0.9)))
	add_child(path_dots)

func _clear_path_dots() -> void:
	path_dots_on = false
	_path_dot_cells.clear()
	if path_dots != null:
		path_dots.visible = false
		path_dots.queue_redraw()
	_clear_gk_cover()   # v0.8.150
	if not _preview_on:
		_restore_contact_marks()   # v0.8.170: 슛 경로 표시로 숨겼던 접촉 안내 복원

## 2칸 이동의 중간 칸 탐색 — from의 8이웃 중 비어 있고 to와 인접한 첫 칸 (v0.8.17)
func _two_step_mid(from: Vector2i, to: Vector2i) -> Vector2i:
	for d: Vector2i in Board.DIRS_8:
		var mid: Vector2i = from + d
		if board.in_play(mid) and mid != to and _occupant_at(mid) == null \
				and board.manhattan_like_distance(mid, to) == 1:
			return mid
	return Vector2i(999, 999)

## 칩 클릭 → 해당 행동의 성공 주사위 눈 표시 (v0.8.5)
func _on_chip_pressed(key: String) -> void:
	var sel: Player = selected_player
	if key == "C":
		_toggle_card_hand()
	if sel == null:
		return
	_clear_dice_rows()
	var opp: Player = _adjacent_opponent(sel)
	match key:
		"S":
			_toggle_shot_path(sel)   # 경로 표시가 설명 문구를 덮지 않게 먼저 실행 (v0.8.58)
			info_detail_lbl.text = "슛 성공 주사위 (위수비·아래GK)"
			var dfn: Player = opp if opp != null else _nearest_opponent(sel)
			if dfn != null:
				var blk := {}
				for eye: int in range(dfn.def_ + 1, sel.atk + 1):
					if eye >= 1 and eye <= 10:
						blk[eye] = true
				dice_rows.add_child(_dice_eye_row("수비 %s (DEF %d) — 초록 = 커트 안 당하고 통과" % [dfn.label(), dfn.def_], blk))
			var gk: Player = tm._find_goalkeeper_of(1 - sel.team)
			if gk != null:
				var sv := {}
				for eye: int in range(gk.def_ + 1, 11):  # 초록 = GK 선방 실패 = 내 슛 성공 (v0.8.10)
					sv[eye] = true
				dice_rows.add_child(_dice_eye_row("GK %s (DEF %d) — 초록 = GK를 뚫는 눈" % [gk.label(), gk.def_], sv))
		"P":
			if tm.pass_used:
				info_detail_lbl.text = "패스 — 이번 턴에 이미 사용했습니다 (턴당 1회)"
				return
			info_detail_lbl.text = "패스 성공 주사위 · 초록=성공"
			if opp != null:
				# v0.8.115: 패스 차단도 태클·드리블과 같은 통일 규칙 — ATK vs 상대 DEF, 동률이면 같은 눈만 성공
				var pb := {}
				var pcapt := ""
				if sel.atk > opp.def_:
					for eye: int in range(opp.def_, sel.atk + 1):
						if eye >= 1 and eye <= 10:
							pb[eye] = true
					pcapt = "패스 성공 눈 %d ~ %d (d10, 양끝 포함)" % [opp.def_, sel.atk]
				elif sel.atk == opp.def_:
					pb[sel.atk] = true
					pcapt = "동률 — 눈 %d 이어야 성공 (d10)" % sel.atk
					info_detail_lbl.text = "패스 성공 주사위 · 초록=성공 (동률: 같은 눈 필요)"
				else:
					for eye: int in range(opp.def_ + 1, 11):
						pb[eye] = true
					pcapt = "상대(수비) 굴림 — 1~%d 실패 / %d~10 성공 (d10)" % [opp.def_, opp.def_ + 1]
					info_detail_lbl.text = "패스 성공 주사위 · 초록=성공 (상대 굴림)"
				dice_rows.add_child(_dice_eye_row("수비 %s (DEF %d) — %s" % [opp.label(), opp.def_, pcapt], pb))
		"C":
			info_detail_lbl.text = "카드 — 턴당 1장, 같은 종류는 경기당 1회 (주사위 판정 없음)"
		"E":
			info_detail_lbl.text = "턴 종료 — 남은 행동을 버리고 즉시 상대 턴으로"
		"T":
			if opp != null:
				var tb := {}
				var tcap := ""
				var lo: int = 0
				var hi: int = -1
				if sel.def_ == opp.atk:
					# v0.8.112: 동률 — 굴려서 그 값(눈)이 나와야 성공
					info_detail_lbl.text = "태클 성공 주사위 · 초록=성공 (동률: 같은 눈 필요)"
					lo = sel.def_
					hi = sel.def_
					tcap = "동률 — 눈 %d 이어야 성공 (d10)" % sel.def_
				elif sel.def_ > opp.atk:
					# v0.8.111: 태클러 DEF > 소지자 ATK — 태클러가 굴림, 성공 눈 = 상대 ATK ~ 내 DEF (양끝 포함)
					info_detail_lbl.text = "태클 성공 주사위 · 초록=성공"
					lo = opp.atk
					hi = sel.def_
					tcap = "태클 성공 눈 %d ~ %d (d10, 양끝 포함)" % [lo, hi]
				else:
					# v0.8.110: 태클러 DEF < 소지자 ATK — 상대(소지자)가 d10 굴림, 1~ATK 면 실패
					info_detail_lbl.text = "태클 성공 주사위 · 초록=성공 (상대 굴림)"
					lo = opp.atk + 1
					hi = 10
					tcap = "상대(소지자) 굴림 — 1~%d 실패 / %d~10 성공 (d10)" % [opp.atk, opp.atk + 1]
				for eye: int in range(lo, hi + 1):
					if eye >= 1 and eye <= 10:
						tb[eye] = true
				dice_rows.add_child(_dice_eye_row(tcap, tb))
			else:
				info_detail_lbl.text = "태클 — 공 소유 상대와 인접한 뒤 그 칸 클릭"
		"D":
			if tm.dribble_used:
				info_detail_lbl.text = "드리블 — 이번 턴에 이미 사용했습니다 (턴당 1회)"
			elif opp != null and sel.atk > opp.def_:
				info_detail_lbl.text = "드리블 성공 주사위 · 초록=성공"
				var db := {}
				for eye: int in range(opp.def_, sel.atk + 1):
					if eye >= 1 and eye <= 10:
						db[eye] = true
				dice_rows.add_child(_dice_eye_row("드리블 성공 눈 %d ~ %d (d10, 양끝 포함)" % [opp.def_, sel.atk], db))
			elif opp != null and sel.atk == opp.def_:
				# v0.8.112: 동률 — 굴려서 그 값(눈)이 나와야 성공
				info_detail_lbl.text = "드리블 성공 주사위 · 초록=성공 (동률: 같은 눈 필요)"
				var db2 := {}
				db2[sel.atk] = true
				dice_rows.add_child(_dice_eye_row("동률 — 눈 %d 이어야 성공 (d10)" % sel.atk, db2))
			elif opp != null:
				info_detail_lbl.text = "드리블 대상 — 내 ATK %d < 상대 DEF %d: 수비자 굴림 (1~%d 실패 / %d~10 성공)" % [sel.atk, opp.def_, opp.def_, opp.def_ + 1]
			else:
				info_detail_lbl.text = "드리블 — 공을 가진 채 인접 상대 칸 클릭"

## d10 눈 1~10을 네모 주사위로 나열 — 성공 눈은 초록 (v0.8.9)
func _dice_eye_row(title: String, succ: Dictionary) -> VBoxContainer:
	# 카드 안 판정 행 — 설명 위 / 주사위 눈 아래로 축소 (v0.8.47)
	var hb := VBoxContainer.new()
	hb.add_theme_constant_override("separation", 1)
	var eyeline := HBoxContainer.new()
	eyeline.add_theme_constant_override("separation", 1)
	hb.add_child(eyeline)   # 도움말 캡션 줄 제거 — 눈만 표시, 설명은 위 항목 하나로 통일 (v0.8.56)
	for eye: int in range(1, 11):
		var pc := PanelContainer.new()
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.25, 0.8, 0.4, 1.0) if succ.has(eye) else Color(0.14, 0.15, 0.18, 1.0)
		sb.border_color = Color(0.92, 0.92, 0.97) if succ.has(eye) else Color(0.34, 0.35, 0.4)
		sb.set_border_width_all(2)
		sb.set_corner_radius_all(5)
		pc.add_theme_stylebox_override("panel", sb)
		pc.custom_minimum_size = Vector2(15, 15)
		var lb := Label.new()
		lb.text = str(eye)
		lb.add_theme_font_size_override("font_size", 14)
		lb.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lb.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		pc.add_child(lb)
		eyeline.add_child(pc)
	return hb

func _clear_dice_rows() -> void:
	if dice_rows != null:
		for c: Node in dice_rows.get_children():
			c.queue_free()

func _nearest_opponent(p: Player) -> Player:
	var best: Player = null
	var bd: int = 999
	for q: Player in tm.players:
		if q.is_on_field() and q.team != p.team:
			var d: int = board.manhattan_like_distance(p.pos, q.pos)
			if d < bd:
				bd = d
				best = q
	return best

func _adjacent_opponent(p: Player) -> Player:
	for q: Player in tm.players:
		if q.is_on_field() and q.team != p.team and board.manhattan_like_distance(p.pos, q.pos) == 1:
			return q
	return null

func _show_goal_banner() -> void:
	var banner := ColorRect.new()
	_no_mouse(banner)
	banner.color = Color(0, 0, 0, 0.7)
	banner.position = ORIGIN + Vector2(0, (Board.HEIGHT / 2.0) * CELL - 60)
	banner.size = Vector2(Board.WIDTH * CELL, 120)
	add_child(banner)
	var lbl := Label.new()
	_no_mouse(lbl)
	lbl.text = "G O A L !"
	lbl.add_theme_font_size_override("font_size", 48)
	lbl.add_theme_color_override("font_color", Color(1, 0.9, 0.2))
	lbl.position = banner.position + Vector2(0, 30)
	lbl.size = Vector2(banner.size.x, 60)
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(lbl)
	var timer := get_tree().create_timer(2.0)
	timer.timeout.connect(func() -> void:
		banner.queue_free()
		lbl.queue_free()
	)


## PNG 로드 — 에디터 임포트 실패 시 원본 바이트를 직접 파싱해 텍스처 생성 (v0.8.30)
func _load_tex(rel: String) -> Texture2D:
	var t: Texture2D = load("res://" + rel)
	if t != null:
		return t
	var f := FileAccess.open("res://" + rel, FileAccess.READ)
	if f == null:
		return null
	var img := Image.new()
	if img.load_png_from_buffer(f.get_buffer(f.get_length())) != OK:
		return null
	print("[에셋] 임포트 캐시 없음 — 직접 파싱 로드: ", rel)
	return ImageTexture.create_from_image(img)

## 카드 아트 전용 로드 — 임포트 캐시를 건너뛰고 PNG 원본 바이트를 항상 직접 파싱 (v0.8.43)
## 구버전 캐시(구 비율 텍스처)가 남아 있어도 새 그림이 그대로 반영된다
func _load_tex_fresh(rel: String) -> Texture2D:
	var f := FileAccess.open("res://" + rel, FileAccess.READ)
	if f == null:
		return null
	var img := Image.new()
	if img.load_png_from_buffer(f.get_buffer(f.get_length())) != OK:
		return null
	var tex := ImageTexture.create_from_image(img)
	print("[카드아트] 직접 로드: ", rel, " ", img.get_size())
	return tex

## ── 선수 정보 카드 — 트레이딩 카드 스타일 팝업, 노드 프레임 + PNG 오버레이 (v0.8.27) ──
func _build_player_card() -> void:
	player_card = Control.new()
	_no_mouse(player_card)
	player_card.position = Vector2(16, 150)
	player_card.size = Vector2(240, 336)
	player_card.visible = false
	ui_layer.add_child(player_card)
	# v0.8.159: 카드 그림자 — 카드 뒤로 비낀 어두운 판 (카드가 떠 보이게)
	var shadow := Panel.new()
	_no_mouse(shadow)
	var sb_sh := StyleBoxFlat.new()
	sb_sh.bg_color = Color(0.0, 0.0, 0.0, 0.45)
	sb_sh.set_corner_radius_all(18)
	shadow.add_theme_stylebox_override("panel", sb_sh)
	shadow.position = Vector2(3, 5)
	shadow.size = Vector2(240, 336)
	player_card.add_child(shadow)
	_card_bg_root = Control.new()
	_no_mouse(_card_bg_root)
	_card_bg_root.size = Vector2(240, 336)
	player_card.add_child(_card_bg_root)
	# 노드 조합 프레임 — PNG 로드 실패 시에도 카드 형태 유지
	_card_panel(Vector2(0, 0), Vector2(240, 336), 16, Color(0.11, 0.1, 0.13))
	_card_frame_panel = _card_panel(Vector2(4, 4), Vector2(232, 328), 13, Color(0.78, 0.16, 0.14))
	_card_panel(Vector2(8, 8), Vector2(224, 320), 10, Color(1, 0.84, 0.35))
	_card_panel(Vector2(12, 12), Vector2(216, 312), 8, Color(0.97, 0.95, 0.9))
	_card_panel(Vector2(20, 20), Vector2(104, 34), 8, Color(0.12, 0.11, 0.14))
	_card_panel(Vector2(34, 64), Vector2(171, 142), 8, Color(0.99, 0.98, 0.96))
	_card_panel(Vector2(14, 216), Vector2(212, 116), 8, Color(0.12, 0.11, 0.14))   # 정보 칸 — 항목 전체를 감쌈 (v0.8.51)
	_card_tex = TextureRect.new()
	_no_mouse(_card_tex)
	_card_tex.position = Vector2.ZERO
	_card_tex.size = Vector2(240, 336)
	_card_tex.stretch_mode = TextureRect.STRETCH_SCALE
	_card_tex.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	player_card.add_child(_card_tex)   # PNG가 임포트되어 있으면 노드 프레임 위를 그대로 덮음
	# v0.8.128: PNG 아트 위 덧칠 — 합쳐진 제목 띠를 '이름 배경 / ATK / DEF'로 따로 분리,
	#           선수 이미지 아래 ATK·DEF 박스는 지우고, 아래 칸은 '적용된 능력 카드 이름' 전용으로
	var cream := Color(0.97, 0.95, 0.9)
	_card_cover(Vector2(15, 15), Vector2(210, 44), cream, 8)                        # 아트의 합친 제목 띠 지움 (v0.8.159)
	_card_cover(Vector2(20, 20), Vector2(104, 34), Color(0.14, 0.12, 0.16), 8, Color(0.72, 0.58, 0.28), 1)   # 이름 전용 배경 (v0.8.160 금색 얇은 테두리)
	_card_cover(Vector2(34, 218), Vector2(172, 52), cream, 6)                         # 이미지 아래 ATK·DEF 박스 삭제
	# v0.8.133: 아트의 '범용 선수' 그림을 지우고 이 선수의 외형 초상(128x128)을 그 자리에 — 선수마다 다른 그림
	_card_spr_bg = _card_cover(Vector2(35, 65), Vector2(170, 140), Color(0.99, 0.98, 0.96), 6, Color(0.78, 0.16, 0.14), 2)   # v0.8.160 팀 색 테두리
	_card_spr = TextureRect.new()
	_no_mouse(_card_spr)
	_card_spr.position = Vector2(40, 70)     # v0.8.134: 컨셉 시트 상반신 컷 320x260 → 160x130
	_card_spr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE   # v0.8.135: 텍스처 최소크기(320x260)가 size를 밀어내 카드 밖으로 넘치던 문제 수정
	_card_spr.size = Vector2(160, 130)
	_card_spr.stretch_mode = TextureRect.STRETCH_SCALE
	_card_spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	player_card.add_child(_card_spr)
	# v0.8.159: 능력치 배지 — 'ATK/DEF' 캡션 + 큰 숫자 의 2단 배지 (능력 카드로 오른 값은 '기본+N' 초록)
	_card_badge(Vector2(130, 20), Vector2(48, 34), Color(1, 0.85, 0.35))   # ATK 배지
	_card_badge(Vector2(180, 20), Vector2(48, 34), Color(0.55, 0.8, 1))    # DEF 배지
	_card_name_lbl = _card_label(Rect2(22, 22, 100, 30), 16, Color(1, 0.96, 0.82))
	_card_atk_cap = _card_label(Rect2(130, 21, 48, 11), 8, Color(1, 0.85, 0.35, 0.75))
	_card_atk_cap.text = "ATK"
	_card_def_cap = _card_label(Rect2(180, 21, 48, 11), 8, Color(0.55, 0.8, 1, 0.75))
	_card_def_cap.text = "DEF"
	_card_atk_lbl = _card_label(Rect2(130, 31, 48, 22), 15, Color(1, 0.85, 0.35))
	_card_def_lbl = _card_label(Rect2(180, 31, 48, 22), 15, Color(0.55, 0.8, 1))
	# 아래 칸 → 적용된 능력 카드 (v0.8.136: 이름 칸을 크게 늘려 '작은 능력 카드'가 칸 안에 들어간 모양으로)
	_card_slot = Panel.new()
	_no_mouse(_card_slot)
	var sb_slot := StyleBoxFlat.new()
	sb_slot.bg_color = Color(0.115, 0.105, 0.14)
	sb_slot.border_color = Color(1.0, 0.84, 0.35)
	sb_slot.set_border_width_all(2)
	sb_slot.set_corner_radius_all(10)
	_card_slot.add_theme_stylebox_override("panel", sb_slot)
	_card_slot.position = Vector2(18, 210)
	_card_slot.size = Vector2(204, 110)
	player_card.add_child(_card_slot)
	# 머리글 칩 — '능력 카드' (v0.8.159: 작은 알약 모양)
	var cap_chip := Panel.new()
	_no_mouse(cap_chip)
	var sb_chip := StyleBoxFlat.new()
	sb_chip.bg_color = Color(0.2, 0.17, 0.1)
	sb_chip.border_color = Color(0.6, 0.5, 0.22)
	sb_chip.set_border_width_all(1)
	sb_chip.set_corner_radius_all(6)
	cap_chip.add_theme_stylebox_override("panel", sb_chip)
	cap_chip.position = Vector2(26, 211)
	cap_chip.size = Vector2(78, 24)
	player_card.add_child(cap_chip)
	var slot_line := Panel.new()
	_no_mouse(slot_line)
	var sb_line := StyleBoxFlat.new()
	sb_line.bg_color = Color(0.34, 0.29, 0.18)
	slot_line.add_theme_stylebox_override("panel", sb_line)
	slot_line.position = Vector2(26, 235)
	slot_line.size = Vector2(188, 1)
	player_card.add_child(slot_line)
	_card_slot_cap = _card_label(Rect2(26, 211, 78, 24), 10, Color(0.92, 0.77, 0.36))
	_card_slot_cap.text = "능력 카드"
	_card_stats_lbl = _card_label(Rect2(26, 239, 188, 24), 15, Color(1, 0.93, 0.68))
	_card_stats_lbl.clip_text = true
	_card_stats_lbl.text = ""
	_card_note_lbl = _card_label(Rect2(26, 264, 188, 48), 10, Color(0.72, 0.77, 0.88))
	_card_note_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_card_note_lbl.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	_card_note_lbl.text = ""
	# v0.8.160: 적용 카드가 없을 때 칸 가운데 안내 (빈 검은 상자만 남지 않게)
	_card_empty_lbl = _card_label(Rect2(26, 262, 188, 28), 10, Color(0.52, 0.55, 0.66))
	_card_empty_lbl.text = "적용 중인 능력 카드 없음"
	# v0.8.160: 정보 칸 위쪽 안쪽 하이라이트 선
	_card_cover(Vector2(24, 212), Vector2(192, 1), Color(1, 1, 1, 0.07), 0)
## PNG 아트 위에 덧칠하는 판 (v0.8.128) — _card_tex 뒤에 추가되어 아트를 가린다
func _card_cover(pos: Vector2, sz: Vector2, col: Color, radius: int = 6, border: Color = Color(0, 0, 0, 0), bw: int = 0) -> Panel:
	var pn := Panel.new()
	_no_mouse(pn)
	var sb := StyleBoxFlat.new()
	sb.bg_color = col
	sb.set_corner_radius_all(radius)
	if bw > 0:
		sb.border_color = border
		sb.set_border_width_all(bw)
	pn.add_theme_stylebox_override("panel", sb)
	pn.position = pos
	pn.size = sz
	player_card.add_child(pn)
	return pn

func _card_panel(pos: Vector2, sz: Vector2, radius: int, col: Color) -> Panel:
	var pn := Panel.new()
	_no_mouse(pn)
	var sb := StyleBoxFlat.new()
	sb.bg_color = col
	sb.set_corner_radius_all(radius)
	pn.add_theme_stylebox_override("panel", sb)
	pn.position = pos
	pn.size = sz
	_card_bg_root.add_child(pn)
	return pn

## 제목줄 능력치 배지 — 하단 ATK/DEF 박스와 동일 스타일(검은 바탕 + 능력색 테두리) (v0.8.51)
func _card_badge(pos: Vector2, sz: Vector2, border: Color) -> Panel:
	var pn := Panel.new()
	_no_mouse(pn)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.12, 0.11, 0.14)
	sb.set_corner_radius_all(7)
	sb.border_color = border
	sb.set_border_width_all(2)
	pn.add_theme_stylebox_override("panel", sb)
	pn.position = pos
	pn.size = sz
	player_card.add_child(pn)
	# v0.8.160: 배지 위쪽 유리 광택 (반투명 흰 띠)
	var gl := Panel.new()
	_no_mouse(gl)
	var sbg := StyleBoxFlat.new()
	sbg.bg_color = Color(1, 1, 1, 0.09)
	sbg.set_corner_radius_all(2)
	gl.add_theme_stylebox_override("panel", sbg)
	gl.position = Vector2(4, 3)
	gl.size = Vector2(maxf(4.0, sz.x - 8.0), 3)
	pn.add_child(gl)
	return pn

func _card_label(r: Rect2, fs: int, col: Color) -> Label:
	var l := Label.new()
	_no_mouse(l)
	l.position = r.position
	l.size = r.size
	l.add_theme_font_size_override("font_size", fs)
	l.add_theme_color_override("font_color", col)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	player_card.add_child(l)
	return l

func _capture_card_refs() -> Dictionary:
	return { "root": player_card, "tex": _card_tex, "spr": _card_spr, "spr_bg": _card_spr_bg, "name": _card_name_lbl, "atk": _card_atk_lbl, "def": _card_def_lbl, "atk_cap": _card_atk_cap, "def_cap": _card_def_cap, "stats": _card_stats_lbl, "note": _card_note_lbl, "slot": _card_slot, "slot_cap": _card_slot_cap, "empty": _card_empty_lbl, "frame": _card_frame_panel, "shown": false, "pid": -1, "band_team": -2, "twn": null }

## v0.8.182: 팀 세팅 화면용 선수 카드 — 메인 화면 선수 카드와 같은 그림(프레임·초상·ATK/DEF 배지·능력 카드 칸)을
##  새로 만들어 돌려준다. 기존 카드 3장(내 핀·상대 호버·상대 핀)의 멤버 참조는 저장했다가 되돌린다.
## v0.8.184: 경기 화면(board_ui)과 타이틀/셸이 창 크기를 정하는 단일 규칙
static func window_size_for(scr: Vector2i) -> Vector2i:
	return Settings.board_window_size(scr)

func make_player_card(p: Player, scale_f: float = 0.62) -> Control:
	var saved: Array = [player_card, _card_bg_root, _card_frame_panel, _card_tex, _card_spr, _card_spr_bg, _card_name_lbl, _card_atk_lbl, _card_def_lbl, _card_atk_cap, _card_def_cap, _card_stats_lbl, _card_note_lbl, _card_slot, _card_slot_cap, _card_empty_lbl]
	_build_player_card()
	var ctrl: Control = player_card
	ui_layer.remove_child(ctrl)
	ctrl.visible = true
	ctrl.position = Vector2.ZERO
	var cd: Dictionary = _capture_card_refs()
	_card_content(cd, p)
	_card_no_mouse(cd)
	player_card = saved[0]
	_card_bg_root = saved[1]
	_card_frame_panel = saved[2]
	_card_tex = saved[3]
	_card_spr = saved[4]
	_card_spr_bg = saved[5]
	_card_name_lbl = saved[6]
	_card_atk_lbl = saved[7]
	_card_def_lbl = saved[8]
	_card_atk_cap = saved[9]
	_card_def_cap = saved[10]
	_card_stats_lbl = saved[11]
	_card_note_lbl = saved[12]
	_card_slot = saved[13]
	_card_slot_cap = saved[14]
	_card_empty_lbl = saved[15]
	ctrl.set_meta("cd", cd)
	ctrl.scale = Vector2(scale_f, scale_f)
	return ctrl

## v0.8.182: 팀 세팅 화면용 능력 카드 뒷면 (미생성 선수 카드 자리)
func make_card_back(team_i: int, sz: Vector2) -> Control:
	var b := CardBack.new()
	b.team = team_i
	b.size = sz
	b.custom_minimum_size = sz
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return b

## v0.8.159: 정보 패널용 능력치 문자열 — 능력 카드 증가분이 있으면 "7 (+2)" 처럼 붙인다
func _stat_with_bonus(value: int, bonus: int) -> String:
	if bonus > 0:
		return "%d (+%d)" % [value, bonus]
	return str(value)

## v0.8.159: 능력치 라벨 — 능력 카드 증가분(bonus)이 있으면 "기본+N" 초록으로, 없으면 원래 색 숫자
func _set_card_stat(lbl: Label, value: int, bonus: int, base_col: Color) -> void:
	if lbl == null:
		return
	if bonus > 0:
		lbl.text = "%d+%d" % [value - bonus, bonus]
		lbl.add_theme_color_override("font_color", Color(0.55, 0.96, 0.6))
	else:
		lbl.text = str(value)
		lbl.add_theme_color_override("font_color", base_col)

## 카드 내용 갱신 — 아트·프레임색·능력치 + "적용된 카드" 칸 (v0.8.107)
func _card_content(cd: Dictionary, p: Player) -> void:
	var key := "card_a"
	if p.is_goalkeeper():
		key = "card_gk_a" if p.team == Board.Team.A else "card_gk_b"
	elif p.team == Board.Team.B:
		key = "card_b"
	var tex: Texture2D = _load_tex("assets/%s.png" % key)
	var tx := cd["tex"] as TextureRect
	tx.texture = tex
	tx.visible = tex != null
	var colors := {
		"card_a": Color(0.78, 0.16, 0.14), "card_b": Color(0.18, 0.35, 0.78),
		"card_gk_a": Color(0.11, 0.55, 0.25), "card_gk_b": Color(0.82, 0.59, 0.11),
	}
	var frame := cd["frame"] as Panel
	if frame != null:
		var sb: StyleBoxFlat = frame.get_theme_stylebox("panel")
		sb.bg_color = colors[key]
	# v0.8.133: 선수 외형별 고해상도 초상 — 등번호로 p1~p10 (GK는 gk), 팀 색(red/blue)별 시트의 idle_down 프레임
	var team_txt: String = "red" if p.team == Board.Team.A else "blue"
	var vname: String = "gk"
	if not p.is_goalkeeper():
		if p.sprite_variant != "":   # v0.8.182: 팀 세팅에서 배정한 외형(보드 말과 같은 p1~p10)
			vname = p.sprite_variant
		else:
			vname = "p%d" % mini(p.number - 1, 10) if p.number >= 2 else ["p1", "p2", "p3"][p.id % 3]
	var port: Texture2D = _load_tex("assets/card_ports/%s_%s.png" % [team_txt, vname])
	var sp := cd.get("spr") as TextureRect
	if sp != null:
		sp.texture = port
		sp.visible = port != null
	# v0.8.160: 초상 테두리·정보 칸 바탕을 팀 색에 맞춘다
	var team_col: Color = Color(0.78, 0.16, 0.14) if p.team == Board.Team.A else Color(0.18, 0.35, 0.78)
	if frame != null:
		team_col = (frame.get_theme_stylebox("panel") as StyleBoxFlat).bg_color
	var sbg := cd.get("spr_bg") as Panel
	if sbg != null:
		var sb2: StyleBoxFlat = sbg.get_theme_stylebox("panel")
		sb2.bg_color = Color(0.99, 0.965, 0.915) if p.team == Board.Team.A else Color(0.915, 0.945, 0.995)
		sb2.border_color = team_col.lightened(0.12)
	var slotp: Panel = cd.get("slot") as Panel
	if slotp != null:
		var sb3: StyleBoxFlat = slotp.get_theme_stylebox("panel")
		sb3.bg_color = Color(0.115, 0.105, 0.14).lerp(team_col, 0.08)
	var role_only: String = "GK" if p.is_goalkeeper() else ["DF", "MF", "FW"][p.role - 1]
	# v0.8.130: 카드 이름 칸에 등번호 + 애칭 (없으면 포지션)
	(cd["name"] as Label).text = ("%d %s" % [p.number, p.pname]) if p.pname != "" else role_only
	# v0.8.159: 능력 카드로 오른 능력치는 "기본+N" 초록 — 예) DEF 5 가 +2 되면 "5+2"
	_set_card_stat(cd["atk"] as Label, p.atk, p.atk_bonus, Color(1.0, 0.85, 0.35))
	_set_card_stat(cd["def"] as Label, p.def_, p.def_bonus, Color(0.55, 0.8, 1.0))
	# v0.8.128: 이 선수 팀에 적용된 능력 카드 '이름'만 — 없으면 빈 칸 (문구·공 소유 표시 없음)
	# v0.8.136: 작은 능력 카드 칸 — 이름(큰 글씨) + 효과 문구(작게), 카드가 여럿이면 이름만 줄여 나열
	var names: Array[String] = []
	var notes: Array[String] = []
	for a: Dictionary in tm.active_cards.get(int(p.team), []) as Array:
		names.append(str(a["name"]))
		var nt: String = str(a.get("note", ""))
		if nt != "":
			notes.append(nt)
	var nm_lbl := cd["stats"] as Label
	nm_lbl.text = " · ".join(names)
	var nm_fs: int = 15 if names.size() <= 1 else 12
	nm_lbl.add_theme_font_size_override("font_size", nm_fs)
	var nt_lbl := cd.get("note") as Label
	var nt_txt: String = ""
	if nt_lbl != null:
		nt_txt = " · ".join(notes) if notes.size() <= 1 else "\n".join(notes)
		nt_lbl.text = nt_txt
	var cap_lbl := cd.get("slot_cap") as Label
	if cap_lbl != null:
		cap_lbl.text = "능력 카드" if names.size() <= 1 else "능력 카드 %d장" % names.size()
	# v0.8.160: 이름·효과 문구를 칸 안 남은 영역(239~313)에 세로 가운데로 모은다 (빈 칸이면 안내 문구)
	var has_any: bool = names.size() > 0
	var nm_wrap: bool = names.size() > 1
	nm_lbl.visible = has_any
	nm_lbl.clip_text = not nm_wrap
	nm_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if nm_wrap else TextServer.AUTOWRAP_OFF
	nm_lbl.vertical_alignment = VERTICAL_ALIGNMENT_TOP if nm_wrap else VERTICAL_ALIGNMENT_CENTER
	var nm_h: float = 24.0
	if nm_wrap:
		nm_h = clampf(_card_text_h(nm_lbl, nm_lbl.text, 188.0, nm_fs, true) + 2.0, 24.0, 44.0)
	var nt_h: float = 0.0
	if nt_lbl != null:
		nt_lbl.visible = has_any and nt_txt != ""
		if nt_lbl.visible:
			nt_h = clampf(_card_text_h(nt_lbl, nt_txt, 188.0, 10, true) + 2.0, 16.0, 50.0)
	var empt := cd.get("empty") as Label
	if empt != null:
		empt.visible = not has_any
	var total: float = nm_h + (4.0 + nt_h if nt_h > 0.0 else 0.0)
	var area_top: float = 239.0
	var area_bot: float = 313.0
	var y0: float = area_top + maxf(0.0, (area_bot - area_top - total) * 0.5)
	nm_lbl.position = Vector2(26.0, y0)
	nm_lbl.size = Vector2(188.0, nm_h)
	if nt_lbl != null and nt_lbl.visible:
		nt_lbl.position = Vector2(26.0, y0 + nm_h + 4.0)
		nt_lbl.size = Vector2(188.0, nt_h)
	if empt != null:
		empt.position = Vector2(26.0, area_top + (area_bot - area_top - 28.0) * 0.5)
		empt.size = Vector2(188.0, 28.0)

## v0.8.160: 카드 칸 글자 높이 측정 (줄바꿈 포함)
func _card_text_h(lbl: Label, txt: String, width: float, fs: int, wrap: bool) -> float:
	if txt == "" or lbl == null:
		return 0.0
	var f: Font = lbl.get_theme_font("font")
	if f == null:
		return float(fs) * 1.4
	if not wrap:
		return f.get_height(fs)
	var sz: Vector2 = f.get_multiline_string_size(txt, HORIZONTAL_ALIGNMENT_CENTER, width, fs)
	if sz.y <= 0.0:
		sz.y = float(fs) * 1.5
	return sz.y

## 보드의 화면상 사각형 — _apply_fit 변환 포함 (v0.8.107)
func _board_screen_rect() -> Rect2:
	var gt := get_global_transform()
	var p1: Vector2 = gt * ORIGIN
	var p2: Vector2 = gt * (ORIGIN + Vector2(Board.WIDTH, Board.HEIGHT) * float(CELL))
	return Rect2(p1, p2 - p1)

## 카드 지오메트리 — 경기장 왼쪽 가장자리에 밀착, 세로 8칸(칸 화면 픽셀 × 8)로 확대 (v0.8.107)
func _card_geo(p: Player) -> Dictionary:
	var br := _board_screen_rect()
	var card_h: float = br.size.y * 0.5 * 0.9   # 경기장 세로의 절반 × 90% (v0.8.107)
	var s: float = clampf(card_h / 336.0, 0.7, 2.4)
	var w: float = 240.0 * s
	var fx: float = maxf(2.0, br.position.x - w - 10.0)
	# v0.8.138: 밴드는 팀이 아니라 '지금 아래 골대를 지키는 팀' 기준 — 후반 진영 교체 때 카드가 선수를 따라간다
	var bottom_team: int = _screen_bottom_team()   # v0.8.139: 뷰 플립까지 반영한 '화면 아래' 팀
	var cy: float = (br.end.y - 336.0 * s - 6.0) if p.team == bottom_team else (br.position.y + 6.0)
	return { "s": s, "w": w, "fx": fx, "cy": cy }

## 슬라이드 인 — 팀 밴드 고정: A=경기장 하단, B=상단. 선수가 바뀌면 나왔다가 다시 들어간다 (v0.8.107)
func _card_show(cd: Dictionary, p: Player) -> void:
	var root := cd["root"] as Control
	if root == null or p == null:
		return
	var g := _card_geo(p)
	var s: float = g["s"]
	var w: float = g["w"]
	var fx: float = g["fx"]
	var cy: float = g["cy"]
	var start_x: float = fx - w - 80.0
	var changing: bool = bool(cd["shown"]) and root.visible and int(cd["pid"]) != p.id
	if bool(cd["shown"]) and int(cd["pid"]) == p.id and root.visible:
		_card_content(cd, p)   # 같은 선수가 이미 표시 중 — 재 슬라이드 없이 내용만 갱신 (v0.8.107)
		return
	cd["shown"] = true
	cd["band_team"] = int(p.team)
	cd["pid"] = p.id
	var old := cd["twn"] as Tween
	if old != null and old.is_valid():
		old.kill()
	root.scale = Vector2(s, s)
	if changing:
		var t0 := create_tween()
		t0.tween_property(root, "position:x", start_x, 0.10).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
		t0.tween_callback(_card_rein.bind(cd, p, start_x, cy, fx))
		cd["twn"] = t0
		return
	_card_content(cd, p)
	_card_no_mouse(cd)
	root.visible = true
	root.position = Vector2(start_x, cy)
	var tw := create_tween()
	tw.tween_property(root, "position:x", fx, 0.20).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	cd["twn"] = tw

## 나왔다가 다시 들어가는 후반 — 선수 교체 모션 (v0.8.107)
func _card_rein(cd: Dictionary, p: Player, start_x: float, cy: float, fx: float) -> void:
	var root := cd["root"] as Control
	if root == null or not bool(cd["shown"]) or int(cd["pid"]) != p.id:
		return
	_card_content(cd, p)
	_card_no_mouse(cd)
	root.visible = true
	root.position = Vector2(start_x, cy)
	var t1 := create_tween()
	t1.tween_property(root, "position:x", fx, 0.16).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	cd["twn"] = t1

## 슬라이드 아웃 — 선택 해제·호버 이탈 시 (v0.8.107)
func _card_out(cd: Dictionary) -> void:
	var root := cd.get("root") as Control
	if root == null or not bool(cd["shown"]):
		return
	cd["shown"] = false
	cd["pid"] = -1
	var old := cd.get("twn") as Tween
	if old != null and old.is_valid():
		old.kill()
	var s: float = root.scale.y
	var tw := create_tween()
	tw.tween_property(root, "position:x", root.position.x - (240.0 * s + 100.0), 0.18).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	tw.tween_callback(func() -> void: root.visible = false)
	cd["twn"] = tw

## 호버 카드 — 클릭 불필요, 선수가 있는 칸에 마우스만 올리면 즉시 표시(양 팀 모두, v0.8.107)
## 핀(클릭 고정) 카드와 같은 팀 밴드가 겹칠 때는 핀이 우선 — 내 핀 + 상대 호버 동시 비교 (v0.8.107)
func _update_hover_card() -> void:
	# 카드 표시는 Area2D mouse_entered/exited가 담당 (말 클릭과 완전히 같은 엔진 채널, v0.8.107)
	# 여기서는 화면 좌상단 상태 표시만 갱신한다.
	if click_debug != null:
		if _hover_pid != -1:
			click_debug.text = "호버: %d — 카드 표시 중" % _hover_pid
		else:
			var why: String = ""
			if hand_open:
				why = "손패 열림"
			elif swapping:
				why = "모션 중"
			elif resolving:
				why = "판정 중"
			elif setup_screen.visible:
				why = "셋업 중"
			click_debug.text = ("호버: - (" + why + ")") if why != "" else "호버: - (선수 위에 마우스를 올리면 카드 표시)"
	_rearm_gk_badge()   # v0.8.153: 프리뷰 중 GK 눈 배지가 지워졌으면 복구

## Area2D 호버 진입 — 좌표 계산 없이 엔진이 지목한 말로 카드 표시 (v0.8.107)
func _piece_hover_enter(p: Player) -> void:
	# hand_open 가드 제거 — 손패가 열려 있어도 호버는 막지 않는다 (v0.8.107)
	if setup_screen.visible or swapping or resolving:
		return
	if p.id == _opp_pin_id:
		return   # 이미 상대 핀 카드로 고정 표시 중 (v0.8.107)
	# 상대 핀 유지 중 — 같은 밴드(상대 팀) 호버만 억제해 핀 카드 뒤로 겹침 방지,
	# 내 팀 선수는 내 핀 카드가 없을 때 호버 허용 (v0.8.107)
	if _opp_pin_id != -1 and _opp_pin_cd.size() > 0 and bool(_opp_pin_cd.get("shown", false)) and int(p.team) == int(_opp_pin_cd.get("band_team", -2)):
		return
	if p.id == _hover_lock_id:
		return   # 클릭 고정 직후 재호버 차단 (v0.8.107)
	# 상대 핀은 호버로 해제하지 않는다 — 재클릭으로만 해제 (v0.8.107 요청)
	# 핀 카드로 표시 중인 선수의 재진입 무시 — 첫 클릭 직후 hover 중첩 방지 (v0.8.107)
	if bool(_pin_card.get("shown", false)) and int(_pin_card.get("pid", -1)) == p.id:
		return
	if _opp_pin_cd.size() > 0 and bool(_opp_pin_cd.get("shown", false)) and int(_opp_pin_cd.get("pid", -1)) == p.id:
		return
	if bool(_pin_card.get("shown", false)):
		if int(p.team) == int(_pin_card.get("band_team", -2)):
			return
	_hover_pid = p.id
	print("[DBG] hover FOUND id=", p.id, " ", p.label(), " pos=", p.pos, " team=", int(p.team))
	_card_show(_hover_cd, p)

## Area2D 호버 이탈 — 호버 카드 슬라이드 아웃 (v0.8.107)
func _piece_hover_exit(p: Player) -> void:
	if p.id == _hover_lock_id:
		_hover_lock_id = -1   # 말을 떠났으면 잠금 해제 — 이후 호버 정상 동작 (v0.8.107)
	if _hover_pid == p.id:
		_hover_pid = -1
		print("[DBG] hover OUT")
		if p.id != _opp_pin_id:
			_card_out(_hover_cd)   # 상대 핀은 유지 — 클릭 고정 카드


## 발차기 모션 — 스쿼시 & 런지, 패스·슛 공 출발 직전 (v0.8.31)
func _kick_motion(p: Player, action: String = "pass") -> void:
	var node: Node2D = piece_nodes.get(p.id)
	if node == null:
		return
	_spawn_hit_fx(ball_marker.position if ball_marker != null and ball_marker.visible else node.position)
	if node.has_meta("anim"):
		var an: AnimatedSprite2D = node.get_meta("anim")
		an.play(action + "_" + str(an.get_meta("dir", "down")))
		return
	if not node.has_meta("spr"):
		return
	var s = node.get_meta("spr")
	var tw := create_tween()
	tw.tween_property(s, "scale", Vector2(1.2, 0.82), 0.08).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.tween_property(s, "scale", Vector2(1.0, 1.0), 0.14).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)


## ── 손패 UI — C키로 하단에서 카드 상승, 호버 시 확대 (하스스톤 스타일, v0.8.32) ──
const CARD_DESCS := {
	0: "아무 선수 1명이\n1칸 추가 이동한다",
	1: "이번 턴 슛 유효사거리 +2칸\n거리 보정 −2",
	2: "이번 턴 패스를\n2회까지 할 수 있다",
	3: "2턴간 자기 팀 전원\n수비력 +2",
	4: "이번 턴 모든 선수 이동\n(경기당 1회)",
}
const CARD_ART := { 0: "cardart_stamina", 1: "cardart_longshot", 2: "cardart_tikitaka", 3: "cardart_wall", 4: "cardart_total" }
const CARD_COLORS := {   # v0.8.144: 카드별 발동 연출 색
	0: Color(0.45, 0.95, 0.50),   # 체력 — 초록
	1: Color(1.00, 0.62, 0.25),   # 중거리 슛 — 주황
	2: Color(0.35, 0.85, 1.00),   # 티키 타카 — 하늘
	3: Color(0.45, 0.62, 1.00),   # 철벽 수비 — 파랑
	4: Color(1.00, 0.85, 0.35),   # 토탈 풋볼 — 금색
}

## ── v0.8.167: 능력 카드 덱(뒷면 더미) — 미니맵 패널 아래에 두고, 턴 시작 드로우를 뽑기 모션으로 보여준다 ──
func _build_deck_widget() -> void:
	var col_x: float = ORIGIN.x + Board.WIDTH * CELL + 20.0
	_deck_root = Control.new()
	_no_mouse(_deck_root)
	_deck_root.position = Vector2(col_x + 6, 826)
	_deck_root.size = Vector2(288, 140)
	add_child(_deck_root)
	var back2 := CardBack.new()
	back2.tone = 0.6
	back2.position = Vector2(11, 9)
	back2.size = Vector2(84, 118)
	back2.rotation = 0.07
	_deck_root.add_child(back2)
	var back1 := CardBack.new()
	back1.tone = 0.8
	back1.position = Vector2(5, 4)
	back1.size = Vector2(84, 118)
	back1.rotation = -0.045
	_deck_root.add_child(back1)
	_deck_card = CardBack.new()
	_deck_card.position = Vector2(0, 0)
	_deck_card.size = Vector2(84, 118)
	_deck_root.add_child(_deck_card)
	_deck_backs = [back2, back1, _deck_card]
	_refresh_deck_team()
	var cap := Label.new()
	_no_mouse(cap)
	cap.text = "능력 카드 덱"
	cap.position = Vector2(104, 6)
	cap.size = Vector2(180, 22)
	cap.add_theme_font_size_override("font_size", 15)
	cap.add_theme_color_override("font_color", Color(1.0, 0.84, 0.35))
	_deck_root.add_child(cap)
	_deck_count_lbl = Label.new()
	_no_mouse(_deck_count_lbl)
	_deck_count_lbl.position = Vector2(104, 32)
	_deck_count_lbl.size = Vector2(180, 20)
	_deck_count_lbl.add_theme_font_size_override("font_size", 13)
	_deck_count_lbl.add_theme_color_override("font_color", Color(0.93, 0.94, 0.98))
	_deck_root.add_child(_deck_count_lbl)
	_refresh_deck_count()

func _refresh_deck_count() -> void:
	if _deck_count_lbl == null or tm == null or tm.deck == null:
		return
	_deck_count_lbl.text = "남은 %d장" % tm.deck.draw_pile.size()

## v0.8.168: 덱 뒷면을 지금 차례인 팀의 홈/원정 컬러로 (A=홈 빨강 · B=원정 파랑)
func _refresh_deck_team() -> void:
	if _deck_root == null or tm == null:
		return
	for b: Variant in _deck_backs:
		if b != null and is_instance_valid(b):
			(b as CardBack).team = tm.current_team
			(b as CardBack).queue_redraw()

## v0.8.167: 턴 시작 드로우 감지 — 이번에 뽑힌 카드 타입(없으면 -1)
func _detect_card_draw(team: int) -> int:
	if tm == null or tm.deck == null:
		return -1
	if _deck_seen != tm.deck:
		_deck_seen = tm.deck   # 새 덱(경기 시작·재시작) — 기준값만 맞춘다
		_hand_seen = { Board.Team.A: tm.deck.hands[Board.Team.A].size(), Board.Team.B: tm.deck.hands[Board.Team.B].size() }
		return -1
	var h: Array = tm.deck.hands[team]
	var prev: int = int(_hand_seen.get(team, 0))
	_hand_seen[team] = h.size()
	if h.size() > prev:
		return int(h[h.size() - 1])
	return -1

## v0.8.167: 카드 뽑기 모션 — 덱(미니맵 아래)에서 카드 뒷면이 떠올라 손패로 날아가고,
##  손패 앞에서 뒤집혀 앞면을 잠깐 보여준 뒤 손패 속으로 내려가 사라진다.
func _animate_card_draw(ctype: int) -> void:
	if ui_layer == null or _deck_card == null or _deck_root == null:
		return
	var vs: Vector2 = get_viewport_rect().size
	var half: Vector2 = Vector2(115, 161)
	var deck_pt: Vector2 = get_global_transform() * (_deck_root.position + _deck_card.position + _deck_card.size * 0.5)
	var target: Vector2 = Vector2(vs.x * 0.5, vs.y - 190.0)
	var fly := Control.new()
	fly.name = "CardDrawFly"   # 테스트·디버그 식별용
	fly.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fly.size = half * 2.0
	fly.pivot_offset = half
	var back := CardBack.new()
	back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	back.size = half * 2.0
	back.team = tm.current_team   # v0.8.168: 홈/원정 팀 컬러 뒷면
	fly.add_child(back)
	var face := _make_hand_card(ctype, 0, 1)
	face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	face.position = Vector2.ZERO
	face.visible = false
	fly.add_child(face)
	ui_layer.add_child(fly)
	var s0: float = 84.0 / 230.0
	fly.scale = Vector2(s0, s0)
	fly.position = deck_pt - half * s0
	var tw := fly.create_tween()
	# ① 덱에서 살짝 튀어오르기
	tw.tween_property(fly, "scale", Vector2(s0 * 1.1, s0 * 1.1), 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(fly, "position", fly.position + Vector2(0, -12), 0.12).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	# ② 손패 앞으로 날아오며 원래 크기로
	tw.tween_property(fly, "position", target - half, 0.5).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	tw.parallel().tween_property(fly, "scale", Vector2.ONE, 0.5).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	# ③ 뒤집기 — 뒷면 → 앞면
	tw.tween_property(fly, "scale:x", 0.0, 0.10).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	tw.tween_callback(func() -> void:
		back.visible = false
		face.visible = true)
	tw.tween_property(fly, "scale:x", 1.0, 0.10).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	# ④ 앞면을 잠깐 보여준 뒤 손패에 넣고, 카드가 손패 자리로 내려가며 사라진다 (v0.8.168)
	tw.tween_interval(0.55)
	tw.tween_callback(func() -> void: _land_drawn_card(fly))

## v0.8.168: 뽑기 모션 도착 — 이제 손패에 새 카드를 넣고(모션 동안은 숨겨 둔 카드), 날아온 카드가 그 자리로 내려가 사라진다
func _land_drawn_card(fly: Control) -> void:
	_draw_pending = 0
	if card_hand_root != null:
		_populate_hand()
		_refresh_deck_count()
	var target := Vector2(fly.position.x + 115.0, fly.position.y + 161.0)
	var new_card: Control = null
	if card_hand_box != null and card_hand_box.get_child_count() > 0:
		new_card = card_hand_box.get_child(card_hand_box.get_child_count() - 1) as Control
	if new_card != null:
		var r: Rect2 = new_card.get_global_rect()
		target = Vector2(r.position.x + r.size.x * 0.5, r.position.y + 30.0)
		new_card.modulate.a = 0.0   # 날아온 카드가 도착한 뒤에 보인다
		var pt := new_card.create_tween()
		pt.tween_interval(0.20)
		pt.tween_property(new_card, "modulate:a", 1.0, 0.12)
	var lt := fly.create_tween()
	lt.tween_property(fly, "position", target - Vector2(115, 161), 0.22).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	lt.parallel().tween_property(fly, "modulate:a", 0.0, 0.22)
	lt.tween_callback(func() -> void: fly.queue_free())

func _build_card_hand() -> void:
	card_hand_root = Control.new()
	card_hand_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card_hand_root.visible = false
	ui_layer.add_child(card_hand_root)
	card_hand_box = HBoxContainer.new()
	card_hand_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card_hand_box.add_theme_constant_override("separation", -46)  # 카드 살짝 겹침 (v0.8.46)
	_hand_zone = ColorRect.new()
	_hand_zone.color = Color(1, 1, 1, 0)   # 보이지 않는 손패 펼침 감지 영역 (v0.8.46)
	_hand_zone.mouse_filter = Control.MOUSE_FILTER_STOP
	_hand_zone.mouse_entered.connect(_raise_hand)
	_hand_zone.mouse_exited.connect(_settle_hand_deferred)
	card_hand_root.add_child(_hand_zone)
	card_hand_root.add_child(card_hand_box)
	get_viewport().size_changed.connect(_on_viewport_resized)   # 창 크기 변경 시 카드 위치 추적 (v0.8.42)

func _toggle_card_hand(force: Variant = null) -> void:
	if force != null:
		hand_open = force
	else:
		hand_open = not hand_open
	if not hand_open:
		card_hand_root.visible = false
		_hand_raised = false
		_hover_card = null
		return
	var hand: Array = tm.deck.hands[tm.current_team]
	if hand.is_empty():
		_show_result("카드", { "message": "손패가 없습니다 — 턴이 시작될 때 자동으로 1장씩 뽑습니다" })
		hand_open = false
		return
	for c: Node in card_hand_box.get_children():
		c.queue_free()
	var n: int = hand.size()
	for i: int in n:
		card_hand_box.add_child(_make_hand_card(hand[i], i, n))
	card_hand_root.visible = true
	_hand_raised = false
	_layout_card_hand(true, n)
	_refresh_hand_marks()

func _make_hand_card(t: int, idx: int = 0, total: int = 1) -> Panel:
	var card := Panel.new()
	card.custom_minimum_size = Vector2(230, 322)
	card.size = Vector2(230, 322)
	card.pivot_offset = Vector2(115, 322)  # 하단 중심 피벗 — 호버 확대 시 위로만 커져 아래 잘림 없음 (v0.8.65)
	var rot: float = 0.0 if total == 1 else (-1.0 + 2.0 * float(idx) / float(total - 1)) * minf(0.20, 0.075 * float(total - 1))
	card.rotation = rot
	# v0.8.142: 겹침 순서는 기본 그대로 — 뒤에 추가된(오른쪽) 카드가 위에 온다
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.09, 0.08, 0.12, 0.98)
	sb.border_color = Color(1, 0.84, 0.35)
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(10)
	card.add_theme_stylebox_override("panel", sb)
	card.mouse_filter = Control.MOUSE_FILTER_STOP
	# 프레임 구조를 선수 카드와 통일: 검은 외곽 → 골드 인레이 → 크림 바탕 (v0.8.34)
	_sub_panel(card, Vector2(3, 3), Vector2(224, 316), 8, Color(1, 0.84, 0.35))
	_sub_panel(card, Vector2(7, 7), Vector2(216, 308), 6, Color(0.11, 0.16, 0.30))  # 주문서풍 딥 블루 — 선수 카드(크림)와 구분 (v0.8.35)
	# 이름 배너 — 검은 바탕 + 골드 테두리 (선수 카드 동일)
	_sub_panel(card, Vector2(18, 18), Vector2(194, 34), 6, Color(0.12, 0.11, 0.14), Color(1, 0.84, 0.35))
	# 초상화(아이콘) 창 — 밝은 블루그레이 바탕 + clip_contents: 아이콘이 창 밖으로 못 나감 (v0.8.35)
	var win := _sub_panel(card, Vector2(24, 64), Vector2(182, 158), 6, Color(0.80, 0.85, 0.95))
	win.clip_contents = true
	var art := TextureRect.new()
	art.texture = _load_tex_fresh("assets/%s.png" % CARD_ART.get(t, "cardart_stamina"))
	if art.texture == null:
		art.texture = _load_tex("assets/%s.png" % CARD_ART.get(t, "cardart_stamina"))
	art.position = Vector2.ZERO
	art.size = Vector2(182, 158)   # 창 전체 — KEEP_ASPECT_COVERED: 비율 유지하며 빈 공간 없이 꽉 채움 (v0.8.39)
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	art.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	win.add_child(art)
	var nm := Label.new()
	nm.text = tm.deck.card_name(t)
	nm.position = Vector2(18, 18)
	nm.size = Vector2(194, 34)
	nm.add_theme_font_size_override("font_size", 20)
	nm.add_theme_color_override("font_color", Color(1, 0.96, 0.82))
	nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	nm.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	nm.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(nm)
	# 기능 설명 스트립 — 검은 바탕 + 골드 테두리 (선수 카드 하단 스트립 동일)
	_sub_panel(card, Vector2(18, 234), Vector2(194, 72), 6, Color(0.08, 0.11, 0.20), Color(1, 0.84, 0.35))
	var ds := Label.new()
	ds.text = CARD_DESCS.get(t, "")
	ds.position = Vector2(24, 238)
	ds.size = Vector2(182, 64)
	ds.add_theme_font_size_override("font_size", 14)
	ds.add_theme_color_override("font_color", Color(0.92, 0.93, 0.97))
	ds.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ds.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ds.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	ds.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(ds)
	# v0.8.145: '사용 가능/불가' 문구 배지 없음 — 사용 가능한 카드는 '테두리 위를 빛이 흐르는' 표시로 구분
	# (v0.8.144의 그림자 글로우는 카드 전체가 밝아 보여서 테두리만 도는 빛으로 교체)
	var glow := CardGlow.new()
	glow.position = Vector2(-5, -5)
	glow.size = Vector2(240, 332)
	glow.visible = false
	card.add_child(glow)
	card.set_meta("ctype", t)
	card.set_meta("art", art)
	card.set_meta("glow", glow)
	_apply_card_avail(card)

	# 호버 확대 — 하단 피벗이라 아래 끝이 그대로라 잘림 없음, 위치 이동 없어 커서 진동도 없음 (v0.8.65)
	# 호버 — 진입 시 다른 카드를 즉시 축소해 항상 1장만 확대 (느린 이동에서 2장 동시 확대 버그 수정, v0.8.67)
	# v0.8.141: 호버 확대는 펼친 상태에서만 — 펼치기 전에는 카드를 클릭해야 중앙으로 온다
	card.mouse_entered.connect(func() -> void:
		_raise_hand()           # v0.8.142: 호버로 펼침 (이전 방식)
		_hover_card_zoom(card))  # 그 카드만 확대
	card.mouse_exited.connect(func() -> void:
		_settle_hand_deferred()
		var tmr := get_tree().create_timer(0.06)
		tmr.timeout.connect(func() -> void:
			if not is_instance_valid(card) or _hover_card != card:
				return   # 이미 다른 카드가 호버 중 — 즉시 축소됐음
			var mp := get_viewport().get_mouse_position()
			if card.get_global_rect().has_point(mp):
				return   # 커서가 이 카드에 있음 — 확대 유지
			_hover_card = null
			var z2 := create_tween()
			z2.tween_property(card, "scale", Vector2.ONE, 0.06).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
			card.z_index = 0))
	card.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
			_play_card_from_hand(t, card))   # 카드 클릭 = 사용 (v0.8.144: 카드가 날아가 사라지는 연출용으로 카드 노드도 넘김)
	return card

func _play_card_from_hand(t: int, card: Control = null) -> void:
	var res: Dictionary = tm.use_card(t)
	if res.get("ok", false):
		var used: int = int(res.get("card", t))
		_hand_seen[tm.current_team] = tm.deck.hands[tm.current_team].size()   # v0.8.167: 사용으로 줄어든 장수 반영
		_refresh_deck_count()
		_card_use_show(card, used)   # v0.8.144: 카드가 날아가 사라지는 애니메이션 + 발동 연출
		_show_result(tm.deck.card_name(used), { "message": "%s 카드 발동!" % tm.deck.card_name(used) })
		_update_info()
	else:
		var why: String = str(res.get("reason", ""))
		var msg := "같은 종류는 경기당 1회입니다" if why == "already_used_this_match" else ("지금은 사용할 수 없는 상태입니다" if why != "not_in_hand" else "손패에 없습니다")
		_show_result("카드 사용 불가", { "message": msg })


## ── v0.8.144: 능력 카드 사용 연출 — 카드가 경기장으로 날아가 사라지고, 발동 배너·섬광·버스트가 터진다 ──
var cast_log: Array = []   # 테스트·디버그용 기록 [{card, flew, banner, bursts, flash}]

func _card_use_show(card: Control, t: int) -> void:
	_hover_card = null
	_hand_raised = false
	var col: Color = CARD_COLORS.get(t, Color(1.0, 0.85, 0.4))
	var flew: bool = false
	var used_card: Control = card
	if used_card == null or not is_instance_valid(used_card):
		used_card = null
		for c: Node in card_hand_box.get_children():
			if c is Control:
				used_card = c as Control
				break
	if used_card != null:
		_fly_card_away(used_card)
		flew = true
	_tuck_card_hand()   # 남은 손패는 아래로 내려 감춘다
	var n_burst: int = _card_cast_fx(t, col)
	cast_log.append({ "card": t, "flew": flew, "banner": true, "bursts": n_burst, "flash": true })

## 사용한 카드가 경기장 중앙으로 떠오르며 커지고 사라진다
func _fly_card_away(card: Control) -> void:
	var gp: Vector2 = card.global_position
	var grot: float = card.rotation
	var gscl: Vector2 = card.scale
	card_hand_box.remove_child(card)
	ui_layer.add_child(card)
	card.position = gp
	card.rotation = grot
	card.scale = gscl
	card.z_index = 30
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bc: Vector2 = to_global(Vector2(ORIGIN.x + Board.WIDTH * CELL * 0.5, ORIGIN.y + Board.HEIGHT * CELL * 0.5))
	var target: Vector2 = bc - card.size * 0.5
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(card, "position", target, 0.40).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(card, "scale", gscl * 1.12, 0.40).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.tween_property(card, "rotation", 0.0, 0.40).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.tween_property(card, "modulate:a", 0.0, 0.22).set_delay(0.20)
	tw.chain().tween_callback(card.queue_free)

## 발동 연출 — 화면 색 섬광 + 카드 이름 배너 + 경기장 버스트 (반환: 터뜨린 버스트 수)
func _card_cast_fx(t: int, col: Color) -> int:
	var vs := get_viewport_rect().size
	var flash := ColorRect.new()
	flash.color = Color(col.r, col.g, col.b, 0.0)
	flash.position = Vector2.ZERO
	flash.size = vs
	flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	flash.set_meta("card_fx_flash", true)
	ui_layer.add_child(flash)
	ui_layer.move_child(flash, 0)
	var ft := create_tween()
	ft.tween_property(flash, "color:a", 0.20, 0.10).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	ft.tween_property(flash, "color:a", 0.0, 0.42).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	ft.tween_callback(flash.queue_free)
	_show_card_banner(t, col)
	var n: int = 1
	_spawn_card_burst(Vector2(ORIGIN.x + Board.WIDTH * CELL * 0.5, ORIGIN.y + Board.HEIGHT * CELL * 0.5), col, 1.25)
	match t:
		0:   # 체력 — 추가 이동할 선수(선택된 말, 없으면 내 첫 선수) 발밑
			var p: Player = selected_player
			if p == null or p.team != tm.current_team:
				p = _own_players_in_order()[0] if not _own_players_in_order().is_empty() else null
			if p != null:
				_spawn_card_burst(_cell_to_px(p.pos) + Vector2(0, -18), col, 0.7)
				n += 1
		1:   # 중거리 슛 — 상대 골대 문전
			var gy: int = int(board.attack_goal_y.get(tm.current_team, 0))
			var gcell := Vector2i(Board.WIDTH / 2, clampi(gy, 0, Board.HEIGHT - 1))
			_spawn_card_burst(_cell_to_px(gcell), col, 0.9)
			n += 1
		2:   # 티키 타카 — 공 위치
			_spawn_card_burst(_cell_to_px(tm.ball.pos), col, 0.8)
			n += 1
		3:   # 철벽 수비 — 내 선수 전원
			for p2: Player in _own_players_in_order():
				_spawn_card_burst(_cell_to_px(p2.pos) + Vector2(0, -14), col, 0.55)
				n += 1
		4:   # 토탈 풋볼 — 내 선수 전원 크게
			for p3: Player in _own_players_in_order():
				_spawn_card_burst(_cell_to_px(p3.pos) + Vector2(0, -14), col, 0.7)
				n += 1
	return n

func _own_players_in_order() -> Array:
	var arr: Array = []
	if tm == null:
		return arr
	for p: Player in tm.players:
		if p.team == tm.current_team and not p.sent_off:
			arr.append(p)
	return arr

## 카드 발동 배너 — 화면 위쪽에서 내려와 잠시 머문 뒤 사라진다 (이름 + 효과 설명)
func _show_card_banner(t: int, col: Color) -> void:
	var vs := get_viewport_rect().size
	var b := Panel.new()
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.size = Vector2(540, 100)
	b.z_index = 40   # 날아가는 카드(30)보다 위 — 배너가 가려지지 않게
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.07, 0.07, 0.11, 0.95)
	sb.border_color = col
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(10)
	sb.shadow_color = Color(col.r, col.g, col.b, 0.45)
	sb.shadow_size = 12
	b.add_theme_stylebox_override("panel", sb)
	b.set_meta("card_fx_banner", true)
	ui_layer.add_child(b)
	var nm := Label.new()
	nm.text = "%s 카드 발동!" % tm.deck.card_name(t)
	nm.position = Vector2(0, 10)
	nm.size = Vector2(540, 40)
	nm.add_theme_font_size_override("font_size", 27)
	nm.add_theme_color_override("font_color", col.lightened(0.45))
	nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	nm.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	nm.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(nm)
	var ds := Label.new()
	ds.text = str(CARD_DESCS.get(t, "")).replace("\n", " ")   # 설명은 카드와 같은 문구
	ds.position = Vector2(0, 54)
	ds.size = Vector2(540, 34)
	ds.add_theme_font_size_override("font_size", 16)
	ds.add_theme_color_override("font_color", Color(0.93, 0.94, 0.98))
	ds.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ds.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	ds.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(ds)
	b.position = Vector2((vs.x - b.size.x) * 0.5, -120.0)
	var tw := create_tween()
	tw.tween_property(b, "position:y", 88.0, 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_interval(1.15)
	tw.tween_property(b, "modulate:a", 0.0, 0.30).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	tw.tween_callback(b.queue_free)

## 카드 버스트 고리 — 퍼지며 사라진다
func _spawn_card_burst(at: Vector2, col: Color, scl: float = 1.0) -> void:
	var b := CardBurst.new()
	b.col = col
	b.position = at
	b.z_index = 20
	b.scale = Vector2(0.4, 0.4) * scl
	b.set_meta("card_fx_burst", true)
	add_child(b)
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(b, "scale", Vector2(2.0, 2.0) * scl, 0.45).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(b, "modulate:a", 0.0, 0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.chain().tween_callback(b.queue_free)

## 레드카드 퇴장 — 말 숨김 + 공 소실 처리, 모든 태클 경로 공용 (v0.8.33)
func _apply_red_card(p: Player) -> void:
	if p == null or p.sent_off:
		return
	p.sent_off = true
	var nd: Node2D = piece_nodes.get(p.id)
	if nd != null:
		nd.visible = false
	if tm.ball.owner == p:
		tm.ball.owner = null
		ball_marker.visible = false
	_clear_hints()
	_clear_path_dots()
	_update_info()


## 손패 카드 하위 프레임 패널 — 선수 카드의 _card_panel과 동일 역할 (v0.8.34)
func _sub_panel(parent: Control, pos: Vector2, sz: Vector2, radius: int, col: Color, border: Variant = null) -> Panel:
	var pn := Panel.new()
	pn.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := StyleBoxFlat.new()
	sb.bg_color = col
	sb.set_corner_radius_all(radius)
	if border != null:
		sb.border_color = border
		sb.set_border_width_all(1)
	pn.add_theme_stylebox_override("panel", sb)
	pn.position = pos
	pn.size = sz
	parent.add_child(pn)
	return pn


## 손패 집어 넣기 — 화면 아래로 슬라이드아웃 후 숨김 (v0.8.37)
func _tuck_card_hand() -> void:
	if card_hand_root == null or not card_hand_root.visible:
		hand_open = false
		return
	hand_open = false
	var vs := get_viewport_rect().size
	var t := create_tween()
	t.tween_property(card_hand_box, "position:y", vs.y + 24.0, 0.22) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	t.tween_callback(func() -> void: card_hand_root.visible = false)


## ── 카드 UI 반응형 배치 — 창 크기가 바뀌어도 선수 카드·손패가 화면에 맞게 재배치 (v0.8.42) ──
func _place_player_card() -> void:
	if player_card == null or not player_card.visible:
		return
	var mid_l := to_global(Vector2(ORIGIN.x, ORIGIN.y + Board.HEIGHT * CELL / 2.0))
	var vsz := get_viewport_rect().size
	var s3: float = minf(minf(3.4, (vsz.y - 24.0) / 336.0), maxf(1.0, (mid_l.x - 22.0) / 240.0))  # 왼쪽 남는 폭에 맞춰 최대 크기 — 겹침 없음 (v0.8.55)
	player_card.scale = Vector2(s3, s3)
	var cw: float = player_card.size.x * s3
	var ch: float = player_card.size.y * s3
	player_card.position = Vector2(maxf(mid_l.x - cw - 22.0, 8.0), clampf(mid_l.y - ch / 2.0, 8.0, maxf(8.0, vsz.y - ch - 8.0)))  # 간격 12→22px (v0.8.54)

## 손패 가로 기준점 — v0.8.142: 왼쪽 기준 고정(카드가 오른쪽으로 쌓임), 펼쳐도 같은 자리 위
const HAND_MAX_CARDS := 3            # 손패 최대 장수 (§11 — 턴마다 3장)
const HAND_SEP_REST := -46.0         # 기본 겹침 간격

## v0.8.142: 왼쪽 기준 — 카드는 왼쪽부터 오른쪽으로 쌓인다.
## 기준 x 는 손패 3장 폭 기준으로 고정이라, 장수가 늘면 오른쪽으로 자란다.
func _hand_left_x(vs: Vector2) -> float:
	var full_w: float = 230.0 * float(HAND_MAX_CARDS) + HAND_SEP_REST * float(HAND_MAX_CARDS - 1)
	return vs.x - 16.0 - full_w

func _hand_anchor_bx(vs: Vector2, bw: float) -> float:
	var left_x: float = _hand_left_x(vs)
	if _hand_raised:
		left_x = minf(left_x, vs.x - 8.0 - bw)   # 펼쳐서 넓어지면 화면 안으로만 밀어 넣는다
	return clampf(left_x, 8.0, maxf(8.0, vs.x - bw - 8.0))

## 손패 상자 위치 — 기본 = 우하단에 이름 배너만 / 펼침 = 제자리 위로 (v0.8.142: 경기장 중앙으로 안 간다)
func _hand_target_pos(vs: Vector2, bw: float) -> Vector2:
	var x: float = _hand_anchor_bx(vs, bw)
	var y: float = maxf(8.0, vs.y - 338.0) if _hand_raised else vs.y - 74.0
	return Vector2(x, y)

## 간격·폭·기준 x 계산만 (상자 위치는 건드리지 않는다 — 슬라이드용)
func _hand_apply_metrics(count: int = -1) -> float:
	var vs := get_viewport_rect().size
	var n: int = count if count >= 0 else card_hand_box.get_child_count()
	var sep := int(_hand_sep)
	card_hand_box.add_theme_constant_override("separation", sep)
	var bw: float = 230.0 * n + float(sep) * maxi(0, n - 1)
	card_hand_box.size = Vector2(bw, 238)
	_hand_bw = bw
	_hand_bx = _hand_anchor_bx(vs, bw)
	return bw

func _layout_card_hand(animate_rise: bool = false, count: int = -1) -> void:
	if card_hand_root == null or not card_hand_root.visible:
		return
	var vs := get_viewport_rect().size
	card_hand_root.size = vs
	var bw: float = _hand_apply_metrics(count)
	if animate_rise:
		card_hand_box.position = Vector2(_hand_bx, vs.y + 20.0)   # 화면 아래에서 시작
		var rise := create_tween()
		rise.tween_property(card_hand_box, "position", _hand_target_pos(vs, bw), 0.35) \
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	else:
		card_hand_box.position = _hand_target_pos(vs, bw)   # 기본: 이름 배너만 노출 (v0.8.46)
	_update_hand_zone()

func _on_viewport_resized() -> void:
	_place_player_card()
	if hand_open and card_hand_root != null and card_hand_root.visible:
		# v0.8.141: _apply_fit 로 스케일이 갱신된 뒤에 배치해야 미니맵 x 기준이 맞는다
		_layout_card_hand.call_deferred(false)


## 모션 스프라이트 시트(32x32, 8열, 행=동작x3방향) -> SpriteFrames 변환 (v0.8.44)
const SHEET_ACTIONS := [
	["idle", 0, 5, true, 4.0],
	["run", 3, 8, true, 13.0],
	["pass", 6, 6, false, 8.0],
	["shoot", 9, 8, false, 7.0],
	["tackle", 12, 8, false, 9.0],
]
const SHEET_DIRS := ["down", "up", "side"]

func _build_player_frames(sheet: Texture2D) -> SpriteFrames:
	var sf := SpriteFrames.new()
	sf.remove_animation("default")
	for a: Array in SHEET_ACTIONS:
		for di: int in SHEET_DIRS.size():
			var aname: String = "%s_%s" % [a[0], SHEET_DIRS[di]]
			sf.add_animation(aname)
			sf.set_animation_speed(aname, a[4])
			sf.set_animation_loop(aname, a[3])
			for i: int in range(int(a[2])):
				var at := AtlasTexture.new()
				at.atlas = sheet
				at.region = Rect2(i * 32, (int(a[1]) + di) * 32, 32, 32)
				sf.add_frame(aname, at)
	return sf


## 이펙트 시트(수평 프레임 나열) → 1회 재생 SpriteFrames (v0.8.46)
func _build_fx_frames(tex: Texture2D, fw: int, fh: int) -> SpriteFrames:
	var sf := SpriteFrames.new()
	sf.remove_animation("default")
	sf.add_animation("fx")
	sf.set_animation_speed("fx", 14.0)
	sf.set_animation_loop("fx", false)
	for i: int in range(int(tex.get_width() / fw)):
		var at := AtlasTexture.new()
		at.atlas = tex
		at.region = Rect2(i * fw, 0, fw, fh)
		sf.add_frame("fx", at)
	return sf

func _spawn_fx(tex: Texture2D, fw: int, fh: int, at: Vector2, scl: float) -> void:
	var fx := AnimatedSprite2D.new()
	fx.sprite_frames = _build_fx_frames(tex, fw, fh)
	fx.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	fx.position = at
	fx.z_index = 20
	fx.scale = Vector2(scl, scl)
	fx.animation_finished.connect(fx.queue_free)
	add_child(fx)
	fx.play("fx")

## 타격 이펙트 — 발차기 순간 공 위치에 fx_hit 4프레임 플래시 (v0.8.46)
func _spawn_hit_fx(at: Vector2) -> void:
	var ft: Texture2D = _load_tex("assets/soccer_sprites/fx_hit.png")
	if ft != null:
		_spawn_fx(ft, 32, 32, at, 1.2)

## 뛰기 먼지 — 이동 시작·중간에 발밑에 fx_dust 포핏 (v0.8.46)
func _spawn_dust(at: Vector2) -> void:
	var ft: Texture2D = _load_tex("assets/soccer_sprites/fx_dust.png")
	if ft != null:
		_spawn_fx(ft, 32, 32, at + Vector2(0, 14), 0.9)

## ── 감정 이모트·세리머니 (v0.8.130) — 선수에게 개성을 주는 반응 연출 ──
## 머리 위에 말풍선 이모트 — kind: star(성공·득점) / anger(화남) / sweat(곤란) / heart / dots(풀이 죽음) / x(실패)
var emote_log: Array = []   # 테스트·디버그용 기록 [[player_id, kind], ...] (v0.8.130)

func _emote(p: Player, kind: String, hold: float = 0.8) -> void:
	if p == null:
		return
	emote_log.append([p.id, kind])
	var e := EmoteBubble.new()
	e.kind = kind
	e.col = EMOTE_COL.get(kind, Color(1.0, 0.86, 0.3))
	e.position = _cell_to_px(p.pos) + Vector2(0, -42)
	e.z_index = EMOTE_Z
	e.scale = Vector2(0.35, 0.35)
	add_child(e)
	var tw := create_tween()
	tw.tween_property(e, "scale", Vector2(1.12, 1.12), 0.13).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(e, "scale", Vector2(1.0, 1.0), 0.09)
	tw.tween_interval(hold)
	tw.tween_property(e, "modulate:a", 0.0, 0.22)
	tw.tween_callback(e.queue_free)

## 선수 말의 그림(spr) — 세리머니·스핀·풀이 죽음 모션을 그림에만 적용(위치 데이터는 안 건드림)
func _piece_vis(p: Player) -> Node2D:
	if p == null:
		return null
	var nd: Node2D = piece_nodes.get(p.id)
	if nd == null or not nd.visible or not nd.has_meta("spr"):
		return null
	return nd.get_meta("spr") as Node2D

## 골 세리머니 — 제자리 점프 + 스쿼시&스트레치 + 흙먼지 + 별 이모트
func _celebrate(p: Player, hops: int = 2) -> void:
	var vis: Node2D = _piece_vis(p)
	if vis == null:
		return
	var base_pos: Vector2 = vis.position
	var base_scale: Vector2 = vis.scale
	var tw := create_tween()
	for i: int in hops:
		tw.tween_property(vis, "position:y", base_pos.y - 10.0, 0.15).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_property(vis, "scale", base_scale * Vector2(0.92, 1.12), 0.15)
		tw.tween_property(vis, "position:y", base_pos.y, 0.12).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
		tw.parallel().tween_property(vis, "scale", base_scale * Vector2(1.1, 0.9), 0.12)
	tw.tween_property(vis, "scale", base_scale, 0.12).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.tween_callback(func() -> void:
		vis.scale = base_scale
		vis.position = base_pos)
	_emote(p, "star", 0.9)
	_spawn_dust(_cell_to_px(p.pos))

## 골 세리머니 예약 — 포메이션 리셋 직후 득점자가 제자리 점프 (v0.8.130)
func _goal_celebration(scorer: Player) -> void:
	if scorer == null:
		return
	get_tree().create_timer(0.45).timeout.connect(func() -> void:
		if scorer.is_on_field():
			_celebrate(scorer))

## 드리블 성공 스핀 — 그림을 좌우로 한 바퀴 뒤집으며 회전
func _spin(p: Player) -> void:
	var vis: Node2D = _piece_vis(p)
	if vis == null:
		return
	var bx: float = absf(vis.scale.x)
	var by: float = vis.scale.y
	var tw := create_tween()
	tw.tween_property(vis, "scale:x", -bx, 0.12).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.parallel().tween_property(vis, "scale:y", by * 1.08, 0.12)
	tw.tween_property(vis, "scale:x", bx, 0.12).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.parallel().tween_property(vis, "scale:y", by, 0.12)
	tw.tween_callback(func() -> void: vis.scale = Vector2(bx, by))

## 풀이 죽음 — 어깨 축 처짐: 잠깐 납작해졌다 돌아온다
func _droop(p: Player) -> void:
	var vis: Node2D = _piece_vis(p)
	if vis == null:
		return
	var base_pos: Vector2 = vis.position
	var base: Vector2 = vis.scale
	var tw := create_tween()
	tw.tween_property(vis, "scale", base * Vector2(1.08, 0.86), 0.12).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(vis, "position:y", base_pos.y + 4.0, 0.12)
	tw.tween_interval(0.30)
	tw.tween_property(vis, "scale", base, 0.16).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(vis, "position:y", base_pos.y, 0.16)
	tw.tween_callback(func() -> void:
		vis.scale = base
		vis.position = base_pos)


## 손패 펼침/집어넣기 — 하단 감지 영역·카드에 마우스 올리면 경기장 세로 중앙까지 상승 (v0.8.46)
func _update_hand_zone() -> void:
	if _hand_zone == null or card_hand_root == null or not card_hand_root.visible:
		return
	var vs := get_viewport_rect().size
	_hand_zone.position = Vector2(_hand_bx - 40.0, vs.y - 110.0)
	_hand_zone.size = Vector2(maxf(_hand_bw, 230.0) + 80.0, 110.0)   # v0.8.140: 카드 폭에 맞춘 감지 영역

func _raise_hand() -> void:
	if card_hand_root == null or not card_hand_root.visible or _hand_raised:
		return
	_hand_raised = true
	var vs := get_viewport_rect().size
	# 펼칠 때 부채꼴 간격 — 화면 폭에 맞는 최대 간격까지 벌려 겹침 해소 (v0.8.49)
	var n2: int = card_hand_box.get_child_count()
	if n2 > 1:
		_hand_sep = clampf(((vs.x - 24.0) - 230.0 * n2) / float(n2 - 1), -20.0, 18.0)
	# v0.8.142: 제자리(우하단) 위로 슬라이드 — 경기장 중앙으로 가던 것 취소 (즉시 점프 없이)
	var bw2: float = _hand_apply_metrics()
	_update_hand_zone()
	var tw := create_tween()
	tw.tween_property(card_hand_box, "position", _hand_target_pos(vs, bw2), 0.28) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_callback(_zoom_hovered_card)   # v0.8.141: 펼친 자리에서 커서 아래 카드 바로 확대

## v0.8.141: 펼친 상태에서 카드 하나를 확대 (다른 카드는 즉시 축소 — 항상 1장)
## v0.8.143: 능력 카드 사용 가능 여부 — 지금 이 카드를 쓸 수 있는지와 이유 (use_card·deck.play 판정과 같은 순서)
func _card_avail(t: int) -> Dictionary:
	if game_over:
		return { "ok": false, "text": "사용 불가 — 경기 종료" }
	if half_cine:
		return { "ok": false, "text": "사용 불가 — 하프타임 연출 중" }
	if tm == null:
		return { "ok": false, "text": "사용 불가" }
	if tm.deck.used_types[tm.current_team].has(t):
		return { "ok": false, "text": "사용 불가 — 같은 종류는 경기당 1회" }
	if tm.card_used:
		return { "ok": false, "text": "사용 불가 — 이번 턴에 이미 카드를 썼습니다" }
	if tm.state != tm.State.MOVE_PHASE and tm.state != tm.State.ACTION_PHASE:
		return { "ok": false, "text": "사용 불가 — 지금은 카드를 쓸 수 없는 단계" }
	return { "ok": true, "text": "사용 가능 — 클릭해서 사용" }

## 카드 위 '사용 가능/사용 불가' 배지와 그림 밝기 갱신
func _apply_card_avail(card: Control) -> void:
	if card == null or not card.has_meta("ctype"):
		return
	var av: Dictionary = _card_avail(int(card.get_meta("ctype")))
	var ok: bool = bool(av["ok"])
	var glow := card.get_meta("glow") as Control
	if glow != null:
		glow.visible = ok
		glow.set_process(ok)   # 켜져 있을 때만 빛이 돈다
	var art := card.get_meta("art") as TextureRect
	if art != null:
		art.modulate = Color(1, 1, 1) if ok else Color(0.45, 0.45, 0.52)

## 손패 전체 배지 다시 계산 (턴·단계·카드 사용이 바뀔 때마다)
func _refresh_hand_marks() -> void:
	if card_hand_box == null:
		return
	for c: Node in card_hand_box.get_children():
		if c is Control:
			_apply_card_avail(c as Control)

func _hover_card_zoom(card: Control) -> void:
	if card == null or not _hand_raised:
		return
	_hover_card = card
	for c: Node in card_hand_box.get_children():
		if c == card or not (c is Control):
			continue
		var oc := c as Control
		if oc.scale != Vector2.ONE:
			var oz := create_tween()
			oz.tween_property(oc, "scale", Vector2.ONE, 0.06).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
			oc.z_index = 0
	card.z_index = 5
	# v0.8.142: 화면 가장자리 카드는 밖으로 잘리지 않게 화면 안쪽으로 커지게 한다 (오른쪽 카드는 오른쪽 끝 기준)
	var vs := get_viewport_rect().size
	var le: float = card_hand_box.position.x + card.position.x
	var re: float = le + card.size.x
	var grow: float = card.size.x * 0.5 * 0.6   # 1.6배 확대 시 한쪽으로 나가는 폭
	var px: float = card.size.x * 0.5
	if re + grow > vs.x - 8.0:
		px = card.size.x
	elif le - grow < 8.0:
		px = 0.0
	card.pivot_offset = Vector2(px, card.size.y)
	var z := create_tween()
	z.tween_property(card, "scale", Vector2(1.6, 1.6), 0.06).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)

## 펼친 뒤 커서가 이미 카드 위에 있으면 그 카드를 바로 확대
func _zoom_hovered_card() -> void:
	if not _hand_raised:
		return
	var mp := get_viewport().get_mouse_position()
	for c: Node in card_hand_box.get_children():
		if c is Control and (c as Control).get_global_rect().has_point(mp):
			_hover_card_zoom(c as Control)
			return

## v0.8.141: 펼친 손패를 원위치(우하단)로 되돌린다 — 다른 영역 클릭 시 호출
func _lower_hand() -> void:
	if card_hand_root == null or not card_hand_root.visible or not _hand_raised:
		return
	_hover_card = null
	for c: Node in card_hand_box.get_children():
		if c is Control:
			(c as Control).z_index = 0
			if (c as Control).scale != Vector2.ONE:
				(c as Control).scale = Vector2.ONE
			(c as Control).pivot_offset = Vector2((c as Control).size.x * 0.5, (c as Control).size.y)
	_hand_raised = false
	_hand_sep = -46.0
	var vs := get_viewport_rect().size
	var bw3: float = _hand_apply_metrics()
	_update_hand_zone()
	var tw := create_tween()
	tw.tween_property(card_hand_box, "position", _hand_target_pos(vs, bw3), 0.24) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)


## v0.8.142: 호버가 빠졌는지 0.18초 뒤 확인 — 카드·영역 밖이면 손패를 내린다 (v0.8.46 방식)
func _settle_hand_deferred() -> void:
	var tmr := get_tree().create_timer(0.18)
	tmr.timeout.connect(func() -> void:
		if not _hand_raised or card_hand_root == null or not card_hand_root.visible:
			return
		var mpos := get_viewport().get_mouse_position()
		if _hand_zone != null and _hand_zone.get_global_rect().has_point(mpos):
			return
		for c: Node in card_hand_box.get_children():
			if c is Control and (c as Control).get_global_rect().has_point(mpos):
				return
		_lower_hand())

## 손패 상시 표시 — 시작부터 현재 팀 손패가 이름만 내올려 보이고, 턴 종료 시 카드 숙이고 상대 카드 상승 (v0.8.47)
## v0.8.179: 셋업(포메이션 배치) 화면 동안 손패·덱 위젯을 숨긴다 — 보드를 그대로 보여주기 위해
func _set_setup_ui_hidden(h: bool) -> void:
	if card_hand_root != null:
		card_hand_root.visible = not h
	if _deck_root != null:
		_deck_root.visible = not h

func _show_hand_for_team() -> void:
	if card_hand_root == null:
		return
	_hand_raised = false
	_populate_hand()

func _populate_hand() -> void:
	_hand_sep = -46.0
	_hover_card = null
	for c: Node in card_hand_box.get_children():
		c.queue_free()
	var hand: Array = tm.deck.hands[tm.current_team]
	if _draw_pending > 0 and hand.size() > 0:
		# v0.8.168: 뽑기 모션 중 — 방금 뽑은 카드(마지막 1장)는 손패에 아직 보이지 않는다
		hand = hand.slice(0, maxi(0, hand.size() - _draw_pending))
	if hand.is_empty():
		card_hand_root.visible = false
		_hand_team = -1
		hand_open = false
		return
	var n: int = hand.size()
	for i: int in n:
		card_hand_box.add_child(_make_hand_card(hand[i], i, n))
	_hand_team = tm.current_team
	hand_open = true
	card_hand_root.visible = true
	_layout_card_hand(false, n)
	_refresh_hand_marks()

func _swap_hand_if_team_changed() -> void:
	if card_hand_root == null:
		return
	if _hand_team == tm.current_team and card_hand_root.visible:
		return
	if not card_hand_root.visible:
		_show_hand_for_team()
		return
	_hand_raised = false
	var vs := get_viewport_rect().size
	var tw := create_tween()
	tw.tween_property(card_hand_box, "position:y", vs.y + 24.0, 0.22).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	tw.tween_callback(func() -> void:
		_populate_hand()
		if card_hand_root.visible:
			var vs2 := get_viewport_rect().size
			card_hand_box.position.y = vs2.y + 24.0
			var up := create_tween()
			up.tween_property(card_hand_box, "position:y", vs2.y - 74.0, 0.26).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT))


## 카드 UI 위 클릭 판정 — 손패 카드·선수 카드 위에서는 보드 클릭(이동·태클) 무시 (v0.8.50)
func _over_card_ui() -> bool:
	var mp := get_viewport().get_mouse_position()
	# 선수 카드 가드 제거 — 카드는 클릭 투과(v0.8.107)라 이 가드만 남아 태클·드리블 클릭을 차단했다 (v0.8.107)
	if card_hand_root != null and card_hand_root.visible:
		for c: Node in card_hand_box.get_children():
			if c is Control:
				var cc := c as Control
				# v0.8.141: 호버 확대(scale 1.6)된 카드도 전체 영역으로 판정
				var r: Rect2 = cc.get_global_transform() * Rect2(Vector2.ZERO, cc.size)
				if r.has_point(mp):
					return true
	return false
