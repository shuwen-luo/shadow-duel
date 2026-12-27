class_name Bot
## 电脑玩家。和真人一样只交出按键（FighterInput），不改规则，也不直接动位置。
##
## 做法：把十几种打法各往后推演半秒多，挑结果最好的一种，每隔几帧重挑一次。
## 它看到的对手和对手刚扔的手里剑都晚 react 帧，相当于人的反应时间。
## 影子的动作它提前知道，因为上一局两边都看过。

## 三档强弱：
## react 反应时间（帧）；rethink 每隔几帧重新想一次；misjudge 看错距离最多多少像素；
## rest 出招后至少、至多歇几帧才再出招；bold 主动逼近的时间占几成；wobble 打分的随机误差；
## late 决定瞬移后最多晚几帧才按下去；slip 该瞬移时有多大机会想不起来。
const LEVELS: Array[Dictionary] = [
	{name = "简单", react = 26, rethink = 9, misjudge = 55.0, rest = [45, 100], bold = 0.5, wobble = 45.0, late = 14, slip = 0.75},
	{name = "普通", react = 19, rethink = 7, misjudge = 32.0, rest = [20, 55], bold = 0.62, wobble = 28.0, late = 8, slip = 0.5},
	{name = "困难", react = 14, rethink = 5, misjudge = 12.0, rest = [4, 16], bold = 0.72, wobble = 16.0, late = 3, slip = 0.2},
]
const LOOK := 34         ## 往后推演几帧
const LOOK_AIR := 70     ## 人在空中就推演到落地，最多这么多帧

var team: int
var level: int

var _rng := RandomNumberGenerator.new()
var _memory: Array[Pose] = []     ## 这一局里对手每一帧的样子
var _first_seen := {}             ## 每枚手里剑是第几帧出现的
var _plan := Plan.new()
var _plan_t := 0
var _skill: Dictionary
var _gap := 0.0                   ## 这会儿想和对手保持多远
var _gap_left := 0
var _misjudge := 0.0              ## 这会儿把对手看偏了多少
var _rest := 0                    ## 还要歇几帧才能出招

# 每次重新想之前算好，各种打法共用
var _me: Fighter
var _eager := 0.0                 ## 多想靠近对手，一局拖得越久越急
var _haven: Pose                  ## 自己影子的位置，想不起来或不能瞬移时为空
var _foe: Array[Pose] = []        ## 估计对手接下来每一帧的样子
var _danger: Array[Array] = []    ## 接下来每一帧，碰到就死的区域
var _shades: Array[Array] = []    ## 接下来每一帧，对方影子的身体


## 一种打法：往哪边走，第几帧跳，第几帧出什么招。
class Plan:
	var move := 0
	var jump_at := -1
	var act := ""
	var act_at := 0

	func _init(m := 0, jump := -1, a := "", at := 0) -> void:
		move = m
		jump_at = jump
		act = a
		act_at = at

	func input(k: int) -> FighterInput:
		var i := FighterInput.new()
		i.move = move
		i.jump = k == jump_at
		i.jump_held = jump_at >= 0 and k >= jump_at
		if act != "" and k == act_at:
			i.set(act, true)
		return i


func _init(of_team: int, of_level: int, seed_value := -1) -> void:
	team = of_team
	level = of_level
	_skill = LEVELS[level]
	if seed_value >= 0:
		_rng.seed = seed_value


## 每个物理帧在 Duel.step() 之前调用一次。
func think(duel: Duel) -> FighterInput:
	if duel.phase != Duel.Phase.FIGHT:
		return FighterInput.new()
	if duel.frame == 0:
		_memory.clear()
		_first_seen.clear()
		_gap_left = 0
		_plan_t = _skill.rethink
		_rest = 0
	_memory.append(duel.fighters[1 - team].pose.copy())
	for s in duel.shurikens:
		if not _first_seen.has(s):
			_first_seen[s] = duel.frame

	_gap_left -= 1
	if _gap_left <= 0:
		_gap_left = _rng.randi_range(35, 90)
		_gap = 30.0 if _rng.randf() < _skill.bold else _rng.randf_range(150, 280)
		_misjudge = _rng.randf_range(-_skill.misjudge, _skill.misjudge)
	_rest -= 1

	_me = duel.fighters[team]
	if _plan_t >= maxi(_skill.rethink, _plan.act_at + 1 if _plan.act == "blink" else 0) and not _me.busy():
		_haven = duel.ghost_of(team).pose if duel.can_blink(team) and _rng.randf() >= _skill.slip else null
		_eager = 0.35 * (1.0 + duel.frame / 300.0)
		_foresee(duel)
		_plan = _best_plan()
		_plan_t = 0
		if _plan.act in ["slash", "throw"]:
			_rest = Pose.SLASH_LEN + _rng.randi_range(_skill.rest[0], _skill.rest[1])
		elif _plan.act == "blink":
			_plan.act_at = _rng.randi_range(0, _skill.late)   # 手慢，按晚了
	var inp := _plan.input(_plan_t)
	_plan_t += 1
	return inp


# ---- 推演 ----

func _best_plan() -> Plan:
	var best: Plan
	var best_score := -INF
	for p in _options():
		var score := _rate(p) + _rng.randf_range(-_skill.wobble, _skill.wobble)
		if score > best_score:
			best_score = score
			best = p
	return best


