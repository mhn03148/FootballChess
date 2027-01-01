extends Node
## 판정 함수 6종 — 규칙집 v1.2 확정 규칙의 코드화
## 모든 판정은 Dice(d10)로 해결하며, 결과는 { "success": bool, ... } 사전으로 반환한다.
## UI/씬 레이어는 이 결과를 받아 연출만 담당한다.

## GK 수비 능력 고정값 (v0.8.158 / 규칙 v1.12 §8) — 거리 패널티는 슛터 ATK 에서 빼고, 이 값과 통합 판정
const GK_DEF := 4

## ──────────────────────────── 1. 패스 (§7) ────────────────────────────

## v0.8.176: 골키퍼 패스력 — 기본 사거리 5칸, 패스 주사위(d10)가 1~5 면 그 수만큼 추가된다 (6~10 이면 추가 없음)
const GK_PASS_BASE := 5
const GK_PASS_BONUS_MAX := 5

## 패스 사거리 — 일반 선수: |ATK − DEF| + 1 (v0.8.13: 절대값)
## v0.8.176: 골키퍼는 ATK·DEF 와 무관하게 패스력 5 고정 + 패스 주사위 보정(gk_bonus)만 더한다
func pass_range(passer: Player, gk_bonus: int = 0) -> int:
	if passer != null and passer.is_goalkeeper():
		return GK_PASS_BASE + clampi(gk_bonus, 0, GK_PASS_BONUS_MAX)
	return absi(passer.atk - passer.def_) + 1

## v0.8.176: 골키퍼 패스 주사위 눈 → 추가 사거리 — 1~5 만 그 수만큼, 6~10 은 0
func gk_pass_bonus(eye: int) -> int:
	if eye >= 1 and eye <= GK_PASS_BONUS_MAX:
		return eye
	return 0

## 패스 가능한 아군 목록: 같은 라인(가로/세로/대각) 직선상, 사거리 이내
func pass_targets(board: Board, ball: Ball, passer: Player, players: Array, gk_bonus: int = 0) -> Array:
	var targets: Array = []
	var rng: int = pass_range(passer, gk_bonus)
	for p: Player in players:
		if p.team != passer.team or p == passer or not p.is_on_field():
			continue
		var dist: int = board.manhattan_like_distance(passer.pos, p.pos)
		if dist < 1 or dist > rng:
			continue
		# 경로: 직선 또는 직선+대각 꺾임 1회 (v0.8.11) — 인접 1칸은 항상 가능
		if dist > 1 and not board.pass_path(passer.pos, p.pos)["valid"]:
			continue
		targets.append(p)
	return targets

## 패스 실행 — 경로상 수비수 차단 판정 포함
## 반환: { "success": bool, "receiver": Player, "interceptor": Player|null }
func try_pass(board: Board, ball: Ball, passer: Player, receiver: Player, players: Array) -> Dictionary:
	var pp: Dictionary = board.pass_path(passer.pos, receiver.pos)
	if not pp["valid"]:
		return { "success": false, "reason": "not_a_straight_line", "receiver": null, "interceptor": null }
	var path: Array[Vector2i] = pp["cells"]

	# 경로상 상대 수비수 수집 (도착 칸 제외)
	var defenders: Array = []
	for cell: Vector2i in path:
		for p: Player in players:
			if p.is_on_field() and p.team != passer.team and p.pos == cell:
				defenders.append(p)

	# 수비수가 여러 명이면 가장 높은 DEF 기준 판정 (§7 잠정)
	var strongest_def: int = 0
	for d: Player in defenders:
		strongest_def = maxi(strongest_def, d.def_)

	if strongest_def > 0:
		# 수비 판정 통합 체계 (v1.12): 패서 ATK vs 최강 수비수 DEF
		# v0.8.115: 동률(패서 ATK == 수비수 DEF)도 같은 규칙 — 그 값(눈)을 뽑아야 패스 성공 (10%)
		var pk: Dictionary = _attack_vs_def_roll(passer.atk, strongest_def)
		var ok: bool = pk["success"]
		var pmeta := { "eye": int(pk["eye"]), "lo": int(pk["lo"]), "hi": int(pk["hi"]), "basis": str(pk["basis"]) }
		if not ok:
			var blocker: Player = null
			for d: Player in defenders:
				if d.def_ == strongest_def:
					blocker = d
					break
			# 실패 시 공은 그 수비수의 소유 (§7)
			ball.with_owner(blocker)
			var fail_msg: String = "패스 차단 — %s (DEF %d) 눈 %d" % [blocker.label(), blocker.def_, int(pk["eye"])]
			if passer.atk == strongest_def:
				fail_msg += " · 동률 — 눈 %d 이어야 성공" % strongest_def
			return { "success": false, "receiver": null, "interceptor": blocker, "message": fail_msg }.merged(pmeta)
		# 성공 — 공은 수신자 소유. 수신자의 1칸 이동까지가 한 턴 (턴 머신이 처리)
		ball.with_owner(receiver)
		return { "success": true, "receiver": receiver, "interceptor": null,
			"message": "패스 성공 — %s에게 (차단 수비수 DEF %d 통과, 눈 %d)" % [receiver.label(), strongest_def, int(pk["eye"])] }.merged(pmeta)

	# 차단 수비수 없음 — 주사위 없이 성공, 공은 수신자 소유 (턴 머신이 수신자 1칸 이동 처리)
	ball.with_owner(receiver)
	return { "success": true, "receiver": receiver, "interceptor": null }

