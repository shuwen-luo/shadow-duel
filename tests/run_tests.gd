extends SceneTree
## 规则测试，不开窗口。运行方法见 README。

var passed := 0
var failed := 0


func _init() -> void:
	for m in get_method_list():
		if m.name.begins_with("test_"):
			call(m.name)
	print("通过 %d 项，失败 %d 项" % [passed, failed])
	quit(1 if failed else 0)


func check(ok: bool, what: String) -> void:
	if ok:
		passed += 1
	else:
		failed += 1
	print(("  通过  " if ok else "  失败  ") + what)


# ---- 小工具 ----

func keys(text := "") -> FighterInput:
	var i := FighterInput.new()
	i.move = int(text.contains("R")) - int(text.contains("L"))
	i.jump = text.contains("J")
	i.jump_held = text.contains("J") or text.contains("j")
	i.slash = text.contains("S")
	i.throw = text.contains("T")
	i.dash = text.contains("D")
	i.blink = text.contains("B")
	return i


func tick(d: Duel, a := "", b := "", n := 1) -> void:
	for i in n:
		d.step([keys(a), keys(b)] as Array[FighterInput])


func new_duel() -> Duel:
	var d := Duel.new()
	to_fight(d)
	return d


func to_fight(d: Duel) -> void:
	while d.phase != Duel.Phase.FIGHT:
		tick(d)


## 把两人摆到指定位置。
func place(d: Duel, a: Vector2, b: Vector2) -> void:
	d.fighters[0].pose.pos = a
	d.fighters[1].pose.pos = b


## 让 winner 立刻砍赢这一局。
func win_round(d: Duel, winner: int) -> void:
	to_fight(d)
	place(d, Vector2(300, 640), Vector2(340, 640))
	tick(d, "S" if winner == 0 else "", "S" if winner == 1 else "", 1)
	while d.phase == Duel.Phase.FIGHT:
		tick(d)


# ---- 测试 ----

func test_keys() -> void:
	var want := {
		p1_left = KEY_A, p1_right = KEY_D, p1_jump = KEY_W, p1_slash = KEY_J, p1_throw = KEY_I, p1_dash = KEY_H, p1_blink = KEY_S,
		p2_left = KEY_LEFT, p2_right = KEY_RIGHT, p2_jump = KEY_UP, p2_slash = KEY_COMMA, p2_throw = KEY_PERIOD, p2_dash = KEY_SLASH, p2_blink = KEY_DOWN,
		switch_foe = KEY_P, rematch = KEY_ENTER,
	}
	var ok := true
	for name: String in want:
		var e := InputEventKey.new()
		e.physical_keycode = want[name]
		e.pressed = true
		for other: String in want:
			ok = ok and InputMap.event_is_action(e, other) == (other == name)
	check(ok, "16 个键各管各的，没有重复")


func test_slash_kills() -> void:
	var d := new_duel()
	win_round(d, 0)
	check(d.score == [1, 0] and d.fallen == [false, true], "砍中就赢一局")
	d = new_duel()
	place(d, Vector2(240, 640), Vector2(380, 640))
	tick(d, "S")
	tick(d, "", "", 30)
	check(d.phase == Duel.Phase.FIGHT, "距离太远砍不到")
	d = new_duel()
	place(d, Vector2(300, 640), Vector2(340, 640))
	tick(d, "S", "S")
	tick(d, "", "", 10)
	check(d.score == [0, 0] and d.last_winner == -1 and d.phase == Duel.Phase.PAUSE, "同一帧互相砍中算平局")


func test_shuriken() -> void:
	var d := new_duel()
	place(d, Vector2(60, 640), Vector2(540, 640))
	tick(d, "T")
	tick(d, "", "", 60)
	check(d.score == [1, 0], "手里剑能打死远处的人")
	d = new_duel()
	place(d, Vector2(200, 640), Vector2(1100, 470))
	var thrown := 0
	for i in 200:
		tick(d, "T")
		for e in d.events:
			thrown += int(e[0] == "throw")
	check(thrown == 2, "每局只有 2 枚手里剑")


