"""Writes demo/menu.tscn: the menu of a game that does not exist, with one of every mistake."""
def box(name, color, border=None):
    lines = [f'[sub_resource type="StyleBoxFlat" id="{name}"]', "content_margin_left = 36.0", "content_margin_top = 14.0",
             "content_margin_right = 36.0", "content_margin_bottom = 14.0", f"bg_color = Color({color})"]
    if border:
        lines += [f"border_width_{s} = 4" for s in ("left", "top", "right", "bottom")] + [f"border_color = Color({border})", "draw_center = false"]
    lines += [f"corner_radius_{c} = 10" for c in ("top_left", "top_right", "bottom_right", "bottom_left")]
    return "\n".join(lines)

out = ["[gd_scene format=3]", box("normal", "0.13, 0.2, 0.33, 1"), box("hover", "0.18, 0.28, 0.45, 1"),
       box("focus", "1, 1, 1, 1", "0.98, 0.8, 0.45, 1"), box("card", "0.1, 0.15, 0.26, 1"),
       '[sub_resource type="Theme" id="theme"]\ndefault_font_size = 34\nButton/colors/font_color = Color(0.93, 0.95, 1, 1)\n'
       'Button/styles/focus = SubResource("focus")\nButton/styles/hover = SubResource("hover")\n'
       'Button/styles/normal = SubResource("normal")\nButton/styles/pressed = SubResource("hover")\n'
       'Label/colors/font_color = Color(0.93, 0.95, 1, 1)']

def node(name, kind, parent=None, **props):
    head = f'[node name="{name}" type="{kind}"' + (f' parent="{parent}"' if parent else "") + "]"
    out.append("\n".join([head] + [f"{k.replace('__', '/')} = {v}" for k, v in props.items()]))

def at(x, y, w, h, ax=0.0, ay=0.0):
    return dict(layout_mode=1 if ax or ay else 0, anchor_left=ax, anchor_top=ay, anchor_right=ax, anchor_bottom=ay,
                offset_left=float(x), offset_top=float(y), offset_right=float(x + w), offset_bottom=float(y + h))

full = dict(layout_mode=3, anchors_preset=15, anchor_right=1.0, anchor_bottom=1.0)
node("Menu", "Control", **full, theme='SubResource("theme")')
node("Night", "ColorRect", ".", layout_mode=1, anchors_preset=15, anchor_right=1.0, anchor_bottom=1.0, color="Color(0.05, 0.08, 0.16, 1)")
node("Beam", "Polygon2D", ".", color="Color(0.98, 0.8, 0.45, 0.13)", polygon="PackedVector2Array(1330, 470, 2400, 60, 2400, 620, 1330, 510)")
node("Tower", "Polygon2D", ".", color="Color(0.75, 0.8, 0.9, 1)", polygon="PackedVector2Array(1270, 540, 1390, 540, 1430, 1200, 1230, 1200)")
node("Stripe", "Polygon2D", ".", color="Color(0.87, 0.33, 0.33, 1)", polygon="PackedVector2Array(1260, 700, 1400, 700, 1410, 860, 1250, 860)")
node("Lamp", "Polygon2D", ".", color="Color(0.98, 0.8, 0.45, 1)", polygon="PackedVector2Array(1285, 440, 1375, 440, 1375, 540, 1285, 540)")
node("Roof", "Polygon2D", ".", color="Color(0.87, 0.33, 0.33, 1)", polygon="PackedVector2Array(1330, 370, 1400, 440, 1260, 440)")
node("Title", "Label", ".", **at(160, 150, 900, 130), theme_override_font_sizes__font_size=96, text='"The Last Keeper"')
node("Buttons", "VBoxContainer", ".", **at(160, 340, 460, 420), theme_override_constants__separation=20)
rows = [("Continue", "Continue", {}), ("NewGame", "New game", {}), ("Settings", "Settings", dict(focus_mode=0)), ("Quit", "Quit", {})]
for name, text, extra in rows:
    extra = dict(extra)
    if name != "Settings":
        extra.update(focus_neighbor_left='NodePath(".")', focus_neighbor_right='NodePath(".")')
    if name == "Continue":
        extra["focus_neighbor_top"] = 'NodePath("../Quit")'
    if name == "Quit":
        extra["focus_neighbor_bottom"] = 'NodePath("../Continue")'
    node(name, "Button", "Buttons", layout_mode=2, **extra, text=f'"{text}"', alignment=0)
node("Credits", "Button", ".", **at(-300, 60, 220, 84, 1.0, 0.0), text='"Credits"')
node("Version", "Label", ".", **at(160, -70, 200, 24, 0.0, 1.0), theme_override_font_sizes__font_size=12, text='"Version 0.9.2, early access"')
node("Hint", "Label", ".", **at(160, -130, 360, 30, 0.0, 1.0), theme_override_font_sizes__font_size=17, text='"Your progress is saved at every lamp"')
open("demo/menu.tscn", "w", encoding="utf8", newline="\n").write("\n\n".join(out) + "\n")
