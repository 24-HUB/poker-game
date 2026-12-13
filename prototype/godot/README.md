# Moonlit Hold’em

![Desktop capture](../moonlit-table.png)

Import `project.godot` in Godot 4.5.1 and press F5. The landscape scene scales
from a 1600 × 900 canvas. After the deal, fold or choose a fixed call or raise
to see the river. The raise assumes one opponent calls. Click Replay hand or
press Enter to restart. All amounts and outcomes are illustrative.

The generated lounge and six-portrait atlas are local assets. The table script
draws the controls, cards and chips. There is no server connection, hand
evaluation, persistent state or web export.

With Godot on PATH, run from this folder

```sh
godot --headless --import
godot --headless --script smoke.gd
godot --resolution 1280x720 -- --capture
```

The last command replaces the desktop preview in the parent directory.
