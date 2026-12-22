extends SceneTree
## Reads every script of the game and of the tools anew, so Godot's compiler says what it has to say about each: for tools/warnings.sh.

const WHERE: Array[String] = ["res://scripts", "res://scenes", "res://tools", "res://addons/build_stamp"]


func _initialize() -> void:
	var read := 0
	for folder in WHERE:
		read += _read(folder)
	print("%d scripts read" % read)
	quit()


func _read(folder: String) -> int:
	var read := 0
	for file in DirAccess.get_files_at(folder):
		if file.ends_with(".gd") and folder + "/" + file != (get_script() as Script).resource_path:   # (not itself: it is running)
			ResourceLoader.load(folder + "/" + file, "", ResourceLoader.CACHE_MODE_IGNORE)
			read += 1
	for sub in DirAccess.get_directories_at(folder):
		read += _read(folder + "/" + sub)
	return read
