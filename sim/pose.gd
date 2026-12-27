class_name Pose
## 忍者在某一帧的样子：位置、朝向、动作。
## 录像存的就是它；真人和影子的出招、判定、画面也都只看它，所以重放和当时完全一样。

enum Act { IDLE, RUN, AIR, SLASH, THROW, DASH }

const BODY := Vector2(26, 52)

# 以下时长都按帧算，1 秒 60 帧。
const SLASH_LEN := 15
const SLASH_FROM := 3   ## 刀从这一帧开始能砍人
const SLASH_TO := 7     ## 到这一帧为止
const THROW_LEN := 13
const THROW_AT := 4     ## 手里剑在这一帧出手
const DASH_LEN := 10
const DASH_SAFE := 8    ## 冲刺的前几帧无敌

var pos := Vector2.ZERO   ## 脚底中心
var facing := 1           ## 1 朝右，-1 朝左
var act := Act.IDLE
var t := 0                ## 这个动作做到第几帧
var grounded := true


func copy() -> Pose:
	var p := Pose.new()
	p.pos = pos
	p.facing = facing
	p.act = act
	p.t = t
	p.grounded = grounded
	return p


func same_as(o: Pose) -> bool:
	return pos == o.pos and facing == o.facing and act == o.act and t == o.t and grounded == o.grounded


func body() -> Rect2:
	return Rect2(pos - Vector2(BODY.x / 2, BODY.y), BODY)


func blade_live() -> bool:
	return act == Act.SLASH and t >= SLASH_FROM and t <= SLASH_TO


func blade() -> Rect2:
	var reach := 66.0
	return Rect2(pos.x if facing > 0 else pos.x - reach, pos.y - 56, reach, 54)


func throws_now() -> bool:
	return act == Act.THROW and t == THROW_AT


func hand() -> Vector2:
	return pos + Vector2(20 * facing, -36)


func invincible() -> bool:
	return act == Act.DASH and t < DASH_SAFE
