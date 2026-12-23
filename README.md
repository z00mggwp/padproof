> **Note:** This project is no longer actively developed. The code and releases stay available.

# Pad Proof

**Can your menu be played with a controller?** Your mouse says yes. A Steam Deck may say no: a button that no direction
leads to, a version number of 8 pixels, a corner that is cut off at 16:10. Pad Proof is an add-on for Godot 4 that finds
these before your players do.

![The demo menu in Pad Proof: a button that cannot be selected, one that no direction leads to, and text that is too small](docs/found.png)

Every number in the picture is a problem in the list. The lines show where the four directions of a controller lead.

## What it finds

| | |
| --- | --- |
| **A controller cannot select this** | The focus mode is not All. One click repairs it, and Ctrl+Z takes it back. |
| **No direction leads here** | It starts at the first control and walks in all four directions, as Godot does it in the game. |
| **Text is too small** | Below 9 pixels at 1280 x 800, [the minimum Valve asks for](https://partner.steamgames.com/doc/steamdeck/compat). Below 12 it gives a hint. |
| **Cut off by the edge** | Your 16:9 menu, laid out in 16:10 with the stretch settings of your project. |
| **Cut off in longer languages** | It makes every text a third longer and looks at what no longer fits. |
| **You cannot see when it is selected** | The focus style is empty. |
| **Nothing is selected at the start** | No script in the scene calls `grab_focus()`. |

## Install

1. Download `padproof.zip` from the [latest release](https://github.com/z00mggwp/padproof/releases/latest) and unpack it into your project, so that there is a folder `addons/padproof`.
2. Turn it on in Project > Project Settings > Plugins.
3. Open a scene with a menu and click on **Pad Proof** at the top, beside 2D, 3D and Script.

## In CI

    godot --headless --path . --import
    godot --headless --path . -s addons/padproof/cli.gd

checks all scenes of the project, or only those you name after `--`. It ends with 1 if there is something to repair:

    res://demo/menu.tscn
      x Buttons/Settings: A controller cannot select this. Its focus mode is not All, so only a mouse can use it.
      x Version: Text is too small for a handheld. It is 8 pixels there. Valve asks for 9 pixels or more at 1280 x 800.

## What it does not do

- It looks at a copy of the scene without its scripts. Your game does not run, so it does not see buttons that a script adds, hides or moves.
- It checks what is visible. For a page that is hidden at first, show it in the editor and check again.
- It takes the font size as the height of the text. Valve measures the letters, which are a little smaller, so stay well above 9.
- It does not test the game itself: button icons, the on-screen keyboard and speed are for you to try.
- It is not made by Valve and does not tell whether your game will be Verified.

Tested with Godot 4.3 and 4.8 on Linux. MIT license.
