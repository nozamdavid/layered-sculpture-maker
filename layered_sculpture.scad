// =============================================================================
// Layered Sculpture Maker
// -----------------------------------------------------------------------------
// Turns any STL into a "sliced" wall sculpture: the model is cut by a stack of
// evenly spaced rectangular blades, leaving a series of parallel slabs that are
// held together by an uncut base plate.
//
// Open this file in OpenSCAD and use Window > Customizer to drive everything.
//
// Requires BOSL2 (bundled as a git submodule in ./BOSL2, or installed into your
// OpenSCAD library path).
// =============================================================================

include <BOSL2/std.scad>

/* [Input model] */

// Path to the STL that gets layered, relative to this file.
stl_file = "examples/example_model.stl";

// How the model is sized: by a plain multiplier, or by fitting one axis to a target size.
sizing_mode = "fit"; // [scale:Scale factor, fit:Fit to size]

// Multiplier applied to the raw STL (used when Sizing mode is "Scale factor").
model_scale = 1.0; // [0.01:0.01:50]

// Axis measured when fitting (used when Sizing mode is "Fit to size").
fit_axis = "Z"; // [X,Y,Z]

// Target size of the model along the fit axis, in mm.
fit_size = 200; // [1:1:1000]

// Move the model to the origin before slicing. Needs the measured bounds below.
center_model = true;

// Degrees to rotate the model about the origin, after it has been centred (X, Y, Z).
model_rotation = [0, 0, 0];

// Extra nudge applied after scaling and centering, in mm (X, Y, Z).
model_offset = [0, 0, 0];

/* [Measured STL bounds] */

// Run `python3 tools/stl_bbox.py <your.stl>` and paste the two vectors it prints.
// Leaving both at [0,0,0] means "unknown": centering is skipped and the model is
// fitted with resize() instead of exact math.

// Minimum corner of the raw STL bounding box.
stl_min = [-44.7833, 0, -69.6629];

// Maximum corner of the raw STL bounding box.
stl_max = [44.7833, 54.9663, 69.6629];

/* [Layers] */

// Axis the blades travel along. Z gives the classic horizontal stripes.
cut_axis = "Z"; // [X,Y,Z]

// Thickness of each slab that survives the cut, in mm.
layer_thickness = 6; // [0.2:0.1:100]

// Gap between slabs, i.e. the thickness of the cutting blade, in mm.
layer_gap = 3; // [0:0.1:100]

// Slide the whole stack of blades along the cut axis, in mm.
layer_offset = 0; // [-100:0.1:100]

/* [Base] */

// Add an uncut plate so the slabs stay connected.
add_base = true;

// Side of the model the plate is mounted on. -Y is the back of a wall piece.
base_side = "-Y"; // [-X,+X,-Y,+Y,-Z,+Z]

// Plate size across the first free axis, in mm.
base_width = 240; // [1:1:2000]

// Plate size across the second free axis, in mm.
base_height = 240; // [1:1:2000]

// Plate thickness, in mm.
base_thickness = 8; // [0.2:0.1:200]

// How far the plate reaches into the model's bounding box so the slabs actually fuse to it, in mm.
base_inset = 4; // [0:0.1:200]

// Corner rounding of the plate, in mm. 0 disables it.
base_rounding = 0; // [0:0.5:100]

// Extra shift of the plate along its own normal, in mm. Positive moves it away from the model.
base_offset = 0; // [-200:0.1:200]

// Flatten the back of the model at the plate face, giving a clean relief.
trim_back = false;

/* [Advanced] */

// Fallback working size used when the STL bounds are unknown, in mm.
work_size = 400; // [10:1:4000]

// Overlap between the model and the base plate when the back is trimmed, in mm.
// A hair of real overlap fuses far more reliably than two faces that merely touch.
base_weld = 0.5; // [0:0.1:10]

/* [Hidden] */

$fa = 2;
$fs = 0.5;

// =============================================================================
// Derived values
// =============================================================================

function axis_index(a) = a == "X" ? 0 : a == "Y" ? 1 : 2;

raw_size = stl_max - stl_min;
raw_center = (stl_max + stl_min) / 2;

// "Known" means the pasted bounds describe a real box.
bounds_known = raw_size.x > 0 && raw_size.y > 0 && raw_size.z > 0;

fit_i = axis_index(fit_axis);
cut_i = axis_index(cut_axis);

fit_scale = bounds_known ? fit_size / raw_size[fit_i] : 1;
applied_scale = sizing_mode == "fit" ? fit_scale : model_scale;

// Bounding box of the model as it is finally placed. The model is centred first
// and only then rotated, so its box stays symmetric about the origin and the
// half extents are just the largest rotated corner on each axis. For rotations
// that are multiples of 90 this is exact; otherwise it is a safe overestimate,
// since it bounds the rotated box rather than the rotated mesh.
scaled_half = raw_size * applied_scale / 2;
box_corners = [for (sx = [-1, 1], sy = [-1, 1], sz = [-1, 1])
                   [sx * scaled_half.x, sy * scaled_half.y, sz * scaled_half.z]];
rotated_corners = rot(model_rotation, p = box_corners);

