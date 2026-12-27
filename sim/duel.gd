class_name Duel
## 整场对决：回合、录像、影子、判定、比分。每个物理帧调用一次 step()。
## team 0 是左边的红方，team 1 是右边的蓝方。

enum Phase { READY, FIGHT, PAUSE, OVER }

const READY_FRAMES := 75
const ROUND_FRAMES := 20 * 60
const PAUSE_FRAMES := 110
const WINS_NEEDED := 5
const GHOSTS_KEPT := 1          ## 每人留最近几局的影子

var phase := Phase.READY
var phase_t := 0
var round_index := 0           ## 从 0 数
var tier := 0                  ## 这一局双方从哪层出场：0 上，1 中，2 下
var frame := 0                 ## 这一局打到第几帧
var score := [0, 0]
var last_winner := -1          ## 上一局谁赢，-1 是平局
var last_reason := ""

var fighters: Array[Fighter] = []
var fallen := [false, false]
var ghosts: Array[Ghost] = []
var shurikens: Array[Shuriken] = []
var archive := [[], []]        ## 每队最近几局的录像，旧的在前

## 这一帧发生的事，只给画面用：[名字, 位置, 朝向, 队伍, 是不是影子]，瞬移多一项：从哪来
var events: Array[Array] = []

var _tracks: Array = []        ## 这一局正在录的两条录像


func _init() -> void:
	_begin_round()


func rematch() -> void:
	round_index = 0
	score = [0, 0]
	archive = [[], []]
	_begin_round()


func seconds_left() -> int:
	return ceili((ROUND_FRAMES - frame) / 60.0)


func step(inputs: Array[FighterInput]) -> void:
	events.clear()
	phase_t += 1
	match phase:
		Phase.READY:
			if phase_t >= READY_FRAMES:
				_enter(Phase.FIGHT)
		Phase.FIGHT:
			_fight(inputs)
		Phase.PAUSE:
			if phase_t >= PAUSE_FRAMES:
				if score.max() >= WINS_NEEDED:
					_enter(Phase.OVER)
				else:
					round_index += 1
					_begin_round()


func _enter(p: Phase) -> void:
	phase = p
	phase_t = 0


## 按上、中、下轮着来，有影子从那层开始就跳过，免得真人和影子叠在一起。
## 两个影子最多占两层，总有一层空着。
func _next_tier() -> int:
	if round_index == 0:
		return 0
	for i in [1, 2, 3]:
		var t: int = (tier + i) % 3
		if not (_ghost_starts_at(0, t) or _ghost_starts_at(1, t)):
			return t
	return (tier + 1) % 3


func _ghost_starts_at(team: int, t: int) -> bool:
	return archive[team].any(func(old: Array[Pose]) -> bool:
		return old[0].pos.distance_to(Arena.spawn(team, t)) < 80)


func _begin_round() -> void:
	frame = 0
	tier = _next_tier()
	fallen = [false, false]
	shurikens.clear()
	fighters.clear()
	ghosts.clear()
	_tracks.clear()
	for team in 2:
		fighters.append(Fighter.new(Arena.spawn(team, tier), 1 if team == 0 else -1))
		var track: Array[Pose] = []
		_tracks.append(track)
		for old: Array[Pose] in archive[team]:
			ghosts.append(Ghost.new(team, old))
	_enter(Phase.READY)


## 这一队的影子。第 1 局没有影子，被打掉了也没有，都是 null。
func ghost_of(team: int) -> Ghost:
	for g in ghosts:
		if g.team == team and g.alive:
			return g
	return null


## 影子还在、冷却好了、不在出刀、扔镖、冲刺，才能瞬移。
func can_blink(team: int) -> bool:
	return ghost_of(team) != null and fighters[team].blink_wait == 0 and not fighters[team].busy()


