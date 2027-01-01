class_name TurnMachine
extends Node
## 턴 상태 머신 — 규칙집 v1.2 §5, §12
## 전·후반 각 12턴(총 24턴), 이동 4명/턴, 패스 1회/턴, 카드 1장/턴

signal turn_started(team: int, half: int, turn_in_half: int)
signal action_resolved(result: Dictionary)
signal pickup_resolved(player)
signal half_ended(half: int)
signal match_ended(score_a: int, score_b: int)
signal shootout_started()

enum State {
	SETUP,          # 능력치 굴림 + 재굴림 3회 + 포메이션 배치 (§4)
	KICKOFF,        # 중앙 킥오프 (선공/골 후)
	MOVE_PHASE,     # 이동 4명 수행 중 (드리블·태클 판정 포함)
	ACTION_PHASE,   # 패스 1회 / 슛 / 카드 사용 중 선택
	RESOLUTION,     # 판정 결과 연출 중
	FREE_KICK,      # 프리킥 진행 (§10)
	GOAL_KICK,      # 골킥 진행 (§10)
	HALF_END,       # 전·후반 종료 — 진영 교체
	SHOOTOUT,       # 승부차기 (§13)
	MATCH_END       # 경기 종료
}

const TURNS_PER_HALF := 20  # v0.8.23: 12 → 20턴으로 증가 (총 40턴)
const MOVES_PER_TURN := 4      # 턴당 이동 4명 — 확정 (§5)

var state: int = State.SETUP
var board: Board
var ball: Ball
var players: Array = []        # Player 목록 전체 (양 팀)
var deck: CardDeck
var current_team: int = Board.Team.A
var half: int = 1              # 1 전반 / 2 후반
var first_half_starter: int = Board.Team.A   # v0.8.154: 이 경기의 전반 선공팀 — 후반은 그 반대 팀이 먼저 시작한다
var turn_in_half: int = 1
var moves_left: int = MOVES_PER_TURN
var pass_used: bool = false
var dribble_used: bool = false   # 드리블 턴당 1회 (v0.8.113)
var card_used: bool = false
var score: Dictionary = { Board.Team.A: 0, Board.Team.B: 0 }
var fouls: Dictionary = { Board.Team.A: 0, Board.Team.B: 0 }   # v0.8.149: 팀별 파울 수 (프리킥·카드를 준 태클 실패 + 뒤 태클)
var shot_occurred_this_turn: bool = false

func setup_match(all_players: Array, ball_pos: Vector2i) -> void:
	## 세팅 완료 후 호출: 보드·공·덱 초기화 후 킥오프
	board = Board.new()
	players = all_players
	for pl: Player in all_players:
		pl.home_pos = pl.pos  # 포메이션 원래 자리 저장 (골 후 복귀)
	ball = Ball.new(ball_pos)
	ball.set_free(ball_pos)
	deck = CardDeck.new()
	fouls = { Board.Team.A: 0, Board.Team.B: 0 }   # v0.8.149: 경기 시작 시 파울 카운트 초기화
	state = State.KICKOFF
	first_half_starter = current_team   # v0.8.154: 전반 선공 기억 (후반 선공 = 반대 팀)

func start_turn() -> void:
	## 턴 시작: 이동/패스/카드 카운트 리셋 + 덱 1장 드로우 (§11)
	moves_left = MOVES_PER_TURN
	pass_used = false
	dribble_used = false
	card_used = false
	shot_occurred_this_turn = false
	_extra_shot_dice = 0   # v0.8.159: 중거리 슛 "이번 턴" 사거리 보너스는 턴이 바뀌면 사라진다
	for pl: Player in players:
		pl.moved_this_turn = false  # 선수당 이동 기회 1회 리셋 (v0.8.17)
		pl.tackle_fail_streak = 0   # v0.8.149: 경고(연속 태클 실패)는 같은 턴 안에서만 센다 — 턴이 바뀌면 초기화
	deck.draw_for(current_team)
	turn_started.emit(current_team, half, turn_in_half)

