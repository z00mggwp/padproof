@tool
extends RefCounted
## Lays a scene out as on a Steam Deck and looks for what a controller cannot do there.
## Works on a copy without scripts: nothing of the game runs, and the scene stays as it is.

const SCREEN := Vector2(1280, 800)
const TINY := 9.0 # Valve's minimum on the Steam Deck
const SMALL := 12.0 # what Valve advises
const LONGER := 1.35 # German and French need about a third more room than English

const TITLES := {
	"unfocusable": "A controller cannot select this",
	"unreachable": "No direction leads here",
	"no_start": "Nothing is selected at the start",
	"no_mark": "You cannot see when it is selected",
	"tiny": "Text is too small for a handheld",
	"small": "Text is hard to read on a handheld",
	"outside": "Cut off by the edge of the screen",
	"longer": "Cut off in longer languages",
}
const EFFECTS := {
	"unfocusable": "Its focus mode is not All, so only a mouse can use it.",
	"unreachable": "Set the focus neighbors of the controls around it.",
	"no_start": "The controller does nothing until a script calls grab_focus() on a control.",
	"no_mark": "Its focus style is empty. Give the theme one, or show it in another way.",
	"tiny": "Valve asks for 9 pixels or more at 1280 x 800.",
	"small": "Valve advises 12 pixels or more at 1280 x 800.",
	"outside": "The Steam Deck is 16:10. Check its anchors.",
	"longer": "With a text a third longer, as in German, it no longer fits.",
}
const BROKEN := ["unfocusable", "unreachable", "tiny", "outside"]

## All of these are in the pixels of `layout`; `scale` turns them into pixels of the screen.
var viewport: SubViewport
var layout := SCREEN
var scale := 1.0
var problems: Array[Dictionary] = [] # kind, path, name, detail, rect, broken
var links: Array[Array] = [] # [from: Rect2, to: Rect2], where the directions lead
var controls := 0 # how many a controller should be able to select

var _root: Node


## The size a game with these settings lays its interface out in on a screen of 1280 x 800,
## and how much it is enlarged then.
static func measure(base: Vector2, mode: String, aspect: String, factor := 1.0, whole := false) -> Dictionary:
	if mode == "disabled":
		return {"layout": SCREEN / factor, "scale": factor}
	var size := base
	var wider := SCREEN.aspect() > base.aspect()
	if wider and aspect in ["keep_height", "expand"]:
		size.x = base.y * SCREEN.aspect()
	elif not wider and aspect in ["keep_width", "expand"]:
		size.y = base.x / SCREEN.aspect()
	var by := minf(SCREEN.x / size.x, SCREEN.y / size.y)
	if whole and by > 1.0:
		by = floorf(by)
		if aspect == "expand":
			size = SCREEN / by
	return {"layout": size / factor, "scale": by * factor}


static func measure_project() -> Dictionary:
	var window := "display/window/"
	return measure(
		Vector2(ProjectSettings.get_setting(window + "size/viewport_width"), ProjectSettings.get_setting(window + "size/viewport_height")),
		ProjectSettings.get_setting(window + "stretch/mode", "disabled"),
		ProjectSettings.get_setting(window + "stretch/aspect", "keep"),
		ProjectSettings.get_setting(window + "stretch/scale", 1.0),
		ProjectSettings.get_setting(window + "stretch/scale_mode", "fractional") == "integer")


## Checks a scene. `host` must be in the tree; the copy stays in it until `close()`.
func check(scene: Node, host: Node, size := {}) -> void:
	close()
	problems = []
	links = []
	if size.is_empty():
		size = measure_project()
	layout = size.layout
	scale = size.scale

	var grabs := _grabs_focus(scene)
	_root = scene.duplicate(0) # neither scripts nor signals
	viewport = SubViewport.new()
	viewport.size = Vector2i(layout.round())
	viewport.disable_3d = true
	viewport.process_mode = Node.PROCESS_MODE_DISABLED
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	viewport.add_child(_root)
	_use_game_theme(_root)
	host.add_child(viewport)
	await _settle(host)

	var all: Array[Control] = []
	_collect(_root, all)
	await _check_focus(all, grabs, host)
	var inside: Array[Control] = []
	for control in all:
		_check_text(control)
		if not (_is_used(control) or _text(control)) or _scrolls(control):
			continue
		if _fits_screen(control):
			inside.append(control)
		else:
			_add("outside", control)
	await _check_longer(inside, host)
	problems = problems.filter(func(p: Dictionary) -> bool: return p.broken) \
		+ problems.filter(func(p: Dictionary) -> bool: return not p.broken)


