# <img src="icons/fire_kit.svg" width="32" height="32" alt=""> FireKit

Fuego que se mueve como fuego: llamas que suben, se retuercen con el aire y se quedan atrás cuando algo se mueve. Una fogata, una antorcha, un aro que se carga, un título que arde, o un enemigo que se prende desde los pies. En 2D y en 3D, también en la web.

FireKit **no tiene** daño, sonido, chispas, humo, red ni autoload. Una luz de tu escena puede seguir a las llamas (`light`).

## Instalar

```bash
./install.sh --addon /path/to/godot-project fire_kit
```

No hay nada que habilitar: los nodos y la vista previa andan sin el plugin.

## En 3 pasos

1. Agregá un `Flames3D` (o un `Flames2D`). Ya es una fogata, y el editor la muestra ardiendo.
2. Elegí qué arde en `shape`, y arrastrá un estilo de `addons/fire_kit/styles/` a `style`.
3. Desde el juego:

```gdscript
$Flames3D.lit = charge        # hasta dónde llegó el fuego, de 0 a 1
$Flames3D.burning = false     # se apaga solo, llama por llama
```

## Qué arde

| `shape` | Qué es | `lit` avanza |
|---|---|---|
| `Line` | Una línea de `width` metros: una fogata, una antorcha, una mecha | De izquierda a derecha |
| `Ring` | Un aro de `width` metros de lado a lado: una carga, un portal | Como un reloj, desde arriba |
| `Image` | Un dibujo: letras, un cartel, runas | De abajo hacia arriba |
| `Bodies` | Las mallas del nodo del que cuelga (solo 3D) | Desde los pies |

`catches` cambia por dónde avanza.

- **Un aro que se carga:** `lit` es la carga. `unlit` deja llamas bajas en lo que falta, y `unlit_gaps` las corta en pedazos. Al llenarse, `flare()` lo aviva de golpe. `tip()` dice por dónde va el fuego: poné ahí las chispas o el sonido. Para un aro delante de la cámara, poné `faces` en `Fixed`.
- **Un enemigo en llamas:** colgá un `Flames3D` del enemigo, con `shape` en `Bodies`. Para prenderlo, `burning = true` y `lit` de 0 a 1. Si lo que arde es otra cosa, ponela en `bodies`. No cambia sus materiales ni sus capas.
- **Un dibujo:** arde donde es opaco; si no tiene nada transparente, donde es claro. Con `catches` en `From Image`, su verde dice cuándo se prende cada lugar, de 0 a 1: así se pinta una runa trazo por trazo (`examples/minimal/runes.png`). Para un texto, usá la textura de un `SubViewport` con un `Label`.

## El tamaño

`flame_height` es la altura de las llamas, en metros (en píxeles en 2D); alguna lengua suelta sube un tercio más. Todo crece con ella: los remolinos, la velocidad y el lugar que ocupa. El mismo estilo sirve para una vela y para una casa. Un fuego grande se ve más grande si es lento: bajá `speed` en su estilo.

## Los estilos

| Archivo | Qué es |
|---|---|
| `campfire` | Fuego natural, de rojo a amarillo |
| `crimson` | Rojo sangre, con brasa |
| `blue_gas` | Una hornalla, un espíritu |
| `witch` | Verde, lento y retorcido |
| `shadow` | Llamas negras con el corazón violeta |
| `cartoon` | Tres colores planos |

Para uno propio, duplicá el más parecido en las carpetas del juego y movele los valores:

| Grupo | Valores |
|---|---|
| **Flames** | `fuel` (poco: lenguas sueltas; mucho: una pared de fuego), `steady` (cuánto arde siempre), `sway` (cuánto lo retuerce el aire), `speed`, `frays` (bordes deshilachados), `bands` (colores planos) |
| **Colour** | `colors` (de la llama más fría a la más caliente; el alfa es cuánto tapa lo de atrás), `energy`, `halo` y `halo_color` |
| **Ember** | `ember` (cuánto brilla lo que arde, debajo de las llamas; 0 no lo dibuja), `ember_width`, `uneven` |
| **Charge** | `tip` (cuánto más arde donde el fuego está llegando) |
| **Light** | `flicker` (cuánto tiembla la luz) |