func can_move_player(p: Player) -> bool:
	## 이동 가능 검사: 이동 카운트 잔량 (v0.8.21: GK 이동 제한 폐지)
	if moves_left <= 0:
		return false
	if p.moved_this_turn:
		return false  # 이미 이동한 선수 (v0.8.17)
	if not p.is_on_field():
		return false
	return true

func move_player(p: Player, to: Vector2i, via: Vector2i = Vector2i(999, 999)) -> Dictionary:
	## 단순 이동 (접촉 없음) — 8방향 1칸 (§6)
	if state == State.GOAL_KICK and ball.owner != null and p == ball.owner:
		return { "ok": false, "reason": "gk_no_move" }  # 골킥 GK는 패스만 가능 (v0.8.2)
	if p.moved_this_turn:
		return { "ok": false, "reason": "already_moved" }  # 선수당 이동 기회 1회 (v0.8.17)
	if via != Vector2i(999, 999):
		# 2칸 이동 — 공 소유 선수는 불가, 중간 칸이 비어 있어야 함 (v0.8.17)
		if ball.owner == p:
			return { "ok": false, "reason": "carrier_one_cell" }
		if not board.in_play(via) or via == to or via == p.pos:
			return { "ok": false, "reason": "bad_path" }
		if _occupied_cells(p).has(via):
			return { "ok": false, "reason": "blocked_path" }
	if moves_left <= 0 or not board.in_play(to):
		return { "ok": false }
	var occupied: Dictionary = _occupied_cells(p)
	if occupied.has(to):
		return { "ok": false, "reason": "occupied" }
	# v0.8.21: GK 이동 제한 제거 — 골킥이 아닌 한 일반 선수와 동일하게 이동 가능
	# (골킥 중에는 gk_no_move 가드가 패스 전용으로 유지)
	p.pos = to
	if ball.owner == p:
		ball.pos = to  # 드리블 중 공 동반
	elif ball.is_free() and ball.pos == to:
		# 자유 공 획득: 선수가 공이 놓인 칸으로 이동하면 소지 (§6)
		ball.with_owner(p)
		pickup_resolved.emit(p)
	moves_left -= 1
	p.moved_this_turn = true  # 이동 기회 소모 (v0.8.17)
	_check_phase_transition()
	return { "ok": true }

## ── 접촉 이동: 태클 / 드리블 ──

func move_into_opponent(p: Player, target: Player, rear_tackle: bool = false) -> Dictionary:
	## 이동 목적지에 상대가 있으면 태클 또는 드리블 판정 (§6, §9)
	if moves_left <= 0:
		return { "ok": false, "reason": "no_moves_left" }
	if p.moved_this_turn:
		return { "ok": false, "reason": "already_moved" }  # v0.8.119: 이미 이동한 선수는 태클·드리블 불가 (선수당 이동 1회)
	if ball.owner == null:
		return { "ok": false, "reason": "ball_free" }

	if target.team != p.team and ball.owner == target:
		# 상대 공 소지자에게 접촉 → 태클 (§9). 이동 카운트 소모 — 확정
		var res: Dictionary = Rules.try_tackle(board, ball, p, target, players, rear_tackle)
		_note_team_foul(p, res)   # v0.8.149: 팀 파울 카운트
		if str(res.get("outcome", "")) == "fail":
			# v0.8.149: 카드·프리킥 없는 1회째 실패 — 이동을 소모하지 않고 같은 턴 안에서 다시 태클할 수 있다
			res["retry"] = true
			_after_contact(res)
			return { "ok": true, "result": res }
		moves_left -= 1
		p.moved_this_turn = true  # v0.8.119: 접촉 이동도 이동 1회로 소모
		_after_contact(res)
		return { "ok": true, "result": res }

	elif target.team != p.team and ball.owner == p:
		# 내가 공 소지 + 상대 수비수 칸으로 이동 → 드리블 판정 (§6)
		if dribble_used:
			return { "ok": false, "reason": "dribble_used" }  # 드리블은 턴당 1회 (v0.8.113)
		var res: Dictionary = Rules.try_dribble(board, ball, p, target, players)
		if res.get("reason") == "gk_zone":
			# GK 존 안의 GK 상대 — 시도 자체가 불가, 이동 소모 없음 (§6)
			return { "ok": false, "result": res }
		dribble_used = true
		moves_left -= 1
		p.moved_this_turn = true  # v0.8.119: 접촉 이동도 이동 1회로 소모
		_after_contact(res)
		return { "ok": true, "result": res }
	return { "ok": false, "reason": "no_contact_rule" }