## ──────────────────────────── 2. 슛 (§8) ────────────────────────────

## 슛 실행 전체 흐름: 유효 사거리 체크 → 경로 선택(수비 DEF 총합 최소) → 경로상 전체 수비수 순차 돌파 (v1.11) → GK 저지
## shooter_shoots_from: 슛터 현재 위치. gk_in_goal: 슛 순간 GK가 페널티 박스(1x3) 안에 있는지 — 있으면 경로와 무관하게 반드시 GK 저지 주사위 (v0.8.20)
## 반환 예: { "goal": true } / { "goal": false, "reason": "intercepted", "ball_owner": Player }
func try_shot(board: Board, ball: Ball, shooter: Player, gk: Player, gk_in_goal: bool, players: Array, range_bonus: int = 0, max_diag: int = 1) -> Dictionary:
	var attacking_y: int = board.attack_goal_y[shooter.team]
	# 유효 사거리제 (v0.8.15 / 규칙 v1.6): 거리 주사위 폐지
	# 슛 가능 = 골대까지 거리(골대 안쪽 칸도 1칸으로 셈, 체스 거리) <= 유효 사거리
	var max_dist: int = shooter.atk + range_bonus

	# 2) 도달 가능한 경로 후보 중, 경로상 수비가 가장 약한 경로 자동 선택
	# (v1.11: 경로상 전체 수비수 DEF 총합 기준 — 순차 판정으로 누적 수비가 의미를 갖게 됨에 정합)
	var best_path: Dictionary = {}
	var best_score: int = 999
	for p_info: Dictionary in board.shot_paths(shooter.pos, attacking_y, max_diag):
		var dist: int = p_info["distance"]
		if dist > max_dist:
			continue
		var total_def: int = 0
		for cell: Vector2i in p_info["cells"]:
			for p: Player in players:
				if p.is_on_field() and p.team != shooter.team and p.pos == cell:
					# v0.8.169: GK 존 안의 GK는 경로 수비수가 아니다 — GK 저지 판정 한 번으로만 싸운다 (이중 판정 제거)
					if p.is_goalkeeper() and board.in_gk_zone(p.pos, p.team):
						break
					total_def += p.def_
					break  # 한 칸에 수비수 1명
		if total_def < best_score or (total_def == best_score and not best_path.is_empty() and int(p_info["distance"]) < int(best_path["distance"])):
			best_score = total_def   # v0.8.164: 동률이면 먼저 나온 경로가 아니라 더 가까운 경로
			best_path = p_info

	if best_path.is_empty():
		# 유효 사거리 밖 — 슛 불가 (공 이동·턴 소모 없음) (v0.8.15)
		return { "goal": false, "reason": "out_of_range" }

	# 3) 경로 수비 판정 (규칙집 v1.11): 경로상 전체 수비수와 순서대로 판정 — 성공 눈 = (수비 DEF+1) ~ 슛터 ATK (§3)
	# 슛터에서 골대 방향으로 만나는 순서대로 각 수비수마다 d10을 굴리고, 한 명이라도 실패하면 공은 그 수비수 소유로 즉시 종료.
	# 전원 통과 시 GK 저지 판정으로 진행 — 수비 누적 효과: 통과 확률은 각 판정 성공 확률의 곱.
	var defenders: Array = []
	for cell: Vector2i in best_path["cells"]:
		for p: Player in players:
			if p.is_on_field() and p.team != shooter.team and p.pos == cell:
				if p.is_goalkeeper() and board.in_gk_zone(p.pos, p.team):
					break  # v0.8.169: GK 존 안의 GK는 여기서 굴리지 않는다 — GK 저지 판정에서 한 번만
				defenders.append(p)
				break  # 한 칸에 수비수 1명

	var roll_log: Array[String] = []
	# v0.8.165: UI 순차 주사위 연출용 — 슈터(공격자)에서 가까운 수비수부터 차례대로 한 눈씩 기록.
	#  판정 자체는 규칙 그대로(통과해야 다음 수비수·GK 로 넘어간다) — 결과 필드 "roll_seq".
	var roll_seq: Array = []
	for d: Player in defenders:
		var blocked: Dictionary = _attack_vs_def_roll(shooter.atk, d.def_)
		roll_seq.append({ "kind": "def", "eye": int(blocked["eye"]), "eye2": 0, "rolls": 1,
			"lo": int(blocked["lo"]), "hi": int(blocked["hi"]), "basis": str(blocked["basis"]),
			"success": bool(blocked["success"]),
			"team": shooter.team if str(blocked["basis"]) == "atk" else d.team, "anchor": d })
		if not blocked["success"]:
			ball.with_owner(d)
			var msg := ""
			if roll_log.size() > 0:
				msg = " / ".join(roll_log) + " → "
			var rng_txt := "성공 범위 %d~%d" % [int(blocked["lo"]), int(blocked["hi"])]
			if int(blocked["lo"]) == int(blocked["hi"]):
				rng_txt = "동률 — 눈 %d 이어야 통과" % int(blocked["lo"])
			elif str(blocked["basis"]) == "def":
				rng_txt = "수비자 굴림 — 1~%d 이면 차단" % int(blocked["hi"])
			msg += "DEF%d에게 차단 (눈 %d / %s)" % [d.def_, int(blocked["eye"]), rng_txt]
			return { "goal": false, "reason": "intercepted", "ball_owner": d, "message": "경로 수비 %d명 판정 — %s" % [defenders.size(), msg],
				"eye": int(blocked["eye"]), "lo": int(blocked["lo"]), "hi": int(blocked["hi"]), "basis": str(blocked["basis"]),
				"roll_seq": roll_seq }
		roll_log.append("DEF%d 눈%d 통과" % [d.def_, int(blocked["eye"])])

	# 4) GK 저지 판정 — 슛 순간 GK가 골대 칸 안에 있을 때만 성립 (§8)
	# v0.8.163: GK 능력치 4 · 거리 보정 선형(보정 = 거리 − 1) · 유효 ATK 3 이하면 두 번 연속 성공 필요.
	#  GK 는 굴리지 않고 슈터만 굴린다(_gk_shot_roll). eff_atk = shooter.atk − (거리 − 1).
	#   · eff_atk >= 4: d10 한 번 — 성공 눈 4 ~ eff_atk (양끝 포함; 동률이면 4 하나)
	#   · eff_atk 1~3: d10 두 번 — 두 번 모두 1 ~ eff_atk 여야 골 (확률 (eff/10)²)
	#   · eff_atk <= 0: 골 불가(0%) — 합법 사거리(d ≤ ATK)에서는 나오지 않는다
	var gk_note := ""
	var gk_eye: int = 0
	var gk_eye2: int = 0
	var gk_rolls: int = 0
	var goal_high: int = 0
	var gk_lo: int = 1
	var gk_hi: int = 1
	var gk_basis: String = "atk"
	if gk_in_goal and gk != null and gk.is_on_field():
		var dist_to_goal: int = best_path["distance"]
		var rem: int = _gk_range_removal(dist_to_goal, range_bonus)   # v0.8.169: 중거리 슛 보너스는 거리 보정에서 깎는다
		var eff_atk: int = shooter.atk - rem
		var gk_roll: Dictionary = _gk_shot_roll(eff_atk)
		gk_eye = int(gk_roll["eye"])
		gk_eye2 = int(gk_roll.get("eye2", 0))
		gk_rolls = int(gk_roll.get("rolls", 1))
		gk_lo = int(gk_roll["lo"])
		gk_hi = int(gk_roll["hi"])
		gk_basis = str(gk_roll["basis"])
		goal_high = eff_atk
		# v0.8.165: GK 저지도 순차 주사위 목록의 마지막 단계로 — 두 번 굴림이면 첫 눈이 성공해야 둘째 주사위를 굴린다
		var gk_first_ok: bool = true
		if gk_rolls >= 2:
			gk_first_ok = gk_eye >= gk_lo and gk_eye <= gk_hi
		roll_seq.append({ "kind": "gk", "eye": gk_eye, "eye2": gk_eye2, "rolls": gk_rolls,
			"lo": gk_lo, "hi": gk_hi, "basis": gk_basis, "success": bool(gk_roll["success"]),
			"first_ok": gk_first_ok, "team": shooter.team, "anchor": shooter })
		var gk_double: bool = gk_rolls >= 2
		var gk_impossible: bool = eff_atk < 1
		var gk_rng_txt: String = str(gk_lo) if gk_lo == gk_hi else ("%d~%d" % [gk_lo, gk_hi])   # "성공 눈 %s" 뒤에 붙는다
		if gk_double:
			gk_rng_txt = "%d~%d 두 번 연속" % [gk_lo, gk_hi]
		if gk_impossible:
			gk_rng_txt = "성공 눈 없음(골 불가)"
		var eye_txt: String = ("눈 %d, %d" % [gk_eye, gk_eye2]) if gk_double else ("눈 %d" % gk_eye)
		if bool(gk_roll["success"]):
			gk_note = "GK 저지 통과 — %s (슛 ATK %d vs GK %d, 성공 눈 %s)" % [eye_txt, eff_atk, GK_DEF, gk_rng_txt]
		else:
			ball.with_owner(gk)  # 세이브 — 공은 GK 소유 (v1.4)
			var detail := ""
			if gk_impossible:
				detail = "슛 ATK %d vs GK %d — %s" % [eff_atk, GK_DEF, gk_rng_txt]
			else:
				detail = "%s (슛 ATK %d vs GK %d, 성공 눈 %s)" % [eye_txt, eff_atk, GK_DEF, gk_rng_txt]
			if rem > 0:
				detail += " · 거리 보정 %d칸(제거 눈 %d개)" % [dist_to_goal, rem]
			var gk_msg := "GK 세이브 — %s (골킥)" % detail
			if defenders.size() > 0:
				gk_msg = "경로 수비 %d명 통과 (%s) → %s" % [defenders.size(), " / ".join(roll_log), gk_msg]
			return { "goal": false, "reason": "gk_save", "goal_kick": true, "ball_owner": gk, "message": gk_msg,
				"gk_eye": gk_eye, "gk_eye2": gk_eye2, "gk_rolls": gk_rolls, "gk_double": gk_double,
				"goal_low": gk_lo, "goal_high": gk_hi, "range_removed": rem, "gk_impossible": gk_impossible,
				"eye": gk_eye, "eye2": gk_eye2, "rolls": gk_rolls, "lo": gk_lo, "hi": gk_hi, "basis": gk_basis,
				"roll_seq": roll_seq }

	# 골! — 판정 로그 첨부 (v1.12: 경로 수비 + GK 눈)
	var gmsg := ""
	if defenders.size() > 0:
		gmsg += "경로 수비 %d명 모두 통과 (%s)" % [defenders.size(), " / ".join(roll_log)]
	if gk_note != "":
		if gmsg != "":
			gmsg += " → "
		gmsg += gk_note
	if gmsg != "":
		var gres := { "goal": true, "message": gmsg + " → 골!", "roll_seq": roll_seq }
		if gk_note != "":
			gres["gk_eye"] = gk_eye
			gres["gk_eye2"] = gk_eye2
			gres["gk_rolls"] = gk_rolls
			gres["goal_low"] = gk_lo
			gres["goal_high"] = goal_high
			gres["eye"] = gk_eye
			gres["eye2"] = gk_eye2
			gres["rolls"] = gk_rolls
			gres["lo"] = gk_lo
			gres["hi"] = gk_hi
			gres["basis"] = gk_basis
		return gres
	return { "goal": true, "roll_seq": roll_seq }

