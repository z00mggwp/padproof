extends SceneTree
## godot --headless --path . -s tests/run.gd

const Checker := preload("res://addons/padproof/checker.gd")
const PLAIN := {"layout": Vector2(1280, 800), "scale": 1.0}

var checker := Checker.new()
var failed := 0
var count := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	for method in get_method_list():
		if method.name.begins_with("test_"):
			count += 1
			var before := failed
			await call(method.name)
			print("%s %s" % ["ok  " if failed == before else "FAIL", method.name.trim_prefix("test_").replace("_", " ")])
	checker.close()
	print("%d tests, %d wrong" % [count, failed])
	quit(1 if failed or count < 15 else 0)


func same(got: Variant, wanted: Variant) -> void:
	if got != wanted:
		failed += 1
		printerr("  got %s, wanted %s" % [got, wanted])


## The kinds of problems with the names of the controls, without `no_start`.
func found(scene: Node, size := PLAIN) -> Array:
	await checker.check(scene, root, size)
	scene.free()
	return checker.problems.filter(func(p: Dictionary) -> bool: return p.kind != "no_start") \
		.map(func(p: Dictionary) -> String: return "%s %s" % [p.kind, p.name])


func page() -> Control:
	var control := Control.new()
	control.name = "Page"
	control.set_anchors_preset(Control.PRESET_FULL_RECT)
	return control


func put(parent: Node, control: Control, name: String, at := Vector2(100, 100), size := Vector2(300, 60)) -> Control:
	control.name = name
	control.position = at
	control.size = size
	if "text" in control:
		control.text = name
	parent.add_child(control)
	return control


func test_good_menu() -> void:
	var menu := page()
	for i in 3:
		put(menu, Button.new(), "Button%d" % i, Vector2(100, 100 + i * 100))
	same(await found(menu), [])
	same(checker.controls, 3)
	same(checker.links.size(), 4)


func test_button_without_focus() -> void:
	var menu := page()
	put(menu, Button.new(), "Play")
	put(menu, Button.new(), "Mute", Vector2(100, 300)).focus_mode = Control.FOCUS_NONE
	put(menu, Button.new(), "Click", Vector2(100, 500)).focus_mode = Control.FOCUS_CLICK
	same(await found(menu), ["unfocusable Mute", "unfocusable Click"])


func test_disabled_and_hidden_are_left_out() -> void:
	var menu := page()
	put(menu, Button.new(), "Play")
	var off: Button = put(menu, Button.new(), "Off", Vector2(100, 300))
	off.focus_mode = Control.FOCUS_NONE
	off.disabled = true
	var hidden := put(menu, Button.new(), "Hidden", Vector2(100, 500))
	hidden.focus_mode = Control.FOCUS_NONE
	hidden.hide()
	same(await found(menu), [])


func test_button_nobody_leads_to() -> void:
	var menu := page()
	var play := put(menu, Button.new(), "Play")
	put(menu, Button.new(), "Credits", Vector2(700, 100))
	for side in 4:
		play.set_focus_neighbor(side, ^".")
	same(await found(menu), ["unreachable Credits"])


func test_neighbors_that_are_set() -> void:
	var menu := page()
	var play := put(menu, Button.new(), "Play")
	put(menu, Button.new(), "Credits", Vector2(700, 100))
	for side in 4:
		play.set_focus_neighbor(side, ^"../Credits")
	same(await found(menu), [])


func test_spin_box_and_slider() -> void:
	var menu := page()
	put(menu, Button.new(), "Play")
	put(menu, SpinBox.new(), "Amount", Vector2(100, 300))
	put(menu, HSlider.new(), "Volume", Vector2(100, 500))
	same(await found(menu), [])
	same(checker.controls, 3)


func test_start() -> void:
	var menu := page()
	put(menu, Button.new(), "Play")
	await checker.check(menu, root, PLAIN)
	same(checker.problems.map(func(p: Dictionary) -> String: return p.kind), ["no_start"])
	var script := GDScript.new()
	script.source_code = "extends Control\nfunc _ready():\n\tget_child(0).grab_focus()\n"
	script.reload()
	menu.set_script(script)
	await checker.check(menu, root, PLAIN)
	same(checker.problems, [])
	menu.free()


func test_scripts_do_not_run() -> void:
	var menu := page()
	var script := GDScript.new()
	script.source_code = "extends Control\nfunc _ready():\n\tEngine.set_meta('ran', true)\n"
	script.reload()
	menu.set_script(script)
	put(menu, Button.new(), "Play")
	await found(menu)
	same(Engine.has_meta("ran"), false)


func test_no_mark() -> void:
	var menu := page()
	put(menu, Button.new(), "Play").add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	same(await found(menu), ["no_mark Play"])


