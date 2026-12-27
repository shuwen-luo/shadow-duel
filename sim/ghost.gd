class_name Ghost
## 影子：把上一局录下的每一帧照样摆出来。它不接收按键，也不重新计算走位。
## 录像放完就站在原地不动（要是停在半空，就直直落到地上站着）。

var team: int
var track: Array[Pose]   ## 录像，第 i 项就是那一局第 i 帧
var pose: Pose
var path: Array[Pose] = []   ## 这一局到现在为止，每一帧实际摆出来的样子，站着不动的也算
var alive := true

var _body: Fighter       ## 录像放完以后才有，只用来落地和站着


func _init(of_team: int, recording: Array[Pose]) -> void:
	team = of_team
	track = recording
	pose = track[0]


## 摆出第 frame 帧。
func show_frame(frame: int) -> void:
	if frame < track.size():
		pose = track[frame]
	else:
		if _body == null:
			_body = Fighter.new(pose.pos, pose.facing)
			_body.pose.grounded = pose.grounded
		_body.step(FighterInput.new())
		pose = _body.pose.copy()
	path.append(pose)
