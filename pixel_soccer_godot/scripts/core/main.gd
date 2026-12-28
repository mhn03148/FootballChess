extends Node
## 세팅 + 경기 부트스트랩 예제 — 규칙집 v1.2 §4
## 메인 씬(main.tscn)에서 이 노드를 붙여 로직 흐름을 먼저 확인할 수 있습니다.

var tm: TurnMachine

func _ready() -> void:
	randomize()
	tm = TurnMachine.new()
	add_child(tm)
	_bootstrap_demo_match()

## 데모용 4-4-2 팀 생성 — 실제로는 UI에서 d10 굴림 + 재굴림 3회 + 배치를 진행 (§4)
func _bootstrap_demo_match() -> void:
	var players: Array = []
	var id := 0
	# 팀 A (아래 진영, 위 골대 공격): GK 1 · DF 4 · MF 4 · FW 2
	var formation_a: Array = [
		[Player.Role.GK, Vector2i(4, 14)],
		[Player.Role.DF, Vector2i(1, 12)], [Player.Role.DF, Vector2i(3, 12)],
		[Player.Role.DF, Vector2i(5, 12)], [Player.Role.DF, Vector2i(7, 12)],
		[Player.Role.MF, Vector2i(1, 10)], [Player.Role.MF, Vector2i(3, 10)],
		[Player.Role.MF, Vector2i(5, 10)], [Player.Role.MF, Vector2i(7, 10)],
		[Player.Role.FW, Vector2i(3, 8)], [Player.Role.FW, Vector2i(5, 8)],
	]
	var formation_b: Array = [
		[Player.Role.GK, Vector2i(4, 0)],
		[Player.Role.DF, Vector2i(1, 2)], [Player.Role.DF, Vector2i(3, 2)],
		[Player.Role.DF, Vector2i(5, 2)], [Player.Role.DF, Vector2i(7, 2)],
		[Player.Role.MF, Vector2i(1, 4)], [Player.Role.MF, Vector2i(3, 4)],
		[Player.Role.MF, Vector2i(5, 4)], [Player.Role.MF, Vector2i(7, 4)],
		[Player.Role.FW, Vector2i(3, 6)], [Player.Role.FW, Vector2i(5, 6)],
	]
	for entry: Array in formation_a:
		players.append(Player.new(id, Board.Team.A, entry[0], Dice.roll_d10(), Dice.roll_d10(), entry[1]))
		id += 1
	for entry: Array in formation_b:
		players.append(Player.new(id, Board.Team.B, entry[0], Dice.roll_d10(), Dice.roll_d10(), entry[1]))
		id += 1

	# 세팅 예시: 첫 번째 선수 재굴림 1회 (전체 3회 가능, §4)
	players[0].reroll_abilities()

	# 경기 시작 — 중앙 킥오프 (§10): 공은 중앙 (4,7)
	tm.setup_match(players, Vector2i(4, 7))
	tm.start_turn()

	# ── 로직 스모크 테스트 ──
	var fw: Player = null
	for p: Player in players:
		if p.team == Board.Team.A and p.role == Player.Role.FW:
			fw = p
			break
	if fw != null:
		# 1) 드리블 판정 예시 — 인접 수비수 대상 (§6)
		var opponent: Player = _nearest_opponent(fw)
		if opponent != null:
			print("[드리블] ", Rules.try_dribble(tm.board, tm.ball, fw, opponent, tm.players))
		# 2) 패스 판정 예시 (§7)
		var mate: Player = _nearest_teammate(tm.players, fw)
		if mate != null:
			print("[패스] ", Rules.try_pass(tm.board, tm.ball, fw, mate, tm.players))

func _nearest_opponent(p: Player) -> Player:
	var best: Player = null
	var best_d: int = 99
	for q: Player in tm.players:
		if q.team != p.team and q.is_on_field():
			var d: int = tm.board.manhattan_like_distance(p.pos, q.pos)
			if d < best_d:
				best_d = d
				best = q
	return best

func _nearest_teammate(players: Array, p: Player) -> Player:
	var best: Player = null
	var best_d: int = 99
	for q: Player in players:
		if q != p and q.team == p.team and q.is_on_field():
			var d: int = tm.board.manhattan_like_distance(p.pos, q.pos)
			if d < best_d:
				best_d = d
				best = q
	return best