## v0.8.163 GK 저지 전용 판정 (§8) — GK 능력치 4. GK 는 굴리지 않고 슈터만 d10 을 굴린다.
##   · eff_atk >= 4: d10 한 번 — 성공 눈 4 ~ eff_atk (양끝 포함; 동률이면 그 눈 하나만 성공)
##   · eff_atk 1~3: d10 두 번 — 두 번 모두 1 ~ eff_atk 여야 골 (rolls 2, 확률 (eff/10)²)
##   · eff_atk <= 0: 굴림 없음 — 골 불가(0%, roller "none")
func _gk_shot_roll(eff_atk: int) -> Dictionary:
	if eff_atk >= GK_DEF:
		var eye: int = Dice.roll_d10()
		return { "success": eye >= GK_DEF and eye <= eff_atk, "eye": eye, "eye2": 0, "rolls": 1, "roller": "attacker",
			"lo": GK_DEF, "hi": eff_atk, "basis": "atk" }
	if eff_atk >= 1:
		var e1: int = Dice.roll_d10()
		var e2: int = Dice.roll_d10()
		return { "success": e1 >= 1 and e1 <= eff_atk and e2 >= 1 and e2 <= eff_atk, "eye": e1, "eye2": e2, "rolls": 2,
			"roller": "attacker", "lo": 1, "hi": eff_atk, "basis": "atk" }
	return { "success": false, "eye": 0, "eye2": 0, "rolls": 0, "roller": "none",
		"lo": 0, "hi": eff_atk, "basis": "atk" }

