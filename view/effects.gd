extends Node2D
## 飞着的手里剑，以及墨点、烟、火星这些一闪而过的东西。

const STEEL := Color("15121c")
const GATE := Color("7b3ff2")

var duel: Duel
var _bits: Array[Dictionary] = []
var _streaks: Array[Dictionary] = []   ## 瞬移时从起点连到终点的线
var _clock := 0.0
var _flash := 0.0   ## 刚有东西穿过传送门，门会亮一下


func tick() -> void:
	_clock += 1.0 / 60.0
	_flash = move_toward(_flash, 0.0, 0.05)
	for b in _bits:
		b.life -= 1.0 / 60.0
		b.pos += b.vel / 60.0
		b.vel = b.vel * 0.95 + Vector2(0, b.weight)
	_bits.assign(_bits.filter(func(b: Dictionary) -> bool: return b.life > 0))
	for l in _streaks:
		l.life -= 0.07
	_streaks.assign(_streaks.filter(func(l: Dictionary) -> bool: return l.life > 0))
	queue_redraw()


func on_event(e: Array, team_color: Color) -> void:
	var at: Vector2 = e[1]
	match e[0]:
		"death":
			_burst(at - Vector2(0, 28), 34, NinjaView.INK, 420, 14, 0.9)
			_burst(at - Vector2(0, 34), 16, team_color, 340, 9, 0.9)
		"ghost_cut":
			_burst(at - Vector2(0, 28), 18, Color(NinjaView.INK, 0.4), 240, 0, 0.6)
			_burst(at - Vector2(0, 34), 8, Color(team_color, 0.6), 200, 2, 0.6)
		"blink":
			var strength := 0.4 if e[4] else 1.0
			var from: Vector2 = e[5]
			_streaks.append({a = from - Vector2(0, 28), b = at - Vector2(0, 28), color = Color(team_color, strength), life = 1.0})
			_burst(from - Vector2(0, 28), 14, Color(NinjaView.INK, 0.6 * strength), 170, -3, 0.45)
			_burst(at - Vector2(0, 28), 12, Color(team_color, strength), 240, 0, 0.4)
		"warp":
			_flash = 1.0
			_burst(at, 10, Color(GATE, 0.8), 260, 0, 0.45)
			_burst(Vector2(Arena.SIZE.x - at.x, at.y), 10, Color(GATE, 0.8), 260, 0, 0.45)
		"clink":
			_burst(at, 6, Color.WHITE, 200, 6, 0.25)


func _burst(at: Vector2, n: int, c: Color, speed: float, weight: float, life: float) -> void:
	for i in n:
		_bits.append({
			pos = at + Vector2(randf_range(-8, 8), randf_range(-18, 18)),
			vel = Vector2.from_angle(randf() * TAU) * speed * randf_range(0.2, 1.0),
			weight = weight, color = c, size = randf_range(2.0, 6.5),
			life = life * randf_range(0.5, 1.0), full = life,
		})


func _draw() -> void:
	_gate(0.0)
	_gate(Arena.SIZE.x)
	for l in _streaks:
		draw_line(l.a, l.b, Color(l.color, l.color.a * l.life * 0.8), 7.0 * l.life, true)
	for b in _bits:
		draw_circle(b.pos, b.size * clampf(b.life / b.full * 1.6, 0.0, 1.0), b.color, true, -1, true)
	for s in duel.shurikens:
		_star(s)


## 传送门：半个椭圆嵌在墙里，光圈不停往里收。
func _gate(x: float) -> void:
	var tall := (Arena.GATE_BOTTOM - Arena.GATE_TOP) / 2
	draw_set_transform(Vector2(x, Arena.GATE_BOTTOM - tall), 0, Vector2(0.62 + 0.12 * _flash, 1))
	draw_circle(Vector2.ZERO, tall + 5, Color(GATE, 0.25 + 0.3 * _flash), true, -1, true)
	draw_circle(Vector2.ZERO, tall - 1, Color(GATE, 0.75), true, -1, true)
	for i in 3:
		var k := fposmod(_clock * 0.7 + i / 3.0, 1.0)
		draw_arc(Vector2.ZERO, tall * (1 - k), 0, TAU, 32, Color(1, 0.9, 1, 0.75 * k), 2.5, true)
	draw_circle(Vector2.ZERO, tall * (0.22 + 0.5 * _flash), Color(1, 0.95, 1, 0.9), true, -1, true)
	draw_set_transform(Vector2.ZERO)


func _star(s: Shuriken) -> void:
	var alpha := 0.5 if s.from_ghost else 1.0
	var color: Color = Main.TEAM_COLORS[s.team]
	draw_line(s.pos - Vector2(46 * s.dir, 0), s.pos, Color(color, 0.55 * alpha), 3.0, true)
	draw_colored_polygon(star_points(s.pos, 11.0, s.pos.x * 0.06), Color(STEEL, alpha))
	draw_circle(s.pos, 2.5, Color(color, alpha), true, -1, true)


static func star_points(at: Vector2, r: float, spin: float) -> PackedVector2Array:
	var pts: PackedVector2Array = []
	for i in 8:
		pts.append(at + Vector2.from_angle(spin + i * PI / 4) * (r if i % 2 == 0 else r * 0.38))
	return pts
