extends SceneTree
## godot --headless --path . -s addons/padproof/cli.gd -- [scene.tscn ...]
## Without a name it checks every scene of the project. Ends with 1 if there is something to repair.

const Checker := preload("checker.gd")


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var scenes := OS.get_cmdline_user_args()
	if scenes.is_empty():
		scenes = _find("res://")
	var checker := Checker.new()
	var broken := 0
	var menus := 0
	for path in scenes:
		var packed := load(path) as PackedScene if ResourceLoader.exists(path) else null
		if not packed:
			printerr("%s: cannot be opened" % path)
			broken += 1
			continue
		var scene := packed.instantiate()
		await checker.check(scene, root)
		scene.free()
		if checker.controls:
			menus += 1
		if checker.problems:
			print(path)
		for problem in checker.problems:
			broken += int(problem.broken)
			print("  %s %s: %s. %s" % ["x" if problem.broken else "?", problem.path, Checker.TITLES[problem.kind],
				(problem.detail + " " + Checker.EFFECTS[problem.kind]).strip_edges()])
	checker.close()
	print("%d scenes checked, %d with a menu, %d to repair" % [scenes.size(), menus, broken])
	quit(1 if broken else 0)


func _find(folder: String) -> PackedStringArray:
	var found := PackedStringArray()
	for file in DirAccess.get_files_at(folder):
		if file.get_extension() in ["tscn", "scn"]:
			found.append(folder.path_join(file))
	for name in DirAccess.get_directories_at(folder):
		if name != "addons" and not name.begins_with("."):
			found.append_array(_find(folder.path_join(name)))
	return found