## Que se mueva con el juego

- **Una antorcha en la mano:** las llamas quedan atrás solas. `trails` dice cuánto: 1, donde estaban; 0, van con la mano.
- **El viento:** pasale el de tu juego a `wind`, en metros por segundo.
- **Se cortan en un borde:** con mucho viento o una mano rápida, subí `room`.
- **La luz:** poné una `OmniLight3D` de la escena en `light`; `light_energy` es su energía con el fuego entero.
- **Cámara lenta:** el fuego va con `Engine.time_scale`.
- **Apagado no cuesta nada.** `went_out` avisa cuando no queda ninguna llama.

## Cuánto cuesta

Medido en un M4 a 1600 × 900, en Forward+: 0,1 ms una fogata o un aro, y 0,3 ms un cuerpo, que además se dibuja una vez más en chico. En Compatibility, menos de 0,1 ms. Falta medirlo en un teléfono y en un navegador.

- `resolution` son los píxeles de su textura: 256 alcanza; un dibujo con líneas finas pide 512, y un fuego lejano, 128.
- Fuera de la pantalla no avanza.
- La primera vez que se dibuja, Godot compila su shader. Si el juego se traba, dibujá un fuego detrás de la pantalla de carga.

## Límites

- Es una lámina plana. Con una cámara desde arriba, poné `faces` en `Camera`. Un aro acostado en el piso no sale con uno solo: usá varios `Line`.
- El fuego de un cuerpo cuelga delante de él, hacia la cámara: tapa también lo que esté pegado al cuerpo de ese lado. Con pantalla dividida, dibuja el contorno para una sola cámara, la de su vista.
- Con TAA, FSR 2 o MetalFX puede dejar una estela suave, como todo lo transparente.
- En Compatibility, donde brilla mucho tapa un poco más lo de atrás.

## API

| `Flames3D` / `Flames2D` | |
|---|---|
| `style`, `burning`, `strength`, `lit`, `flame_height` | Cómo es y cuánto arde. `strength` se puede animar |
| `shape`, `width`, `thickness`, `image`, `bodies`, `catches`, `covers`, `faces` | Qué arde. `covers`: cuánto tapan las llamas al dibujo o al cuerpo. `bodies` y `faces`, solo en 3D |
| `unlit`, `unlit_gaps`, `gaps`, `gaps_per_second` | Lo que todavía no prendió, y los pedazos |
| `trails`, `wind`, `light`, `light_energy` | |
| `resolution`, `steps_per_second`, `room`, `preview_in_editor` | Costo |
| `flare(much, seconds)`, `tip()` | |
| Señal `went_out` | |
| `fluid` | `fluid.texture()`: su rojo es el calor, para un shader tuyo. `fluid.glow()`: cuánto alumbra ahora |

`FlameStyle`: los valores de arriba y `ramp()`, sus colores como textura. `FlameFluid` y `FlameOutline` son el fluido y el contorno de los cuerpos; los usan los nodos.

## Ejemplos

- `examples/minimal/minimal.tscn`: una fogata, un aro que se carga con Espacio (R lo cambia por runas), un muñeco que se prende con B, viento con W; ← / → cambian el estilo.
- `examples/minimal_2d/minimal_2d.tscn`: una antorcha que sigue al mouse, un aro que se carga con el botón, y un título que arde cuando se llena.

## Tests

```bash
godot --headless --path <project> --script res://addons/fire_kit/tests/fire_test_runner.gd
```

`FIREKIT TESTS PASS (n)`. Los chequeos con ventana (píxeles y editor) están en `firekit_lab/`.
