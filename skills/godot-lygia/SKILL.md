---
name: godot-lygia
description: >-
  Brings a LYGIA shader function (noise, color, SDF, distortion, lighting)
  into a Godot 4 project: its license, which files to copy, and what to change
  so it compiles as .gdshaderinc. Use when the user names LYGIA, asks to port
  a GLSL function, or a shader needs a well-known function Godot does not
  have. It is not a finished effect or an addon.
---

# Godot — LYGIA shader functions

[LYGIA](https://github.com/patriciogonzalezvivo/lygia) is a library of single GLSL functions. It has no Godot version: you copy the function you need and adapt it.

## Before

1. **Is it already there?** Noise comes from `FastNoiseLite` and `NoiseTexture2D`; blurs and grain, from [godot-post-kit](../godot-post-kit/SKILL.md); palettes, dithering and pixelation, from [godot-filter-kit](../godot-filter-kit/SKILL.md). Look for a whole effect in Godot Shaders ([assets.md](../godot-composition-first/assets.md)).
2. **The license decides.** LYGIA is free only for **noncommercial** use. A game that is sold needs its [sponsor license](https://lygia.xyz/license). Say so before copying anything.
   - Some functions carry their own license in the `license:` field of their comment: `snoise`, for example, is MIT. The ones it includes may not have one. Check **every file**.
   - Without OK on the license: another source, or write the function.

## Flow

1. Find the function in the repo (`generative/`, `color/`, `sdf/`, `math/`, `space/`, `filter/`, `lighting/`) and note its `#include` lines, and the ones in those files.
2. Copy only those files to `shared/shaders/lygia/`, with the same subfolders. Do not copy the whole library.
3. Change the extension from `.glsl` to `.gdshaderinc`, inside each `#include` too. Relative paths work. With `.glsl`, Godot does not include it.
4. Keep the comment at the top: the authors and the license are there.
5. Adapt what Godot does not accept (below) and use it from the pass's shader:

   ```glsl
   shader_type spatial;
   #include "res://shared/shaders/lygia/generative/snoise.gdshaderinc"

   uniform float amount : hint_range(0.0, 1.0) = 0.5;

   void fragment() {
   	ALBEDO = vec3(amount * snoise(UV * 8.0));
   }
   ```

## What to change

Tested in Godot 4.8:

| In GLSL | In Godot |
|---|---|
| `texture2D(tex, uv)` | `texture(tex, uv)` |
| `gl_FragCoord` | `FRAGCOORD` |
| `mat2(a, b, c, d)` | `mat2(vec2(a, b), vec2(c, d))`, and the same for `mat3` and `mat4` |
| A `const in float x` parameter that receives a uniform or `UV` | Remove the `const`. The error is `A constant value cannot be passed for the 'in' parameter` |

No changes needed: several functions with the same name, `#define` with parameters, passing a `sampler2D` to a function, and the `#ifdef GL_ES` block.

Many `filter/` functions read the texture through a macro. Define it before the `#include`:

```glsl
#define GAUSSIANBLUR_SAMPLER_FNC(TEX, UV) texture(TEX, UV)
```

## Anti-patterns

- Copying a function into a commercial game because "it is open source".
- Deleting the comment with the authors.
- Bringing in a `filter/` blur that a kit already does, with its two passes by hand.
- A shader with twelve LYGIA functions and no knob: the `uniform`s and their `hint_range` are yours to add.