## v0.8.138 특례(§3): 한쪽이 1, 상대가 10 이면 1 쪽이 주사위 없이 무조건 이긴다 — 드리블·태클 전용 (슛·패스 제외)
func is_1_vs_10(a: int, b: int) -> bool:
	return (a == 1 and b == 10) or (a == 10 and b == 1)

## 수비 판정 통합 체계 (규칙집 v1.12 §3) — 슛 경로 수비·드리블·패스 차단 공용
## ATK > DEF: 공격자가 굴림 — 성공 눈 DEF ~ ATK (수비 능력 값 눈도 성공에 포함)
## ATK = DEF (동률, v0.8.115): 공격자가 굴림 — 그 값(눈)을 뽑아야 성공 (10%) — 태클·드리블과 동일 규칙
## ATK < DEF: 수비자가 굴림 — 눈 1~DEF면 수비 성공(=공격 실패), 추가 패널티 없음
func _attack_vs_def_roll(attacker_atk: int, defender_def: int) -> Dictionary:
	var eye: int = Dice.roll_d10()
	if attacker_atk > defender_def:
		return { "success": eye >= defender_def and eye <= attacker_atk, "eye": eye, "roller": "attacker",
			"lo": defender_def, "hi": attacker_atk, "basis": "atk" }
	if attacker_atk == defender_def:
		return { "success": eye == attacker_atk, "eye": eye, "roller": "attacker",
			"lo": attacker_atk, "hi": attacker_atk, "basis": "atk" }
	return { "success": eye > defender_def, "eye": eye, "roller": "defender", "lo": 1, "hi": defender_def, "basis": "def" }

