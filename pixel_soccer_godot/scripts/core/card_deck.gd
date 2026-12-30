class_name CardDeck
extends RefCounted
## 특별 카드 덱 — 규칙집 v1.2 §11
## 총 24장: 체력×10 · 중거리 슛×4 · 티키 타카×4 · 고통의 벽×4 · 멀티 풋볼×2
## 운용: 턴 시작 1장 드로우, 손패 최대 3장, 턴당 1장 사용, 같은 종류 경기당 1회

enum CardType {
	STAMINA,        # 체력 — 추가 이동 1회 (아무 선수 1명 1칸 추가 이동) — 확정(A안)
	LONG_SHOT,      # 중거리 슛 — 이번 턴 슛의 거리 주사위 2개 추가
	TIKI_TAKA,      # 티키 타카 — 이번 턴 패스 2회까지
	WALL_OF_PAIN,   # 고통의 벽 — 2턴간 자기 팀 전 선수 수비력 +2
	TOTAL_FOOTBALL, # 멀티 풋볼 — 이번 턴 모든 선수 이동 가능 (경기당 1회)
}

const CARD_NAMES := {
	CardType.STAMINA: "체력",
	CardType.LONG_SHOT: "중거리 슛",
	CardType.TIKI_TAKA: "티키 타카",
	CardType.WALL_OF_PAIN: "고통의 벽",
	CardType.TOTAL_FOOTBALL: "멀티 풋볼",
}

func card_name(type: int) -> String:
	return CARD_NAMES.get(type, "??")

func first_card(team: int) -> int:
	## 손에 있는 첫 번째 카드 타입 (없으면 -1)
	return hands[team][0] if not hands[team].is_empty() else -1

const DECK_COMPOSITION := {
	CardType.STAMINA: 10,
	CardType.LONG_SHOT: 4,
	CardType.TIKI_TAKA: 4,
	CardType.WALL_OF_PAIN: 4,
	CardType.TOTAL_FOOTBALL: 2,
}

const HAND_LIMIT := 3

var draw_pile: Array[int] = []
var hands: Dictionary = { Board.Team.A: [], Board.Team.B: [] }
var used_types: Dictionary = { Board.Team.A: {}, Board.Team.B: {} }   # 경기당 1회 기록

func _init() -> void:
	for type: int in DECK_COMPOSITION:
		for i: int in DECK_COMPOSITION[type]:
			draw_pile.append(type)
	draw_pile.shuffle()

## 턴 시작 드로우 — 손패 3장 미만일 때만
func draw_for(team: int) -> void:
	if hands[team].size() < HAND_LIMIT and not draw_pile.is_empty():
		hands[team].append(draw_pile.pop_back())

func hand_of(team: int) -> Array:
	return hands[team]

## 카드 사용 — 같은 종류 경기당 1회 검사
func play(team: int, type: int) -> Dictionary:
	if used_types[team].has(type):
		return { "ok": false, "reason": "already_used_this_match" }
	if not hands[team].has(type):
		return { "ok": false, "reason": "not_in_hand" }
	hands[team].erase(type)
	used_types[team][type] = true
	return { "ok": true, "card": type }

## 체력 카드: 추가 이동 1회 — 아무 선수 1명 1칸 추가 이동 (턴당 1장 효과, §11 A안)
## → 턴 머신에서 사용 시 moves_left += 1 로 처리
func stamina_grants_extra_move() -> bool:
	return true
