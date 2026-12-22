@tool
extends HBoxContainer

const Checker := preload("checker.gd")
const Preview := preload("preview.gd")

var undo: EditorUndoRedoManager
var checker := Checker.new()
var busy := false

var _preview: Preview
var _summary: Label
var _hint: Label
var _list: VBoxContainer
var _fix_all: Button
var _rows: Array[PanelContainer] = []


func _init() -> void:
	name = "PadProof"
	size_flags_vertical = SIZE_EXPAND_FILL
	size_flags_horizontal = SIZE_EXPAND_FILL
	set_anchors_preset(PRESET_FULL_RECT)


func _ready() -> void:
	var unit := EditorInterface.get_editor_scale()
	_preview = Preview.new()
	_preview.checker = checker
	_preview.size_flags_horizontal = SIZE_EXPAND_FILL
	_preview.picked.connect(_pick)
	add_child(_preview)

	var margin := MarginContainer.new()
	margin.custom_minimum_size.x = 400 * unit
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, int(14 * unit))
	add_child(margin)
	var side_box := VBoxContainer.new()
	side_box.add_theme_constant_override("separation", int(10 * unit))
	margin.add_child(side_box)

	_summary = Label.new()
	_summary.add_theme_font_size_override("font_size", int(22 * unit))
	_summary.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	side_box.add_child(_summary)
	_hint = _note("")
	side_box.add_child(_hint)

	var buttons := HBoxContainer.new()
	side_box.add_child(buttons)
	var again := Button.new()
	again.text = "Check again"
	again.pressed.connect(check)
	buttons.add_child(again)
	_fix_all = Button.new()
	_fix_all.pressed.connect(func() -> void: _fix(checker.problems))
	buttons.add_child(_fix_all)
	var ways := CheckBox.new()
	ways.text = "Show the ways"
	ways.tooltip_text = "Where the four directions of a controller lead"
	ways.button_pressed = true
	ways.toggled.connect(func(on: bool) -> void:
		_preview.show_ways = on
		_preview.queue_redraw())
	buttons.add_child(ways)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	side_box.add_child(scroll)
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", int(8 * unit))
	scroll.add_child(_list)
	visibility_changed.connect(_on_shown)
	_on_shown()


func _on_shown() -> void:
	if is_visible_in_tree():
		check()


func _exit_tree() -> void:
	checker.close()


func _note(text: String) -> Label:
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.modulate.a = 0.75
	return label


func check() -> void:
	if busy or not is_inside_tree():
		return
	var scene := EditorInterface.get_edited_scene_root()
	if not scene:
		checker.close()
		checker.problems = []
		_show("Open a scene", "Pad Proof checks the scene that is open in the editor. Open one with a menu in it.")
		return
	busy = true
	await checker.check(scene, self)
	busy = false
	if checker.controls == 0 and checker.problems.is_empty():
		_show("No menu in this scene", "There is nothing here to select. Open a scene with buttons, sliders or fields.")
	elif checker.problems.is_empty():
		_show("Ready for a controller", "All %d controls can be reached, and the texts can be read." % checker.controls)
	else:
		var broken := checker.problems.filter(func(p: Dictionary) -> bool: return p.broken).size()
		var advice := checker.problems.size() - broken
		var parts: Array[String] = []
		if broken:
			parts.append("%d to repair" % broken)
		if advice:
			parts.append("%d to look at" % advice)
		_show(", ".join(parts), "%s as on a Steam Deck, 1280 x 800." % scene.name)


func _show(title: String, hint: String) -> void:
	_summary.text = title
	_hint.text = hint
	for row in _list.get_children():
		row.queue_free()
	_rows.clear()
	_preview.current = -1
	var fixable := 0
	for index in checker.problems.size():
		if checker.problems[index].kind == "unfocusable":
			fixable += 1
		_add_row(index)
	_fix_all.visible = fixable > 1
	_fix_all.text = "Fix %d" % fixable
	_preview.queue_redraw()


func _add_row(index: int) -> void:
	var unit := EditorInterface.get_editor_scale()
	var problem := checker.problems[index]
	var color: Color = Preview.BAD if problem.broken else Preview.ADVICE
	var row := PanelContainer.new()
	row.add_theme_stylebox_override("panel", _row_style(false))
	_list.add_child(row)
	_rows.append(row)
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", int(10 * unit))
	row.add_child(line)

	var number := Label.new()
	number.text = str(index + 1)
	number.custom_minimum_size = Vector2(24, 24) * unit
	number.size_flags_vertical = SIZE_SHRINK_BEGIN
	number.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	number.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	number.add_theme_color_override("font_color", Color("15171c"))
	var badge := StyleBoxFlat.new()
	badge.bg_color = color
	badge.set_corner_radius_all(int(12 * unit))
	number.add_theme_stylebox_override("normal", badge)
	line.add_child(number)

	var texts := VBoxContainer.new()
	texts.size_flags_horizontal = SIZE_EXPAND_FILL
	texts.add_theme_constant_override("separation", int(2 * unit))
	line.add_child(texts)
	var title := Label.new()
	title.text = Checker.TITLES[problem.kind]
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	texts.add_child(title)
	var note := _note((problem.detail + " " + Checker.EFFECTS[problem.kind]).strip_edges())
	texts.add_child(note)
	for label: Label in [title, note]: # in line with the link below them
		label.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
	var node := LinkButton.new()
	node.text = problem.name
	node.tooltip_text = "Show %s in the scene" % problem.path
	node.size_flags_horizontal = SIZE_SHRINK_BEGIN
	node.pressed.connect(_go.bind(index))
	node.focus_entered.connect(_pick.bind(index))
	texts.add_child(node)

	if problem.kind == "unfocusable":
		var fix := Button.new()
		fix.text = "Fix"
		fix.tooltip_text = "Set its focus mode to All. Can be undone."
		fix.size_flags_vertical = SIZE_SHRINK_BEGIN
		fix.pressed.connect(func() -> void: _fix([problem]))
		line.add_child(fix)


func _row_style(active: bool) -> StyleBoxFlat:
	var unit := EditorInterface.get_editor_scale()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(1, 1, 1, 0.13 if active else 0.05)
	style.set_corner_radius_all(int(6 * unit))
	style.set_content_margin_all(12 * unit)
	return style


func _pick(index: int) -> void:
	_preview.current = index
	_preview.queue_redraw()
	for i in _rows.size():
		_rows[i].add_theme_stylebox_override("panel", _row_style(i == index))
	(_list.get_parent() as ScrollContainer).ensure_control_visible(_rows[index])


func _go(index: int) -> void:
	var scene := EditorInterface.get_edited_scene_root()
	var node := scene.get_node_or_null(checker.problems[index].path) if scene else null
	if node:
		EditorInterface.get_selection().clear()
		EditorInterface.get_selection().add_node(node)
		EditorInterface.edit_node(node)
		EditorInterface.set_main_screen_editor("2D")


func _fix(which: Array) -> void:
	var scene := EditorInterface.get_edited_scene_root()
	if not scene:
		return
	undo.create_action("Let a controller select it", UndoRedo.MERGE_DISABLE, scene)
	for problem: Dictionary in which:
		var node := scene.get_node_or_null(problem.path)
		if problem.kind == "unfocusable" and node:
			undo.add_do_property(node, "focus_mode", Control.FOCUS_ALL)
			undo.add_undo_property(node, "focus_mode", node.focus_mode)
	undo.commit_action()
	check()
