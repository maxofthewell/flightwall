// FlightWall enclosure: a shadow-box frame for the 64x64 P3 LED panel, plus a back brace
// that holds the panel in, carries the Raspberry Pi 4 (with the HUB75 adapter on it) and
// hangs on the wall from two keyholes. The back is mostly open for airflow and cables.
//
//   part = "frame"     print face-down (front of the frame on the bed), no supports
//   part = "brace"     print flat, wall side down, no supports
//   part = "assembly"  preview only
//
// Export:  openscad -D 'part="frame"' -o frame.stl flightwall_enclosure.scad
//
// MEASURE YOUR PANEL FIRST and adjust the first block. Units: mm.

part = "assembly";

// ---- the LED panel (Waveshare RGB-Matrix-P3-64x64) ---------------------------------------
panel_w = 192;        // width
panel_h = 192;        // height
panel_d = 15;         // depth: LED faces to the furthest point on the back (plastic shell, posts)
fit     = 0.4;        // clearance per side around the panel

// ---- frame -----------------------------------------------------------------------------
wall     = 3;         // side wall thickness
bezel    = 8;         // picture-frame border beyond the walls (outer size = panel + 2*(fit+wall+bezel))
bezel_t  = 3;         // thickness of that border
stop_leg = 3;         // corner stops in front of the panel: triangle legs (3 = covers ~1 corner LED; 0 = none)
stop_t   = 1.2;       // their thickness (the panel sits this far back from the front face)
pi_space = 45;        // room behind the panel for Pi + adapter + HUB75 ribbon plug
brace_t  = 5;         // back brace thickness

// ---- back brace --------------------------------------------------------------------------
ring_w     = 12;      // border width of the brace at the sides
band       = 32;      // solid band across the top (keyholes) and bottom of the brace
bar_w      = 74;      // vertical centre bar that carries the Pi
post_d     = 9;       // panel retaining posts (stick a small foam pad on each tip)
post_in    = 22;      // their distance in from the panel edges (keep them on the panel's plastic frame)
post_gap   = 1.0;     // gap left between post tip and panel back (the foam pad fills it)
keyhole_dx = 55;      // keyholes at +/- this from the centre
pi_drop    = 28;      // Pi centre below the brace centre
standoff_h = 6;       // Pi standoff height

// ---- screws ------------------------------------------------------------------------------
m3_pilot  = 2.6;      // into the frame tabs (M3 self-tapping, or 4.0 for M3 heat-set inserts)
m3_clear  = 3.4;
m3_head_d = 6.5;      // counterbore on the wall side so heads sit flush
m3_head_h = 3.2;
m25_pilot = 2.2;      // Pi standoffs (M2.5 self-tapping)

$fn = 48;
eps = 0.01;

iw    = panel_w + 2 * fit;               // inner opening
ih    = panel_h + 2 * fit;
ow    = iw + 2 * wall;                   // outside of the walls
oh    = ih + 2 * wall;
depth = stop_t + panel_d + pi_space + brace_t;   // front face (z=0) to the wall (z=depth)
tab   = 10;                              // screw tabs inside the walls, behind the panel
tab_h = 8;
bw    = iw - 0.6;                        // brace outline (sits inside the walls, flush with the back)
bh    = ih - 0.6;

// screw positions (x, y), relative to the centre: corners and the middle of each side
// (the bottom ones sit either side of the cable notch)
function screws() = [
    [-(iw/2 - tab/2), -(ih/2 - tab/2)], [ (iw/2 - tab/2), -(ih/2 - tab/2)],
    [-(iw/2 - tab/2),  (ih/2 - tab/2)], [ (iw/2 - tab/2),  (ih/2 - tab/2)],
    [-(iw/2 - tab/2), 0], [(iw/2 - tab/2), 0],
    [0, (ih/2 - tab/2)], [-45, -(ih/2 - tab/2)], [45, -(ih/2 - tab/2)]];
vent_x = [-75, -60, -30, -15, 15, 30, 60, 75];   // vent slots, clear of the tabs and the notch

// ======================================== frame ==========================================
module frame() {
    difference() {
        union() {
            // walls
            difference() {
                translate([-ow/2, -oh/2, 0]) cube([ow, oh, depth]);
                translate([-iw/2, -ih/2, -eps]) cube([iw, ih, depth + 2*eps]);
            }
            // picture-frame border at the front
            difference() {
                translate([-(ow/2 + bezel), -(oh/2 + bezel), 0]) cube([ow + 2*bezel, oh + 2*bezel, bezel_t]);
                translate([-iw/2, -ih/2, -eps]) cube([iw, ih, bezel_t + 2*eps]);
            }
            // corner stops that keep the panel from falling out of the front
            if (stop_leg > 0)
                for (sx = [-1, 1], sy = [-1, 1])
                    translate([sx * iw/2, sy * ih/2, 0])
                        linear_extrude(stop_t)
                            polygon([[0, 0], [-sx * stop_leg, 0], [0, -sy * stop_leg]]);
            // screw tabs for the brace, with a 45 degree gusset underneath (prints face-down)
            for (p = screws()) screw_tab(p);
        }
        // screw holes into the tabs
        for (p = screws())
            translate([p[0], p[1], depth - brace_t - tab_h - eps]) cylinder(d = m3_pilot, h = tab_h + 2*eps);
        // cable notch in the bottom wall, open at the back
        translate([-8, -oh/2 - eps, depth - 18]) cube([16, wall + 2*eps, 18 + eps]);
        // vent slots in the top and bottom walls, behind the panel
        for (sy = [-1, 1], x = vent_x)
            translate([x - 1.5, sy * (ih/2 + wall/2) - wall, stop_t + panel_d + 8])
                cube([3, 2*wall, pi_space - 20]);
    }
}