## 站在任何一层的出场点平扔，都会被正中的石头挡下。
func test_cover() -> void:
	for tier in 3:
		var ok := true
		for team in 2:
			var d := new_duel()
			place(d, Arena.spawn(0, tier), Arena.spawn(1, tier))
			tick(d, "T" if team == 0 else "", "T" if team == 1 else "")
			for f in 90:
				tick(d)
				for s in d.shurikens:
					ok = ok and (s.pos.x < 640 if team == 0 else s.pos.x > 640)
			ok = ok and d.phase == Duel.Phase.FIGHT and d.shurikens.is_empty()
		check(ok, "%s平扔手里剑打不到对面" % Arena.TIER_NAMES[tier])
	var d := new_duel()
	place(d, Vector2(420, 330), Vector2(1100, 640))
	d.shurikens.append(Shuriken.new(0, false, Vector2(420, 335), 1))
	d.shurikens.append(Shuriken.new(0, false, Vector2(420, 510), 1))
	tick(d, "", "", 30)
	check(d.shurikens.size() == 2 and d.shurikens.all(func(s: Shuriken) -> bool: return s.pos.x > 720), "两个缺口都能扔过去")


func test_gate() -> void:
	var d := new_duel()
	place(d, Vector2(60, 640), Vector2(850, 470))
	var warps := 0
	for f in 20:
		tick(d, "L")
		warps += d.events.filter(func(e: Array) -> bool: return e[0] == "warp").size()
	var p := d.fighters[0].pose
	check(p.pos.x > 1150 and p.pos.y == 640.0 and p.facing == -1 and warps == 1, "走进左边的门，从右边出来，方向不变")
	for f in 40:
		tick(d, "R")
	check(d.fighters[0].pose.pos.x < 300, "回头就能走回左边")

	d = new_duel()
	place(d, Vector2(330, 640), Vector2(1000, 640))
	tick(d, "LT")
	tick(d, "", "", 60)
	check(d.score == [1, 0], "手里剑能穿过传送门，从背后打中对面的人")

	d = new_duel()
	place(d, Vector2(330, 470), Vector2(1000, 470))
	d.shurikens.append(Shuriken.new(0, false, Vector2(200, 604), -1))
	tick(d, "", "", 200)
	check(d.shurikens.is_empty(), "穿过门的手里剑不会一直绕圈")

	# 影子也要能照样穿门
	d = new_duel()
	place(d, Vector2(60, 640), Vector2(850, 470))
	var seen: Array[Pose] = []
	while d.phase == Duel.Phase.FIGHT:
		tick(d, "L" if d.frame < 40 else "")
		seen.append(d.fighters[0].pose.copy())
	to_fight(d)
	var ghost: Ghost = d.ghosts.filter(func(g: Ghost) -> bool: return g.team == 0)[0]
	var same := true
	var ghost_warps := 0
	for f in 60:
		tick(d)
		same = same and ghost.pose.same_as(seen[f])
		ghost_warps += d.events.filter(func(e: Array) -> bool: return e[0] == "warp" and e[4]).size()
	check(same and ghost_warps == 1, "影子照样穿过传送门")


func test_dash() -> void:
	var d := new_duel()
	place(d, Vector2(300, 640), Vector2(1100, 640))
	tick(d, "D")
	tick(d, "", "", Pose.DASH_LEN)
	var moved := d.fighters[0].pose.pos.x - 300
	check(moved > 120 and moved < 170, "冲刺一小段（%d 像素）" % moved)
	tick(d, "D")
	check(d.fighters[0].pose.act != Pose.Act.DASH, "冷却中不能再冲刺")
	tick(d, "", "", Fighter.DASH_COOLDOWN)
	tick(d, "D")
	check(d.fighters[0].pose.act == Pose.Act.DASH, "冷却完可以再冲刺")

	d = new_duel()
	place(d, Vector2(300, 640), Vector2(500, 640))
	d.shurikens.append(Shuriken.new(1, false, Vector2(360, 604), -1))
	tick(d, "D")
	tick(d, "", "", 20)
	check(d.fallen == [false, false], "冲刺能穿过手里剑")
	d = new_duel()
	place(d, Vector2(300, 640), Vector2(500, 640))
	d.shurikens.append(Shuriken.new(1, false, Vector2(360, 604), -1))
	tick(d, "", "", 20)
	check(d.fallen == [true, false], "不冲刺就会被同一枚打中")