## GK 저지 표 (§8): 거리별 저지 성공 눈 상한
func shot_preview_path(board: Board, shooter: Player, players: Array, range_bonus: int = 0, max_diag: int = 1) -> Dictionary:
	## 슛 미리보기 — 판정 없이 유효 사거리 내 최약 수비 경로 info (v0.8.155: goal·distance 포함)
	var attacking_y: int = board.attack_goal_y[shooter.team]
	var eff: int = shooter.atk + range_bonus
	var best: Dictionary = {}
	var best_score: int = 999
	for p_info: Dictionary in board.shot_paths(shooter.pos, attacking_y, max_diag):
		if int(p_info["distance"]) > eff:
			continue
		var total_def: int = 0
		for cell: Vector2i in p_info["cells"]:
			for p: Player in players:
				if p.is_on_field() and p.team != shooter.team and p.pos == cell:
					# v0.8.169: GK 존 안의 GK는 경로 수비수로 세지 않는다 (try_shot 과 같은 기준)
					if p.is_goalkeeper() and board.in_gk_zone(p.pos, p.team):
						break
					total_def += p.def_
					break  # 한 칸에 수비수 1명
		if total_def < best_score or (total_def == best_score and not best.is_empty() and int(p_info["distance"]) < int(best["distance"])):
			best_score = total_def   # v0.8.164: 동률이면 더 가까운 경로
			best = p_info
	return best

## 슛 가능 여부 (v0.8.164): 사거리 안에 골대까지 가는 경로가 하나라도 있는가 —
##  거리 1칸은 중간 칸이 없어 shot_preview_cells() 가 비므로(칸 목록 기준) 이 함수로 판단한다.
func can_shoot(board: Board, shooter: Player, players: Array, range_bonus: int = 0, max_diag: int = 1) -> bool:
	var max_dist: int = shooter.atk + range_bonus
	for p_info: Dictionary in board.shot_paths(shooter.pos, board.attack_goal_y[shooter.team], max_diag):
		if int(p_info["distance"]) <= max_dist:
			return true
	return false

func shot_preview_cells(board: Board, shooter: Player, players: Array, range_bonus: int = 0, max_diag: int = 1) -> Array[Vector2i]:
	## 슛 경로 미리보기 — 판정 없이 유효 사거리 내 최약 수비 경로의 중간 칸들 (v0.8.15)
	var best: Dictionary = shot_preview_path(board, shooter, players, range_bonus, max_diag)
	var cells: Array[Vector2i] = []
	if best.is_empty():
		return cells
	for c: Vector2i in best["cells"]:
		if board.in_play(c):
			cells.append(c)
	return cells

## 거리 보정 제거 눈 개수 (v0.8.163 선형): 1칸 0개부터 한 칸마다 +1개 — 보정 = 거리 − 1
##  (1칸 0 / 2칸 1 / 3칸 2 / … / 10칸 9) — 유효 ATK = ATK − (거리 − 1)
## v0.8.169: range_bonus(중거리 슛 +2)는 사거리만 늘리고 보정은 그대로여서 보너스 구간이 전부 0%였다
##  → 거리 보정 자체를 range_bonus 만큼 줄인다: rem = max(0, 거리 − 1 − range_bonus) · eff = ATK − rem
##  (중거리 슛 카드: 같은 거리에서 eff +2, 사거리 끝 2칸은 eff 2·1 → 4%·1%)
func _gk_range_removal(shot_distance: int, range_bonus: int = 0) -> int:
	return maxi(0, shot_distance - 1 - range_bonus)

## ──────────────────────────── 3. 태클 (§9) ────────────────────────────

## 태클: 이동으로 공 소지자 칸에 접촉 시 발동 (이동 4명 카운트 소모는 턴 머신이 처리)
## rear_tackle: 공 소지자의 진행 방향 뒤쪽 칸에서의 접촉 — 판정 없이 즉시 레드 (§9)
## 반환: { "outcome": "success"|"fail"|"free_kick"|"yellow"|"red", "ball_owner": Player, "retreat_ok": bool }
##   동률(태클러 DEF == 소지자 ATK)이면 굴려서 그 눈이 나와야 성공 (v0.8.112)
##   실패: 1회째 카드 없음(다시 태클 가능), 연속 2회째 옐로카드 (v0.8.131)
func try_tackle(board: Board, ball: Ball, tackler: Player, carrier: Player, players: Array, rear_tackle: bool) -> Dictionary:
	# 뒤 태클: 선언 위반 → 즉시 퇴장, 공은 소지자 유지 (§9)
	if rear_tackle:
		tackler.sent_off = true
		return { "outcome": "red", "ball_owner": carrier, "reason": "rear_tackle" }

	# v0.8.138 특례(§3): 태클러 DEF vs 소지자 ATK 가 1·10 조합이면 주사위 없이 1 쪽이 무조건 이긴다
	if is_1_vs_10(tackler.def_, carrier.atk):
		if tackler.def_ == 1:
			return _tackle_success(tackler, carrier, ball).merged({ "auto": true,
				"message": "1 vs 10 — 무조건 태클 성공 (주사위 없음)" })
		var r_auto: Dictionary = _tackle_fail(tackler, carrier)
		r_auto["auto"] = true
		r_auto["message"] = "1 vs 10 — 무조건 태클 실패 (주사위 없음)"
		return r_auto

	# v0.8.112: 태클러 DEF == 소지자 ATK (동률) — 태클러가 d10 굴림, 그 값(눈)을 뽑아야 성공 (10%)
	if tackler.def_ == carrier.atk:
		var eye_e: int = Dice.roll_d10()
		var emeta := { "eye": eye_e, "lo": tackler.def_, "hi": tackler.def_, "basis": "atk", "roller": "tackler",
			"message": "동률 — 눈 %d 이어야 성공" % tackler.def_ }
		if eye_e == tackler.def_:
			return _tackle_success(tackler, carrier, ball).merged(emeta)
		return _tackle_fail(tackler, carrier).merged(emeta)

	# v0.8.110: 태클러 DEF < 소지자 ATK 이면 상대(소지자)가 d10 을 굴린다 —
	# 1 ~ 소지자 ATK (값 포함) 이면 태클 실패, ATK+1 ~ 10 이면 태클 성공.
	if tackler.def_ < carrier.atk:
		var eye_o: int = Dice.roll_d10()
		var ometa := {
			"eye": eye_o, "lo": carrier.atk + 1, "hi": 10, "basis": "atk", "roller": "carrier",
			"message": "상대(소지자) 굴림 — 1~%d 이면 태클 실패" % carrier.atk,
		}
		if eye_o > carrier.atk:
			return _tackle_success(tackler, carrier, ball).merged(ometa)
		return _tackle_fail(tackler, carrier).merged(ometa)

	# v0.8.111: 태클러 DEF > 소지자 ATK — 태클러가 굴림, 성공 눈 = 소지자 ATK ~ 태클러 DEF (양끝 포함)
	var eye_t: int = Dice.roll_d10()
	var tmeta := { "eye": eye_t, "lo": carrier.atk, "hi": tackler.def_, "basis": "atk" }
	if eye_t >= carrier.atk and eye_t <= tackler.def_:
		return _tackle_success(tackler, carrier, ball).merged(tmeta)
	return _tackle_fail(tackler, carrier).merged(tmeta)

