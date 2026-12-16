# Looking Glass Club

![Sign in](../looking-glass-login.png)
![Lobby](../looking-glass-lobby.png)

Open project.godot in Godot 4.5.1 and press F5. The standalone demo fills
in `alice@example.test` and `teatime` for you. Use only this sample account.
Choose **Sign in**, then **Practice hand**, **Create Room** or **Join Room**
with demo code `CLUB08`. Use **Lobby** at the table to return and sign out.
Rooms, portraits, tickets and cosmetic previews are local examples.
The [prepared Web export](../web/README.md#private-rooms) also supports
authenticated private rooms, [live poker](../web/README.md#live-poker)
and reconnects when enabled by a same-origin host.

The [mobile sign-in](../looking-glass-login-mobile.png) and
[mobile lobby](../looking-glass-lobby-mobile.png) use compact navigation.
Browser reduced-motion preferences disable the lobby entrance, watch swing
and card fan. Alice is copied from `prototype/assets/hostess.png` so the
project can import it directly. This is provisional artwork subject to the
[original usage note](../../apps/web/public/art/README.md#historical-prototype).

## Practice table

![Desktop table](../looking-glass-table.png)
![Portrait table](../looking-glass-portrait.png)

Open table.tscn and press F6 to run it alone. Resize the window to switch
between desktop and portrait compositions. The six generated portraits follow
the [approved concept](../../docs/design/approved-theme-v4.png).

After the deal, fold, call or type a raise amount. The minus and plus buttons
adjust the raise in steps of 20. The local 30-second demo timer folds on expiry.
A call or raise deals the river with one assumed caller. The demo returns
unmatched chips when a raise exceeds the caller's stack. Choose Replay hand
or press Enter with Replay focused to reset.
This scripted visual study uses mock balances and actions. It has no server
connection, hand evaluation or persistent state. See the
[standalone Web export](../web/README.md) for browser testing.

## Reusable UI

Open [gallery.tscn](gallery.tscn) and press F6 to try the components outside
the hand. The gallery is excluded from the Web preset. F5 runs the sign-in flow.

![Looking Glass Club controls](../looking-glass-ui.png)

Instantiate scenes from [ui](ui/) and add them to the scene tree before calling
their methods. The controls use their top-left corner as the origin. Cards,
portraits, pots and seats use a center point. Colors and panel styles live
in [palette.gd](ui/palette.gd).

| Scene | Use |
| --- | --- |
| Club button | Set `primary` before adding. Call `present(caption, locked, pending)` and connect `pressed`. |
| Field | Set caption, hint, placeholder and optional secret mode. Listen for `edited` and `submitted`. Call `set_feedback(error, read_only)` to show validation. |
| Amount stepper | Call `configure(low, high, increment, initial)`. Listen for `changed`. Enter or blur commits typed integers within bounds. |
| Action dock | Set `layout(compact)` and call `begin(cost, low, high, increment, initial)`. Listen for `selected(action, total)` and `replay_requested`. Only a raise supplies a total. Use `set_locked(true, true)` for pending requests. |
| Portrait | Select a tile from the 3 × 2 atlas and set radius and highlight. |
| Player seat | Use `configure` for identity and layout, then `update_state` for stack, status and optional seconds left. |
| Playing card | Use `set_face` with a rank, suit and optional winning flag. `show_back()` clears face data. `deal` takes progress from the caller. |
| Pot | Set amount and compact mode. Call `queue_redraw()` after runtime property changes. |

The practice table supplies mock data, timing and action handling.
[LiveTable](live_table.gd) shares its layout, cards, seats and dock but
renders server projections and emits action requests to the club. These
scenes do not authorize actions or manage accounts.

## Checks

Run from this folder with Godot on PATH. The first command stages the
existing web catalogue for the live table tests and Web export. Repeat
it after catalogue changes. The offline demo also works without staged
art. The capture commands replace the previews.

```sh
node ../web/stage-cosmetics.mjs
godot --headless --import
godot --resolution 1280x720 --script smoke.gd
godot --resolution 360x640 --script smoke.gd
godot --resolution 1280x720 --script club_smoke.gd -- --capture
godot --resolution 360x640 --script club_smoke.gd -- --capture
godot --resolution 1280x720 res://table.tscn -- --capture
godot --resolution 360x640 res://table.tscn -- --capture
godot --resolution 1280x720 res://gallery.tscn -- --gallery
```
