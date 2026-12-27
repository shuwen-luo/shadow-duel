class_name Main
extends Node2D
## 读键盘（或问电脑），推动 Duel，再让画面跟上。

const TEAM_COLORS: Array[Color] = [Color("d92b2b"), Color("1f6fd6")]
const Effects := preload("res://view/effects.gd")

var duel := Duel.new()
var bot: Bot = null            ## 不为空时由电脑控制蓝方
var _living: Array[NinjaView] = []
var _shades: Array[NinjaView] = []
var _shake := 0.0
var _shown_fighters: Array[Fighter] = []

@onready var _stage: Node2D = $Stage
@onready var _ghost_layer: Node2D = $Stage/Ghosts
@onready var _fighter_layer: Node2D = $Stage/Fighters
@onready var _effects: Effects = $Stage/Effects
@onready var _hud: Node2D = $Hud


func _ready() -> void:
	_effects.duel = duel
	_hud.duel = duel
	_sync()


func _physics_process(_delta: float) -> void:
	if duel.phase == Duel.Phase.OVER and Input.is_action_just_pressed("rematch"):
		duel.rematch()
	if Input.is_action_just_pressed("switch_foe"):
		switch_foe()
	advance([_read("p1_"), bot.think(duel) if bot else _read("p2_")])


## 双人 → 简单 → 普通 → 困难 → 双人，换了就重新开始。
func switch_foe() -> void:
	var next := bot.level + 1 if bot else 0
	bot = Bot.new(1, next) if next < Bot.LEVELS.size() else null
	_hud.bot = bot
	duel.rematch()


func advance(inputs: Array[FighterInput]) -> void:
	duel.step(inputs)
	for e in duel.events:
		_effects.on_event(e, TEAM_COLORS[e[3]])
		if e[0] == "death":
			_shake = 11.0
	_sync()
	_effects.tick()
	_hud.queue_redraw()
	_shake = move_toward(_shake, 0.0, 0.5)
	_stage.position = Vector2(randf_range(-_shake, _shake), randf_range(-_shake, _shake))


func _read(prefix: String) -> FighterInput:
	var i := FighterInput.new()
	i.move = int(Input.is_action_pressed(prefix + "right")) - int(Input.is_action_pressed(prefix + "left"))
	i.jump = Input.is_action_just_pressed(prefix + "jump")
	i.jump_held = Input.is_action_pressed(prefix + "jump")
	i.slash = Input.is_action_just_pressed(prefix + "slash")
	i.throw = Input.is_action_just_pressed(prefix + "throw")
	i.dash = Input.is_action_just_pressed(prefix + "dash")
	i.blink = Input.is_action_just_pressed(prefix + "blink")
	return i


func _sync() -> void:
	if _shown_fighters != duel.fighters:
		_rebuild()
	for team in 2:
		_living[team].visible = not duel.fallen[team]
		_living[team].follow(duel.fighters[team].pose)
	for i in duel.ghosts.size():
		_shades[i].visible = duel.ghosts[i].alive
		if duel.ghosts[i].alive:
			_shades[i].follow(duel.ghosts[i].pose)


## 新的一局：换上新的真人和影子。
func _rebuild() -> void:
	_shown_fighters = duel.fighters.duplicate()
	for v: NinjaView in _living + _shades:
		v.queue_free()
	_living.clear()
	_shades.clear()
	for team in 2:
		_living.append(NinjaView.new(TEAM_COLORS[team], false, duel.fighters[team].pose))
		_fighter_layer.add_child(_living[team])
	for g in duel.ghosts:
		_shades.append(NinjaView.new(TEAM_COLORS[g.team], true, g.pose))
		_ghost_layer.add_child(_shades.back())