## 태클 성공 처리 — 태클러 ↔ 소지자 위치 교환 후 공 소유 (v0.8.17)
## v0.8.109: 소유 지정은 스왑 '후'에 — with_owner가 ball.pos를 소유자 칸으로 맞추므로
## 스왑 전에 부르면 ball.pos가 태클러의 옛 칸(= 소지자의 새 칸)에 남아 공 마커가 어긋난다.
func _tackle_success(tackler: Player, carrier: Player, ball: Ball) -> Dictionary:
	var tackler_cell: Vector2i = tackler.pos
	tackler.pos = carrier.pos
	carrier.pos = tackler_cell
	ball.with_owner(tackler)
	tackler.tackle_fail_streak = 0   # v0.8.131: 성공하면 연속 실패 기록 초기화
	return { "outcome": "success", "ball_owner": tackler, "retreat_ok": true, "swapped": true }

## 태클 실패 처리 (v0.8.131 개정 → v0.8.149: 경고는 같은 턴 안에서만)
##  · 실패 1회째: 카드 없음 — 그 턴 안에서 다시 태클 시도 가능 (DEF<소지자 DEF 면 종전대로 프리킥)
##  · 같은 턴 안 연속 2회째 실패: 옐로카드 후 연속 기록 초기화
##  · 연속 기록은 턴이 바뀌면 초기화(TurnMachine.start_turn) · 태클 성공 시에도 초기화 (_tackle_success)
##  · 옐로카드는 누적하지 않는다 — 여러 장이어도 퇴장 없음 (퇴장은 뒤 태클 레드뿐)
func _tackle_fail(tackler: Player, carrier: Player) -> Dictionary:
	tackler.tackle_fail_streak += 1
	var weak: bool = tackler.def_ < carrier.def_
	if tackler.tackle_fail_streak >= 2:
		_check_yellow(tackler)
		tackler.tackle_fail_streak = 0
		var ymsg: String = "같은 턴 2연속 실패 — %s 옐로카드" % tackler.label()
		return { "outcome": "yellow", "ball_owner": carrier, "streak": 2, "message": ymsg }
	if weak:
		return { "outcome": "free_kick", "ball_owner": carrier, "streak": 1,
			"message": "태클 실패 — 프리킥 (파울 · 약한 태클)" }
	return { "outcome": "fail", "ball_owner": carrier, "streak": 1,
		"message": "태클 실패 — 카드 없음 (이번 턴 안에 한 번 더 실패하면 옐로카드 · 다시 태클 가능)" }

## 패인 선수 후퇴: 직선/대각선 방향으로 1칸 (옆 이동 불가, 보드 밖·점유 칸이면 제자리)
func _retreat_one(board: Board, carrier: Player, tackler: Player, players: Array) -> bool:
	# 후퇴 방향 = 태클러가 온 방향(접촉 방향)의 반대 — 구현 단순화: 진행 방향의 반대쪽 직선/대각 8방향 중 이동 가능한 칸 탐색
	var occupied: Dictionary = {}
	for p: Player in players:
		if p.is_on_field() and p != carrier:
			occupied[p.pos] = true
	# 후퇴 방향 = 태클러 → 소지자 방향을 8방향으로 정규화 (측면 태클도 후퇴 성립 — v1.4)
	var away: Vector2i = board.straight_direction(tackler.pos, carrier.pos)
	var candidates: Array[Vector2i] = []
	if away != Vector2i(999, 999):
		candidates.append(away)
	for d: Vector2i in Board.DIRS_8:
		var cell: Vector2i = tackler.pos  # 태클 후 태클러가 소지자 자리에 섬 → 후퇴는 그 반대편
		# 후퇴 후보 = 소지자 원래 칸에서 태클러가 아닌 방향
		var back: Vector2i = carrier.pos + d
		if back == tackler.pos:
			continue
		if not board.in_play(back):
			continue
		if occupied.get(back, false):
			continue
		if (back - carrier.pos).x != 0 and (back - carrier.pos).y != 0:
			var dx: int = absi((back - carrier.pos).x)
			var dy: int = absi((back - carrier.pos).y)
			if dx != dy:
				continue  # 옆 이동(직교 불가 조합) 제외 — 직선 또는 대각선만
		candidates.append(back)
	if candidates.is_empty():
		return false  # 제자리 유지 (§9)
	carrier.pos = candidates[0]
	return true

