extends Node3D

@export var move_speed: float = 0.015
@export var zoom_speed: float = 0.04
@export var min_zoom: float = 6.0
@export var max_zoom: float = 20.0
@export var map_limit: Vector2 = Vector2(15.0, 15.0)

@onready var camera: Camera3D = $Camera3D

var _touches: Dictionary = {}
var _last_pinch_dist: float = 0.0
var _target_zoom: float = 12.0
var _target_pos: Vector3

func _ready() -> void:
	_target_pos = global_position
	# 設定為正交投影，消除 3D 透視感，做出 2.5D 繪本效果
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = _target_zoom
	# 經典《卡通農場》俯角
	rotation_degrees = Vector3(0, 45, 0)
	camera.rotation_degrees = Vector3(-35.264, 0, 0)

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed:
			_touches[event.index] = event.position
		else:
			_touches.erase(event.index)
			_last_pinch_dist = 0.0
			
	elif event is InputEventScreenDrag:
		_touches[event.index] = event.position
		
		# 單指拖曳：平移地圖
		if _touches.size() == 1:
			var drag = event.relative
			var right = global_transform.basis.x
			var forward = global_transform.basis.z
			_target_pos -= (right * drag.x + forward * drag.y) * move_speed * (_target_zoom / 10.0)
			_target_pos.x = clamp(_target_pos.x, -map_limit.x, map_limit.x)
			_target_pos.z = clamp(_target_pos.z, -map_limit.y, map_limit.y)
			
		# 雙指捏合：縮放視野
		elif _touches.size() == 2:
			var keys = _touches.keys()
			var dist = _touches[keys[0]].distance_to(_touches[keys[1]])
			if _last_pinch_dist > 0.0:
				var delta = _last_pinch_dist - dist
				_target_zoom = clamp(_target_zoom + delta * zoom_speed, min_zoom, max_zoom)
			_last_pinch_dist = dist

func _process(delta: float) -> void:
	# 讓移動與縮放有絲滑的阻尼手感
	global_position = global_position.lerp(_target_pos, delta * 10.0)
	camera.size = lerp(camera.size, _target_zoom, delta * 10.0)
