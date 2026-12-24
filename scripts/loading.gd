extends Control

@onready var progress_bar: ProgressBar = $VBoxContainer/ProgressBar
@onready var status_label: Label = $VBoxContainer/Label

const NEXT_SCENE := "res://scenes/main.tscn"
var progress: Array = []

func _ready() -> void:
	# 開始在背景非同步載入主遊戲場景，不會卡死動畫
	ResourceLoader.load_threaded_request(NEXT_SCENE)

func _process(_delta: float) -> void:
	var status := ResourceLoader.load_threaded_get_status(NEXT_SCENE, progress)
	
	match status:
		ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			var percent := progress[0] * 100.0
			progress_bar.value = percent
			status_label.text = "載入中... %d%%" % int(percent)
		ResourceLoader.THREAD_LOAD_LOADED:
			progress_bar.value = 100.0
			status_label.text = "載入完成！"
			var packed_scene := ResourceLoader.load_threaded_get(NEXT_SCENE)
			get_tree().change_scene_to_packed(packed_scene)
		ResourceLoader.THREAD_LOAD_FAILED:
			status_label.text = "載入失敗，請重啟遊戲"