func _fight(inputs: Array[FighterInput]) -> void:
	# 1. 真人按输入走一帧，走完的样子立刻录下来；影子摆出录像里的同一帧。
	#    瞬移只动真人，影子照样放它的录像。
	#    瞬移那一刻，这一局已经录下的整段换成影子走过的路，再接着录真人，
	#    所以录像从头到尾是连着的，下一局的影子不会突然跳走。
	for team in 2:
		if inputs[team].blink and can_blink(team):
			_blink(team)
		var before := fighters[team].pose.pos
		fighters[team].step(inputs[team])
		_note_warp(before, fighters[team].pose, team, false)
		_tracks[team].append(fighters[team].pose.copy())
	for g in ghosts:
		if g.alive:
			var before := g.pose.pos
			g.show_frame(frame)
			_note_warp(before, g.pose, g.team, true)

	# 2. 出手的手里剑。影子也走这里，所以它扔的时机、位置和当时一样。
	for team in 2:
		_release(fighters[team].pose, team, false)
	for g in ghosts:
		if g.alive:
			_release(g.pose, g.team, true)

	# 3. 先把所有命中都找出来，再一起结算，谁先谁后不影响结果。
	var hit_fighters := [false, false]
	var hit_ghosts: Array[Ghost] = []
	for team in 2:
		_cut(fighters[team].pose, team, hit_fighters, hit_ghosts)
	for g in ghosts:
		if g.alive:
			_cut(g.pose, g.team, hit_fighters, hit_ghosts)
	for s in shurikens:
		_fly(s, hit_fighters, hit_ghosts)
	shurikens.assign(shurikens.filter(func(s: Shuriken) -> bool: return s.alive))

	for g in hit_ghosts:
		if g.alive:
			g.alive = false
			events.append(["ghost_cut", g.pose.pos, g.pose.facing, g.team, true])
	for team in 2:
		if hit_fighters[team]:
			fallen[team] = true
			events.append(["death", fighters[team].pose.pos, fighters[team].pose.facing, team, false])

	frame += 1
	if fallen[0] or fallen[1]:
		if fallen[0] and fallen[1]:
			_end_round(-1, "同归于尽")
		else:
			_end_round(1 if fallen[0] else 0, "")
	elif frame >= ROUND_FRAMES:
		_end_round(-1, "时间到")


func _blink(team: int) -> void:
	var g := ghost_of(team)
	var from := fighters[team].pose.pos
	fighters[team].blink_to(g.pose)
	_tracks[team] = g.path.duplicate()
	events.append(["blink", g.pose.pos, fighters[team].pose.facing, team, false, from])


## 一帧里从屏幕一边到了另一边，就是刚穿过传送门。
func _note_warp(before: Vector2, now: Pose, team: int, is_ghost: bool) -> void:
	if absf(now.pos.x - before.x) > Arena.SIZE.x - 80:
		events.append(["warp", now.pos - Vector2(0, 28), now.facing, team, is_ghost])


func _release(p: Pose, team: int, from_ghost: bool) -> void:
	if p.throws_now():
		shurikens.append(Shuriken.new(team, from_ghost, p.hand(), p.facing))
		events.append(["throw", p.hand(), p.facing, team, from_ghost])


func _cut(p: Pose, team: int, hit_fighters: Array, hit_ghosts: Array[Ghost]) -> void:
	if not p.blade_live():
		return
	var foe := 1 - team
	if _hits(p.blade(), fighters[foe].pose):
		hit_fighters[foe] = true
	for g in ghosts:
		if g.alive and g.team == foe and _hits(p.blade(), g.pose):
			hit_ghosts.append(g)


## 一枚手里剑只打中路上最先碰到的那个，打中就没了。
func _fly(s: Shuriken, hit_fighters: Array, hit_ghosts: Array[Ghost]) -> void:
	var foe := 1 - s.team
	var from := s.pos.x
	var was_warped := s.warped
	var area := s.fly()
	if s.warped and not was_warped:
		events.append(["warp", s.pos, s.dir, s.team, s.from_ghost])
	var nearest := INF
	var target: Variant = null
	if _hits(area, fighters[foe].pose):
		nearest = absf(fighters[foe].pose.pos.x - from)
		target = foe
	for g in ghosts:
		if g.alive and g.team == foe and _hits(area, g.pose):
			var d := absf(g.pose.pos.x - from)
			if d < nearest:
				nearest = d
				target = g
	if target is Ghost:
		hit_ghosts.append(target)
	elif target != null:
		hit_fighters[foe] = true
	if target != null or s.out():
		s.alive = false
	elif Arena.blocks(area):
		s.alive = false
		events.append(["clink", s.pos, s.dir, s.team, s.from_ghost])


func _hits(area: Rect2, victim: Pose) -> bool:
	return not victim.invincible() and area.intersects(victim.body())


func _end_round(winner: int, reason: String) -> void:
	last_winner = winner
	last_reason = reason
	if winner >= 0:
		score[winner] += 1
	for team in 2:
		archive[team].append(_tracks[team])
		if archive[team].size() > GHOSTS_KEPT:
			archive[team].pop_front()
	_enter(Phase.PAUSE)
