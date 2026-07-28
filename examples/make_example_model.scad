// Generates examples/example_model.stl, the sample input for layered_sculpture.scad.
// This is only a stand-in so the project renders something on first open; it is
// not part of the slicer. Regenerate with:
//
//   openscad --export-format=binstl -o examples/example_model.stl examples/make_example_model.scad
//
// Its back is cut flat at y = 0, which is what a wall relief looks like and what
// lets every slab reach the base plate.

// Relative path, so this works straight from the bundled submodule.
include <../BOSL2/std.scad>

$fn = 32;

back_half(s = 400)
difference() {
    union() {
        // Skull, deliberately shallow in Y so the features below stand proud of it.
        scale([45, 40, 70]) sphere(r = 1);
        // brow ridge
        translate([0, 30, 18]) scale([40, 14, 8]) sphere(r = 1);
        // nose, bridge to tip
        hull() {
            translate([0, 34, 10]) scale([8, 8, 10]) sphere(r = 1);
            translate([0, 48, -22]) scale([8, 7, 7]) sphere(r = 1);
        }
        // nostril flare
        translate([0, 38, -26]) scale([14, 8, 5]) sphere(r = 1);
        // cheekbones
        for (sx = [-1, 1])
            translate([sx * 25, 26, -8]) scale([16, 14, 14]) sphere(r = 1);
        // Chin and jaw. Kept close enough to the skull that its lowest tip stays
        // inside it, otherwise the bottom slab comes out as a detached sliver.
        translate([0, 18, -46]) scale([20, 18, 14]) sphere(r = 1);
    }
    // eye sockets
    for (sx = [-1, 1])
        translate([sx * 19, 38, 6]) scale([13, 10, 8]) sphere(r = 1);
    // mouth groove
    translate([0, 36, -36]) scale([18, 8, 3.5]) sphere(r = 1);
}