func test_movement() -> void:
	var d := new_duel()
	place(d, Vector2(200, 640), Vector2(1100, 300))
	tick(d, "J")
	tick(d, "j", "", 80)
	check(d.fighters[0].pose.pos.y == 470.0, "从下层跳得上中层")
	tick(d, "J")
	tick(d, "j", "", 80)
	check(d.fighters[0].pose.pos.y == 300.0, "从中层跳得上上层")
	place(d, Vector2(400, 470), Vector2(1100, 300))
	tick(d, "R", "", 5)
	tick(d, "RJ")
	tick(d, "Rj", "", 45)
	tick(d, "", "", 20)
	check(d.fighters[0].pose.pos.y == 390.0, "从中层跳得上正中的石台")
	place(d, Vector2(195, 300), Vector2(1100, 300))
	tick(d, "L", "", 40)
	check(d.fighters[0].pose.body().position.x == 0.0 and d.fighters[0].pose.pos.y > 300, "不在门口就走不出屏幕，上层外侧能掉下来")
	d = new_duel()
	place(d, Vector2(500, 640), Vector2(1100, 300))
	tick(d, "R", "", 60)
	check(d.fighters[0].pose.pos == Vector2(577, 640), "地上的石墩会挡人")
	tick(d, "RJ")
	tick(d, "Rj", "", 60)
	check(d.fighters[0].pose.pos.x > 690, "石墩跳得过去")
	d = new_duel()
	place(d, Vector2(640, 570), Vector2(1100, 300))
	var top := 570.0
	tick(d, "J")
	for f in 40:
		tick(d, "j")
		top = minf(top, d.fighters[0].pose.body().position.y)
	check(top == Arena.ROCK.end.y and d.fighters[0].pose.pos == Vector2(640, 570), "在石台底下跳会撞头，不会穿过去")


func test_timeout_and_match() -> void:
	var d := new_duel()
	tick(d, "", "", 1199)
	check(d.phase == Duel.Phase.FIGHT, "19.98 秒时还没结束")
	tick(d)
	check(d.phase == Duel.Phase.PAUSE and d.score == [0, 0] and d.last_winner == -1, "满 20 秒算平局，不加分")
	d = new_duel()
	for i in 4:
		win_round(d, 1)
	tick(d, "", "", Duel.PAUSE_FRAMES + 5)
	check(d.phase != Duel.Phase.OVER, "赢 4 局还没完")
	win_round(d, 1)
	tick(d, "", "", Duel.PAUSE_FRAMES + 5)
	check(d.phase == Duel.Phase.OVER and d.score == [0, 5], "先赢 5 局获胜")
	d.rematch()
	check(d.score == [0, 0] and d.round_index == 0 and d.ghosts.is_empty(), "再来一场时比分和影子清空")


func test_spawn_rotation() -> void:
	var d := new_duel()
	var ok := true
	var clear := true
	for i in 7:
		to_fight(d)
		for team in 2:
			var p := d.fighters[team].pose.pos
			ok = ok and p == Vector2([[195, 280, 330], [1085, 1000, 950]][team][i % 3], [300, 470, 640][i % 3])
			for g in d.ghosts:
				clear = clear and not (g.team == team and g.track[0].body().grow(20).intersects(d.fighters[team].pose.body()))
		tick(d, "", "", Duel.ROUND_FRAMES)
	check(ok, "左右固定，按上、中、下轮换")
	check(clear, "开局时自己和影子不重叠")