## v0.8.149: 파울 카운트 — 프리킥·카드를 유발한 태클 실패(뒤 태클 레드 포함)를 그 선수의 팀 파울로 센다
func _note_team_foul(tackler: Player, res: Dictionary) -> void:
	var oc: String = str(res.get("outcome", ""))
	if oc != "free_kick" and oc != "yellow" and oc != "red":
		return
	fouls[tackler.team] = int(fouls.get(tackler.team, 0)) + 1

func team_fouls(team: int) -> int:
	return int(fouls.get(team, 0))

## 팀 옐로카드 수 = 선수 yellow_cards 합 (경고는 누적되지 않지만 표시용으로 센다)
func team_yellows(team: int) -> int:
	var n := 0
	for p: Player in players:
		if p != null and p.team == team:
			n += maxi(0, p.yellow_cards)
	return n

## 팀 레드카드 수 = 퇴장 선수 수 (뒤 태클 레드)
func team_reds(team: int) -> int:
	var n := 0
	for p: Player in players:
		if p != null and p.team == team and p.sent_off:
			n += 1
	return n

func _after_contact(res: Dictionary) -> void:
	action_resolved.emit(res)
	if res.get("outcome") == "free_kick":
		state = State.FREE_KICK
	elif res.get("outcome") == "red":
		_check_sudden_empty_goal()
	_check_phase_transition()

func _check_sudden_empty_goal() -> void:
	pass  # GK 퇴장 시 대체 GK 배치는 UI 흐름에서 처리 (§9 잠정)

## ── 패스 / 슛 / 카드 ──

func do_pass(receiver: Player) -> Dictionary:
	## 패스 1회 — 수령 후 1칸 이동까지가 한 턴 (§7)
	if pass_used or ball.owner == null or ball.owner.team != current_team:
		return { "ok": false }
	var passer: Player = ball.owner
	var res: Dictionary = Rules.try_pass(board, ball, passer, receiver, players)
	pass_used = true
	if state == State.GOAL_KICK:
		state = State.MOVE_PHASE  # 골킥 패스 완료 — 정상 플레이 재개 (v0.8.2)
	action_resolved.emit(res)
	_check_phase_transition()
	# 수신자 1칸 이동은 UI 단계에서 MOVE 보류칸으로 처리 → complete_receiver_step()
	return { "ok": true, "result": res }

func complete_receiver_step(receiver: Player, to: Vector2i) -> void:
	## 패스받은 선수의 1칸 이동 — 이 이동까지가 한 턴 (§7)
	if receiver != null and board.in_play(to) and not _occupied_cells(receiver).has(to):
		receiver.pos = to
		if ball.owner == receiver:
			ball.pos = to
	_end_turn_if_done()

func do_shot() -> Dictionary:
	## 슛 — 슛 존 안에서만 (§8). GK가 골대 칸 밖이면 선방 판정 없음 (§6)
	if ball.owner == null or ball.owner.team != current_team:
		return { "ok": false }
	if shot_occurred_this_turn:
		return { "ok": false, "reason": "shot_used" }  # 슛은 한 턴에 한 번 (v0.8.2)
	var shooter: Player = ball.owner
	var gk: Player = _find_goalkeeper_of(1 - current_team)
	var gk_in_goal := false
	if gk != null:
		# v0.8.18: GK가 자기 페널티 박스(1x3) 안에만 있으면 세이브 판정 성립
		gk_in_goal = board.in_gk_zone(gk.pos, 1 - current_team)
	var res: Dictionary = Rules.try_shot(board, ball, shooter, gk, gk_in_goal, players, _extra_shot_dice)
	_extra_shot_dice = 0  # 중거리 슛 보너스 소비 (v0.8.15)
	if str(res.get("reason", "")) != "out_of_range":
		shot_occurred_this_turn = true
	action_resolved.emit(res)
	if res.get("goal") == true:
		score[current_team] += 1
		state = State.KICKOFF  # 중앙 킥오프로 재개 (§10)
	elif res.get("goal_kick") == true:
		# 골킥 — 수비 GK 팀으로 턴 전환 후 골킥 턴 시작 (v0.8.2)
		_end_turn_if_done()
		if state == State.MOVE_PHASE:  # 하프 종료와 겹치면 하프 상태 유지
			state = State.GOAL_KICK
	return res

