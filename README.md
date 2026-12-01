# Held Second

A small, deterministic 2D tactics game for Godot 4.6.3. Lead two recovery operatives through a relay station. Recover relays **A** and **B** by stepping onto them, then get both operatives to the lift on the east edge. If either operative takes four hits, the recovery fails.

## Controls

| Input | Action |
| --- | --- |
| Left-click a friendly operative, or 1 / 2 | Select Wren / Kite |
| Right-click a tile | Plot a route for the selected operative; right-click their own tile to hold |
| Left-click the minimap, or A / D or arrow keys | Pan the camera |
| Space | Advance one beat while holding |
| Esc | Halt both routes immediately |
| R | Restart |

Time freezes while both operatives are idle. It runs continuously while either is executing an order, even after you release the mouse. Both can move at once. Selecting a unit or panning never advances time on its own. Invalid targets keep any existing routes intact.

The red diamonds are two fixed sentries and one patroller. The sentries cannot be attacked or crossed. Red outlined tiles show a locked-in pulse footprint and its remaining beats (the earliest pulse where warnings overlap). Your crew moves before the pulse resolves. Move out of **all** marked tiles before the countdown runs out. Pulses can deal at most one hit per operative per beat. Inspect the minimap before sending a long order.

## Run

- **Editable source:** import `project.godot` in Godot 4.6.3 and press F6 on `main.tscn` or F5 from any scene. No add-ons required.
- **Linux x86-64 export:** extract and run `./held-second.x86_64`. If needed, first run `chmod +x held-second.x86_64`.
- **Web export:** extract the whole ZIP. In its folder run `python3 -m http.server 8000 --bind 127.0.0.1`, then open `http://127.0.0.1:8000`. Do not open the HTML directly from disk. A desktop browser with WebGL 2 and a mouse and keyboard is expected.
- To make fresh exports in Godot, install the matching official export templates. The project provides Web and Linux presets.

## Smoke test

```sh
godot --headless --path . --script res://tools/smoke.gd
```

The fixture uses viewport mouse/key events and normal engine frames. It checks long orders without held input, freeze on arrival, warning evasion and exactly one hit for remaining in range, invalid/cancelled orders, pan/selection without ticking, both relays and extraction, and loss/restart.

Geometry, UI, text and game code were made for this prototype. Export configuration follows an earlier Godot prototype; no gameplay code, sprites, or audio were reused. Godot notices are included in `GODOT_NOTICES.txt`.