## 瞬移过的录像从旧影子那层开始，出场层要跳过它。
func test_spawn_avoids_ghosts() -> void:
	var d := second_round()
	var tiers := [0, d.tier]
	for i in 4:                       # 第 2 到第 5 局，红方每局都瞬移，蓝方不瞬移
		tick(d, "B")
		tick(d, "", "", Duel.ROUND_FRAMES)
		to_fight(d)
		tiers.append(d.tier)
	check(d.ghost_of(0).track[0].pos.y == 300.0, "红方连着瞬移，影子一直从上层开始")
	check(tiers == [0, 1, 2, 1, 2, 1], "出场层跳过上层，在中、下层之间换")


func _apart_from_ghosts(d: Duel) -> bool:
	return d.ghosts.all(func(g: Ghost) -> bool:
		return not g.track[0].body().grow(20).intersects(d.fighters[g.team].pose.body()))


func test_replay_is_exact() -> void:
	var d := new_duel()
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var seen: Array[Array] = [[], []]
	var throws: Array[Array] = []
	var a := ""
	var b := ""
	place(d, Vector2(195, 300), Vector2(1085, 640))   # 分开放，免得太早打完
	while d.phase == Duel.Phase.FIGHT:
		if d.frame == 400:   # 打到这里由红方砍赢，录像就停在这一刀
			d.fighters[0] = Fighter.new(Vector2(300, 640), 1)
			d.fighters[1] = Fighter.new(Vector2(340, 640), -1)
		if d.frame >= 400:
			a = "S"
			b = ""
		elif d.frame % 9 == 0:
			a = ["R", "L", "RJ", "LJ", "S", "T", "RD", ""][rng.randi() % 8]
			b = ["R", "L", "", "RJ", "LD", "T", "S", ""][rng.randi() % 8]
		tick(d, a, b)
		for team in 2:
			seen[team].append(d.fighters[team].pose.copy())
		for e in d.events:
			if e[0] == "throw":
				throws.append([d.frame, e[1], e[2], e[3]])
	var length: int = seen[0].size()
	check(length > 400 and length < 440 and throws.size() > 0, "录了一局（%d 帧，扔了 %d 枚）" % [length, throws.size()])

	# 下一局：把真人挪到打不着的地方，再让影子之间不互相干扰，逐帧对照。
	for team in 2:
		to_fight(d)
		var ghost: Ghost = d.ghosts.filter(func(g: Ghost) -> bool: return g.team == team)[0]
		d.ghosts.assign([ghost])
		var same := true
		var rethrown: Array[Array] = []
		for f in length + 5:
			d.fighters[0].pose.pos = Vector2(640, -5000)
			d.fighters[1].pose.pos = Vector2(640, -5000)
			tick(d)
			if f < length:
				same = same and ghost.pose.same_as(seen[team][f])
			for e in d.events:
				if e[0] == "throw":
					rethrown.append([d.frame, e[1], e[2], e[3]])
		var name: String = ["红方", "蓝方"][team]
		check(same, name + "影子每一帧的位置、朝向、动作都和录像相同")
		var end: Pose = seen[team].back()
		check(ghost.alive and ghost.pose.pos == end.pos and ghost.pose.act == Pose.Act.IDLE, name + "影子放完录像站在原地，不消失")
		check(rethrown == throws.filter(func(t: Array) -> bool: return t[3] == team), name + "影子扔手里剑的时间和位置相同")
		if team == 0:
			# 重开同一份录像，再看另一队
			d.archive = [[seen_track(seen[0])], [seen_track(seen[1])]]
			d._begin_round()


func seen_track(list: Array) -> Array[Pose]:
	var t: Array[Pose] = []
	t.assign(list)
	return t


## 造一条站着不动、第 0 帧起不停出刀的录像。
func still(at: Vector2, facing: int, frames: int, slashing := false) -> Array[Pose]:
	var t: Array[Pose] = []
	for f in frames:
		var p := Pose.new()
		p.pos = at
		p.facing = facing
		if slashing:
			p.act = Pose.Act.SLASH
			p.t = f % Pose.SLASH_LEN
		t.append(p)
	return t


