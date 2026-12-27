class_name Route
## 算从一处走到另一处大概要多远，电脑靠它知道该先上哪层、从哪边下、要不要走传送门。
## 连接关系直接从 Arena 的平台推出来，改了场地一般不用改这里。

const HALF := Pose.BODY.x / 2   ## 半个身位
const CLIMB := 190.0            ## 一次能跳上的高度
const DROP := 220.0             ## 横着跳时最多往下落多少
const GATE_COST := 20.0

## _links[i] 是从第 i 块地面出发的路：[去哪块, 起点左界, 起点右界, 落点（INF 表示原地跳上去）, 代价]
static var _links: Array[Array] = []


static func length(from: Vector2, to: Vector2) -> float:
	if _links.is_empty():
		_build()
	return _search(_under(from), from.x, _under(to), to.x, 0, INF)


## 脚下最近的那块地面。点落在地面里面时（电脑估计对手的位置会有偏差），就算站在那块地面上。
static func _under(p: Vector2) -> int:
	var x := clampf(p.x, 0, Arena.SIZE.x)
	var best := -1
	for i in Arena.FLOORS.size():
		var r := Arena.FLOORS[i]
		if x + HALF > r.position.x and x - HALF < r.end.x and r.end.y > p.y:
			if best < 0 or r.position.y < Arena.FLOORS[best].position.y:
				best = i
	return best


static func _search(at: int, x: float, goal: int, goal_x: float, visited: int, limit: float) -> float:
	if at == goal:
		return _walk(at, x, goal_x)
	var best := limit
	for link: Array in _links[at]:
		if visited & (1 << link[0]):
			continue
		# 起点取最近的一处；能走传送门时，两端都试试
		var start := clampf(x, link[1], link[2])
		if _has_gate(at):
			for other: float in [link[1], link[2]]:
				if _walk(at, x, other) < _walk(at, x, start):
					start = other
		var cost: float = _walk(at, x, start) + link[4]
		if cost < best:
			var land: float = start if link[3] == INF else link[3]
			best = minf(best, cost + _search(link[0], land, goal, goal_x, visited | (1 << at), best - cost))
	return best


## 在同一块地面上从 a 走到 b，地面连着传送门时可以绕过去。
static func _walk(floor_index: int, a: float, b: float) -> float:
	var direct := absf(b - a)
	if _has_gate(floor_index):
		return minf(direct, maxf(Arena.SIZE.x - HALF * 2 - direct, 0) + GATE_COST)
	return direct


static func _has_gate(floor_index: int) -> bool:
	return Arena.FLOORS[floor_index] == Arena.GROUND


## 起跳后落到高出 rise 的地方，最多能跨过多宽的空隙。
static func _reach(rise: float) -> float:
	var top := Fighter.JUMP_SPEED * Fighter.JUMP_SPEED / (2 * Fighter.GRAVITY_UP)
	var air := Fighter.JUMP_SPEED / Fighter.GRAVITY_UP + sqrt(2 * maxf(top - rise, 0) / Fighter.GRAVITY_DOWN)
	return Fighter.RUN_SPEED * air - 10


static func _build() -> void:
	var floors := Arena.FLOORS
	for i in floors.size():
		var a := floors[i]
		var links := []
		for j in floors.size():
			var b := floors[j]
			var rise := a.position.y - b.position.y
			if i == j or rise > CLIMB or rise < -DROP:
				continue
			var gap := maxf(b.position.x - a.end.x, a.position.x - b.end.x)
			if gap > 0:
				if gap <= _reach(rise):                                            # 横着跳过去
					var to_right := b.position.x > a.end.x
					var out := a.end.x if to_right else a.position.x
					links.append([j, out, out, b.position.x if to_right else b.end.x, gap + 40.0])
			elif rise > 0 and b in Arena.LEDGES:                                   # 从薄平台下面跳上去
				var left := maxf(a.position.x, b.position.x) + HALF
				var right := minf(a.end.x, b.end.x) - HALF
				if left < right:
					links.append([j, left, right, INF, 120.0])
			elif rise > 0:                                                         # 从侧面跳上石头
				for side: Array in [[b.position.x - HALF, b.position.x + HALF], [b.end.x + HALF, b.end.x - HALF]]:
					if side[0] >= a.position.x and side[0] <= a.end.x:
						links.append([j, side[0], side[0], side[1], 60.0])
		for edge: float in [a.position.x - HALF - 1, a.end.x + HALF + 1]:         # 从两头走下去
			if edge > HALF and edge < Arena.SIZE.x - HALF:
				var j := _under(Vector2(edge, a.position.y + 2))
				if floors[j].position.y > a.position.y:
					links.append([j, edge, edge, edge, 50.0])
		_links.append(links)
