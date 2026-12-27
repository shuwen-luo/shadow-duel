extends Node2D
## 背景和平台，只画一次。天色要亮，黑色忍者才看得清。

const SKY_TOP := Color("e58f62")
const SKY_LOW := Color("fbe3b4")
const SUN := Color("fff3d2")
const HILLS: Array[Color] = [Color("e9b48a"), Color("d9a083"), Color("c58b78")]
const WOOD := Color("4d3040")
const WOOD_EDGE := Color("7d5154")


func _draw() -> void:
	var s := Arena.SIZE
	const M := 30.0   # 四周多画一圈，震屏时不露边
	draw_polygon(
		[Vector2(-M, -M), Vector2(s.x + M, -M), s + Vector2(M, M), Vector2(-M, s.y + M)],
		[SKY_TOP, SKY_TOP, SKY_LOW, SKY_LOW])
	for i in 4:
		draw_circle(Vector2(640, 330), 235 - i * 22, Color(SUN, 0.16 if i < 3 else 1.0), true, -1, true)
	_hill(HILLS[0], 470, 46, 0.0062, 1.0)
	_hill(HILLS[1], 535, 38, 0.0088, 3.1)
	_hill(HILLS[2], 600, 22, 0.0125, 0.4)

	for r in Arena.LEDGES:
		# 支撑柱，说明这块平台是搭起来的
		for x: float in [r.position.x + 40, r.end.x - 40]:
			draw_rect(Rect2(x - 4, r.end.y, 8, _floor_below(x, r.end.y) - r.end.y), Color(WOOD, 0.22))
		_block(r)
	_block(Arena.GROUND.grow_individual(M, 0, M, M))
	_block(Arena.STEP)
	_block(Arena.ROCK)
	draw_rect(Arena.SIGN.grow_side(SIDE_TOP, M), WOOD)
	draw_rect(Arena.SIGN.grow_side(SIDE_TOP, M).grow(-6), WOOD_EDGE, false, 2)


func _block(r: Rect2) -> void:
	draw_rect(r, WOOD)
	draw_rect(Rect2(r.position, Vector2(r.size.x, 4)), WOOD_EDGE)


func _floor_below(x: float, y: float) -> float:
	var best := Arena.SIZE.y
	for r in Arena.FLOORS:
		if x > r.position.x and x < r.end.x and r.position.y > y:
			best = minf(best, r.position.y)
	return best


func _hill(c: Color, base: float, height: float, freq: float, shift: float) -> void:
	var pts: PackedVector2Array = [Vector2(-40, Arena.SIZE.y)]
	for x in range(-40, int(Arena.SIZE.x) + 41, 20):
		pts.append(Vector2(x, base - height * (sin(x * freq + shift) + 0.45 * sin(x * freq * 2.7 + shift * 2))))
	pts.append(Arena.SIZE + Vector2(40, 0))
	draw_colored_polygon(pts, c)