func with_ghosts(list: Array[Ghost]) -> Duel:
	var d := new_duel()
	d.ghosts.assign(list)
	return d


func test_ghost_rules() -> void:
	var here := Vector2(300, 640)
	var there := Vector2(340, 640)

	var d := with_ghosts([Ghost.new(0, still(here, 1, 100, true))])
	place(d, Vector2(195, 300), there)
	tick(d, "", "", 10)
	check(d.score == [1, 0], "影子能砍死对方")

	d = with_ghosts([Ghost.new(0, still(here, 1, 100, true))])
	place(d, there, Vector2(1100, 300))
	tick(d, "S", "", 40)
	check(d.fallen == [false, false] and d.ghosts[0].alive, "影子和自己人互不伤害")

	d = with_ghosts([Ghost.new(1, still(there, -1, 600))])
	place(d, here, Vector2(1100, 300))
	tick(d, "S")
	tick(d, "", "", 10)
	check(not d.ghosts[0].alive and d.phase == Duel.Phase.FIGHT, "影子被砍中就消失，这一局继续")
	tick(d, "", "", 100)
	check(not d.ghosts[0].alive, "消失的影子这一局不再出现")

	d = with_ghosts([Ghost.new(1, still(Vector2(300, 640), -1, 600))])
	place(d, Vector2(100, 640), Vector2(500, 640))
	tick(d, "T")
	tick(d, "", "", 90)
	check(not d.ghosts[0].alive and d.phase == Duel.Phase.FIGHT, "手里剑打中影子后停下，不会穿过去打到后面的人")


func test_ghost_count() -> void:
	var d := new_duel()
	var counts := []
	for i in 4:
		to_fight(d)
		counts.append(d.ghosts.filter(func(g: Ghost) -> bool: return g.team == 0).size())
		tick(d, "", "", Duel.ROUND_FRAMES)
	check(counts == [0, 1, 1, 1], "第 1 局没有影子，之后每人 1 个")
	to_fight(d)
	check(d.ghosts[0].track[0].pos.y == 300.0, "留下的是上一局")

	d = new_duel()
	tick(d, "", "", 50)
	win_round(d, 0)
	var length := d.frame
	to_fight(d)
	tick(d, "", "", length)
	var red := d.ghosts[0]
	var blue := d.ghosts[1]
	check(red.alive and not blue.alive, "上一局第 %d 帧红砍死蓝，影子在同一帧重演这一刀" % length)
	tick(d)
	check(red.alive and red.pose.act == Pose.Act.IDLE and d.phase == Duel.Phase.FIGHT, "录像放完，赢的那个影子收刀站着")


# ---- 瞬移 ----

## 第 1 局两人站着不动直到时间到，打到第 2 局：影子一直站在上层出场点。
func second_round() -> Duel:
	var d := new_duel()
	tick(d, "", "", Duel.ROUND_FRAMES)
	to_fight(d)
	return d


func test_blink() -> void:
	var home := Vector2(195, 300)
	var d := new_duel()
	place(d, Vector2(300, 640), Vector2(1000, 640))
	tick(d, "B", "B", 5)
	check(d.ghosts.is_empty() and d.fighters[0].pose.pos == Vector2(300, 640) and d.fighters[1].pose.pos == Vector2(1000, 640), "第 1 局没有影子，按瞬移没反应")

	d = second_round()
	place(d, Vector2(300, 640), Vector2(1000, 640))
	tick(d, "R", "", 10)
	var facing := d.fighters[0].pose.facing
	tick(d, "B")
	var me := d.fighters[0]
	check(me.pose.pos == home and me.vel.x == 0 and me.pose.grounded and me.pose.facing == facing, "第 2 局起能瞬移到影子的位置，速度清零")
	check(d.ghost_of(0).pose.pos == home, "影子留在原处，不换位置")

	place(d, Vector2(300, 640), Vector2(1000, 640))
	tick(d, "B", "", 59)
	check(me.pose.pos == Vector2(300, 640), "冷却 1 秒内怎么按都没反应")
	tick(d, "B")
	check(me.pose.pos == home, "满 1 秒又能瞬移")

	d = second_round()
	place(d, Vector2(660, 300), home + Vector2(40, 0))
	tick(d, "", "LS")
	tick(d, "", "", 10)
	place(d, Vector2(300, 640), Vector2(1000, 640))
	tick(d, "B", "", 5)
	check(d.ghost_of(0) == null and d.fighters[0].pose.pos == Vector2(300, 640), "影子被砍掉后，这一局不能再瞬移")