func use_card(card: CardDeck.CardType) -> Dictionary:
	## 특별 카드 1장 사용 — 턴당 1장, 같은 종류는 경기당 1회 (§11)
	if card_used or state != State.MOVE_PHASE and state != State.ACTION_PHASE:
		return { "ok": false }
	# 요청 카드가 손에 없으면 손에 있는 첫 카드로 대체 — C키는 "카드 사용" 의미 (v1.4)
	if not deck.hands[current_team].has(card):
		var first: int = deck.first_card(current_team)
		if first == -1:
			return { "ok": false, "reason": "no_cards" }
		card = first
	var res: Dictionary = deck.play(current_team, card)
	if res.get("ok") == true:
		card_used = true
		_check_phase_transition()
		if card == CardDeck.CardType.TOTAL_FOOTBALL:
			moves_left = players.size()  # 멀티 풋볼: 모든 선수 이동 가능
		elif card == CardDeck.CardType.TIKI_TAKA:
			pass_used = false            # 티키 타카: 이번 턴 패스 2회까지
		elif card == CardDeck.CardType.LONG_SHOT:
			# 중거리 슛: 다음 슛의 유효 사거리 +2칸 + 거리 보정 −2 (do_shot에서 소비 — v0.8.15 / v0.8.169)
			_extra_shot_dice = 2
			_add_active_card(current_team, "중거리 슛", "이번 턴 유효 사거리 +2 · 거리 보정 −2")
		elif card == CardDeck.CardType.WALL_OF_PAIN:
			_apply_wall_of_pain()
	return res

var active_cards: Dictionary = {}   # 팀 → 적용 중 카드 [{name, note}] (v0.8.107)

func _add_active_card(team: int, cname: String, note: String) -> void:
	var arr: Array = []
	if active_cards.has(team):
		arr = active_cards[team] as Array
	for a: Dictionary in arr:
		if str(a["name"]) == cname:
			return
	arr.append({ "name": cname, "note": note })
	active_cards[team] = arr

func _remove_active_card_named(cname: String) -> void:
	for team: int in active_cards.keys():
		var arr: Array = active_cards[team] as Array
		var keep: Array = arr.filter(func(a: Dictionary) -> bool: return str(a["name"]) != cname)
		active_cards[team] = keep

var _extra_shot_dice: int = 0

func _apply_wall_of_pain() -> void:
	## 고통의 벽: 2턴간 자기 팀 전 선수 수비력 +2 (§11) — 만료 처리는 턴 종료 시
	_buff_turns_left = 2   # v0.8.159: 만료 카운트 (이전에는 설정되지 않아 영구 지속이었다)
	for p: Player in players:
		if p.team == current_team and p.is_on_field():
			var before: int = p.def_
			p.def_ = mini(10, p.def_ + 2)
			p.def_bonus += p.def_ - before   # v0.8.159: 실제로 오른 만큼만 기록 (10 상한) — 카드 UI "5+2" 표시용
			_add_active_card(current_team, "고통의 벽", "자기 팀 전원 수비력 +2 (2턴)")
			_buffed_players.append(p)

var _buffed_players: Array = []
var _buff_turns_left: int = 0

func expire_buffs() -> void:
	## 고통의 벽 2턴 만료 — 턴 종료 시 호출
	if _buff_turns_left > 0:
		_buff_turns_left -= 1
		if _buff_turns_left == 0:
			for p: Player in _buffed_players:
				p.def_ = maxi(1, p.def_ - p.def_bonus)   # v0.8.159: 기록해 둔 증가분만 되돌린다
				p.def_bonus = 0
			_remove_active_card_named("고통의 벽")
			_buffed_players.clear()

## ── 턴 종료 흐름 ──