model_size = bounds_known
    ? [for (i = [0:2]) 2 * max([for (c = rotated_corners) abs(c[i])])]
    : [work_size, work_size, work_size];

// A box comfortably larger than the model, used for blades and trim solids.
overshoot = max(model_size) * 2 + max(base_width, base_height) + 10;

layer_period = layer_thickness + layer_gap;

base_i = axis_index(base_side[1]);
base_sign = base_side[0] == "-" ? -1 : 1;

// Distance from the origin to the face of the plate that looks at the model.
base_inner_dist = model_size[base_i] / 2 - base_inset + base_offset;

// Plate footprint: thickness along its own normal, width/height across the rest.
base_dims =
    base_i == 0 ? [base_thickness, base_width, base_height] :
    base_i == 1 ? [base_width, base_thickness, base_height] :
                  [base_width, base_height, base_thickness];

// Edges parallel to the plate normal, so rounding shapes the outline.
base_round_edges = base_i == 0 ? "X" : base_i == 1 ? "Y" : "Z";

// =============================================================================
// Sanity checks
// =============================================================================

module _checks() {
    if (stl_file == "")
        echo("ERROR: set stl_file to the STL you want to layer.");
    if (layer_thickness <= 0)
        echo("ERROR: layer_thickness must be greater than 0.");
    if (layer_gap < 0)
        echo("ERROR: layer_gap cannot be negative.");
    if (layer_gap == 0)
        echo("NOTE: layer_gap is 0, so nothing is cut away.");
    if (!bounds_known)
        echo("NOTE: stl_min/stl_max are unset. Centering is skipped and the model is fitted with resize(), and the blades and base fall back to work_size for their extents. Run tools/stl_bbox.py to measure your STL.");
    if (add_base && base_inset >= model_size[base_i])
        echo("WARNING: base_inset is deeper than the model. The plate will swallow the sculpture.");
    if (add_base && cut_i == base_i)
        echo("WARNING: the blades travel along the same axis the base sits on, so they slice parallel to the plate and only the slab nearest it stays attached. Pick a different cut_axis or base_side.");
    if (!center_model && add_base)
        echo("NOTE: the base plate is positioned from the model's bounding box assuming it is centred. With center_model off, use base_offset to place it.");
}

// =============================================================================
// Source geometry
// =============================================================================

module raw_model() {
    import(stl_file, convexity = 10);
}

// Raw model, scaled, centred on the origin, then rotated about that origin.
// Centring before rotating is what keeps the measured bounds usable.
module placed_model() {
    translate(model_offset)
        if (bounds_known) {
            rotate(model_rotation)
                scale(applied_scale)
                    translate(center_model ? -raw_center : [0, 0, 0])
                        raw_model();
        } else if (sizing_mode == "fit") {
            // No measured bounds: let OpenSCAD scale the bounding box for us.
            resize([fit_i == 0 ? fit_size : 0,
                    fit_i == 1 ? fit_size : 0,
                    fit_i == 2 ? fit_size : 0], auto = true)
                rotate(model_rotation)
                    raw_model();
        } else {
            scale(model_scale)
                rotate(model_rotation)
                    raw_model();
        }
}

// =============================================================================
// Cutting
// =============================================================================

// Reorients children so that their local +Z points along the chosen axis.
module along_axis(a) {
    if (a == "X") rotate([0, 90, 0]) children();
    else if (a == "Y") rotate([-90, 0, 0]) children();
    else children();
}

// The stack of rectangular blades that carves the model into layers.
module blades() {
    span = model_size[cut_i] + 2 * layer_period + abs(layer_offset) * 2;
    count = max(1, ceil(span / layer_period));
    along_axis(cut_axis)
        up(layer_offset)
            zcopies(spacing = layer_period, n = count)
                cuboid([overshoot, overshoot, layer_gap]);
}

// Everything behind the plate face, used to flatten the back of the model. The
// cut is pushed base_weld past the plate face so the flattened back sinks into
// the plate instead of merely resting against it: two coplanar faces do not
// reliably fuse into one solid, especially once the plate outline is rounded.
module back_trim() {
    along_axis(base_i == 0 ? "X" : base_i == 1 ? "Y" : "Z")
        up(base_sign * (base_inner_dist + base_weld + overshoot / 2))
            cuboid([overshoot, overshoot, overshoot]);
}

// =============================================================================
// Parts
// =============================================================================

module sculpture_body() {
    difference() {
        placed_model();
        if (trim_back && add_base) back_trim();
    }
}

module sliced_body() {
    difference() {
        sculpture_body();
        if (layer_gap > 0) blades();
    }
}

module base_plate() {
    center = [base_i == 0 ? base_sign * (base_inner_dist + base_thickness / 2) : 0,
              base_i == 1 ? base_sign * (base_inner_dist + base_thickness / 2) : 0,
              base_i == 2 ? base_sign * (base_inner_dist + base_thickness / 2) : 0];
    translate(center)
        if (base_rounding > 0)
            cuboid(base_dims, rounding = base_rounding, edges = base_round_edges);
        else
            cuboid(base_dims);
}

// =============================================================================
// Assembly
// =============================================================================

module layered_sculpture() {
    union() {
        sliced_body();
        if (add_base) base_plate();
    }
}

_checks();
layered_sculpture();
