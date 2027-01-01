extends SceneTree
## Loads every script, scene and shader in the project, so a typing mistake anywhere shows up at once.
var n := 0; var bad := 0
func _look(d: String) -> void:
	if FileAccess.file_exists(d.path_join(".gdignore")): return
	for f in DirAccess.get_files_at(d):
		var p := d.path_join(f); var x := f.get_extension()
		if x not in ["gd", "tscn", "gdshader", "gdshaderinc"] or p == (get_script() as Script).resource_path: continue
		n += 1; var r = ResourceLoader.load(p)
		if r == null or (r is GDScript and not (r as GDScript).can_instantiate()): bad += 1; print("WRONG  ", p, " doesn't load")
		if r is Shader: (r as Shader).get_shader_uniform_list()      # makes the engine really read it, so a mistake in it is printed as a SHADER ERROR
	for s in DirAccess.get_directories_at(d): if not s.begins_with("."): _look(d.path_join(s))
func _initialize() -> void:
	_look("res://"); print("%s %d files loaded, %d broken" % ["ok    " if bad == 0 and n > 30 else "WRONG ", n, bad]); quit(bad)
