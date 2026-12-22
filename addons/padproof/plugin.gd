@tool
extends EditorPlugin

const View := preload("panel.gd")
# not a file: that one would not be imported yet when the add-on starts for the first time
const ICON := '<svg xmlns="http://www.w3.org/2000/svg" width="16" height="16"><path fill="#e0e0e0" fill-rule="evenodd" d="M4.5 3h7A4.5 4.5 0 0 1 16 7.5v3a2.5 2.5 0 0 1-4.6 1.3L10.800 11H5.200l-.6.800A2.500 2.500 0 0 1 0 10.500v-3A4.500 4.500 0 0 1 4.500 3zM4 5v1.500H2.500v1.500H4v1.500h1.500V8H7V6.500H5.500V5zm7.500 0a1 1 0 1 0 0 2 1 1 0 0 0 0-2zm-1.500 2.500a1 1 0 1 0 0 2 1 1 0 0 0 0-2z"/></svg>'

var panel: View
var icon: Texture2D


func _enter_tree() -> void:
	panel = View.new()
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
		panel.visible = visible # it checks when it is shown


func _get_plugin_name() -> String:
	return "Pad Proof"


func _get_plugin_icon() -> Texture2D:
	if not icon:
		var image := Image.new()
		image.load_svg_from_string(ICON, EditorInterface.get_editor_scale())
		icon = ImageTexture.create_from_image(image)
	return icon


func _on_scene_changed(_root: Node) -> void:
	if panel.is_visible_in_tree():
		panel.check()
