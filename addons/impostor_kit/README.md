# <img src="icons/impostor_kit.svg" width="32" height="32" alt=""> ImpostorKit

Thousands of trees, rocks or houses far away for next to nothing. It takes photos of each model by itself, from every angle, and a shader blends them depending on where the camera is. The photos keep the shape, so they take the light and the shadows of the moment.

ImpostorKit has **no** game rules, network or autoload. It is for Forward+.

## Install

```bash
./install.sh --addon /path/to/godot-project impostor_kit
```

There is nothing to set up.

## The photos

1. Create an `ImpostorSet` resource and save it: `trees.tres`.
2. Put your scenes or meshes in `models`. The names of the far levels that should stay out go in `skip_nodes` (`*LOD1`).
3. Press **Take the photos**.

Four images are left beside the resource. If a model changes, press it again.

Without opening the editor, with a tiny window that does not take the focus:

```bash
godot --resolution 64x64 --path <project> --script res://addons/impostor_kit/tools/take_photos.gd -- res://trees.tres
```

With `--headless` nothing is drawn: it says so and leaves the photos you already have alone.

## One model

Add an `Impostor3D` to the model's scene, in the same place. The set goes in `photos`, the name in `model` and the model's node in `real_model`. From `from_m` meters on the photo appears and the model leaves, pixel by pixel.

## Thousands

```gdscript
add_child(trees.make_field(places, which))
```

`places` has one `Transform3D` per tree, and `which` the model number of each one.

`examples/minimal/minimal.tscn` (F6): a tree and a house beside their photos, and 4000 behind.

## Your own shader

**The model.** A `StandardMaterial3D` leaves by itself. With a shader of your own, give up its pixels to the impostor:

```glsl
uniform float impostor_from_m = 1e6;
uniform float impostor_fade_m = 5.0;
#include "res://addons/impostor_kit/shaders/impostor_fade.gdshaderinc"
varying flat float away;

void vertex() {
	away = distance(MAIN_CAM_INV_VIEW_MATRIX[3].xyz, MODEL_MATRIX[3].xyz);
}

void fragment() {
	if (is_impostor_pixel(away, impostor_from_m, impostor_fade_m, FRAGCOORD.xy)) {
		discard;
	}
}
```

**The photos.** They keep colour, cutout, normal, depth, occlusion, roughness, metal and emission, without your `light()`. Take out whatever should not be in them (wind, light of the hour, anything that changes with the distance or the camera) with the macro:

```glsl
#ifndef IMPOSTOR_SHOT
	VERTEX.x += wind;
#endif
```

**The impostor.** To give it the same light as your leaves, put a shader like this in the set's `material`:

```glsl
shader_type spatial;
render_mode cull_disabled;

uniform float glow = 0.5;
#include "res://addons/impostor_kit/shaders/impostor.gdshaderinc"

void vertex() {
	IMPOSTOR_VERTEX
}

void fragment() {
	IMPOSTOR_FRAGMENT
	ALBEDO = seen.albedo;
	ROUGHNESS = seen.roughness;
	AO = seen.ao;
}

void light() {
	float front = max(dot(NORMAL, LIGHT), 0.0);
	float behind = max(-dot(NORMAL, LIGHT), 0.0) * glow;
	DIFFUSE_LIGHT += (front + behind) * ATTENUATION * LIGHT_COLOR / PI;
}
```

`seen` brings `albedo`, `normal`, `ao`, `roughness`, `metallic`, `emission` and `at`, the place in meters from the model's origin. The shadow is drawn apart and by itself.

The `uniform`s go **before** the `#include`. After it, Godot mixes up the ones named like a variable inside and does not say so.

## Good to know

- **Size of the photo.** The height in pixels the model takes on screen at `from_m`: a 12 m tree at 30 m, in 1080p and with a 75° camera, takes 280. More does not show; with less, the leaves blur away. Models much bigger than the rest are better in another set, with bigger photos or with the change further away.
- **How many photos.** 24 sides by 4 heights are enough for trees. For something with flat faces, such as a house, 32 by 6.
- **Heights.** `lowest_deg` and `highest_deg` are the angles each part is seen from: 0 is from the side, 90 from above. On foot and with tall trees, the crown is seen from below: between -40 and 0, with 3 heights. Outside that range the nearest one is used.
- **Memory.** Per model, 8 MB on the graphics card with the default values. With 72 photos of 256×384, 25 MB, and 5 MB on disk.
- **Time.** The photos take seconds. Importing them compressed can take a couple of minutes for a big set.
- **Cost.** 4000 trees on an Apple M4, at 1920×1080: 3 to 4 ms of GPU without shadows and 8 to 12 ms with shadows up to 150 m. The real models (7500 triangles each), 116 ms. Shadows cost the most: shorten `directional_shadow_max_distance`, or turn off `cast_shadow` on the field's nodes.
- **With TAA**, turn on `impostor_grain` in the material: each pixel takes a single photo and it looks sharper. Without TAA, leave it off.
- **Still things.** Photos do not animate. Anything half transparent ends up full or empty, and anything thinner than a pixel of the photo is lost.
- **The distance is measured to the origin of each node.** If a part of the model has its own far away, it leaves a little later.
- **Up to 32 models per set**, and all of them fit in an image of 16383 pixels per side. If they do not fit, it says so: use two sets.

## API

| `ImpostorSet` | |
| --- | --- |
| `models`, `skip_nodes` | What to take photos of |
| `sides`, `heights`, `lowest_deg`, `highest_deg`, `photo_px` | How many, from where and how big |
| `from_m`, `fade_m` | From how many meters the impostor appears, and in how many it changes |
| `material` | The shader that draws it |
| `take_photos()`, `take_photos_of(nodes)` | The same as the button; with nodes built by code. Wait for them with `await` |
| `make_field(places, which, cell_m)` | Thousands, split into cells |
| `hide_far(model)` | Makes a model leave where its impostor arrives |
| `find_model(name)`, `model_names()`, `box_of(model)`, `quad_of(model)` | To build nodes of your own |

| The rest | |
| --- | --- |
| `Impostor3D` | `photos`, `model`, `real_model` |
| `impostor.gdshaderinc` | `IMPOSTOR_VERTEX`, `IMPOSTOR_FRAGMENT`, `seen` |
| `impostor_fade.gdshaderinc` | `is_impostor_pixel()`, `impostor_model_left()` |
| `IMPOSTOR_SHOT` | Defined only while the photos are taken |

## Tests

```bash
godot --resolution 64x64 --path <project> --script res://addons/impostor_kit/tests/impostor_test_runner.gd
```

With `--headless` all of them run except the ones that look at what is drawn.
