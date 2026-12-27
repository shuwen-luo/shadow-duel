class_name Ghost
## 影子：把某一局录下的每一帧照样摆出来。它不接收按键，也不重新计算走位。

var team: int
var track: Array[Pose]   ## 录像，第 i 项就是那一局第 i 帧
var pose: Pose
var alive := true


func _init(of_team: int, recording: Array[Pose]) -> void:
	team = of_team
	track = recording
	pose = track[0]


## 摆出第 frame 帧；录像放完（当时那一局结束）就消失。
func show_frame(frame: int) -> void:
	if frame < track.size():
		pose = track[frame]
	else:
		alive = false
