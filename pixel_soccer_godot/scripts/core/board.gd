class_name Board
extends RefCounted
## 15×9 그리드 보드 — 규칙집 v1.2 §2
## 좌표계: Vector2i(x=가로 0..8, y=세로 0..14)  (시안의 (열, 줄) = (1..9, 1..15) - 1)
## 골대 칸은 플레이 영역 밖: 위 골대 y=-1, 아래 골대 y=15, 둘 다 x 3..5

const WIDTH := 9
const HEIGHT := 15
const GOAL_WIDTH_MIN := 3   # 골대 칸의 x 범위 (3..5)
const GOAL_WIDTH_MAX := 5
const BOX_DEPTH := 1        # 슛 존(페널티 박스) 깊이 — 1x3 (가로 3칸 × 1줄): 위 0줄, 아래 14줄 (v0.8.19)

const DIRS_8: Array[Vector2i] = [
	Vector2i(0, -1), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(1, 0),
	Vector2i(-1, -1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(1, 1),
]

enum Team { A, B }

## 팀 A는 아래 골대를 지키고 위 골대를 공격, 팀 B는 반대 (후반에 진영 교체 시 attack_goal_y 스왑)
var attack_goal_y: Dictionary = { Team.A: -1, Team.B: HEIGHT }   # 각 팀이 공격하는 골대의 y
var defend_goal_y: Dictionary = { Team.A: HEIGHT, Team.B: -1 }   # 각 팀이 지키는 골대의 y

func swap_sides() -> void:
	## 후반 진영 교체 — 규칙집 §12
	attack_goal_y[Team.A] = HEIGHT
	attack_goal_y[Team.B] = -1
	defend_goal_y[Team.A] = -1
	defend_goal_y[Team.B] = HEIGHT

func in_play(cell: Vector2i) -> bool:
	## 보드 밖 이동 불가 (아웃 개념 없음, §12)
	return cell.x >= 0 and cell.x < WIDTH and cell.y >= 0 and cell.y < HEIGHT

func is_goal_cell(cell: Vector2i) -> bool:
	## 골대 3칸 — 위 y=-1 (x 3..5), 아래 y=15 (x 3..5)
	if cell.x < GOAL_WIDTH_MIN or cell.x > GOAL_WIDTH_MAX:
		return false
	return cell.y == -1 or cell.y == HEIGHT

func in_shoot_zone(cell: Vector2i, attacking_y: int) -> bool:
	## 상대 슛 존(페널티 박스) 안에서만 슛 가능 — 규칙집 §8
	if cell.x < GOAL_WIDTH_MIN or cell.x > GOAL_WIDTH_MAX:
		return false
	if attacking_y == -1:  # 위 골대를 공격하는 팀 → 위 박스(0..2줄)
		return cell.y >= 0 and cell.y < BOX_DEPTH
	else:                   # 아래 골대를 공격하는 팀 → 아래 박스(12..14줄)
		return cell.y >= HEIGHT - BOX_DEPTH and cell.y < HEIGHT

func in_gk_zone(cell: Vector2i, defending_team: int) -> bool:
	## GK 존(자기 페널티 박스) — 이 존 안의 GK 상대로는 드리블 불가 (§6)
	var def_goal_y: int = defend_goal_y[defending_team]
	return in_shoot_zone(cell, def_goal_y)

func goal_cells(attacking_y: int) -> Array[Vector2i]:
	## 공격 대상 골대 3칸
	var cells: Array[Vector2i] = []
	for x: int in range(GOAL_WIDTH_MIN, GOAL_WIDTH_MAX + 1):
		cells.append(Vector2i(x, attacking_y))
	return cells

func manhattan_like_distance(a: Vector2i, b: Vector2i) -> int:
	## 칸 거리 = max(|dx|, |dy|) (8방향 체스 거리 — 직선+대각 이동 기준)
	return max(absi(a.x - b.x), absi(a.y - b.y))

func straight_direction(from: Vector2i, to: Vector2i) -> Vector2i:
	## from → to가 가로/세로/대각선 직선상에 있으면 단위 방향 반환, 아니면 Vector2i(999,999)
	var dx: int = to.x - from.x
	var dy: int = to.y - from.y
	if dx == 0 and dy == 0:
		return Vector2i(999, 999)
	var sx: int = signi(dx)
	var sy: int = signi(dy)
	if dx == 0 or dy == 0 or absi(dx) == absi(dy):
		return Vector2i(sx, sy)
	return Vector2i(999, 999)

func line_path(from: Vector2i, to: Vector2i) -> Array[Vector2i]:
	## 직선(가로/세로/대각) 경로의 중간 칸들 (도착 칸 제외). 직선이 아니면 빈 배열.
	var path: Array[Vector2i] = []
	var dir: Vector2i = straight_direction(from, to)
	if dir == Vector2i(999, 999):
		return path
	var cur: Vector2i = from
	while true:
		cur += dir
		if cur == to:
			break
		if not in_play(cur) and not is_goal_cell(cur):
			return []  # 경로가 보드 밖으로 나가면 무효
		path.append(cur)
	return path

func pass_path(from: Vector2i, to: Vector2i) -> Dictionary:
	## 패스 경로: 직선(가로/세로/대각) 또는 "가로/세로 직선 후 대각선 1칸 꺾임" (v0.8.13)
	## 반환: { "valid": bool, "cells": 중간 칸들(도착 칸 제외) }
	## 중간 칸이 없어도(1칸 직선+1칸 대각) 유효 — 빈 배열을 무효로 취급하지 않게 개편
	var none: Array[Vector2i] = []
	if straight_direction(from, to) != Vector2i(999, 999):
		return { "valid": true, "cells": line_path(from, to) }
	var dx: int = to.x - from.x
	var dy: int = to.y - from.y
	var ax: int = absi(dx)
	var ay: int = absi(dy)
	if ax == ay or mini(ax, ay) != 1:
		return { "valid": false, "cells": none }  # 꺾임 후 대각선은 딱 1칸 (§7)
	var bend: Vector2i
	if ax > ay:
		bend = Vector2i(from.x + (ax - ay) * signi(dx), from.y)
	else:
		bend = Vector2i(from.x, from.y + (ay - ax) * signi(dy))
	var d1: Vector2i = straight_direction(from, bend)
	if d1 == Vector2i(999, 999) or (d1.x != 0 and d1.y != 0):
		return { "valid": false, "cells": none }  # 첫 구간은 가로/세로 직선만
	var d2: Vector2i = straight_direction(bend, to)
	if d2 == Vector2i(999, 999) or d2.x == 0 or d2.y == 0:
		return { "valid": false, "cells": none }  # 두 번째 구간은 대각선
	var cells: Array[Vector2i] = []
	var cur: Vector2i = from
	while cur != bend:
		cur += d1
		if cur != bend:
			cells.append(cur)
	cur = bend
	while cur != to:
		cur += d2
		if cur != to:
			cells.append(cur)
	for c: Vector2i in cells:
		if not in_play(c) and not is_goal_cell(c):
			return { "valid": false, "cells": none }
	return { "valid": true, "cells": cells }

func shot_paths(from: Vector2i, attacking_y: int, max_diag: int = 1) -> Array:
	## 슛 경로 후보 (v0.8.155): 골을 향한 직진만 — 대각선은 '마지막 꺾임'에만 최대 max_diag 칸.
	## (v0.8.155 규칙 변경) 예전처럼 여러 번 지그재그 대각선으로 옆으로 새지 못한다.
	##  바나나킥 카드가 생기면 max_diag + 1 로 넘겨 대각선 2칸까지 허용할 예정.
	## 반환: [{ "cells": 중간칸들, "goal": 골대칸, "distance": 칸수 }, ...]
	var toward: int = signi(attacking_y - from.y)
	if toward == 0:
		return []
	var results: Array = []
	var seen: Dictionary = {}
	for goal: Vector2i in goal_cells(attacking_y):
		for k: int in range(0, max_diag + 1):
			# 대각선 구간 k칸의 방향들 (k=0 이면 직진 하나)
			var dirs: Array = [0]
			if k > 0:
				dirs = [-1, 1]
			for dir: int in dirs:
				# 대각선 구간의 시작 칸(꺾이는 칸) — 여기서부터 k칸 대각선으로 goal 에 닿는다
				var s: Vector2i = Vector2i(goal.x - dir * k, goal.y - toward * k)
				if s.x != from.x:
					continue
				if s.y != from.y and signi(s.y - from.y) != toward:
					continue   # 직진 구간이 골 반대쪽을 향하면 잘못된 경로
				var cells: Array[Vector2i] = []
				var cur: Vector2i = from
				var ok := true
				while cur != s:
					cur += Vector2i(0, toward)
					if cur == s:
						break
					if not in_play(cur):
						ok = false
						break
					cells.append(cur)
				if not ok:
					continue
				if k > 0:
					if not in_play(s):
						continue
					if s != from:   # v0.8.164: 꺾임 칸이 슈터 자기 칸이면(골대 옆칸에서 바로 대각) 중간 칸이 아니다
						cells.append(s)
					var dcur: Vector2i = s
					for i2: int in range(0, k):
						dcur += Vector2i(dir, toward)
						if dcur == goal:
							break
						if not in_play(dcur):
							ok = false
							break
						cells.append(dcur)
					if not ok:
						continue
				var key: String = str(goal) + str(cells)   # 골대칸까지 키에 포함 (같은 경로 칸·다른 골대 구분)
				if seen.has(key):
					continue
				seen[key] = true
				results.append({ "cells": cells, "goal": goal, "distance": cells.size() + 1 })
	return results
