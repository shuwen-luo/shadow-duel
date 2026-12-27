extends Node2D
## 比分、时间、手里剑和冲刺冷却，还有每局开头结尾的大字。

const FONT := preload("res://fonts/ui_font.otf")
const INK := Color("2a1a26")
const EMPTY := Color(0.16, 0.1, 0.15, 0.22)
const KEYS := [
	[["A", "D"], "跑", ["W"], "跳", ["J"], "砍", ["I"], "手里剑", ["H"], "冲刺", ["S"], "瞬移"],
	[["←", "→"], "跑", ["↑"], "跳", [","], "砍", ["."], "手里剑", ["/"], "冲刺", ["↓"], "瞬移"],
]
const PAPER := Color(1, 0.93, 0.82)
const NAMES: Array[String] = ["红方", "蓝方"]

var duel: Duel
var bot: Bot = null


func _draw() -> void:
	for team in 2:
		_side(team)
	var left := duel.seconds_left()
	var hurry := left <= 5 and duel.phase == Duel.Phase.FIGHT
	_text(str(left), Vector2(640, 62), 44, Color("ff7a66") if hurry else PAPER)   # 时间刻在石碑上
	_text("第%d局" % (duel.round_index + 1), Vector2(640, 90), 16, Color(PAPER, 0.75))
	_keys(KEYS[0], 260, duel.ghost_of(0) != null)
	var next := 0
	if bot:
		next = bot.level + 1
		_text("电脑 · " + Bot.LEVELS[bot.level].name, Vector2(1020, 679), 24, PAPER)
	else:
		_keys(KEYS[1], 1020, duel.ghost_of(1) != null)
	_keys([["P"], "换%s电脑" % Bot.LEVELS[next].name if next < Bot.LEVELS.size() else "换双人"], 640)
	_banner()


func _side(team: int) -> void:
	var color: Color = Main.TEAM_COLORS[team]
	var edge := 28.0 if team == 0 else 1252.0
	var way := 1.0 if team == 0 else -1.0
	for i in Duel.WINS_NEEDED:
		var at := Vector2(edge + way * (12 + i * 32), 36)
		draw_circle(at, 11, color if i < duel.score[team] else EMPTY, true, -1, true)
	var f := duel.fighters[team]
	for i in Fighter.SHURIKENS:
		var pts: PackedVector2Array = Main.Effects.star_points(Vector2(edge + way * (12 + i * 28), 74), 11, 0.3)
		draw_colored_polygon(pts, INK if i < f.ammo else EMPTY)
	var dash := 0.0 if f.pose.act == Pose.Act.DASH else 1.0 - float(f.dash_wait) / Fighter.DASH_COOLDOWN
	_cooldown("冲刺", edge + way * 72, 66, way, dash, color)
	if duel.ghost_of(team):
		_cooldown("瞬移", edge + way * 72, 84, way, 1.0 - float(f.blink_wait) / Fighter.BLINK_COOLDOWN, color)
	else:
		_cooldown("第2局起可用" if duel.round_index == 0 else "影子没了", edge + way * 72, 84, way, 0.0, color)


## 一条冷却条，满了才变成队伍的颜色，名字写在靠场内那头。
func _cooldown(title: String, x: float, y: float, way: float, ready: float, color: Color) -> void:
	_bar(x, y, way, 80, EMPTY)
	_bar(x, y, way, 80 * ready, color if ready >= 1.0 else Color(INK, 0.6))
	_text(title, Vector2(x + way * (88 + _width(title, 13) / 2), y + 9), 13, Color(INK, 0.8))


## 一排键帽加说明，整排以 center_x 居中。can_blink 为假时，最后一项（瞬移）变暗。
func _keys(row: Array, center_x: float, can_blink := true) -> void:
	const GAP := 13.0
	var width := -GAP
	for part: Variant in row:
		if part is String:
			width += _width(part, 16) + 2 + GAP
		else:
			for cap: String in part:
				width += _cap_width(cap) + 3
	var x := center_x - width / 2
	for i in row.size():
		var part: Variant = row[i]
		var shown := 1.0 if can_blink or i < row.size() - 2 else 0.25
		if part is String:
			var w := _width(part, 16)
			_text(part, Vector2(x + 2 + w / 2, 677), 16, Color(PAPER, 0.85 * shown))
			x += w + 2 + GAP
			continue
		for cap: String in part:
			draw_rect(Rect2(x, 658, _cap_width(cap), 25), Color(PAPER, shown))
			_text(cap, Vector2(x + _cap_width(cap) / 2, 677), 24 if cap in [",", "."] else 16, INK)
			x += _cap_width(cap) + 3


func _cap_width(cap: String) -> float:
	return maxf(25, _width(cap, 16) + 12)


func _bar(x: float, y: float, way: float, w: float, c: Color) -> void:
	draw_rect(Rect2(x if way > 0 else x - w, y, w, 8), c)


func _banner() -> void:
	if duel.phase != Duel.Phase.FIGHT:
		draw_rect(Rect2(400, 236, 480, 166), Color(PAPER, 0.93))
	match duel.phase:
		Duel.Phase.READY:
			_big(Arena.TIER_NAMES[duel.tier], INK)
			if duel.round_index == 0:
				_small("先赢 %d 局获胜    两边的紫门相通" % Duel.WINS_NEEDED)
		Duel.Phase.PAUSE:
			if duel.last_winner < 0:
				_big("平局", INK)
				_small(duel.last_reason)
			else:
				_big(NAMES[duel.last_winner] + "赢一局", Main.TEAM_COLORS[duel.last_winner])
		Duel.Phase.OVER:
			_big(NAMES[duel.last_winner] + "获胜", Main.TEAM_COLORS[duel.last_winner])
			_small("按回车再来一场")


func _big(s: String, c: Color) -> void:
	_text(s, Vector2(640, 330), 76, c)


func _small(s: String) -> void:
	_text(s, Vector2(640, 378), 26, INK)


## 居中写一行字，at 是这行底边的中点。
func _text(s: String, at: Vector2, size: int, c: Color) -> void:
	draw_string(FONT, at - Vector2(_width(s, size) / 2, 0), s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, c)


func _width(s: String, size: int) -> float:
	return FONT.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