func _options() -> Array[Plan]:
	# 在空中时，“跳”的意思是继续按住跳跃键
	var list: Array[Plan] = []
	for m: int in [-1, 0, 1]:
		list.append(Plan.new(m))
		list.append(Plan.new(m, 0))
		if _haven:
			list.append(Plan.new(m, -1, "blink"))
	for m: int in [-1, 1]:
		if _me.pose.grounded:
			list.append(Plan.new(m, 10))
		if _me.dash_wait == 0:
			list.append(Plan.new(m, -1, "dash"))
		if _rest > 0:
			continue
		list.append(Plan.new(m, 0 if _me.vel.y < 0 else -1, "slash"))
		if _me.pose.grounded:
			list.append(Plan.new(m, 0, "slash", 10))
		if _me.ammo > 0:
			list.append(Plan.new(m, -1, "throw"))
	return list


## 给一种打法打分：会死最糟，能杀对手最好，其余看离对手多远。
func _rate(plan: Plan) -> float:
	var twin := _me.copy()
	var score: float = {"slash": -35.0, "dash": -18.0, "blink": -45.0}.get(plan.act, 0.0)
	if plan.act == "blink":
		twin.blink_to(_haven)
	if plan.jump_at >= 0:
		score -= 8.0
	var cut_shade := false
	var exposed := 0
	var k := 0
	while k < LOOK or (k < LOOK_AIR and not twin.pose.grounded):
		twin.step(plan.input(k))
		if k < LOOK:
			var p := twin.pose
			var foe := _foe[k]
			if not p.invincible():
				var body := p.body().grow(3)
				for area: Rect2 in _danger[k]:
					if area.intersects(body):
						return score - 1000 + k * 8
				if foe.blade().intersects(body):
					if foe.blade_live():
						return score - 500 + k * 8
					exposed += 1   # 站在对手刀口前
			if p.blade_live():
				if not foe.invincible() and p.blade().intersects(foe.body()):
					return score + 400 - k * 6
				for shade: Rect2 in _shades[k]:
					if not cut_shade and p.blade().intersects(shade):
						cut_shade = true
						score += 70
			if p.throws_now():
				score += _throw_value(p, k)
		k += 1
	return score - mini(exposed, 7) * 5 - absf(Route.length(twin.pose.pos, _foe.back().pos) - _gap) * _eager


## 现在扔出去打不打得中。飞得越久，对手越可能躲开。
func _throw_value(p: Pose, at: int) -> float:
	var s := Shuriken.new(team, false, p.hand(), p.facing)
	for flown in 60:
		var area := s.fly()
		var foe := _foe[mini(at + flown, LOOK - 1)]
		if not foe.invincible() and area.intersects(foe.body()):
			return 260.0 * (1.0 - flown / 60.0) - 90.0
		if s.out() or Arena.blocks(area):
			break
	return -120.0


# ---- 估计接下来会发生什么 ----

func _foresee(duel: Duel) -> void:
	_foresee_foe()
	_danger.clear()
	_shades.clear()
	for k in LOOK:
		_danger.append([])
		_shades.append([])
	for g in duel.ghosts:
		if g.team == team or not g.alive:
			continue
		for k in LOOK:
			var at := duel.frame + k
			if at >= g.track.size():   # 录像放完，站着不动
				_shades[k].append((g.pose if duel.frame >= g.track.size() else g.track.back()).body())
				continue
			var p := g.track[at]
			if p.blade_live():
				_danger[k].append(p.blade())
			if p.throws_now():
				_mark_flight(p.hand(), p.facing, k)
			if not p.invincible():
				_shades[k].append(p.body())
	for s in duel.shurikens:
		if s.team != team and (s.from_ghost or duel.frame - _first_seen[s] >= _skill.react):
			_mark_flight(s.pos, s.dir, 0)


## 从 react 帧以前看到的样子出发，假设对手照原来的方向继续动。
func _foresee_foe() -> void:
	var now := _memory.size() - 1
	var seen_at := maxi(now - int(_skill.react), 0)
	var before_at := maxi(seen_at - 2, 0)
	var seen := _memory[seen_at]
	var twin := Fighter.new(seen.pos, seen.facing)
	twin.pose = seen.copy()
	if seen_at > before_at:
		var moved := seen.pos - _memory[before_at].pos
		if absf(moved.x) > Arena.SIZE.x / 2:   # 刚穿过传送门，不是真的跑了那么远
			moved.x -= signf(moved.x) * (Arena.SIZE.x - Pose.BODY.x)
		if moved.length() < 60:                # 再大就是瞬移，瞬移后速度是零
			twin.vel = moved * 60.0 / (seen_at - before_at)
	if seen.grounded:
		twin.vel.y = 0
	var inp := FighterInput.new()
	inp.jump_held = true
	inp.move = 0 if absf(twin.vel.x) < 60 else int(signf(twin.vel.x))
	for i in now - seen_at:
		twin.step(inp)
	_foe.clear()
	for k in LOOK:
		if k == 20:
			inp.move = 0   # 再往后就猜不准了，当他停下
		twin.step(inp)
		var p := twin.pose.copy()
		p.pos.x = clampf(p.pos.x + _misjudge, Pose.BODY.x / 2, Arena.SIZE.x - Pose.BODY.x / 2)
		_foe.append(p)


func _mark_flight(from: Vector2, dir: int, start: int) -> void:
	var s := Shuriken.new(1 - team, false, from, dir)
	for k in range(start, LOOK):
		var area := s.fly()
		if Arena.blocks(area):
			return
		_danger[k].append(area)
