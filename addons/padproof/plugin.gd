@tool
extends EditorPlugin

const Panel := preload("panel.gd")

var panel: Panel


func _enter_tree() -> void:
	panel = Panel.new()
	panel.undo = get_undo_redo()
	EditorInterface.get_editor_main_screen().add_child(panel)
	_make_visible(false)
	scene_changed.connect(_on_scene_changed)


func _exit_tree() -> void:
	if panel:
		panel.queue_free()


func _has_main_screen() -> bool:
	return true


func _make_visible(visible: bool) -> void:
	if panel:
		panel.visible = visible
		if visible:
			panel.check()


func _get_plugin_name() -> String:
	return "Pad Proof"


func _get_plugin_icon() -> Texture2D:
	return preload("icon.svg")


func _on_scene_changed(_root: Node) -> void:
	if panel.visible:
		panel.check()