## 옐로카드 — v0.8.149: 경고는 누적하지 않는다 (몇 장이어도 퇴장 없음 · 퇴장은 뒤 태클 레드뿐)
func _check_yellow(p: Player) -> void:
	p.yellow_cards += 1

## ──────────────────────────── 4. 드리블 돌파 (§6) ────────────────────────────

## 드리블: 공 소유 선수가 수비수 칸으로 이동 = 드리블 판정 (이동 4명 카운트 소모 — 확정)
## 반환: { "success": bool, "ball_owner": Player }
func try_dribble(board: Board, ball: Ball, dribbler: Player, defender: Player, players: Array) -> Dictionary:
	var res_eye: int = 0
	# GK 존 안의 GK 상대로는 드리블 불가 (§6)
	if defender.is_goalkeeper() and board.in_gk_zone(defender.pos, defender.team):
		return { "success": false, "ball_owner": ball.owner, "reason": "gk_zone" }

	# v0.8.138 특례(§3): 드리블러 ATK vs 수비수 DEF 가 1·10 조합이면 주사위 없이 1 쪽이 무조건 이긴다
	if is_1_vs_10(dribbler.atk, defender.def_):
		if dribbler.atk == 1:
			var tmp_x: Vector2i = dribbler.pos
			dribbler.pos = defender.pos
			defender.pos = tmp_x
			ball.with_owner(dribbler)
			return { "success": true, "ball_owner": dribbler, "auto": true,
				"message": "1 vs 10 — 무조건 드리블 성공 (주사위 없음)" }
		ball.with_owner(defender)
		return { "success": false, "ball_owner": defender, "auto": true,
			"message": "1 vs 10 — 무조건 드리블 실패 (주사위 없음)" }

	# 수비 판정 통합 체계 (v1.12 / v0.8.115): ATK>DEF → 성공 눈 DEF~ATK (양끝 포함) / ATK==DEF(동률) → 그 눈만 성공 /
	# ATK<DEF → 수비자 굴림 1~DEF 실패 — 모두 공용 판정 하나로 처리
	var pk: Dictionary = _attack_vs_def_roll(dribbler.atk, defender.def_)
	var eye: int = int(pk["eye"])
	var success: bool = pk["success"]
	res_eye = eye
	if success:
		# 위치 교환 + 공은 드리블러(공격자) 소유 유지 — 확정
		var tmp: Vector2i = dribbler.pos
		dribbler.pos = defender.pos
		defender.pos = tmp
		ball.with_owner(dribbler)
		return { "success": true, "ball_owner": dribbler, "eye": res_eye,
			"lo": int(pk["lo"]), "hi": int(pk["hi"]), "basis": str(pk["basis"]) }

	# 실패 — 공은 그 수비수의 소유 (§6)
	ball.with_owner(defender)
	return { "success": false, "ball_owner": defender, "eye": res_eye,
		"lo": int(pk["lo"]), "hi": int(pk["hi"]), "basis": str(pk["basis"]) }

## ──────────────────────────── 5. 프리킥 (§10) ────────────────────────────

## 프리킥: 태클 실패(수비력 열위) 시 공 소지 팀에 부여. 턴 전체 소모.
## wall_cells: 수비가 배치한 벽 선수들의 칸 목록 (가로 연속 최대 4 · 이중 벽 금지 · 골대 칸 배치 금지는 배치 단계에서 검증)
## 반환: { "success": bool, "ball_owner": Player|null, "ball_cell": Vector2i }
func try_free_kick(board: Board, ball: Ball, kicker: Player, players: Array, wall_cells: Array[Vector2i], teammates: Array) -> Dictionary:
	# 거리 주사위: d10 <= ATK, 높은 눈 재굴림 (§10)
	var dist: int = Dice.roll_free_kick_distance(kicker.atk)

	# 목적지 후보: 직선→대각 1회 전환 경로로 도달 가능한 칸 (거리 이내, 벽 있으면 필요 거리 +1)
	var candidates: Array = []
	for t: Player in teammates:
		if t.team != kicker.team or t == kicker or not t.is_on_field():
			continue
		var dir: Vector2i = board.straight_direction(kicker.pos, t.pos)
		if dir == Vector2i(999, 999):
			continue
		var straight_dist: int = board.manhattan_like_distance(kicker.pos, t.pos)
		if straight_dist > dist:
			continue
		var path: Array[Vector2i] = board.line_path(kicker.pos, t.pos)
		var crosses_wall := false
		for cell: Vector2i in path:
			if wall_cells.has(cell):
				crosses_wall = true
				break
		if crosses_wall and dist < straight_dist + 1:
			continue  # 벽 너머는 필요 거리 +1 (§10 잠정 해석)
		candidates.append(t)

	# 주사위 값 이내 아군에게 무차단 패스 가능 (§10)
	if not candidates.is_empty():
		var receiver: Player = candidates[0]  # UI에서 선택 가능 — 기본은 첫 후보
		ball.with_owner(receiver)
		return { "success": true, "ball_owner": receiver, "ball_cell": receiver.pos, "distance": dist }

	# 아군이 사거리에 없으면: 공이 주사위 값만큼 이동한 지점에 정지 (슛 거리 부족과 동일 처리)
	var dir2: Vector2i = Vector2i(0, -1 if kicker.team == Board.Team.A else 1)
	var land: Vector2i = kicker.pos
	for i: int in dist:
		var nxt: Vector2i = land + dir2
		if not board.in_play(nxt):
			break
		land = nxt
	ball.set_free(land)
	return { "success": true, "ball_owner": null, "ball_cell": land, "distance": dist }