func test_blink_blocked_while_busy() -> void:
	for act: String in ["S", "T", "D"]:
		var d := second_round()
		place(d, Vector2(300, 640), Vector2(1000, 470))
		tick(d, act)
		var ok := d.fighters[0].busy()
		while d.fighters[0].busy():
			tick(d, "B")
			ok = ok and d.fighters[0].pose.pos.y == 640.0
		tick(d, "", "", 10)
		ok = ok and d.fighters[0].pose.pos.y == 640.0
		tick(d, "B")
		check(ok and d.fighters[0].pose.pos.y == 300.0, "%s中不能瞬移，做完也不会补上，再按才行" % {S = "出刀", T = "扔镖", D = "冲刺"}[act])


## 录一局带跑、跳的，下一局边放边瞬移，影子必须照样放录像。
func test_blink_leaves_ghost_alone() -> void:
	var d := new_duel()
	var seen: Array[Pose] = []
	for f in 90:
		tick(d, "RJ" if f == 50 else ("Rj" if f > 50 else "R"))
		seen.append(d.fighters[0].pose.copy())
	tick(d, "", "", Duel.ROUND_FRAMES)
	to_fight(d)
	var same := true
	var blinks := 0
	var at_ghost := true
	for f in 90:
		var target := d.ghost_of(0).pose.pos
		var blink := f % 70 == 15
		tick(d, "B" if blink else "")
		if blink:
			blinks += 1
			at_ghost = at_ghost and d.fighters[0].pose.pos.distance_to(target) < 2
		same = same and d.ghost_of(0).pose.same_as(seen[f])
	check(blinks == 2 and at_ghost, "放录像途中也能瞬移过去")
	check(same, "瞬移不影响影子，它照样放完录像")


## 瞬移那一刻，之前录的整段换成影子走过的路；一局瞬移两次就换两次。
func test_blink_rewrites_recording() -> void:
	var d := new_duel()
	tick(d, "R", "", 60)                       # 第 1 局只打 1 秒，第 2 局影子放完后会站着
	win_round(d, 0)
	to_fight(d)
	place(d, Vector2(300, 640), Vector2(1000, 470))
	var shade: Array[Pose] = []
	var me: Array[Pose] = []
	var first := 40
	var second := 160                          # 这时影子早就放完录像，在站着
	for f in 200:
		tick(d, "B" if f in [first, second] else "L")
		shade.append(d.ghost_of(0).pose.copy())
		me.append(d.fighters[0].pose.copy())
		var track: Array[Pose] = d._tracks[0]
		if f == 100:
			check(_matches(track, shade, 0, first) and _matches(track, me, first, 101), "瞬移后，前一段录像换成影子走过的路，后面接着录本人")
	var ghost := d.ghost_of(0)
	check(ghost.track.size() < second, "第二次瞬移时影子已经放完录像")
	check(_matches(d._tracks[0], shade, 0, second) and _matches(d._tracks[0], me, second, 200), "再瞬移一次就再换一次，影子站着不动的那段也算")


func _matches(track: Array[Pose], want: Array[Pose], from: int, to: int) -> bool:
	for f in range(from, to):
		if not track[f].same_as(want[f]):
			return false
	return track.size() >= to


