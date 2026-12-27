class_name Arena
## 场地：一屏大小，左右对称，各有上、中、下三层。单位是像素。
##
## 正中三块石头各挡住一层的直线，站着平扔手里剑打不到对面。
## 石头之间留了两个缺口，跳起来能从缺口扔过去，人也能钻。
## 左右墙根各有一扇传送门，互相连通。

const SIZE := Vector2(1280, 720)

const GROUND := Rect2(0, 640, 1280, 80)
const STEP := Rect2(590, 570, 100, 70)      ## 地上的石墩，挡下层
const ROCK := Rect2(570, 390, 140, 60)      ## 悬空的石台，挡中层，上面能站人
const SIGN := Rect2(604, 0, 72, 280)        ## 从顶上垂下来的石碑，挡上层

## 实心的东西，四面都挡人。
const SOLIDS: Array[Rect2] = [GROUND, STEP, ROCK, SIGN]

## 薄平台，只从上面挡人，可以从下面跳上来。前两块是中层，后两块是上层。
const LEDGES: Array[Rect2] = [
	Rect2(130, 470, 300, 16),
	Rect2(850, 470, 300, 16),
	Rect2(60, 300, 270, 16),
	Rect2(950, 300, 270, 16),
]

## 所有能站的地方。
const FLOORS: Array[Rect2] = [GROUND, STEP, ROCK, LEDGES[0], LEDGES[1], LEDGES[2], LEDGES[3]]

## 传送门的上下沿。门开在左右两边的墙上，从一边进去就从另一边出来，方向和速度不变。
const GATE_TOP := 556.0
const GATE_BOTTOM := 640.0

const TIER_NAMES: Array[String] = ["上层", "中层", "下层"]
const SPAWNS: Array[Vector2] = [Vector2(195, 300), Vector2(280, 470), Vector2(330, 640)]


## 第 round_index 局（从 0 数）的出场层：0 上，1 中，2 下，轮着来。
static func tier_of(round_index: int) -> int:
	return round_index % 3


## 出场点，指脚底中心。team 0 固定在左，1 固定在右。
static func spawn(team: int, round_index: int) -> Vector2:
	var at := SPAWNS[tier_of(round_index)]
	return at if team == 0 else Vector2(SIZE.x - at.x, at.y)


## 这块东西的高度正对着传送门，碰到屏幕边就会穿过去。
static func fits_gate(area: Rect2) -> bool:
	return area.position.y >= GATE_TOP and area.end.y <= GATE_BOTTOM


## 手里剑碰到任何地形都会停。
static func blocks(area: Rect2) -> bool:
	for r in SOLIDS:
		if r.intersects(area):
			return true
	for r in LEDGES:
		if r.intersects(area):
			return true
	return false
