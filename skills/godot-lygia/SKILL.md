---
name: godot-lygia
description: >-
  Lleva una función de shader de LYGIA (ruido, color, SDF, distorsión,
  iluminación) a un proyecto Godot 4: qué licencia tiene, qué archivos copiar
  y qué cambiar para que compile como .gdshaderinc. Usar cuando el usuario
  nombra LYGIA, pide portar una función GLSL, o un shader necesita una función
  conocida que Godot no trae. No es un efecto terminado ni un addon.
---

# Godot — funciones de shader de LYGIA

[LYGIA](https://github.com/patriciogonzalezvivo/lygia) es una biblioteca de funciones sueltas de GLSL. No tiene versión para Godot: se copia la función que hace falta y se adapta.

## Antes

1. **¿Ya está?** El ruido sale de `FastNoiseLite` y `NoiseTexture2D`; los desenfoques y el grano, de [godot-post-kit](../godot-post-kit/SKILL.md); paletas, tramas y pixelado, de [godot-filter-kit](../godot-filter-kit/SKILL.md). Un efecto entero se busca en Godot Shaders ([assets.md](../godot-composition-first/assets.md)).
2. **La licencia manda.** LYGIA es gratis solo para uso **no comercial**. Un juego que se vende necesita su [licencia de patrocinador](https://lygia.xyz/license). Decilo antes de copiar nada.
   - Algunas funciones traen una licencia propia en el campo `license:` de su comentario: `snoise`, por ejemplo, es MIT. Las que ella incluye pueden no traerla. Se mira **cada archivo**.
   - Sin OK sobre la licencia: otra fuente, o escribir la función.

## Flujo

1. Buscá la función en el repo (`generative/`, `color/`, `sdf/`, `math/`, `space/`, `filter/`, `lighting/`) y anotá sus `#include`, y los de esos archivos.
2. Copiá solo esos archivos a `shared/shaders/lygia/`, con las mismas subcarpetas. No copies la biblioteca entera.
3. Cambiá la extensión de `.glsl` a `.gdshaderinc`, también adentro de cada `#include`. Las rutas relativas andan. Con `.glsl`, Godot no la incluye.
4. Dejá el comentario de arriba: ahí están los autores y la licencia.
5. Adaptá lo que Godot no acepta (abajo) y usala desde el shader del pass:

   ```glsl
   shader_type spatial;
   #include "res://shared/shaders/lygia/generative/snoise.gdshaderinc"

   uniform float amount : hint_range(0.0, 1.0) = 0.5;

   void fragment() {
   	ALBEDO = vec3(amount * snoise(UV * 8.0));
   }
   ```

## Qué cambiar

Probado en Godot 4.8:

| En GLSL | En Godot |
|---|---|
| `texture2D(tex, uv)` | `texture(tex, uv)` |
| `gl_FragCoord` | `FRAGCOORD` |
| `mat2(a, b, c, d)` | `mat2(vec2(a, b), vec2(c, d))`, y lo mismo con `mat3` y `mat4` |
| Un parámetro `const in float x` que recibe un uniform o `UV` | Sacá el `const`. El error es `A constant value cannot be passed for the 'in' parameter` |

Sin cambios: varias funciones con el mismo nombre, los `#define` con parámetros, pasar un `sampler2D` a una función, y el bloque `#ifdef GL_ES`.

Muchas funciones de `filter/` leen la textura con una macro. Definila antes del `#include`:

```glsl
#define GAUSSIANBLUR_SAMPLER_FNC(TEX, UV) texture(TEX, UV)
```

## Anti-patrones

- Copiar una función a un juego comercial porque «es open source».
- Borrar el comentario con los autores.
- Traer un desenfoque de `filter/` que ya hace un kit, con sus dos pasadas a mano.
- Un shader con doce funciones de LYGIA y ninguna perilla: los `uniform` y sus `hint_range` los ponés vos.