func close() -> void:
	if is_instance_valid(viewport):
		viewport.queue_free()
	viewport = null
	_root = null


func _settle(host: Node) -> void:
	for i in 3: # containers in containers need more than one
		await host.get_tree().process_frame


func _add(kind: String, control: Control, detail := "") -> void:
	problems.append({
		"kind": kind,
		"path": _root.get_path_to(control) if control else NodePath("."),
		"name": String(control.name) if control else String(_root.name),
		"detail": detail,
		"rect": _rect(control) if control else Rect2(),
		"broken": kind in BROKEN,
	})


func _rect(control: Control) -> Rect2:
	return control.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, control.size)


## Visible controls in the order of the tree, without those in windows of their own.
func _collect(node: Node, into: Array[Control]) -> void:
	if node is Window:
		return
	if node is Control and node.is_visible_in_tree():
		into.append(node)
	for child in node.get_children():
		_collect(child, into)


# In the editor a copy would get the editor's own theme.
func _use_game_theme(node: Node) -> void:
	if node is Control:
		var theme: Theme = ThemeDB.get_default_theme().duplicate()
		for other: Theme in [ThemeDB.get_project_theme(), node.theme]:
			if not other:
				continue
			# the defaults of a theme win over all that the themes below it say about single types
			if other.has_default_font():
				theme.default_font = other.default_font
				for type in theme.get_font_type_list():
					for name in theme.get_font_list(type):
						theme.clear_font(name, type)
			if other.has_default_font_size():
				theme.default_font_size = other.default_font_size
				for type in theme.get_font_size_type_list():
					for name in theme.get_font_size_list(type):
						theme.clear_font_size(name, type)
			theme.merge_with(other)
		if not theme.has_default_font():
			theme.default_font = ThemeDB.fallback_font
		if not theme.has_default_font_size():
			theme.default_font_size = ThemeDB.fallback_font_size
		node.theme = theme
		return
	for child in node.get_children():
		_use_game_theme(child)


func _grabs_focus(node: Node) -> bool:
	var script: Variant = node.get_script()
	while script is Script:
		if "grab_focus" in script.source_code or "GrabFocus" in script.source_code:
			return true
		script = script.get_base_script()
	for child in node.get_children():
		if _grabs_focus(child):
			return true
	return false


## A control that the player is meant to use.
func _is_used(control: Control) -> bool:
	if control is BaseButton and control.disabled:
		return false
	if control is LineEdit and not control.editable:
		return false
	return (control is BaseButton or control is Slider or control is SpinBox or control is LineEdit
		or control is TextEdit or control is ItemList or control is Tree or control is TabBar)


func _check_focus(all: Array[Control], grabs: bool, host: Node) -> void:
	var able: Array[Control] = []
	controls = 0
	for control in all:
		if not _is_used(control):
			continue
		controls += 1
		# a spin box gives the focus to the field in it
		if control.focus_mode == Control.FOCUS_ALL or control is SpinBox:
			able.append(control)
			if _has_no_mark(control):
				_add("no_mark", control)
		elif control.mouse_filter != Control.MOUSE_FILTER_IGNORE:
			_add("unfocusable", control)
	if able.is_empty():
		return
	if not grabs:
		_add("no_start", null, "The first one could be %s." % able[0].name)

	var places := {} # before the lists move
	for control in able:
		places[_focused(control)] = _seen(control)
	var reached := {_focused(able[0]): true}
	var open: Array[Control] = [_focused(able[0])]
	while open:
		var from: Control = open.pop_front()
		if _follow(from): # as in the game, where the list moves along
			await _settle(host)
		for side: Side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
			var to := from.find_valid_focus_neighbor(side)
			if not to or to == from:
				continue
			if places.get(from, Rect2()).has_area() and places.get(to, Rect2()).has_area():
				links.append([places[from], places[to]])
			if to not in reached:
				reached[to] = true
				open.append(to)
	for control in able:
		if _focused(control) not in reached:
			_add("unreachable", control, "Starting from %s." % able[0].name)