## 乱打很多局，每条录像都要连续，而且和这一局一样长。
func test_recordings_are_continuous() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 21
	var tracks := 0
	var jumps := 0
	var wrong_length := 0
	var gates := 0
	var blinks := 0
	var ghost_blinks := 0
	var overlaps := 0
	var uneven := 0
	for game in 10:
		var d := new_duel()
		var held := ["", ""]
		while d.phase != Duel.Phase.OVER and d.round_index < 14:
			var was := d.phase
			if was == Duel.Phase.READY and d.phase_t == 0:
				overlaps += int(not _apart_from_ghosts(d))
				uneven += int(d.fighters[0].pose.pos.y != d.fighters[1].pose.pos.y)
			for team in 2:
				if rng.randf() < 0.1:
					held[team] = ["R", "L", "Rj", "Lj", ""][rng.randi() % 5]
			var press := func() -> String: return ["J", "D", "B", "B", "T", "S", "", "", "", "", "", "", "", "", "", "", "", "", "", ""][rng.randi() % 20]
			tick(d, held[0] + press.call(), held[1] + press.call())
			for e in d.events:
				if e[0] == "blink":
					blinks += int(not e[4])
					ghost_blinks += int(e[4])
			if d.phase == Duel.Phase.PAUSE and was == Duel.Phase.FIGHT:
				for team in 2:
					var track: Array[Pose] = d.archive[team].back()
					tracks += 1
					wrong_length += int(track.size() != d.frame)
					for f in range(1, track.size()):
						var a := track[f - 1]
						var b := track[f]
						if a.pos.distance_to(b.pos) <= 25:
							continue
						if absf(a.pos.x - b.pos.x) > Arena.SIZE.x - 80 and Arena.fits_gate(a.body()):   # 进门前正对着门
							gates += 1
						else:
							jumps += 1
	check(tracks > 80 and blinks > 80 and gates > 10, "乱打出 %d 条录像，其间瞬移 %d 次，录下穿门 %d 次" % [tracks, blinks, gates])
	check(jumps == 0, "除了穿传送门，录像相邻两帧不会跳开（跳开 %d 处）" % jumps)
	check(wrong_length == 0, "录像长度等于这一局的帧数")
	check(ghost_blinks == 0, "影子没有瞬移效果")
	check(overlaps == 0 and uneven == 0, "不管怎么瞬移，开局都不和影子重叠，双方总在同一层")


func test_ghost_lands_after_replay() -> void:
	var up := still(Vector2(500, 350), 1, 20)
	for p in up:
		p.grounded = false
		p.act = Pose.Act.AIR
	var d := with_ghosts([Ghost.new(0, up)])
	place(d, Vector2(300, 640), Vector2(1000, 470))
	tick(d, "", "", 20)
	check(d.ghost_of(0).pose.pos.y == 350.0, "录像没放完时照录像摆")
	tick(d, "", "", 60)
	check(d.ghost_of(0).pose.pos == Vector2(500, 640) and d.ghost_of(0).pose.act == Pose.Act.IDLE, "录像停在半空时，影子直直落到地上站着")


## 影子砍中的那一刻必须在录像里，不然它会在出刀前消失。
func test_killing_blow_is_recorded() -> void:
	var d := new_duel()
	win_round(d, 0)
	var last: Pose = d.archive[0][0].back()
	check(last.blade_live(), "最后致命的一刀录进去了")


# ---- 电脑 ----

func test_route() -> void:
	var ok := true
	for ax in range(0, 1281, 80):
		for ay in range(0, 700, 60):
			for bx in range(0, 1281, 80):
				for by in range(0, 700, 60):
					var far := Route.length(Vector2(ax, ay), Vector2(bx, by))
					ok = ok and is_finite(far) and far >= 0
	check(ok, "场地里任意两点之间都算得出路")


