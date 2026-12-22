@tool
extends Control
## The screen of a handheld with the scene on it, the problems and the ways between the controls.

const BAD := Color("ff5d6c")
const ADVICE := Color("ffc24b")
const WAY := Color("49d3c5")

signal picked(index: int)

var checker: RefCounted
var show_ways := true
var current := -1


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	clip_contents = true


func _screen() -> Rect2:
	var room := size - Vector2.ONE * 72
	var fit := minf(room.x / 1280.0, room.y / 800.0)
	var screen := Vector2(1280, 800) * maxf(fit, 0.05)
	return Rect2((size - screen) / 2, screen)


## From the pixels of the layout to those of this control.
func _place() -> Transform2D:
	var screen := _screen()
	var by: float = checker.scale * screen.size.x / 1280.0
	return Transform2D(0, Vector2(by, by), 0, screen.position + (screen.size - checker.layout * by) / 2)


func _draw() -> void:
	var screen := _screen()
	var body := StyleBoxFlat.new()
	body.bg_color = Color("15171c")
	body.set_corner_radius_all(26)
	body.set_expand_margin_all(24)
	body.border_color = Color("343842")
	body.set_border_width_all(2)
	draw_style_box(body, screen)
	draw_rect(screen, Color.BLACK)
	if not checker or not checker.viewport:
		return
	var place := _place()
	draw_texture_rect(checker.viewport.get_texture(), place * Rect2(Vector2.ZERO, checker.layout), false)
	if show_ways:
		for link in checker.links:
			_draw_way(place * link[0], place * link[1])
	var shown := {}
	for index in checker.problems.size():
		var problem: Dictionary = checker.problems[index]
		if not problem.rect.has_area():
			continue
		var color := BAD if problem.broken else ADVICE
		var rect := (place * problem.rect as Rect2).grow(4).intersection(screen.grow(12))
		if index == current:
			draw_rect(rect, Color(color, 0.25))
		draw_rect(rect, color, false, 3 if index == current else 2)
		# several problems of one control: their numbers side by side
		var count: int = shown.get(problem.path, 0)
		shown[problem.path] = count + 1
		_draw_number(rect.position + Vector2(count * 24 - 9, 0), index + 1, color)


func _draw_way(from: Rect2, to: Rect2) -> void:
	var a := from.get_center()
	var b := to.get_center()
	var way := (b - a).normalized()
	a = _edge(from, way)
	b = _edge(to, -way)
	if a.distance_to(b) < 3:
		return
	draw_line(a, b, WAY, 2, true)
	var side := way.orthogonal() * 4.5
	draw_colored_polygon([b, b - way * 9 + side, b - way * 9 - side], WAY)


func _edge(rect: Rect2, way: Vector2) -> Vector2:
	var half := rect.size / 2
	var by := INF
	if absf(way.x) > 0.001:
		by = half.x / absf(way.x)
	if absf(way.y) > 0.001:
		by = minf(by, half.y / absf(way.y))
	return rect.get_center() + way * (by if by != INF else 0.0)


func _draw_number(at: Vector2, number: int, color: Color) -> void:
	draw_circle(at, 11, color)
	var font := get_theme_default_font()
	draw_string(font, at + Vector2(-11, 5), str(number), HORIZONTAL_ALIGNMENT_CENTER, 22, 14, Color("15171c"))


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT and checker and checker.viewport:
		var at: Vector2 = _place().affine_inverse() * event.position
		for index in checker.problems.size():
			if checker.problems[index].rect.grow(6).has_point(at):
				picked.emit(index)
				return