## 프리킥 벽 배치 검증 — 가로 연속 최대 4명 · 바로 뒤 이중 벽 금지 · 골대 칸 배치 금지 (§10 확정)
func validate_wall(board: Board, wall_cells: Array[Vector2i]) -> bool:
	for cell: Vector2i in wall_cells:
		if not board.in_play(cell):
			return false
		if board.is_goal_cell(cell):
			return false  # 골대 칸 안 배치 금지
	# 가로 연속 검증: 같은 y에서 x가 연속인 개수 최대 4
	var rows: Dictionary = {}
	for cell: Vector2i in wall_cells:
		if not rows.has(cell.y):
			rows[cell.y] = []
		rows[cell.y].append(cell.x)
	for y: int in rows:
		var xs: Array = rows[y]
		xs.sort()
		var run := 1
		for i: int in range(1, xs.size()):
			if xs[i] == xs[i - 1] + 1:
				run += 1
				if run > 4:
					return false  # 가로 연속 4명 초과
			else:
				run = 1
	# 이중 벽 검증: 어떤 벽 칸 바로 뒤(골대 방향)에 또 벽 칸이 있으면 금지
	var cellset: Dictionary = {}
	for cell: Vector2i in wall_cells:
		cellset[cell] = true
	for cell: Vector2i in wall_cells:
		for dy: int in [-1, 1]:
			if cellset.has(Vector2i(cell.x, cell.y + dy)):
				return false  # 전후줄 이중 벽 금지 (잠정: 골대 방향 전후 기준)
	return true

## ──────────────────────────── 6. 승부차기 (§13) ────────────────────────────

## 승부차기 한 차례: 키커와 GK가 좌·중·우를 동시에(숨겨서) 선택
## kicker_atk, gk_def는 키커/GK 능력치. 방향은 0=좌 1=중앙 2=우
## 반환: { "goal": bool, "same_direction": bool }
func try_penalty_kick(kicker_atk: int, kicker_dir: int, gk_dir: int, gk_def: int, use_gk_def_save: bool = false) -> Dictionary:
	if kicker_dir != gk_dir:
		# 방향이 다르면 무조건 골 (§13)
		return { "goal": true, "same_direction": false }
	# 방향이 같으면: d10 <= 키커 ATK → 골 (§13 확정)
	# 대안(§13 밸런스 참고): d10 <= GK DEF이면 세이브 — use_gk_def_save = true일 때 적용
	if use_gk_def_save:
		var eye: int = Dice.roll_d10()
		if eye <= gk_def:
			return { "goal": false, "same_direction": true, "saved": true }
		if eye <= kicker_atk:
			return { "goal": true, "same_direction": true }
		return { "goal": false, "same_direction": true }
	var goal: bool = Dice.roll_at_most(kicker_atk)
	return { "goal": goal, "same_direction": true }

## ──────────────────────────── 보조: 골킥 경합 (§10) ────────────────────────────

## 골킥 경합: 수신자 주위 2칸 내 상대 최근접 1명과 경합
## (ATK+DEF) 합이 높은 쪽이 굴리고, ATK/DEF 중 택1, d10 <= 선택값이면 굴린 쪽 소유 (§10)
## 반환: { "winner": Player }
func goal_kick_contest(receiver: Player, challenger: Player, board_unused: Board) -> Player:
	var receiver_sum: int = receiver.ability_sum()
	var challenger_sum: int = challenger.ability_sum()
	var roller: Player = receiver if receiver_sum >= challenger_sum else challenger
	var other: Player = challenger if roller == receiver else receiver
	# 굴리는 쪽 게이머가 ATK/DEF 중 하나를 선택 (구현 단순화: 더 큰 값 선택 — UI에서 선택 가능하게 교체 가능)
	var chosen: int = maxi(roller.atk, roller.def_)
	if Dice.roll_at_most(chosen):
		ball_owner_after_contest = roller
		return roller
	ball_owner_after_contest = other
	return other

var ball_owner_after_contest: Player = null