func test_bot_beats_idle_player() -> void:
	for level in Bot.LEVELS.size():
		var d := Duel.new()
		var bot := Bot.new(1, level, 3)
		while d.phase != Duel.Phase.OVER and d.round_index < 12:
			d.step([keys(), bot.think(d)] as Array[FighterInput])
		check(d.score == [0, 5], "%s电脑在三层都找得到人，打得赢站着不动的（用了 %d 局）" % [Bot.LEVELS[level].name, d.round_index + 1])


## 电脑看不到对手最近 react 帧的动作：两份对局从第 8 帧起按键不同，它要过 react 帧才会跟着不同。
func test_bot_reaction_time() -> void:
	const SPLIT := 8
	for level in Bot.LEVELS.size():
		var react: int = Bot.LEVELS[level].react
		var early := 0
		var late := 0
		for seed_value in 8:
			var duels: Array[Duel] = [second_round(), second_round()]   # 第 2 局才有影子，才能瞬移
			var bots: Array[Bot] = [Bot.new(1, level, seed_value), Bot.new(1, level, seed_value)]
			for d in duels:
				place(d, Vector2(200, 640), Vector2(1100, 640))
			while duels.all(func(d: Duel) -> bool: return d.phase == Duel.Phase.FIGHT) and duels[0].frame < 120:
				var f := duels[0].frame
				var pressed := []
				for i in 2:
					var k := bots[i].think(duels[i])
					pressed.append([k.move, k.jump, k.jump_held, k.slash, k.throw, k.dash, k.blink])
					duels[i].step([keys("R" if i == 0 or f < SPLIT else "LB"), k] as Array[FighterInput])
				if pressed[0] != pressed[1]:
					if f <= SPLIT + react:
						early += 1
					else:
						late += 1
		check(early == 0 and late > 0, "%s电脑要过 %d 帧才对你的动作有反应" % [Bot.LEVELS[level].name, react])


## 对手站着不动时，电脑不能停在下面干等到时间结束。
func test_bot_does_not_stall() -> void:
	for level in Bot.LEVELS.size():
		var rounds := 0
		var draws := 0
		for seed_value in 4:
			var d := Duel.new()
			var bot := Bot.new(1, level, 100 + seed_value)
			while d.phase != Duel.Phase.OVER and d.round_index < 12:
				var was := d.phase
				d.step([keys(), bot.think(d)] as Array[FighterInput])
				if d.phase == Duel.Phase.PAUSE and was == Duel.Phase.FIGHT:
					rounds += 1
					draws += int(d.last_winner < 0)
		check(draws * 20 <= rounds, "%s电脑不会干等（%d 局里 %d 局平）" % [Bot.LEVELS[level].name, rounds, draws])


func test_bot_dodges_shuriken() -> void:
	var dodged := 0
	for i in 10:
		var d := new_duel()
		place(d, Vector2(195, 300), Vector2(1200, 640))
		d.shurikens.append(Shuriken.new(0, false, Vector2(705, 604), 1))
		var bot := Bot.new(1, 2, i)
		for f in 60:
			if d.phase == Duel.Phase.FIGHT:
				d.step([keys(), bot.think(d)] as Array[FighterInput])
		dodged += int(not d.fallen[1])
	check(dodged >= 8, "困难电脑躲得开远处飞来的手里剑（10 次躲开 %d 次）" % dodged)


## 路上有个不停出刀的影子挡着，电脑要绕过去或砍掉它，不能自己撞上去。
func test_bot_respects_ghosts() -> void:
	for level in Bot.LEVELS.size():
		var survived := 0
		for i in 10:
			var d := with_ghosts([Ghost.new(0, still(Vector2(900, 640), 1, 1200, true))])
			place(d, Vector2(740, 640), Vector2(1200, 640))
			var bot := Bot.new(1, level, i)
			while d.phase == Duel.Phase.FIGHT:
				d.step([keys(), bot.think(d)] as Array[FighterInput])
			survived += int(not d.fallen[1])
		check(survived >= 8, "%s电脑不会往影子的刀上撞（10 次活下来 %d 次）" % [Bot.LEVELS[level].name, survived])
