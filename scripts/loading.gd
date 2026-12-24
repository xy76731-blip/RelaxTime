extends Control

@onready var progress_bar: ProgressBar = $VBoxContainer/ProgressBar
@onready var status_label: Label = $VBoxContainer/Label

const NEXT_SCENE := "res://scenes/main.tscn"
var _timer: float = 0.0
var _duration: float = 1.2 # 顯示載入畫面的秒數（可依喜好調整）

func _ready() -> void:
	# 開始背景載入
	ResourceLoader.load_threaded_request(NEXT_SCENE)

func _process(delta: float) -> void:
	_timer += delta
	var fake_progress := clampf((_timer / _duration) * 100.0, 0.0, 100.0)
	progress_bar.value = fake_progress
	status_label.text = "Loading... %d%%" % int(fake_progress)
	
	# 時間到就強制檢查並切換進主場景，避免 iOS 上卡在 0%
	if _timer >= _duration:
		var status := ResourceLoader.load_threaded_get_status(NEXT_SCENE)
		if status == ResourceLoader.THREAD_LOAD_LOADED:
			var packed_scene := ResourceLoader.load_threaded_get(NEXT_SCENE)
			get_tree().change_scene_to_packed(packed_scene)
		else:
			# 如果 threaded 載入卡住，直接改用一般切換方式進入土地
			get_tree().change_scene_to_file(NEXT_SCENE)
