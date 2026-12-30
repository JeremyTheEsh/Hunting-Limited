extends Node
## Starts first. If a small update file sits beside the game, it is laid over the base files before anything loads.
## Keep this file free of references to the game's own scripts, or they would load before the update does.
func _ready() -> void:
	if OS.has_feature("template"):
		var f := OS.get_executable_path().get_base_dir().path_join("update.pck")
		if FileAccess.file_exists(f) and not ProjectSettings.load_resource_pack(f, true): push_warning("update.pck could not be read, running without it")
	get_tree().change_scene_to_file.call_deferred("res://main.tscn")
