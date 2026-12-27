class_name NinjaView
extends CanvasGroup
## 画一个忍者。只看 Pose 画，真人和影子用同一套代码。
## 用 CanvasGroup 是为了影子整体半透明，手脚重叠的地方不会变深。

const INK := Color("15121c")
const GHOST_ALPHA := 0.5
const SCARF_LINKS := 9
const SCARF_GAP := 7.0

var pose := Pose.new()
var scarf_color := Color.WHITE

var _brush := Node2D.new()
var _scarf: PackedVector2Array = []
var _stride := 0.0
var _last := Vector2.ZERO
var _clock := 0.0


func _init(color: Color, is_ghost: bool, start: Pose) -> void:
	scarf_color = color
	pose = start
	_last = start.pos
	self_modulate.a = GHOST_ALPHA if is_ghost else 1.0
	fit_margin = 60
	add_child(_brush)
	_brush.draw.connect(_paint)
	for i in SCARF_LINKS:
		_scarf.append(_neck() - Vector2(i * SCARF_GAP * pose.facing, 0))


## 每个物理帧调用一次。
func follow(p: Pose) -> void:
	pose = p
	_clock += 1.0 / 60.0
	var moved := pose.pos - _last
	_last = pose.pos
	if absf(moved.x) > Arena.SIZE.x / 2:   # 穿过传送门：围巾跟着整条过去
		for i in SCARF_LINKS:
			_scarf[i].x += moved.x
		moved.x = 0
	_stride += absf(moved.x) / 21.0
	_blow_scarf()
	_brush.queue_redraw()


func _neck() -> Vector2:
	return pose.pos + Vector2(_lean() * 0.8, -39 + _crouch())


func _lean() -> float:
	match pose.act:
		Pose.Act.RUN: return 6.0 * pose.facing
		Pose.Act.DASH: return 15.0 * pose.facing
		Pose.Act.SLASH: return 7.0 * pose.facing
		Pose.Act.AIR: return 3.0 * pose.facing
	return 1.5 * pose.facing


func _crouch() -> float:
	match pose.act:
		Pose.Act.DASH: return 10.0
		Pose.Act.RUN: return 3.0 + 1.5 * sin(_stride * 2.0)
		Pose.Act.IDLE: return 2.0 + 1.0 * sin(_clock * 3.0)
	return 2.0


func _blow_scarf() -> void:
	_scarf[0] = _neck()
	for i in range(1, SCARF_LINKS):
		var k := float(i) / SCARF_LINKS
		var p := _scarf[i]
		p += Vector2(-1.5 * pose.facing, 0.9 + 1.5 * sin(_clock * 7.0 - i * 0.9) * k)
		_scarf[i] = _scarf[i - 1] + (p - _scarf[i - 1]).normalized() * SCARF_GAP


func _paint() -> void:
	var f := float(pose.facing)
	var neck := _neck()
	var hip := pose.pos + Vector2(-_lean() * 0.25, -22 + _crouch())

	# 腿
	var feet := _feet()
	for foot in feet:
		var knee: Vector2 = (hip + foot) / 2 + Vector2(5.0 * f, -1)
		_limb([hip, knee, foot], 7.0, 5.0)
		_brush.draw_line(foot, foot + Vector2(6 * f, 0), INK, 4.0)

	# 身体
	var side := (neck - hip).normalized().orthogonal()
	_brush.draw_colored_polygon([neck + side * 8, neck - side * 8, hip - side * 5.5, hip + side * 5.5], INK)
	_brush.draw_circle(hip, 5.5, INK, true, -1, true)

	# 头和头巾结
	var head := neck + Vector2(2.0 * f, -8)
	_brush.draw_circle(head, 8.5, INK, true, -1, true)
	_brush.draw_colored_polygon([head + Vector2(-5 * f, -5), head + Vector2(-15 * f, -8 + 2 * sin(_clock * 9)), head + Vector2(-7 * f, 1)], INK)

	_arms_and_sword(neck + Vector2(0, 4), f)
	_paint_scarf(neck, f)


