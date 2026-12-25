extends SceneTree
## Writes the comic's version of every shader of the game again (tools/comic/writer/writer.gd says when that happens by itself).
##   godot --headless --path . -s res://tools/comic/write.gd -- --lab-defaults


func _init() -> void:
	var w: RefCounted = load("res://tools/comic/writer/writer.gd").new()
	var wrote: PackedStringArray = w.freshen("all" in OS.get_cmdline_user_args())
	for f: String in wrote:
		print("  ", f)
	print("%d written, %d in all" % [wrote.size(), w.list().size()])
	quit(1 if not w.problems.is_empty() else 0)
