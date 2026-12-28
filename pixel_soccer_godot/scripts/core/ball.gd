class_name Ball
extends RefCounted
## 공 데이터 — 규칙집 v1.2
## 소유자가 있으면 pos는 소유자의 칸을 따라간다. 소유 없는 상태(거리 부족 슛 등)는 자유 공.

var pos: Vector2i                 # 공이 놓인 칸 (소유자가 있으면 소유자 pos와 동일)
var owner: Player = null          # 소유 선수 (null = 자유 공)

func _init(p_pos: Vector2i) -> void:
	pos = p_pos

func with_owner(p: Player) -> void:
	owner = p
	if p != null:
		pos = p.pos

func set_free(p_pos: Vector2i) -> void:
	owner = null
	pos = p_pos

func is_free() -> bool:
	return owner == null
