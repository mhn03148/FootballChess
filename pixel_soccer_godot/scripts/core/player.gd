class_name Player
extends RefCounted
## 선수(말) 데이터 — 규칙집 v1.2 §3, §4
## 능력치: 공격력(ATK), 수비력(DEF), 각 1~10, 세팅 시 d10으로 굴림

enum Role { GK, DF, MF, FW }

var id: int
var team: int                  # Board.Team
var role: int                  # Player.Role
var atk: int                   # 공격력 1~10
var def_: int                  # 수비력 1~10 ("def"는 GDScript 예약어라 def_ 사용)
var pos: Vector2i              # 그리드 좌표
var home_pos: Vector2i = Vector2i(-1, -1)  # 포메이션 원래 자리 (골 후 복귀용 — v0.8.0)
var moved_this_turn: bool = false  # 이번 턴 이동 여부 — 선수당 이동 기회 1회 (v0.8.17)
var yellow_cards: int = 0      # 옐로 2장 = 레드 (§9)
var tackle_fail_streak: int = 0  # 연속 태클 실패 횟수 — 2회 연속 실패 시 옐로카드 (v0.8.131)
var sent_off: bool = false     # 퇴장 시 보드에서 제거, 교체 없음
var number: int = 0            # 등번호 (v0.8.130)
var pname: String = ""         # 선수 애칭 (v0.8.130)
var sprite_variant: String = "" # v0.8.181: 팀 세팅에서 무작위로 배정한 스프라이트 변형 (p1~p10, 비면 등번호 기준)
var atk_bonus: int = 0         # v0.8.159: 능력 카드로 오른 공격력 (atk 에 이미 포함, 표시용)
var def_bonus: int = 0         # v0.8.159: 능력 카드로 오른 수비력 (def_ 에 이미 포함, 표시용)

func _init(p_id: int, p_team: int, p_role: int, p_atk: int, p_def: int, p_pos: Vector2i) -> void:
	id = p_id
	team = p_team
	role = p_role
	atk = p_atk
	def_ = p_def
	pos = p_pos

func is_goalkeeper() -> bool:
	return role == Role.GK

func is_on_field() -> bool:
	return not sent_off

## 세팅 단계 재굴림 — 경기 전체를 통틀어 3회 (§4)
func reroll_abilities() -> void:
	atk = Dice.roll_d10()
	def_ = Dice.roll_d10()

## 통합 능력치 합 — 골킥 경합 굴림 권 결정 (§10)
func ability_sum() -> int:
	return atk + def_

func role_short() -> String:
	return { Role.GK: "GK", Role.DF: "DF", Role.MF: "MF", Role.FW: "FW" }[role]

## 화면용 이름 — "9번 로키" (v0.8.130, 애칭 없으면 기본 표기)
func display_name() -> String:
	if pname == "":
		return "%s(ATK%d/DEF%d)" % [role_short(), atk, def_]
	return "%d번 %s" % [number, pname]

## 포메이션 배치용 표기 (디버그/UI)
func label() -> String:
	if pname == "":
		return "%s(ATK%d/DEF%d)" % [role_short(), atk, def_]
	return "%s(%s)" % [display_name(), role_short()]
