# FlightWall enclosure

A shadow-box frame for the 64×64 P3 panel that hangs on the wall, with the Raspberry Pi 4 (and the HUB75 adapter on it) inside. Two printed parts, no supports.

| File | What |
|---|---|
| `flightwall_enclosure.scad` | Parametric OpenSCAD source; edit the numbers at the top |
| `flightwall_frame.stl` | The frame: walls, picture-frame border, corner stops, screw tabs, vents, cable notch |
| `flightwall_brace.stl` | The back brace: holds the panel in, carries the Pi, two keyholes for hanging |
| `preview_back.png`, `preview_brace.png` | Renders |

## How it works

- The panel's LEDs run almost to its edges, so a normal frame lip would hide the outer row of pixels (the screens use it). Instead the panel sits **1.2 mm behind the front face**, held by **four tiny corner stops** (3 mm triangles, covering at most one corner LED).
- The **brace** screws into tabs inside the back of the frame, flush with the back edge. **Four posts** on it press the panel forward against the corner stops near its corners, so it doesn't depend on where your panel's mounting holes are. Put a small foam pad on each post tip (the design leaves 1 mm for it).
- The **Pi 4** mounts on the brace's centre bar (standard 58 × 49 mm holes), upright, components facing the panel. It leaves about 13 mm between the top of the adapter board and the panel for the HUB75 ribbon plug.
- **Hanging:** two keyholes 110 mm apart in the brace's top band. The back of the frame sits flat against the wall.
- **Open back** for airflow, plus vent slots in the top and bottom walls and a cable notch in the bottom wall for the power lead.

## Measure first

Open the `.scad` in OpenSCAD (free) and check the first block against your panel:

- `panel_w` / `panel_h`: 192 × 192 for the Waveshare P3 64×64.
- **`panel_d`**: depth from the LED faces to the furthest point on the panel's back (plastic shell, posts, magnets). The default 15 is a guess: measure it. It sets where the posts stop.
- `post_in` (22): the posts press 22 mm in from each edge. Check there's flat plastic (not a connector or component) there on your panel's back.
- `pi_space` (45): room behind the panel. If the Pi + adapter + plugged-in ribbon stand taller than about 39 mm above the brace, increase it.
- `bezel` (8): outer size is 192.8 + 6 + 2 × bezel = **214.8 mm**. That fits 220 mm and 256 mm beds (Ender 3, Bambu X1/P1/A1). For a 210 mm bed set `bezel = 5` (208.8 mm).

Then **Design → Render (F6)** and **File → Export → STL**, with `part` set to `"frame"`, then `"brace"`. From the command line:

```bash
openscad -D 'part="frame"' -o flightwall_frame.stl flightwall_enclosure.scad
openscad -D 'part="brace"' -o flightwall_brace.stl flightwall_enclosure.scad
```

## Printing

- PETG or PLA, 0.2 mm layers, 3 walls, 15–20 % infill, no supports.
- **Frame:** front face down on the bed (that's how it's modelled). About 215 × 215 × 66 mm. The screw tabs have 45° gussets so they print without support.
- **Brace:** flat, wall side down (as modelled). The keyhole pockets and the 45 mm posts print upward.
- Matte black looks best around an LED panel.

## Hardware

- 9 × M3 × 10 mm screws (head ≤ 6.5 mm across: socket or pan head) into the frame tabs. The holes are 2.6 mm for self-tapping; for M3 heat-set inserts set `m3_pilot = 4.0`.
- 4 × M2.5 × 6 mm screws for the Pi (2.2 mm pilot holes in the standoffs).
- 4 × small self-adhesive foam pads (about 2–3 mm) for the post tips.
- 2 × wall screws (shank ≤ 4.5 mm, head ≤ 9 mm, e.g. #8 / M4 pan head) with anchors, 110 mm apart and level, heads left about 3 mm out from the wall.

## Assembly

1. Screw the Pi (with the adapter on it) onto the brace's standoffs, components up (toward the panel).
2. Drop the panel into the frame from the back, LEDs first, onto the corner stops. Check which way is up for your screens (or use the `rotate` setting).
3. Connect the HUB75 ribbon and the panel's power lead to the adapter, and route the DC power cable out through the notch in the bottom wall.
4. Stick the foam pads on the post tips, lay the brace in so the posts rest on the panel's back, and screw it down.
5. Hang it: slide the keyholes over the wall screws and let it drop.

Not test-printed yet: check the fit of the panel and the posts after printing, and adjust `fit`, `panel_d` or `post_gap` if needed.