module screw_tab(p) {
    // the wall(s) the tab hangs off: -1 / +1, or 0 for none in that direction
    sx = abs(p[0]) > iw/2 - tab ? sign(p[0]) : 0;
    sy = abs(p[1]) > ih/2 - tab ? sign(p[1]) : 0;
    z1 = depth - brace_t;                  // the brace rests on the tab tops
    gx = sx == 0 ? tab : 0.01;             // gusset foot: a thin sliver along the wall(s)
    gy = sy == 0 ? tab : 0.01;
    translate([p[0], p[1], 0])
        hull() {
            translate([-tab/2, -tab/2, z1 - tab_h]) cube([tab, tab, tab_h]);
            translate([sx == 0 ? -tab/2 : sx * tab/2 - (sx > 0 ? gx : 0),
                       sy == 0 ? -tab/2 : sy * tab/2 - (sy > 0 ? gy : 0),
                       z1 - tab_h - tab])
                cube([gx, gy, 0.01]);
        }
}

// ======================================== brace ==========================================
// Modelled wall side down (z=0 is against the wall); the posts and standoffs point up, into the frame.
module brace() {
    post_len = pi_space - post_gap;
    difference() {
        union() {
            difference() {
                translate([-bw/2, -bh/2, 0]) cube([bw, bh, brace_t]);
                // big openings left and right of the centre bar
                for (sx = [-1, 1])
                    translate([sx > 0 ? bar_w/2 : -bw/2 + ring_w, -bh/2 + band, -eps])
                        cube([bw/2 - ring_w - bar_w/2, bh - 2*band, brace_t + 2*eps]);
                // airflow windows in the centre bar: inside the Pi's footprint, and above it
                translate([-18, -pi_drop - 22, -eps]) cube([36, 44, brace_t + 2*eps]);
                translate([-bar_w/2 + 8, 22, -eps]) cube([bar_w - 16, bh/2 - band - 22, brace_t + 2*eps]);
            }
            // panel retaining posts
            for (sx = [-1, 1], sy = [-1, 1])
                translate([sx * (panel_w/2 - post_in), sy * (panel_h/2 - post_in), 0])
                    cylinder(d = post_d, h = brace_t + post_len);
            // Raspberry Pi 4 standoffs: holes 58 x 49 mm, Pi standing upright (long side vertical)
            for (sx = [-1, 1], sy = [-1, 1])
                translate([sx * 49/2, -pi_drop + sy * 58/2, 0]) cylinder(d = 6, h = brace_t + standoff_h);
        }
        // screw holes, counterbored on the wall side
        for (p = screws()) translate([p[0], p[1], 0]) {
            translate([0, 0, -eps]) cylinder(d = m3_clear, h = brace_t + 2*eps);
            translate([0, 0, -eps]) cylinder(d = m3_head_d, h = m3_head_h + eps);
        }
        // Pi standoff pilot holes
        for (sx = [-1, 1], sy = [-1, 1])
            translate([sx * 49/2, -pi_drop + sy * 58/2, 1.5]) cylinder(d = m25_pilot, h = brace_t + standoff_h);
        // keyholes: the screw head goes in the big hole, then the frame drops so the shank sits at the top
        for (sx = [-1, 1]) translate([sx * keyhole_dx, bh/2 - 24, 0]) keyhole();
        // cable notch matching the frame's
        translate([-8, -bh/2 - eps, -eps]) cube([16, 6 + eps, brace_t + 2*eps]);
    }
}

module keyhole(head = 9.5, shank = 4.6, travel = 9, lip = 2) {
    // through: the entry hole and the slot; inside (from z=lip up): a pocket the head slides in
    translate([0, 0, -eps]) cylinder(d = head, h = brace_t + 2*eps);
    hull() for (y = [0, travel]) translate([0, y, -eps]) cylinder(d = shank, h = brace_t + 2*eps);
    hull() for (y = [0, travel]) translate([0, y, lip]) cylinder(d = head, h = brace_t);
}

// ======================================== output =========================================
module panel_ghost() {
    color("black", 0.9) translate([-panel_w/2, -panel_h/2, stop_t]) cube([panel_w, panel_h, 2]);
    color("dimgray", 0.6) translate([-panel_w/2 + 2, -panel_h/2 + 2, stop_t + 2]) cube([panel_w - 4, panel_h - 4, panel_d - 2]);
}
module pi_ghost() {
    color("green", 0.8) translate([-28, -pi_drop - 42.5, depth - brace_t - standoff_h - 1.6]) cube([56, 85, 1.6]);
    color("teal", 0.7) translate([-28, -pi_drop - 42.5 + 20, depth - brace_t - standoff_h - 1.6 - 24]) cube([56, 65, 22]);
}

if (part == "frame") frame();
else if (part == "brace") brace();
else {
    color("silver") frame();
    color("orange") translate([0, 0, depth]) mirror([0, 0, 1]) brace();
    panel_ghost();
    pi_ghost();
}