## The part of a control that its scroll containers show.
func _seen(control: Control) -> Rect2:
	var rect := _rect(control)
	var parent := control.get_parent()
	while parent is Control:
		if parent is ScrollContainer:
			rect = rect.intersection(_rect(parent))
		parent = parent.get_parent()
	return rect


func _follow(control: Control) -> bool:
	var parent := control.get_parent()
	while parent is Control:
		if parent is ScrollContainer and parent.follow_focus:
			var before := Vector2(parent.scroll_horizontal, parent.scroll_vertical)
			parent.ensure_control_visible(control)
			return before != Vector2(parent.scroll_horizontal, parent.scroll_vertical)
		parent = parent.get_parent()
	return false


func _focused(control: Control) -> Control:
	return control.get_line_edit() if control is SpinBox else control


func _has_no_mark(control: Control) -> bool:
	return (control is Button or control is LineEdit or control is TextEdit or control is ItemList
		or control is Tree) and control.get_theme_stylebox("focus") is StyleBoxEmpty


func _text(control: Control) -> String:
	if control is RichTextLabel:
		return control.get_parsed_text()
	if control is LineEdit:
		return control.text if control.text else control.placeholder_text
	if control is Label or control is Button or control is LinkButton:
		return control.text
	return ""


func _check_text(control: Control) -> void:
	if not _text(control).strip_edges():
		return
	var size: int
	if control is Label and control.label_settings:
		size = control.label_settings.font_size
	else:
		size = control.get_theme_font_size("normal_font_size" if control is RichTextLabel else "font_size")
	var pixels := size * control.get_global_transform_with_canvas().get_scale().y * scale
	if pixels < SMALL - 0.05:
		_add("tiny" if pixels < TINY - 0.05 else "small", control, "It is %s pixels there." % String.num(pixels, 1))


func _scrolls(control: Control) -> bool:
	var parent := control.get_parent()
	while parent is Control:
		if parent is ScrollContainer or parent.clip_contents:
			return true
		parent = parent.get_parent()
	return false


func _fits_screen(control: Control) -> bool:
	return Rect2(Vector2.ZERO, layout).grow(1).encloses(_rect(control))


func _fits_parent(control: Control) -> bool:
	var parent := control.get_parent()
	return not parent is Control or _rect(parent).grow(1).encloses(_rect(control))


func _check_longer(inside: Array[Control], host: Node) -> void:
	var before := {}
	for control in inside:
		if (control is Label or control is Button) and not control is OptionButton and _text(control).strip_edges():
			before[control] = {"text": control.text, "rect": _rect(control), "size": control.size, "parent": _fits_parent(control)}
	for control: Control in before:
		var text: String = control.text
		control.text = (text + " " + text).left(ceili(text.length() * LONGER))
	await _settle(host)
	var cut: Array[Control] = []
	for control: Control in before:
		var clipped: bool = control is Button and control.clip_text and _needs(control) > control.size.x
		if clipped or not _fits_screen(control) or before[control].parent and not _fits_parent(control):
			cut.append(control)
	for control: Control in before:
		control.text = before[control].text
	await _settle(host)
	for control: Control in before: # outside of containers they stay as wide as they were
		if not control.get_parent() is Container:
			control.size = before[control].size
	for control in cut:
		_add("longer", control)
		problems[-1].rect = before[control].rect


func _needs(button: Button) -> float:
	button.clip_text = false
	var width := button.get_combined_minimum_size().x
	button.clip_text = true
	return width
