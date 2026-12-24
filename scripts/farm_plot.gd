extends Area3D

enum PlotState { EMPTY, GROWING, READY }

@export var grow_time: float = 5.0 # 測試用 5 秒成熟
@export var crop_mesh: Node3D      # 拖入你的作物 3D 模型

var state: PlotState = PlotState.EMPTY
var _timer: float = 0.0

signal crop_harvested(crop_name: String)

func _ready() -> void:
	input_event.connect(_on_input_event)
	_update_visual()

func _process(delta: float) -> void:
	if state == PlotState.GROWING:
		_timer += delta
		# 讓作物從土裡慢慢長大（帶有可愛的 Q 彈生長感）
		var progress = clamp(_timer / grow_time, 0.1, 1.0)
		if crop_mesh:
			crop_mesh.scale = Vector3.ONE * progress
		if _timer >= grow_time:
			state = PlotState.READY
			_update_visual()

func _on_input_event(_camera: Node, event: InputEvent, _pos: Vector3, _normal: Vector3, _idx: int) -> void:
	if (event is InputEventScreenTouch and event.pressed) or (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT):
		match state:
			PlotState.EMPTY:
				plant()
			PlotState.READY:
				harvest()

func plant() -> void:
	state = PlotState.GROWING
	_timer = 0.0
	_update_visual()

func harvest() -> void:
	state = PlotState.EMPTY
	crop_harvested.emit("wheat") # 發送收成訊號（之後可接金幣/倉庫系統）
	_update_visual()

func _update_visual() -> void:
	if not crop_mesh:
		return
	match state:
		PlotState.EMPTY:
			crop_mesh.visible = false
		PlotState.GROWING:
			crop_mesh.visible = true
		PlotState.READY:
			crop_mesh.visible = true
			crop_mesh.scale = Vector3.ONE * 1.15 # 成熟時稍微放大提醒玩家
