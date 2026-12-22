@tool
extends EditorPlugin
## Only for the pictures: opens the demo, looks at it with Pad Proof and repairs what it can.


func _enter_tree() -> void:
	_run.call_deferred()


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func _shoot(name: String) -> void:
	await _wait(2)
	OS.execute("import", ["-window", "root", OS.get_environment("SHOTS").path_join(name + ".png")])


func _run() -> void:
	await _wait(5)
	EditorInterface.open_scene_from_path("res://demo/menu.tscn")
	EditorInterface.distraction_free_mode = true
	await _wait(2)
	EditorInterface.set_main_screen_editor("Pad Proof")
	await _shoot("found")
	var panel := EditorInterface.get_base_control().find_children("PadProof", "HBoxContainer", true, false)[0]
	print("the panel is in ", panel.get_parent().get_class(), ", busy: ", panel.busy)
	panel._pick(1)
	panel._fix(panel.checker.problems)
	await _wait(1)
	var button: Control = EditorInterface.get_edited_scene_root().get_node("Buttons/Settings")
	print("focus mode after the repair: ", button.focus_mode)
	await _shoot("fixed")
	print("problems left: ", panel.checker.problems.size())
	get_tree().quit()
