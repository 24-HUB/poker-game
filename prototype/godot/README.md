# Looking Glass Club

![Desktop table](../looking-glass-table.png)
![Portrait table](../looking-glass-portrait.png)

Open project.godot in Godot 4.5.1 and press F5. Resize the window to switch
between desktop and portrait compositions. The six generated portraits follow
the [approved concept](../../docs/design/approved-theme-v4.png).

After the deal, fold, call or use the minus and plus buttons to adjust the
raise in steps of 20. The local 30-second demo timer folds on expiry. A call
or raise deals the river with one assumed caller. Choose Replay hand to reset.
This scripted visual study uses mock balances and actions. It has no server
connection, hand evaluation or persistent state. See the
[standalone Web export](../web/README.md) for browser testing.

Run from this folder with Godot on PATH. The capture commands replace the previews.

```sh
godot --headless --import
godot --resolution 1280x720 --script smoke.gd
godot --resolution 360x640 --script smoke.gd
godot --resolution 1280x720 -- --capture
godot --resolution 360x640 -- --capture
```
