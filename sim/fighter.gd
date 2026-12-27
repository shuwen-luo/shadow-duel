class_name Fighter
## 一个由真人操作的忍者。

const RUN_SPEED := 350.0
const GROUND_ACCEL := 3600.0
const AIR_ACCEL := 2300.0
const JUMP_SPEED := 890.0
const GRAVITY_UP := 1900.0
const GRAVITY_DOWN := 2500.0
const FALL_MAX := 1000.0
const DASH_SPEED := 860.0
const DASH_COOLDOWN := 66   ## 从冲刺结束开始算
const BLINK_COOLDOWN := 60  ## 瞬移的冷却
const SHURIKENS := 2
const COYOTE := 5           ## 离开平台边缘后还能起跳的帧数
const BUFFER := 7           ## 提前按键也算数的帧数
const DT := 1.0 / 60.0

var pose := Pose.new()
var vel := Vector2.ZERO
var ammo := SHURIKENS
var dash_wait := 0
var blink_wait := 0

var _coyote := 0
var _want := {"jump": 0, "slash": 0, "throw": 0, "dash": 0}


func _init(at: Vector2, facing: int) -> void:
	pose.pos = at
	pose.facing = facing


## 复制一份，给电脑推演用。
func copy() -> Fighter:
	var f := Fighter.new(pose.pos, pose.facing)
	f.pose = pose.copy()
	f.vel = vel
	f.ammo = ammo
	f.dash_wait = dash_wait
	f.blink_wait = blink_wait
	f._coyote = _coyote
	f._want = _want.duplicate()
	return f


## 瞬移到影子的位置，速度清零，朝向不变。能不能瞬移由 Duel 判断。
func blink_to(shade: Pose) -> void:
	pose.pos = shade.pos
	pose.grounded = shade.grounded
	vel = Vector2.ZERO
	_coyote = 0
	blink_wait = BLINK_COOLDOWN


func step(inp: FighterInput) -> void:
	_remember(inp)
	dash_wait = maxi(dash_wait - 1, 0)
	blink_wait = maxi(blink_wait - 1, 0)
	_advance_action()
	_start_action(inp)
	if pose.act == Pose.Act.DASH:
		vel = Vector2(DASH_SPEED * pose.facing, 0)
	else:
		_steer(inp)
	_move()
	_settle(inp)


## 动作做到一半时按下的键先记几帧，做完马上接上，不会“按了没反应”。
func _remember(inp: FighterInput) -> void:
	for k: String in _want:
		_want[k] = BUFFER if inp.get(k) else maxi(_want[k] - 1, 0)


func busy() -> bool:
	return pose.act in [Pose.Act.SLASH, Pose.Act.THROW, Pose.Act.DASH]


func _advance_action() -> void:
	pose.t += 1
	var length: int = {
		Pose.Act.SLASH: Pose.SLASH_LEN,
		Pose.Act.THROW: Pose.THROW_LEN,
		Pose.Act.DASH: Pose.DASH_LEN,
	}.get(pose.act, 0)
	if length > 0 and pose.t >= length:
		if pose.act == Pose.Act.DASH:
			dash_wait = DASH_COOLDOWN
			vel.x = RUN_SPEED * pose.facing
		_set_act(Pose.Act.IDLE)


func _start_action(inp: FighterInput) -> void:
	if busy():
		return
	if inp.move != 0:
		pose.facing = inp.move
	if _want.dash > 0 and dash_wait == 0:
		_want.dash = 0
		_set_act(Pose.Act.DASH)
	elif _want.slash > 0:
		_want.slash = 0
		_set_act(Pose.Act.SLASH)
	elif _want.throw > 0 and ammo > 0:
		_want.throw = 0
		ammo -= 1
		_set_act(Pose.Act.THROW)


func _steer(inp: FighterInput) -> void:
	var target := inp.move * RUN_SPEED
	if busy() and pose.grounded:
		target *= 0.55
	vel.x = move_toward(vel.x, target, (GROUND_ACCEL if pose.grounded else AIR_ACCEL) * DT)

	_coyote = COYOTE if pose.grounded else maxi(_coyote - 1, 0)
	if _want.jump > 0 and _coyote > 0:
		_want.jump = 0
		_coyote = 0
		vel.y = -JUMP_SPEED
	elif vel.y < -320.0 and not inp.jump_held:
		vel.y = -320.0   # 早松手就跳得矮
	vel.y = minf(vel.y + (GRAVITY_UP if vel.y < 0 else GRAVITY_DOWN) * DT, FALL_MAX)


func _move() -> void:
	var half := Pose.BODY.x / 2
	var edge := Arena.SIZE.x - half
	var x := pose.pos.x + vel.x * DT
	if (x < half or x > edge) and Arena.fits_gate(pose.body()):
		x = edge if x < half else half   # 从另一扇门出来
	pose.pos.x = clampf(x, half, edge)
	var body := pose.body()
	for r in Arena.SOLIDS:
		if r.intersects(body):
			pose.pos.x = r.position.x - half if vel.x > 0 else r.end.x + half
			vel.x = 0

	var feet := pose.pos.y
	pose.pos.y += vel.y * DT
	pose.grounded = false
	if vel.y < 0:
		for r in Arena.SOLIDS:
			if r.intersects(pose.body()):   # 头顶撞到石头
				pose.pos.y = r.end.y + Pose.BODY.y
				vel.y = 0
		return
	for r in Arena.FLOORS:
		var over := pose.pos.x + half > r.position.x and pose.pos.x - half < r.end.x
		if over and feet <= r.position.y and pose.pos.y >= r.position.y:
			pose.pos.y = r.position.y
			vel.y = 0
			pose.grounded = true


func _settle(inp: FighterInput) -> void:
	if busy():
		return
	if not pose.grounded:
		_set_act(Pose.Act.AIR)
	elif inp.move != 0:
		_set_act(Pose.Act.RUN)
	else:
		_set_act(Pose.Act.IDLE)


func _set_act(a: Pose.Act) -> void:
	if pose.act != a:
		pose.act = a
		pose.t = 0
