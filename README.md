# Layered Sculpture Maker

An OpenSCAD tool that turns any STL into a layered wall sculpture: the model is
cut by a stack of evenly spaced rectangular blades, leaving a series of parallel
slabs held together by an uncut base plate.

Everything is driven from the OpenSCAD **Customizer** — layer thickness, blade
thickness, model scale, and base size.

![The bundled example model, layered and mounted on a rounded base plate](docs/preview.png)

## Requirements

- **OpenSCAD** 2021.01 or newer
- **BOSL2**, bundled here as a git submodule

```bash
git clone --recurse-submodules <this repo>
# already cloned without submodules?
git submodule update --init --depth 1
```

If you would rather use a system-wide BOSL2, delete the `BOSL2/` directory and
install it into your OpenSCAD library path instead — the `include` resolves
either way.

## Quick start

1. Open `layered_sculpture.scad` in OpenSCAD.
2. Open **Window → Customizer**.
3. It renders the bundled `examples/example_model.stl` straight away. Point
   `stl_file` at your own STL when you are ready.
4. Press **F6** to render, then **F7** to export an STL.

From the command line:

```bash
openscad -o sculpture.stl layered_sculpture.scad
openscad -o sculpture.stl -D 'layer_thickness=8' -D 'layer_gap=2' layered_sculpture.scad
```

## Measuring your STL

OpenSCAD cannot inspect imported geometry, so it has no way to know how big your
STL is or where it sits. To centre and scale a model exactly, the tool needs its
bounding box. Measure it once:

```bash
python3 tools/stl_bbox.py my_model.stl
```

It prints the two vectors to paste into the Customizer. To write them straight
into the file's defaults:

```bash
python3 tools/stl_bbox.py my_model.stl --update layered_sculpture.scad
```

Binary and ASCII STL are both handled, and there are no third-party
dependencies.

**If you skip this step**, `stl_min` and `stl_max` stay at `[0,0,0]` and the tool
falls back to a blind mode: `resize()` still fits the model to a target size, but
it cannot be centred, and the blades and base plate fall back to `work_size` for
their extents. You will almost certainly need to measure your model to get a
usable result — an `ECHO` in the console reminds you.

## Parameters

### Input model

| Parameter | What it does |
| --- | --- |
| `stl_file` | Path to the STL to layer, relative to the `.scad` file. |
| `sizing_mode` | `Scale factor` uses `model_scale`; `Fit to size` uses `fit_axis` + `fit_size`. |
| `model_scale` | Plain multiplier applied to the raw STL. |
| `fit_axis` / `fit_size` | Resize the model so it measures `fit_size` mm along `fit_axis`. |
| `center_model` | Move the model onto the origin. Needs the measured bounds. |
| `model_rotation` | Degrees about the origin, applied *after* centring. |
| `model_offset` | Final nudge in mm. |
| `stl_min` / `stl_max` | The measured bounding box (see above). |

### Layers

| Parameter | What it does |
| --- | --- |
| `cut_axis` | Axis the blades travel along. `Z` gives the classic horizontal stripes. |
| `layer_thickness` | Thickness of each slab that survives the cut. |
| `layer_gap` | Gap between slabs, i.e. the thickness of the cutter. `0` disables cutting. |
| `layer_offset` | Slides the whole blade stack along the cut axis, so you can move where the splits land. |

The blades repeat every `layer_thickness + layer_gap` mm.

### Base

The base plate is unioned on **after** the cut, so it is never sliced — that is
what stops the slabs from being free floating.

| Parameter | What it does |
| --- | --- |
| `add_base` | Turns the plate on and off. |
| `base_side` | Which side of the model the plate mounts on. `-Y` is the back of a wall piece. |
| `base_width` / `base_height` | Plate size across the two axes it spans. |
| `base_thickness` | Plate thickness. |
| `base_inset` | How far the plate reaches *into* the model's bounding box, so the slabs actually fuse to it. |
| `base_rounding` | Corner rounding of the plate outline. |
| `base_offset` | Shifts the plate along its own normal. Positive moves it away from the model. |
| `trim_back` | Flattens the back of the model at the plate face, giving a clean relief. |

## Getting a single connected solid

A layered sculpture is only printable in one piece if every slab reaches the base
plate. Some tips, in rough order of usefulness:

- **Use a model with a flat-ish back**, or turn on `trim_back`. A relief connects
  cleanly; a full 3D bust does not, because its rounded back only touches the
  plate near the middle.
- **Increase `base_inset`** so the plate bites deeper into the model. This is the
  main knob when outer slabs come away.
- **Do not set `cut_axis` to the same axis as `base_side`.** The blades would
  slice parallel to the plate and only the nearest slab would stay attached. The
  tool warns you if you do.
- **Keep the plate bigger than the model.** Slabs sticking out past the plate
  outline have nothing behind them.
- Fine surface detail — nostril rims, socket edges — can still leave sub-millimetre
  islands where a blade grazes it tangentially. Nudging `layer_offset` usually
  moves the split off the tangent point.

To check, render with F6 and read the console: `Volumes: 2` means one solid
(OpenSCAD counts the surrounding space as a volume too). Anything higher means
that many loose pieces.

## Repository layout

```
layered_sculpture.scad          the tool
tools/stl_bbox.py               measures an STL's bounding box
examples/make_example_model.scad  generates the sample input
examples/example_model.stl       sample input, so the project renders on open
docs/preview.png                 the render at the top of this file
BOSL2/                           submodule
```

The sample model is only a stand-in so the project renders something on first
open; it is not part of the slicer. Regenerate it with:

```bash
openscad --export-format=binstl -o examples/example_model.stl examples/make_example_model.scad
```
