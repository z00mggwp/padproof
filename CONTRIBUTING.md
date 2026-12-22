# Contributing

The checks are in `addons/padproof/checker.gd`, the screen in the editor is `panel.gd` with `preview.gd`, and the command
is `cli.gd`. To try a change, open this folder in Godot 4.3 or later: it is a project with a menu full of mistakes.

Run the tests with

    godot --headless --path . --import
    godot --headless --path . -s tests/run.gd

A new check needs a title and an effect in `checker.gd`, a test that finds the mistake, and one that does not find it in
a good menu. A check that is often wrong is worse than none. `demo/menu.tscn` is written by `tests/make_demo.py`.