func test_text_size() -> void:
	var menu := page()
	for size: int in [8, 9, 11, 12]:
		put(menu, Label.new(), "Size%d" % size, Vector2(100, size * 40)).add_theme_font_size_override("font_size", size)
	same(await found(menu), ["tiny Size8", "small Size9", "small Size11"])


func test_text_of_a_scaled_game() -> void:
	var menu := page()
	put(menu, Label.new(), "Small").add_theme_font_size_override("font_size", 12)
	put(menu, Label.new(), "Fine", Vector2(100, 300)).add_theme_font_size_override("font_size", 18)
	same(await found(menu, Checker.measure(Vector2(1920, 1080), "canvas_items", "expand")), ["tiny Small"])
	same(checker.problems[-1].detail, "It is 8 pixels there." if String.num(8.0, 1) == "8" else "It is 8.0 pixels there.")


func test_label_settings() -> void:
	var menu := page()
	var label: Label = put(menu, Label.new(), "Small")
	label.label_settings = LabelSettings.new()
	label.label_settings.font_size = 7
	same(await found(menu), ["tiny Small"])


func test_edge_of_the_screen() -> void:
	var menu := page()
	put(menu, Button.new(), "Play")
	put(menu, Label.new(), "Out", Vector2(1200, 300))
	same(await found(menu), ["outside Out"])


func test_lists_may_be_longer_than_the_screen() -> void:
	var menu := page()
	var scroll := put(menu, ScrollContainer.new(), "Scroll") as ScrollContainer
	scroll.follow_focus = true
	var list := VBoxContainer.new()
	scroll.add_child(list)
	for i in 40:
		put(list, Button.new(), "Row%d" % i)
	same(await found(menu), [])


func test_longer_languages() -> void:
	var menu := page()
	var box := put(menu, Panel.new(), "Box", Vector2(100, 100), Vector2(200, 60))
	var label := put(box, Label.new(), "Name", Vector2(5, 5), Vector2(10, 10)) as Label
	label.text = "Twenty letters here!!"
	var room := put(menu, Label.new(), "Room", Vector2(100, 300))
	room.text = "Twenty letters here!!"
	same(await found(menu), ["longer Name"])


func test_text_in_a_narrow_button() -> void:
	var menu := page()
	var button := put(menu, Button.new(), "Play", Vector2(100, 100), Vector2(110, 60)) as Button
	button.text = "Save game"
	button.clip_text = true
	same(await found(menu), ["longer Play"])


func test_scene_stays_as_it_is() -> void:
	var menu := page()
	var button := put(menu, Button.new(), "Play") as Button
	await checker.check(menu, root, PLAIN)
	same([button.text, button.position, button.size, menu.theme == null, menu.is_inside_tree()], ["Play", Vector2(100, 100), Vector2(300, 60), true, false])
	menu.free()


func test_canvas_layers() -> void:
	var game := Node2D.new()
	game.name = "Game"
	var layer := CanvasLayer.new()
	game.add_child(layer)
	var menu := page()
	layer.add_child(menu)
	put(menu, Button.new(), "Play").focus_mode = Control.FOCUS_NONE
	same(await found(game), ["unfocusable Play"])


func test_default_size_of_a_theme() -> void:
	var menu := page()
	menu.theme = Theme.new()
	menu.theme.default_font_size = 10
	put(menu, Button.new(), "Play")
	same(await found(menu), ["small Play"])


func test_repairs_come_first() -> void:
	var menu := page()
	put(menu, Label.new(), "Small").add_theme_font_size_override("font_size", 10)
	put(menu, Label.new(), "Tiny", Vector2(100, 300)).add_theme_font_size_override("font_size", 6)
	same(await found(menu), ["tiny Tiny", "small Small"])


func test_measures() -> void:
	var full_hd := Vector2(1920, 1080)
	same(Checker.measure(full_hd, "disabled", "keep"), PLAIN)
	same(Checker.measure(full_hd, "canvas_items", "keep").layout, full_hd)
	same(Checker.measure(full_hd, "canvas_items", "expand").layout, Vector2(1920, 1200))
	same(Checker.measure(full_hd, "canvas_items", "keep_height").layout, full_hd)
	same(Checker.measure(Vector2(800, 600), "viewport", "expand").layout.round(), Vector2(960, 600))
	same(Checker.measure(Vector2(320, 180), "viewport", "keep", 1.0, true).scale, 4.0)


func test_demo() -> void:
	var scene: Node = load("res://demo/menu.tscn").instantiate()
	same(await found(scene, Checker.measure_project()),
		["unfocusable Settings", "unreachable Credits", "tiny Version", "small Hint"])
