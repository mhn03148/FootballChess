extends Node

signal rolled(eye: int, is_sum: bool)  # UI 주사위 모션용 — 모든 굴림마다 발생

var last_eye: int = 0        # 마지막 굴린 눈 (UI 모션 연출용)
var last_is_sum: bool = false  # 마지막 굴림이 합계(슛 거리 등)인지
## 주사위 유틸리티 (d10 기반) — 규칙집 v1.2
## 모든 판정은 d10 한 번으로 해결한다.

## 기본 d10: 1~10
func roll_d10() -> int:
	var eye: int = randi_range(1, 10)
	last_eye = eye
	last_is_sum = false
	rolled.emit(eye, false)
	return eye

## 성공 범위가 [low, high] 구간인 판정.
## 예: 슛 수비 돌파 (수비 DEF+1) ~ 공격 ATK
func roll_in_range(low: int, high: int) -> bool:
	var eye: int = roll_d10()
	return eye >= low and eye <= high

## "눈 >= threshold" 판정 — 패스 차단 돌파 (d10 >= 수비수 DEF)
func roll_at_least(threshold: int) -> bool:
	return roll_d10() >= threshold

## "눈 <= cap" 판정 — 프리킥 거리(d10 <= ATK), 승부차기(d10 <= 키커 ATK), 골킥 경합
func roll_at_most(cap: int) -> bool:
	return roll_d10() <= cap

## n개의 d10을 굴려 합을 반환 — 슛 거리 주사위 (올림(ATK/2)개의 합)
func roll_sum(count: int) -> int:
	var total := 0
	for i: int in count:
		total += roll_d10()
	last_eye = total
	last_is_sum = true
	rolled.emit(total, true)  # 합계 — 슛 거리 등
	return total

## 프리킥 거리 주사위: d10 <= ATK 이 나올 때까지 재굴림 (ATK보다 높은 눈이면 다시 굴림)
func roll_free_kick_distance(kicker_atk: int) -> int:
	var eye: int = roll_d10()
	while eye > kicker_atk:
		eye = roll_d10()
	return eye
