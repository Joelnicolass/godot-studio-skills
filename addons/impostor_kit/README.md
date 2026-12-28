# <img src="icons/impostor_kit.svg" width="32" height="32" alt=""> ImpostorKit

Miles de árboles, rocas o casas a lo lejos por casi nada. Le saca fotos solo a cada modelo, desde todos los ángulos, y un shader las mezcla según dónde esté la cámara. Las fotos guardan la forma, así que toman la luz y las sombras del momento.

ImpostorKit **no tiene** reglas de juego, red ni autoload. Es para Forward+.

## Instalar

```bash
./install.sh --addon /path/to/godot-project impostor_kit
```

No hay nada que configurar.

## Las fotos

1. Creá un recurso `ImpostorSet` y guardalo: `trees.tres`.
2. Poné en `models` tus escenas o mallas. Los nombres de los niveles lejanos que no van, en `skip_nodes` (`*LOD1`).
3. Apretá **Take the photos**.

Quedan cuatro imágenes al lado del recurso. Si cambia un modelo, apretalo otra vez.

Sin abrir el editor, con una ventana mínima y sin foco:

```bash
godot --resolution 64x64 --path <project> --script res://addons/impostor_kit/tools/take_photos.gd -- res://trees.tres
```

Con `--headless` no se dibuja nada: avisa y no toca las fotos que haya.

## Un modelo

Agregá un `Impostor3D` a la escena del modelo, en el mismo lugar. En `photos` va el set, en `model` el nombre y en `real_model` el nodo del modelo. A partir de `from_m` metros aparece la foto y el modelo se va, píxel por píxel.

## Miles

```gdscript
add_child(trees.make_field(places, which))
```

`places` tiene un `Transform3D` por árbol y `which` el número de modelo de cada uno.

`examples/minimal/minimal.tscn` (F6): un árbol y una casa al lado de sus fotos, y 4000 atrás.

## Tu propio shader

**El modelo.** Un `StandardMaterial3D` se va solo. Con un shader tuyo, dejale sus píxeles al impostor:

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

**Las fotos.** Guardan color, recorte, normal, profundidad, oclusión, rugosidad, metal y emisión, sin tu `light()`. Lo que no tenga que salir (viento, luz de la hora, lo que cambia con la distancia o con la cámara) sacalo con la macro:

```glsl
#ifndef IMPOSTOR_SHOT
	VERTEX.x += wind;
#endif
```

**El impostor.** Para darle la misma luz que a tus hojas, poné en `material` del set un shader así:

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

`seen` trae `albedo`, `normal`, `ao`, `roughness`, `metallic`, `emission` y `at`, el lugar en metros desde el origen del modelo. La sombra se dibuja aparte y sola.

Los `uniform` van **antes** del `#include`. Después, Godot confunde los que se llamen como una variable de adentro y no avisa.

## Lo que conviene saber

- **Tamaño de la foto.** El alto en píxeles que ocupa el modelo en pantalla a `from_m`: un árbol de 12 m a 30 m, en 1080p y con 75° de cámara, son 280. Más no se nota; con menos las hojas se borran. Los modelos mucho más grandes que el resto van mejor en otro set, con fotos más grandes o con el cambio más lejos.
- **Cuántas fotos.** 24 lados por 4 alturas alcanzan para árboles. Para algo de caras planas, como una casa, 32 por 6.
- **Alturas.** `lowest_deg` y `highest_deg` son los ángulos desde los que se ve cada parte: 0 es de frente, 90 desde arriba. A pie y con árboles altos, la copa se mira desde abajo: entre -40 y 0, con 3 alturas. Fuera de ese rango se usa la más cercana.
- **Memoria.** Por modelo, 8 MB de placa con los valores de fábrica. Con 72 fotos de 256×384, 25 MB, y 5 MB en disco.
- **Tiempo.** Las fotos tardan segundos. Importarlas comprimidas puede llevar un par de minutos en un set grande.
- **Costo.** 4000 árboles en una Apple M4, a 1920×1080: 3 a 4 ms de GPU sin sombras y 8 a 12 ms con sombras a 150 m. Los modelos reales (7500 triángulos cada uno), 116 ms. Las sombras son lo más caro: acortá `directional_shadow_max_distance`, o apagá `cast_shadow` en los nodos del campo.
- **Con TAA**, prendé `impostor_grain` en el material: cada píxel toma una sola foto y queda más nítido. Sin TAA, dejalo apagado.
- **Cosas quietas.** Las fotos no se animan. Lo semitransparente queda lleno o vacío, y lo más fino que un píxel de la foto se pierde.
- **La distancia se mide al origen de cada nodo.** Si una parte del modelo tiene el suyo lejos, se va un poco después.
- **Hasta 32 modelos por set**, y todos entran en una imagen de 16383 píxeles por lado. Si no entran, avisa: usá dos sets.

## API

| `ImpostorSet` | |
| --- | --- |
| `models`, `skip_nodes` | A qué sacarle fotos |
| `sides`, `heights`, `lowest_deg`, `highest_deg`, `photo_px` | Cuántas, desde dónde y de qué tamaño |
| `from_m`, `fade_m` | Desde cuántos metros aparece el impostor, y en cuántos cambia |
| `material` | El shader que lo dibuja |
| `take_photos()`, `take_photos_of(nodes)` | Lo mismo que el botón; con nodos armados por código. Se esperan con `await` |
| `make_field(places, which, cell_m)` | Miles, partidos en celdas |
| `hide_far(model)` | Hace que un modelo se vaya donde llega su impostor |
| `find_model(name)`, `model_names()`, `box_of(model)`, `quad_of(model)` | Para armar tus propios nodos |

| Lo demás | |
| --- | --- |
| `Impostor3D` | `photos`, `model`, `real_model` |
| `impostor.gdshaderinc` | `IMPOSTOR_VERTEX`, `IMPOSTOR_FRAGMENT`, `seen` |
| `impostor_fade.gdshaderinc` | `is_impostor_pixel()`, `impostor_model_left()` |
| `IMPOSTOR_SHOT` | Definida sólo mientras se sacan las fotos |

## Tests

```bash
godot --resolution 64x64 --path <project> --script res://addons/impostor_kit/tests/impostor_test_runner.gd
```

Con `--headless` corren todos menos los que miran lo que se dibuja.