func _check_phase_transition() -> void:
	# 이동 소진 → ACTION_PHASE로 전환 (패스/슛/카드)
	if moves_left == 0 and state == State.MOVE_PHASE:
		state = State.ACTION_PHASE
	_auto_end_if_no_actions()

## 더 이상 할 수 있는 행동이 없으면 자동 턴 종료 (v1.4)
##  - 이동: moves_left 없음
##  - 패스: 사용했거나, 사거리 내 패스 가능 아군이 없음
##  - 카드: 사용했거나, 손에 판별 가능한 카드가 없으면 판정 보류(수동 E 허용)
func _auto_end_if_no_actions() -> void:
	if state == State.MATCH_END or state == State.SHOOTOUT:
		return
	if moves_left > 0:
		return
	# 패스 가능 여부: 미사용이고 실제 타깃이 존재하면 아직 할 수 있음
	if not pass_used:
		# v0.8.176: 골키퍼는 패스 주사위 보정(최대 +5)까지 보고 패스 가능 여부를 판단
		var targets: Array = Rules.pass_targets(board, ball, ball.owner, players, Rules.GK_PASS_BONUS_MAX) if ball.owner != null else []
		if not targets.is_empty():
			return
	# 카드: 사용했으면 소진, 미사용이면 손에 있으면 아직 가능(사용 시도 여지)
	if not card_used and not deck.hands[current_team].is_empty():
		return
	# 행동 불가 → 자동 종료
	_end_turn_if_done()

func _end_turn_if_done() -> void:
	expire_buffs()
	# 상대 팀으로 턴 교체
	current_team = 1 - current_team
	turn_in_half += 1
	if turn_in_half > TURNS_PER_HALF:
		_end_half()
	else:
		state = State.MOVE_PHASE
		start_turn()

func _end_half() -> void:
	if half == 1:
		half = 2
		turn_in_half = 1
		# v0.8.154: 후반은 전반 선공팀의 반대 팀이 먼저 시작한다 (20턴이 짝수라 턴 교체만으로는 전반 선공팀이 돌아옴)
		current_team = 1 - first_half_starter
		board.swap_sides()   # 후반 진영 교체 (§12) — 공격 방향 전환
		# v0.8.25: 후반 배치는 "흩어진 현재 위치"가 아니라 "포메이션 원래 자리(home_pos)"를
		# 세로축 미러 전환한 위치로 전원 복귀시킨다 — 중간에 흩어져도 후반엔 깔끔한 포메이션으로 시작.
		for pl: Player in players:
			if pl.is_on_field() and pl.home_pos != Vector2i(-1, -1):
				pl.pos = Vector2i(pl.home_pos.x, Board.HEIGHT - 1 - pl.home_pos.y)
				pl.home_pos = pl.pos  # 이후 골 후 복귀 기준점 = 후반 포메이션 자리
		for pl: Player in players:
			if pl.is_on_field() and pl.home_pos == Vector2i(-1, -1):
				pl.pos.y = Board.HEIGHT - 1 - pl.pos.y  # 기준점 없는 예외 선수는 현재 위치 미러
		ball.set_free(Vector2i(4, 7))  # 중앙 킥오프
		state = State.KICKOFF
		start_turn()  # v0.8.23: 후반 첫 턴 정식 시작 — moved_this_turn·카드·패스 카운트 리셋 필수
		half_ended.emit(half)
	else:
		# 정규 종료 — 동점이면 승부차기 (§13)
		if score[Board.Team.A] == score[Board.Team.B]:
			state = State.SHOOTOUT
			shootout_started.emit()
		else:
			state = State.MATCH_END
			match_ended.emit(score[Board.Team.A], score[Board.Team.B])

func end_turn_manually() -> void:
	## 행동을 다 쓰지 않고 턴 종료 (이동 남은 채 종료 가능)
	_end_turn_if_done()

## ── 유틸 ──

func _occupied_cells(exclude: Player) -> Dictionary:
	var occ := {}
	for p: Player in players:
		if p.is_on_field() and p != exclude:
			occ[p.pos] = true
	return occ

func _find_goalkeeper_of(team: int) -> Player:
	for p: Player in players:
		if p.team == team and p.is_goalkeeper() and p.is_on_field():
			return p
	return null