func _feet() -> Array[Vector2]:
	var p := pose.pos
	var f := float(pose.facing)
	if pose.act == Pose.Act.DASH:
		return [p + Vector2(16 * f, -3), p + Vector2(-22 * f, -4)]
	if not pose.grounded:
		return [p + Vector2(9 * f, -10), p + Vector2(-10 * f, -3)]
	if pose.act == Pose.Act.RUN:
		var a := _stride
		return [
			p + Vector2(15 * sin(a), -maxf(0, cos(a)) * 9),
			p + Vector2(-15 * sin(a), -maxf(0, -cos(a)) * 9),
		]
	if pose.act == Pose.Act.SLASH:
		return [p + Vector2(15 * f, 0), p + Vector2(-13 * f, 0)]
	return [p + Vector2(7 * f, 0), p + Vector2(-8 * f, 0)]


func _arms_and_sword(shoulder: Vector2, f: float) -> void:
	var hand: Vector2
	var blade_angle: float   # 朝右时的角度，0 是正前方，负数朝上
	match pose.act:
		Pose.Act.SLASH:
			var k := clampf(pose.t / 4.0, 0.0, 1.0)
			var swing := lerpf(-2.3, 0.75, k * k * (3 - 2 * k))
			hand = shoulder + Vector2(cos(swing) * f, sin(swing)) * 17
			blade_angle = swing
		Pose.Act.THROW:
			var reach := 18.0 if pose.t >= Pose.THROW_AT else -10.0
			hand = shoulder + Vector2(reach * f, -2)
			_limb([shoulder, hand], 6.0, 4.5)
			_sheathed_sword(shoulder, f)
			return
		Pose.Act.DASH:
			hand = shoulder + Vector2(-14 * f, 7)
			blade_angle = PI - 0.15
		_:
			var sway := sin(_stride) * 6.0 if pose.act == Pose.Act.RUN else 0.0
			_limb([shoulder, shoulder + Vector2((-3 + sway) * f, 9), shoulder + Vector2((6 + sway) * f, 14)], 6.0, 4.5)
			_sheathed_sword(shoulder, f)
			return
	_limb([shoulder, hand], 6.0, 4.5)
	var tip := hand + Vector2(cos(blade_angle) * f, sin(blade_angle)) * 40
	_brush.draw_line(hand, tip, INK, 3.0, true)
	if pose.act == Pose.Act.SLASH and pose.t >= Pose.SLASH_FROM - 1 and pose.t <= Pose.SLASH_TO + 2:
		_slash_arc(shoulder, f)


func _sheathed_sword(shoulder: Vector2, f: float) -> void:
	_brush.draw_line(shoulder + Vector2(9 * f, -15), shoulder + Vector2(-17 * f, 17), INK, 3.5, true)


## 白色刀光，大小和判定范围一致。
func _slash_arc(center: Vector2, f: float) -> void:
	var fade := 1.0 - clampf((pose.t - Pose.SLASH_TO + 1) / 4.0, 0.0, 1.0)
	var head_k := clampf(pose.t / 4.0, 0.0, 1.0)
	var outer: PackedVector2Array = []
	var inner: PackedVector2Array = []
	for i in 15:
		var k := i / 14.0
		var a := lerpf(-1.9, lerpf(-1.9, 0.75, head_k), k)
		var dir := Vector2(cos(a) * f, sin(a))
		outer.append(center + dir * 65)
		inner.append(center + dir * (65 - 26 * fade * sin(k * k * PI * 0.8)))
	inner.reverse()
	var white: PackedColorArray = [Color.WHITE, Color.WHITE, Color.WHITE, Color.WHITE]
	for i in 14:
		var quad: PackedVector2Array = [outer[i], outer[i + 1], inner[13 - i], inner[14 - i]]
		_brush.draw_primitive(quad, white, PackedVector2Array())


func _limb(points: PackedVector2Array, from_w: float, to_w: float) -> void:
	for i in points.size() - 1:
		var w := lerpf(from_w, to_w, float(i) / maxf(points.size() - 1, 1))
		_brush.draw_line(points[i], points[i + 1], INK, w, true)
		_brush.draw_circle(points[i + 1], w / 2, INK, true, -1, true)


func _paint_scarf(neck: Vector2, f: float) -> void:
	_brush.draw_line(neck + Vector2(-7 * f, 0), neck + Vector2(8 * f, -1), scarf_color, 7.0, true)
	for i in SCARF_LINKS - 1:
		var w := lerpf(9.0, 4.0, float(i) / SCARF_LINKS)
		var c := scarf_color.darkened(0.12 * (0.5 + 0.5 * sin(_clock * 7.0 - i * 0.9)))
		_brush.draw_line(_scarf[i], _scarf[i + 1], c, w, true)
		_brush.draw_circle(_scarf[i + 1], w / 2, c, true, -1, true)
