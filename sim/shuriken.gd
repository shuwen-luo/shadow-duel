class_name Shuriken

const SPEED := 880.0
const HALF := 7.0

var team: int
var from_ghost: bool
var pos: Vector2
var dir: int
var alive := true
var warped := false   ## 已经穿过一次传送门；只能穿一次，不会一直绕圈


func _init(of_team: int, ghost: bool, at: Vector2, facing: int) -> void:
	team = of_team
	from_ghost = ghost
	pos = at
	dir = facing


## 往前飞一帧，返回这一帧扫过的区域，飞得快也不会穿过人。
func fly() -> Rect2:
	var from := pos.x
	pos.x += SPEED * dir / 60.0
	var area := Rect2(minf(from, pos.x) - HALF, pos.y - HALF, absf(pos.x - from) + HALF * 2, HALF * 2)
	if (pos.x < 0 or pos.x > Arena.SIZE.x) and not warped and Arena.fits_gate(area):
		warped = true
		pos.x = Arena.SIZE.x if pos.x < 0 else 0.0
	return area


func out() -> bool:
	return pos.x < -20 or pos.x > Arena.SIZE.x + 20
